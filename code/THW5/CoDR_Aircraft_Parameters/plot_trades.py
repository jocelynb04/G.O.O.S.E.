"""Render the three slide figures from the four-concept CoDR results."""

import argparse
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from matplotlib.lines import Line2D

from run_trades import HERE, TEAM_WEIGHT, read_csv


COLORS = ["#12686e", "#416b9b", "#ad5338", "#765b91"]
INK = "#182d3a"
SLATE = "#506575"
GRID = "#dfe7eb"


def frame(title, subtitle, panels=1, widths=None):
    fig, axes = plt.subplots(1, panels, figsize=(12.7, 6.4), width_ratios=widths)
    fig.subplots_adjust(left=0.094, right=0.956, bottom=0.205, top=0.758, wspace=0.38)
    fig.text(0.069, 0.919, title, weight="bold", fontsize=24, color=INK)
    fig.text(0.069, 0.847, subtitle, fontsize=11.3, color=SLATE)
    return fig, axes


def style(axis, grid="y"):
    axis.set_axisbelow(True)
    axis.grid(axis=grid, color=GRID, linewidth=0.8)
    axis.spines[["right", "top"]].set_visible(False)
    axis.spines[["bottom", "left"]].set_color("#a3b5bf")
    axis.tick_params(length=0, pad=7, colors=SLATE)


def save(fig, output, filename, *notes):
    for index, note in enumerate(notes):
        fig.text(0.069, 0.087 - 0.031 * index, note, fontsize=9.6, color=SLATE)
    fig.savefig(output / filename, dpi=180, facecolor="white")
    plt.close(fig)


def series(data, concept):
    return [row for row in data if row["Concept"] == concept]


def wing_figure(base, area_sweep, output):
    fig, (wing, bounds) = frame("Wing area and wing loading",
        "THW5 report wing areas at 12,500 lb   |   Wing area varies at fixed aspect ratio within each concept",
        2, [1.0, 1.1])
    x = np.linspace(250, 950, 250)
    wing.plot(x, TEAM_WEIGHT/x, color="#a9bbc3", linewidth=1.5)
    offsets = [(12, 11), (12, 9), (13, -6), (10, 23)]
    for row, color, (dx, dy) in zip(base, COLORS, offsets, strict=True):
        name = row["Concept"]
        trade = series(area_sweep, name)
        areas = [float(r["Wing_area_ft2"]) for r in trade]
        loading = [float(r["Wing_loading_lb_ft2"]) for r in trade]
        wing.plot(areas, loading, color=color, linewidth=2.0, alpha=0.65)
        sx = float(row["Source_reference_wing_area_ft2"])
        sy = float(row["Loading_at_12500_lb_ft2"])
        wing.scatter(sx, sy, color=color, edgecolor="white", linewidth=1.1, s=58, zorder=5)
        wing.annotate(f"{name}\n{sx:.0f} ft²  |  {sy:.1f} lb/ft²", (sx, sy),
                      xytext=(dx, dy), textcoords="offset points", color=color, fontsize=9.5,
                      ha="left" if dx > 0 else "right", va="bottom", weight="bold")
    wing.set(title="Wing loading at the same weight", xlim=(225, 965), ylim=(12, 51),
             xlabel="Wing area (ft²)", ylabel="Wing loading (lb/ft²)")
    style(wing)

    for i, (row, color) in enumerate(zip(base, COLORS, strict=True)):
        low = float(row["Wing_area_min_for_common_landing_screen_ft2"])
        alternate = float(row["Wing_area_min_at_landing_mu_0p30_ft2"])
        high = float(row["Wing_area_at_65_ft_span_ft2"])
        design = float(row["Source_reference_wing_area_ft2"])
        exists = low < high
        bounds.hlines(i, min(low, high), max(low, high), linewidth=9 if exists else 1.2,
                      color="#beddd9" if exists else "#b7c2ca", linestyle="-" if exists else "--")
        bounds.plot(high, i-0.09, "|", color=SLATE, markersize=15, markeredgewidth=2)
        bounds.plot(low, i+0.09, "^", color="#a14d38", markersize=7)
        bounds.plot(alternate, i, "D", color="#567f9b", markersize=5)
        bounds.plot(design, i, "o", color=color, markersize=7, markeredgecolor="white", markeredgewidth=0.6)
        if not exists:
            bounds.text((high+low)/2, i+0.17, "No overlap at μ = 0.15", ha="center", va="top",
                        fontsize=8.6, color=SLATE)
    bounds.set(xlim=(290, 850), ylim=(3.48, -0.5), yticks=range(4),
               yticklabels=[r["Concept"] for r in base], title="Area bounds under two landing assumptions",
               xlabel="Wing area (ft²)")
    legend = [Line2D([], [], marker="o", color=INK, linestyle="none", label="Saved geometry"),
              Line2D([], [], marker="|", color=SLATE, linestyle="none", markersize=12, label="65 ft boundary"),
              Line2D([], [], marker="^", color="#a14d38", linestyle="none", label="Landing μ 0.15"),
              Line2D([], [], marker="D", color="#567f9b", linestyle="none", label="Landing μ 0.30")]
    fig.legend(handles=legend, frameon=False, ncol=4, fontsize=8, loc="center right",
               bbox_to_anchor=(0.956, 0.123))
    style(bounds, "x")
    first = base[0]
    save(fig, output, "01_wing_area_and_loading.png",
         f'With μ = 0.15, Concept 1’s {float(first["Source_reference_wing_area_ft2"]):.1f} ft² wing '
         f'is below the {float(first["Wing_area_min_for_common_landing_screen_ft2"]):.1f} ft² modeled landing minimum.',
         "Both landing coefficients appear in the THW5 report. Concept 4’s span bound uses the coupled model’s aspect ratio of 8.")


