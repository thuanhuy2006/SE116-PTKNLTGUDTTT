"""Tượng cáo Hộ Vệ – model checkpoint dùng chung 4 map (assets/models/checkpoint/Checkpoint.glb).

Chạy:  pip install numpy scikit-image fast-simplification
       python tools/build_checkpoint_statue.py            (rồi mở editor / `godot --headless --import` để nhập lại)

Tượng cáo ngồi trên bệ đá, khăn xanh viền vàng như của Foxy, hai đuôi cong thành khung đàn lia ôm ngọn linh hỏa. Khối cáo dựng
bằng trường khoảng cách (SDF, hòa mịn các khối) rồi rút lưới; bệ đá là lăng trụ vát cạnh. Cả tượng là MỘT bề mặt (1 lần vẽ):
  COLOR.rgb = màu (sRGB, đã nhân bóng khe AO) · UV.x = 1 ở chỗ phát sáng (mắt, dấu trán, ngọc, chữ khắc) · UV.y = độ bóng (vàng, ngọc).
Đuôi có 2 blend shape: "mid" (đang xòe dở) và "fold" (cụp quanh chân – lúc chưa kích hoạt); hình gốc = đuôi xòe ôm lửa.
File thứ hai CheckpointSpirit.glb = linh hồn cáo đang phóng (một đuôi thường), mặt nhìn +Z, gốc = giữa thân.
Gốc = giữa chân bệ, mặt cáo nhìn +Z (về phía camera). Đơn vị mét. Vật liệu: checkpoint_statue.gdshader.
"""
import json
import os
import struct

import numpy as np
from skimage import measure
import fast_simplification

OUT_SPIRIT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models", "checkpoint", "CheckpointSpirit.glb")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models", "checkpoint", "Checkpoint.glb")

# ---- màu (sRGB 0..1)
IVORY = np.array([0.90, 0.86, 0.78])
CREAM = np.array([1.00, 0.97, 0.90])
SLATE = np.array([0.42, 0.50, 0.66])
SLATE_L = np.array([0.62, 0.70, 0.84])
BLUE = np.array([0.20, 0.42, 0.80])
SKY = np.array([0.50, 0.70, 0.96])
GOLD = np.array([1.00, 0.76, 0.30])
DARK = np.array([0.16, 0.17, 0.24])
GLOW = np.array([0.62, 0.90, 1.00])


# ---- SDF
def v(*a):
    return np.array(a, float)


def ell(p, c, r):
    q = (p - v(*c)) / v(*r)
    k = np.linalg.norm(q, axis=-1)
    return (k - 1.0) * min(r)


def cone(p, a, ra, b, rb, flat=None):
    """Nón tròn đầu nối a → b; flat = (trục, hệ số) ép dẹt theo một trục quanh trục nón"""
    a, b = v(*a), v(*b)
    if flat is not None:
        ax, k = flat
        s = np.ones(3)
        s[ax] = 1.0 / k
        p, a, b = p * s, a * s, b * s
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    d = np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)
    return d * (flat[1] if flat is not None else 1.0)


def torus(p, c, big, small, squash=1.0, tilt=0.0):
    q = p - v(*c)
    ct, st = np.cos(tilt), np.sin(tilt)
    y = q[..., 1] * ct - q[..., 2] * st
    z = q[..., 1] * st + q[..., 2] * ct
    return np.hypot(np.hypot(q[..., 0], z / squash) - big, y) - small


def su(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def bez(pts, n):
    """Catmull-Rom qua các điểm"""
    pts = [v(*q) for q in pts]
    pts = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]
    out = []
    for i in range(1, len(pts) - 2):
        for j in range(n):
            t = j / n
            a, b, c, d = pts[i - 1:i + 3]
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(pts[-2])
    return out


Y0 = 0.56   # mặt bệ
S = 1.2     # cỡ cáo (các khối cáo dưới đây viết ở cỡ 1, phóng quanh tâm mặt bệ)


