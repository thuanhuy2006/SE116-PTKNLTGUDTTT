"""Biểu tượng chỉ số Hút máu (giọt máu + dấu cộng) và Hồi năng lượng (tia sét trong quả cầu xanh) của chế độ Vô Tận,
cùng kiểu nét với các biểu tượng cũ trong assets/ui/endless/icons/stats. Chạy: python tools/build_endless_stat_icons.py"""
import math
from PIL import Image, ImageDraw, ImageFilter

S, N = 4, 256 * 4
OUT = "assets/ui/endless/icons/stats/"


def mask(pts):
    m = Image.new("L", (N, N), 0)
    ImageDraw.Draw(m).polygon([(x * S, y * S) for x, y in pts], fill=255)
    return m


def shape(img, pts, top, bottom, line=5, shine=True):
    """khối tô chuyển sắc, viền đen, mép sáng bên trên-trái như bộ biểu tượng cũ"""
    m = mask(pts)
    edge = m.filter(ImageFilter.MaxFilter(line * S // 2 * 2 + 1))
    img.paste((14, 14, 18, 255), (0, 0), edge)
    ys = [y for _, y in pts]
    a, b = min(ys) * S, max(ys) * S
    g = Image.new("RGBA", (1, N))
    for y in range(N):
        t = min(max((y - a) / max(b - a, 1), 0), 1)
        g.putpixel((0, y), tuple(round(p + (q - p) * t) for p, q in zip(top, bottom)) + (255,))
    img.paste(g.resize((N, N)), (0, 0), m)
    if shine:
        inner = m.filter(ImageFilter.GaussianBlur(5 * S))
        rim = Image.composite(Image.new("L", (N, N), 0), m, inner.point(lambda v: 255 if v > 205 else 0)).filter(ImageFilter.GaussianBlur(2 * S))
        img.paste(Image.new("RGBA", (N, N), (255, 255, 255, 255)), (0, 0), Image.composite(rim, Image.new("L", (N, N), 0), m).point(lambda v: v // 2))


def glow(c):
    g = Image.new("RGBA", (N, N), c + (0,))
    m = Image.new("L", (N, N), 0)
    ImageDraw.Draw(m).ellipse([50 * S, 50 * S, 206 * S, 206 * S], fill=105)
    g.putalpha(m.filter(ImageFilter.GaussianBlur(24 * S)))
    return g


def spark(img, x, y, r):
    p = [(x + (r if i % 2 == 0 else r * .22) * math.cos(i * math.pi / 4), y + (r if i % 2 == 0 else r * .22) * math.sin(i * math.pi / 4)) for i in range(8)]
    img.paste((255, 255, 255, 255), (0, 0), mask(p))


def save(img, name):
    img.resize((256, 256), Image.LANCZOS).save(OUT + name + ".png", optimize=True)


def drop(cx, top, r, h):
    cy = top + h - r
    a0 = math.asin(min(r / (cy - top), 1))
    arc = [(cx + r * math.cos(a), cy + r * math.sin(a)) for a in [(-a0 + (math.pi + 2 * a0) * i / 60) for i in range(61)]]
    side = [(cx - r * math.cos(a0) * (1 - t) ** 1.25, cy - r * math.sin(a0) + (top - cy + r * math.sin(a0)) * t) for t in [i / 12 for i in range(13)]]
    return arc + side + [(2 * cx - x, y) for x, y in side[::-1]]


im = glow((230, 40, 50))
shape(im, drop(128, 26, 70, 206), (255, 120, 120), (190, 16, 34))
a, b, cy = 14, 42, 162        # dấu cộng trắng: máu hồi lại
shape(im, [(128 + x, cy + y) for x, y in ((-a, -b), (a, -b), (a, -a), (b, -a), (b, a), (a, a), (a, b), (-a, b), (-a, a), (-b, a), (-b, -a), (-a, -a))], (255, 255, 255), (226, 232, 244), 4, False)
spark(im, 92, 62, 13); spark(im, 186, 92, 10)
save(im, "stat_lifesteal")

im = glow((60, 150, 255))
shape(im, [(128 + 86 * math.cos(i * math.pi / 40), 128 + 86 * math.sin(i * math.pi / 40)) for i in range(80)], (150, 214, 255), (36, 110, 226))
shape(im, [(146, 58), (84, 138), (122, 138), (106, 200), (174, 112), (134, 112)], (255, 250, 200), (255, 190, 40), 5, False)
spark(im, 62, 60, 13); spark(im, 200, 188, 11)
save(im, "stat_passive")
