# Đấu trường Hộ Vệ Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Thay sân vuông 4 tông màu của Chế độ Vô Tận bằng một đấu trường tròn chung, phẳng, không che tầm nhìn, không quái nào ra ngoài được.

**Architecture:** Cảnh hình (`guardian_arena.tscn`) tách khỏi luật (`endless_arena.tscn`). Mô hình ngoài vành dựng bằng Blender thành 1 glb; sàn + đất ngoài là 1 mặt phẳng dùng shader. Va chạm chỉ gồm 1 sàn phẳng + vòng tường vô hình; `EndlessArenaBounds` giữ biên mỗi bước vật lý.

**Tech Stack:** Godot 4.7.2 GDScript, GL Compatibility, Jolt, Blender 5.2 (bpy).

**Spec:** `docs/superpowers/specs/2026-12-16-endless-guardian-arena-design.md`

## Global Constraints

- Bán kính vùng đánh 18 m, tâm gốc tọa độ, sàn y = 0; quái xuất hiện ở 12–14,4 m.
- Không vòm / mái / xà / dây chăng ngang ở bất cứ đâu; trong vành chỉ có mặt sàn.
- Vật ngoài vành nằm trong |x| < 15 và phía nam mép sân: khối đặc cao ≤ 1 m (vành nam 0,75 m), rào giáo thanh mảnh ≤ 1,5 m.
- Sàn không dùng đỏ / cam.
- Thêm ≤ 40 lần vẽ, không đèn điểm mới, shader không đọc depth / screen texture.
- Comment, câu chữ tiếng Việt; tên biến / hàm / node tiếng Anh; thụt lề tab.
- Không commit 3 file đang sửa dở của người dùng: `export_presets.cfg`, `assets/materials/mountain_caves_terrain_material.tres`, `levels/mountain/mountain_boss.tscn`.

## Review Focus

- Quái đang bị hất tung / trong lốc ở sát mép: bị giữ ở mép nhưng vẫn rơi xuống và choáng bình thường (Task 1).
- Quái đã chết đang chạy đi (clip Flee): không bị giữ lại giật cục (Task 1).
- Foxy lướt / chiêu cuối ở sát mép: không ra ngoài, không kẹt trong tường (Task 1).
- Golem boss to ×2,4 lao húc vào mép: cả thân không chìm hẳn ra ngoài (Task 1).
- Vào thẳng giai đoạn cao từ save: ấn, tông tím, vết nứt đúng ngay khung đầu, không chạy tween từ giai đoạn 1 (Task 4).

### Task 1: Va chạm tròn và bộ giữ biên

**Files:** Create `entities/endless/endless_arena_bounds.gd`, `tests/endless_bounds_autotest.gd` · Modify `levels/endless/endless_arena.tscn`, `levels/endless/endless_arena.gd`

**Interfaces – Produces:** `class_name EndlessArenaBounds extends Node3D`; `@export var radius := 15.0`, `wall_height := 10.0`, `wall_thickness := 2.0`, `segments := 32`, `floor_min_y := -0.5`; `func clamp_body(body: Node3D) -> bool` (true nếu phải dời); `var corrections: int`. Node trong scene: `Bounds`.

- [ ] **Step 1:** Viết `tests/endless_bounds_autotest.gd`: với từng loại trong `enemy_pool.tres`, 4 con, 12 s, Foxy đổi chỗ sát mép mỗi 100 khung, `weapon_react("fan_push", ra ngoài × 22)` mỗi 150 khung → `check(max_r <= 15.0)`, `check(min_y >= -0.5)`. Thêm: Foxy đặt ở r 14,5 với vận tốc 30 m/s ra ngoài 60 khung → r ≤ 15; Golem boss đặt ở r 20 → 1 bước sau r ≤ 15 − `scaled_radius()` + 0,1; quái `is_dead()` ở r 16 không bị dời; mọi tia dò xuống từ lưới 1 m trong bán kính 14,9 chạm y = 0 ± 0,001.
- [ ] **Step 2:** Chạy → FAIL (ong, kền kền, ảo ảnh).
- [ ] **Step 3:** Viết `EndlessArenaBounds`: `_ready` dựng `segments` hộp (StaticBody3D layer 1, mặt trong đúng bán kính); `process_physics_priority = 1000`; mỗi bước xét group `level_enemy`, `player`, `boss`. Vượt `radius − min(scaled_radius(), 3)` → đưa về đúng bán kính đó, bỏ phần vận tốc hướng ra; y < `floor_min_y` → y = 0,1, vận tốc y = 0. Bỏ qua quái đã chết.
- [ ] **Step 4:** Trong scene bỏ `Rims`, `InvisibleWalls`; sàn va chạm `Ground` 60 × 1 × 60 m.
- [ ] **Step 5:** Chạy test → PASS hết. Commit.

