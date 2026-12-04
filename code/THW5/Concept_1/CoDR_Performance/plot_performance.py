"""Render the CoDR figures from the analysis CSVs."""

import argparse
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

from analyze_performance import HERE, read_csv


TEAL = "#14666a"
RUST = "#ac462b"
DARK = "#172a36"
SLATE = "#4c6473"


def style(ax):
    ax.set_axisbelow(True)
    ax.grid(axis="y", color="#dee6ea", linewidth=0.8)
    ax.spines[["top", "right", "left"]].set_visible(False)
    ax.spines["bottom"].set_color("#afbdc5")
    ax.tick_params(length=0, pad=8)


def save(fig, output, name):
    fig.savefig(output / name, dpi=180, facecolor="white")
    plt.close(fig)


def plot_matched(results, output):
    rows = [r for r in read_csv(results / "mission_comparison.csv") if r["Case"] == "Matched regional leg"]
    sensitivity = read_csv(results / "caravan_ground_fuel_sensitivity.csv")
    fig, (fuel, ground) = plt.subplots(1, 2, figsize=(12, 5.5), width_ratios=[1.05, 1])
    fig.subplots_adjust(left=0.08, right=0.95, bottom=0.24, top=0.76, wspace=0.38)
    fig.text(0.08, 0.92, "Fuel on the same 300 nmi mission", fontsize=23, weight="bold", color=DARK)
    fig.text(0.08, 0.854, "150 KTAS at 10,000 ft ISA  •  800 lb including crew  •  45 min IFR loiter", color=SLATE)
    names = ["Concept 1", "Cessna 208B EX\nAmphibian"]
    trip = [float(row["First_landing_trip_fuel_lb"]) for row in rows]
    total = [float(row["Dispatch_fuel_lb"]) for row in rows]
    reserve = [total[i] - trip[i] for i in range(2)]
    fuel.bar(names, trip, color=TEAL, width=0.56, label="Fuel through first landing")
    fuel.bar(names, reserve, bottom=trip, color="#b9d2d1", width=0.56, label="Additional dispatch fuel")
    for i, amount in enumerate(total):
        fuel.text(i, amount + 22, f"{amount:,.0f} lb", ha="center", weight="bold")
    fuel.set(ylim=(0, 1230), ylabel="Fuel (lb)", title="Modeled fuel by aircraft")
    fuel.legend(loc="upper left", bbox_to_anchor=(0, -0.19), frameon=False, fontsize=9)

    x = [float(r["Caravan_ground_proxy_pct"]) for r in sensitivity]
    y = [float(r["Caravan_dispatch_fuel_lb"]) for r in sensitivity]
    ground.plot(x, y, "-o", color=RUST, label="Cessna 208B EX Amphibian")
    ground.axhline(total[0], color=TEAL, linestyle="--", label="Concept 1")
    ground.set(xlim=(-5, 105), ylim=(820, 1090), ylabel="Dispatch fuel (lb)",
               xlabel="Share of inherited Caravan ground-fuel proxy (%)",
               title="Sensitivity to Caravan ground fuel")
    ground.set_xticks(x)
    ground.legend(loc="upper left", frameon=False, fontsize=8.5)
    for axis in (fuel, ground):
        style(axis)
    save(fig, output, "matched_mission_fuel.png")


def plot_cruise(results, output):
    rows = read_csv(results / "cruise_curves.csv")
    fig, ax = plt.subplots(figsize=(11, 5.7))
    fig.subplots_adjust(left=0.10, right=0.96, bottom=0.20, top=0.75)
    fig.text(0.10, 0.92, "Cruise thrust at 10,000 ft ISA", fontsize=23, weight="bold", color=DARK)
    fig.text(0.10, 0.856, "Clean configuration at each aircraft’s design weight  •  Shaft power excludes charging",
             color=SLATE)
    for aircraft, color in [("Concept 1", TEAL), ("Cessna 208B EX Amphibian", RUST)]:
        series = [row for row in rows if row["Aircraft"] == aircraft]
        x = [int(r["KTAS"]) for r in series]
        ax.plot(x, [float(r["Thrust_required_lbf"]) for r in series], color=color, linewidth=2.4,
                label=f"{aircraft} required")
        ax.plot(x, [float(r["Thrust_available_lbf"]) for r in series], color=color,
                linewidth=2.1, linestyle="--", label=f"{aircraft} available")
    for speed, label, color in [(164, "Caravan published max", RUST), (180, "Concept 1 requirement", TEAL)]:
        ax.axvline(speed, color=color, alpha=0.45, linewidth=1.3)
        ax.text(speed, 3670, f"{speed} KTAS\n{label}", ha="center", va="bottom", color=color, fontsize=9)
    ax.set(xlim=(115, 210), ylim=(500, 4200), ylabel="Thrust (lbf)", xlabel="True airspeed (KTAS)")
    style(ax)
    ax.legend(loc="upper center", bbox_to_anchor=(0.5, -0.18), frameon=False, ncol=2, fontsize=9)
    save(fig, output, "cruise_thrust.png")


def plot_trade(results, output):
    rows = read_csv(results / "fuel_sensitivity.csv")
    baseline, *cases = rows
    margins = [float(r["Weight_buildup_margin_lb"]) for r in cases]
    changes = [float(r["Delta_fuel_lb"]) for r in cases]
    fig, ax = plt.subplots(figsize=(10, 5.7))
    fig.subplots_adjust(left=0.29, right=0.94, bottom=0.15, top=0.75)
    fig.text(0.05, 0.92, "Which assumptions move Concept 1 fuel burn?", fontsize=22,
             color=DARK, weight="bold")
    fig.text(0.05, 0.85, f"869 nmi and 2,430 lb payload  •  Baseline dispatch fuel {float(baseline['Dispatch_fuel_lb']):,.0f} lb",
             color=SLATE)
    ax.barh([r["Variable"] for r in cases], changes, color=[TEAL if x < 0 else RUST for x in changes], height=0.52)
    ax.invert_yaxis()
    ax.axvline(0, linewidth=0.8, color=DARK)
    for i, (change, margin) in enumerate(zip(changes, margins, strict=True)):
        ax.text(change + (13 if change > 0 else -13), i, f"{change:+.0f} lb",
                ha="left" if change > 0 else "right", va="center", color=DARK, fontsize=9)
        if margin < 0:
            ax.text(change / 2, i, f"{abs(margin):.0f} lb over design weight", ha="center",
                    va="center", color="white", fontsize=8, weight="bold")
    ax.set(xlim=(-580, 520), xlabel="Change in dispatch fuel (lb)")
    style(ax)
    ax.grid(axis="y", visible=False)
    ax.grid(axis="x", color="#dee6ea", linewidth=0.8)
    save(fig, output, "concept1_fuel_trade.png")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--results", type=Path, default=HERE / "results")
    parser.add_argument("--output", type=Path, default=HERE / "results")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 11, "text.color": DARK,
                         "axes.labelcolor": DARK, "xtick.color": SLATE, "ytick.color": SLATE,
                         "axes.titleweight": "bold"})
    plot_matched(args.results, args.output)
    plot_cruise(args.results, args.output)
    plot_trade(args.results, args.output)