def up(p):
    """Tọa độ thật → tọa độ khối cáo cỡ 1, lấy |x| (đối xứng trái – phải)"""
    q = (p - v(0, Y0, 0)) / S + v(0, Y0, 0)
    q[..., 0] = np.abs(q[..., 0])
    return q

TAIL = bez([(0.10, Y0 + 0.18, -0.38), (0.50, Y0 + 0.26, -0.60), (0.88, Y0 + 0.86, -0.66), (0.90, Y0 + 1.55, -0.62),
            (0.62, Y0 + 2.10, -0.56), (0.30, Y0 + 2.30, -0.52), (0.17, Y0 + 2.14, -0.50)], 4)
TAIL_R = np.interp(np.linspace(0, 1, len(TAIL)), [0, 0.15, 0.36, 0.56, 0.76, 0.90, 1.0], [0.08, 0.12, 0.185, 0.20, 0.135, 0.065, 0.015])
TAIL_MID = bez([(0.10, Y0 + 0.18, -0.38), (0.50, Y0 + 0.24, -0.56), (0.92, Y0 + 0.46, -0.52), (1.16, Y0 + 0.86, -0.38),
                (1.08, Y0 + 1.24, -0.22), (0.86, Y0 + 1.44, -0.10), (0.70, Y0 + 1.42, -0.04)], 4)
TAIL_FOLD = bez([(0.10, Y0 + 0.18, -0.38), (0.40, Y0 + 0.19, -0.44), (0.61, Y0 + 0.18, -0.20), (0.64, Y0 + 0.17, 0.10),
                 (0.54, Y0 + 0.15, 0.36), (0.36, Y0 + 0.13, 0.52), (0.20, Y0 + 0.11, 0.56)], 4)
# túm lông chĩa ra phía ngoài dọc đuôi: (vị trí dọc đuôi 0..1, dài, hướng ra ngoài / dọc đuôi)
TUFTS = [(0.47, 0.34, 0.16), (0.67, 0.32, 0.20)]


def sdf_body(p):
    q = up(p)
    y = Y0
    d = cone(q, (0, y + 0.34, -0.14), 0.33, (0, y + 0.72, 0.04), 0.22)
    d = su(d, ell(q, (0.25, y + 0.24, 0.00), (0.15, 0.25, 0.29)), 0.07)
    d = su(d, ell(q, (0.29, y + 0.06, 0.28), (0.10, 0.075, 0.16)), 0.04)
    d = su(d, ell(q, (0, y + 0.56, 0.19), (0.20, 0.24, 0.15)), 0.10)          # lông ngực
    d = su(d, cone(q, (0.12, y + 0.52, 0.20), 0.10, (0.12, y + 0.10, 0.33), 0.075), 0.05)
    d = su(d, ell(q, (0.12, y + 0.055, 0.38), (0.09, 0.065, 0.13)), 0.03)
    d = su(d, cone(q, (0, y + 0.70, 0.04), 0.20, (0, y + 0.95, 0.10), 0.18), 0.08)
    return d * S


def sdf_head(p):
    q = up(p)
    y = Y0 + 1.12
    d = ell(q, (0, y, 0.10), (0.38, 0.31, 0.33))
    d = su(d, cone(q, (0.20, y - 0.08, 0.14), 0.17, (0.52, y - 0.17, 0.04), 0.02), 0.08)      # chùm lông má
    d = su(d, cone(q, (0, y - 0.09, 0.32), 0.155, (0, y - 0.13, 0.60), 0.06), 0.09)          # mõm
    ear = cone(q, (0.23, y + 0.16, 0.06), 0.17, (0.40, y + 0.66, -0.02), 0.015, flat=(2, 0.55))
    d = su(d, ear, 0.05)
    inner = cone(q, (0.25, y + 0.24, 0.17), 0.10, (0.375, y + 0.54, 0.09), 0.02, flat=(2, 0.8))
    return np.maximum(d, -inner) * S


