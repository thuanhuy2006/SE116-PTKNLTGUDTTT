"""
Tạo các texture PBR chân thực cho bộ câu đố Sa Mạc Cổ Đại:
1. tex_sandstone_main.png - Sa thạch vàng ấm phong hóa có vân thớ địa chất sa mạc
2. tex_sandstone_dark.png - Sa thạch sẫm chân đế & diềm mái weathered terracotta
3. tex_ancient_bronze.png - Đồng cổ đinh tán, nẹp góc có vết phong hóa & patina
4. tex_cyan_crystal.png  - Tinh thể ngọc lam lấp lánh phản quang 45 độ
5. tex_cyan_rune.png     - Rãnh cổ tự dẫn sáng ngọc lam phát quang
"""

import math
import random
from PIL import Image, ImageDraw, ImageFilter

W, H = 512, 512

def clamp(val, low=0, high=255):
    return max(low, min(high, int(val)))

def make_seamless_noise(width, height, scale=16.0, seed=42):
    random.seed(seed)
    grid_w = int(width / scale) + 2
    grid_h = int(height / scale) + 2
    grid = [[random.uniform(0.0, 1.0) for _ in range(grid_w)] for _ in range(grid_h)]
    
    # Make grid periodic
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

# -------------------------------------------------------------
# 1. TEX_SANDSTONE_MAIN: Sa thạch vàng ấm sa mạc có vân thớ tự nhiên
# -------------------------------------------------------------
def generate_sandstone_main():
    img = Image.new("RGB", (W, H))
    pixels = img.load()
    
    noise_coarse = make_seamless_noise(W, H, scale=64.0, seed=101)
    noise_med = make_seamless_noise(W, H, scale=24.0, seed=202)
    noise_fine = make_seamless_noise(W, H, scale=6.0, seed=303)
    
    # Màu sa thạch chuẩn theo game:
    # Rock Main: (172, 126, 76)
    # Rock High: (196, 148, 96)
    # Rock Mid:  (142, 98, 56)
    for y in range(H):
        v = y / H
        # Vân thớ địa tầng ngang (horizontal strata)
        strata = math.sin(v * math.pi * 8.0 + noise_coarse[y][0] * 3.0) * 0.5 + 0.5
        strata_fine = math.sin(v * math.pi * 24.0 + noise_med[y][0] * 4.0) * 0.5 + 0.5
        
        for x in range(W):
            nc = noise_coarse[y][x]
            nm = noise_med[y][x]
            nf = noise_fine[y][x]
            
            # Kết hợp đa tần số
            val = (nc * 0.45 + nm * 0.35 + nf * 0.20)
            val += (strata - 0.5) * 0.22 + (strata_fine - 0.5) * 0.12
            
            # Gritty speckles (hạt khoáng thạch sa mạc)
            grain = (random.random() - 0.5) * 0.08
            val += grain
            
            # Chuyển sắc màu sa thạch vàng ấm
            r = 158 + val * 64
            g = 112 + val * 52
            b = 66 + val * 38
            
            pixels[x, y] = (clamp(r), clamp(g), clamp(b))
            
    img = img.filter(ImageFilter.SMOOTH)
    img.save("assets/models/puzzles/desert/textures/tex_sandstone_main.png")
    print("[OK] Created tex_sandstone_main.png")

