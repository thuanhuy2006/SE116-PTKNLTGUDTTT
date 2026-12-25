"""Ảnh cho Đấu trường Hộ Vệ (Chế độ Vô Tận). Chạy ở gốc project:
  python tools/build_guardian_arena_textures.py [--preview <thư mục>]
Ra assets/textures/endless/:
  guardian_stone.png      đá xám ấm lặp liền 512² (mô hình + sàn dùng chung)
  guardian_slab.png       khe viền 1 viên đá lát 128²
  guardian_seal_mask.png  Dấu Hộ Vệ (mặt nạ cáo + chín đuôi) 1024², phủ ô vuông nửa cạnh SEAL_HALF m quanh tâm sân, Bắc ở phía TRÊN ảnh
                          R = nét khắc · G = thân đuôi (sáng theo màu vùng) · B = viền đồng
Dấu Hộ Vệ vẽ bằng SVG nên cần Chrome (biến môi trường CHROME nếu cài chỗ khác).
--preview: thêm ảnh sàn hoàn chỉnh (cùng công thức với guardian_arena_floor.gdshader) để render xem trước.
"""
import math
import os
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

OUT = "assets/textures/endless"
SEAL_HALF = 5.6
SEAL_PX = 1024
SEAL_SCALE = 1.2 # dấu phóng to khi đặt vào sân bán kính 18 m (SEAL_HALF × SEAL_SCALE = nửa cạnh thật)
CHROME = os.environ.get("CHROME", r"C:\Program Files\Google\Chrome\Application\chrome.exe")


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
    """Dấu Hộ Vệ: mặt nạ cáo ở tâm, chín đuôi xoáy quanh. Vẽ SVG đơn vị mét (Bắc ở trên) bằng 3 màu thuần = 3 kênh mặt nạ."""
    R, G, B = "#f00", "#0f0", "#00f"

    def path(p, close=True):
        return "M" + "L".join(f"{x:.3f} {y:.3f}" for x, y in p) + ("Z" if close else "")

    def fill(p, c):
        return f'<path d="{path(p)}" fill="{c}"/>'

    def line(p, c, w, close=False):
        return f'<path d="{path(p, close)}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'

    def ring(r, c, w):
        return f'<circle r="{r}" fill="none" stroke="{c}" stroke-width="{w}"/>'

    def tail(a0, half=0.68, tip=0.66, n=60):
        """một đuôi: thân (G), chóp đồng (B) ngăn bằng vết lông răng cưa"""
        mid = []
        for i in range(n + 1):
            t = i / n
            q, a = 1.25 + 3.25 * t, a0 + 0.95 * t ** 1.35 - 0.2
            mid.append((q * math.sin(a), -q * math.cos(a)))
        left, right = [], []
        for i, (x, y) in enumerate(mid):
            a, b = mid[max(i - 1, 0)], mid[min(i + 1, n)]
            dx, dy = b[0] - a[0], b[1] - a[1]
            k = half * math.sin(math.pi * (i / n) ** 0.8) ** 0.85 / math.hypot(dx, dy) if 0 < i < n else 0.0
            left.append((x - dy * k, y + dx * k))
            right.append((x + dy * k, y - dx * k))
        fur = []
        for q, e in ((0, 0), (0.18, 0.13), (0.34, -0.02), (0.5, 0.17), (0.66, -0.02), (0.82, 0.13), (1, 0)):
            u, v = left[round((tip - e) * n)], right[round((tip - e) * n)]
            fur.append((u[0] + (v[0] - u[0]) * q, u[1] + (v[1] - u[1]) * q))
        m = round(tip * n)
        body = left + right[::-1]
        return line(body, R, 0.18, True) + fill(body, G) + fill(fur + right[m + 1:] + left[:m:-1], B) + line(fur, R, 0.09) + line(mid[4:25], R, 0.05)

    def head(k):
        def at(p, sx=1):
            return [(x * k * sx, y * k + 0.02) for x, y in p]
        half = [(0, 1.2), (0.2, 1.08), (0.52, 0.72), (1.12, 0.34), (1.02, 0.02), (1.2, -0.3), (1.12, -1.28), (0.5, -0.68), (0, -0.52)]
        o = at(half + [(-x, y) for x, y in half[::-1]])
        r = line(o, R, 0.3 * k, True) + fill(o, B)
        for sx in (1, -1):
            r += fill(at([(1.0, -1.0), (1.02, -0.42), (0.68, -0.6)], sx), R)                                      # tai
            r += fill(at([(0.2, 0.2), (0.44, -0.02), (0.74, -0.06), (0.6, 0.16), (0.4, 0.27)], sx), R)            # mắt
            r += fill(at([(0, 1.2), (0.2, 1.08), (0.52, 0.72), (1.12, 0.34), (0.6, 0.46), (0.26, 0.6), (0.13, 0.94), (0, 0.98)], sx), G)
            r += line(at([(0.16, 0.56), (0.6, 0.46), (1.05, 0.36)], sx), R, 0.045 * k)
        return r + fill(at([(0, 1.12), (0.15, 0.95), (0, 0.88), (-0.15, 0.95)]), R) + fill(at([(0, -0.42), (0.13, -0.16), (0, 0.12), (-0.13, -0.16)]), R)

    b = ring(5.3, B, 0.2) + ring(5.05, R, 0.06)
    for i in range(36):
        a = math.tau * i / 36
        b += fill([(q * math.sin(a + d), -q * math.cos(a + d)) for q, d in ((4.96, -0.07), (4.7, 0), (4.96, 0.07))], R if i % 4 else B)
    b += "".join(tail(math.tau * i / 9) for i in range(9))
    b += '<circle r="1.72" fill="#000"/>' + ring(1.72, R, 0.12) + head(1.12)
    w, h = SEAL_PX * 2, SEAL_HALF
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as t:
        with open(f"{t}/s.html", "w") as fh:
            fh.write(f'<body style="margin:0;background:#000"><svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{w}" viewBox="{-h} {-h} {2 * h} {2 * h}">{b}</svg>')
        subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--user-data-dir={t}/c", f"--window-size={w},{w}",
            f"--screenshot={t}/s.png", "file:///" + t.replace("\\", "/") + "/s.html"], check=True, capture_output=True, timeout=60)
        with Image.open(f"{t}/s.png") as im:
            im = im.convert("RGB").resize((SEAL_PX, SEAL_PX), Image.LANCZOS)
    im.save(f"{OUT}/guardian_seal_mask.png")
    return np.asarray(im, np.float32) / 255.0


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
    rc = cols[region]
    col = col * (1 - 0.55 * m[..., 0:1])
    col = col * (1 - m[..., 1:2]) + (col * 0.45 + rc * 0.42) * m[..., 1:2]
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