def sdf_ear_in(p):
    q = up(p)
    y = Y0 + 1.12
    return cone(q, (0.24, y + 0.20, 0.075), 0.105, (0.375, y + 0.56, 0.02), 0.012, flat=(2, 0.45)) * S


def sdf_tail(p):
    q = p.copy()
    q[..., 0] = np.abs(q[..., 0])
    d = np.full(p.shape[:-1], 9.0)
    for i in range(len(TAIL) - 1):
        d = su(d, cone(q, TAIL[i], TAIL_R[i], TAIL[i + 1], TAIL_R[i + 1]), 0.03)
    for at, long, out in TUFTS:
        k = int(at * (len(TAIL) - 1))
        t = TAIL[k + 1] - TAIL[k - 1]
        t /= np.linalg.norm(t)
        side = np.cross(t, v(0, 0, 1))          # phía ngoài khung đàn lia
        side *= np.sign(side @ (TAIL[k] - v(0, Y0 + 1.3, -0.6)))
        tip = TAIL[k] + side * (TAIL_R[k] + long * out) + t * long
        d = su(d, cone(q, TAIL[k] + side * TAIL_R[k] * 0.35, TAIL_R[k] * 0.80, tip, 0.012), 0.07)
    return d


def _frames(c, axis):
    c = np.array(c)
    t = np.gradient(c, axis=0)
    ln = np.linalg.norm(t, axis=1)
    t /= ln[:, None]
    b = v(*axis) - (t @ v(*axis))[:, None] * t
    b /= np.linalg.norm(b, axis=1)[:, None]
    return c, np.stack([t, np.cross(b, t), b], 1), ln      # hàng: dọc đuôi, ra ngoài, trục uốn


def tail_pose(p, n, curve, axis, fat):
    """Uốn lưới đuôi từ đường TAIL sang đường `curve`, giữ độ lệch của từng đỉnh so với tim đuôi"""
    c0, f0, l0 = _frames(TAIL, (0, 0, 1))
    c1, f1, l1 = _frames(curve, axis)
    sg = np.where(p[:, 0] < 0, -1.0, 1.0)[:, None] * v(1, 0, 0) + v(0, 1, 1)
    q, m = p * sg, n * sg
    a, d = c0[:-1], c0[1:] - c0[:-1]
    t = np.clip(((q[:, None] - a) * d).sum(-1) / (d * d).sum(-1), 0, 1)
    k = np.argmin(np.linalg.norm(q[:, None] - a - t[..., None] * d, axis=-1), 1)
    t = t[np.arange(len(q)), k][:, None]
    mix = lambda x: x[k] * (1 - t.reshape((-1,) + (1,) * (x.ndim - 1))) + x[k + 1] * t.reshape((-1,) + (1,) * (x.ndim - 1))
    off = np.einsum("nij,nj->ni", mix(f0), q - mix(c0)) * fat
    off[:, 0] *= np.minimum(mix(l1) / mix(l0), 1.0)
    p2 = mix(c1) + np.einsum("nij,ni->nj", mix(f1), off)
    n2 = np.einsum("nij,ni->nj", mix(f1), np.einsum("nij,nj->ni", mix(f0), m))
    n2 /= np.maximum(np.linalg.norm(n2, axis=1, keepdims=True), 1e-9)
    p2[:, 1] = np.maximum(p2[:, 1], Y0 + 0.004)
    return p2 * sg, n2 * sg


def sdf_scarf(p):
    y = Y0
    p = (p - v(0, Y0, 0)) / S + v(0, Y0, 0)
    d = torus(p, (0, y + 0.79, 0.08), 0.235, 0.085, 1.05, 0.22)
    # hai đuôi khăn vắt trước ngực
    d = su(d, cone(p, (0.05, y + 0.72, 0.33), 0.055, (0.15, y + 0.42, 0.40), 0.085, flat=(2, 0.5)), 0.03)
    d = su(d, cone(p, (-0.05, y + 0.72, 0.33), 0.055, (-0.13, y + 0.48, 0.41), 0.08, flat=(2, 0.5)), 0.03)
    return d * S


