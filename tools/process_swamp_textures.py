"""Xử lý 4 texture CC0 (ambientCG / Poly Haven) thành bộ texture địa hình Đầm lầy hợp tông game.

Nguồn (để nguyên trong assets/textures/swamp/source/ – có .gdignore, Godot không nạp):
  Ground037_1K-JPG_Color.jpg (ambientCG, CC0) · brown_mud_02_diff_1k.jpg · brown_mud_leaves_01_diff_1k.jpg ·
  mossy_rock_diff_1k.jpg (Poly Haven, CC0)
Xử lý: làm mềm chi tiết ảnh chụp (lọc trung vị + nhòe bao vòng – giữ lặp liền) cho gần kiểu vẽ tay của bộ cỏ Rừng,
đưa màu về bảng màu đầm (khớp trung bình / độ tương phản theo kênh, giảm tương phản 20–30%).
Kết quả (assets/textures/swamp/):
  swamp_ground.jpg   – nền rêu ô liu (slot grass_tex)
  swamp_mud.jpg      – bùn ướt mép nước (slot dirt_tex)
  swamp_mud_moss.png – mầm rêu / cỏ đầm, alpha theo độ xanh (slot leaves_tex – loang trên bùn)
  swamp_rock.jpg     – đá vách phủ rêu (slot rock_tex)
Chạy: python3 tools/process_swamp_textures.py   (numpy, scipy, Pillow)
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "assets", "textures", "swamp", "source")
OUT = os.path.join(HERE, "..", "assets", "textures", "swamp")


def load(name):
    return np.asarray(Image.open(os.path.join(SRC, name)).convert("RGB")).astype(np.float64)


def soften(a, median=3, blur=0.9):
    out = np.empty_like(a)
    for c in range(3):
        ch = ndimage.median_filter(a[..., c], size=median, mode="wrap")
        out[..., c] = ndimage.gaussian_filter(ch, blur, mode="wrap")
    return out


def grade(a, mean, contrast):
    """Đưa trung bình từng kênh về `mean` (0–255), giữ biến thiên × `contrast`."""
    m = a.reshape(-1, 3).mean(0)
    return (a - m) * contrast + np.array(mean, np.float64)


def save(a, name, alpha=None):
    a = np.clip(a, 0, 255).astype(np.uint8)
    if alpha is not None:
        img = Image.fromarray(np.dstack([a, np.clip(alpha * 255, 0, 255).astype(np.uint8)]), "RGBA")
    else:
        img = Image.fromarray(a, "RGB")
    path = os.path.join(OUT, name)
    img.save(path, quality=92) if name.endswith(".jpg") else img.save(path)
    print("đã ghi", name, img.size)


def main():
    g = soften(load("Ground037_1K-JPG_Color.jpg"), 3, 1.1)
    g = grade(g, (110, 108, 68), 0.8)
    lum = g.mean(-1, keepdims=True)
    save(g * 0.75 + lum * 0.25, "swamp_ground.jpg")   # bớt xanh chói: rêu úa vàng ô liu như bản đồ đầm tham khảo

    m = soften(load("brown_mud_02_diff_1k.jpg"), 3, 0.9)
    save(grade(m, (80, 74, 54), 0.8), "swamp_mud.jpg")   # nâu ô liu – gần tông rêu, không đen hẳn

    raw = load("brown_mud_leaves_01_diff_1k.jpg")
    green = raw[..., 1] - (raw[..., 0] + raw[..., 2]) * 0.5
    alpha = ndimage.gaussian_filter(np.clip((green - 4.0) / 18.0, 0, 1), 1.2, mode="wrap")
    s = soften(raw, 3, 0.8)
    col = grade(s, (70, 84, 40), 0.75)
    save(col, "swamp_mud_moss.png", alpha)

    r = soften(load("mossy_rock_diff_1k.jpg"), 3, 0.9)
    save(grade(r, (84, 86, 68), 0.75), "swamp_rock.jpg")


if __name__ == "__main__":
    main()
