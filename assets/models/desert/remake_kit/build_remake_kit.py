"""Asset map Sa mạc làm lại (12/2026): bộ xương quái thú khổng lồ + miệng giếng đá cổ.
Chạy: blender -b -P assets/models/desert/remake_kit/build_remake_kit.py [-- ancient_well_rim ancient_well_drift]
Màu nằm ở màu đỉnh (Col): xương ngả nâu sát cát, đá sẫm ở khe. 1 đơn vị = 1 m, gốc ở mặt cát."""
import bpy, bmesh, math, os, random
from mathutils import Vector, Matrix, noise

OUT = os.path.dirname(os.path.abspath(__file__))
BONE, BONE_D, BONE_S = (0.86, 0.79, 0.64), (0.50, 0.39, 0.25), (0.13, 0.09, 0.06)
STONE, STONE_D, STONE_L = (0.72, 0.55, 0.35), (0.34, 0.24, 0.15), (0.86, 0.72, 0.50)


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def rgba(c):
    return tuple(c) + (1.0,)     # lớp màu byte của Blender là sRGB, bộ xuất glTF tự đổi sang tuyến tính


class Kit:
    def __init__(self):
        self.bm = bmesh.new()
        self.col = self.bm.loops.layers.color.new("Col")

    def paint(self, faces, fn):
        for f in faces:
            for lp in f.loops:
                lp[self.col] = rgba(fn(lp.vert.co, f))

    def tube(self, pts, radii, segs, fn, squash=1.0, cap=True, ref=None):
        """Ống theo đường cong: tiết diện `segs` cạnh, bán kính từng điểm."""
        rings = []
        up = Vector((0, 0, 1))
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            s = (ref - t * ref.dot(t)) if ref else t.cross(up)
            s = s.normalized() if s.length > 0.05 else Vector((1, 0, 0))
            u = s.cross(t).normalized()
            rings.append([self.bm.verts.new(p + (s * math.cos(a) * squash + u * math.sin(a)) * radii[i])
                          for a in [2 * math.pi * k / segs for k in range(segs)]])
        fs = []
        for a, b in zip(rings, rings[1:]):
            for k in range(segs):
                fs.append(self.bm.faces.new([a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]]))
        if cap:
            fs.append(self.bm.faces.new(list(reversed(rings[0]))))
            fs.append(self.bm.faces.new(rings[-1]))
        self.paint(fs, fn)
        return fs

    def blob(self, center, size, sub, fn, rough=0.12, seed=0.0, warp=None):
        r = bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=1.0)
        for v in r["verts"]:
            d = 1.0 + rough * noise.noise(v.co * 1.7 + Vector((seed, seed * 2, 0)))
            c = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2])) * d
            if warp:
                c = warp(c)
            v.co = c + Vector(center)
        fs = list({f for v in r["verts"] for f in v.link_faces})
        self.paint(fs, fn)
        return fs

    def block(self, m, size, fn, bev=0.06, jitter=0.03, rng=random):
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        vs = r["verts"]
        for v in vs:
            v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
            v.co += Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))) * jitter
        es = list({e for v in vs for e in v.link_edges})
        rb = bmesh.ops.bevel(self.bm, geom=es, offset=bev, segments=1, affect="EDGES", profile=0.5)
        vs = list({v for f in rb["faces"] for v in f.verts} | {v for v in vs if v.is_valid})
        fs = list({f for v in vs for f in v.link_faces})
        for v in vs:
            v.co = m @ v.co
        self.paint(fs, fn)
        return fs

    def export(self, name, mat):
        me = bpy.data.meshes.new(name)
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        if name.startswith("roof_"):                 # đụn cát trên mái là tấm hở: ép ngửa lên
            for f in self.bm.faces:
                f.normal_update()
                if f.smooth and f.normal.z < 0:
                    f.normal_flip()
        self.bm.to_mesh(me)
        self.bm.free()
        me.color_attributes.active_color_index = 0
        me.color_attributes.render_color_index = 0
        ob = bpy.data.objects.new(name, me)
        bpy.context.collection.objects.link(ob)
        me.materials.append(mat)
        for p in me.polygons:
            p.use_smooth = p.use_smooth if name.startswith("roof_") else name in ("ancient_well_drift", "vortex_floor", "rope_mess", "tatter_snag") or name.startswith("step_deco")
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        path = os.path.join(OUT, name + ".glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                                  export_vertex_color="ACTIVE", export_all_vertex_colors=False)
        print("OK", name, len(me.polygons), "mat", tuple(round(v, 1) for v in ob.dimensions))


def material(name, rough):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Roughness"].default_value = rough
    at = m.node_tree.nodes.new("ShaderNodeVertexColor")
    at.layer_name = "Col"
    m.node_tree.links.new(at.outputs["Color"], b.inputs["Base Color"])
    return m


def bone_col(top=3.5):
    def fn(co, f):
        c = mix(BONE_D, BONE, (co.z + 0.15) / 1.5)
        n = noise.noise(co * 2.3)
        c = mix(c, BONE_D, 0.28 * max(0.0, n))
        return mix(c, (0.97, 0.93, 0.82), max(0.0, (co.z - top * 0.55) / top) * 0.6)
    return fn


def rib(k, base, side, reach, h, r0, cut, rng):
    """Xương sườn: từ sống lưng dưới cát vồng ra ngoài rồi cong chụm lên trên. cut < 1: gãy ngang."""
    n = 13
    pts, rad = [], []
    lean = rng.uniform(-0.25, 0.25)
    for i in range(n):
        t = i / (n - 1) * cut
        a = -0.45 + t * (math.pi * 0.86)
        y = side * (reach * math.sin(max(a, -0.45) * 0.86 + 0.12) ** 1 if a > 0 else reach * (0.12 + a * 0.2))
        z = h * (1 - math.cos(a * 1.02)) * 0.52 - 0.35
        pts.append(Vector((base.x + lean * t * h * 0.35, base.y + y, base.z + z)))
        rad.append(r0 * (1.0 - 0.78 * t ** 1.5) * (1.0 if i else 0.8))
    if cut < 0.98:
        rad[-1] *= 0.75
        pts[-1] += Vector((0.05, 0, 0.12))
    k.tube(pts, rad, 7, bone_col(h), squash=0.78, ref=Vector((1, 0, 0)))


def ribcage(k, rng):
    n = 8
    for i in range(n):
        t = i / (n - 1)
        env = math.sin(math.pi * (0.16 + 0.72 * t)) ** 0.8
        x = -6.4 + 12.8 * t
        sway = 0.35 * math.sin(t * 3.0)
        base = Vector((x, sway, 0))
        for side in (-1, 1):
            cut = 1.0
            if (i, side) in ((1, 1), (4, -1)):
                cut = 0.52
            if (i, side) == (6, 1):
                cut = 0.36
            rib(k, base, side, 2.9 * env, 4.3 * env, 0.37 * (0.75 + 0.35 * env), cut, rng)
    # đốt sống nửa chìm trong cát
    m = 25
    for j in range(m):
        t = j / (m - 1)
        x = -8.6 + 17.2 * t
        y = 0.35 * math.sin((x + 6.4) / 12.8 * 3.0)
        s = 0.62 - 0.30 * abs(t - 0.45) * 1.5
        z = -0.06 + 0.10 * math.sin(j * 1.7)
        k.blob((x, y, z), (0.44 * s / 0.6, 0.66 * s / 0.6, 0.50 * s / 0.6), 1, bone_col(), 0.22, j * 3.1)
        if j % 2 == 0:
            k.tube([Vector((x, y, z + 0.2)), Vector((x - 0.12, y, z + 0.55 * s / 0.6 + 0.25))], [0.15, 0.05], 5, bone_col())


def skull(k):
    """Sọ thú sừng cong, mõm cắm chếch xuống cát, nhìn về -Y (nam sau khi xuất: +Z)."""
    bc = bone_col(2.6)

    def dark(co, f):
        return BONE_S

    def cran(c):
        c.z *= 1.0 if c.z > 0 else 0.6
        c.x *= 1.0 - 0.22 * max(0.0, -c.y / 1.6)
        return c
    k.blob((0, 0.35, 1.35), (1.28, 1.35, 1.05), 3, bc, 0.10, 2.0, cran)
    # mõm thuôn
    pts = [Vector((0, -0.5, 1.30)), Vector((0, -1.3, 1.02)), Vector((0, -2.2, 0.66)), Vector((0, -2.95, 0.34)), Vector((0, -3.3, 0.12))]
    k.tube(pts, [0.98, 0.80, 0.64, 0.56, 0.36], 9, bc, squash=1.02)
    # gờ mày + gò má
    for s in (-1, 1):
        k.tube([Vector((s * 0.25, -0.75, 2.05)), Vector((s * 0.85, -0.78, 2.02)), Vector((s * 1.25, -0.25, 1.70))], [0.20, 0.27, 0.16], 6, bc)
        k.tube([Vector((s * 1.22, 0.1, 1.05)), Vector((s * 1.16, -0.75, 0.80)), Vector((s * 0.72, -1.6, 0.62))], [0.18, 0.21, 0.12], 6, bc)
        k.blob((s * 0.78, -0.86, 1.52), (0.36, 0.26, 0.33), 2, dark, 0.05, s)
        k.blob((s * 0.24, -2.98, 0.60), (0.15, 0.24, 0.13), 1, dark, 0.05, s)
        # sừng cong vút
        horn = []
        rr = []
        for i in range(12):
            t = i / 11
            a = t * 2.35
            horn.append(Vector((s * (0.85 + 2.15 * math.sin(a * 0.72)), 0.55 + 0.75 * math.sin(a) - 0.9 * t * t, 1.95 + 0.25 * math.sin(a * 0.8) + 1.75 * t ** 1.7)))
            rr.append(0.36 * (1 - t) ** 0.75 + 0.03)

        def hc(co, f, s=s):
            u = min(1.0, max(0.0, (abs(co.x) - 0.9) / 1.9))
            band = 0.5 + 0.5 * math.sin(abs(co.x) * 16.0)
            return mix(mix((0.42, 0.30, 0.19), (0.24, 0.17, 0.12), u), (0.55, 0.42, 0.28), 0.25 * band)
        k.tube(horn, rr, 7, hc)
        # răng hàm trên
        for i in range(6):
            y = -1.45 - i * 0.29
            x = s * (0.66 - 0.045 * i)
            z = 0.62 - i * 0.12
            k.tube([Vector((x, y, z)), Vector((x * 1.03, y - 0.03, z - 0.36 - 0.12 * (i == 4)))], [0.115, 0.025], 5, lambda co, f: (0.93, 0.88, 0.74))


def loose(k, rng):
    """Vài xương ống + đốt xương rời để rải."""
    for i, (x, y, a, L) in enumerate([(-1.2, 0.2, 0.3, 2.1), (0.9, -0.5, 1.9, 1.7), (0.5, 0.9, 2.7, 1.3)]):
        d = Vector((math.cos(a), math.sin(a), 0)) * L * 0.5
        c = Vector((x, y, 0.10))
        k.tube([c - d, c - d * 0.55, c + d * 0.55, c + d], [0.19, 0.105, 0.10, 0.18], 7, bone_col())
        for e in (-1, 1):
            n = Vector((-d.y, d.x, 0)).normalized() * 0.11
            for q in (-1, 1):
                k.blob(c + d * e + n * q, (0.15, 0.15, 0.13), 1, bone_col(), 0.1, i + q)


GAPS = (4, 11)      # hai khối vành đã sụt (góc i / 14 vòng) – cát tràn vào giếng qua đây


def arc(k, a0, a1, r0, r1, z0, z1, fn, rng, bev=0.06, seg=4, wear=0.035, tilt=0.0, mat=None, round_=2):
    """Khối đá cong theo vòng: hộp chia khúc, vát cạnh, mòn nhẹ rồi uốn quanh tâm giếng."""
    b = bmesh.new()
    rm = (r0 + r1) / 2
    L = (a1 - a0) * rm
    bmesh.ops.create_cube(b, size=1.0)
    for v in b.verts:
        v.co = Vector((v.co.x * (r1 - r0), v.co.y * L, v.co.z * (z1 - z0)))
        if v.co.z > 0:
            v.co += Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 0.6))) * wear
    for q in range(1, seg):
        bmesh.ops.bisect_plane(b, geom=b.verts[:] + b.edges[:] + b.faces[:], plane_co=(0, L * (q / seg - 0.5), 0), plane_no=(0, 1, 0))
    b.normal_update()
    es = [e for e in b.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.6 and max(v.co.z for v in e.verts) > 0]
    bmesh.ops.bevel(b, geom=es, offset=bev, segments=round_, affect="EDGES", profile=0.6)
    sd = rng.uniform(0, 50)
    for v in b.verts:
        n = noise.noise(v.co * 2.6 + Vector((sd, sd, 0)))
        v.co += Vector((0.5, 0.0, 1.0 if v.co.z > 0 else 0.0)) * n * wear * 1.1
        x, y, z = v.co
        z += tilt * x
        if mat is None:
            a = (a0 + a1) / 2 + y / rm
            v.co = Vector((math.cos(a) * (rm + x), math.sin(a) * (rm + x), (z0 + z1) / 2 + z))
        else:
            v.co = mat @ Vector((x, y, z))
    b.normal_update()
    mp = {v: k.bm.verts.new(v.co) for v in b.verts}
    fs = []
    for f in b.faces:
        q = k.bm.faces.new([mp[v] for v in f.verts])
        q.normal_update()
        fs.append(q)
    b.free()
    k.paint(fs, fn)


def well(k, rng):
    """Miệng giếng cổ lòng rộng 4 m: vòng đá lát chìm ngang nền, vành đá cong xếp khít cao 0,4 m, thành giếng xây đá sâu 7 m."""
    TOP, EDGE, SIDE, DEEP = (0.93, 0.86, 0.68), (1.0, 0.97, 0.82), (0.66, 0.56, 0.40), (0.22, 0.17, 0.12)

    def stone(tone, warm, base=0.0, line=0.8):
        def fn(co, f):
            up = f.normal.z
            c = mix(SIDE, TOP, (up + 0.1) / 0.9)
            if 0.35 < up < 0.93:
                c = mix(c, EDGE, line)                       # cạnh vát sáng như nét vẽ của gạch lát
            c = mix(c, (0.80, 0.60, 0.40), warm)
            c = tuple(v * tone for v in c)
            c = mix(c, SIDE, 0.35 * max(0.0, noise.noise(co * 1.3)))
            return mix(c, tuple(v * 0.7 for v in SIDE), 0.6 * max(0.0, min(1.0, (base + 0.14 - co.z) / 0.2)))
        return fn
    n0, n1 = 15, 14
    for i in range(n0):      # vòng đá lát chìm, mất vài viên
        if i in (3, 9, 12):
            continue
        a = 2 * math.pi / n0
        g = 0.022 / 3.0
        arc(k, a * i + g, a * (i + 1) - g, 2.74, 3.46 + rng.uniform(-0.10, 0.12), -0.3, 0.055 + rng.uniform(-0.025, 0.02),
            stone(rng.uniform(0.88, 1.02), rng.uniform(0.0, 0.18), -0.2), rng, 0.045, 4, 0.02)
    for i in range(n1):      # vành trong
        a = 2 * math.pi / n1
        g = 0.016 / 2.3
        if i in GAPS:        # chỉ còn chân đá
            arc(k, a * (i - 0.5) + g, a * (i + 0.5) - g, 2.04, 2.70, -0.4, -0.05, stone(0.85, 0.1, -0.2), rng, 0.05, 4, 0.05)
            continue
        arc(k, a * (i - 0.5) + g, a * (i + 0.5) - g, 1.98 + rng.uniform(-0.02, 0.02), 2.70 + rng.uniform(-0.03, 0.04), -0.4,
            0.40 + rng.uniform(-0.05, 0.05), stone(rng.uniform(0.90, 1.06), rng.uniform(0.0, 0.25)), rng, 0.075, 4, 0.03, rng.uniform(-0.05, 0.03))
    for a, r, z, y in ((1.52, 3.95, 0.02, 0.5), (4.62, 3.75, 0.0, -0.4)):   # khối vành đổ ra, nửa chìm trong cát
        m = Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((r, 0, z)) @ Matrix.Rotation(y, 4, "Z") @ Matrix.Rotation(0.32, 4, "Y") @ Matrix.Rotation(0.2, 4, "X")
        arc(k, 0, 0.42, 1.98, 2.66, -0.25, 0.30, stone(0.92, 0.15, -0.3, 0.15), rng, 0.05, 4, 0.05, 0.0, m)
    rows, seg = 8, 13       # thành giếng xây đá, tối dần
    for j in range(rows):
        for i in range(seg):
            a = 2 * math.pi / seg
            o = 0.5 * (j % 2)
            z = -0.02 - j * 0.60
            d = min(1.0, j / 6.0)
            c0 = mix(mix(TOP, SIDE, 0.55 + rng.uniform(-0.2, 0.2)), DEEP, d)
            c1 = mix(EDGE, DEEP, 0.25 + 0.75 * d)

            def fn(co, f, c0=c0, c1=c1):
                return c1 if f.normal.z > 0.3 else c0
            arc(k, a * (i + o) + 0.008, a * (i + 1 + o) - 0.008, 2.03 + rng.uniform(-0.04, 0.04), 2.45, z - 0.58, z, fn, rng, 0.05, 2, 0.02, 0.0, None, 1)


