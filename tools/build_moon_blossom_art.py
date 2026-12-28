#!/usr/bin/env python3
"""Vẽ ảnh tán Cây Trăng (map Rừng đêm): TỪNG CÁNH HOA ANH ĐÀO RỜI đắp chồng lên nhau (cánh thuôn ở gốc, đầu khía nông), không phải nguyên bông có nhị.

  python tools/build_moon_blossom_art.py      → assets/models/forest_night/moon_tree/blossom_atlas.png (2 × 2 đống cánh hoa) + petal.png (1 cánh rơi)
  rồi `godot --headless --import`

Ảnh để gần trắng: màu tím hồng / sáng tối theo khối do assets/shaders/moon_blossom.gdshader nhân vào.
"""
import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models", "forest_night", "moon_tree")
SS = 4            # vẽ to gấp 4 rồi thu lại cho mịn
CELL = 256


def bezier(p0, p1, p2, p3, n=14):
    for i in range(n):
        t = i / n
        u = 1 - t
        yield tuple(u**3 * a + 3 * u * u * t * b + 3 * u * t * t * c + t**3 * d for a, b, c, d in zip(p0, p1, p2, p3))


def petal_outline(width=0.43, notch=0.15):
    """Nửa cánh phải rồi soi gương. Gốc (0, 0), đầu cánh y = 1."""
    half = list(bezier((0.0, 0.03), (0.10, 0.10), (width * 1.02, 0.30), (width, 0.62)))
    half += list(bezier((width, 0.62), (width * 0.98, 0.84), (width * 0.62, 1.02), (width * 0.40, 1.0)))
    half += list(bezier((width * 0.40, 1.0), (width * 0.24, 0.985), (width * 0.12, 1.0 - notch * 0.6), (0.0, 1.0 - notch)))
    return half + [(0.0, 1.0 - notch)] + [(-x, y) for x, y in reversed(half)]


PETAL = petal_outline()


def mix(a, b, t):
    return tuple(int(round(x + (y - x) * t)) for x, y in zip(a, b))


ROOT = (232, 128, 178)      # gốc cánh hồng đậm
BODY = (255, 236, 244)
TIP = (255, 250, 252)
EDGE = (196, 158, 204)


