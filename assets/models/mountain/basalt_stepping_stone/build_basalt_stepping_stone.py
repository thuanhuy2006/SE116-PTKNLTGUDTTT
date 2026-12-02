"""
7. Basalt Stepping Stone (~2.8 x 0.8 x 2.6 m)
Flat-topped fused cluster of dark charcoal hexagonal basalt columns for crisp lava parkour footing.
"""
import os
import sys
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U


def main():
    U.reset_scene()
    m_basalt = U.make_textured_material("CooledBasalt", "cooled_basalt_albedo.png", tint=(0.92, 0.94, 1.00, 1.0), roughness=0.86)
    m_ember = U.make_solid_material("BasaltHeatRim", color=(0.85, 0.32, 0.08, 1.0), roughness=0.6, emission_color=(1.0, 0.32, 0.05, 1.0), emission_strength=0.9)

    bm = bmesh.new()
    # Central wide flat hexagonal basalt platform
    U.add_prism(bm, sides=6, r_bot=1.18, r_top=1.08, height=0.80, center_bot=(0.0, 0.0, 0.0), bevel=0.04, mat_idx=0)
    # 5 interlocking peripheral basalt columns slightly lower for natural silhouette
    specs = [
        (-0.85, -0.52, 0.54, 0.68),
        (0.86, -0.46, 0.56, 0.72),
        (-0.78, 0.58, 0.52, 0.66),
        (0.80, 0.54, 0.55, 0.70),
        (0.05, 0.92, 0.48, 0.62),
    ]
    for px, py, rad, h in specs:
        U.add_prism(bm, sides=6, r_bot=rad * 1.08, r_top=rad, height=h, center_bot=(px, py, 0.0), bevel=0.03, mat_idx=0)
    # Faint warm magma heat glow ring right at water line bottom
    U.add_prism(bm, sides=6, r_bot=1.22, r_top=1.20, height=0.10, center_bot=(0.0, 0.0, 0.0), mat_idx=1)

    U.new_mesh_object("BasaltSteppingStone", bm, [m_basalt, m_ember], uv_scale=0.45)
    U.finalize_and_export(HERE, "basalt_stepping_stone")


if __name__ == "__main__":
    main()