def drift(k, rng):
    """Cát quanh giếng: vun vào chân vành phía tây (đầu gió), tràn qua hai chỗ sụt rồi rót xuống lòng giếng.
    Màu đỏ của màu đỉnh = chỗ cát đang chảy; màu cát thật do shader tô theo địa hình."""
    def flow(co, f):
        return (1.0 if co.xy.length < 2.12 else max(0.0, min(1.0, (2.75 - co.xy.length) / 0.6)), 0.0, 0.0)

    def n2(a, r, s):
        return noise.noise(Vector((math.cos(a) * r * s, math.sin(a) * r * s, 3.3)))
    na, rs = 96, [2.62, 2.75, 2.95, 3.2, 3.5, 3.8, 4.1, 4.45, 4.8]
    grid = []
    for q in range(na):
        a = 2 * math.pi * q / na
        wind = max(0.0, math.cos(a - math.pi * 0.93)) ** 1.5
        row = []
        for r in rs:
            t = (r - rs[0]) / (rs[-1] - rs[0])
            h = 0.34 * wind + 0.30 * n2(a, 1.0, 1.6) + 0.06
            z = h * (1 - t) ** 1.4 + 0.16 * n2(a, r, 0.9) * (1 - t) - 0.16 * t - 0.03
            row.append(k.bm.verts.new((math.cos(a) * r, math.sin(a) * r, z)))
        grid.append(row)
    fs = []
    for q in range(na):
        A, B = grid[q], grid[(q + 1) % na]
        for i in range(len(rs) - 1):
            fs.append(k.bm.faces.new([A[i], A[i + 1], B[i + 1], B[i]]))
    k.paint(fs, lambda co, f: (0, 0, 0))
    prof = [(4.5, -0.14, 3.0), (4.0, 0.03, 2.7), (3.5, 0.12, 2.1), (3.1, 0.18, 1.55), (2.8, 0.20, 1.18), (2.6, 0.18, 1.06), (2.35, 0.15, 1.02), (2.12, 0.11, 1.0),
            (1.97, 0.0, 0.96), (1.90, -0.25, 0.90), (1.88, -0.8, 0.80), (1.88, -1.5, 0.72), (1.88, -2.6, 0.66)]
    for i in GAPS:
        ac = 2 * math.pi * i / 14
        rows = []
        for r, z, w in prof:
            row = []
            for u in range(9):
                x = u / 4 - 1
                ww = w * (1 + 0.10 * noise.noise(Vector((x * 2, z * 1.5, i))))
                a = ac + x * 0.225 * ww * 2.3 / max(r, 2.0)
                edge = 0.13 * x ** 4 + 0.05 * noise.noise(Vector((x * 3, r * 2, i)))
                row.append(k.bm.verts.new((math.cos(a) * (r + (edge if z < -0.02 else 0)), math.sin(a) * (r + (edge if z < -0.02 else 0)), z - (edge if z >= -0.02 else 0))))
            rows.append(row)
        fs = []
        for A, B in zip(rows, rows[1:]):
            for u in range(8):
                fs.append(k.bm.faces.new([A[u], A[u + 1], B[u + 1], B[u]]))
        k.paint(fs, flow)


# ---------------------------------------------------------------- cơ quan lốc cát (phố ngầm): sàn xoáy, họng gió, tấm chắn gió
STONE_T, STONE_E, STONE_S = (0.95, 0.84, 0.66), (1.0, 0.94, 0.80), (0.62, 0.52, 0.38)


def worn(tone=1.0, base=0.0):
    def fn(co, f):
        up = f.normal.z
        c = mix(STONE_S, STONE_T, (up + 0.1) / 0.9)
        if 0.35 < up < 0.93:
            c = mix(c, STONE_E, 0.6)
        c = mix(tuple(v * tone for v in c), STONE_S, 0.45 * max(0.0, noise.noise(co * 1.1)))
        return mix(c, tuple(v * 0.6 for v in STONE_S), 0.6 * max(0, min(1, (base + 0.10 - co.z) / 0.14)))
    return fn


def _disc(k, rs, zs, fn, m=48):
    """Đĩa tròn khép kín cả mặt dưới (mặt hở thì hướng mặt bị đoán sai, trong game nhìn xuyên qua)."""
    rs, zs = list(rs) + [rs[-1] + 0.002, rs[0]], list(zs) + [-0.25, -0.25]
    R = [[k.bm.verts.new((math.cos(2 * math.pi * i / m) * r, math.sin(2 * math.pi * i / m) * r, z)) for i in range(m)] for r, z in zip(rs, zs)]
    fs = []
    for A, B in zip(R, R[1:] + R[:1]):
        for i in range(m):
            fs.append(k.bm.faces.new([A[i], B[i], B[(i + 1) % m], A[(i + 1) % m]]))
    for f in fs:
        f.normal_update()
    k.paint(fs, fn)


PAVE, PAVE_J, PAVE_D = (0.73, 0.715, 0.655), (0.56, 0.50, 0.40), (0.68, 0.57, 0.41)      # đá lát gần màu nền hầm, khe, cát bám


def _dusty(tone=1.0):
    """Đá dịu màu: không kẻ sáng ở mép, loang nhẹ, càng ra rìa càng lấm cát."""
    def fn(co, f):
        c = tuple(v * tone for v in PAVE)
        c = mix(tuple(v * 0.80 for v in c), c, (f.normal.z - 0.1) / 0.8)
        c = mix(c, tuple(v * 0.86 for v in c), max(0.0, noise.noise(co * 1.6)))
        dust = 0.75 * max(0.0, min(1.0, (co.xy.length - 1.7) / 0.8 + 0.9 * noise.noise(co * 1.3 + Vector((9, 4, 0))) - 0.15))
        return mix(c, PAVE_D, dust)
    return fn


def plate(k, poly, z0, z1, fn, bev=0.04, tilt=None, rng=None, wear=0.0):
    """Tấm đá theo đường viền bất kỳ (ngược chiều kim đồng hồ), vát mép trên. tilt(x, y) = nâng thêm mặt trên."""
    n=len(poly); ins=[]
    for q in range(n):
        a,b,c=Vector(poly[q-1]),Vector(poly[q]),Vector(poly[(q+1)%n])
        d1=(b-a).normalized(); d2=(c-b).normalized()
        n1=Vector((-d1.y,d1.x)); n2=Vector((-d2.y,d2.x)); m=(n1+n2)
        m=m.normalized() if m.length>0.01 else n1
        ins.append(b+m*bev/max(0.45,m.dot(n1)))
    up=(lambda x,y:0.0) if tilt is None else tilt
    j=(lambda:0.0) if rng is None else (lambda: rng.uniform(-wear,wear))
    A=[k.bm.verts.new((x,y,z0)) for x,y in poly]
    B=[k.bm.verts.new((x,y,z1-bev*0.7+up(x,y)+j())) for x,y in poly]
    C=[k.bm.verts.new((p.x,p.y,z1+up(p.x,p.y)+j())) for p in ins]
    fs=[]
    for R0,R1 in ((A,B),(B,C)):
        for q in range(n): fs.append(k.bm.faces.new([R0[q],R0[(q+1)%n],R1[(q+1)%n],R1[q]]))
    top=k.bm.faces.new(C); r=bmesh.ops.triangulate(k.bm,faces=[top],quad_method="BEAUTY",ngon_method="BEAUTY")
    fs+=r["faces"]
    for f in fs: f.normal_update()
    k.paint(fs,fn)


def cut(poly,n,d):
    """Giữ phần có tích vô hướng với n nhỏ hơn d."""
    out=[]
    for q in range(len(poly)):
        a,b=poly[q-1],poly[q]; da,db=a.dot(n)-d,b.dot(n)-d
        if (da<0)!=(db<0): out.append(a+(b-a)*(da/(da-db)))
        if db<0: out.append(b)
    return out

def tidy(poly,m=0.05):
    out=[]
    for q in poly:
        if not out or (q-out[-1]).length>m: out.append(q)
    while len(out)>2 and (out[0]-out[-1]).length<m: out.pop()
    return out

def area(p): return 0.5*sum(p[q-1].x*p[q].y-p[q].x*p[q-1].y for q in range(len(p)))


def vortex_floor(k, rng):
    """Đá lát cũ: viên to nhỏ không đều, vài viên nứt đôi, sứt góc, mép ngoài vỡ và thiếu vài viên."""
    P = 2 * math.pi
    pol = lambda a, r: (math.cos(a) * r, math.sin(a) * r)
    soft = _dusty
    _disc(k,[0.60,1.2,1.70,1.86],[0.034,0.034,0.030,-0.06],lambda co, f: mix(PAVE_J, tuple(v * 0.6 for v in PAVE_J), 0.15 * max(0.0, noise.noise(co * 2.4))))
    _disc(k, [0.02, 0.30, 0.50, 0.64], [0.030, 0.030, 0.036, 0.05], lambda co, f: mix((0.07, 0.05, 0.035), (0.22, 0.17, 0.12), (co.xy.length - 0.25) / 0.35))
    for i in range(7):       # vành đá quanh miệng gió
        arc(k, P / 7 * i + 0.018, P / 7 * (i + 1) - 0.018, 0.58, 0.87, -0.2, 0.105 + rng.uniform(-0.006, 0.006), soft(rng.uniform(0.86, 1.0)), rng, 0.055, 3, 0.006, round_=3)
    pts=[]; ghost=[]
    for r,n in ((1.20,8),(1.70,12),(2.16,15),(2.72,18)):
        for q in range(n):
            a=P*(q+rng.uniform(-0.22,0.22))/n+r
            (ghost if r>2.5 else pts).append(Vector(pol(a,r+rng.uniform(-0.12,0.12) if r<2.5 else r+rng.uniform(-0.22,0.12))))
    outer=[p for p in pts if p.length>1.95]
    gone=[outer[q] for q in (2,6,7,12)]
    for p in pts:
        if p in gone: continue
        poly=[Vector((p.x+0.80*math.cos(P*q/16),p.y+0.80*math.sin(P*q/16))) for q in range(16)]
        for o in pts+ghost:
            if o is not p and (o-p).length<1.6 and len(poly)>2:
                n=(o-p).normalized(); poly=cut(poly,n,(o+p).dot(n)*0.5-0.012)
        poly=tidy(cut(poly,-p.normalized(),-0.895))
        if len(poly)<3 or area(poly)<0.05: continue
        parts=[poly]
        if rng.random()<0.30:                      # nứt đôi, có khi ba
            for t in range(2 if rng.random()<0.3 else 1):
                big=max(parts,key=area); parts.remove(big)
                c=sum(big,Vector((0,0)))/len(big); a=rng.uniform(0,math.pi); n=Vector((math.cos(a),math.sin(a))); d=c.dot(n)+rng.uniform(-0.05,0.05)
                parts+=[cut(big,n,d-0.011),cut(big,-n,-d-0.011)]
        for poly in parts:
            poly=tidy(poly)
            if len(poly)<3 or area(poly)<0.02: continue
            if rng.random()<(0.75 if p.length>1.95 else 0.25):      # sứt góc xa nhất
                c=sum(poly,Vector((0,0)))/len(poly); v=max(poly,key=lambda q:q.length if p.length>1.95 else (q-c).length)
                n=(v-c).normalized(); n=Vector((n.x+rng.uniform(-0.5,0.5),n.y+rng.uniform(-0.5,0.5))).normalized()
                poly=tidy(cut(poly,n,v.dot(n)-rng.uniform(0.05,0.13)))
                if len(poly)<3: continue
            c=sum(poly,Vector((0,0)))/len(poly)
            z=0.058+rng.uniform(-0.014,0.012)-0.012*max(0.0,c.length-1.9); tx,ty=rng.uniform(-0.035,0.035),rng.uniform(-0.035,0.035)
            plate(k,[(q.x,q.y) for q in poly],-0.2,z,soft(rng.uniform(0.86,1.05)),0.035,tilt=lambda x,y,c=c,tx=tx,ty=ty:(x-c.x)*tx+(y-c.y)*ty)
    for g in gone:                                 # vụn còn lại ở chỗ thiếu đá
        for t in range(3):
            c=g+Vector((rng.uniform(-0.2,0.2),rng.uniform(-0.2,0.2))); r=rng.uniform(0.05,0.10); a0=rng.uniform(0,P)
            plate(k,[(c.x+r*rng.uniform(0.8,1.1)*math.cos(a0+P*q/5),c.y+r*rng.uniform(0.8,1.1)*math.sin(a0+P*q/5)) for q in range(5)],-0.1,rng.uniform(0.02,0.045),soft(0.95),0.02)


# ---------------------------------------------------------------- cầu thang đá xuống hầm (khu 4): vuông, toàn đá – nhìn là khác hố cát
def _wall(k, rng, x, w, y0, y1, z0, z1, rows, cols, dark=0.0):
    """Tường xây đá dọc theo y, so le từng hàng; càng sâu càng tối."""
    h = (z1 - z0) / rows
    for r in range(rows):
        n = cols + (r % 2)
        L = (y1 - y0) / cols
        for c in range(n):
            a = max(y0, y0 + (c - 0.5 * (r % 2)) * L)
            b = min(y1, y0 + (c + 1 - 0.5 * (r % 2)) * L)
            zc = z0 + (r + 0.5) * h
            tone = rng.uniform(0.92, 1.06) * (1.0 - dark * max(0.0, min(1.0, -zc / 2.6)))
            k.block(Matrix.Translation((x + rng.uniform(-0.02, 0.02), (a + b) / 2, zc)), (w, b - a - 0.03, h - 0.025), worn(tone, -9), 0.05, 0.02, rng)


def _door(k, rng, y, z0, w, h, top, dark):
    """Khung cửa đá, bên trong tối đen."""
    for sx in (-1, 1):
        for i in range(3):
            k.block(Matrix.Translation((sx * (w / 2 + 0.34), y + 0.3, z0 + h * (i + 0.5) / 3)), (0.70, 0.72, h / 3 - 0.02), worn(rng.uniform(0.94, 1.06) * dark, -9), 0.06, 0.02, rng)
    k.block(Matrix.Translation((0, y + 0.28, z0 + h + (top - z0 - h) / 2)), (w + 1.75, 0.92, top - z0 - h), worn(1.04, -9), 0.08, 0.025, rng)
    vs = [k.bm.verts.new(p) for p in ((-w / 2 - 0.1, y + 0.42, z0 - 0.1), (w / 2 + 0.1, y + 0.42, z0 - 0.1), (w / 2 + 0.1, y + 0.42, z0 + h + 0.1), (-w / 2 - 0.1, y + 0.42, z0 + h + 0.1))]
    k.paint([k.bm.faces.new(vs)], lambda co, f: (0.035, 0.03, 0.03))


def stair_down(k, rng):
    """Gốc = giữa mép bậc trên cùng, ngang mặt đất; bậc đi xuống về phía bắc (+y), sâu 2,4 m sau 5,2 m."""
    n, L, D = 8, 5.2, 2.4
    for i in range(n):
        z = -D * (i + 1) / n
        k.block(Matrix.Translation((0, L * (i + 0.5) / n + 0.04, z - 0.30)), (2.64, L / n + 0.10, 0.60), worn(rng.uniform(0.95, 1.05) * (1.0 - 0.55 * i / n), -9), 0.05, 0.015, rng)
    for i in range(3):          # ngưỡng cửa lát ngang mặt cát
        k.block(Matrix.Translation((-1.2 + 1.2 * i, -0.42, -0.10)), (1.17, 0.86, 0.32), worn(rng.uniform(0.96, 1.06), -9), 0.05, 0.02, rng)
    for sx in (-1, 1):
        _wall(k, rng, sx * 1.70, 0.76, -0.1, L + 0.5, -2.9, 0.34, 6, 5, 0.6)
        k.block(Matrix.Translation((sx * 1.72, -0.46, 0.20)), (0.98, 0.86, 0.98), worn(1.05, -9), 0.09, 0.02, rng)
        k.block(Matrix.Translation((sx * 1.72, -0.46, 0.76)), (0.74, 0.64, 0.20), worn(1.08, -9), 0.06, 0.02, rng)
    _door(k, rng, L, -D, 2.0, 1.95, 0.46, 0.72)


