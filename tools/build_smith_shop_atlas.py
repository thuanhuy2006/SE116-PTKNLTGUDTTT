"""Vẽ sẵn mọi hình tĩnh của Quầy Bác Thợ Rèn (Cửa hàng Vô Tận) vào MỘT ảnh – trong game cả quầy dùng chung 1 texture.

Chạy: python tools/build_smith_shop_atlas.py   rồi   godot --headless --path . --import
Cần: Chrome, Pillow. Ghi đè assets/ui/endless/smith/smith_atlas.webp và ui/endless/shop/smith_atlas.gd.
Mỗi hình khai báo bằng kích thước trên hình phác 1600 x 900; `o` = phần bóng / quầng tràn ra ngoài khung.
"""
import os, subprocess, sys, tempfile
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..")).replace("\\", "/")
OUT = ROOT + "/assets/ui/endless/smith/smith_atlas.webp"
GD = ROOT + "/ui/endless/shop/smith_atlas.gd"
CHROME = os.environ.get("CHROME", r"C:\Program Files\Google\Chrome\Application\chrome.exe")
K = 1.25          # ảnh to hơn hình phác: vừa khít màn 1080p
WIDTH = 2048

WOOD = "background:linear-gradient(#0000,#0005),url(models/swamp/planks/planks_wood_tile.png) 0 0/420px;"
PAPER = "background:radial-gradient(ellipse at 50% 40%,#fbeecb 40%,#edd39a 85%,#d2a866);"
BTN = "border-radius:14px;border:3px solid #5a2c10;box-shadow:0 5px 0 #4a220b,0 9px 12px #0008,inset 0 2px 0 #ffffff55;"
RARITY = ["#8CA89A", "#3d8fd8", "#9c4fc0", "#e69a10"]
GEM = ["#b9cdc2", "#4aa8ff", "#c25fe0", "#ffc02e"]
ECHO = {"echo_sword": "#40f2e6", "echo_fan": "#73ff73", "echo_guardian": "#ffd14d", "echo_gun": "#59b8ff",
        "echo_hammer": "#ff9e3d", "echo_striker": "#c780ff"}

S = []            # (tên, rộng, cao, tràn, html)


def add(name, w, h, html, o=0):
    S.append((name, w, h, o, html))


def box(name, w, h, css, o=0, inner=""):
    add(name, w, h, f'<div style="width:{w}px;height:{h}px;box-sizing:border-box;{css}">{inner}</div>', o)


def svg(name, w, h, body, vb=None, o=0, css=""):
    add(name, w, h, f'<svg width="{w}" height="{h}" viewBox="{vb or f"0 0 {w} {h}"}" style="display:block;overflow:visible;{css}">{body}</svg>', o)


def tails(lv):
    s = ""
    for i in (0, 4, 1, 3, 2):
        on, a, f = i < lv, (i - 2) * 35, (-1 if i > 2 else 1)
        c, k, w = ("#f0801f", "#5d2608", "#fff3d8") if on else ("#2d2925", "#978a72", "#4d473d")
        s += (f'<g transform="translate(0,-2) rotate({a}) scale({f},1)"><path d="M0 4C-9 -6 -19 -20 -14 -40C-11 -53 0 -58 10 -70C18 -52 17 -34 11 -20C8 -10 4 -2 0 4Z" '
              f'fill="{c}" stroke="{k}" stroke-width="2.4" stroke-linejoin="round"/><path d="M-14.5 -38C-11 -53 0 -58 10 -70C16 -57 17 -47 15.5 -36C11 -42 8 -33 3 -40C-2 -32 -7 -43 -14.5 -38Z" fill="{w}"/></g>')
    c, k, w = ("#f0801f", "#5d2608", "#fff3d8") if lv else ("#3a352e", "#978a72", "#5a5347")
    return s + (f'<g transform="translate(0,2)"><path d="M-21 -17L-13 -10Q0 -15 13 -10L21 -17L19 1Q12 14 0 19Q-12 14 -19 1Z" fill="{c}" stroke="{k}" stroke-width="2.4" stroke-linejoin="round"/>'
                f'<path d="M-18 3Q-8 1 0 11Q8 1 18 3Q11 14 0 18Q-11 14 -18 3Z" fill="{w}"/><circle cx="-8" cy="0" r="2.2" fill="#2a1208"/><circle cx="8" cy="0" r="2.2" fill="#2a1208"/><circle cx="0" cy="14" r="2.6" fill="#2a1208"/></g>')