def battery_figure(data, sensitivity, output):
    fig, (packs, trade) = frame("Battery sizing and pack weight",
        "Pack values retain each source model’s mission and architecture   |   One input varies at a time",
        2, [1.03, 0.97])
    fig.subplots_adjust(wspace=0.34)
    for index, (row, color) in enumerate(zip(data, COLORS, strict=True)):
        mass = float(row["Model_pack_mass_lb"])
        capacity = float(row["Model_nameplate_kWh"])
        debug = row["Mass_basis"] == "Debug model only"
        packs.barh(index, mass, height=0.48, color="white" if debug else color,
                   edgecolor=color, hatch="///" if debug else None)
        packs.text(mass+100, index, f"{mass:,.0f} lb  |  {capacity:.1f} kWh", color=color,
                   va="center", fontsize=9.7, weight="bold")
        if debug:
            packs.text(mass+100, index+0.27, "Debug model only", color=SLATE,
                       va="top", fontsize=8.1)
    packs.set(title="Modeled pack mass and nameplate energy", xlim=(0, 6250), ylim=(3.55, -0.54),
              yticks=range(4), yticklabels=[row["Concept"] for row in data],
              xticks=[0, 1000, 2000, 3000, 4000, 5000], xlabel="Pack mass (lb)")
    style(packs, "x")

    trade.axvline(0, color=SLATE, linewidth=0.9)
    for index, row in enumerate(data):
        cases = {int(item["Parameter_change_pct"]): float(item["Delta_pack_mass_lb"])
                 for item in series(sensitivity, row["Concept"])}
        for change, color, offset in [(-10, "#ad5338", -0.13), (10, "#12686e", 0.13)]:
            delta = cases[change]
            trade.barh(index+offset, delta, height=0.19, color=color)
            trade.text(delta + (13 if delta > 0 else -13), index+offset, f"{delta:+,.0f}",
                       color=color, fontsize=8.7, ha="left" if delta > 0 else "right", va="center")
    trade.set(title="Pack mass response to a ±10% input change", xlim=(-530, 620), ylim=(3.53, -0.53),
              yticks=range(4), yticklabels=[row["Concept"] for row in data], xlabel="Change in pack mass (lb)")
    legend = [Line2D([], [], color="#ad5338", linewidth=6, label="10% lower"),
              Line2D([], [], color="#12686e", linewidth=6, label="10% higher")]
    fig.legend(handles=legend, frameon=False, ncol=2, fontsize=8.8, loc="center right",
               bbox_to_anchor=(0.955, 0.125))
    style(trade, "x")
    save(fig, output, "02_battery_sizing.png",
         "The sweep varies Wh/kg for Concepts 1–3 and kW/kg for Concept 4. Concept 4 retains its fixed energy mass floor.",
         "The THW5 report gives 355 lb for an earlier Concept 1 case and 4,272 lb for Concept 2. Concept 3 uses its debug model only.")