def stair_up(k, rng):
    """Cầu thang cổ đục vào khe vách (31/12/2026, làm lại – bản khối xếp chồng cũ nhìn như đồ chơi). Cùng chất đá xây với mái đền (ruin_material).
    Gốc = giữa chân bậc dưới cùng (sàn hầm); bậc đi lên về phía bắc (+y), cao 1,96 m sau 2,94 m rồi khuất vào cửa tối."""
    n, L, H = 7, 2.94, 1.96
    dy, dz = L / n, H / n
    for i in range(n + 4):                                  # bốn bậc cuối nằm trong cửa, tối dần
        z, y = dz * (i + 1), dy * i
        inner = max(0, i - n + 1)
        if inner:
            y = L + 0.27 * (inner - 1)
        g = 1.0 - 0.20 * inner
        w = 1.52 + (0.16 if i == 0 else 0.0)
        x = -w
        while x < w - 0.05:                                  # mỗi bậc hai, ba phiến; phiến lún, vênh khác nhau
            W = min(rng.uniform(1.25, 2.3), w - x)
            if w - x - W < 0.75:
                W = w - x
            sag = 0.035 * max(0.0, 1.0 - abs(x + W / 2) / 1.2)      # giữa bậc mòn vì nhiều người đi
            m = Matrix.Translation((x + W / 2, y + dy / 2 + 0.05 + rng.uniform(-0.035, 0.02), z / 2 - 0.15 - sag + rng.uniform(-0.012, 0.012))) \
                @ Matrix.Rotation(rng.uniform(-0.022, 0.022), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.012, 0.012), 4, "Y")
            t = rng.uniform(0.90, 1.0)
            # mặt bậc là phiến đá trơn sáng, mặt đứng đá xây sẫm: nhìn từ trên xuống mới đếm được bậc
            def step(co, f, t=t):
                if f.normal.z > 0.25:
                    return (1.0, max(0.04, g * t), 0.0)
                return (0.0, max(0.02, g * 0.30 * t), 0.0)
            k.block(m, (W - 0.012, dy + 0.12, z + 0.30), step, 0.035, 0.018, rng)
            x += W

    def wall(sx, pts, x0, x1, fn):
        """Tường dọc cầu thang: pts = [(y0, y1, đỉnh)] gãy theo từng lớp đá."""
        for y0, y1, top in pts:
            to3 = lambda u, z, q: Vector((sx * (x0 + (x1 - x0) * q + (0.05 * max(0.0, 1.4 - z) if q else 0.0)), u, z))
            prism(k, [(y0, -0.35), (y1, -0.35), (y1, top), (y0, top)], to3, fn)
    for sx in (-1, 1):
        pts, y = [], -0.22
        while y < L + 0.05:
            d = min(rng.uniform(0.34, 0.62), L + 0.12 - y)
            top = 0.46 + (H + 0.72) * max(0.0, y + 0.1) / L + 0.34 * noise.noise(Vector((sx * 7.0, y * 1.3, 0.0)))
            pts.append((y, y + d + 0.002, round(top / 0.17) * 0.17 + 0.03))
            y += d
        fn = lambda co, f: (0.22 if f.normal.z < 0.6 else 0.08, 0.80 + 0.18 * max(0.0, f.normal.z), 0.0)
        wall(sx, pts, 1.50, 2.16, fn)
        # đầu tường: trụ thấp vỡ mặt
        k.block(Matrix.Translation((sx * 1.86, -0.34, 0.24)) @ Matrix.Rotation(sx * 0.04, 4, "Z"), (0.86, 0.72, 0.98 if sx < 0 else 0.78), dat(0.1, 0.92), 0.08, 0.04, rng)
        if sx < 0:
            k.block(Matrix.Translation((sx * 1.86, -0.34, 0.80)) @ Matrix.Rotation(0.12, 4, "Z"), (0.98, 0.84, 0.18), dat(0.0, 1.0), 0.05, 0.03, rng)
        else:               # nắp trụ bên phải đã rơi xuống cạnh chân
            k.block(Matrix.Translation((2.75, -0.95, 0.10)) @ Matrix.Rotation(0.6, 4, "Z") @ Matrix.Rotation(0.22, 4, "X"), (0.92, 0.80, 0.18), dat(0.0, 0.95), 0.05, 0.03, rng)
        # má cửa
        z = H - 0.4
        while z < H + 2.05:
            h = rng.uniform(0.40, 0.62)
            k.block(Matrix.Translation((sx * (1.72 + rng.uniform(-0.05, 0.05)), L + 0.55, z + h / 2)), (0.82, 1.0, h - 0.02), dat(0.12, rng.uniform(0.82, 0.96)), 0.05, 0.03, rng)
            z += h
    # xà cửa: một phiến lớn nứt làm hai, trên là hai lớp đá xây mẻ dần
    zt = H + 2.02
    k.block(Matrix.Translation((-0.62, L + 0.46, zt + 0.27)) @ Matrix.Rotation(0.035, 4, "Y"), (2.95, 1.10, 0.54), dat(0.0, 1.0), 0.07, 0.03, rng)
    k.block(Matrix.Translation((1.52, L + 0.48, zt + 0.25)) @ Matrix.Rotation(-0.05, 4, "Y"), (1.30, 1.06, 0.52), dat(0.0, 0.94), 0.07, 0.04, rng)
    for r, (a, b) in enumerate(((-2.0, 1.75), (-1.75, 0.55))):
        x = a
        while x < b:
            W = rng.uniform(0.55, 0.95)
            k.block(Matrix.Translation((x + W / 2, L + 0.62 + 0.05 * r, zt + 0.72 + 0.36 * r)) @ Matrix.Rotation(rng.uniform(-0.05, 0.05), 4, "Z"), (W - 0.02, 0.80, 0.36), dat(0.1, rng.uniform(0.8, 0.96)), 0.05, 0.03, rng)
            x += W
    vs = [k.bm.verts.new(p) for p in ((-1.9, L + 1.12, 0.0), (1.9, L + 1.12, 0.0), (1.9, L + 1.12, zt + 0.3), (-1.9, L + 1.12, zt + 0.3))]
    k.paint([k.bm.faces.new(vs)], HOLED)
    # đá vỡ dưới chân và trên đầu tường
    for x, y, z, r in ((-2.55, -0.70, 0.10, 0.46), (-2.2, -1.15, 0.05, 0.26), (2.35, -0.30, 0.10, 0.40), (1.15, 0.12, 0.30, 0.20), (-1.2, 1.35, 1.02, 0.24), (-0.85, 1.45, 0.98, 0.15), (1.25, 2.2, 1.55, 0.18), (2.1, -1.35, 0.05, 0.2)):
        k.block(Matrix.Translation((x, y, z)) @ Matrix.Rotation(rng.uniform(0, 3), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "X"),
                (r * 1.5, r * 1.1, r * 0.85), dat(0.0, rng.uniform(0.78, 0.98)), 0.05, 0.05, rng)


