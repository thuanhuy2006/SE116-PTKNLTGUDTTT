"""Ảnh cho Đấu trường Hộ Vệ (Chế độ Vô Tận). Chạy ở gốc project:
  python tools/build_guardian_arena_textures.py [--preview <thư mục>]
Ra assets/textures/endless/:
  guardian_stone.png      đá xám ấm lặp liền 512² (mô hình + sàn dùng chung)
  guardian_slab.png       khe viền 1 viên đá lát 128²
  guardian_seal_mask.png  ấn 4 vùng 1024², phủ ô vuông nửa cạnh SEAL_HALF m quanh tâm sân, Bắc ở phía TRÊN ảnh
                          R = nét khắc · G = lòng biểu tượng vùng · B = viền đồng
--preview: thêm ảnh sàn hoàn chỉnh (cùng công thức với guardian_arena_floor.gdshader) để render xem trước.
"""
import os
import sys

import numpy as np
from PIL import Image

OUT = "assets/textures/endless"
SEAL_HALF = 5.6
SEAL_PX = 1024
SEAL_SCALE = 1.2 # ấn phóng to khi đặt vào sân bán kính 18 m (SEAL_HALF × SEAL_SCALE = nửa cạnh thật)
SYM = 1.22      # cỡ biểu tượng vùng


def _noise(rng, n: int, lo: float, hi: float, power: float) -> np.ndarray:
    """Nhiễu lặp liền: lọc dải tần trong miền Fourier, trả về trung bình 0, lệch chuẩn 1."""
    f = np.hypot(*np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n))
    amp = np.where((f >= lo) & (f <= hi), 1.0 / np.maximum(f, 1.0) ** power, 0.0)
    v = np.fft.ifft2(np.fft.fft2(rng.standard_normal((n, n))) * amp).real
    return ((v - v.mean()) / v.std()).astype(np.float32)


def stone() -> np.ndarray:
    """Đá xám ấm kiểu vẽ tay: mảng loang mềm + vết đục nhạt + lỗ rỗ thưa, không có hướng vân."""
    rng = np.random.default_rng(7)
    n = 512
    big = _noise(rng, n, 1, 10, 1.0)
    mid = np.round(_noise(rng, n, 6, 40, 1.2) * 1.6) / 1.6     # bậc màu như nét cọ
    fine = _noise(rng, n, 40, 160, 0.5)
    pits = np.clip(_noise(rng, n, 18, 60, 0.3) - 2.1, 0, 1)
    v = 0.79 + big * 0.022 + mid * 0.024 + fine * 0.010 - pits * 0.14
    warm = big * 0.008
    rgb = np.stack([v + warm, v * 0.955, v * 0.875 - warm], -1)
    im = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8))
    im.save(f"{OUT}/guardian_stone.png")
    return np.asarray(im, np.float32) / 255.0


def cover(d: np.ndarray, px: float) -> np.ndarray:
    """SDF (m, âm = trong) → độ phủ có khử răng cưa."""
    return np.clip(0.5 - d / px, 0, 1)


