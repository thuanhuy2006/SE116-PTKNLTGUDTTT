"""
Giá Chuông Xích (~4.6 x 1.6 x 5.2 m) – chuông sắt nặng chụp kín 1 cọc cộng hưởng của Ấn 3.
Bắn Súng vào BIA trên trụ bên phải → khóa xích vỡ → quả đối trọng rơi → chuông bị kéo lên, lộ cọc.
Chuông đặt cùng gốc với cọc (x = 0); giá đỡ 2 trụ hai bên, ròng rọc trên xà ngay trên chuông.
Quy ước kit: +Z lên, mặt trước +Y, đáy z = 0.
Object con (Godot điều khiển riêng):
  - Gantry       : 2 trụ đá + xà sắt + giá ròng rọc
  - Pulley/Pulley2: 2 bánh ròng rọc (gốc ở trục – xoay quanh trục Y Blender khi kéo)
  - Bell         : chuông sắt chụp cọc (gốc ở đáy chuông – nâng lên theo Z)
  - BellChain    : xích từ đỉnh chuông lên ròng rọc
  - WeightChain  : xích từ ròng rọc xuống đối trọng (bên phải)
  - Counterweight: khối đối trọng treo ở trụ phải (rơi xuống khi khóa vỡ)
  - ChainLock    : khóa kẹp xích vào trụ phải (vỡ khi bia bị bắn)
  - Target       : bia tròn trên trụ phải – mặt trước +Y (bắn bằng Súng)
"""
import math
import os
import sys

import bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U

POST_X = 2.0
BEAM_Z = 4.6
PULLEY_Z = BEAM_Z - 0.55
PULLEY_R = 0.36
P1_X = PULLEY_R      # ròng rọc trên chuông (xích chuông thả thẳng xuống tâm)
P2_X = POST_X - 0.95  # ròng rọc đầu xà phải
WEIGHT_Z = 2.35       # tâm đối trọng khi đang bị khóa
BELL_H = 2.45