def barrel_cactus(k, rng):
    """Xương rồng tròn mập có gai: một cây lớn + một cây con tựa bên. Múi to, gai thưa màu ngà, bông đỏ trên đỉnh – hình đơn giản, nhìn từ trên thấy ngay là gai."""
    DEEP, LIT, SPINE, FLOWER = (0.25, 0.43, 0.20), (0.52, 0.72, 0.33), (0.98, 0.92, 0.72), (0.88, 0.30, 0.24)

    def one(cx, cy, r, h, ribs, lean):
        rows, segs = 9, ribs * 2
        rings = []
        for a in range(rows + 1):
            t = a / rows
            prof = math.sin(math.pi * (0.16 + 0.80 * t)) ** 0.62        # phình ở giữa, thu vào chân và đỉnh
            z = h * (t - 0.06)
            ring = []
            for q in range(segs):
                ang = 2 * math.pi * q / segs
                rr = r * prof * (1.0 if q % 2 == 0 else 0.80)
                ring.append(k.bm.verts.new((cx + math.cos(ang) * rr + lean[0] * t, cy + math.sin(ang) * rr + lean[1] * t, z)))
            rings.append(ring)
        def skin(co, f):
            d = math.hypot(co.x - cx - lean[0] * co.z / h, co.y - cy - lean[1] * co.z / h)
            edge = max(0.0, min(1.0, (d / r - 0.62) / 0.36))
            return mix(DEEP, LIT, 0.15 + 0.65 * edge + 0.25 * co.z / h)
        fs = []
        for a, b in zip(rings, rings[1:]):
            for q in range(segs):
                fs.append(k.bm.faces.new([a[q], a[(q + 1) % segs], b[(q + 1) % segs], b[q]]))
        fs.append(k.bm.faces.new(rings[-1]))
        k.paint(fs, skin)
        # gai: thưa, dọc sống múi, chĩa ra ngoài và hơi hếch lên
        for q in range(0, segs, 2):
            for a in range(2, rows, 2):
                aa = a + (1 if (q // 2) % 2 and a + 1 < rows else 0)
                o = rings[aa][q].co.copy()
                ax = Vector((cx + lean[0] * aa / rows, cy + lean[1] * aa / rows, o.z))
                d = (o - ax).normalized()
                d = (d + Vector((0, 0, 0.35 + 0.5 * (aa / rows - 0.5)))).normalized()
                L = 0.34 * (r / 0.9) ** 0.4 * rng.uniform(0.9, 1.1)
                k.tube([o - d * 0.05, o + d * L], [0.045, 0.004], 4, lambda co, f: SPINE)
        # bông trên đỉnh
        top = Vector((cx + lean[0], cy + lean[1], h * 0.95))
        for q in range(5):
            a = 2 * math.pi * q / 5
            d = Vector((math.cos(a) * 0.75, math.sin(a) * 0.75, 0.8)).normalized()
            k.tube([top, top + d * 0.17 * r / 0.9, top + d * 0.30 * r / 0.9], [0.05, 0.085, 0.01], 5, lambda co, f: FLOWER)

    one(0.0, 0.0, 0.98, 1.95, 10, (0.06, 0.02))
    one(1.10, -0.42, 0.52, 0.95, 8, (0.12, -0.04))


# ---------------------------------------------------------------- đồ rải ngoài rìa map (26/12/2026)
def edge_bush(k, rng, dry):
    """Bụi cây sa mạc: nhiều cành mảnh xòe từ một gốc, lá nhỏ hình thoi mọc dày dần ra ngọn. Nhìn từ trên là một búi tròn tơi."""
    if dry:
        LOW, MID, TIP, WOOD = (0.50, 0.38, 0.22), (0.78, 0.63, 0.36), (0.95, 0.83, 0.52), (0.33, 0.22, 0.14)
    else:
        LOW, MID, TIP, WOOD = (0.29, 0.41, 0.23), (0.52, 0.65, 0.35), (0.80, 0.85, 0.50), (0.34, 0.24, 0.16)
    stems = 24
    for i in range(stems):
        a = i * 2.39996 + rng.uniform(-0.25, 0.25)
        out = math.sqrt((i + 0.5) / stems)                      # trong thẳng đứng, ngoài ngả ra
        L = rng.uniform(0.62, 0.86) * (1.0 - 0.12 * out)
        flat = Vector((math.cos(a), math.sin(a), 0))
        pts = []
        for j in range(5):
            t = j / 4
            lean = out * (0.55 + 0.45 * t)
            pts.append(Vector((0, 0, -0.04)) + flat * (0.05 + L * t * lean) + Vector((0, 0, L * t * (1.05 - 0.62 * lean))))
        k.tube(pts, [0.022, 0.018, 0.014, 0.010, 0.004], 3, lambda co, f: WOOD, cap=False)
        n = 9
        for j in range(n):
            t = 0.30 + 0.70 * (j + 1) / n
            q = min(int(t * 4), 3)
            o = pts[q].lerp(pts[q + 1], t * 4 - q)
            d = (pts[q + 1] - pts[q]).normalized()
            s = d.cross(Vector((0, 0, 1)))
            s = s.normalized() if s.length > 0.05 else Vector((1, 0, 0))
            u = s.cross(d)
            r = j * 2.4 + i
            side = s * math.cos(r) + u * math.sin(r)
            dir_ = (d * (0.55 + 0.5 * t) + side * 0.85 + Vector((0, 0, 0.18))).normalized()
            ll = rng.uniform(0.17, 0.25) * (0.75 + 0.35 * t)
            w = dir_.cross(Vector((0, 0, 1)))
            w = (w.normalized() if w.length > 0.05 else s) * ll * 0.27
            vs = [k.bm.verts.new(v) for v in (o, o + dir_ * ll * 0.5 + w, o + dir_ * ll, o + dir_ * ll * 0.5 - w)]
            h = rng.uniform(-0.12, 0.12)
            k.paint([k.bm.faces.new(vs)], lambda co, f, o=o, t=t, h=h, ll=ll: mix(mix(LOW, MID, co.z / 0.42 + h), TIP, (t - 0.55) * 1.3 * min(1.0, (co - o).length / ll) + h))


STRATA = ((0.52, 0.38, 0.30), (0.64, 0.49, 0.37), (0.45, 0.33, 0.27), (0.71, 0.56, 0.42), (0.56, 0.42, 0.33))
DUSTY = (0.90, 0.74, 0.50)


def edge_rock(k, rng, items):
    """Đá sa thạch phân tầng, cùng sắc nâu đỏ với vách: từng lớp dày mỏng so le, mặt trên phủ cát sáng, chân sẫm."""
    for (cx, cy, r, h, yaw, layers) in items:
        sides = 9
        prof = [1.0 + rng.uniform(-0.20, 0.16) for _ in range(sides)]
        sx, sy = rng.uniform(0.95, 1.2), rng.uniform(0.72, 0.9)
        lean = Vector((rng.uniform(-0.12, 0.12), rng.uniform(-0.12, 0.12), 0)) * h
        cuts = sorted([0.0] + [(i + rng.uniform(0.25, 0.75)) / layers for i in range(1, layers)][: layers - 1] + [1.0])
        shrink = 1.0
        for li in range(layers):
            z0, z1 = cuts[li] * h - (0.10 if li == 0 else 0.0), cuts[li + 1] * h
            shrink *= rng.uniform(0.80, 0.94) if li else 1.0
            step = rng.uniform(0.95, 1.06)
            band = STRATA[(li + int(r * 7)) % len(STRATA)]
            ring = []
            for z, m in ((z0, shrink * step), (z1 - (z1 - z0) * 0.22, shrink * step * 0.985), (z1, shrink * step * 0.90)):
                vs = []
                for q in range(sides):
                    a = 2 * math.pi * q / sides + yaw
                    rr = r * prof[q] * m * (1.0 + rng.uniform(-0.025, 0.025))
                    t = max(z, 0) / h
                    x, y = math.cos(a) * rr * sx, math.sin(a) * rr * sy
                    vs.append(k.bm.verts.new((cx + x + lean.x * t, cy + y + lean.y * t, z)))
                ring.append(vs)
            fs, top = [], []
            for a_, b_, dst in ((ring[0], ring[1], fs), (ring[1], ring[2], top)):
                for q in range(sides):
                    dst.append(k.bm.faces.new([a_[q], a_[(q + 1) % sides], b_[(q + 1) % sides], b_[q]]))
            cap = k.bm.faces.new(ring[2])
            k.paint(fs, lambda co, f, b=band: mix(mix((0.27, 0.16, 0.12), b, 0.35 + co.z / 0.5), b, 0.3))
            k.paint(top, lambda co, f, b=band: mix(b, DUSTY, 0.45))
            k.paint([cap], lambda co, f, b=band: mix(b, DUSTY, 0.72))


def _foot(rng, r, n):
    """Đường viền mặt bệ: đa giác lệch, cạnh dài ngắn khác nhau, hơi thuôn một chiều. Trả về hàm bán kính theo góc."""
    ang = sorted(2 * math.pi * (q + rng.uniform(-0.34, 0.34)) / n for q in range(n))
    lean, st = rng.uniform(0, 3.14), rng.uniform(0.05, 0.08)
    pts = [Vector((math.cos(a), math.sin(a))) * r * rng.uniform(0.95, 1.08) * (1.0 + st * math.cos(2 * (a - lean))) for a in ang]

    def rad(a):
        d = Vector((math.cos(a), math.sin(a)))
        for p, q in zip(pts, pts[1:] + pts[:1]):
            e = q - p
            den = d.x * e.y - d.y * e.x
            if abs(den) > 1e-6:
                t, u = (p.x * e.y - p.y * e.x) / den, (p.x * d.y - p.y * d.x) / den
                if t > 0 and -1e-6 <= u <= 1 + 1e-6:
                    return t
        return r
    return rad, ang


def step_pillar(k, rng, r=2.45):
    """Bệ đá bậc nhảy khu 5 (dựng lại 29/12): khối sa thạch còn sót giữa vực, cùng chất với vách vực – mép trên vỡ không đều, vách gãy thành mảng
    dọc to nhỏ, dưới mép có chỗ hõm chỗ không, chân xòe thành sống đá và có tảng vỡ tựa vào. Mặt trên z = 0, cát đọng loang lổ."""
    ROCK, LIGHT, DARK, DEEP = (0.50, 0.295, 0.205), (0.66, 0.44, 0.31), (0.29, 0.16, 0.12), (0.15, 0.08, 0.06)
    SAND, SAND_L = (0.87, 0.675, 0.43), (0.93, 0.765, 0.52)
    big = r > 2.0
    seed = Vector((rng.uniform(0, 50), rng.uniform(0, 50), rng.uniform(0, 50)))
    nz = lambda x, y, z=0.0: noise.noise(Vector((x, y, z)) + seed)
    cl = lambda v: max(0.0, min(1.0, v))
    rad, corner = _foot(rng, r, 9 if big else 7)
    N = 30 if big else 20
    # góc của các cột đỉnh: đúng các góc của viền + điểm giữa xô lệch
    A = sorted(corner + [2 * math.pi * (q + rng.uniform(-0.35, 0.35)) / (N - len(corner)) for q in range(N - len(corner))])
    A = [a for i, a in enumerate(A) if i == 0 or a - A[i - 1] > 0.07]
    N = len(A)
    gap = lambda a, b: abs((a - b + math.pi) % (2 * math.pi) - math.pi)
    # góc vỡ: mảng mép trên sụt xuống thành gờ thấp; khe sứt: vết lõm chữ V ở mép
    broke = [(rng.uniform(-2.6, -0.5), rng.uniform(0.30, 0.42), rng.uniform(0.45, 0.75))] if big else []
    if big:
        broke.append((broke[0][0] + rng.uniform(2.2, 3.6), rng.uniform(0.22, 0.32), rng.uniform(0.3, 0.6)))
    nick = [A[min(range(N), key=lambda q: gap(A[q], t))] for t in (rng.uniform(-2.2, -0.9), rng.uniform(0.2, 2.8))]

    def ribs(a):
        """Sống đá dọc: chỗ lồi chỗ lõm, giữ nguyên theo chiều cao"""
        return nz(math.cos(a) * 1.9, math.sin(a) * 1.9, 20) + 0.6 * nz(math.cos(a) * 4.2, math.sin(a) * 4.2, 30)

    def R(a, z, jit):
        d = -z
        m = rad(a) / r
        m -= (0.05 + 0.09 * cl(0.5 + 1.6 * nz(math.cos(a) * 1.3, math.sin(a) * 1.3, 40))) * cl((d - 0.35) / 0.7) * cl(1 - (d - 1.0) / 3.2)      # hõm dưới mép
        m += (0.03 + 0.13 * cl(d / 4)) * ribs(a) * (1.0 if big else 1.3)
        m += (0.10 if big else 0.18) * max(0.0, d - 1.8) / 3.0
        for t in nick:
            if gap(a, t) < 0.02:
                m -= 0.10 * cl(1 - d / 2.6)
        for t, wd, dp in broke:
            if gap(a, t) < wd and d < dp + 0.02:
                m -= 0.17 * (1 - 0.35 * gap(a, t) / wd)
        return r * (m + jit)

    zs = (-0.02, -0.12, -0.62, -1.35, -2.3, -3.6, -5.6, -9.6)
    rows = []
    for li, z in enumerate(zs):
        row = []
        for a in A:
            zz = z * (1 + (rng.uniform(-0.28, 0.28) if 1 < li < 7 else 0.0)) - (rng.uniform(0, 0.05) if li == 1 else 0)
            for t, wd, dp in broke:
                if gap(a, t) < wd and li == 2:
                    zz = -dp                                        # gờ của góc vỡ
            w = R(a, zz, rng.uniform(-0.022, 0.022) if li > 1 else 0.0) - (0.085 if li == 0 else 0.0)
            row.append(k.bm.verts.new((math.cos(a) * w, math.sin(a) * w, zz if li else 0.0)))
        rows.append(row)
        if li == 2:                                                  # mặt gờ của góc vỡ: đi ra lại đúng mép đá
            row = []
            for a, v in zip(A, rows[-1]):
                on = any(gap(a, t) < wd for t, wd, dp in broke)
                w = rad(a) * 0.985 if on else v.co.xy.length * rng.uniform(0.985, 1.005)
                row.append(k.bm.verts.new((math.cos(a) * w, math.sin(a) * w, v.co.z - (0.05 if on else 0.16))))
            rows.append(row)

    def rock(tone=1.0):
        def fn(co, f):
            face = f.calc_center_median()
            tint = nz(face.x * 0.9, face.y * 0.9, face.z * 0.55 + 60)          # mỗi mảng gãy một sắc
            g = nz(co.x * 0.4, co.y * 0.4, co.z * 2.6)
            c = tuple(v * tone for v in ROCK)
            c = mix(c, LIGHT, 0.60 * cl(tint * 1.5)) if tint > 0 else mix(c, DARK, 0.60 * cl(-tint * 1.5))
            c = mix(c, LIGHT, 0.28 * cl(g)) if g > 0 else mix(c, DARK, 0.34 * cl(-g))
            c = mix(c, SAND, 0.55 * cl((f.normal.z - 0.35) / 0.4))              # chỗ ngửa lên thì bám cát
            c = mix(c, DEEP, 0.35 * cl(-f.normal.z * 1.6))                      # chỗ hõm dưới mép
            return mix(c, DARK, 0.60 * cl((-co.z - 1.0) / 6.5))
        return fn

    def loft(rs, fn):
        n = len(rs[0])
        fs = []
        for a, b in zip(rs, rs[1:]):
            for q in range(n):
                v = (a[q], a[(q + 1) % n], b[(q + 1) % n], b[q])
                if (v[0].co - v[2].co).length < (v[1].co - v[3].co).length:
                    fs += [k.bm.faces.new((v[0], v[2], v[1])), k.bm.faces.new((v[0], v[3], v[2]))]
                else:
                    fs += [k.bm.faces.new((v[0], v[3], v[1])), k.bm.faces.new((v[1], v[3], v[2]))]
        for f in fs:
            f.normal_update()
        k.paint(fs, fn)

    body = rock(rng.uniform(0.95, 1.05))
    loft(rows[:2], lambda co, f: mix(body(co, f), (0.74, 0.515, 0.365), 0.6))
    loft(rows[1:], body)

    def top(co, f):
        a = math.atan2(co.y, co.x)
        edge = (rad(a) - co.xy.length) / r
        for t, wd, dp in broke:
            if gap(a, t) < wd:
                edge -= 0.15
        sand = cl((edge - 0.13 + 0.26 * nz(co.x * 0.75, co.y * 0.75, 4) + 0.10 * nz(co.x * 2.4, co.y * 2.4, 7)) / 0.14)
        c = mix(LIGHT, (0.77, 0.55, 0.385), cl(0.5 + nz(co.x * 1.5, co.y * 1.5, 1)))
        return mix(c, mix(SAND, SAND_L, cl(0.45 + 1.2 * nz(co.x * 0.55, co.y * 1.7, 2))), sand)

    last = rows[0]
    for m in (0.93, 0.86, 0.78, 0.69, 0.58, 0.44, 0.28, 0.12):
        cur = [k.bm.verts.new((v.co.x * m, v.co.y * m, 0.0)) for v in rows[0]]
        k.paint([k.bm.faces.new([last[q], last[(q + 1) % N], cur[(q + 1) % N], cur[q]]) for q in range(N)], top)
        last = cur
    k.paint([k.bm.faces.new(last)], top)

    # tảng vỡ tựa vào chân, thấp hơn hẳn mặt bệ
    for q in range(3 if big else 1):
        a = -1.57 + rng.uniform(-1.25, 1.25) if q < 2 else rng.uniform(0.5, 2.6)
        d = rad(a) * rng.uniform(0.93, 1.03)
        w = r * rng.uniform(0.24, 0.36)
        c = Vector((math.cos(a), math.sin(a))) * d
        pol = [c + Vector((math.cos(t), math.sin(t))) * w * rng.uniform(0.75, 1.2) for t in [2 * math.pi * (i + rng.uniform(-0.3, 0.3)) / 6 for i in range(6)]]
        zt = -rng.uniform(2.1, 3.4)
        rs = []
        for m, z in ((0.60, zt), (0.95, zt - 0.35), (1.15, zt - 2.0), (1.5, -8.5)):
            sl = 0.02 * (zt - z)
            rs.append([k.bm.verts.new((c.x * (1 + sl) + (v.x - c.x) * m, c.y * (1 + sl) + (v.y - c.y) * m, z - (0.35 * (v - c).dot(c.normalized()) if z > zt - 0.5 else 0.0))) for v in pol])
        b = rock(rng.uniform(0.92, 1.05))
        loft(rs, b)
        fc = k.bm.faces.new(rs[0]); fc.normal_update()
        k.paint([fc], lambda co, f, b=b: mix(ROCK, LIGHT, 0.45))
    # vài viên đá vụn sát mép, thấp để không vướng chân
    for q in range(5 if big else 2):
        a = rng.uniform(0, 6.28)
        d = rad(a) * rng.uniform(0.76, 0.86)
        s = rng.uniform(0.07, 0.13)
        k.blob((math.cos(a) * d, math.sin(a) * d, s * 0.25), (s * 1.3, s, s * 0.7), 1, lambda co, f: mix(LIGHT, SAND, 0.3), rough=0.35, seed=q + seed.x)
    return R, rad


ROPE, ROPE_D = (0.66, 0.545, 0.385), (0.47, 0.365, 0.25)
TEAL, TEAL_D, CANVAS, CANVAS_D = (0.36, 0.61, 0.565), (0.23, 0.42, 0.40), (0.83, 0.765, 0.63), (0.62, 0.53, 0.41)


def _rope(k, pts, th=0.05, hang=None):
    """Dây thừng: hai sợi bện sáng tối so le. hang(i / n) = độ tự do (0 = đứng yên, 1 = đung đưa), ghi ở alpha màu đỉnh."""
    n = len(pts)
    hang = hang or (lambda t: 0.0)
    before = set(k.bm.faces)
    k.tube(pts, [th * (0.75 if i in (0, n - 1) else 1.0) for i in range(n)], 5, lambda co, f: ROPE)
    idx = {}
    for i, p in enumerate(pts):
        idx[i] = p
    for f in k.bm.faces:
        if f in before:
            continue
        c = f.calc_center_median()
        i = min(range(n), key=lambda q: (idx[q] - c).length_squared)
        for lp in f.loops:
            j = min(range(n), key=lambda q: (idx[q] - lp.vert.co).length_squared)
            lp[k.col] = tuple(mix(ROPE, ROPE_D, 0.6 if i % 2 else 0.1)) + (1.0 - hang(j / (n - 1)),)


def _smooth(pts, m=4):
    """Catmull-Rom qua các điểm"""
    out = []
    P = [pts[0]] + list(pts) + [pts[-1]]
    for a, b, c, d in zip(P, P[1:], P[2:], P[3:]):
        for i in range(m):
            t = i / m
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [pts[-1]]


def _cloth(k, start, across, wind, width, length, rng, col, dark, lay=0.35, drop=0.55, stripe=None):
    """Vải rách vướng ở mép: phần đầu nằm trên mặt đá, phần còn lại bị gió kéo bay theo `wind` rồi rũ xuống; đuôi rách thành dải."""
    W, L = 12, 13
    tails = []
    while len(tails) < W:                                       # đuôi rách thành vài dải bản rộng, đầu dải cắt xéo
        n, t, sl = rng.choice((2, 3, 3)), rng.uniform(0.60, 1.0), rng.uniform(-0.05, 0.05)
        tails += [t + sl * q for q in range(n)]
    tails = tails[:W]
    ph = rng.uniform(0, 6)
    g = []
    for j in range(L):
        row = []
        for i in range(W):
            u = i / (W - 1) - 0.5
            t = j / (L - 1) * tails[i]
            s = t * (lay + length)
            hangs = max(0.0, s - lay)
            pinch = 1.0 - 0.35 * math.exp(-((s - lay) / 0.35) ** 2)            # chỗ bị vướng túm lại
            p = start + across * u * width * pinch * (1.0 - 0.18 * hangs / length)
            wob = math.sin(hangs * 3.6 + ph + u * 2.2) * 0.17 * min(1.0, hangs * 1.2) + math.sin(u * 14 + ph) * 0.05 * min(1.0, 0.35 + hangs)
            p = p + wind * (min(s, lay) + hangs * 0.80) + Vector((0, 0, 0.035 + (0.05 * math.sin(u * 9 + s * 7 + ph) ** 2 if s < lay else 0.0) - drop * hangs ** 1.25 + wob))
            row.append((k.bm.verts.new(p), min(1.0, hangs / length) if s > lay else 0.0, u, t))
        g.append(row)
    for a, b in zip(g, g[1:]):
        for i in range(W - 1):
            q = (a[i], a[i + 1], b[i + 1], b[i])
            f = k.bm.faces.new([v[0] for v in q])
            fold = math.sin((q[0][2] + 0.06) * 16 + q[0][3] * 5 + ph)
            for lp, v in zip(f.loops, q):
                c = mix(col, dark, 0.45 * max(0.0, fold) + 0.35 * max(0.0, v[3] - 0.6) / 0.4 + 0.25 * max(0.0, noise.noise(lp.vert.co * 1.7)))
                if stripe and abs(v[2]) > 0.30 and abs(v[2]) < 0.45:
                    c = mix(c, stripe, 0.75)
                lp[k.col] = tuple(c) + (1.0 - v[1],)


def _south(turn):
    """Hướng nam của thế giới (xuôi gió) trong hệ của bệ đã xoay `turn` độ quanh trục đứng"""
    t = math.radians(turn)
    return Vector((-math.sin(t), -math.cos(t), 0.0))


def step_deco(k, rng, seed, turn, kind):
    """Vải rách + dây thừng vướng trên bệ đá khu 5: dựng theo đúng mép của bệ cùng `seed`, chỉ nằm ở mép phía nam, không chắn chỗ đáp."""
    ghost = Kit()
    R, rad = step_pillar(ghost, random.Random(seed))
    ghost.bm.free()
    w = _south(turn)
    s0 = math.atan2(w.y, w.x)
    P = lambda a, m, z: Vector((math.cos(a) * m, math.sin(a) * m, z))

    def snag(da, width, length, col, dark, lay=0.45, drop=0.42, stripe=None):
        a = s0 + da
        c = P(a, min(rad(a), rad(a - 0.1), rad(a + 0.1)) - 0.12, 0.02)
        ac = Vector((-w.y, w.x, 0))
        _cloth(k, c - w * lay, ac, w, width, length, rng, col, dark, lay, drop, stripe)
        for q, e in ((-0.34, 0.15), (0.36, 0.12)):                      # hai viên đá đè đầu vải
            k.blob(c - w * lay * 0.75 + ac * q * width + Vector((0, 0, 0.05)), (e * 1.3, e, e * 0.75), 1, lambda co, f: (0.55, 0.35, 0.25), rough=0.35, seed=q * 9)

    def wind_rope(a0, a1, z0, z1, th=0.055):
        """Dây quấn quanh thân bệ"""
        n = int(abs(a1 - a0) / 0.16)
        pts = []
        for i in range(n + 1):
            t = i / n
            a, z = a0 + (a1 - a0) * t, z0 + (z1 - z0) * t - 0.10 * math.sin(t * math.pi * 3)
            m = max(R(a + e, z + h, 0.0) for e in (-0.12, 0, 0.12) for h in (-0.12, 0.0, 0.12))
            pts.append(P(a, m + th * 0.9, z))
        _rope(k, pts, th)
        return pts

    def tail(p, side, length, th=0.05):
        """Đầu dây buông, bị gió kéo"""
        ac = Vector((-w.y, w.x, 0)) * side
        n = 9
        pts = [p + w * (0.30 * length * (t ** 1.1)) + ac * 0.16 * math.sin(t * 5) - Vector((0, 0, length * 0.86 * t)) for t in [i / n for i in range(n + 1)]]
        _rope(k, _smooth(pts, 2), th, lambda t: t ** 1.4)

    if kind == "a":                                                      # bệ 4: tấm vải lớn vướng ở mép tây nam
        snag(-0.50, 1.5, 2.3, TEAL, TEAL_D)
        e = wind_rope(s0 + 0.15, s0 + 1.9, -0.95, -0.55)
        tail(e[0], 1, 1.7)
    elif kind == "b":                                                    # bệ 2: dây quấn quanh thân, đầu dây vắt lên mặt đá
        e = wind_rope(s0 - 1.9, s0 + 1.5, -0.70, -1.10)
        tail(e[-1], 1, 1.9)
        a = s0 - 0.75
        up = [P(a, rad(a) * m, z) for m, z in ((0.60, 0.05), (0.68, 0.05), (0.80, 0.05), (0.92, 0.055), (1.015, 0.0), (1.035, -0.35))]
        up = [q + Vector((-w.y, w.x, 0)) * s for q, s in zip(up, (0.42, 0.10, -0.12, 0.10, 0.0, 0.0))]
        _rope(k, _smooth(up, 3), 0.05)
        snag(0.42, 0.62, 1.5, CANVAS, CANVAS_D, 0.3)
    else:                                                                # bệ 5: vải bạt sọc và dây ngắn
        snag(0.35, 1.15, 1.8, CANVAS, CANVAS_D, 0.4, 0.42, (0.62, 0.27, 0.20))
        e = wind_rope(s0 - 1.7, s0 - 0.35, -0.55, -0.85)
        tail(e[-1], -1, 1.5)


def tatter_snag(k, rng):
    """Vải rách mắc ở mép đất: gốc = chỗ vướng ở mép, bay về +z (nam)"""
    w = Vector((0, -1, 0))
    _cloth(k, Vector((0, 0.55, 0.02)), Vector((1, 0, 0)), w, 1.35, 1.9, rng, TEAL, TEAL_D, 0.55, 0.45)
    for x, y, e in ((-0.42, 0.38, 0.19), (0.46, 0.30, 0.15), (0.12, 0.52, 0.12)):
        k.blob((x, y, e * 0.3), (e * 1.3, e, e * 0.75), 1, lambda co, f: (0.55, 0.35, 0.25), rough=0.35, seed=x * 9)


def rope_mess(k, rng):
    """Cuộn dây thừng bung ngổn ngang nằm bẹp trên đất, một đầu kéo dài ra +x"""
    pts = []
    for i in range(30):
        a = i * 0.62
        m = 0.42 + 0.10 * math.sin(i * 1.7) + 0.004 * i
        pts.append(Vector((math.cos(a) * m + 0.05 * math.sin(i), math.sin(a) * m * 0.85, 0.045 + 0.035 * (i // 10) + 0.012 * math.sin(i * 2.1))))
    for q in ((0.72, -0.30, 0.05), (1.05, -0.05, 0.045), (1.30, 0.28, 0.045), (1.72, 0.22, 0.045), (1.95, -0.12, 0.045), (2.35, -0.22, 0.045)):
        pts.append(Vector(q))
    _rope(k, _smooth(pts, 2), 0.045)


def edge_rubble(k, rng):
    """Đất đá vụn: vài phiến đất nứt nằm lún, sỏi vãi quanh, đôi nhúm cỏ khô. Thấp sát đất, để nối đá với nền cát."""
    EARTH, EARTH_L, EARTH_D = (0.58, 0.44, 0.33), (0.82, 0.66, 0.46), (0.37, 0.26, 0.20)
    spots = [(0.0, 0.0, 0.44), (0.62, 0.20, 0.31), (-0.55, 0.28, 0.33), (0.22, -0.56, 0.27), (-0.38, -0.48, 0.21), (0.98, -0.28, 0.17), (-1.02, -0.06, 0.18)]
    for (x, y, r) in spots:
        n = rng.randint(5, 7)
        h = r * rng.uniform(0.30, 0.44)
        tilt = Matrix.Rotation(rng.uniform(-0.20, 0.20), 4, "X") @ Matrix.Rotation(rng.uniform(-0.20, 0.20), 4, "Y")
        ang = sorted(rng.uniform(0, 0.55) + 2 * math.pi * q / n for q in range(n))
        rad = [r * rng.uniform(0.82, 1.12) for _ in range(n)]
        ring = []
        for z, m in ((-0.08, 1.05), (h * 0.7, 1.0), (h, 0.84)):
            ring.append([k.bm.verts.new(Vector((x, y, 0)) + tilt @ Vector((math.cos(a) * q * m, math.sin(a) * q * m, z))) for a, q in zip(ang, rad)])
        fs = [k.bm.faces.new([a[q], a[(q + 1) % n], b[(q + 1) % n], b[q]]) for a, b in zip(ring, ring[1:]) for q in range(n)]
        k.paint(fs, lambda co, f: mix(EARTH_D, EARTH, 0.25 + co.z / 0.12))
        k.paint([k.bm.faces.new(ring[-1])], lambda co, f, v=rng.uniform(0.35, 0.8): mix(EARTH, EARTH_L, v))
    for i in range(13):
        a, d = rng.uniform(0, 6.28), rng.uniform(0.45, 1.45)
        r = rng.uniform(0.04, 0.10)
        c = mix(EARTH, rng.choice([EARTH_L, STRATA[1], STRATA[2]]), rng.uniform(0.3, 1.0))
        k.blob((math.cos(a) * d, math.sin(a) * d * 0.8, r * 0.35), (r * 1.25, r, r * 0.75), 1, lambda co, f, c=c: mix(EARTH_D, c, 0.45 + co.z / 0.08), rough=0.3, seed=i)
    for (x, y) in ((0.42, 0.55), (-0.82, -0.36), (0.66, -0.55)):
        for q in range(7):
            a = q * 0.9 + x
            d = Vector((math.cos(a) * 0.5, math.sin(a) * 0.5, 1.0)).normalized()
            w = Vector((-math.sin(a), math.cos(a), 0)) * 0.020
            L = rng.uniform(0.20, 0.34)
            o = Vector((x, y, -0.02)) + Vector((math.cos(a), math.sin(a), 0)) * 0.03
            f = k.bm.faces.new([k.bm.verts.new(v) for v in (o - w, o + w, o + d * L)])
            k.paint([f], lambda co, f: mix((0.55, 0.42, 0.22), (0.90, 0.76, 0.44), co.z / 0.26))


def edge_saguaro(k, rng, arms, H, R):
    """Xương rồng cột: thân có múi, đầu tròn, tay cong vươn lên; gai ngà thưa và bông đỏ – cùng họ với cây tròn ở khu 1."""
    DEEP, LIT, SPINE, FLOWER = (0.25, 0.43, 0.20), (0.52, 0.72, 0.33), (0.98, 0.92, 0.72), (0.88, 0.30, 0.24)

    def limb(pts, r, ribs, spines):
        """pts: đường tim. Đầu trên thu tròn, chân hơi thắt."""
        n, segs = len(pts), ribs * 2
        rings, axes = [], []
        ref = Vector((1, 0, 0))
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
            u = (ref - d * ref.dot(d)).normalized()
            w = d.cross(u)
            t = i / (n - 1)
            m = 0.88 + 0.12 * min(t * 5, 1.0)
            left = (n - 1 - i)
            m *= (0.30, 0.68, 0.90, 1.0)[min(left, 3)]
            ring = []
            for q in range(segs):
                ang = 2 * math.pi * q / segs
                rr = r * m * (1.0 if q % 2 == 0 else 0.79)
                ring.append(k.bm.verts.new(p + (u * math.cos(ang) + w * math.sin(ang)) * rr))
            rings.append(ring)
            axes.append((p, r * m))
        for i in range(n - 1):
            fs = [k.bm.faces.new([rings[i][q], rings[i][(q + 1) % segs], rings[i + 1][(q + 1) % segs], rings[i + 1][q]]) for q in range(segs)]
            p0, r0 = axes[i]
            p1, r1 = axes[i + 1]
            def skin(co, f, p0=p0, p1=p1, r0=r0, r1=r1):
                t = max(0.0, min(1.0, (co - p0).dot(p1 - p0) / max((p1 - p0).length_squared, 1e-6)))
                e = (co - p0.lerp(p1, t)).length / max(r0 + (r1 - r0) * t, 1e-4)
                return mix(DEEP, LIT, max(0.0, min(1.0, (e - 0.80) / 0.18)) * 0.72 + 0.22 * co.z / H)
            k.paint(fs, skin)
        k.paint([k.bm.faces.new(rings[-1])], lambda co, f: LIT)
        for i in range(1, n - 1, 2):
            for q in range(0, segs, 2):
                if rng.random() > spines:
                    continue
                o = rings[i][q].co.copy()
                d = ((o - axes[i][0]).normalized() + Vector((0, 0, 0.35))).normalized()
                k.tube([o - d * 0.04, o + d * rng.uniform(0.13, 0.19)], [0.027, 0.004], 3, lambda co, f: SPINE, cap=False)
        top = pts[-1]
        for q in range(5):
            a = 2 * math.pi * q / 5
            d = Vector((math.cos(a) * 0.75, math.sin(a) * 0.75, 0.8)).normalized()
            k.tube([top, top + d * r * 0.26, top + d * r * 0.46], [r * 0.09, r * 0.15, 0.008], 4, lambda co, f: FLOWER, cap=False)

    lean = Vector((rng.uniform(-0.10, 0.10), rng.uniform(-0.06, 0.06), 0))
    N = 11
    limb([Vector((0, 0, -0.12)) + lean * (i / (N - 1)) ** 2 + Vector((0, 0, (H + 0.12) * i / (N - 1))) for i in range(N)], R, 8, 0.75)
    for (z, side, reach, up, r) in arms:
        o = Vector((math.cos(side) * R * 0.5, math.sin(side) * R * 0.5, z))
        d = Vector((math.cos(side), math.sin(side), 0))
        pts = []
        for i in range(9):
            t = i / 8
            b = min(t / 0.45, 1.0) * math.pi / 2           # khuỷu tay cong rồi mọc thẳng lên
            pts.append(o + d * reach * math.sin(b) + Vector((0, 0, reach * 0.55 * (1 - math.cos(b)) + max(0.0, t - 0.45) / 0.55 * up)))
        limb(pts, r, 6, 0.6)


def edge_agave(k, rng):
    """Cây lá nhọn (thùa): đóa lá dày gấp máng xòe tròn, xanh ngả lam, mép sáng, đầu lá nhọn sẫm."""
    BASE, MID, EDGE, TIP = (0.60, 0.72, 0.50), (0.27, 0.52, 0.42), (0.66, 0.84, 0.58), (0.42, 0.20, 0.13)
    for (n, elev, L, w, off) in ((9, 0.30, 0.84, 0.115, 0.0), (8, 0.72, 0.78, 0.105, 0.35), (6, 1.12, 0.64, 0.085, 0.1)):
        for q in range(n):
            a = 2 * math.pi * q / n + off + rng.uniform(-0.10, 0.10)
            e = elev + rng.uniform(-0.09, 0.09)
            ln = L * rng.uniform(0.88, 1.08)
            flat, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
            rows = []
            for j, (t, ww) in enumerate(((0.0, 0.62), (0.32, 1.0), (0.66, 0.78), (0.88, 0.34), (1.0, 0.0))):
                droop = -0.16 * t * t * (1.3 - e)
                c = flat * (0.05 + ln * t * math.cos(e)) + Vector((0, 0, 0.02 + ln * (t * math.sin(e) + droop)))
                lift = Vector((0, 0, w * ww * 0.55 * math.cos(e))) - flat * (w * ww * 0.45 * math.sin(e))
                if ww == 0.0:
                    rows.append([k.bm.verts.new(c)])
                else:
                    rows.append([k.bm.verts.new(v) for v in (c - side * w * ww + lift, c, c + side * w * ww + lift)])
            v = rng.uniform(-0.10, 0.10)
            mids = [r[1] if len(r) == 3 else r[0] for r in rows]
            for j in range(4):
                A, B = rows[j], rows[j + 1]
                if len(B) == 1:
                    fs = [k.bm.faces.new((A[0], A[1], B[0])), k.bm.faces.new((A[1], A[2], B[0]))]
                else:
                    fs = [k.bm.faces.new((A[0], A[1], B[1], B[0])), k.bm.faces.new((A[1], A[2], B[2], B[1]))]
                for f in fs:
                    for lp in f.loops:
                        t = {id(x): i for i, r in enumerate(rows) for x in r}[id(lp.vert)]
                        c = mix(BASE, MID, t * 0.9) if lp.vert in mids else mix(BASE, EDGE, 0.5 + t * 0.2)
                        c = TIP if t == 4 else (mix(c, TIP, 0.25) if t == 3 else c)
                        lp[k.col] = rgba(mix(c, (1, 1, 1), v) if v > 0 else mix(c, (0, 0, 0), -v))


def edge_tumble(k, rng, cz=0.48):
    """Cỏ lăn: cuộn cành khô mảnh đan nhau thành quả cầu rỗng."""
    DARK, MID, PALE = (0.30, 0.20, 0.13), (0.58, 0.42, 0.25), (0.92, 0.80, 0.54)
    R = 0.52
    for i in range(46):
        ax = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 1))).normalized()
        u = ax.orthogonal().normalized()
        w = ax.cross(u)
        a0, arc = rng.uniform(0, 6.28), rng.uniform(1.5, 3.0)
        shell = rng.uniform(0.62, 1.0)
        tilt = rng.uniform(-0.45, 0.45)
        pts = []
        for j in range(7):
            a = a0 + arc * j / 6
            r = R * shell * (1.0 + 0.10 * math.sin(j * 1.9 + i)) * (1.0 + (0.14 if j == 6 else 0.0))
            pts.append(((u * math.cos(a) + w * math.sin(a)) * math.cos(tilt) + ax * math.sin(tilt)) * r + Vector((0, 0, cz)))
        th = rng.uniform(0.020, 0.032)
        k.tube(pts, [th * 1.2, th * 1.2, th, th, th * 0.8, th * 0.6, 0.003], 3,
               lambda co, f, h=rng.uniform(-0.15, 0.15): mix(mix(DARK, MID, (co - Vector((0, 0, cz))).length / (R * 0.85) + h), PALE, ((co.z - cz) / (2 * R) + 0.13) * 1.1 + h), cap=False)


# ---------------------------------------------------------------- khu hầm cuối: mái nhà chìm trong cát lún
ADOBE, ADOBE_D, TILE_A, TILE_B, WOOD = (0.76, 0.65, 0.49), (0.46, 0.35, 0.25), (0.74, 0.67, 0.56), (0.66, 0.53, 0.40), (0.50, 0.35, 0.23)


def rooftop(k, rng, w, d, h, crack=False, awning=None):
    """Mái bằng của nhà đất nung, đứng được. Gốc = giữa mặt mái; tường ăn sâu xuống `h` m (chân chìm trong cát). Nam = -y."""
    def tile(tone, c0):
        def fn(co, f):
            c = mix(tuple(v * 0.66 for v in c0), c0, (f.normal.z + 0.1) / 0.9)
            c = mix(c, (0.74, 0.60, 0.42), 0.55 * max(0.0, noise.noise(co * 0.55 + Vector((3, 1, 0))) + 0.12))      # cát bám từng mảng
            return tuple(v * tone for v in c)
        return fn
    def plaster(tone):
        def fn(co, f):
            c = mix(ADOBE, ADOBE_D, 0.35 * max(0.0, noise.noise(co * 0.8)) + 0.55 * max(0.0, min(1.0, (-co.z - 0.4) / max(1.4, h * 0.7))))
            return tuple(v * tone for v in c)
        return fn
    bad = 0.80 if crack else 1.0
    CUT = {(-1, 1): 4.6, (1, 1): 2.6, (1, -1): 4.8, (-1, -1): 3.2}         # đền: bốn góc sụp, mỗi góc một kiểu (Rooftop.CUTS trong game)
    def cutoff(x, y, g=0.0):
        return w > 12 and any(x * sx + y * sy > w / 2 + d / 2 - c + g for (sx, sy), c in CUT.items())
    # đá lát lệch hàng, mỗi viên một cỡ; vài góc vỡ, cát dồn vào góc mái
    ny = max(3, round(d / 1.30))
    ys = [-d / 2 + d * q / ny + (rng.uniform(-0.12, 0.12) if 0 < q < ny else 0.0) for q in range(ny + 1)]
    for j in range(ny):
        x, row = -w / 2, []
        while x < w / 2 - 0.01:
            L = rng.uniform(1.05, 2.0) * (0.8 if crack else 1.0)
            if w / 2 - x - L < 0.75:
                L = w / 2 - x
            row.append((x, x + L))
            x += L
        gone = {rng.randrange(len(row))} if crack and j in (1, 2) else set()
        for q, (x0, x1) in enumerate(row):
            if q in gone or cutoff((x0 + x1) / 2, (ys[j] + ys[j + 1]) / 2):
                continue
            m = Matrix.Translation(((x0 + x1) / 2, (ys[j] + ys[j + 1]) / 2, -0.12 + (rng.uniform(-0.08, 0.0) if crack else rng.uniform(-0.03, 0.0))))
            if crack:
                m = m @ Matrix.Rotation(rng.uniform(-0.08, 0.08), 4, "X") @ Matrix.Rotation(rng.uniform(-0.08, 0.08), 4, "Y") @ Matrix.Rotation(rng.uniform(-0.07, 0.07), 4, "Z")
            g = 0.10 if crack else 0.045
            k.block(m, (x1 - x0 - g, ys[j + 1] - ys[j] - g, 0.24), tile(rng.uniform(0.92, 1.06) * bad, mix(TILE_A, TILE_B, rng.random() ** 1.3)), 0.04, 0.02, rng)
    if not crack:              # cát gió dồn vào góc mái, mỏng dần vào trong
        spots = [(-1, 1), (1, -1)] if w < 12 else []
        for q, (sx, sy) in enumerate(spots):
            rx, ry = rng.uniform(1.7, 2.4) * (0.62 if w < 5 else 1.7 if w > 12 else 1.0), rng.uniform(1.2, 1.8) * (0.62 if w < 5 else 1.7 if w > 12 else 1.0)
            N = 14
            V = {}
            def hh(u, v, q=q):
                n = noise.noise(Vector((u * 2.3 + q * 5.1 + w, v * 2.3, 0.0)))
                return 0.30 * (1.0 - math.hypot(u, v) - 0.30 * n) - 0.02
            for a in range(N + 1):
                for c in range(N + 1):
                    u, v = 1.3 * a / N, 1.3 * c / N
                    V[a, c] = k.bm.verts.new((sx * (w / 2 - 0.16 - u * rx), sy * (d / 2 - 0.16 - v * ry), hh(u, v)))
            fs = []
            for a in range(N):
                for c in range(N):
                    if max(hh(1.3 * (a + s) / N, 1.3 * (c + t) / N) for s in (0, 1) for t in (0, 1)) > -0.02:
                        f = k.bm.faces.new([V[a, c], V[a + 1, c], V[a + 1, c + 1], V[a, c + 1]])
                        f.normal_update()
                        if f.normal.z < 0:
                            f.normal_flip()
                        f.smooth = True
                        fs.append(f)
            k.paint(fs, lambda co, f: mix((0.66, 0.52, 0.36), (0.82, 0.67, 0.47), co.z / 0.16))
            for vv in V.values():
                if not vv.link_faces:
                    k.bm.verts.remove(vv)
    # nền tối dưới khe gạch
    if w > 12:
        hw, hd = w / 2 - 0.15, d / 2 - 0.15
        plate(k, [(-hw + CUT[-1, -1], -hd), (hw - CUT[1, -1], -hd), (hw, -hd + CUT[1, -1]), (hw, hd - CUT[1, 1]), (hw - CUT[1, 1], hd), (-hw + CUT[-1, 1], hd), (-hw, hd - CUT[-1, 1]), (-hw, -hd + CUT[-1, -1])],
              -0.6, -0.24, lambda co, f: (0.20, 0.14, 0.10), 0.02)
        for (sx, sy), c in CUT.items():       # mép gãy: đá xây lởm chởm theo đường chéo
            n = max(3, round(c * 1.42 / 1.1))
            for r in range(4):
                for q in range(n):
                    t = (q + 0.5) / n
                    px, py = sx * (w / 2 - c * t), sy * (d / 2 - c * (1 - t))
                    off = rng.uniform(-0.25, 0.30)
                    z = -0.22 - 1.05 * r
                    k.block(Matrix.Translation((px - sx * (0.35 - off), py - sy * (0.35 - off), z)) @ Matrix.Rotation(-sx * sy * math.pi / 4 + rng.uniform(-0.15, 0.15), 4, "Z"), (c * 1.42 / n + 0.05, 0.9, 1.02 if r else 0.44),
                            worn(rng.uniform(0.82, 1.02) * (1 - 0.10 * r), -9), 0.09, 0.05, rng)
    else:
        k.block(Matrix.Translation((0, 0, -0.42)), (w - 0.3, d - 0.3, 0.30), lambda co, f: (0.16, 0.10, 0.07), 0.02, 0.0, rng)
    # gờ mái: đá dài lát quanh mép, nhô ra khỏi tường
    for ax, L, off in ((0, w, d / 2), (0, w, -d / 2), (1, d, w / 2), (1, d, -w / 2)):
        n = max(2, round(L / 1.5))
        for q in range(n):
            if rng.random() < (0.42 if crack else 0.09):
                continue
            u = -L / 2 + (q + 0.5) * L / n
            o = off + (0.05 if off > 0 else -0.05)
            if cutoff(*((u, o) if ax == 0 else (o, u)), -0.2):
                continue
            sz = (L / n - 0.05, 0.40, 0.36) if ax == 0 else (0.40, L / n - 0.05, 0.36)
            k.block(Matrix.Translation((u, o, -0.11) if ax == 0 else (o, u, -0.11)) @ Matrix.Rotation(rng.uniform(-0.012, 0.012), 4, "Z"), sz,
                    worn(rng.uniform(0.94, 1.06) * bad, -9), 0.06, 0.02, rng)
    # tường đất nung xây lớp to
    rows = max(2, round((h - 0.3) / 0.85))
    rh = (h - 0.3) / rows
    for r in range(rows):
        z = -0.32 - (r + 0.5) * rh
        for ax, L, off in ((0, w - 0.5, d / 2 - 0.38), (0, w - 0.5, -d / 2 + 0.38), (1, d - 0.5, w / 2 - 0.38), (1, d - 0.5, -w / 2 + 0.38)):
            n = max(2, round(L / 1.9))
            for q in range(n):
                u = -L / 2 + (q + 0.5) * L / n + (0.0 if r % 2 else 0.22)
                if cutoff(*((u, off) if ax == 0 else (off, u)), 0.3):
                    continue
                sz = (L / n - 0.02, 0.40, rh - 0.02) if ax == 0 else (0.40, L / n - 0.02, rh - 0.02)
                k.block(Matrix.Translation((u, off, z) if ax == 0 else (off, u, z)), sz, plaster(rng.uniform(0.94, 1.05) * bad), 0.035, 0.012, rng)
    # đầu xà gỗ thò ra dưới gờ mái
    for sy in (-1, 1):
        n = max(2, round(w / 1.45))
        for q in range(n):
            x = -w / 2 + (q + 0.5) * w / n + rng.uniform(-0.06, 0.06)
            y0 = sy * (d / 2 - 0.4)
            k.tube([Vector((x, y0, -0.56)), Vector((x + rng.uniform(-0.02, 0.02), y0 + sy * rng.uniform(0.78, 1.0), -0.57))], [0.115, 0.105], 7,
                   lambda co, f, t=rng.uniform(0.85, 1.1): tuple(v * t * (1.25 if abs(f.normal.y) > 0.8 else 1.0) for v in WOOD))
    if w > 12:                # đền: hàng cột đỡ mái ở mặt nam
        for q in range(7):
            x = -w / 2 + 1.1 + (w - 2.2) * q / 6
            if cutoff(x, -d / 2, 0.2):
                continue
            k.block(Matrix.Translation((x, -d / 2 - 0.10, -0.52)), (1.35, 0.95, 0.42), worn(1.0, -9), 0.06, 0.02, rng)
            k.tube([Vector((x, -d / 2 - 0.10, -0.7)), Vector((x, -d / 2 - 0.10, -2.2)), Vector((x, -d / 2 - 0.10, -h))], [0.44, 0.48, 0.54], 12, lambda co, f: mix((0.80, 0.68, 0.50), (0.46, 0.35, 0.25), max(0.0, min(1.0, (-co.z - 0.9) / 2.4))))
    # cửa sổ mặt nam
    if 3.0 < h and w < 12:
        for x in (-w * 0.27, w * 0.27):
            k.block(Matrix.Translation((x, -d / 2 + 0.16, -1.75)), (1.0, 0.10, 1.15), lambda co, f: (0.07, 0.05, 0.045), 0.01, 0.0, rng)
            k.block(Matrix.Translation((x, -d / 2 + 0.10, -1.08)), (1.45, 0.24, 0.20), lambda co, f: WOOD, 0.03, 0.01, rng)
            k.block(Matrix.Translation((x, -d / 2 + 0.10, -2.42)), (1.35, 0.26, 0.16), worn(0.95, -9), 0.03, 0.01, rng)
        if awning:
            for q in range(6):         # mái hiên vải sọc
                x = -0.95 + 0.38 * q
                c = awning if q % 2 == 0 else (0.84, 0.76, 0.60)
                k.block(Matrix.Translation((x, -d / 2 - 0.42, -1.26 - 0.03 * (q % 2))) @ Matrix.Rotation(0.42, 4, "X"), (0.37, 1.35, 0.05), lambda co, f, c=c: tuple(v * (0.72 + 0.3 * max(0, f.normal.z)) for v in c), 0.01, 0.0, rng)


# Phế tích: màu đỉnh là dữ liệu cho desert_ruin.gdshader (R = còn bao nhiêu vữa, G = sáng tối, B = loại)
def dat(r, g=0.75, t=0.0):
    return lambda co, f: (r, g, t)


WOODD, HOLED, DECK = dat(0.0, 0.8, 0.5), dat(0.0, 0.5, 1.0), 0.25


def prism(k, poly, to3, fn):
    """Khối phẳng: đa giác (u, z) kéo dày; to3(u, z, s) → điểm 3D, s = 0 mặt ngoài, 1 mặt trong."""
    A = [k.bm.verts.new(to3(u, z, 0)) for u, z in poly]
    B = [k.bm.verts.new(to3(u, z, 1)) for u, z in poly]
    n = len(poly)
    fs = [k.bm.faces.new([A[q], A[(q + 1) % n], B[(q + 1) % n], B[q]]) for q in range(n)]
    for R in (A, list(reversed(B))):
        fs += bmesh.ops.triangulate(k.bm, faces=[k.bm.faces.new(R)])["faces"]
    k.paint([f for f in fs if f.is_valid], fn)


def ruin(k, rng, w, d, h, cuts, north=0.55, floors=1, plaster=0.55, deck=True):
    """Nhà đá cổ sập dở. Gốc = giữa mặt mái (z = 0 là chỗ đứng), nam = -y. cuts = góc sụp [tây bắc, đông bắc, đông nam, tây nam] (m)."""
    hw, hd, T = w / 2, d / 2, 0.52
    nw, ne, se, sw = cuts
    P = [Vector(v) for v in ((-hw + sw, -hd), (hw - se, -hd), (hw, -hd + se), (hw, hd - ne), (hw - ne, hd), (-hw + nw, hd), (-hw, hd - nw), (-hw, -hd + sw))]
    corner = {1: se, 3: ne, 5: nw, 7: sw}
    for e in range(8):
        a, b_ = P[e], P[(e + 1) % 8]
        L = (b_ - a).length
        dr = (b_ - a) / L
        inn = Vector((-dr.y, dr.x))
        broken = e in corner and corner[e] > 1.0
        side = {0: "s", 2: "e", 4: "n", 6: "w"}.get(e, "c")
        # đỉnh tường gãy theo từng lớp đá
        u, top = 0.0, []
        s0 = rng.uniform(0, 90)
        while u < L - 0.01:
            du = min(L - u, rng.uniform(0.32, 0.85))
            if L - u - du < 0.3:
                du = L - u
            n = noise.noise(Vector((s0 + u * 0.55, 0.3, 0.0)))
            if broken:
                z = -0.05 - 1.1 * max(0.0, 0.35 + n) * math.sin(math.pi * (u + du / 2) / L)
            elif side == "n":
                z = north * (0.75 + 1.0 * n) if north > 0.3 else 0.12 + 0.12 * n
            else:
                z = 0.10 + 0.22 * n
            z = max(-1.2, round(z / 0.11) * 0.11) + 0.02
            top.append((u, u + du, z))
            u += du
        def to3(u, z, s, a=a, dr=dr, inn=inn):
            bat = 0.05 * max(0.0, -z)           # chân tường choãi nhẹ
            v = a + dr * u + inn * (T * s - (bat if s == 0 else 0.0))
            return Vector((v.x, v.y, z))
        pl = plaster * (0.55 if broken else 1.0)
        fn = lambda co, f, pl=pl: (pl * (0.35 if f.normal.z > 0.6 else 1.0), 0.78 + 0.22 * max(0.0, f.normal.z), 0.0)
        ops = []
        if side == "s":
            for lv in range(floors):
                z0 = -1.02 - 2.75 * lv
                xs = [L * 0.22, L * 0.80] if 5 < L < 9 else [L * q for q in (0.10, 0.27, 0.73, 0.90)] if L >= 9 else [L * 0.5]
                ops += [(x - 0.36, x + 0.36, z0 - 0.42, z0 + 0.40, "w") for x in xs]
                if L > 5 and lv == floors - 1:
                    ops.append((L * 0.50 - 0.55, L * 0.50 + 0.55, -h, z0 + 0.36, "d"))
        elif side in "ew" and L > 3.5:
            ops = [(L * 0.5 - 0.34, L * 0.5 + 0.34, -1.44 - 2.75 * lv, -0.64 - 2.75 * lv, "w") for lv in range(floors)]
        cutsu = sorted({0.0, L} | {v for o in ops for v in o[:2]})
        for u0, u1 in zip(cutsu, cutsu[1:]):
            mid = (u0 + u1) / 2
            here = sorted([o for o in ops if o[0] < mid < o[1]], key=lambda o: o[2])
            prof = [(max(u0, x0), min(u1, x1), z) for x0, x1, z in top if x1 > u0 + 1e-4 and x0 < u1 - 1e-4]
            up = []
            for x0, x1, z in prof:
                up += [(x0, z), (x1, z)]
            zlow = -h
            for o in here:
                if o[2] > zlow + 0.01:
                    prism(k, [(u0, zlow), (u1, zlow), (u1, o[2]), (u0, o[2])], to3, fn)
                zlow = o[3]
            prism(k, [(u0, zlow), (u1, zlow)] + list(reversed(up)), to3, fn)
        for o in ops:
            m = (o[0] + o[1]) / 2
            wd = o[1] - o[0]
            prism(k, [(o[0] - 0.1, o[2]), (o[1] + 0.1, o[2]), (o[1] + 0.1, o[3]), (o[0] - 0.1, o[3])], lambda u, z, s: to3(u, z, 0.72 + 0.1 * s), HOLED)
            prism(k, [(o[0] - 0.26, o[3] - 0.02), (o[1] + 0.26, o[3] - 0.02), (o[1] + 0.24, o[3] + 0.17), (o[0] - 0.24, o[3] + 0.17)], lambda u, z, s: to3(u, z, -0.12 + 1.0 * s), WOODD if o[4] == "d" or rng.random() < 0.5 else dat(0.0, 0.95))
            if o[4] == "w":
                prism(k, [(o[0] - 0.14, o[2] - 0.13), (o[1] + 0.14, o[2] - 0.13), (o[1] + 0.14, o[2]), (o[0] - 0.14, o[2])], lambda u, z, s: to3(u, z, -0.14 + 0.9 * s), dat(0.0, 0.95))
        if side == "s":          # đầu xà gỗ, chỗ còn chỗ gãy
            n = max(3, round(L / 1.25))
            for q in range(n):
                x = L * (q + 0.5) / n + rng.uniform(-0.1, 0.1)
                if rng.random() < 0.25:
                    continue
                p0, p1 = to3(x, -0.36, 0.5), to3(x, -0.37, -rng.uniform(0.35, 0.95))
                k.tube([p0, p1], [0.10, 0.09], 6, WOODD)
        if broken:              # góc sụp: xà gãy chìa ra, đá đổ chất đống dưới cát
            n = max(2, round(L / 0.95))
            for q in range(n):
                x = L * (q + 0.5) / n
                p0, p1 = to3(x, -0.24, 2.2), to3(x + rng.uniform(-0.25, 0.25), -0.24 - rng.uniform(0.0, 0.5), -rng.uniform(-0.3, 1.5))
                k.tube([p0, p1], [0.11, 0.08], 6, WOODD)
            for q in range(int(5 + L * 2.2)):
                p = to3(rng.uniform(0.0, L), 0.0, -rng.uniform(0.4, 3.0))
                s = rng.uniform(0.22, 0.62)
                m = Matrix.Translation((p.x, p.y, -h + (1.55 if h < 5 else 1.45) + rng.uniform(-0.15, 0.25))) @ Matrix.Rotation(rng.uniform(0, 3), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.5, 0.5), 4, "X")
                k.block(m, (s * 1.35, s, s * 0.8), dat(0.0, rng.uniform(0.6, 0.95)), 0.05, 0.05, rng)
    if not deck:
        return
    # mặt mái đất nện: lồi lõm nhẹ, cát dồn chân tường
    C = []
    for q in range(8):
        a, b_ = P[q] * (1 - 0.30 / P[q].length), P[(q + 1) % 8] * (1 - 0.30 / P[(q + 1) % 8].length)
        m = max(1, round((b_ - a).length / 0.7))
        C += [a.lerp(b_, t / m) for t in range(m)]
    def hz(p):
        e = max(abs(p.x) / hw, abs(p.y) / hd)
        v = Vector((p.x, p.y, 0.0))
        return 0.022 * noise.noise(v * 0.9) + 0.13 * max(0.0, (e - 0.80) / 0.2) * (0.5 + noise.noise(v * 0.8 + Vector((5, 0, 0))))
    R = []
    for s in (1.0, 0.93, 0.85, 0.74, 0.60, 0.44, 0.26):
        R.append([k.bm.verts.new((p.x * s, p.y * s, hz(p * s))) for p in C])
    o = k.bm.verts.new((0, 0, 0))
    n = len(C)
    fs = [k.bm.faces.new([A[q], A[(q + 1) % n], B[(q + 1) % n], B[q]]) for A, B in zip(R, R[1:]) for q in range(n)]
    fs += [k.bm.faces.new([R[-1][q], R[-1][(q + 1) % n], o]) for q in range(n)]
    for f in fs:
        f.normal_update()
        f.smooth = True
    k.paint(fs, lambda co, f: (0.5, 0.80, DECK))
    # đá rơi rải rác sát chân tường, vài thanh gỗ
    for q in range(int(w * 1.6)):
        a = rng.uniform(0, 6.28)
        rr = rng.uniform(0.80, 0.90)
        x, y = max(-1, min(1, math.cos(a) * 1.35)) * hw * rr, max(-1, min(1, math.sin(a) * 1.35)) * hd * rr
        if any(x * sx + y * sy > hw + hd - c - 0.5 for (sx, sy), c in (((-1, 1), nw), ((1, 1), ne), ((1, -1), se), ((-1, -1), sw))):
            continue
        s = rng.uniform(0.10, 0.27)
        k.block(Matrix.Translation((x, y, s * 0.25)) @ Matrix.Rotation(rng.uniform(0, 3), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "X"), (s * 1.5, s, s * 0.8), dat(0.0, rng.uniform(0.7, 1.0)), 0.03, 0.02, rng)


def temple(k, rng, w=19.0, d=19.0, h=4.2):
    """Mái đền cuối khu: cùng kiểu phế tích với các nhà, rộng hơn; nền đá lát cũ lộ ra từng mảng giữa đất cát, vài chân cột gãy sát mép."""
    cuts = (4.6, 2.6, 4.8, 3.2)
    ruin(k, rng, w, d, h, cuts, 0.55, 1, 0.42)
    def inside(x, y, g):
        nw, ne, se, sw = cuts
        return max(abs(x) - w / 2, abs(y) - d / 2) < -g and not any(x * sx + y * sy > (w + d) / 2 - c - g for (sx, sy), c in (((-1, 1), nw), ((1, 1), ne), ((1, -1), se), ((-1, -1), sw)))
    y = -d / 2 + 0.8
    while y < d / 2 - 0.8:
        rh = rng.uniform(0.95, 1.45)
        x = -w / 2 + rng.uniform(0.4, 1.4)
        while x < w / 2 - 0.8:
            L = rng.uniform(1.0, 2.1)
            cx, cy = x + L / 2, y + rh / 2
            n = noise.noise(Vector((cx * 0.17, cy * 0.17, 4.0))) + 0.35 * noise.noise(Vector((cx * 0.6, cy * 0.6, 9.0)))
            if n > -0.04 and rng.random() < 0.90 and inside(cx, cy, 1.5):
                sink = 0.05 * max(0.0, min(1.0, (n + 0.04) / 0.3))             # rìa mảng chìm dần dưới đất
                m = Matrix.Translation((cx, cy, -0.095 + sink + rng.uniform(-0.012, 0.012))) @ Matrix.Rotation(rng.uniform(-0.035, 0.035), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.012, 0.012), 4, "X")
                k.block(m, (L - 0.07, rh - 0.07, 0.24), dat(rng.uniform(0.80, 1.0), rng.uniform(0.70, 0.95)), 0.05, 0.05, rng)
            x += L
        y += rh
    # chân cột gãy sát mép bắc và đông (ngoài lối đi và chỗ đánh)
    for x, y, t in ((-3.5, 8.0, 0.95), (3.5, 8.0, 0.55), (8.2, -1.6, 0.6), (-8.1, 1.2, 0.35)):
        k.block(Matrix.Translation((x, y, 0.10)) @ Matrix.Rotation(rng.uniform(-0.1, 0.1), 4, "Z"), (1.25, 1.25, 0.34), dat(0.0, 0.85), 0.06, 0.03, rng)
        top = [Vector((x, y, 0.2)), Vector((x, y, 0.2 + t * 0.6)), Vector((x + 0.03, y, 0.2 + t))]
        k.tube(top, [0.47, 0.45, 0.43], 12, dat(0.10, 0.92))


def ruin_crack(k, rng, w, d, h):
    """Mái gỗ mục: tường đá bốn phía, trên gác ván khô cong vênh, hở lỗ nhìn xuống hố tối."""
    ruin(k, rng, w, d, h, (0.3, 0.3, 0.3, 0.3), 0.0, 1, 0.3, False)
    for q in range(4):
        y = -d / 2 + 0.6 + (d - 1.2) * q / 3
        k.tube([Vector((-w / 2 - 0.3, y, -0.16)), Vector((w / 2 + 0.3, y + rng.uniform(-0.1, 0.1), -0.16))], [0.11, 0.10], 6, WOODD)
    x, q = -w / 2 + 0.12, 0
    while x < w / 2 - 0.2:
        ww = rng.uniform(0.24, 0.40)
        a, b_ = -d / 2 + rng.uniform(-0.12, 0.35), d / 2 - rng.uniform(-0.12, 0.35)
        parts = [(a, b_)]
        if q % 3 == 1:
            m = rng.uniform(-0.9, 0.9)
            parts = [(a, m - rng.uniform(0.25, 0.6)), (m + rng.uniform(0.25, 0.6), b_)]
        g = rng.uniform(0.62, 1.0)
        for y0, y1 in parts:
            k.block(Matrix.Translation((x + ww / 2, (y0 + y1) / 2, -0.03 + rng.uniform(-0.02, 0.03))) @ Matrix.Rotation(rng.uniform(-0.07, 0.07), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.03, 0.03), 4, "X"),
                    (ww - 0.05, y1 - y0, 0.07), dat(0.0, g, 0.5), 0.012, 0.015, rng)
        x += ww
        q += 1
    k.block(Matrix.Translation((0, 0, -1.2)), (w - 0.9, d - 0.9, 0.1), HOLED, 0.01, 0.0, rng)