def sdf_all(p):
    ped = np.minimum.reduce([cyl(p, 1.04, 0.0, 0.14), cyl(p, 0.80, 0.0, 0.36), cyl(p, 0.76, 0.0, Y0)])
    return np.minimum.reduce([sdf_body(p), sdf_head(p), sdf_tail(p), sdf_scarf(p), ped])


def cyl(p, r, y0, y1):
    d = np.stack([np.hypot(p[..., 0], p[..., 2]) - r, np.abs(p[..., 1] - (y0 + y1) / 2) - (y1 - y0) / 2], -1)
    return np.minimum(d.max(-1), 0) + np.linalg.norm(np.maximum(d, 0), axis=-1)


# ---- lưới
class Mesh:
    def __init__(self):
        self.p, self.n, self.c, self.uv, self.f = [], [], [], [], []
        self.k = 0
        self.pose = [[], []]      # blend shape: mid, fold – mỗi mục (p, n)

    def add(self, p, n, c, f, glow=0.0, gloss=0.0, ao=True, poses=None):
        p, n = np.asarray(p, float), np.asarray(n, float)
        for i in range(2):
            self.pose[i].append(poses[i](p, n) if poses else (p, n))
        c = np.broadcast_to(c, p.shape).copy()
        if ao:
            occ = np.zeros(len(p))
            for h, w in ((0.05, 0.35), (0.14, 0.35), (0.32, 0.30)):
                occ += w * np.clip((h - sdf_all(p + n * h)) / h, 0, 1)
            c *= (1.0 - 0.45 * occ)[:, None]
        self.p.append(p); self.n.append(n); self.c.append(np.clip(c, 0, 1))
        self.uv.append(np.tile([glow, gloss], (len(p), 1)))
        self.f.append(np.asarray(f, int) + self.k)
        self.k += len(p)


def noise(p, s, seed=0):
    """nhiễu mịn rẻ: tổng sin – chỉ để màu đá không phẳng"""
    r = np.random.default_rng(seed)
    out = np.zeros(len(p))
    for _ in range(5):
        w = r.normal(size=3) * s
        out += np.sin(p @ w + r.uniform(0, 6.28))
    return out / 5


def solid(m, fn, lo, hi, tris, color, step=0.022, **kw):
    lo, hi = v(*lo), v(*hi)
    ax = [np.arange(lo[i], hi[i] + step, step) for i in range(3)]
    g = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    val = fn(g)
    p, f, _, _ = measure.marching_cubes(val, 0.0, spacing=(step,) * 3)
    p += lo
    f = f[:, ::-1]
    if len(f) > tris:
        p, f = fast_simplification.simplify(p.astype(np.float32), f.astype(np.int32), 1.0 - tris / len(f), agg=5)
        p = p.astype(float)
    e = 0.004
    n = np.stack([fn(p + v(e, 0, 0)) - fn(p - v(e, 0, 0)), fn(p + v(0, e, 0)) - fn(p - v(0, e, 0)), fn(p + v(0, 0, e)) - fn(p - v(0, 0, e))], -1)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    # chiều mặt: khớp pháp tuyến
    fn_ = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
    if (np.einsum("ij,ij->i", fn_, n[f].mean(1)) < 0).mean() > 0.5:
        f = f[:, ::-1]
    m.add(p, n, color(p, n) if callable(color) else color, f, **kw)


