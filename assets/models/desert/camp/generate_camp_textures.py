"""
Tạo các texture PBR cách điệu cho Bộ Đạo Cụ Lều Trại Du Mục Sa Mạc:
1. tex_nomad_canvas_striped.png - Vải bạt sọc du mục: Đỏ gạch (terracotta), Cam đất, Trắng ngà có thớ dệt
2. tex_nomad_canvas_plain.png   - Vải bạt trơn vàng cát sa mạc phong hóa cho lều nhỏ
3. tex_nomad_straw_mat.png       - Thảm cói dệt thô viền hoa văn thổ cẩm đỏ cam
4. tex_desert_wood.png           - Gỗ keo sa mạc phong hóa có thớ vân nứt nẻ
5. tex_charred_wood.png          - Khúc gỗ than củi cháy xém đen có vết nứt tro xám
6. tex_cast_iron.png             - Nồi kim loại cổ rỉ sét nhẹ phế tích
"""

import os
import math
import random
from PIL import Image, ImageDraw, ImageFilter

W, H = 512, 512
OUTPUT_DIR = r"c:\Github\SE116-PTKNLTGUDTTT\assets\models\desert\camp\textures"
os.makedirs(OUTPUT_DIR, exist_ok=True)

def clamp(val, low=0, high=255):
    return max(low, min(high, int(val)))

def make_seamless_noise(width, height, scale=16.0, seed=42):
    random.seed(seed)
    grid_w = int(width / scale) + 2
    grid_h = int(height / scale) + 2
    grid = [[random.uniform(0.0, 1.0) for _ in range(grid_w)] for _ in range(grid_h)]
    for y in range(grid_h):
        grid[y][grid_w - 2] = grid[y][0]
        grid[y][grid_w - 1] = grid[y][1]
    for x in range(grid_w):
        grid[grid_h - 2][x] = grid[0][x]
        grid[grid_h - 1][x] = grid[1][x]
    noise = [[0.0 for _ in range(width)] for _ in range(height)]
    for y in range(height):
        gy = y / scale
        y0 = int(gy)
        fy = gy - y0
        wy = fy * fy * (3.0 - 2.0 * fy)
        for x in range(width):
            gx = x / scale
            x0 = int(gx)
            fx = gx - x0
            wx = fx * fx * (3.0 - 2.0 * fx)
            n00 = grid[y0][x0]
            n10 = grid[y0][x0 + 1]
            n01 = grid[y0 + 1][x0]
            n11 = grid[y0 + 1][x0 + 1]
            top = n00 * (1.0 - wx) + n10 * wx
            bot = n01 * (1.0 - wx) + n11 * wx
            noise[y][x] = top * (1.0 - wy) + bot * wy
    return noise

