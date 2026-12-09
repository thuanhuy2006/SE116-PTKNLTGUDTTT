"""
Đống Tro Núi Lửa (~4.4 x 4.2 x 2.7 m) – vùi kín 1 cọc cộng hưởng của Ấn 2, thổi Quạt thì tro bay tung (Godot xẹp gò + hạt tro).
Đặt cùng gốc với cọc (cọc cao 1.95 m nằm lọt trong gò). Không dùng cát (không hợp bối cảnh núi lửa).
Gò tro sụt thành bậc, chân loang thành các lưỡi tro; rãnh xói sẫm chạy dọc sườn; vỏ tro nguội sáng màu trên cao;
miệng lõm trên đỉnh còn than đỏ; khe nứt than hồng lộ trên sườn; khúc gỗ cháy dở, đá bọt và đá bazan vùi ở chân.
Quy ước kit: +Z lên, mặt trước +Y, đáy z = 0.
Object con:
  - Mound    : gò tro (thân, bậc sụt, lưỡi tro chân gò, rãnh xói, vỏ tro sáng, vành miệng) – Godot xẹp / thu nhỏ khi bị thổi
  - Charcoal : khúc gỗ cháy dở + than vụn + đá bọt đen vùi trong tro (bay theo tro)
  - Embers   : lòng miệng than, khe nứt than hồng trên sườn, đốm than, đầu gỗ còn cháy (material AshEmber – tắt dần khi tro bay)
  - Rocks    : đá bazan + đá bọt nằm quanh chân gò (ở lại sau khi tro bay)
"""
import math
import os
import random
import sys

import bmesh
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import mountain_kit_utils as U

R_BODY = 1.75      # bán kính thân gò
H_TOP = 2.55       # đỉnh gò (vành miệng)


def surf(r: float, a: float = 0.0) -> float:
    """Độ cao mặt gò ở bán kính r, góc a: 3 bậc sụt + gợn theo góc."""
    wob = 1.0 + 0.06 * math.sin(a * 3.0 + 0.7) + 0.04 * math.sin(a * 5.0 + 2.1)
    rr = r / wob
    if rr >= 2.2:
        return 0.0
    # sườn dưới thoải (chân loang) → bậc giữa → chóp
    z = 0.42 * max(0.0, 1.0 - (rr / 2.2) ** 2)
    if rr < R_BODY:
        z = max(z, 0.35 + 1.15 * math.sqrt(max(0.0, 1.0 - (rr / R_BODY) ** 2)))
    if rr < 1.15:
        z = max(z, 1.45 + 0.8 * math.sqrt(max(0.0, 1.0 - (rr / 1.15) ** 2)))
    if rr < 0.62:
        z = max(z, H_TOP - 0.25 * (rr / 0.62) ** 2) if rr > 0.32 else H_TOP - 0.35  # lõm miệng
    return z


def pt(r: float, a: float, dz: float = 0.0) -> Vector:
    return Vector((math.cos(a) * r, math.sin(a) * r, surf(r, a) + dz))