def lathe(m, prof, seg, colors, phase=0.0, **kw):
    """Lăng trụ `seg` cạnh theo biên dạng [(r, y)…], mặt phẳng (mỗi mặt một pháp tuyến); colors: màu từng đoạn"""
    for i in range(len(prof) - 1):
        (r0, y0), (r1, y1) = prof[i], prof[i + 1]
        p, n, f = [], [], []
        for s in range(seg):
            a0, a1 = [phase + 2 * np.pi * (s + q) / seg for q in (0, 1)]
            quad = [(r0 * np.sin(a0), y0, r0 * np.cos(a0)), (r0 * np.sin(a1), y0, r0 * np.cos(a1)),
                    (r1 * np.sin(a1), y1, r1 * np.cos(a1)), (r1 * np.sin(a0), y1, r1 * np.cos(a0))]
            nn = np.cross(v(*quad[1]) - v(*quad[0]), v(*quad[2]) - v(*quad[1]))
            if np.linalg.norm(nn) < 1e-9:
                nn = np.cross(v(*quad[2]) - v(*quad[0]), v(*quad[3]) - v(*quad[0]))
            nn = nn / max(np.linalg.norm(nn), 1e-9)
            k = len(p)
            p += quad; n += [nn] * 4
            f += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
        p = np.array(p)
        c = colors[i] if isinstance(colors, list) else colors
        shade = 1.0 + 0.10 * np.repeat(np.random.default_rng(i + 3).uniform(-1, 1, seg), 4)
        m.add(p, n, c * shade[:, None], f, **kw)


def box(m, c, size, yaw, color, **kw):
    """Khối thoi / thanh nhỏ khắc trên bệ: c = tâm, size = (ngang, cao, dọc), quay quanh Y"""
    sx, sy, sz = [q / 2 for q in size]
    R = np.array([[np.cos(yaw), 0, np.sin(yaw)], [0, 1, 0], [-np.sin(yaw), 0, np.cos(yaw)]])
    p, n, f = [], [], []
    for ax in range(3):
        for sg in (1, -1):
            nn = np.zeros(3); nn[ax] = sg
            u = np.zeros(3); u[(ax + 1) % 3] = 1
            w = np.cross(nn, u)
            k = len(p)
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p.append(R @ ((nn + a * u + b * w) * v(sx, sy, sz)) + v(*c)); n.append(R @ nn)
            f += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
    m.add(p, n, color, f, ao=False, **kw)