def weight_figure(buildup, sensitivity, output, candidates, threshold):
    fig, (ax, margin) = frame("Takeoff gross weight and margin",
        "Saved model weight buildups   |   Report evaluation and trial weights shown as diamonds   |   12,500 lb team target",
        2, [1.28, 0.72])
    fig.subplots_adjust(wspace=0.24)
    parts = [
        ("Modeled_empty_excluding_pack_lb", "#476775", "Empty aircraft excluding pack"),
        ("Battery_mass_in_buildup_lb", "#bb654d", "Battery"),
        ("Occupants_and_baggage_lb", "#8faaa7", "Occupants and baggage"),
        ("Loaded_fuel_lb", "#c7b57b", "Loaded fuel"),
    ]
    ax.axvline(TEAM_WEIGHT, color=SLATE, linewidth=1.15, linestyle="--", zorder=1)
    ax.text(TEAM_WEIGHT-180, -0.55, "Team target", color=SLATE, ha="right", va="center", fontsize=9)
    for i, row in enumerate(buildup):
        trial = float(row["Source_trial_or_reference_lb"])
        total = float(row["Modeled_buildup_lb"]) if row["Modeled_buildup_lb"] else None
        if total is not None:
            left = 0
            for key, color, _ in parts:
                value = float(row[key])
                ax.barh(i, value, left=left, color=color, height=0.40, zorder=3)
                left += value
            ax.text(max(total, trial)+450, i, f"{total:,.0f} lb", weight="bold", color=INK, va="center", fontsize=9.5)
        else:
            ax.text(trial+370, i, "Full-payload closure open", color=SLATE, va="center", fontsize=9.1)
        ax.plot(trial, i, marker="D", markersize=6.5, linestyle="none", markerfacecolor="white",
                markeredgecolor=INK, markeredgewidth=1.25, zorder=5)
    ax.set(xlim=(0, 21700), ylim=(3.55, -0.79), yticks=range(4), yticklabels=[r["Concept"] for r in buildup],
           title="Weight buildup by source case", xlabel="Takeoff weight or trial weight (lb)")
    handles = [Line2D([], [], color=color, linewidth=6, label=label) for _, color, label in parts]
    fig.legend(handles=handles, frameon=False, ncol=4, fontsize=8.15, loc="center left",
               bbox_to_anchor=(0.083, 0.125), columnspacing=1.1)
    style(ax, "x")

    margin.axis("off")
    margin.set_title("Margin to 12,500 lb (lb)", loc="left")
    for x, label in [(0.51, "−10%"), (0.75, "Baseline"), (0.99, "+10%")]:
        margin.text(x, 0.89, label, ha="right", color=SLATE, fontsize=9.5)
    for i, (row, color) in enumerate(zip(buildup, COLORS, strict=True)):
        y = 0.73 - i*0.167
        concept = row["Concept"]
        margin.text(0, y, concept, color=color, fontweight="bold", fontsize=9.3)
        scenarios = {int(r["Parameter_change_pct"]): r["Fixed_other_weight_margin_to_12500_lb"]
                     for r in series(sensitivity, concept)}
        for x, factor in [(0.51, -10), (0.75, 0), (0.99, 10)]:
            value = scenarios[factor]
            text = f"{float(value):+,.0f}" if value else "—"
            margin.text(x, y, text, ha="right", fontsize=9.8, weight="bold" if factor == 0 else "normal",
                        color="#ad5338" if value and float(value) < 0 else INK)
        margin.plot([0, 1], [y-0.065]*2, color=GRID, linewidth=0.9)
    margin.text(0, 0.047, "Wh/kg for C1–C3. kW/kg for C4.", color=SLATE, fontsize=8.15)
    margin.set(xlim=(0, 1), ylim=(0, 1))
    span_cases = ", ".join(f'{float(r["Gross_weight_lb"]):,.0f}' for r in candidates)
    save(fig, output, "03_takeoff_gross_weight.png",
         f"Concept 4’s 300, 325 and 350 ft² coupled candidates close at {span_cases} lb, respectively.",
         f'Concept 4 reaches 12,500 lb at about {float(threshold["Min_specific_power_at_weight_target_kW_kg"]):.2f} kW/kg '
         'with the rest of the aircraft and loaded fuel held fixed.')


def main(results, output):
    output.mkdir(parents=True, exist_ok=True)
    plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 10.8, "text.color": INK,
                         "axes.labelcolor": INK, "axes.titleweight": "bold"})
    sensitivity = read_csv(results / "battery_sensitivity.csv")
    wing_figure(read_csv(results / "concept_baselines.csv"), read_csv(results / "wing_area_sweep.csv"), output)
    battery_figure(read_csv(results / "battery_sizing_inputs.csv"), sensitivity, output)
    weight_figure(read_csv(results / "takeoff_gross_weight_buildup.csv"), sensitivity, output,
                  read_csv(results / "concept4_coupled_candidates.csv"),
                  read_csv(results / "concept4_battery_threshold.csv")[0])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--results", type=Path, default=HERE / "results")
    parser.add_argument("--output", type=Path, default=HERE / "results")
    args = parser.parse_args()
    main(args.results, args.output)


