"""Mô phỏng bụi bị gió cuộn → ảnh lặp liền 512 x 512 cho màn bão cát map Sa mạc: python tools/build_dust_smoke.py
Rắc bụi thành đám rồi cho trường gió xoáy (nhiều cỡ xoáy, đổi dần theo thời gian) kéo đi vài chục bước – như bụi thật: mềm,
gập, kéo dải, không có viền. Gió chính dọc trục V. R = bụi lớn, G = bụi mảnh, B = cơn giật (đậm / loãng cỡ lớn)."""
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates

N = 512
rng = np.random.default_rng(23)
KX, KY = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N)
K = np.hypot(KX, KY)
K[0, 0] = 1
Y, X = np.mgrid[0:N, 0:N].astype(float)


def field(lo, hi, slope):
    """nhiễu lặp liền chỉ gồm các cỡ xoáy từ N/hi tới N/lo điểm ảnh"""
    f = (rng.normal(size=(N, N)) + 1j * rng.normal(size=(N, N))) * K ** -slope * ((K >= lo) & (K <= hi))
    f[0, 0] = 0
    a = np.fft.ifft2(f).real
    return a / a.std()


def norm(a, lo=1.0, hi=99.0):
    p, q = np.percentile(a, [lo, hi])
    return np.clip((a - p) / (q - p), 0, 1)


def swirl(dust, lo, hi, steps, push, seedlen):
    psi0, psi1 = field(lo, hi, 2.6), field(lo, hi, 2.6)
    for s in range(steps):
        t = s / steps
        psi = psi0 * np.cos(t * 1.57) + psi1 * np.sin(t * 1.57)
        u = np.roll(psi, -1, 0) - np.roll(psi, 1, 0)
        v = -(np.roll(psi, -1, 1) - np.roll(psi, 1, 1))
        m = np.sqrt((u * u + v * v).mean())
        # xoáy kéo dài theo gió: lệch dọc mạnh hơn lệch ngang
        u, v = u / m * push * 0.75, v / m * push * 1.25
        dust = map_coordinates(dust, [Y - v, X - u], order=1, mode="grid-wrap")
        if s % seedlen == 0:
            dust = gaussian_filter(dust, 0.7, mode="wrap")
    return dust


big = swirl(norm(field(2, 9, 0.9)), 2, 14, 24, 1.9, 5)
big = norm(gaussian_filter(big, (6.0, 1.8), mode="wrap") + 0.10 * field(12, 60, 1.6) * 0.25)
fine = swirl(norm(field(6, 26, 0.7)), 5, 34, 18, 1.5, 5)
fine = norm(gaussian_filter(fine, (5.0, 1.0), mode="wrap"))
gust = norm(field(1, 4, 1.0))
from PIL import Image
Image.fromarray((np.dstack([big, fine, gust]) * 255).astype(np.uint8)).save("assets/textures/desert/dust_smoke.png")
