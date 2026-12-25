"""Hình cho giao diện lúc đánh của Vô Tận (ui/endless/endless_combat_hud.gd) và dải nền chữ thông báo.
python tools/build_endless_hud_art.py   rồi   godot --headless --path . --import      (cần numpy, scipy, Pillow)
Ra assets/ui/endless/hud/: tile_<vũ khí>[_e|_ult].webp (ô vuông kín 128 px, khung vẽ bằng shader), portrait.webp;
assets/ui/hud/: band.png, band_gold.png (dải tối mờ hai đầu cho chữ), burst.png (tia sau số chí mạng), weapon_<vũ khí>.webp (nút vũ khí tròn trên điện thoại)."""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ni

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
sys.path.insert(0, os.path.join(ROOT, "tools/blender/endless_icons"))
import paint as P  # noqa: E402

UI = os.path.join(ROOT, "assets/ui")
W = P.W
# vũ khí → nền (góc tối, khói, quầng sáng) theo vùng như thẻ chọn vũ khí; cỡ, dời tranh vũ khí
WEAPON = {
    "sword": (("#0a2414", "#1f7a40", "#8cf09a"), 1.12, (0, 0)),
    "fan": (("#33200a", "#a8701a", "#ffd878"), 1.12, (4, 30)),
    "gun": (("#062428", "#147a78", "#74f0e0"), 1.2, (10, 6)),
    "hammer": (("#300e04", "#a83c12", "#ffa050"), 1.08, (0, 0)),
}


def save(im, path, **k):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    im.save(path, **k)
    print("OK", os.path.relpath(path, ROOT))


def tile(cols, im, scale, off, seed, streak=None, glow=.5):
    im = im.convert("RGBA")
    im = im.crop(im.getbbox())
    k = W * scale / max(im.size)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    o = Image.new("RGBA", (W, W))
    o.paste(im, ((W - im.width) // 2 + off[0], (W - im.height) // 2 + off[1]))
    a = np.asarray(o) / 255.
    al = a[..., 3]
    b = P.bg(*cols, .5, .48, seed, 0, streak)
    b = P.screen(b, P.hx(cols[2]) * ni.gaussian_filter(al, 40)[..., None] * glow)
    b = b * (1 - np.roll(ni.gaussian_filter(al, 12), (14, 8), (0, 1))[..., None] * .55)
    ink = P.dil(al, 6)
    b = b * (1 - ink) + P.hx("#120805") * ink
    p = b * (1 - al[..., None]) + a[..., :3] * al[..., None]
    y, x = np.mgrid[0:W, 0:W] / W - .5
    p = P.kuwa(np.clip(p, 0, 1), 3) * .6 + p * .4
    p = p * (1 - np.clip((np.hypot(x, y) - .42) * 1.5, 0, .5)[..., None])
    return Image.fromarray((np.clip(p, 0, 1) * 255).astype("uint8")).resize((128, 128), Image.LANCZOS)


def round_tile(im):
    """tranh ô vũ khí cắt tròn cho nút trên điện thoại"""
    a = np.asarray(im.convert("RGBA")) / 255.
    y, x = np.mgrid[0:128, 0:128] - 63.5
    a[..., 3] *= np.clip(63 - np.hypot(x, y) + .5, 0, 1)
    return Image.fromarray((a * 255).astype("uint8"))


def portrait():
    s = Image.open(f"{UI}/avatar_hud.png").convert("RGBA").resize((W, W), Image.LANCZOS)
    a = np.asarray(s) / 255.
    y, x = (np.mgrid[0:W, 0:W] - W / 2 + .5) / (W / 2)
    r = np.hypot(x, y)
    m = lambda q: np.clip((q - r) * W / 2 / 1.4 + .5, 0, 1)[..., None]
    lt = np.clip(.55 - (x + y * 1.6) * .35, 0, 1)[..., None]
    b = P.hx("#1d5a80") * (1 - a[..., 3:]) + a[..., :3] * a[..., 3:]
    b = b * (1 - .4 * np.clip((r - .62) / .3, 0, 1))[..., None]
    o = P.hx("#3a1c06") * m(.99)
    o = o * (1 - m(.965)) + (P.hx("#c47a18") * (1 - lt) + P.hx("#fff0b0") * lt) * m(.965)
    o = o * (1 - m(.885)) + P.hx("#3a1a06") * m(.885)
    o = o * (1 - m(.86)) + b * m(.86)
    return P.Image.fromarray((np.clip(np.dstack([o / np.maximum(m(.99), 1e-3), m(.99)]), 0, 1) * 255).astype("uint8")).resize((192, 192), Image.LANCZOS)


def band(gold):
    w, h = 512, 64
    y, x = np.mgrid[0:h, 0:w]
    u = np.abs((x + .5) / w * 2 - 1)
    fade = np.clip((1 - u) / .42, 0, 1)
    fade = fade * fade * (3 - 2 * fade)
    a = fade * (.80 if gold else .74)
    c = np.zeros((h, w, 3)) + P.hx("#1c0f08")
    if gold:
        ln = np.clip(1 - np.abs(np.minimum(y, h - 1 - y) - 3.5) / 1.6, 0, 1) * np.clip((1 - u) / .7, 0, 1)
        c = c * (1 - ln[..., None]) + P.hx("#ffd277") * ln[..., None]
        a = np.maximum(a, ln)
    return Image.fromarray((np.clip(np.dstack([c, a]), 0, 1) * 255).astype("uint8"))


def burst():
    s = 4
    im = Image.new("L", (128 * s, 128 * s), 0)
    pts = []
    for i in range(24):
        q = (62 if i % 4 == 0 else 48 if i % 2 == 0 else 26) * s
        t = math.tau * i / 24
        pts.append((64 * s + q * math.cos(t), 64 * s + q * math.sin(t)))
    ImageDraw.Draw(im).polygon(pts, fill=255)
    a = np.asarray(im.resize((128, 128), Image.LANCZOS)) / 255.
    y, x = (np.mgrid[0:128, 0:128] - 63.5) / 64
    r = np.hypot(x, y)[..., None]
    c = P.hx("#ffd84a") * np.clip(1.2 - r * 1.3, 0, 1) + P.hx("#f0561a") * np.clip(r * 1.3 - .2, 0, 1)
    return Image.fromarray((np.clip(np.dstack([c, a * .92]), 0, 1) * 255).astype("uint8"))


if __name__ == "__main__":
    for i, (n, (cols, k, off)) in enumerate(WEAPON.items()):
        q = dict(quality=92, method=6)
        art = Image.open(f"{UI}/endless/art/weapon_{n}.webp")
        save(tile(cols, art, k, off, 40 + i, -40), f"{UI}/endless/hud/tile_{n}.webp", **q)
        save(round_tile(tile(cols, art, k * .82, off, 40 + i, -40)), f"{UI}/hud/weapon_{n}.webp", **q)
        for s in ("e", "ult"):
            save(tile(cols, Image.open(f"{UI}/baked/skills/{n}_{s}.webp"), .84, (0, 0), 60 + i * 2 + (s == "e"), None, .8),
                 f"{UI}/endless/hud/tile_{n}_{s}.webp", **q)
    save(portrait(), f"{UI}/endless/hud/portrait.webp", quality=92, method=6)
    save(band(False), f"{UI}/hud/band.png")
    save(band(True), f"{UI}/hud/band_gold.png")
    save(burst(), f"{UI}/hud/burst.png")