def seg(x, y, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    t = np.clip(((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy), 0, 1)
    return np.hypot(x - ax - t * vx, y - ay - t * vy)


def poly(x, y, pts):
    """SDF đa giác (iq)."""
    n = len(pts)
    d = np.full_like(x, 1e9)
    inside = np.zeros(x.shape, bool)
    j = n - 1
    for i in range(n):
        (xi, yi), (xj, yj) = pts[i], pts[j]
        d = np.minimum(d, seg(x, y, xi, yi, xj, yj))
        c = ((yi > y) != (yj > y)) & (x < (xj - xi) * (y - yi) / (yj - yi + 1e-12) + xi)
        inside ^= c
        j = i
    return np.where(inside, -d, d)


def leaf(x, y):
    R, o = 1.5, 1.05
    body = np.maximum(np.hypot(x - o, y) - R, np.hypot(x + o, y) - R) * 1.0
    k = 1.0
    body = np.maximum(np.hypot(x - 0.75, y) - 1.35, np.hypot(x + 0.75, y) - 1.35) * k
    vein = seg(x, y, 0, -1.35, 0, 0.75) - 0.05
    for yy in (-0.45, 0.0, 0.42):
        for s in (-1, 1):
            vein = np.minimum(vein, seg(x, y, 0, yy - 0.12, s * 0.36, yy + 0.2) - 0.035)
    return np.maximum(body, -vein)


def sun(x, y):
    d = np.hypot(x, y) - 0.5
    a = np.arctan2(y, x)
    k = np.round(a / (np.pi / 4)) * (np.pi / 4)
    u = x * np.cos(k) + y * np.sin(k)
    v = -x * np.sin(k) + y * np.cos(k)
    ray = poly(u, v, [(0.68, -0.17), (1.16, 0.0), (0.68, 0.17)])
    return np.minimum(d, ray)


def drop(x, y):
    pts = [(0.0, 1.2)]
    for t in np.linspace(np.radians(28), np.radians(-208), 22):
        pts.append((0.74 * np.cos(t), -0.35 + 0.74 * np.sin(t)))
    d = poly(x, y, pts)
    wave = np.abs(y + 0.35 - 0.12 * np.sin(x * 5.0)) - 0.05
    return np.maximum(d, -np.maximum(wave, np.abs(x) - 0.48))


def crystal(x, y):
    d = np.minimum(poly(x, y, [(-0.3, -0.95), (0.3, -0.95), (0.42, 0.55), (0, 1.2), (-0.42, 0.55)]),
        np.minimum(poly(x, y, [(0.42, -0.95), (0.86, -0.95), (1.08, -0.05), (0.86, 0.4), (0.52, 0.05)]),
            poly(x, y, [(-0.42, -0.95), (-0.86, -0.95), (-1.08, -0.25), (-0.86, 0.15), (-0.52, -0.15)])))
    cut = np.minimum(seg(x, y, 0, 1.2, 0.08, 0.42), seg(x, y, 0.08, 0.42, 0.06, -0.95)) - 0.03
    return np.maximum(d, -cut)


def fox(x, y):
    """Dấu Hộ Vệ: đầu cáo."""
    ax = np.abs(x)
    head = poly(ax, y, [(0, -0.82), (0.16, -0.7), (0.7, 0.02), (0.78, 0.82), (0.3, 0.42), (0, 0.42), (-0.2, 0.42), (-0.2, -0.82)])
    eye = poly(ax, y, [(0.14, -0.08), (0.46, 0.14), (0.4, -0.06)])
    return np.maximum(head, -eye)


def slab() -> None:
    """1 viên đá lát (UV 0..1): viền khe tối, góc hơi tròn, mép sờn nhẹ."""
    n = 128
    c = (np.arange(n) + 0.5) / n
    x, y = np.meshgrid(c, c)
    rr = 0.05
    qx, qy = np.abs(x - 0.5) - (0.5 - rr), np.abs(y - 0.5) - (0.5 - rr)
    d = -(np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - rr)
    v = 0.5 + 0.5 * np.clip((d - 0.006) / 0.016, 0, 1)
    v *= 1.0 - 0.07 * np.clip(1 - d / 0.09, 0, 1)
    Image.fromarray((np.clip(v, 0, 1) * 255).astype(np.uint8)).convert("RGB").save(f"{OUT}/guardian_slab.png")


def seal() -> np.ndarray:
    px = 2 * SEAL_HALF / SEAL_PX
    c = (np.arange(SEAL_PX) + 0.5) * px - SEAL_HALF
    x, y = np.meshgrid(c, -c)      # y lên = Bắc
    r = np.hypot(x, y)
    groove = np.full_like(r, 1e9)
    for rr, w in ((1.32, 0.05), (4.72, 0.05)):
        groove = np.minimum(groove, np.abs(r - rr) - w)
    cross = np.minimum(np.abs(x), np.abs(y)) - 0.05
    groove = np.minimum(groove, np.maximum(cross, np.maximum(1.5 - r, r - 4.72)))
    # vạch khắc dọc vành ngoài
    a = np.arctan2(y, x)
    k = (a / (2 * np.pi) * 72) % 1.0
    tick = np.maximum(np.abs(k - 0.5) * (2 * np.pi * 5.0 / 72) - 0.03, np.abs(r - 4.98) - 0.13)
    groove = np.minimum(groove, tick)
    sym = np.full_like(r, 1e9)
    q = 3.12 / np.sqrt(2)
    for fn, sx, sy in ((leaf, -1, 1), (sun, 1, 1), (drop, -1, -1), (crystal, 1, -1)):
        sym = np.minimum(sym, fn((x - sx * q) / SYM, (y - sy * q) / SYM) * SYM)
    f = fox(x / 1.12, y / 1.12) * 1.12
    groove = np.minimum(groove, np.maximum(sym - 0.09, -sym))   # rãnh quanh biểu tượng
    groove = np.minimum(groove, f)
    bronze = np.minimum(np.abs(r - 5.32) - 0.1, np.abs(r - 1.5) - 0.045)
    m = np.stack([cover(groove, px * 1.6), cover(sym, px * 1.6), cover(bronze, px * 1.6)], -1)
    Image.fromarray((m * 255).astype(np.uint8)).save(f"{OUT}/guardian_seal_mask.png")
    return m


def preview(path: str, st: np.ndarray, mask: np.ndarray, region: int, n: int = 4096, half: float = 19.4) -> None:
    c = (np.arange(n) + 0.5) * 2 * half / n - half
    x, y = np.meshgrid(c.astype(np.float32), -c.astype(np.float32))
    r, a = np.hypot(x, y), np.arctan2(y, x)

    def tex(scale):
        u = ((x * scale) % 1 * 512).astype(int) % 512
        v = ((y * scale) % 1 * 512).astype(int) % 512
        return st[v, u]
    col = tex(0.28) * np.array([0.80, 0.80, 0.80], np.float32)
    rings = [6.66, 8.3, 9.95, 11.6, 13.25, 14.9, 16.55, 18.2]
    joint = np.zeros_like(r)
    var = np.zeros_like(r)
    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        inr = (r >= r0) & (r < r1)
        cnt = 20 + 8 * i
        t = (a / (2 * np.pi)) * cnt + (i % 2) * 0.5
        cell = np.floor(t)
        d = np.minimum(np.abs(t - np.round(t)) * 2 * np.pi * r / cnt, np.minimum(r - r0, r1 - r))
        h = np.modf(np.sin((cell % cnt) * 12.9898 + i * 78.233) * 43758.5453)[0]
        joint = np.where(inr, np.clip(1 - (d - 0.02) / 0.04, 0, 1), joint)
        var = np.where(inr, (np.abs(h) - 0.5) * 0.13, var)
    col = col * (1 + var)[..., None] * (1 - 0.42 * joint)[..., None]
    col = np.where((r > 18.2)[..., None], col * 0.7, col)
    inseal = (r < 5.5 * SEAL_SCALE)
    u = np.clip(((x / SEAL_SCALE + SEAL_HALF) / (2 * SEAL_HALF) * SEAL_PX).astype(int), 0, SEAL_PX - 1)
    v = np.clip(((SEAL_HALF - y / SEAL_SCALE) / (2 * SEAL_HALF) * SEAL_PX).astype(int), 0, SEAL_PX - 1)
    m = mask[v, u] * inseal[..., None]
    col = np.where(inseal[..., None], tex(0.28) * 0.74, col)
    cols = np.array([[0.56, 0.80, 0.42], [0.94, 0.80, 0.42], [0.34, 0.74, 0.66], [0.56, 0.74, 0.94]], np.float32)
    quad = np.where(y > 0, np.where(x < 0, 0, 1), np.where(x < 0, 2, 3))
    on = (quad == region) & (r > 1.5 * SEAL_SCALE) & (r < 4.7 * SEAL_SCALE)
    qc = cols[quad]
    col = np.where(on[..., None], col * (1 - 0.18) + qc * 0.18 * 0.8, col)
    col = col * (1 - 0.55 * m[..., 0:1])
    sym_off = col * 0.62
    col = col * (1 - m[..., 1:2]) + np.where(on[..., None], qc * 0.92, sym_off) * m[..., 1:2]
    col = col * (1 - m[..., 2:3]) + np.array([0.60, 0.46, 0.24]) * m[..., 2:3]
    Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)).save(path)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    s = stone()
    k = seal()
    slab()
    if "--preview" in sys.argv:
        d = sys.argv[sys.argv.index("--preview") + 1]
        preview(os.path.join(d, "floor_preview.png"), s, k, 0)
