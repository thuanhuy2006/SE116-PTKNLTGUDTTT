"""
Màn Dây Leo Hốc Cây (~3.6 x 0.7 x 3.9 m) – rủ kín miệng hốc cây cổ thụ (entities/objects/trees/ancient_tree.tscn),
che cọc cộng hưởng của Ấn 1 nằm trong hốc. Chém Kiếm thì màn dây đứt rơi, lộ cọc.
Khớp viền vòm (ống vỏ cây quanh miệng hốc) của gnarled_tree_builder.gd: nửa elip rộng 2 x 1.63 m, đỉnh cao 3.78 m
(tâm elip thấp hơn mặt đất 0.3 m: ARCH_W 1.6 / ARCH_H 4.0 x 1.02, lệch -0.3); mặt trước viền ở ~0.3 m trước miệng.
Gốc = giữa miệng hốc ngang mặt đất. Đặt trong Godot: vị trí cây + (0.25, 0, 2.66) theo hướng cây, quay thêm 180°
(mặt trước +Y Blender quay về phía camera như mọi model kit).
Quy ước kit: +Z lên, mặt trước +Y, đáy z = 0.
Object con:
  - Crown   : bó dây leo to bám quanh mép vòm + chùm lá (giữ lại sau khi chém – Godot làm héo màu)
  - Curtain : các sợi dây leo rủ kín miệng hốc + lá (đứt rơi khi chém)
  - Blooms  : chùm hoa nhỏ trên màn dây (rơi theo Curtain)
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

ARCH_HW = 1.63      # nửa bề rộng vòm
ARCH_TOP = 4.08     # bán trục đứng của elip vòm (đỉnh vòm = ARCH_CZ + ARCH_TOP = 3.78)
ARCH_CZ = -0.3      # tâm elip (dưới mặt đất)


def arch_z(x: float) -> float:
    """Độ cao mép vòm ở hoành độ x (0 nếu ngoài vòm)."""
    t = x / ARCH_HW
    if abs(t) >= 1.0:
        return 0.0
    return ARCH_CZ + ARCH_TOP * math.sqrt(1.0 - t * t)


def add_leaf(bm, pos: Vector, normal: Vector, up: Vector, length: float, width: float, mat_idx: int) -> None:
    """Lá hình thoi gập gân giữa (4 đỉnh, 2 tam giác mỗi nửa)."""
    n = normal.normalized()
    u = (up - n * up.dot(n)).normalized()
    s = u.cross(n).normalized()
    base = pos
    tip = pos + u * length
    mid = pos + u * (length * 0.45)
    left = mid - s * width * 0.5 - n * width * 0.12
    right = mid + s * width * 0.5 - n * width * 0.12
    rib = mid + n * width * 0.08
    vs = [bm.verts.new(p) for p in (base, left, tip, right, rib)]
    for a, b, c in ((0, 1, 4), (1, 2, 4), (0, 4, 3), (4, 2, 3)):
        f = bm.faces.new((vs[a], vs[b], vs[c]))
        f.material_index = mat_idx


def strand(bm, rng, x0: float, y0: float, top: float, bottom: float, r: float, leaves_bm, leaf_mats, leaf_step=0.17):
    """1 sợi dây rủ: các đoạn nối nhau, lắc nhẹ, kèm lá so le."""
    n = max(3, int((top - bottom) / 0.3))
    pts = []
    phase = rng.uniform(0, math.tau)
    amp = rng.uniform(0.03, 0.09)
    for i in range(n + 1):
        t = i / n
        z = top - (top - bottom) * t
        pts.append(Vector((x0 + math.sin(phase + t * 5.0) * amp * t, y0 + t * rng.uniform(0.0, 0.08), z)))
    for i in range(n):
        U.add_segment(bm, pts[i], pts[i + 1], r * (1.0 - 0.45 * i / n), r * (1.0 - 0.45 * (i + 1) / n), 5, 0)
    # lá dọc sợi
    d = 0.08
    side = 1.0
    while d < (top - bottom) - 0.05:
        t = d / (top - bottom)
        p = pts[0].lerp(pts[-1], t)
        p.x += math.sin(phase + t * 5.0) * amp * t
        side = -side
        out = Vector((side * rng.uniform(0.5, 1.0), rng.uniform(0.6, 1.4), rng.uniform(-0.6, 0.1)))
        L = rng.uniform(0.2, 0.32)
        add_leaf(leaves_bm, p, Vector((side * 0.3, 1.0, 0.2)) + Vector((rng.uniform(-0.3, 0.3), 0, 0)), out, L, L * 0.62,
                 leaf_mats[rng.randrange(len(leaf_mats))])
        d += leaf_step * rng.uniform(0.7, 1.25)


def main():
    U.reset_scene()
    rng = random.Random(23)

    m_vine = U.make_solid_material("HollowVine", color=(0.27, 0.21, 0.13, 1.0), roughness=0.85)
    m_leaf = U.make_solid_material("HollowLeaf", color=(0.17, 0.33, 0.13, 1.0), roughness=0.8)
    m_leaf_l = U.make_solid_material("HollowLeafLight", color=(0.35, 0.50, 0.19, 1.0), roughness=0.8)
    m_leaf_d = U.make_solid_material("HollowLeafDark", color=(0.10, 0.22, 0.11, 1.0), roughness=0.8)
    m_bloom = U.make_solid_material(
        "HollowBloom", color=(0.74, 0.62, 0.92, 1.0), roughness=0.5,
        emission_color=(0.6, 0.45, 0.9, 1.0), emission_strength=0.35,
    )

    # --- Crown: bó dây to men theo mép vòm (2 sợi xoắn) + chùm lá dày phủ mép ---
    bc = bmesh.new()
    arch_pts = []
    steps = 26
    for k in range(steps + 1):
        th = math.pi * k / steps
        arch_pts.append(Vector((math.cos(th) * ARCH_HW, 0.3, ARCH_CZ + math.sin(th) * ARCH_TOP * 1.0)))
    for strand_i, (off, rr) in enumerate(((0.0, 0.085), (math.pi, 0.065), (math.pi * 0.5, 0.05))):
        prev = None
        for k, p in enumerate(arch_pts):
            if p.z < 0.05:
                prev = None
                continue
            q = p + Vector((0, math.cos(k * 1.1 + off) * 0.07, math.sin(k * 1.1 + off) * 0.07))
            if prev is not None:
                U.add_segment(bc, prev, q, rr, rr, 5, 0)
            prev = q
    # chùm lá dọc mép vòm
    for k in range(3, steps - 2):
        p = arch_pts[k]
        for j in range(5):
            out = Vector((rng.uniform(-1, 1), rng.uniform(0.3, 1.2), rng.uniform(-0.8, 0.8)))
            L = rng.uniform(0.24, 0.36)
            add_leaf(bc, p + Vector((rng.uniform(-0.2, 0.2), rng.uniform(0.0, 0.14), rng.uniform(-0.15, 0.15))),
                     Vector((rng.uniform(-0.4, 0.4), 1.0, 0.3)), out, L, L * 0.62, rng.choice((1, 2, 3)))
    # 2 gốc dây bám xuống chân 2 bên vòm, bò trên đất
    for sx in (-1.0, 1.0):
        a = Vector((sx * ARCH_HW * 1.0, 0.2, 0.6))
        b = Vector((sx * (ARCH_HW + 0.25), 0.35, 0.05))
        c = Vector((sx * (ARCH_HW + 0.7), 0.6, 0.03))
        U.add_segment(bc, a, b, 0.08, 0.07, 5, 0)
        U.add_segment(bc, b, c, 0.07, 0.03, 5, 0)
        for j in range(6):
            p = a.lerp(c, j / 5.0)
            add_leaf(bc, p, Vector((0, 0.6, 1.0)), Vector((rng.uniform(-1, 1), rng.uniform(0.2, 1.0), 0.3)), 0.24, 0.15, rng.choice((1, 2, 3)))
    U.new_mesh_object("Crown", bc, [m_vine, m_leaf, m_leaf_l, m_leaf_d], uv_scale=0.5)

    # --- Curtain: 2 lớp sợi rủ kín miệng vòm ---
    bs = bmesh.new()
    for layer, (y, spacing, r, step) in enumerate(((0.04, 0.2, 0.022, 0.14), (0.14, 0.16, 0.025, 0.12), (0.24, 0.24, 0.03, 0.12))):
        x = -ARCH_HW + 0.12 + layer * 0.07
        while x < ARCH_HW - 0.12:
            top = arch_z(x) - 0.12
            if top > 0.4:
                bottom = rng.uniform(0.0, 0.25) if rng.random() < 0.8 else rng.uniform(0.4, 0.9)
                strand(bs, rng, x + rng.uniform(-0.04, 0.04), y, top, bottom, r * rng.uniform(0.8, 1.2), bs, (1, 2, 3), step)
            x += spacing * rng.uniform(0.7, 1.3)
    U.new_mesh_object("Curtain", bs, [m_vine, m_leaf, m_leaf_l, m_leaf_d], uv_scale=0.5)

    # --- Blooms: chùm hoa nhỏ xanh nhạt (5 cánh) rải trên màn ---
    bb = bmesh.new()
    for i in range(10):
        x = rng.uniform(-ARCH_HW * 0.8, ARCH_HW * 0.8)
        z = rng.uniform(0.5, arch_z(x) - 0.3)
        c = Vector((x, 0.36, z))
        for k in range(5):
            a = math.tau * k / 5
            U.add_segment(bb, c, c + Vector((math.cos(a) * 0.065, 0.03, math.sin(a) * 0.065)), 0.03, 0.0, 4)
    U.new_mesh_object("Blooms", bb, [m_bloom], uv_scale=0.5)

    U.finalize_and_export(HERE, "mountain_hollow_vines", ground_z=False)


if __name__ == "__main__":
    main()