# -------------------------------------------------------------
# 2. TEX_SANDSTONE_DARK: Sa thạch sẫm chân đế & vách dày
# -------------------------------------------------------------
def generate_sandstone_dark():
    img = Image.new("RGB", (W, H))
    pixels = img.load()
    
    noise_coarse = make_seamless_noise(W, H, scale=48.0, seed=404)
    noise_med = make_seamless_noise(W, H, scale=18.0, seed=505)
    noise_fine = make_seamless_noise(W, H, scale=5.0, seed=606)
    
    # Màu sa thạch sẫm chân đế:
    # Rock Dark: (102, 68, 34)
    # Rock Deep: (74, 46, 22)
    # Rock Mid:  (128, 86, 46)
    for y in range(H):
        v = y / H
        strata = math.sin(v * math.pi * 6.0 + noise_coarse[y][0] * 2.5) * 0.5 + 0.5
        for x in range(W):
            nc = noise_coarse[y][x]
            nm = noise_med[y][x]
            nf = noise_fine[y][x]
            
            val = (nc * 0.50 + nm * 0.30 + nf * 0.20)
            val += (strata - 0.5) * 0.18 + (random.random() - 0.5) * 0.09
            
            r = 86 + val * 48
            g = 56 + val * 36
            b = 28 + val * 24
            
            pixels[x, y] = (clamp(r), clamp(g), clamp(b))
            
    img = img.filter(ImageFilter.SMOOTH)
    img.save("assets/models/puzzles/desert/textures/tex_sandstone_dark.png")
    print("[OK] Created tex_sandstone_dark.png")

# -------------------------------------------------------------
# 3. TEX_ANCIENT_BRONZE: Đồng cổ đinh tán & nẹp đai
# -------------------------------------------------------------
def generate_ancient_bronze():
    img = Image.new("RGB", (W, H))
    pixels = img.load()
    
    noise_coarse = make_seamless_noise(W, H, scale=32.0, seed=707)
    noise_fine = make_seamless_noise(W, H, scale=8.0, seed=808)
    
    # Đồng cổ nâu vàng ánh kim với tì vết oxy hóa phong hóa sa mạc
    for y in range(H):
        for x in range(W):
            nc = noise_coarse[y][x]
            nf = noise_fine[y][x]
            val = nc * 0.65 + nf * 0.35 + (random.random() - 0.5) * 0.06
            
            # Base bronze
            r = 142 + val * 48
            g = 96 + val * 36
            b = 48 + val * 24
            
            # Vết oxy hóa patina rỉ xanh lốm đốm nhẹ trong khe
            if nc < 0.24 and nf > 0.60:
                r = clamp(r * 0.70)
                g = clamp(g * 1.15)
                b = clamp(b * 1.25)
                
            pixels[x, y] = (clamp(r), clamp(g), clamp(b))
            
    img = img.filter(ImageFilter.SMOOTH)
    img.save("assets/models/puzzles/desert/textures/tex_ancient_bronze.png")
    print("[OK] Created tex_ancient_bronze.png")

# -------------------------------------------------------------
# 4. TEX_CYAN_CRYSTAL: Gương tinh thể ngọc lam lấp lánh 45 độ
# -------------------------------------------------------------
def generate_cyan_crystal():
    img = Image.new("RGB", (W, H))
    pixels = img.load()
    
    noise_med = make_seamless_noise(W, H, scale=28.0, seed=909)
    noise_fine = make_seamless_noise(W, H, scale=7.0, seed=1010)
    
    # Màu tinh thể ngọc lam phát sáng cao cấp:
    # Lõi ngọc lam: (32, 224, 212)
    # Highlight lấp lánh: (160, 255, 248)
    # Viền gương sâu: (18, 142, 136)
    for y in range(H):
        u = x_ratio = 0.5 + 0.5 * math.cos(y / H * math.pi * 4.0)
        for x in range(W):
            nm = noise_med[y][x]
            nf = noise_fine[y][x]
            facet = math.sin((x + y) * 0.12) * math.cos((x - y) * 0.12) * 0.5 + 0.5
            val = nm * 0.50 + nf * 0.30 + facet * 0.20
            
            r = 24 + val * 64
            g = 188 + val * 64
            b = 180 + val * 72
            
            pixels[x, y] = (clamp(r), clamp(g), clamp(b))
            
    img = img.filter(ImageFilter.SMOOTH)
    img.save("assets/models/puzzles/desert/textures/tex_cyan_crystal.png")
    print("[OK] Created tex_cyan_crystal.png")