def main():
    U.reset_scene()
    rng = random.Random(77)

    m_ash = U.make_solid_material("VolcanicAsh", color=(0.31, 0.30, 0.30, 1.0), roughness=0.97)
    m_ash_d = U.make_solid_material("VolcanicAshDark", color=(0.16, 0.155, 0.155, 1.0), roughness=0.97)
    m_ash_l = U.make_solid_material("VolcanicAshLight", color=(0.47, 0.46, 0.45, 1.0), roughness=0.97)
    m_ash_w = U.make_solid_material("VolcanicAshWarm", color=(0.37, 0.31, 0.28, 1.0), roughness=0.97)
    m_char = U.make_solid_material("Charcoal", color=(0.07, 0.06, 0.06, 1.0), roughness=0.8)
    m_wood = U.make_solid_material("CharredWood", color=(0.16, 0.11, 0.08, 1.0), roughness=0.85)
    m_pumice = U.make_solid_material("Pumice", color=(0.55, 0.52, 0.49, 1.0), roughness=0.95)
    m_basalt = U.make_textured_material("AshBasalt", "cooled_basalt_albedo.png", tint=(0.8, 0.82, 0.86, 1.0), roughness=0.9)
    m_ember = U.make_solid_material(
        "AshEmber", color=(1.0, 0.2, 0.03, 1.0), roughness=0.4,
        emission_color=(1.0, 0.16, 0.02, 1.0), emission_strength=1.5,
    )

    # ---------------- Mound ----------------
    bm = bmesh.new()
    # 3 tầng thân (to → nhỏ) – mặt vát
    U.add_faceted_rock(bm, (1.85, 1.75, 1.15), (0.0, 0.0, 0.35), subdiv=3, jitter=0.06, seed=1, flatten_bottom=True, mat_idx=0)
    U.add_faceted_rock(bm, (1.22, 1.15, 0.85), (0.05, -0.04, 1.45), subdiv=3, jitter=0.07, seed=2, flatten_bottom=True, mat_idx=0)
    # vành miệng: vòng cục tro sáng quanh lõm đỉnh
    for i in range(9):
        a = math.tau * i / 9 + rng.uniform(-0.15, 0.15)
        U.add_faceted_rock(bm, (0.24, 0.21, 0.12), tuple(pt(0.5, a, -0.06)), subdiv=1, jitter=0.2, seed=300 + i, flatten_bottom=False, mat_idx=2 if i % 3 == 0 else 0)
    # bậc sụt: gờ tro chạy vòng quanh thân ở 2 tầng (cục dẹt nối nhau, xen sáng / thường)
    for ring, (r, n, sz) in enumerate(((1.62, 18, (0.4, 0.3, 0.11)), (1.1, 12, (0.34, 0.26, 0.1)))):
        for i in range(n):
            a = math.tau * i / n + rng.uniform(-0.1, 0.1)
            if rng.random() < 0.2:
                continue  # chỗ sạt đứt gờ
            U.add_faceted_rock(bm, sz, tuple(pt(r, a, -0.05)), subdiv=1, jitter=0.22, seed=100 + ring * 40 + i,
                               flatten_bottom=True, mat_idx=2 if (i + ring) % 5 == 0 else (3 if i % 4 == 1 else 0))
    # lưỡi tro loang ở chân (dẹt, dài theo hướng tỏa ra), xen tro ấm
    for i in range(11):
        a = math.tau * i / 11 + rng.uniform(-0.18, 0.18)
        r = rng.uniform(1.75, 2.15)
        c = Vector((math.cos(a) * r, math.sin(a) * r, 0.1))
        faces = U.add_faceted_rock(bm, (rng.uniform(0.55, 0.8), rng.uniform(0.35, 0.5), rng.uniform(0.14, 0.24)), tuple(c),
                                   subdiv=2, jitter=0.12, seed=10 + i, flatten_bottom=True, mat_idx=3 if i % 3 == 0 else 0)
        # xoay lưỡi cho trục dài chĩa ra ngoài
        rot = Matrix.Rotation(a, 3, "Z")
        for v in {v for f in faces for v in f.verts}:
            v.co = c + rot @ (v.co - c)
    # rãnh xói sẫm: dải tro sẫm chảy từ vành xuống chân, dẹt sát mặt gò
    for i in range(7):
        a0 = math.tau * i / 7 + 0.35 + rng.uniform(-0.12, 0.12)
        steps = 7
        prev = None
        for k in range(steps + 1):
            t = k / steps
            r = 0.55 + t * 1.5
            a = a0 + math.sin(t * 3.0 + i) * 0.08
            p = pt(r, a, 0.01)
            if prev is not None:
                U.add_segment(bm, prev, p, 0.07 * (1.0 - t * 0.4), 0.07 * (1.0 - (t + 1.0 / steps) * 0.4), 4, 1)
            prev = p
    # vỏ tro nguội sáng: mảng dẹt rải trên nửa trên
    for i in range(12):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.6, 1.35)
        U.add_faceted_rock(bm, (0.26, 0.22, 0.05), tuple(pt(r, a, -0.015)), subdiv=1, jitter=0.25, seed=500 + i, flatten_bottom=False, mat_idx=2 if i % 2 else 3)
    # cục tro vón nhỏ lấm tấm (sẫm / ấm) – chi tiết bề mặt
    for i in range(40):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.4, 2.0)
        sz = rng.uniform(0.07, 0.13)
        U.add_faceted_rock(bm, (sz, sz * 0.9, sz * 0.6), tuple(pt(r, a, 0.0)), subdiv=1, jitter=0.3, seed=900 + i,
                           flatten_bottom=False, mat_idx=1 if i % 3 else 3)
    U.new_mesh_object("Mound", bm, [m_ash, m_ash_d, m_ash_l, m_ash_w], uv_scale=0.4)

    # ---------------- Charcoal ----------------
    bc = bmesh.new()
    logs = []
    for i, (a, r, ln, rad) in enumerate(((0.6, 1.25, 1.4, 0.15), (2.5, 1.45, 1.1, 0.12), (4.3, 1.05, 0.9, 0.11), (5.4, 1.7, 0.8, 0.1))):
        base = pt(r, a, -0.12)
        out = Vector((math.cos(a + rng.uniform(-0.6, 0.6)), math.sin(a + rng.uniform(-0.6, 0.6)), rng.uniform(0.15, 0.55))).normalized()
        tip = base + out * ln * 0.55
        tail = base - out * ln * 0.45
        U.add_segment(bc, tail, tip, rad, rad * 0.8, 6, 0)
        # mấu cành gãy
        side = out.cross(Vector((0, 0, 1))).normalized()
        mid = base.lerp(tip, 0.4)
        U.add_segment(bc, mid, mid + (side * 0.25 + out * 0.1 + Vector((0, 0, 0.1))), rad * 0.45, rad * 0.2, 5, 0)
        logs.append((tip, out, rad))
    # than vụn trên sườn
    for i in range(10):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.5, 1.6)
        U.add_faceted_rock(bc, (0.12, 0.1, 0.08), tuple(pt(r, a, 0.02)), subdiv=1, jitter=0.3, seed=40 + i, flatten_bottom=False, mat_idx=1)
    # đá bọt đen nửa vùi
    for i in range(6):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.9, 1.7)
        U.add_faceted_rock(bc, (0.2, 0.18, 0.15), tuple(pt(r, a, -0.04)), subdiv=1, jitter=0.28, seed=60 + i, flatten_bottom=False, mat_idx=1)
    U.new_mesh_object("Charcoal", bc, [m_wood, m_char], uv_scale=0.5)

    # ---------------- Embers ----------------
    be = bmesh.new()
    # lòng miệng than đỏ
    U.add_faceted_rock(be, (0.36, 0.32, 0.06), (0.0, 0.0, 2.33), subdiv=2, jitter=0.15, seed=99, flatten_bottom=False)
    # khe nứt than hồng ngoằn ngoèo trên sườn (giữa các rãnh xói)
    for i in range(5):
        a0 = math.tau * i / 5 + 0.9 + rng.uniform(-0.2, 0.2)
        prev = None
        for k in range(6):
            t = k / 5
            r = 0.6 + t * 0.9
            a = a0 + (0.07 if k % 2 else -0.07)
            p = pt(r, a, 0.015)
            if prev is not None:
                U.add_segment(be, prev, p, 0.04, 0.03, 4)
            prev = p
    # đốm than lấm tấm
    for i in range(26):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(0.3, 1.8)
        U.add_faceted_rock(be, (0.07, 0.07, 0.04), tuple(pt(r, a, 0.0)), subdiv=1, jitter=0.25, seed=600 + i, flatten_bottom=False)
    # đầu khúc gỗ còn cháy
    for tip, out, rad in logs[:3]:
        U.add_segment(be, tip - out * 0.03, tip + out * 0.03, rad * 0.85, rad * 0.65, 6)
    U.new_mesh_object("Embers", be, [m_ember], uv_scale=0.5)

    # ---------------- Rocks (ở lại) ----------------
    br = bmesh.new()
    for i, (a, r, s) in enumerate(((0.2, 2.4, 0.3), (1.7, 2.5, 0.22), (2.9, 2.35, 0.34), (3.9, 2.55, 0.2), (4.9, 2.4, 0.26), (5.8, 2.6, 0.18))):
        c = (math.cos(a) * r, math.sin(a) * r, s * 0.35)
        U.add_faceted_rock(br, (s * 1.2, s, s * 0.8), c, subdiv=1, jitter=0.22, seed=700 + i, flatten_bottom=True, mat_idx=0)
    for i in range(7):
        a = rng.uniform(0, math.tau)
        r = rng.uniform(2.1, 2.7)
        s = rng.uniform(0.1, 0.18)
        U.add_faceted_rock(br, (s, s * 0.9, s * 0.75), (math.cos(a) * r, math.sin(a) * r, s * 0.4), subdiv=1, jitter=0.3, seed=800 + i, flatten_bottom=True, mat_idx=1)
    U.new_mesh_object("Rocks", br, [m_basalt, m_pumice], uv_scale=0.4)

    U.finalize_and_export(HERE, "mountain_ash_heap", ground_z=False)


if __name__ == "__main__":
    main()