def main():
    U.reset_scene()

    m_stone = U.make_textured_material("BellStone", "stone_wall_albedo.png", tint=(0.92, 0.9, 0.88, 1.0), roughness=0.86)
    m_basalt = U.make_textured_material("BellBasalt", "cooled_basalt_albedo.png", tint=(0.84, 0.86, 0.9, 1.0), roughness=0.9)
    m_iron = U.make_solid_material("BellIron", color=(0.21, 0.22, 0.26, 1.0), roughness=0.45, metallic=0.85)
    m_bronze = U.make_solid_material("BellBronze", color=(0.70, 0.49, 0.22, 1.0), roughness=0.36, metallic=0.85)
    m_rust = U.make_solid_material("BellRust", color=(0.36, 0.20, 0.12, 1.0), roughness=0.75, metallic=0.4)
    m_white = U.make_solid_material("TargetWhite", color=(0.9, 0.86, 0.78, 1.0), roughness=0.7)
    m_red = U.make_solid_material("TargetRed", color=(0.78, 0.12, 0.08, 1.0), roughness=0.6)
    m_lock = U.make_solid_material(
        "LockCrystal", color=(0.62, 0.25, 0.95, 1.0), roughness=0.25,
        emission_color=(0.58, 0.2, 1.0, 1.0), emission_strength=1.8,
    )

    # --- Giá: 2 trụ đá + xà sắt ---
    bg = bmesh.new()
    for sx in (-1.0, 1.0):
        U.add_box(bg, (0.95, 0.95, 0.45), (sx * POST_X, 0, 0.225), bevel=0.04, mat_idx=1)
        U.add_prism(bg, 4, 0.5, 0.42, BEAM_Z - 0.2, (sx * POST_X, 0, 0.45), (0, 0, 45.0), bevel=0.03, mat_idx=0)
        U.add_box(bg, (0.75, 0.75, 0.3), (sx * POST_X, 0, BEAM_Z + 0.05), bevel=0.03, mat_idx=1)
        U.add_box(bg, (0.7, 0.7, 0.16), (sx * POST_X, 0, 1.6), bevel=0.02, mat_idx=3)
    U.add_box(bg, (POST_X * 2 + 0.9, 0.42, 0.42), (0, 0, BEAM_Z + 0.32), bevel=0.04, mat_idx=2)
    # Giá treo 2 ròng rọc (má sắt): R1 trên chuông, R2 ở đầu xà sát trụ phải
    for px in (P1_X, P2_X):
        for sy in (-1.0, 1.0):
            U.add_box(bg, (0.16, 0.08, 0.72), (px, sy * 0.16, PULLEY_Z + 0.15), bevel=0.01, mat_idx=2)
    # Móc sắt trên mặt trước trụ phải để khóa kẹp đối trọng
    U.add_box(bg, (0.36, 0.42, 0.3), (POST_X - 0.42, 0.24, WEIGHT_Z), bevel=0.02, mat_idx=2)
    U.new_mesh_object("Gantry", bg, [m_stone, m_basalt, m_iron, m_bronze], uv_scale=0.32)

    # --- 2 ròng rọc (gốc ở trục) ---
    for name, px in (("Pulley", P1_X), ("Pulley2", P2_X)):
        bp = bmesh.new()
        U.add_prism(bp, 12, PULLEY_R, PULLEY_R, 0.16, (0, -0.08, 0), (-90.0, 0, 0), bevel=0.01, mat_idx=0)
        U.add_prism(bp, 8, 0.12, 0.12, 0.34, (0, -0.17, 0), (-90.0, 0, 0), mat_idx=1)
        ob = U.new_mesh_object(name, bp, [m_iron, m_bronze], uv_scale=0.5)
        ob.location = Vector((px, 0.0, PULLEY_Z))

    # --- Chuông sắt (gốc ở đáy) ---
    bb = bmesh.new()
    U.add_prism(bb, 12, 1.05, 0.95, 0.25, (0, 0, 0), bevel=0.03, mat_idx=1)            # vành loe
    U.add_prism(bb, 12, 0.95, 0.72, 1.55, (0, 0, 0.25), bevel=0.03, mat_idx=0)        # thân
    U.add_prism(bb, 12, 0.72, 0.32, 0.5, (0, 0, 1.8), bevel=0.03, mat_idx=0)          # vai
    U.add_prism(bb, 8, 0.2, 0.16, 0.2, (0, 0, 2.3), mat_idx=1)                       # núm
    U.add_prism(bb, 12, 0.88, 0.88, 0.14, (0, 0, 1.0), mat_idx=1)                    # đai giữa
    for i in range(6):
        a = 2 * math.pi * i / 6
        U.add_box(bb, (0.12, 0.12, 1.3), (math.cos(a) * 0.86, math.sin(a) * 0.86, 0.95), (0, 0, math.degrees(a)), mat_idx=2)
    U.new_mesh_object("Bell", bb, [m_iron, m_bronze, m_rust], uv_scale=0.4)

    # --- Xích: chuông → R1 ; R1 → R2 (chạy ngang trên đỉnh 2 ròng rọc) ; R2 → đối trọng ---
    bc = bmesh.new()
    U.add_chain(bc, (P1_X - PULLEY_R, 0, BELL_H + 0.1), (P1_X - PULLEY_R, 0, PULLEY_Z), link_len=0.3, thick=0.04)
    U.new_mesh_object("BellChain", bc, [m_iron], uv_scale=0.5)
    bw = bmesh.new()
    U.add_chain(bw, (P1_X, 0, PULLEY_Z + PULLEY_R), (P2_X, 0, PULLEY_Z + PULLEY_R), link_len=0.3, thick=0.04)
    U.add_chain(bw, (P2_X + PULLEY_R, 0, PULLEY_Z), (P2_X + PULLEY_R, 0, WEIGHT_Z + 0.55), link_len=0.3, thick=0.04)
    U.new_mesh_object("WeightChain", bw, [m_iron], uv_scale=0.5)

    # --- Đối trọng treo sát trụ phải ---
    bwt = bmesh.new()
    wx = P2_X + PULLEY_R
    U.add_box(bwt, (0.62, 0.56, 0.85), (wx, 0, WEIGHT_Z), bevel=0.05, mat_idx=0)
    U.add_box(bwt, (0.68, 0.62, 0.13), (wx, 0, WEIGHT_Z + 0.46), bevel=0.02, mat_idx=1)
    U.new_mesh_object("Counterweight", bwt, [m_basalt, m_iron], uv_scale=0.4)

    # --- Khóa kẹp: tinh thể tím (của bọn xâm chiếm) gắn đối trọng vào móc trên trụ ---
    bl = bmesh.new()
    U.add_faceted_rock(bl, (0.26, 0.22, 0.3), (POST_X - 0.42, 0.42, WEIGHT_Z), subdiv=1, jitter=0.15, seed=9, flatten_bottom=False)
    U.add_segment(bl, (POST_X - 0.42, 0.42, WEIGHT_Z), (wx + 0.2, 0.3, WEIGHT_Z), 0.07, 0.05, 5)
    U.new_mesh_object("ChainLock", bl, [m_lock], uv_scale=0.5)

    # --- Bia: đĩa tròn đỏ trắng gắn mặt trước trụ phải ---
    bt = bmesh.new()
    tz = 3.45
    ty = 0.5
    U.add_prism(bt, 16, 0.6, 0.6, 0.1, (POST_X, ty, tz), (-90.0, 0, 0), mat_idx=2)
    U.add_prism(bt, 16, 0.52, 0.52, 0.05, (POST_X, ty + 0.1, tz), (-90.0, 0, 0), mat_idx=0)
    U.add_prism(bt, 16, 0.36, 0.36, 0.05, (POST_X, ty + 0.13, tz), (-90.0, 0, 0), mat_idx=1)
    U.add_prism(bt, 16, 0.2, 0.2, 0.05, (POST_X, ty + 0.16, tz), (-90.0, 0, 0), mat_idx=0)
    U.add_prism(bt, 16, 0.08, 0.08, 0.05, (POST_X, ty + 0.19, tz), (-90.0, 0, 0), mat_idx=1)
    U.add_box(bt, (0.18, 0.3, 0.18), (POST_X, 0.32, tz), mat_idx=2)
    U.new_mesh_object("Target", bt, [m_white, m_red, m_iron], uv_scale=0.5)

    U.finalize_and_export(HERE, "mountain_chain_bell", ground_z=False)


if __name__ == "__main__":
    main()