def build():
    m = Mesh()
    seg = 8
    ph = np.pi / 8
    # ---- bệ: bậc dưới đá xanh sẫm · bậc giữa đá ngà · rãnh sáng · mũ bệ đá xanh viền vàng
    lathe(m, [(1.08, -0.35), (1.08, 0.08), (1.02, 0.14), (0.80, 0.14)], seg, [SLATE, SLATE_L, SLATE * 1.12], ph)
    lathe(m, [(0.80, 0.14), (0.76, 0.28), (0.71, 0.32), (0.60, 0.32)], seg, [IVORY * 0.94, CREAM, IVORY * 0.8], ph)
    lathe(m, [(0.675, 0.31), (0.675, 0.39)], seg, GLOW, ph, glow=1.0, ao=False)
    lathe(m, [(0.60, 0.38), (0.75, 0.38), (0.79, 0.42), (0.79, 0.50)], seg, [SLATE * 0.7, SLATE, SLATE * 1.05], ph)
    lathe(m, [(0.79, 0.50), (0.81, 0.515), (0.81, 0.545), (0.76, Y0), (0.71, Y0)], seg, [GOLD * 0.85, GOLD * 0.95, GOLD, GOLD * 0.92], ph, gloss=1.0)
    lathe(m, [(0.71, Y0), (0.0, Y0 + 0.004)], seg, SLATE * 1.05, ph)
    for i in range(8):
        a = 2 * np.pi * i / 8
        d = v(np.sin(a), 0, np.cos(a))
        # chữ khắc trên bậc dưới: hình thoi + 2 chấm (nằm ngang – camera nhìn từ trên thấy rõ)
        box(m, d * 0.875 + v(0, 0.145, 0), (0.105, 0.02, 0.105), a + np.pi / 4, GLOW, glow=1.0)
        for sg in (-1, 1):
            t = v(np.cos(a), 0, -np.sin(a)) * sg * 0.17
            box(m, d * 0.875 + t + v(0, 0.145, 0), (0.11, 0.02, 0.035), a, GLOW, glow=1.0)

    # ---- cáo
    def fox(p, n):
        c = np.tile(IVORY, (len(p), 1))
        c *= (1.0 + 0.07 * noise(p, 5.0) + 0.04 * noise(p, 17.0, 2))[:, None]
        k = np.clip((p[:, 1] - Y0) / 0.6, 0, 1)
        return c * (0.90 + 0.10 * k)[:, None]

    def head(p, n):
        c = fox(p, n)
        p = up(p)
        # má + mõm sáng hơn (mặt nạ cáo)
        y = Y0 + 1.12
        k = np.clip((y - 0.02 - p[:, 1]) / 0.06, 0, 1) * np.clip((p[:, 2] - 0.05) / 0.12, 0, 1)
        c = c * (1 - k)[:, None] + CREAM * k[:, None]
        # chóp tai sẫm
        t = np.clip((p[:, 1] - (y + 0.46)) / 0.04, 0, 1)
        return c * (1 - t)[:, None] + BLUE * t[:, None]

    def tail(p, n):
        c = fox(p, n)
        # chỉ số dọc đuôi của từng đỉnh → chóp đuôi trắng kem, trước chóp một khoanh xanh sẫm
        q = p.copy(); q[:, 0] = np.abs(q[:, 0])
        T = np.array(TAIL)
        s = np.argmin(((q[:, None] - T[None]) ** 2).sum(-1), 1) / (len(T) - 1)
        k = np.clip((s + 0.05 * noise(p, 14.0, 5) - 0.55) / 0.05, 0, 1)[:, None]
        return c * 0.90 * (1 - k) + CREAM * k

    solid(m, sdf_body, (-0.62, Y0 - 0.03, -0.62), (0.62, Y0 + 1.36, 0.70), 1300, fox)
    solid(m, sdf_head, (-0.75, Y0 + 0.84, -0.36), (0.75, Y0 + 2.28, 0.90), 1500, head)
    solid(m, sdf_ear_in, (-0.66, Y0 + 1.44, -0.12), (0.66, Y0 + 2.10, 0.27), 160, SKY)
    solid(m, sdf_tail, (-1.45, Y0 - 0.02, -1.00), (1.45, Y0 + 2.75, -0.15), 1900, tail,
          poses=[lambda p, n: tail_pose(p, n, TAIL_MID, (0, -0.6, 1), 0.95), lambda p, n: tail_pose(p, n, TAIL_FOLD, (0, -1, 0), 0.80)])
    solid(m, sdf_scarf, (-0.48, Y0 + 0.33, -0.42), (0.48, Y0 + 1.23, 0.63), 620, BLUE)
    # các khối nhỏ viết ở cỡ 1 rồi phóng S như cáo
    def small(fn, lo, hi, tris, color, step, **kw):
        o = v(0, Y0, 0)
        solid(m, lambda p: fn((p - o) / S + o) * S, (v(*lo) - o) * S + o, (v(*hi) - o) * S + o, tris, color, step=step, **kw)

    # viền khăn vàng
    for h, z in ((0.865, 0.075), (0.715, 0.095)):
        small(lambda p, h=h, z=z: torus(p, (0, Y0 + h, z), 0.262, 0.024, 1.05, 0.22), (-0.32, Y0 + h - 0.13, -0.30), (0.32, Y0 + h + 0.14, 0.44),
              260, GOLD, 0.016, gloss=1.0)
    y = Y0 + 1.12
    small(lambda p: ell(p, (0, y - 0.095, 0.645), (0.05, 0.038, 0.035)), (-0.07, y - 0.15, 0.59), (0.07, y - 0.04, 0.70), 40, DARK, 0.014)

    # mắt xếch khép hờ: vạch sáng bám đúng mặt đá (dò mặt đầu theo +Z)
    def face_z(x, yy):
        z = np.linspace(0.75, 0.0, 700)
        pt = np.stack([np.full_like(z, x), np.full_like(z, yy), z], -1)
        o = v(0, Y0, 0)
        d = sdf_head((pt - o) * S + o)
        return z[np.argmax(d < 0)]
    arc = [(0.110, y + 0.012), (0.145, y - 0.012), (0.185, y - 0.010), (0.225, y + 0.018), (0.255, y + 0.060)]
    arc = [(a, b, face_z(a, b)) for a, b in arc]
    rad = [0.012, 0.021, 0.024, 0.020, 0.009]

    def eyes(p):
        q = p.copy(); q[..., 0] = np.abs(q[..., 0])
        return np.minimum.reduce([cone(q, arc[k], rad[k], arc[k + 1], rad[k + 1]) for k in range(4)])
    small(eyes, (-0.31, y - 0.10, 0.15), (0.31, y + 0.14, 0.48), 200, GLOW, 0.012, glow=1.0, ao=False)

    # dấu trán hình thoi, nằm theo mặt trán
    mz = face_z(0.0, y + 0.19)
    e = 0.01
    n1 = v(0, -(face_z(0.0, y + 0.19 + e) - face_z(0.0, y + 0.19 - e)) / (2 * e), 1.0)
    n1 /= np.linalg.norm(n1)
    t1 = v(0, n1[2], -n1[1])

    def mark(p):
        q = p - v(0, y + 0.19, mz)
        return np.maximum(np.abs(q[..., 0]) / 0.060 + np.abs(q @ t1) / 0.115 - 1.0, np.abs(q @ n1) / 0.022 - 1.0) * 0.035
    small(mark, (-0.08, y + 0.05, mz - 0.14), (0.08, y + 0.33, mz + 0.14), 60, GLOW, 0.011, glow=1.0, ao=False)

    def gem(p):
        q = p - v(0, Y0 + 0.665, 0.40)
        return (np.abs(q[..., 0]) / 0.07 + np.abs(q[..., 1]) / 0.095 + np.abs(q[..., 2]) / 0.05 - 1.0) * 0.05
    small(gem, (-0.09, Y0 + 0.55, 0.33), (0.09, Y0 + 0.78, 0.47), 24, GLOW, 0.011, glow=1.0, gloss=1.0, ao=False)
    return m