# --- khung lớn
svg("awning", 160, 104, '<g style="filter:drop-shadow(0 7px 6px #000a)">' + "".join(
    f'<path d="M{i*80} 0H{i*80+80}V56A40 30 0 0 1 {i*80} 56Z" fill="{"#f6e3b8" if i % 2 else "#b5371f"}" stroke="#5a1f10" stroke-width="2"/>' for i in range(-2, 5))
    + '</g><rect x="-200" width="600" height="12" fill="#5b3216"/>')
add("counter", 800, 320, f'<div style="height:320px;width:800px;position:relative;overflow:hidden"><div style="position:absolute;left:-40px;right:-40px;top:16px;height:304px;{WOOD}box-shadow:0 -6px 14px #000a"></div>'
    '<div style="position:absolute;left:0;right:0;top:16px;height:304px;background:linear-gradient(#3a1b0a66,#1a0a03aa)"></div><div style="position:absolute;left:0;right:0;top:16px;height:8px;background:#8a5228"></div></div>')
box("paper", 140, 140, PAPER + "border:3px solid #7b4a22;border-radius:14px;box-shadow:0 8px 16px #0009,inset 0 0 22px #a8702f66", 26)
box("bubble", 80, 60, "background:#fff8e4;border:3px solid #7b4a22;border-radius:16px;box-shadow:0 3px 6px #0006", 10)
box("bench", 140, 76, "border-radius:18px;background:linear-gradient(#7a4524,#5a2f15);border:3px solid #34190a;box-shadow:0 6px 12px #0009,inset 0 0 0 3px #7a4524,inset 0 0 0 4.5px #e7bd7a99", 20)
for n, on in (("sign_on", True), ("sign_off", False)):
    box(n, 228, 64, WOOD + f"border:3px solid {'#ffd45e' if on else '#4a260e'};border-radius:12px;box-shadow:{'0 0 16px #ffb93c,' if on else ''}0 6px 12px #000a", 22)
box("chip", 70, 44, "background:#4a260eee;border:2px solid #d89a45;border-radius:22px", 2)

# --- thẻ hàng
for i, c in enumerate(RARITY):
    box(f"card{i}", 172, 262, PAPER + f"border:4px solid {c};border-radius:26px 26px 14px 14px;box-shadow:0 8px 16px #0009,inset 0 0 22px #a8702f66;position:relative", 24,
        '<div style="position:absolute;left:50%;top:6px;width:14px;height:14px;margin-left:-7px;border-radius:50%;background:#3a1c08;border:2px solid #c98a3e;box-sizing:border-box"></div>')
    box(f"thumb{i}", 116, 104, f"border-radius:18px;background:radial-gradient({c},#1c2a28)")
    box(f"gem{i}", 18, 18, f"transform:rotate(45deg);border-radius:4px;background:{GEM[i]};border:2px solid #fff6;box-shadow:0 0 9px {GEM[i]}", 14)
box("card_glow", 90, 90, "border-radius:26px 26px 14px 14px;box-shadow:0 0 0 4px #ffd45e,0 0 26px 2px #ffb93c", 34)
box("card_merge", 90, 90, "border-radius:26px 26px 14px 14px;box-shadow:0 0 0 2px #fff2b0,0 0 16px 2px #ffe26a", 24)
box("strap", 8, 42, "background:#c9a36a;border-radius:4px;box-shadow:0 1px 2px #000", 3)
box("price", 48, 48, "background:#b5371f;border:3px solid #6d1d0e;border-radius:50%;box-shadow:0 3px 6px #0008", 10)
box("price_off", 48, 48, "background:#77685a;border:3px solid #41352b;border-radius:50%;box-shadow:0 3px 6px #0008", 10)
box("badge", 34, 34, "background:#2a1509ee;border:2px solid #cfa45a;border-radius:50%", 2)