# 1. TEX_NOMAD_CANVAS_STRIPED: Sọc đỏ gạch, cam đất và trắng ngà
def generate_canvas_striped():
    img = Image.new("RGB", (W, H))
    noise = make_seamless_noise(W, H, scale=12.0, seed=101)
    
    # Bảng màu du mục:
    # 0..127: Đỏ gạch (178, 64, 42)
    # 128..255: Trắng ngà (236, 226, 206)
    # 256..383: Cam đất nung (212, 115, 52)
    # 384..511: Trắng ngà (236, 226, 206)
    stripe_colors = [
        (178, 64, 42),   # Đỏ gạch
        (236, 226, 206), # Trắng ngà
        (212, 115, 52),  # Cam đất
        (236, 226, 206)  # Trắng ngà
    ]
    
    pixels = img.load()
    for y in range(H):
        for x in range(W):
            stripe_idx = (x // 64) % 4
            base_col = stripe_colors[stripe_idx]
            
            # Thớ dệt vải thô
            weave = (math.sin(x * 1.5) * 4.0 + math.sin(y * 1.5) * 4.0)
            n_val = (noise[y][x] - 0.5) * 24.0
            
            # Đường may viền mảnh ở mép sọc
            edge_seam = 0.0
            if (x % 64) in [0, 63]:
                edge_seam = -30.0
            elif (x % 64) in [1, 62]:
                edge_seam = 15.0
                
            r = clamp(base_col[0] + n_val + weave + edge_seam)
            g = clamp(base_col[1] + n_val * 0.9 + weave + edge_seam)
            b = clamp(base_col[2] + n_val * 0.8 + weave + edge_seam)
            pixels[x, y] = (r, g, b)
            
    out_path = os.path.join(OUTPUT_DIR, "tex_nomad_canvas_striped.png")
    img.save(out_path)
    print(f"[OK] Generated {out_path}")

# 2. TEX_NOMAD_CANVAS_PLAIN: Vải bạt vàng cát sa mạc phong hóa cho lều nhỏ
def generate_canvas_plain():
    img = Image.new("RGB", (W, H))
    noise1 = make_seamless_noise(W, H, scale=16.0, seed=202)
    noise2 = make_seamless_noise(W, H, scale=6.0, seed=303)
    
    base_sand = (218, 192, 142) # Vàng cát mộc
    pixels = img.load()
    for y in range(H):
        for x in range(W):
            weave = (math.sin(x * 1.8) * 3.5 + math.sin(y * 1.8) * 3.5)
            n1 = (noise1[y][x] - 0.5) * 30.0
            n2 = (noise2[y][x] - 0.5) * 14.0
            
            r = clamp(base_sand[0] + n1 + n2 + weave)
            g = clamp(base_sand[1] + n1 * 0.95 + n2 * 0.95 + weave)
            b = clamp(base_sand[2] + n1 * 0.85 + n2 * 0.85 + weave)
            pixels[x, y] = (r, g, b)
            
    out_path = os.path.join(OUTPUT_DIR, "tex_nomad_canvas_plain.png")
    img.save(out_path)
    print(f"[OK] Generated {out_path}")

# 3. TEX_NOMAD_STRAW_MAT: Thảm cói dệt thô viền hoa văn đỏ cam
def generate_straw_mat():
    img = Image.new("RGB", (W, H))
    draw = ImageDraw.Draw(img)
    
    # Nền cói dệt vàng rơm
    base_straw = (212, 184, 128)
    straw_dark = (175, 145, 92)
    pixels = img.load()
    for y in range(H):
        for x in range(W):
            # Hoa văn dệt chiếu cói đan chéo
            pattern = ((x // 6 + y // 3) % 2)
            c = base_straw if pattern == 0 else straw_dark
            grain = random.uniform(-8, 8)
            pixels[x, y] = (clamp(c[0] + grain), clamp(c[1] + grain), clamp(c[2] + grain))
            
    # Viền thổ cẩm đỏ cam ở biên
    border_w = 40
    # Khung viền đỏ
    draw.rectangle([0, 0, W, border_w], fill=(168, 52, 36))
    draw.rectangle([0, H - border_w, W, H], fill=(168, 52, 36))
    draw.rectangle([0, 0, border_w, H], fill=(168, 52, 36))
    draw.rectangle([W - border_w, 0, W, H], fill=(168, 52, 36))
    
    # Đường chỉ vàng chạy trong dải đỏ
    draw.rectangle([8, 8, W - 8, border_w - 8], outline=(235, 205, 130), width=3)
    draw.rectangle([8, H - border_w + 8, W - 8, H - 8], outline=(235, 205, 130), width=3)
    draw.rectangle([8, 8, border_w - 8, H - 8], outline=(235, 205, 130), width=3)
    draw.rectangle([W - border_w + 8, 8, W - 8, H - 8], outline=(235, 205, 130), width=3)
    
    out_path = os.path.join(OUTPUT_DIR, "tex_nomad_straw_mat.png")
    img.save(out_path)
    print(f"[OK] Generated {out_path}")

# 4. TEX_DESERT_WOOD: Gỗ keo phong hóa sa mạc có thớ dọc nứt nẻ
def generate_desert_wood():
    img = Image.new("RGB", (W, H))
    noise = make_seamless_noise(W, H, scale=32.0, seed=404)
    base_wood = (112, 76, 48)
    
    pixels = img.load()
    for y in range(H):
        for x in range(W):
            # Thớ dọc
            grain = math.sin(x * 0.15 + noise[y][x] * 12.0) * 26.0
            fine_grain = math.sin(x * 0.8) * 8.0
            n_val = (noise[y][x] - 0.5) * 20.0
            
            r = clamp(base_wood[0] + grain + fine_grain + n_val)
            g = clamp(base_wood[1] + grain * 0.9 + fine_grain * 0.9 + n_val * 0.9)
            b = clamp(base_wood[2] + grain * 0.75 + fine_grain * 0.75 + n_val * 0.75)
            pixels[x, y] = (r, g, b)
            
    out_path = os.path.join(OUTPUT_DIR, "tex_desert_wood.png")
    img.save(out_path)
    print(f"[OK] Generated {out_path}")

# 5. TEX_CHARRED_WOOD: Than củi cháy xém đen có nứt tro
def generate_charred_wood():
    img = Image.new("RGB", (W, H))
    noise1 = make_seamless_noise(W, H, scale=12.0, seed=505)
    noise2 = make_seamless_noise(W, H, scale=4.0, seed=606)
    
    base_charcoal = (38, 36, 35) # Đen xám than củi
    ash_grey = (145, 142, 138)   # Vết tro xám
    
    pixels = img.load()
    for y in range(H):
        for x in range(W):
            crack = math.sin(x * 0.2 + noise1[y][x] * 8.0)
            n = noise2[y][x]
            if n > 0.68:
                # Vết tro xám
                t = (n - 0.68) / 0.32
                r = clamp(base_charcoal[0] * (1.0 - t) + ash_grey[0] * t)
                g = clamp(base_charcoal[1] * (1.0 - t) + ash_grey[1] * t)
                b = clamp(base_charcoal[2] * (1.0 - t) + ash_grey[2] * t)
            else:
                r = clamp(base_charcoal[0] + crack * 8.0)
                g = clamp(base_charcoal[1] + crack * 8.0)
                b = clamp(base_charcoal[2] + crack * 8.0)
            pixels[x, y] = (r, g, b)
            
    out_path = os.path.join(OUTPUT_DIR, "tex_charred_wood.png")
    img.save(out_path)
    print(f"[OK] Generated {out_path}")

# 6. TEX_CAST_IRON: Nồi kim loại cổ rỉ sét nhẹ phế tích
def generate_cast_iron():
    img = Image.new("RGB", (W, H))
    noise = make_seamless_noise(W, H, scale=14.0, seed=707)
    base_iron = (58, 56, 54) # Đen sắt đúc
    rust = (135, 62, 38)     # Vệt rỉ sét
    
    pixels = img.load()
    for y in range(H):
        for x in range(W):
            n = noise[y][x]
            if n > 0.65:
                t = (n - 0.65) / 0.35
                r = clamp(base_iron[0] * (1.0 - t) + rust[0] * t)
                g = clamp(base_iron[1] * (1.0 - t) + rust[1] * t)
                b = clamp(base_iron[2] * (1.0 - t) + rust[2] * t)
            else:
                p = (n - 0.5) * 16.0
                r = clamp(base_iron[0] + p)
                g = clamp(base_iron[1] + p)
                b = clamp(base_iron[2] + p)
            pixels[x, y] = (r, g, b)
            
    out_path = os.path.join(OUTPUT_DIR, "tex_cast_iron.png")
    img.save(out_path)
    print(f"[OK] Generated {out_path}")

if __name__ == "__main__":
    generate_canvas_striped()
    generate_canvas_plain()
    generate_straw_mat()
    generate_desert_wood()
    generate_charred_wood()
    generate_cast_iron()
    print("[ALL CAMP TEXTURES COMPLETE]")