# ---------------------------------------------------------------- phòng tập đánh Thú đội sọ: cột cụt + vòng đá giữa phòng
PAINT_B, PAINT_G = (0.13, 0.46, 0.58), (0.98, 0.70, 0.22)


# ---------------------------------------------------------------- vách đá có rãnh cát tràn (khu hầm cuối, 31/12/2026)
# Đường cát chảy (nam +, cao): PHẢI giống PATH của components/desert/sand_falls.gd
FALL_PATH = [(-8.6, 8.5), (-5.2, 8.1), (-4.4, 7.2), (-3.5, 5.8), (-2.7, 4.45), (-1.9, 3.35), (-1.1, 2.35), (-0.3, 1.45), (0.7, 0.62), (1.8, 0.12), (4.4, -0.1)]


def crag(k, c, s, seed, g=0.86):
    """Tảng đá: khối cầu bị chặt bởi các mặt phẳng ngẫu nhiên, chân ăn xuống cát."""
    r = random.Random(seed)
    pl = []
    for q in range(9):
        a, e = r.uniform(0, 6.283), r.uniform(-0.15, 0.55)
        pl.append((Vector((math.cos(a) * math.cos(e), math.sin(a) * math.cos(e), math.sin(e))), r.uniform(0.62, 0.86)))
    pl.append((Vector((r.uniform(-0.25, 0.25), r.uniform(-0.3, 0.1), 1)).normalized(), r.uniform(0.70, 0.85)))
    m = bmesh.ops.create_icosphere(k.bm, subdivisions=3, radius=1.0)
    for v in m["verts"]:
        p = v.co.copy()
        for n, d in pl:
            h = p.dot(n)
            if h > d:
                p -= n * (h - d)
        p += p.normalized() * 0.05 * noise.noise(p * 3.1 + Vector((seed, 0, 0)))
        v.co = Vector((p.x * s[0], p.y * s[1], p.z * s[2])) + Vector(c)
    fs = list({f for v in m["verts"] for f in v.link_faces})
    for f in fs:
        f.normal_update()
    k.paint(fs, lambda co, f: (max(0.0, min(0.95, (f.normal.z - 0.72) * 3.0 + max(0.0, 0.55 - co.z) * 0.9)), g, 0.0))


