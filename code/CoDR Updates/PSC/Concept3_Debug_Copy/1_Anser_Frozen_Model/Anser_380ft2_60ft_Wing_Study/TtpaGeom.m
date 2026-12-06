classdef TtpaGeom < GeometryBase
% DHBGEOM  Distributed hybrid boat Aircraft Level-2 geometry model.

    properties
        S_ref = NaN % wing reference area - determined by sizing
        % Wing reference area [ft^2]. THE design variable of the sizing
    end

    properties (SetAccess = immutable)
        prop                        % inject propulsion model (for nacelle)
        openvsp_reference = struct() % baseline geometry imported from OpenVSP

        % Declare variables - wing geometry
        AR           
        taper           
        sweep_qc_deg            
        tc_root                 
        tc_tip                  
        twist_deg               
        incidence_deg           
        dihedral_deg

        horizontal_tail = struct([]) % PSC/OpenVSP geometry with separate surfaces
        vertical_tail = struct([])

        % Declare variables - legacy V-tail
        V_v_tail_horizontal             % horizontal-equivalent volume coefficient [-]
        V_v_tail_vertical               % vertical-equivalent volume coefficient [-]
        L_v_tail                        % common pitch and yaw moment arm [ft]
        AR_v_tail                       % aspect ratio with both panels laid flat
        taper_v_tail
        tc_v_tail
        sweep_qc_v_tail_deg

        % Declare variables - fuselage (Ship-Hull Flying Boat)
        w_fus                   % width [ft]
        h_fus                   % height [ft]
        l_nose                  % [ft]
        l_cabin                 % constant section [ft]
        l_cone                  % tail cone [ft]
        w_cone_end              % [ft]
        h_cone_end              % [ft]

        % Declare variables - wingtip float
        w_wingtip_float
        h_wingtip_float
        l_wingtip_float
        offset_wingtip_float

        % Declare variables - nacelle
        d_nacelle               % diameter [ft]
        k_nacelle_length        % nacelle length / bare engine length

        % Declare variables - landing gear (or hull/water handling features)
        l_n_over_l_d
        l_m_over_l_d
    end

    properties (Dependent)
        % --- wing planform ---
        b                           % span [ft]
        c_root                      % root chord [ft]
        c_tip                       % tip chord [ft]
        MAC                         % mean aerodynamic chord [ft]
        y_MAC                       % spanwise station of the MAC [ft]
        tc_mean                     % mean thickness ratio [-]
        S_exposed_wing              % planform outside the fuselage [ft^2]

        % --- v tail ---
        S_v_tail_horizontal     % equivalent horizontal area [ft^2]
        S_v_tail_vertical       % equivalent vertical area [ft^2]
        S_v_tail                % combined in-plane panel area [ft^2]
        dihedral_v_tail_deg     % panel angle above horizontal [deg]
        b_v_tail                % tip-to-tip span with both panels laid flat [ft]
        c_root_v_tail
        c_tip_v_tail
        MAC_v_tail
        y_MAC_v_tail

        % --- fuselage: constant, but Dependent so it stays derived ---
        l_fus                   % total length [ft]
        fineness_ratio          % l_fus / max diameter [-]
        S_wet_fuselage          % [ft^2], adjusted for ship-hull wetted area

        % --- nacelle ---
        l_engine
        l_nacelle               % ONE nacelle [ft]
        S_wet_nacelle           % ALL nacelles [ft^2]

        % --- wetted areas ---
        S_wet_wing
        S_wet_v_tail
        S_wet_tail              % clean wetted area of all tail surfaces [ft^2]
        S_wet_wingtip_float
        S_wet_float_struts      % combined float-support wetted area [ft^2]
        S_float_struts          % combined float-support planform area [ft^2]
        S_wet                   % total [ft^2]
        S_wet_over_S_ref        % [-], drives CD0 through Raymer 12.23
    end

    methods

        %% Constructor
        function obj = TtpaGeom(json_path, prop)
            % set up propulsion model
            arguments
                json_path {mustBeTextScalar, mustBeNonzeroLengthText}
                prop (1,1) PropulsionBase2
            end
            obj.prop = prop;

            % find JSON file and geometry section
            J = jsondecode(fileread(json_path));
            G = J.geometry;
            if isfield(G, 'openvsp_reference')
                obj.openvsp_reference = G.openvsp_reference;
            end

            % Pull values from json file - wing
            obj.AR            = G.AR;
            obj.taper         = G.taper_ratio;
            obj.sweep_qc_deg  = G.sweep_quarter_chord_deg;
            obj.tc_root       = G.thickness_ratio_root;
            obj.tc_tip        = G.thickness_ratio_tip;
            obj.twist_deg     = G.twist_deg;
            obj.incidence_deg = G.incidence_deg;
            obj.dihedral_deg  = G.dihedral_deg;

            if isfield(G, 'horizontal_tail')
                obj.horizontal_tail = G.horizontal_tail;
                obj.vertical_tail = G.vertical_tail;
            else
                % Only legacy configurations define a V-tail.
                VT = G.v_tail;
                if isfield(VT, 'volume_coefficient') && ...
                        ~isfield(VT, 'horizontal_volume_coefficient') && ...
                        ~isfield(VT, 'vertical_volume_coefficient')
                    % The original Concept 3 JSON carried only the IHW3 pitch coefficient.
                    obj.V_v_tail_horizontal = VT.volume_coefficient;
                    obj.V_v_tail_vertical   = 0.065; % IHW3 yaw coefficient
                else
                    obj.V_v_tail_horizontal = VT.horizontal_volume_coefficient;
                    obj.V_v_tail_vertical   = VT.vertical_volume_coefficient;
                end
                validateattributes(obj.V_v_tail_horizontal, {'numeric'}, {'real','scalar','finite','positive'});
                validateattributes(obj.V_v_tail_vertical, {'numeric'}, {'real','scalar','finite','positive'});
                validateattributes(VT.arm_ft, {'numeric'}, {'real','scalar','finite','positive'});
                obj.L_v_tail             = VT.arm_ft;
                obj.AR_v_tail            = VT.AR;
                obj.taper_v_tail         = VT.taper_ratio;
                obj.tc_v_tail            = VT.thickness_ratio;
                obj.sweep_qc_v_tail_deg  = VT.sweep_quarter_chord_deg;
            end

            % Pull values from json file - fuselage
            F = G.fuselage;
            obj.w_fus      = F.width_ft;
            obj.h_fus      = F.height_ft;
            obj.l_nose     = F.nose_length_ft;
            obj.l_cabin    = F.constant_length_ft;
            obj.l_cone     = F.tailcone_length_ft;
            obj.w_cone_end = F.tailcone_end_width_ft;
            obj.h_cone_end = F.tailcone_end_height_ft;

            % Pull values from json file - wingtip float
            WTF = G.wingtip_float;
            obj.w_wingtip_float      = WTF.width_ft;
            obj.h_wingtip_float      = WTF.height_ft;
            obj.l_wingtip_float      = WTF.length_ft;
            obj.offset_wingtip_float = WTF.fuselage_offset_ft;

            % Pull values from json file - nacelle
            N = G.nacelle;
            obj.d_nacelle        = N.diameter_ft;
            obj.k_nacelle_length = N.length_over_engine_length;

            % Pull values from json file - landing gear
            LG = G.landing_gear;
            obj.l_n_over_l_d = LG.l_n_over_l_d;
            obj.l_m_over_l_d = LG.l_m_over_l_d;
        end


        %% ---------------- Abstract interface ----------------

        function val = get_S_ref(obj)
            val = obj.S_ref;
        end

        function val = get_S_wet(obj, ~)
            val = obj.S_wet;
        end


        %% ---------------- Wing planform ----------------

        function val = get.b(obj)
            val = GeometryBase.compute_span(obj.AR, obj.S_ref);
        end

        function val = get.c_root(obj)
            if isfield(obj.openvsp_reference, 'wing_root_chord_ft')
                r = obj.openvsp_reference;
                val = r.wing_root_chord_ft * (obj.S_ref / r.wing_area_ft2) * (r.wing_projected_span_ft / obj.b);
                return
            end
            val = GeometryBase.compute_root_chord(obj.S_ref, obj.b, obj.taper);
        end

        function val = get.c_tip(obj)
            val = GeometryBase.compute_tip_chord(obj.c_root, obj.taper);
        end

        function val = get.MAC(obj)
            if isfield(obj.openvsp_reference, 'wing_root_chord_ft')
                r = obj.openvsp_reference;
                val = r.wing_mac_ft * (obj.S_ref / r.wing_area_ft2) * (r.wing_projected_span_ft / obj.b);
                return
            end
            val = GeometryBase.compute_mac(obj.c_root, obj.taper);
        end

        function val = get.y_MAC(obj)
            val = TtpaGeom.compute_y_mac(obj.b, obj.taper);
        end

        function val = get.tc_mean(obj)
            val = 0.5 * (obj.tc_root + obj.tc_tip);
        end

        function val = get.S_exposed_wing(obj)
            if isfield(obj.openvsp_reference, 'wing_offset_y_ft')
                % Integrate the tapered chord across the fuselage footprint.
                halfspan = obj.b / 2;
                offset = obj.openvsp_reference.wing_offset_y_ft;
                left = max(-halfspan, -obj.w_fus/2 - offset);
                right = min(halfspan, obj.w_fus/2 - offset);
                slope = (obj.c_root - obj.c_tip) / halfspan;
                covered = 0;
                if right > left
                    covered = obj.c_root * (right - left) ...
                        - slope * (right*abs(right) - left*abs(left)) / 2;
                end
                val = obj.S_ref - covered;
                return
            end
            S_covered = obj.c_root * obj.w_fus * ...
                (1 - (1 - obj.taper) * obj.w_fus / (2 * obj.b));
            val = obj.S_ref - S_covered;
        end


        %% ---------------- v tail ----------------

        function val = get.S_v_tail_horizontal(obj)
            if isfield(obj.openvsp_reference, 'tail_area_ft2')
                val = obj.S_v_tail * cosd(obj.dihedral_v_tail_deg)^2;
                return
            end
            val = obj.V_v_tail_horizontal * obj.S_ref * obj.MAC / obj.L_v_tail;
        end

        function val = get.S_v_tail_vertical(obj)
            if isfield(obj.openvsp_reference, 'tail_area_ft2')
                val = obj.S_v_tail * sind(obj.dihedral_v_tail_deg)^2;
                return
            end
            val = obj.V_v_tail_vertical * obj.S_ref * obj.b / obj.L_v_tail;
        end

        function val = get.S_v_tail(obj)
            if isfield(obj.openvsp_reference, 'tail_area_ft2')
                val = obj.openvsp_reference.tail_area_ft2 ...
                    * obj.S_ref / obj.openvsp_reference.wing_area_ft2;
                return
            end
            % The two equivalent areas are S*cos(dihedral)^2 and S*sin(dihedral)^2.
            val = obj.S_v_tail_horizontal + obj.S_v_tail_vertical;
        end

        function val = get.dihedral_v_tail_deg(obj)
            if isfield(obj.openvsp_reference, 'tail_dihedral_deg')
                val = obj.openvsp_reference.tail_dihedral_deg;
                return
            end
            val = atand(sqrt(obj.S_v_tail_vertical / obj.S_v_tail_horizontal));
        end

        function val = get.b_v_tail(obj)
            val = GeometryBase.compute_span(obj.AR_v_tail, obj.S_v_tail);
        end

        function val = get.c_root_v_tail(obj)
            val = GeometryBase.compute_root_chord(obj.S_v_tail, obj.b_v_tail, obj.taper_v_tail);
        end

        function val = get.c_tip_v_tail(obj)
            val = GeometryBase.compute_tip_chord(obj.c_root_v_tail, obj.taper_v_tail);
        end

        function val = get.MAC_v_tail(obj)
            val = GeometryBase.compute_mac(obj.c_root_v_tail, obj.taper_v_tail);
        end

        function val = get.y_MAC_v_tail(obj)
            % Lateral station of the right panel MAC measured from the centerline.
            val = TtpaGeom.compute_y_mac(obj.b_v_tail, obj.taper_v_tail) ...
                * cosd(obj.dihedral_v_tail_deg);
        end


        %% ---------------- Fuselage, fixed ----------------

        function val = get.l_fus(obj)
            val = obj.l_nose + obj.l_cabin + obj.l_cone;
        end

        function val = get.fineness_ratio(obj)
            val = obj.l_fus / max(obj.w_fus, obj.h_fus);
        end

        function val = get.S_wet_fuselage(obj)
            if isfield(obj.openvsp_reference, 'fuselage_wet_ft2')
                val = obj.openvsp_reference.fuselage_wet_ft2;
                return
            end
            % --- Projected TOP (plan) area of nose, cabin, cone ---
            A_top = 0.5 * obj.w_fus * obj.l_nose ...
                + obj.w_fus * obj.l_cabin ...
                + 0.5 * (obj.w_fus + obj.w_cone_end) * obj.l_cone;

            % --- Projected SIDE area of nose, cabin, cone ---
            A_side = 0.5 * obj.h_fus * obj.l_nose ...
                + obj.h_fus * obj.l_cabin ...
                + 0.5 * (obj.h_fus + obj.h_cone_end) * obj.l_cone;

            % --- Base Raymer formula with a minor correction factor (e.g., ~1.05-1.10) 
            %     to account for hull bottom curvature, step recess, and chines ---
            hull_wetted_multiplier = 1.05; 
            val = hull_wetted_multiplier * 3.4 * (A_top + A_side) / 2;
            disp("Geometry Val = " + val);
        end

        %% ---------------- Nacelles ----------------
        function val = get.l_engine(obj)
            bhp = obj.prop.P_engine;
            val = obj.prop.k_L_engine * ...
                bhp .^ obj.prop.n_L_engine;
        end

        function val = get.l_nacelle(obj)
            if isfield(obj.openvsp_reference, 'nacelle_length_ft')
                val = obj.openvsp_reference.nacelle_length_ft;
                return
            end
            val = obj.k_nacelle_length * obj.l_engine;
        end

        function val = get.S_wet_nacelle(obj)
            if isfield(obj.openvsp_reference, 'nacelle_wet_ft2')
                val = obj.openvsp_reference.nacelle_wet_ft2;
                return
            end
            val = obj.prop.n_motors * pi * obj.d_nacelle * obj.l_nacelle;
        end


        %% ---------------- Wetted areas ----------------

        function val = get.S_wet_wing(obj)
            if isfield(obj.openvsp_reference, 'wing_wet_ft2')
                val = obj.openvsp_reference.wing_wet_ft2 * obj.S_ref / obj.openvsp_reference.wing_area_ft2;
                return
            end
            val = TtpaGeom.wetted_from_exposed(obj.S_exposed_wing, obj.tc_mean);
        end

        function val = get.S_wet_v_tail(obj)
            if isfield(obj.openvsp_reference, 'tail_wet_ft2')
                val = obj.openvsp_reference.tail_wet_ft2 * obj.S_ref / obj.openvsp_reference.wing_area_ft2;
                return
            end
            val = TtpaGeom.wetted_from_exposed(obj.S_v_tail, obj.tc_v_tail);
        end

        function val = get.S_wet_wingtip_float(obj)
            if isfield(obj.openvsp_reference, 'float_wet_each_ft2')
                val = obj.openvsp_reference.float_wet_each_ft2;
                return
            end
            % Each wingtip float approximated as a cylinder
            d_avg = 0.5*(obj.w_wingtip_float + obj.h_wingtip_float);
            val = pi*d_avg*obj.l_wingtip_float;
        end

        function val = get.S_float_struts(obj)
            val = 0;
            if isfield(obj.openvsp_reference, 'float_strut_area_ft2')
                val = obj.openvsp_reference.float_strut_area_ft2;
            end
        end

        function val = get.S_wet_float_struts(obj)
            val = 0;
            if isfield(obj.openvsp_reference, 'float_strut_wet_ft2')
                val = obj.openvsp_reference.float_strut_wet_ft2;
            end
        end

        function val = get.S_wet_tail(obj)
            if isempty(obj.horizontal_tail)
                val = obj.S_wet_v_tail;
                return
            end
            r = obj.openvsp_reference;
            val = r.horizontal_tail_wet_ft2 + r.vertical_tail_wet_ft2;
        end

        function val = get.S_wet(obj)
        %GET.S_WET  Total wetted area [ft^2].
        val = obj.S_wet_wing + obj.S_wet_tail + ...
            obj.S_wet_fuselage + 2*obj.S_wet_wingtip_float + obj.S_wet_nacelle + obj.S_wet_float_struts;
        end

        function val = get.S_wet_over_S_ref(obj)
        %GET.S_WET_OVER_S_REF  Wetted-area ratio [-].
            val = obj.S_wet / obj.S_ref;
        end

        %% ---------------- Post-sizing check ----------------

        function [V_ft3] = wing_fuel_volume(obj)
            tau = obj.tc_tip / obj.tc_root;
            V_ft3 = 0.54 * obj.S_ref^2 / obj.b * obj.tc_root ...
                * (1 + obj.taper * sqrt(tau) + tau * obj.taper^2) ...
                / (1 + obj.taper)^2;
        end

    end


    methods (Static)

        function y = compute_y_mac(b, lambda)
        %COMPUTE_Y_MAC  Spanwise station of the MAC [ft].
        %       y_mac = b (1 + 2 lambda) / ( 6 (1 + lambda) )
        %   Standard straight-tapered-planform identity. For a vertical
        %   tail, which is a single panel, double the result - see
        %   get.y_MAC_vt.
            arguments
                b      (1,1) double {mustBePositive}
                lambda (1,1) double {mustBeNonnegative}
            end
            y = b * (1 + 2*lambda) / (6 * (1 + lambda));
        end

        function S_wet = wetted_from_exposed(S_exposed, tc)
        %WETTED_FROM_EXPOSED  Wetted area of a lifting surface [ft^2].
        %       [Raymer Eq. 7.11]  t/c < 0.05 :  S_wet = 2.003 S_exposed
        %       [Raymer Eq. 7.12]  t/c > 0.05 :  S_wet = S_exposed
        %                                                * (1.977 + 0.52 t/c)
            arguments
                S_exposed (1,1) double
                tc        (1,1) double {mustBeNonnegative}
            end
            if tc < 0.05
                S_wet = 2.003 * S_exposed;
            else
                S_wet = S_exposed * (1.977 + 0.52 * tc);
            end
        end

    end

end