def build_spirit():
    """Linh hồn cáo đang phóng: thân duỗi, chân trước vươn tới, chân sau đạp, một đuôi bông kéo phía sau"""
    m = Mesh()

    def fn(p):
        q = p.copy(); q[..., 0] = np.abs(q[..., 0])
        d = cone(q, (0, 0.02, -0.38), 0.17, (0, 0.06, 0.24), 0.19)
        d = su(d, ell(q, (0.09, -0.02, -0.40), (0.11, 0.17, 0.19)), 0.06)
        d = su(d, cone(q, (0, 0.10, 0.28), 0.15, (0, 0.24, 0.50), 0.13), 0.08)
        d = su(d, ell(q, (0, 0.29, 0.60), (0.21, 0.175, 0.20)), 0.06)
        d = su(d, cone(q, (0.11, 0.25, 0.60), 0.10, (0.30, 0.19, 0.50), 0.012), 0.05)
        d = su(d, cone(q, (0, 0.24, 0.72), 0.09, (0, 0.20, 0.93), 0.032), 0.05)
        d = su(d, cone(q, (0.12, 0.40, 0.56), 0.085, (0.20, 0.66, 0.42), 0.01, flat=(2, 0.6)), 0.03)
        d = su(d, cone(q, (0.10, -0.02, 0.24), 0.085, (0.11, -0.10, 0.62), 0.045), 0.05)
        d = su(d, cone(q, (0.11, -0.10, 0.62), 0.045, (0.11, -0.07, 0.80), 0.050), 0.02)
        d = su(d, cone(q, (0.11, -0.06, -0.44), 0.095, (0.13, -0.24, -0.72), 0.045), 0.05)
        d = su(d, cone(q, (0.13, -0.24, -0.72), 0.045, (0.13, -0.27, -0.94), 0.045), 0.02)
        # một đuôi thường, bông ở giữa
        t = bez([(0, 0.08, -0.50), (0, 0.20, -0.80), (0, 0.24, -1.15), (0, 0.14, -1.50), (0, 0.06, -1.78)], 4)
        r = np.interp(np.linspace(0, 1, len(t)), [0, 0.25, 0.55, 0.80, 1.0], [0.06, 0.13, 0.19, 0.12, 0.01])
        for i in range(len(t) - 1):
            d = su(d, cone(q, t[i], r[i], t[i + 1], r[i + 1]), 0.03)
        return d
    solid(m, fn, (-0.40, -0.40, -1.85), (0.40, 0.75, 1.02), 2200, GLOW, ao=False)
    return m