# --- nút
for n, a, b in (("btn_red", "#d5612b", "#8a2f14"), ("btn_teal", "#369a8c", "#1b564f"), ("btn_gold", "#f39a35", "#cf5a18"), ("btn_grey", "#8d7c69", "#5c4d3f")):
    box(n, 110, 54, f"background:linear-gradient({a},{b});{BTN}", 16)
for n, g in (("btn_start", "radial-gradient(ellipse at 50% 30%,#ffb03f,#d0481a 75%)"), ("btn_start_off", "radial-gradient(ellipse at 50% 30%,#a3917d,#5c4d3f 75%)")):
    box(n, 330, 150, f"background:{g};{BTN}border-radius:26px;border-width:5px", 18)
box("btn_round", 54, 54, "border-radius:50%;background:radial-gradient(#e9a13b,#8a3a14);border:3px solid #ffe0a0;box-shadow:0 3px 6px #0008", 8)
box("btn_close", 46, 46, "border-radius:50%;background:radial-gradient(#8a5228,#4a260e);border:3px solid #d89a45;box-shadow:0 3px 6px #0008", 8)

# --- ô đồ, bảng nhỏ
box("slot", 50, 50, "border-radius:12px;background:#0b1512cc;border:2px solid #cfa45a", 1)
box("slot_bag", 50, 50, "border-radius:12px;background:#2a1509;border:2px solid #cfa45a88", 1)
box("slot_empty", 50, 50, "border-radius:12px;background:#0b151299;border:2px dashed #ffffff4d", 1)
box("slot_hi", 50, 50, "border-radius:12px;background:#ffd45e22;border:2px solid #ffd45e;box-shadow:0 0 12px #ffd45e", 14)
box("slot_warn", 50, 50, "border-radius:12px;border:3px solid #ff7a2e", 1)
box("odds", 120, 72, "border-radius:13px;background:#1d0f07e6;border:2px solid #a8702f", 1)
box("bar", 60, 13, "border-radius:8px;background:#1b0c05;border:2px solid #a8702f")
box("bar_fill", 60, 9, "border-radius:5px;background:linear-gradient(90deg,#d8441b,#ffc44d)")
box("row_hi", 60, 34, "background:#7da63a52;border-radius:9px")
box("row_hit", 60, 34, "background:#c8452a3a;border-radius:9px")
box("tag_gold", 80, 34, "background:#1d1512e8;border:2px solid #c98a3e;border-radius:10px")
box("tag_blue", 80, 34, "background:#121a26e8;border:2px solid #8fc7e0;border-radius:10px")
svg("dash", 236, 2, '<path d="M0 1H236" stroke="#b98a4c" stroke-width="1.4" stroke-dasharray="4 3" opacity=".75"/>')
box("core", 44, 44, "transform:rotate(45deg);border-radius:8px;border:3px solid #8a3a1c;background:radial-gradient(#ffd27a,#d8541b)", 11)
box("core_off", 44, 44, "transform:rotate(45deg);border-radius:8px;border:3px dashed #a77a45;background:#0001", 11)
box("frame_glow", 140, 140, "border-radius:46px;box-shadow:0 0 22px 4px #ffd45e,inset 0 0 18px 4px #ffd45e", 34)
box("echo_glow", 170, 170, "border-radius:60px;box-shadow:0 0 26px 2px #6bd5ff,inset 0 0 20px 2px #6bd5ff", 34)

