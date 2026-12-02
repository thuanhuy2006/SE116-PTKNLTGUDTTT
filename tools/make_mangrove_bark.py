# Vẽ texture vỏ đước nhạt (lặp liền 512 px) cho tools/mangrove_builder.gd:
#   python3 tools/make_mangrove_bark.py assets/textures/swamp/mangrove_bark.png [tan]
# Xám ngả nâu (mặc định) / nâu vàng nhạt ("tan"), thớ dọc, mảng vỏ bong viền gờ, chấm bì khổng dẹt ngang, vệt nứt; làm mềm + gom bậc màu nhẹ (kiểu vẽ tay).
import numpy as np, sys
from scipy import ndimage as nd
from PIL import Image
N = 512
rng = np.random.default_rng(7)
def field(sig, sx=1.0, sy=1.0):
    f = rng.standard_normal((N, N))
    f = nd.gaussian_filter(f, (sig * sy, sig * sx), mode='wrap')
    f -= f.min(); f /= f.max()
    return f
# thớ dọc: nhiễu kéo dài theo trục dọc (y = hàng)
fiber = field(1.6, sx=1.0, sy=9.0)
fiber2 = field(4.0, sx=1.0, sy=6.0)
# mảng vỏ bong: nhiễu thô, ngưỡng thành mảng
patch = field(22.0)
patch2 = field(9.0)
pmask = np.clip((patch * 0.75 + patch2 * 0.25 - 0.56) * 9.0, 0, 1)
edge = np.clip(1.0 - np.abs(patch * 0.75 + patch2 * 0.25 - 0.56) * 28.0, 0, 1)
# loang sáng tối lớn
big = field(40.0)
# bảng màu: xám ngả nâu nhẹ như rễ đước (đối số 2 = "tan" → bản nâu vàng nhạt cũ)
if len(sys.argv) > 2 and sys.argv[2] == "tan":
    base = np.array([0.83, 0.73, 0.55]); light = np.array([0.93, 0.85, 0.68]); dark = np.array([0.62, 0.5, 0.34])
else:
    base = np.array([0.6, 0.58, 0.53]); light = np.array([0.74, 0.72, 0.67]); dark = np.array([0.33, 0.31, 0.28])
t = 0.45 + (fiber - 0.5) * 0.55 + (fiber2 - 0.5) * 0.35 + (big - 0.5) * 0.5
img = base[None, None, :] * (0.8 + 0.4 * t[..., None])
# mảng bong sáng hơn, mịn hơn (ít thớ)
smooth = base * 1.06
img = img * (1 - pmask[..., None] * 0.7) + (smooth[None, None, :] * (0.95 + 0.1 * big[..., None])) * pmask[..., None] * 0.7
# viền mảng bong: nét sẫm + sáng lệch (cảm giác gờ nổi)
sh = np.roll(edge, 2, axis=0)
img = img * (1 - edge[..., None] * 0.35) + dark[None, None, :] * edge[..., None] * 0.35
img = img * (1 - sh[..., None] * 0.15) + light[None, None, :] * sh[..., None] * 0.15
# chấm bì khổng: chấm nhỏ dẹt ngang, sẫm, nằm ngoài mảng bong
dots = np.zeros((N, N))
for _ in range(420):
    x, y = rng.integers(0, N, 2)
    dots[y, x] = rng.uniform(0.3, 1.0)
dots = nd.gaussian_filter(dots, (0.8, 1.6), mode='wrap')
dots = np.clip(dots / dots.max() * 3.0, 0, 1) * (1 - pmask * 0.8)
img = img * (1 - dots[..., None] * 0.55) + (dark * 0.75)[None, None, :] * dots[..., None] * 0.55
# vài vệt sẫm nhỏ (nứt)
cracks = np.clip((field(1.2, sx=1.0, sy=14.0) - 0.82) * 8, 0, 1)
img = img * (1 - cracks[..., None] * 0.4) + dark[None, None, :] * cracks[..., None] * 0.4
# vẽ tay: làm mềm + gom bậc màu nhẹ
img = nd.gaussian_filter(img, (0.7, 0.7, 0), mode='wrap')
img = np.clip(img, 0, 1)
q = 18.0
img = np.round(img * q) / q * 0.5 + img * 0.5
Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(sys.argv[1])