def write(m, path, name, poses=True):
    p = np.concatenate(m.p).astype("<f4"); n = np.concatenate(m.n).astype("<f4")
    uv = np.concatenate(m.uv).astype("<f4")
    c = np.concatenate([np.concatenate(m.c), np.ones((len(p), 1))], 1)
    c = (np.clip(c, 0, 1) * 255 + 0.5).astype("u1")
    f = np.concatenate(m.f).astype("<u2").reshape(-1)
    blobs = [p.tobytes(), n.tobytes(), uv.tobytes(), c.tobytes(), f.tobytes()]
    views, off, buf = [], 0, b""
    for i, b in enumerate(blobs):
        b += b"\0" * (-len(b) % 4)
        views.append({"buffer": 0, "byteOffset": off, "byteLength": len(b), "target": 34963 if i == 4 else 34962})
        off += len(b); buf += b
    acc = [
        {"bufferView": 0, "componentType": 5126, "count": len(p), "type": "VEC3", "min": p.min(0).tolist(), "max": p.max(0).tolist()},
        {"bufferView": 1, "componentType": 5126, "count": len(p), "type": "VEC3"},
        {"bufferView": 2, "componentType": 5126, "count": len(p), "type": "VEC2"},
        {"bufferView": 3, "componentType": 5121, "normalized": True, "count": len(p), "type": "VEC4"},
        {"bufferView": 4, "componentType": 5123, "count": len(f), "type": "SCALAR"}]
    attr = {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2, "COLOR_0": 3}
    prim = {"attributes": attr, "indices": 4}
    mesh = {"name": name, "primitives": [prim]}
    if poses:
        prim["targets"] = []
        for q in m.pose:
            tgt = {}
            for key, base, k in (("POSITION", p, 0), ("NORMAL", n, 1)):
                dlt = (np.concatenate([x[k] for x in q]) - base).astype("<f4")
                tgt[key] = len(acc)
                acc.append({"bufferView": len(views), "componentType": 5126, "count": len(p), "type": "VEC3", "min": dlt.min(0).tolist(), "max": dlt.max(0).tolist()})
                views.append({"buffer": 0, "byteOffset": off, "byteLength": dlt.nbytes, "target": 34962})
                off += dlt.nbytes; buf += dlt.tobytes()
            prim["targets"].append(tgt)
        mesh["weights"] = [0, 0]
        mesh["extras"] = {"targetNames": ["mid", "fold"]}
    doc = {"asset": {"version": "2.0", "generator": "build_checkpoint_statue.py"}, "scene": 0, "scenes": [{"nodes": [0]}],
           "nodes": [{"mesh": 0, "name": name}],
           "meshes": [mesh],
           "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(buf)}]}
    j = json.dumps(doc, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    with open(path, "wb") as fh:
        fh.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(j) + 8 + len(buf)))
        fh.write(struct.pack("<I4s", len(j), b"JSON") + j + struct.pack("<I4s", len(buf), b"BIN\0") + buf)
    print("%s: %d đỉnh, %d tam giác, %.0f KB" % (os.path.basename(path), len(p), len(f) // 3, os.path.getsize(path) / 1024))


if __name__ == "__main__":
    write(build(), OUT, "Checkpoint")
    write(build_spirit(), OUT_SPIRIT, "Spirit", False)