def draw_petal(size, base, tip, edge_w, outline=None):
    """Một cánh đặt đứng trong ô vuông `size`: chuyển màu từ gốc ra đầu, viền sẫm mảnh, vài gân mờ."""
    img = Image.new("RGB", (size, size), BODY)
    d = ImageDraw.Draw(img)
    to = lambda p: (size * 0.5 + p[0] * size * 0.96, size * (0.98 - p[1] * 0.96))
    for y in range(size):
        t = (0.98 - y / size) / 0.96
        c = mix(base, BODY, min(1.0, max(0.0, t / 0.42))) if t < 0.42 else mix(BODY, tip, (t - 0.42) / 0.58)
        d.line([(0, y), (size, y)], fill=c)
    for k in (-0.55, -0.28, 0.0, 0.28, 0.55):
        pts = [to((k * 0.36 * s, 0.12 + 0.70 * s * (1 - 0.12 * abs(k)))) for s in (0.0, 0.35, 0.7, 1.0)]
        d.line(pts, fill=mix(BODY, EDGE, 0.32), width=max(1, edge_w // 2))
    mask = Image.new("L", (size, size), 0)
    poly = [to(p) for p in outline or PETAL]
    ImageDraw.Draw(mask).polygon(poly, fill=255)
    d.line(poly + [poly[0], poly[1]], fill=EDGE, width=edge_w, joint="curve")
    img.putalpha(mask)
    return img


def loose_petal(size, rng, tone):
    """Một cánh rời: mỗi cánh một độ thon, độ khía, độ nghiêng khác nhau; `tone` = nhân màu (r, g, b)."""
    img = draw_petal(size, mix(BODY, ROOT, rng.uniform(0.35, 0.8)), TIP, max(2, size // 46), petal_outline(rng.uniform(0.27, 0.36), rng.uniform(0.05, 0.10)))
    # cánh nằm nghiêng so với người xem: ép hẹp lại
    w = int(size * rng.uniform(0.62, 1.0))
    flat = img.resize((w, size), Image.LANCZOS)
    img = Image.new("RGBA", (size * 2, size * 2), (0, 0, 0, 0))
    img.paste(flat, (size - w // 2, size // 2), flat)
    img = img.rotate(rng.uniform(0, 360), resample=Image.BICUBIC)
    r, g, b, a = img.split()
    f = lambda ch, k: ch.point(lambda v: int(min(255, v * k)))
    return Image.merge("RGBA", (f(r, tone[0]), f(g, tone[1]), f(b, tone[2]), a))


PETALS = 58
REACH = 0.40                  # bán kính rải tâm cánh (phần của ô)
SIZES = (0.21, 0.28)          # cỡ cánh trên cây ≈ cỡ cánh đang rơi
TONE_BACK = (0.78, 0.63, 0.92)
TONE_FRONT = (1.0, 1.0, 1.0)


def draw_heap(big, rng):
    """Một ô ảnh: cánh hoa rời đắp lên nhau, mỗi cánh một hướng, một sắc độ. KHÔNG xếp thành bông, không nhị, không sáng ở giữa – cụm nào
    tròn và sáng giữa thì nhìn trong game thành từng bông mẫu đơn. Mép để lởm chởm từng cánh cho các tấm hòa vào nhau thành một tán liền."""
    cell = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    turn = rng.uniform(0, math.tau)
    spots = []
    for i in range(PETALS):
        r = REACH * math.sqrt((i + 0.5) / PETALS)
        a = turn + i * 2.39996
        spots.append((0.5 + r * math.cos(a) + rng.uniform(-0.045, 0.045), 0.5 + r * math.sin(a) + rng.uniform(-0.045, 0.045)))
    rng.shuffle(spots)      # cánh trên / dưới không phụ thuộc chỗ đứng
    for i, (x, y) in enumerate(spots):
        size = int(big * rng.uniform(*SIZES))
        x = min(max(x, 0.13), 0.87)
        y = min(max(y, 0.13), 0.87)
        k = min(1.0, max(0.0, (i / (PETALS - 1)) * 0.75 + rng.uniform(-0.1, 0.35) + (0.5 - y) * 0.35))
        tone = tuple(p + (q - p) * k for p, q in zip(TONE_BACK, TONE_FRONT))
        pet = loose_petal(size, rng, tone)
        sheet = Image.new("RGBA", (big, big), (0, 0, 0, 0))
        sheet.paste(pet, (int(x * big) - size, int(y * big) - size), pet)
        # bóng nhẹ dưới mỗi cánh: các cánh tách nhau rõ
        sh = sheet.getchannel("A").filter(ImageFilter.GaussianBlur(big / 100)).point(lambda v: int(v * 0.42))
        dark = Image.new("RGBA", (big, big), (104, 70, 150, 255))
        dark.putalpha(ImageChops.multiply(ImageChops.offset(sh, 0, big // 120), cell.getchannel("A")))
        cell = Image.alpha_composite(cell, dark)
        cell = Image.alpha_composite(cell, sheet)
    return cell


def build_atlas():
    big = CELL * SS
    atlas = Image.new("RGBA", (big * 2, big * 2), (0, 0, 0, 0))
    for i in range(4):
        atlas.paste(draw_heap(big, random.Random(77 + i)), ((i % 2) * big, (i // 2) * big))
    return bleed(atlas.resize((CELL * 2, CELL * 2), Image.LANCZOS))


def bleed(img):
    """Loang màu ra vùng trong suốt để mép hoa không bị viền đen khi thu nhỏ."""
    rgb = Image.new("RGB", img.size, (214, 190, 226))
    rgb.paste(img.convert("RGB"), mask=img.getchannel("A"))
    rgb.putalpha(img.getchannel("A"))
    return rgb


def build_petal():
    s = 64 * SS
    # cánh rời thon và khía nông hơn cánh trên hoa – to bản quá thì thành hình trái tim
    p = draw_petal(s, ROOT, TIP, 5, petal_outline(0.31, 0.085))
    return bleed(p.resize((64, 64), Image.LANCZOS))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    build_atlas().save(os.path.join(OUT, "blossom_atlas.png"))
    build_petal().save(os.path.join(OUT, "petal.png"))
    print("đã vẽ blossom_atlas.png + petal.png")