# -------------------------------------------------------------
# 5. TEX_CYAN_RUNE: Rãnh cổ tự dẫn đường laser
# -------------------------------------------------------------
def generate_cyan_rune():
    img = Image.new("RGB", (W, H))
    pixels = img.load()
    
    noise_fine = make_seamless_noise(W, H, scale=12.0, seed=1111)
    for y in range(H):
        v = abs(y / H - 0.5) * 2.0 # 0 ở giữa rãnh, 1 ở mép
        glow = math.exp(-v * 2.8) # Phát quang mạnh ở trục giữa rãnh
        for x in range(W):
            nf = noise_fine[y][x]
            rune_pat = math.sin(x * 0.18 + nf * 4.0) * 0.5 + 0.5
            val = glow * 0.75 + rune_pat * 0.25
            
            r = 30 + val * 40
            g = 160 + val * 92
            b = 150 + val * 102
            
            pixels[x, y] = (clamp(r), clamp(g), clamp(b))
            
    img = img.filter(ImageFilter.SMOOTH)
    img.save("assets/models/puzzles/desert/textures/tex_cyan_rune.png")
    print("[OK] Created tex_cyan_rune.png")

# -------------------------------------------------------------
# 6. TEX_AMBER_CRYSTAL: Tinh thể hổ phách ngọc phát sáng trụ Reset
# -------------------------------------------------------------
def generate_amber_crystal():
    img = Image.new("RGB", (W, H))
    pixels = img.load()
    
    noise_med = make_seamless_noise(W, H, scale=24.0, seed=1212)
    noise_fine = make_seamless_noise(W, H, scale=6.0, seed=1313)
    
    for y in range(H):
        for x in range(W):
            nm = noise_med[y][x]
            nf = noise_fine[y][x]
            facet = math.sin((x + y) * 0.14) * math.cos((x - y) * 0.14) * 0.5 + 0.5
            val = nm * 0.50 + nf * 0.30 + facet * 0.20
            
            r = 210 + val * 45
            g = 100 + val * 55
            b = 16 + val * 35
            
            pixels[x, y] = (clamp(r), clamp(g), clamp(b))
            
    img = img.filter(ImageFilter.SMOOTH)
    img.save("assets/models/puzzles/desert/textures/tex_amber_crystal.png")
    print("[OK] Created tex_amber_crystal.png")

# -------------------------------------------------------------
# 7. TEX_DUNE_SAND: Cát cồn sa mạc ấm áp có gợn sóng gió
# -------------------------------------------------------------
def generate_dune_sand():
    img = Image.new("RGB", (W, H))
    pixels = img.load()
    
    noise_coarse = make_seamless_noise(W, H, scale=48.0, seed=1414)
    noise_fine = make_seamless_noise(W, H, scale=8.0, seed=1515)
    
    for y in range(H):
        v = y / H
        ripple = math.sin(v * math.pi * 12.0 + noise_coarse[y][0] * 3.0) * 0.5 + 0.5
        for x in range(W):
            nc = noise_coarse[y][x]
            nf = noise_fine[y][x]
            val = nc * 0.40 + nf * 0.30 + ripple * 0.30 + (random.random() - 0.5) * 0.08
            
            # Màu cát ấm cồn cát
            r = 196 + val * 44
            g = 142 + val * 36
            b = 78 + val * 26
            
            pixels[x, y] = (clamp(r), clamp(g), clamp(b))
            
    img = img.filter(ImageFilter.SMOOTH)
    img.save("assets/models/puzzles/desert/textures/tex_dune_sand.png")
    print("[OK] Created tex_dune_sand.png")

if __name__ == "__main__":
    generate_sandstone_main()
    generate_sandstone_dark()
    generate_ancient_bronze()
    generate_cyan_crystal()
    generate_cyan_rune()
    generate_amber_crystal()
    generate_dune_sand()
    print("=== TOÀN BỘ 7 TEXTURES ĐÃ ĐƯỢC TẠO XONG ===")