# --- biểu tượng
box("coin", 26, 26, "border-radius:50%;background:radial-gradient(circle at 35% 30%,#fff3b0,#f2b632 55%,#a8650f);border:1.5px solid #7a4708", 1)
svg("flame", 30, 34, '<path d="M31 2C36 18 56 26 54 46C53 60 43 68 31 68C19 68 8 60 8 46C8 34 17 30 19 18C25 23 27 27 27 32C33 24 33 12 31 2Z" fill="#ffb23f" stroke="#6d1d0e" stroke-width="4"/>', "0 0 62 70", 1)
svg("up", 28, 28, '<path d="M14 2L25 14H18V26H10V14H3Z" fill="#ffe9b8" stroke="#5a1f10" stroke-width="2" stroke-linejoin="round"/>', None, 1)
svg("refresh", 30, 30, '<g fill="none" stroke="#f6f3dc" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"><path d="M10 27A21 21 0 0 1 47 18"/><path d="M50 33A21 21 0 0 1 13 42"/><path d="M49 5V20H34"/><path d="M11 55V40H26"/></g>', "0 0 60 60", 1)
svg("swap", 30, 30, '<g fill="none" stroke="#fff" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"><path d="M9 26V5M3 11L9 5L15 11"/><path d="M21 4V25M15 19L21 25L27 19"/></g>', None, 1)
svg("close", 22, 22, '<path d="M4 4L18 18M18 4L4 18" stroke="#ffe9b8" stroke-width="4" stroke-linecap="round"/>', None, 1)
svg("star", 16, 16, '<path d="M8 .8L10.2 5.4L15.2 6L11.5 9.5L12.5 14.6L8 12L3.5 14.6L4.5 9.5L.8 6L5.8 5.4Z" fill="#ffd45e" stroke="#7a4a08" stroke-width="1.2" stroke-linejoin="round"/>', None, 1)
svg("star_off", 16, 16, '<path d="M8 .8L10.2 5.4L15.2 6L11.5 9.5L12.5 14.6L8 12L3.5 14.6L4.5 9.5L.8 6L5.8 5.4Z" fill="#0002" stroke="#8a6a44" stroke-width="1.2" stroke-linejoin="round"/>', None, 1)
svg("next", 16, 12, '<path d="M1 6H13M9 2L14 6L9 10" fill="none" stroke="#9fe07a" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>', None, 1)
svg("plus", 24, 24, '<path d="M12 4V20M4 12H20" stroke="#ffd45e" stroke-width="4" stroke-linecap="round"/>', None, 1)
svg("merge", 28, 28, '<path d="M14 2L24 13H18V20H10V13H4Z" fill="#8ee05a" stroke="#234d10" stroke-width="2" stroke-linejoin="round"/><path d="M6 25H22" stroke="#8ee05a" stroke-width="3" stroke-linecap="round"/>', None, 1)
for n, d, c in (("lock_on", "M8 13V8.5A6 6 0 0 1 20 8.5V13", "#ffd45e"), ("lock_off", "M8 13V8.5A6 6 0 0 1 19.4 6.2", "#c9a36a")):
    svg(n, 28, 28, f'<path d="{d}" fill="none" stroke="{c}" stroke-width="3.2" stroke-linecap="round"/><rect x="4.5" y="12.5" width="19" height="13" rx="3.5" fill="{c}" stroke="#4a260e" stroke-width="1.6"/><circle cx="14" cy="18.5" r="2" fill="#4a260e"/>', None, 1)
svg("link", 150, 80, '<path d="M4 72Q64 -10 146 34" fill="none" stroke="#9fe8ff" stroke-width="3.4" stroke-dasharray="3 12" stroke-linecap="round" opacity=".85"/>', None, 2)
for lv in range(6):
    svg(f"tails{lv}", 170, 96, tails(lv), "-85 -74 170 96", 3)

# --- chân dung
for n, f, w, c in (("foxy", "foxy", 100, "#b5371f"), ("smith", "smith", 124, "#d89a45")):
    add(n, w, w, f'<img src="ui/portraits/{f}.png" style="display:block;box-sizing:border-box;width:{w}px;height:{w}px;border-radius:50%;border:{4 if w < 110 else 5}px solid {c};box-shadow:0 5px 9px #0008">', 14)
for n, c in ECHO.items():
    add(n, 124, 124, f'<div style="width:124px;height:124px;position:relative;filter:drop-shadow(0 0 12px {c})"><img src="ui/portraits/foxy.png" style="width:100%;border-radius:50%;filter:grayscale(1) brightness(1.15) contrast(1.1);display:block">'
        f'<div style="position:absolute;inset:0;border-radius:50%;background:{c};mix-blend-mode:color"></div><div style="position:absolute;inset:0;box-sizing:border-box;border-radius:50%;background:radial-gradient(#0000 45%,{c}cc);border:3px solid {c}"></div></div>', 22)
box("echo_none", 88, 88, "border-radius:50%;border:3px dashed #b9d9e8", 1)
box("echo_ring", 62, 62, "border-radius:50%;background:radial-gradient(#3aa8a4,#0e2c3a);border:3px solid #9ff5ec", 2)