def fall_cliff(k, rng, x0, x1, tl, tr, lanes, cols=5.5):
    """Một mảng vách đá nhiều lớp trầm tích từ x0 tới x1. Hai đầu: thấp dần trong tl / tr mét, hoặc 0 = quành góc chạy về phía bắc rồi chui vào
    vách hầm (đứng trên mái cao nhìn ngang vẫn là khối đá đặc). Mặt trên lùi vào trong thì tối dần (màu đỉnh B). lanes: [x, bề rộng, nhô ra nam (m)] –
    chỗ cát tràn từ mặt vách xuống. Màu đỉnh: R = cát phủ, G = sáng tối. Gốc = chân dòng cát, ngang mặt cát."""
    def N(x, y, z=0.0): return noise.noise(Vector((x, y, z)))
    def ss(a, b, x):
        t = max(0.0, min(1.0, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    PT = [(-a, b - 0.2) for a, b in FALL_PATH]                      # (bắc, cao) của đáy rãnh
    def chute(z):
        if z >= PT[0][1]:                      # cao hơn đầu dòng: ở tít phía sau, không phải ở chân dòng
            return PT[0][0]
        for (a0, b0), (a1, b1) in zip(PT, PT[1:]):
            if b1 <= z <= b0:
                return a0 + (a1 - a0) * (z - b0) / (b1 - b0)
        return PT[-1][0]
    def top(y):
        for (a0, b0), (a1, b1) in zip(PT, PT[1:]):
            if a1 <= y <= a0:
                return b0 + (b1 - b0) * (y - a0) / (a1 - a0)
        return PT[0][1]
    hs = [rng.uniform(-0.5, 0.5) for _ in range(20)]
    def lane(x, z): return min(abs(x - a - 0.22 * N(z * 0.5, a)) / (1.45 * w * (1 + 0.18 * N(z * 0.9, a + 3.0))) for a, w, d in lanes)
    def off(x):
        ws = [(math.exp(-((x - a) / 3.0) ** 2) + 1e-4, d) for a, w, d in lanes]
        return sum(a * d for a, d in ws) / sum(a for a, d in ws)
    LIP = 7.9
    def H(x):
        m = 1 - ss(0.80, 1.45, lane(x, 7.0))
        j = 0.5 * N(x * 1.1, 6.0)
        h = (8.7 + 0.8 * N(x * 0.42, 1.7) + 0.5 * N(x * 1.3, 4.0)) * (ss(0.0, tl, x - x0 + j * min(1.0, tl)) if tl else 1.0) * (ss(0.0, tr, x1 - x + j) if tr else 1.0)
        return max(0.05, h + (LIP - h) * m)
    def face(x, z):
        q = (z + 0.35 * N(x * 0.45, 2.0) + 0.03 * x) / 0.72
        b = math.floor(q)
        fr = q - b
        a, c = hs[int(b) % 20], hs[int(b + 1) % 20]
        lay = a + (c - a) * ss(0.80, 1.0, fr) - 0.16 * (1 - ss(0.0, 0.16, fr))      # lớp đá nhô thụt, rãnh giữa lớp
        joint = abs(N(x * 0.75 + b * 1.7, b * 0.9, 5.0))                            # khe đứng
        y = 0.7 + 0.30 * z + 1.25 * N(x * 0.33, z * 0.22, 1.0) + 0.42 * N(x * 0.95, z * 0.7, 2.0) + 0.11 * N(x * 3.1, z * 2.6, 3.0)
        y += 0.42 * (1 - ss(0.0, 0.10, joint)) - 0.62 * lay - 1.5 * (1 - ss(0.0, 3.2, z)) * (0.6 + 0.8 * N(x * 0.45, 7.0))
        return y + (chute(z) - y) * (1 - ss(0.80, 1.45, lane(x, z)))
    def f(u, v):
        x = x0 + (x1 - x0) * u
        h = H(x)
        if v <= 1.0:
            z = -0.7 + v * (h + 0.7)
            return Vector((x, face(x, z) - off(x), z))
        t = v - 1.0
        y = face(x, h) + 5.5 * t
        z = h + 0.35 * N(x * 0.8, y * 0.7) - 0.35 * N(x * 0.8, face(x, h) * 0.7) + 0.34 * math.floor(2.6 * t + 0.8 * N(x * 0.5, t * 2)) * min(1.0, h)
        m = 1 - ss(0.80, 1.45, lane(x, 7.0))
        return Vector((x, y - off(x), z + (top(y) - z) * m))
    RC, SIDE, SLANT, NV0 = 1.0, 5.0, 2.6, 44
    def rough(x, z):
        q = (z + 0.35 * N(x * 0.45, 2.0) + 0.03 * x) / 0.72
        b = math.floor(q)
        lay = hs[int(b) % 20] + (hs[int(b + 1) % 20] - hs[int(b) % 20]) * ss(0.80, 1.0, q - b) - 0.16 * (1 - ss(0.0, 0.16, q - b))
        return 0.55 * N(x * 0.5, z * 0.3, 1.0) + 0.42 * N(x * 0.95, z * 0.7, 2.0) + 0.11 * N(x * 3.1, z * 2.6, 3.0) - 0.62 * lay
    fade = {}
    def column(sg, xe, s):
        """Một cột đỉnh. s = mét đi quá đầu mặt vách (0 = còn ở mặt vách); sg = -1 đầu tây, 1 đầu đông."""
        xf = xe - sg * RC if s > 0 else xe          # cột mặt vách mà góc quành tựa vào
        out = []
        h = H(xf)
        rim = None
        for b in range(57):
            v = b / NV0 if b <= NV0 else 1.0 + (b - NV0) / (56 - NV0)
            base = f((xf - x0) / (x1 - x0), v)
            if s <= 0:
                p = base
                d = max(0.0, v - 1.0) * 5.5
                if v > 1.0:                            # gần đầu quành thì tính cả khoảng cách tới mặt bên
                    d = min([d] + ([xe - x0 + 0.3] if not tl else []) + ([x1 - xe + 0.3] if not tr else []))
            else:
                sag = 2.6 * ss(0.0, 0.55, (s - RC * math.pi / 2) / SIDE)      # càng về phía bắc càng thấp, chui dưới mép vách hầm
                vz = min(v, 1.0)
                z = -0.7 + vz * (h - sag + 0.7)
                cy = face(xf, z) - off(xf)
                arc = RC * math.pi / 2
                fi = min(s, arc) / RC
                t = max(0.0, s - arc) / SIDE
                cx = xf + sg * (RC - 0.10 * z + 0.7 * (1 - ss(0.0, 2.6, z)) - rough(xf + sg * s, z) * ss(0.0, 1.2, s))      # mặt bên, hơi ngả vào
                w = cx - xf
                p = Vector((xf + w * math.sin(fi) - sg * SLANT * t * t, cy + RC * (1 - math.cos(fi)) + SIDE * t, z))
                d = 0.0
                if v > 1.0:                            # mặt trên: từ mép bên lùi vào tới cột cuối của mặt vách
                    m = v - 1.0
                    tx = xf
                    y1 = max(p.y, cy)
                    g = f((xf - x0) / (x1 - x0), 1.0 + min(1.0, max(0.0, (y1 - cy) / 5.5)))
                    q = Vector((tx, y1, g.z - sag))
                    p = p.lerp(q, m)
                    d = min(m * RC * 1.3, y1 - cy + 0.3)
            out.append(k.bm.verts.new(p))
            fade[tuple(round(e, 3) for e in p)] = ss(0.8, 2.7, d) * ss(4.5, 6.5, p.z)
        return out
    nu = int((x1 - x0) * cols)
    nside = 26
    La = RC * math.pi / 2 + SIDE
    xa, xb = (x0 if tl else x0 + RC), (x1 if tr else x1 - RC)
    C = [] if tl else [column(-1, x0, La * q / nside) for q in range(nside, 0, -1)]
    C += [column(0, xa + (xb - xa) * a / nu, 0.0) for a in range(nu + 1)]
    C += [] if tr else [column(1, x1, La * q / nside) for q in range(1, nside + 1)]
    nu, nv = len(C) - 1, 56
    V = [[C[a][b] for a in range(nu + 1)] for b in range(nv + 1)]
    fs = []
    for b in range(nv):
        for a in range(nu):
            q = k.bm.faces.new([V[b][a], V[b][a + 1], V[b + 1][a + 1], V[b + 1][a]])
            q.smooth = True
            fs.append(q)
    k.bm.normal_update()
    key = lambda co: tuple(round(e, 3) for e in co)
    nz = {key(v.co): abs(v.normal.z) for r in V for v in r}
    def col(co, q):
        dust = ss(0.55, 0.92, nz.get(key(co), 0.0)) * (0.75 + 0.5 * N(co.x * 0.9, co.y * 0.9)) + 0.8 * ss(0.5, 0.0, co.z + 0.3 * N(co.x * 1.5, 0))
        lay = 0.90 + 0.22 * hs[int(math.floor((co.z + 0.35 * N(co.x * 0.45, 2.0) + 0.03 * co.x) / 0.72)) % 20]
        return (max(0.0, min(0.95, dust)), lay, fade.get(key(co), 0.0))
    k.paint(fs, col)
    for q in range(int((x1 - x0) * 0.55)):
        x = rng.uniform(x0 + 1.0, x1 - 1.0)
        t = rng.uniform(0.22, 0.7)
        if lane(x, 0) >= 1.5:
            crag(k, (x, -0.35 - off(x) + rng.uniform(-0.6, 0.6), 0.0), (t * 1.15, t, t * 0.8), 50 + q)


# ---------------------------------------------------------------- sân đền Nhân Sư (khu 6, 31/12/2026)
OLD, OLD_S, OLD_L = (0.885, 0.782, 0.675), (0.575, 0.470, 0.365), (0.965, 0.885, 0.775)


def old(tone=1.0, foot=0.5):
    """Đá đền cũ: mặt trên bạc nắng, mặt đứng sẫm hơn, chân lấm cát, loang ố từng mảng."""
    def fn(co, f):
        c = mix(OLD_S, OLD, (f.normal.z + 0.75) / 1.1)
        c = mix(c, OLD_L, 0.55 * max(0.0, f.normal.z - 0.5) * 2.0)
        c = tuple(v * tone for v in c)
        c = mix(c, tuple(v * 0.72 for v in c), max(0.0, noise.noise(co * 0.9 + Vector((3, 7, 1)))) * 0.9)
        return mix(PAVE_D, c, 0.35 + (co.z - 0.02) / foot) if co.z < foot else c
    return fn


def court_floor(k, rng):
    """Nền sân tròn: viền đá quanh sân (vài viên mất, vài viên lún nghiêng), một vòng đá phẳng và bệ tròn giữa sân. Chừa lối vào phía nam."""
    n = 30
    for q in range(n):
        a = 2 * math.pi * (q + 0.5) / n
        off = abs((a - 1.5 * math.pi + math.pi) % (2 * math.pi) - math.pi)
        if off < 0.27 or q in (4, 13, 22):
            continue
        w = math.pi / n - 0.012
        sink = rng.choice([0.0, 0.0, 0.0, -0.05, -0.10])
        arc(k, a - w, a + w, 9.55 + rng.uniform(-0.05, 0.05), 10.45, -0.35, 0.24 + sink, old(rng.uniform(0.90, 1.05), 0.10), rng, 0.05, 4, 0.03, rng.uniform(-0.05, 0.05))
    for q in range(22):                                            # vòng đá phẳng chìm ngang mặt sân
        a = 2 * math.pi * (q + 0.5) / 22
        if q in (3, 9, 16):
            continue
        w = math.pi / 22 - 0.010
        arc(k, a - w, a + w, 5.55, 6.25, -0.30, 0.045 + rng.uniform(-0.012, 0.010), old(rng.uniform(0.86, 0.98), 0.02), rng, 0.03, 4, 0.012)
    for r0, r1, m, top in ((1.35, 2.45, 9, 0.065), (2.52, 3.45, 14, 0.055)):      # bệ tròn thấp Nhân Sư đứng
        for q in range(m):
            a = 2 * math.pi * (q + 0.5) / m + r0
            w = math.pi / m - 0.012 / r0 * 1.6
            arc(k, a - w, a + w, r0, r1, -0.30, top + rng.uniform(-0.015, 0.012), old(rng.uniform(0.90, 1.06), 0.02), rng, 0.035, 5, 0.012)
    plate(k, [(math.cos(2 * math.pi * q / 14) * 1.28, math.sin(2 * math.pi * q / 14) * 1.28) for q in range(14)], -0.3, 0.07, old(1.02, 0.02), 0.04, None, rng, 0.01)


def _drum(k, rng, c, r, h, m, fn, snap=0.0):
    """Một khúc thân cột (trục z của ma trận m); snap > 0: đầu trên gãy xiên."""
    a0 = len(k.bm.verts)
    k.bm.verts.ensure_lookup_table()
    fs = k.tube([Vector((0, 0, z)) for z in (0, 0.05, h - 0.05, h)], [r - 0.045, r, r * 0.985, r * 0.985 - 0.045], 14, lambda co, f: (0, 0, 0))
    vs = list({v for f in fs for v in f.verts})
    tw, sd = rng.uniform(0, 0.4), rng.uniform(0, 50)
    for v in vs:
        if snap and v.co.z > h * 0.6:
            v.co.z += snap * (v.co.x / r) + 0.22 * noise.noise(Vector((v.co.x * 3 + sd, v.co.y * 3, 0)))
        v.co = m @ Vector(c) + m.to_3x3() @ (Matrix.Rotation(tw, 3, "Z") @ v.co)
    bmesh.ops.recalc_face_normals(k.bm, faces=fs)
    k.paint(fs, fn)


def _base(k, rng, z=0.0):
    k.block(Matrix.Translation((0, 0, z + 0.10)) @ Matrix.Rotation(rng.uniform(-0.04, 0.04), 4, "Z"), (1.75, 1.75, 0.46), old(0.96), 0.06, 0.03, rng)
    k.tube([Vector((0, 0, z + q)) for q in (0.30, 0.38, 0.52, 0.60)], [0.70, 0.76, 0.76, 0.62], 16, old(1.02))


def court_column(k, rng, h, whole):
    _base(k, rng)
    z, r, q = 0.58, 0.56, 0
    I = Matrix.Identity(4)
    while z < h - 0.3:
        d = min(1.25, h - z)
        last = z + d >= h - 0.3
        _drum(k, rng, (rng.uniform(-0.025, 0.025), rng.uniform(-0.025, 0.025), z), r, d - 0.015, I, old(rng.uniform(0.92, 1.05)), 0.0 if whole or not last else 0.34)
        z += d
        r -= 0.012
    if whole:
        k.tube([Vector((0, 0, z + q)) for q in (0.0, 0.10, 0.30, 0.36)], [r - 0.02, r + 0.04, r + 0.22, r + 0.20], 16, old(1.0))
        k.block(Matrix.Translation((0, 0, z + 0.50)) @ Matrix.Rotation(rng.uniform(-0.05, 0.05), 4, "Z"), (1.55, 1.55, 0.30), old(1.05), 0.06, 0.04, rng)
    for q in range(3):
        a = rng.uniform(0, 6.28)
        crag2(k, (math.cos(a) * 1.15, math.sin(a) * 1.15, 0.02), rng.uniform(0.14, 0.28), rng)


def crag2(k, c, s, rng):
    m = Matrix.Translation(c) @ Matrix.Rotation(rng.uniform(0, 3), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "X")
    k.block(m, (s * 2, s * rng.uniform(1.2, 1.8), s * 1.2), old(rng.uniform(0.85, 1.0), 0.25), s * 0.22, s * 0.22, rng)


def court_column_fallen(k, rng):
    """Cột đổ: chân đế còn trơ, các khúc thân lăn thành hàng về phía +x, đầu cột nằm úp cuối hàng."""
    _base(k, rng, -0.06)
    x = 1.35
    for q in range(3):
        L = rng.uniform(1.15, 1.35)
        m = Matrix.Translation((x, 0.10 * q + rng.uniform(-0.14, 0.14), 0.34 - 0.05 * q)) @ Matrix.Rotation(rng.uniform(-0.16, 0.16), 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "Y")
        _drum(k, rng, (0, 0, 0), 0.54 - 0.01 * q, L, m, old(rng.uniform(0.90, 1.03), 0.35), 0.25 if q == 0 else 0.0)
        x += L + rng.uniform(0.10, 0.30)
    k.block(Matrix.Translation((x + 0.45, 0.2, 0.25)) @ Matrix.Rotation(0.5, 4, "Z") @ Matrix.Rotation(1.05, 4, "Y"), (1.45, 1.45, 0.32), old(1.0, 0.3), 0.06, 0.04, rng)
    for q in range(4):
        crag2(k, (rng.uniform(0.8, x), rng.choice([-1, 1]) * rng.uniform(0.7, 1.0), 0.02), rng.uniform(0.14, 0.26), rng)


def _course(k, rng, x0, x1, depth, z, h, y=0.0, tone=1.0):
    """Một hàng đá xây dọc x, mỗi viên dài ngắn khác nhau."""
    x = x0
    while x < x1 - 0.05:
        L = min(rng.uniform(0.85, 1.45), x1 - x)
        if x1 - x - L < 0.5:
            L = x1 - x
        k.block(Matrix.Translation((x + L / 2, y + rng.uniform(-0.03, 0.03), z + h / 2)) @ Matrix.Rotation(rng.uniform(-0.012, 0.012), 4, "Z"),
                (L - 0.035, depth, h - 0.03), old(tone * rng.uniform(0.88, 1.04)), 0.055, 0.03, rng)
        x += L


def court_gate(k, rng):
    """Tường đền phía bắc sân, chắn bão: khối giữa cao 5,6 m xây kín (cửa cũ bị bịt đá), mặt trên phẳng rộng 5 m cho Nhân Sư đứng; hai cánh tường
    thấp dần ra hai bên, mẻ góc; chân tường có hai bậc thềm, đá vỡ và cát dồn. Mặt trước ở y = -1,05, lưng ở y = 1,75."""
    H = 0.70
    yc, dp = 0.35, 2.8
    ends = [(-9.6, 9.4), (-9.3, 9.2), (-9.2, 8.7), (-8.5, 8.3), (-8.1, 7.3), (-7.0, 6.4), (-5.9, 4.7)]
    for q, (a, e) in enumerate(ends):
        w = 0.04 * q
        for x0, x1 in ((a, -4.55), (4.55, e)):                     # hai cánh
            if x1 - x0 > 0.4:
                _course(k, rng, x0, x1, dp - 0.7 - 2 * w, q * H, H, yc, 0.96)
    for q in range(8):                                             # khối giữa: hai trụ nhô ra trước, lòng cửa lùi vào
        w = 0.03 * q
        for sg in (-1, 1):
            a, e = sorted((sg * 4.6 - sg * w, sg * 2.35))
            _course(k, rng, a, e, dp - 2 * w, q * H, H, yc)
        _course(k, rng, -2.38, 2.38, dp - (0.9 if q < 6 else 0.1), q * H, H, yc + (0.35 if q < 6 else 0.0), 0.90 if q < 6 else 1.03)
    x = -4.85                                                       # gờ mái: phiến đá lát trên bệ
    while x < 4.8:
        L = min(rng.uniform(1.3, 1.9), 4.85 - x)
        k.block(Matrix.Translation((x + L / 2, yc, 8 * H + 0.16)), (L - 0.03, dp + 0.35, 0.34), old(rng.uniform(1.0, 1.08)), 0.07, 0.03, rng)
        x += L
    for sg, x, z in ((-1, -5.4, 7), (-1, -7.4, 5), (1, 6.8, 5), (1, 5.5, 6), (1, 8.4, 3), (-1, -8.7, 3)):      # viên còn sót trên đỉnh cánh tường
        k.block(Matrix.Translation((x, yc + rng.uniform(-0.4, 0.5), z * H + 0.24)) @ Matrix.Rotation(rng.uniform(-0.3, 0.3), 4, "Z"), (0.95, 0.9, 0.52), old(1.02), 0.08, 0.05, rng)
    for y, h, w in ((-1.40, 0.52, 5.4), (-2.0, 0.40, 6.4)):         # hai bậc thềm trước cửa
        _course(k, rng, -w / 2, w / 2, 0.75, -0.30, h, y)
    for q in range(12):                                            # đá vỡ dồn ở chân cửa bịt
        x, y = rng.uniform(-1.9, 1.9), rng.uniform(-1.15, -0.55)
        crag2(k, (x, y, max(0.1, rng.uniform(0.2, 1.0) * (1.25 - 0.35 * abs(x)))), rng.uniform(0.26, 0.48), rng)
    for q in range(12):                                            # đá rơi quanh chân
        crag2(k, (rng.choice([-1, 1]) * rng.uniform(3.4, 9.2), -rng.uniform(1.1, 1.9), 0.02), rng.uniform(0.16, 0.38), rng)


def court_banner(k, rng, W, L):
    """Dải cờ cũ treo sát mặt tường (gốc = giữa thanh treo, vải buông xuống, mặt nhìn nam): nếp gấp dọc, gấu rách, phai màu dần xuống dưới."""
    nx, ny, sd = 16, 26, rng.uniform(0, 40)
    tear = [0.10 + 0.30 * abs(noise.noise(Vector((i * 0.55 + sd, 0, 0)))) + (0.22 if i % 5 == 2 else 0.0) for i in range(nx + 1)]
    V = []
    for j in range(ny + 1):
        t = j / ny
        row = []
        for i in range(nx + 1):
            u = i / nx - 0.5
            z = -t * L * (1.0 - tear[i] * (0.6 + 0.4 * abs(u) * 2))
            fold = 0.055 * math.sin(u * 17.0 + 1.2 * t + sd) * (0.35 + 0.65 * t)
            row.append(k.bm.verts.new((u * W * (1.0 - 0.10 * t) + 0.05 * math.sin(t * 5 + sd) * t, -0.16 - fold - 0.10 * t, z)))
        V.append(row)
    fs = []
    for j in range(ny):
        for i in range(nx):
            f = k.bm.faces.new([V[j][i], V[j + 1][i], V[j + 1][i + 1], V[j][i + 1]])
            f.normal_update()
            fs.append(f)
    def dye(co, f):
        t = -co.z / L
        c = mix((0.40, 0.80, 0.765), (0.26, 0.62, 0.60), 0.5 + 0.5 * math.sin(co.x / W * 17.0 + 1.2 * t + sd + 1.4))
        if abs(abs(co.x) / W - 0.36) < 0.045:
            c = mix(c, (0.97, 0.82, 0.52), 0.8)                   # hai đường viền vàng phai
        return mix(c, PAVE_D, 0.15 + 0.45 * max(0.0, t - 0.35))
    k.paint(fs, dye)
    for f in fs:                                                   # alpha = độ dính: gấu cờ khẽ đung đưa theo gió
        for lp in f.loops:
            c = lp[k.col]
            lp[k.col] = (c[0], c[1], c[2], 1.0 - 0.55 * (lp.vert.co.z / L) ** 2)
    k.tube([Vector((-W / 2 - 0.22, -0.14, 0.03)), Vector((W / 2 + 0.22, -0.14, 0.03))], [0.055, 0.055], 8, lambda co, f: (0.42, 0.30, 0.20))
    for x in (-W / 2 - 0.1, W / 2 + 0.1):
        k.block(Matrix.Translation((x, -0.03, 0.03)), (0.14, 0.28, 0.16), lambda co, f: OLD_S, 0.02, 0.01, rng)


def statue_plinth(k, rng):
    """Bệ hai bậc cho tượng canh lối vào, dài theo hướng bắc nam; mặt bệ cao 0,95."""
    k.block(Matrix.Translation((0, 0, 0.10)), (2.7, 4.7, 0.60), old(0.94), 0.07, 0.05, rng)
    for q, (y0, y1) in enumerate(((-2.1, -0.75), (-0.72, 0.85), (0.88, 2.1))):
        k.block(Matrix.Translation((rng.uniform(-0.03, 0.03), (y0 + y1) / 2, 0.66)), (2.25, y1 - y0, 0.58), old(rng.uniform(0.96, 1.04)), 0.07, 0.04, rng)
    for q in range(4):
        crag2(k, (rng.choice([-1, 1]) * rng.uniform(1.4, 1.8), rng.uniform(-2.2, 2.0), 0.03), rng.uniform(0.15, 0.30), rng)


# ---------------------------------------------------------------- mặt tiền Kim Tự Tháp (khu 7, 02/01/2027)
def pyramid_front(k, rng):
    """Mặt nam Kim Tự Tháp bậc thang: gốc = giữa chân mặt trước, ngang mặt đất; lùi về phía bắc (+y). Giữa là cổng hai tháp dẫn vào lăng, lòng cửa tối.
    Camera luôn nhìn từ phía nam nên chỉ xây mặt trước và mặt trên từng bậc."""
    tiers = [(21.0, 0.0, 6.4, 8, 0.0), (17.4, 6.4, 4.0, 4, 3.6), (13.8, 10.4, 4.0, 4, 7.2), (10.2, 14.4, 4.0, 4, 10.8), (6.6, 18.4, 4.0, 4, 14.4), (3.0, 22.4, 3.0, 3, 18.0)]
    for q, (w, z0, H, rows, y0) in enumerate(tiers):
        h = H / rows
        for a, e in (((-w + 0.5, -4.6), (4.6, w - 0.5)) if q == 0 else ((-w + 0.5, w - 0.5),)):      # lõi tối lót sau các khe, chừa lòng cửa
            k.block(Matrix.Translation(((a + e) / 2, y0 + 2.9, z0 + H / 2 - 0.35)), (e - a, 4.4, H - 0.3), old(0.62, 0.01), 0.02, 0.0, rng)
        for r in range(rows):
            x, e = -w + 0.05 * r, w - 0.05 * r
            top = r == rows - 1
            while x < e - 0.05:
                L = min(rng.uniform(1.35, 2.5), e - x)
                if e - x - L < 0.8:
                    L = e - x
                c = x + L / 2
                x += L
                if q == 0 and abs(c) + L / 2 < 4.9:                    # sau lưng cổng
                    continue
                edge = abs(c) > w - 3.5
                if top and rng.random() < (0.30 if edge else 0.07):       # mép trên mẻ vài viên, nhiều ở hai góc
                    continue
                d = 3.9 if top else 1.5
                k.block(Matrix.Translation((c, y0 + 0.055 * r + d / 2 + rng.uniform(-0.05, 0.05), z0 + (r + 0.5) * h + (rng.uniform(-0.03, 0.02) if top else 0.0))) @ Matrix.Rotation(rng.uniform(-0.012, 0.012), 4, "Z"),
                        (L - 0.05, d, h - 0.04), old(rng.uniform(0.86, 1.03) * (1.0 + 0.02 * q)), 0.07, 0.035, rng)
    gold, teal = (0.95, 0.74, 0.33), (0.33, 0.70, 0.67)
    for sg in (-1, 1):                                             # hai tháp cổng, hẹp dần lên trên
        for r in range(10):
            b = 0.045 * r
            a, e = sorted((sg * 1.95, sg * (5.2 - b)))
            _course(k, rng, a, e, 4.4 - b, r * 0.78, 0.78, 0.70 + b / 2, 1.02)
        c = sg * 3.42
        for z, w, h in ((7.80, 3.1, 0.20), (8.00, 3.5, 0.34), (8.34, 3.8, 0.22)):      # gờ mái loe ra
            k.block(Matrix.Translation((c, 0.72, z + h / 2)), (w, 4.2 + (w - 3.1), h), old(1.05), 0.05, 0.02, rng)
        for z in (1.56, 4.70):                                     # dải màu cũ trên mặt tháp
            k.block(Matrix.Translation((c, -1.50, z)), (2.7, 0.10, 0.16), lambda co, f: mix(teal, OLD_S, 0.25), 0.02, 0.015, rng)
    for z, w, h, y in ((4.55, 4.5, 0.85, 0.75), (5.40, 4.2, 0.80, 0.80), (6.20, 4.6, 0.36, 0.70)):      # xà cửa
        k.block(Matrix.Translation((0, y, z + h / 2)), (w, 3.9, h - 0.03), old(1.04), 0.07, 0.03, rng)
    k.tube([Vector((0, y, 5.38)) for y in (-1.10, -1.34, -1.40)], [0.62, 0.62, 0.52], 20, lambda co, f: gold)      # đĩa mặt trời có cánh
    for sg in (-1, 1):
        for q, (L, z) in enumerate(((1.35, 5.62), (1.15, 5.38), (0.85, 5.16))):
            k.block(Matrix.Translation((sg * (0.60 + L / 2), -1.20, z)) @ Matrix.Rotation(sg * -0.06, 4, "Y"), (L, 0.16, 0.19), lambda co, f, q=q: mix(teal if q != 1 else gold, OLD_S, 0.15), 0.03, 0.01, rng)
    # lòng cửa: hai vách, trần và vách sau tối dần
    dark = lambda co, f: tuple(v * max(0.03, 0.62 - 0.30 * (co.y + 1.0)) for v in OLD_S)
    y0, y1 = -1.0, 2.9
    quads = [[(-1.94, y0, -0.2), (-1.94, y1, -0.2), (-1.94, y1, 4.6), (-1.94, y0, 4.6)], [(1.94, y1, -0.2), (1.94, y0, -0.2), (1.94, y0, 4.6), (1.94, y1, 4.6)],
             [(-1.95, y1, -0.2), (1.95, y1, -0.2), (1.95, y1, 4.6), (-1.95, y1, 4.6)], [(-1.95, y0, 4.53), (-1.95, y1, 4.53), (1.95, y1, 4.53), (1.95, y0, 4.53)],
             [(-1.95, -0.6, 0.10), (1.95, -0.6, 0.10), (1.95, y1, 0.10), (-1.95, y1, 0.10)]]
    for v in quads:
        k.paint([k.bm.faces.new([k.bm.verts.new(p) for p in v])], dark)
    for q in range(3):                                             # ngưỡng cửa
        k.block(Matrix.Translation((-1.28 + 1.28 * q, -1.15, -0.05)), (1.25, 1.3, 0.32), old(rng.uniform(0.96, 1.05), 0.02), 0.05, 0.02, rng)
    for q in range(16):                                            # đá rơi dưới chân hai cánh
        crag2(k, (rng.choice([-1, 1]) * rng.uniform(7.0, 17.0), -rng.uniform(0.2, 0.9), 0.02), rng.uniform(0.20, 0.50), rng)


bpy.ops.wm.read_factory_settings(use_empty=True)
bone, rock = material("GiantBone", 0.82), material("WellStone", 0.9)
import sys
ONLY = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []      # -- <tên>: chỉ xuất asset đó
for name, build, mat in (("giant_ribcage", ribcage, bone), ("giant_skull", lambda k, r: skull(k), bone), ("giant_bones_loose", loose, bone),
                         ("ancient_well_rim", well, rock), ("ancient_well_drift", drift, rock),
                         ("vortex_floor", vortex_floor, rock), ("barrel_cactus", barrel_cactus, rock), ("stair_down", stair_down, rock), ("stair_up", stair_up, rock),
                         ("edge_bush", lambda k, r: edge_bush(k, r, False), rock), ("edge_bush_dry", lambda k, r: edge_bush(k, r, True), rock),
                         ("edge_rock_a", lambda k, r: edge_rock(k, r, [(0, 0, 0.86, 1.15, 0.2, 5), (1.02, 0.30, 0.50, 0.56, 1.1, 3), (-0.72, -0.62, 0.36, 0.34, 2.0, 2)]), rock),
                         ("edge_rock_b", lambda k, r: edge_rock(k, r, [(0, 0, 0.72, 0.52, 0.7, 3), (0.82, -0.36, 0.40, 0.30, 0.1, 2)]), rock),
                         ("edge_rubble", edge_rubble, rock), ("step_pillar_a", lambda k, r: step_pillar(k, random.Random(7)), rock), ("step_pillar_b", lambda k, r: step_pillar(k, random.Random(23)), rock),
                         ("step_pillar_c", lambda k, r: step_pillar(k, random.Random(41)), rock), ("step_pillar_s", lambda k, r: step_pillar(k, random.Random(19), 1.35), rock),
                         ("step_deco_a", lambda k, r: step_deco(k, r, 7, 28.0, "a"), rock), ("step_deco_b", lambda k, r: step_deco(k, r, 23, -20.0, "b"), rock),
                         ("step_deco_c", lambda k, r: step_deco(k, r, 41, -30.0, "c"), rock), ("tatter_snag", tatter_snag, rock), ("rope_mess", rope_mess, rock),
                         ("edge_saguaro_a", lambda k, r: edge_saguaro(k, r, [(1.25, 0.35, 0.72, 1.05, 0.20), (1.72, 3.35, 0.60, 0.72, 0.18)], 3.3, 0.36), rock),
                         ("edge_saguaro_b", lambda k, r: edge_saguaro(k, r, [(0.95, 2.6, 0.58, 0.66, 0.18)], 2.3, 0.33), rock),
                         ("edge_agave", edge_agave, rock), ("edge_tumble", edge_tumble, rock),
                         ("roof_l", lambda k, r: ruin(k, random.Random(3), 8.0, 7.4, 4.2, (0.5, 0.5, 2.3, 0.7)), rock), ("roof_l2", lambda k, r: ruin(k, random.Random(9), 8.0, 7.2, 4.2, (2.5, 0.5, 0.6, 1.5), 0.0, 1, 0.62), rock),
                         ("roof_m", lambda k, r: ruin(k, random.Random(5), 6.8, 7.6, 4.2, (0.5, 2.0, 0.5, 1.6), 0.5, 1, 0.42), rock),
                         ("roof_s", lambda k, r: ruin(k, random.Random(8), 4.6, 4.9, 4.2, (0.4, 1.2, 0.4, 1.1), 0.0, 1, 0.5), rock), ("roof_crack", lambda k, r: ruin_crack(k, random.Random(12), 4.3, 4.8, 4.2), rock),
                         ("roof_crack_high", lambda k, r: ruin_crack(k, random.Random(12), 4.3, 4.8, 8.0), rock), ("roof_high", lambda k, r: ruin(k, random.Random(17), 8.0, 6.8, 8.0, (2.6, 0.6, 0.6, 1.2), 0.6, 2, 0.6), rock),
                         ("roof_temple", lambda k, r: temple(k, random.Random(21)), rock),
                         ("fall_cliff_2", lambda k, r: fall_cliff(k, random.Random(11), -6.6, 3.0, 3.0, 0.5, [(0.0, 1.0, 0.0)]), rock),
                         ("fall_cliff_3", lambda k, r: fall_cliff(k, random.Random(11), -10.4, 15.4, 0.5, 3.4, [(-8.1, 1.05, -1.2), (0.0, 0.76, 0.6), (8.1, 1.0, -0.4)]), rock),
                         ("court_floor", lambda k, r: court_floor(k, random.Random(5)), rock), ("court_gate", lambda k, r: court_gate(k, random.Random(14)), rock),
                         ("court_column_a", lambda k, r: court_column(k, random.Random(3), 4.3, True), rock), ("court_column_b", lambda k, r: court_column(k, random.Random(8), 2.2, False), rock),
                         ("court_column_fallen", lambda k, r: court_column_fallen(k, random.Random(6)), rock),
                         ("court_banner_l", lambda k, r: court_banner(k, random.Random(2), 1.5, 3.7), rock), ("court_banner_s", lambda k, r: court_banner(k, random.Random(7), 1.35, 2.3), rock),
                         ("statue_plinth", lambda k, r: statue_plinth(k, random.Random(4)), rock),
                         ("pyramid_front", lambda k, r: pyramid_front(k, random.Random(31)), rock),
                         ("edge_tumble_roll", lambda k, r: edge_tumble(k, r, 0.0), rock)):      # gốc ở tâm: cỏ lăn theo gió
    if ONLY and name not in ONLY:
        continue
    kit = Kit()
    build(kit, random.Random(7))
    kit.export(name, mat)