### Task 2: Bộ mô hình Blender (dừng lại cho người dùng xem ảnh)

**Files:** Create `assets/models/endless/guardian_arena/build_guardian_arena.py`, `guardian_arena.glb`

**Interfaces – Produces:** glb có các node gộp theo vật liệu: `Rim`, `Fence`, `Ground` (đất ngoài + hào, phủ shader riêng), `Stands`, `Statues`, `Pillars`, `Gates`, `Braziers`, `Banners`, `Debris`; gốc = tâm sân, đơn vị mét, bắc = −Z Godot. Vị trí chậu lửa = bảng `BRAZIERS` trong script.

- [ ] **Step 1:** Viết script dựng; cuối script tự kiểm: không đỉnh nào có r < 18,0; đỉnh có |x| < 18, phía nam mép sân cao ≤ 1,0 m; in số tam giác (≤ 25.000 sau khi bỏ mặt camera không bao giờ thấy).
- [ ] **Step 2:** Render ảnh góc camera game (giữa sân, sát nam, sát bắc) và toàn cảnh; gửi người dùng.
- [ ] **Step 3:** Người dùng duyệt hình → commit.

### Task 3: Shader sàn và cảnh hình

**Files:** Create `assets/shaders/guardian_arena_floor.gdshader`, `assets/textures/endless/guardian_seal_mask.png`, `levels/endless/guardian_arena.gd`, `levels/endless/guardian_arena.tscn` · Test `tests/endless_arena_view_autotest.gd`

**Interfaces – Consumes:** glb Task 2. **Produces:** `class_name GuardianArena extends Node3D`; `func set_region(index: int, animate: bool)` (0 Rừng, 1 Sa mạc, 2 Đầm lầy, 3 Núi, −1 tắt hết); `func set_corruption(amount: float, animate: bool)` 0..1.

- [ ] **Step 1:** Viết test tầm nhìn: lưới vị trí Foxy 2 m trong r ≤ 14,5; tia từ camera (Foxy + (0; 16,2; 12,9)) tới điểm sàn trong khung nhìn không cắt tam giác nào của cảnh hình trừ `Fence` (rào nhìn xuyên được) và 0,65 m sàn sát bờ nam; không CollisionObject3D nào trong cảnh hình.
- [ ] **Step 2:** Viết shader (tham số `region_glow: vec4`, `corruption: float`) và cảnh; lửa dùng `StylizedFire`.
- [ ] **Step 3:** Chạy test → PASS; chụp ảnh thật trong game. Commit.

### Task 4: Nối vào đấu trường

**Files:** Modify `levels/endless/endless_arena.gd`, `.tscn`, `tests/endless_wave_director_autotest.gd` (dòng ~243–266)

**Interfaces – Consumes:** `GuardianArena.set_region / set_corruption`. **Produces:** `static func theme_for_stage(stage) -> int` giữ nguyên `(stage − 1) % 4`; `static func corruption_for_stage(stage) -> float` = `clampf((stage − 3) / 4.0, 0, 1)`; `current_theme.name` = "Đấu trường Hộ Vệ" hoặc "Hoàng hôn" (Golem).

- [ ] **Step 1:** Sửa test: vùng sáng theo giai đoạn 1–5 là 0, 1, 2, 3, 0; `corruption_for_stage` ở 1, 3, 4, 7, 12 là 0, 0, 0,25, 1, 1; áp `animate = false` ở giai đoạn 7 thì đúng ngay; BOSS_MODE → "Hoàng hôn", về WAVE_MODE → tông cũ.
- [ ] **Step 2:** Chạy → FAIL; thay `THEMES` bằng `THEME_CALM`, `THEME_CORRUPT` (trộn theo `corruption`), `THEME_BOSS`; giữ nhánh điện thoại không tween bầu trời.
- [ ] **Step 3:** Chạy 6 bộ test Vô Tận + 2 bộ mới → PASS. Commit.

### Task 5: Kiểm tra cuối

- [ ] Đo số lần vẽ sân cũ / mới (thêm ≤ 40); ảnh giai đoạn 1, 4, 7 và Golem; chạy thử với bố cục cảm ứng.
- [ ] Cập nhật mục Chế độ Vô Tận trong `CLAUDE.md`. Commit.