def main():
    gap, x, y, shelf = 3, 3, 3, 0
    cells, html = {}, ""
    for name, w, h, o, body in sorted(S, key=lambda s: -(s[2] + 2 * s[3])):
        pw, ph = round((w + 2 * o) * K), round((h + 2 * o) * K)
        if x + pw + gap > WIDTH:
            x, y, shelf = gap, y + shelf + gap, 0
        cells[name] = (x, y, pw, ph, o)
        html += (f'<div style="position:absolute;left:{x / K}px;top:{y / K}px;width:{pw / K}px;height:{ph / K}px;overflow:hidden">'
                 f'<div style="position:absolute;left:{o}px;top:{o}px">{body}</div></div>\n')
        x, shelf = x + pw + gap, max(shelf, ph)
    height = y + shelf + gap
    page = (f'<!doctype html><meta charset="utf8"><base href="file:///{ROOT}/assets/"><style>html,body{{margin:0;background:transparent;overflow:hidden}}</style>{html}')
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        src, png = os.path.join(tmp, "atlas.html"), os.path.join(tmp, "atlas.png")
        open(src, "w", encoding="utf8").write(page)
        subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--allow-file-access-from-files", f"--user-data-dir={tmp}/chrome",
                        f"--force-device-scale-factor={K}", "--default-background-color=00000000", "--virtual-time-budget=6000",
                        f"--window-size={round(WIDTH / K) + 2},{round(height / K) + 2}", f"--screenshot={png}", "file:///" + src.replace("\\", "/")],
                       check=True, capture_output=True)
        im = Image.open(png).convert("RGBA").crop((0, 0, WIDTH, height))
        os.makedirs(os.path.dirname(OUT), exist_ok=True)
        im.save(OUT, "WEBP", lossless=True, quality=100)
    rows = "\n".join(f'\t&"{n}": [{c[0]}, {c[1]}, {c[2]}, {c[3]}, {c[4]}],' for n, c in sorted(cells.items()))
    open(GD, "w", encoding="utf8", newline="\n").write(f'''extends RefCounted

## Hình vẽ sẵn của Quầy Bác Thợ Rèn – SINH BỞI tools/build_smith_shop_atlas.py, đừng sửa tay.
## Mọi hình nằm chung một ảnh nên cả quầy gộp được lần vẽ. Kích thước tính theo hình phác 1600 x 900.

const NineSlice := preload("res://ui/endless/shop/nine_slice_box.gd")
const TEX := preload("res://assets/ui/endless/smith/smith_atlas.webp")
const SCALE := {K}
## tên → [x, y, rộng, cao (điểm ảnh), phần tràn ra ngoài khung (đơn vị hình phác)]
const CELLS := {{
{rows}
}}

static var _tex: Dictionary = {{}}


static func has(id: StringName) -> bool:
	return CELLS.has(id)


## Phần bóng / quầng tràn ra ngoài khung (đơn vị hình phác).
static func spill(id: StringName) -> float:
	return float(CELLS[id][4])


static func tex(id: StringName) -> AtlasTexture:
	if not _tex.has(id):
		var c: Array = CELLS[id]
		var t := AtlasTexture.new()
		t.atlas = TEX
		t.region = Rect2(c[0], c[1], c[2], c[3])
		_tex[id] = t
	return _tex[id]


## Khung co giãn 9 mảnh: `corner` = phần góc giữ nguyên (đơn vị hình phác), `k` = tỉ lệ hình phác → màn hình.
static func box(id: StringName, corner: float, k: float, tint: Color = Color.WHITE) -> StyleBox:
	var c: Array = CELLS[id]
	var s := NineSlice.new()
	s.texture = TEX
	s.region = Rect2(c[0], c[1], c[2], c[3])
	s.margin = (corner + spill(id)) * SCALE
	s.spill = spill(id) * k
	s.scale = k / SCALE
	s.tint = tint
	s.set_content_margin_all(0.0)
	return s
''')
    print(f"{WIDTH} x {height}, {len(cells)} hinh, {os.path.getsize(OUT) // 1024} KB")


main()
