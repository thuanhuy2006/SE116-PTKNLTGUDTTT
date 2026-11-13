# Desert Region 2 & Rail Quizzes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Hoàn thiện 2 màn giải đố đường ray (`quiz_1.tscn`, `quiz_2.tscn`) cùng bộ model `.glb` dựng bằng Blender 5.2 để gửi người dùng duyệt xong **Giai đoạn 1**, sau đó xây dựng hệ quái Sa Mạc và thiết kế lại toàn bộ `desert_region_2.tscn` trong **Giai đoạn 2** khớp bản phác thảo 2D/3D.

**Architecture:** Tách rõ 2 chặng bàn giao. Ở Giai đoạn 1, toàn bộ hình học ray, bệ xuất phát xanh dương, trạm xám, đích đỏ, cầu năng lượng và Trụ Nhật Nguyệt giữa sân được sinh bằng script Blender 5.2 (`.glb` ở tỉ lệ `CELL_SIZE = 2.0 m`) và điều khiển qua `PuzzleRailManager` + `RailPuzzleController` (hỗ trợ cả chạy lẻ F6 lẫn `embedded_mode = true`). Ở Giai đoạn 2, thêm 6 script quái Sa Mạc kế thừa `ForestEnemy`, đồng bộ `SunMoonTotem` với `DayNightZone`, rồi tái cấu trúc `DesertRegion2Builder` dựng địa hình `152 × 88` (`304m × 176m`) nhúng trực tiếp `quiz_1`/`quiz_2` vào 2 hố lõm 4 mặt thang trên cao nguyên Đông Bắc.

**Tech Stack:** Godot 4.7 (GL Compatibility, Jolt Physics), GDScript (thụt đầu dòng bằng tab), Blender 5.2 (`bpy` headless → `.glb`), Python/PIL, Godot Headless `SceneTree` autotests.

**Spec:** `docs/superpowers/specs/2026-11-13-desert-region-2-design.md`

---

## Global Constraints

- **Godot Compatibility & Physics:** Dự án chạy GL Compatibility + Jolt Physics trên Godot 4.7; mọi `.glb` xuất từ Blender phải dùng vật liệu Principled BSDF đơn giản tương thích GL Compatibility, không dùng shader nâng cao ngoài pipeline sẵn có.
- **Lưới chuẩn 1:1:** `CELL_SIZE = 2.0 m` thống nhất giữa GridMap của `desert_region_2.tscn` và bàn cờ `PuzzleRailManager`. Cao độ mặt sàn GridMap tính bằng `_y(h) = h * 2.0 + 1.0`.
- **Phím bấm chuẩn `project.godot`:** Không dùng `KEY_E` (đang là `skill_e`) hay `KEY_R` (đang là `ultimate`) trong các puzzle rail; đẩy cầu dùng `interact` (`T`) hoặc đánh gần (`attack`/Chuột trái → `on_tail_hit`), đổi Ngày/Đêm dùng `time_switch` (`Q`) hoặc Trụ Nhật Nguyệt giữa sân, reset cầu dùng phím `F` hoặc bệ Reset (`desert_reset_pedestal.glb`).
- **Quy ước Code & Asset (`CLAUDE.md`):**
  - Thụt đầu dòng GDScript bằng **Tab**. Comment và chuỗi UI viết **tiếng Việt**; tên biến/hàm/lớp/node viết **tiếng Anh**.
  - Tuyệt đối không sửa tay file trong `.godot/`, `.uid` hay `.import` UIDs — luôn để Godot tự re-import tài nguyên.
  - Công trình/vật thể cao đặt phía **Bắc** đường đi và đấu trường; phía **Nam** giữ vật thể thấp `<= 2.0 m` để không che camera nhìn từ phía Nam.
  - Quái Sa Mạc kế thừa `ForestEnemy` và **không** thuộc nhóm `"tail_hittable"`.

---

## Review Focus

Mỗi rủi ro phi hiển nhiên dưới đây đều được khóa chặt bằng một kiểm thử riêng trong đúng Task sở hữu nó:

1. **Spam `Q` / Trụ Nhật Nguyệt khi đang tween hoặc đẩy cầu giữa lúc lăn:** Phải bị bỏ qua an toàn, không làm lệch ô đích hay kẹt trạng thái chuyển cảnh *(xem Task 2 Step 1 & Task 3 Step 1)*.
2. **Rời khỏi `DayNightZone` sau khi giải xong Quiz rồi quay lại:** Ngoài vùng phải trả lại Ban ngày (`Sun.handle_input = false`), biến `is_on` của Quiz vẫn giữ `true`, khi bước vào lại ray phải đồng bộ đúng với `zone_night` *(xem Task 5 Step 1 & Task 7 Step 1)*.
3. **Khớp cao độ và va chạm cầu thang 4 mặt khi nhúng Quiz vào hố lõm `h = 5`:** Bàn ray nằm sát mặt sàn `y = 11.0 m`, ray cao `<= 0.14 m` để Foxy đi xuống từ cả 4 phía Bắc/Nam/Tây/Đông không bị vấp hay lơ lửng *(xem Task 3 Step 1 & Task 7 Step 1)*.
4. **Cổng Khóa Tây Bắc (`WeaponObstacle` `Kind.BOULDER`):** Chỉ vũ khí Búa (`&"Hammer"`) mới phá được; đánh bằng Sword/Fan/Gun không phá và phải hiện gợi ý rõ ràng *(xem Task 5 Step 1 & Task 7 Step 1)*.
5. **Điều kiện mở khóa Kim Tự Tháp (`RootGate`) & Camera Visibility:** Chỉ giải xong 1 trong 2 Quiz thì cả 2 cổng Kim Tự Tháp vẫn đóng; giải đủ cả Quiz 1 và Quiz 2 mới mở vĩnh viễn (`stay_open = true`); mọi vật thể phía Nam đường đi/hố/Kim Tự Tháp cao `<= 2.0 m` *(xem Task 7 Step 1)*.

---

## File Structure

### Giai đoạn 1 — Blender Rail Kit & Quiz 1 / Quiz 2
- `assets/models/puzzles/desert/rail_kit/build_rail_puzzle_kit.py`: Script Blender 5.2 tạo 14 model 3D tỉ lệ `2.0 m` (ray cố định thẳng/cua/nửa-đoạn, ray công tắc Ngày & Đêm, 3 bệ Xanh/Xám/Đỏ, cầu lăn `0.55 m`, Trụ Nhật Nguyệt giữa sân) + render ảnh kiểm tra.
- `assets/models/puzzles/desert/rail_kit/export_rail_puzzle_kit.py`: Xuất sạch từng object trong collection sang 14 file `.glb` tại `assets/models/puzzles/desert/rail_kit/*.glb`.
- `levels/desert/rail_puzzle/puzzle_rail_manager.gd`: Cập nhật đồ thị Quiz 1 (`10×11`) & Quiz 2 (`11×12`) khớp 100% ảnh gốc ở `CELL_SIZE = 2.0`, hỗ trợ render ray modular từ `.glb` (thẳng, cua 90°, T-junction, đầu cụt) và trạng thái nổi/chìm Ngày-Đêm.
- `levels/desert/rail_puzzle/puzzle_ball.gd`: Điều chỉnh kích thước `ball_radius = 0.55`, tốc độ lăn chuẩn `2.0 m/ô`, thay lưới `SphereMesh` bằng `puzzle_ball_orb.glb`, bỏ `KEY_E`.
- `levels/desert/rail_puzzle/rail_puzzle_demo.gd`: Controller 2 chế độ (`embedded_mode`), tích hợp `DayNightZone` + `SunMoonTotem` giữa sân, bỏ `KEY_R` thay bằng `KEY_F` + bệ reset, phát `signal puzzle_solved` & giữ `is_on`.
- `tools/build_rail_quizzes.gd`: Script `SceneTree` dựng/cập nhật sạch `quiz_1.tscn` và `quiz_2.tscn` không cần sửa tay file `.tscn`.
- `levels/desert/rail_puzzle/quiz_1.tscn` & `levels/desert/rail_puzzle/quiz_2.tscn`: Hai scene puzzle hoàn chỉnh chạy lẻ (F6) lẫn nhúng.
- `tests/test_rail_quiz_logic.gd` & `tests/test_rail_quiz_scenes.gd`: Kiểm thử đồ thị đường ray, các tuyến lời giải, đẩy giữa lúc lăn và điều khiển trong scene.

### Giai đoạn 2 — Quái Sa Mạc & Thiết kế lại `desert_region_2.tscn`
- `entities/enemies/desert/scarab.gd`, `scorpion.gd`, `vulture.gd`, `sand_lizard.gd`, `sandstone_golem.gd`, `sandstorm_wraith.gd`: 6 lớp quái Sa Mạc kế thừa `ForestEnemy`, gắn 6 `.glb` có sẵn trong `assets/models/enemies/desert/`.
- `components/puzzle/sun_moon_totem.gd`: Mở rộng nhỏ để khi đặt trong `DayNightZone`, kích hoạt trụ sẽ gọi `zone.toggle()` giúp giữ đồng bộ bộ nhớ Ngày/Đêm của vùng.
- `levels/desert/desert_region_2.gd`: Script màn chơi kế thừa `scripts/level.gd` để nối runtime các tín hiệu `Quiz1.puzzle_solved`, `Quiz2.puzzle_solved` (thắp sáng 2 bia đèn rune & báo tiến độ qua `HudHost`) và `PyramidChest.opened` (vì lambda trong builder không serialize qua `PackedScene.pack()`).
- `tools/desert_region_2_builder.gd`: Tái cấu trúc hoàn toàn sang map `152 × 88` (`CELL = 2.0 m`), Bãi xuất phát SW, Đường chính + 25+ vật thể sa mạc đa dạng thiên Bắc, Khu vực Khóa NW (`WeaponObstacle` Búa + Golem + Rương), Ốc đảo SE, Cao nguyên NE với 2 hố Quiz có 4 mặt thang & `DayNightZone`, Kim Tự Tháp chữ L (`+2/+2/+1`, tầng rộng `4` ô, `2× RootGate`, cầu thang & trụ lan can Tây/Nam, 2 Elite + `LevelGoal`), `Sun.handle_input = false`, `GameHud` + `HudHost`.
- `tools/build_desert_region_2.gd` & `tools/run_build_desert_region_2.gd`: Runner `@tool EditorScript` và runner headless dựng `levels/desert/desert_region_2.tscn`.
- `tests/test_desert_enemies.gd`, `tests/test_desert_puzzles_sync.gd`, `tests/desert_region_2_autotest.gd`: Bộ kiểm thử đơn vị và tích hợp toàn màn.

---

# GIAI ĐOẠN 1: BỘ ASSET RAIL KIT & HOÀN THIỆN QUIZ 1, QUIZ 2

> **Mục tiêu chặng 1:** Hoàn chỉnh `quiz_1.tscn` và `quiz_2.tscn` đúng 100% thiết kế ảnh + asset Blender 5.2 và **DỪNG TẠI CỔNG DUYỆT** để người dùng kiểm tra trực tiếp trước khi chuyển sang Giai đoạn 2.

---

### Task 1: Bộ Asset 3D Rail Puzzle Kit bằng Blender 5.2

**Files:**
- Create: `assets/models/puzzles/desert/rail_kit/build_rail_puzzle_kit.py`
- Create: `assets/models/puzzles/desert/rail_kit/export_rail_puzzle_kit.py`
- Output: `assets/models/puzzles/desert/rail_kit/rail_fixed_{straight,corner,half}.glb`, `rail_switch_day_{straight,corner,half}.glb`, `rail_switch_night_{straight,corner,half}.glb`, `pad_{start_blue,station_grey,goal_red}.glb`, `puzzle_ball_orb.glb`, `rail_day_night_totem.glb` + ảnh kiểm tra `assets/models/puzzles/desert/rail_kit/renders/rail_kit_overview.png`

**Interfaces:**
- Consumes textures tại `assets/models/puzzles/desert/textures/`: `tex_sandstone_main.png`, `tex_sandstone_dark.png`, `tex_ancient_bronze.png`, `tex_amber_crystal.png`, `tex_cyan_rune.png`, `tex_dune_sand.png`.
- Produces 14 file `.glb` chuẩn tâm gốc `(0, 0, 0)` mặt đáy `Y = 0` (trừ `puzzle_ball_orb.glb` tâm cầu `(0, 0.55, 0)` bán kính `0.55 m`): kích thước footprint `2.0 × 2.0 m` khớp `CELL_SIZE = 2.0 m`, ray hướng mặc định dọc `-Z/+Z` (`straight`), `-Z` nối `+X` (`corner`), và tâm `(0,0)` tới `-Z` (`half`).

- [ ] **Step 1: Tạo script dựng hình `assets/models/puzzles/desert/rail_kit/build_rail_puzzle_kit.py`**

Tạo script Blender 5.2 sử dụng bmesh + vật liệu PBR ảnh sa mạc (tận dụng các file PNG trong `assets/models/puzzles/desert/textures/` kết hợp Emission gọn cho kênh Ngày cam, Đêm tím/hồng, Đích đỏ, Xuất phát xanh dương) để xây toàn bộ collection riêng biệt cho từng asset:
- `Rail_Fixed_Straight`, `Rail_Fixed_Corner`, `Rail_Fixed_Half`: rãnh đá sa thạch dẹt dày `0.06 m` + 2 thanh đồng cổ cách tâm `±0.375 m` (khổ ray `0.75 m`), cao tổng `0.12 m` để Foxy đi qua không vấp.
- `Rail_Switch_Day_{Straight,Corner,Half}`: khung đá tối + thanh đồng ánh hổ phách cam `(1.0, 0.56, 0.14)` phát sáng nhẹ (`Emission Strength = 1.6`).
- `Rail_Switch_Night_{Straight,Corner,Half}`: khung đá tối + tinh thể tím/hồng `(0.86, 0.30, 0.96)` phát sáng lạnh (`Emission Strength = 1.6`).
- `Pad_Start_Blue`: đế lục giác/bát giác sa thạch rộng `1.85 m`, dày `0.10 m`, khảm vòng ngọc lam xanh dương sáng.
- `Pad_Station_Grey`: bệ đá bazan xám đậm `1.80 × 1.80 m`, cao `0.12 m`, có 4 chốt hãm góc thấp và lõm tâm đặt cầu.
- `Pad_Goal_Red`: bệ vuông cắt góc `1.88 × 1.88 m`, dày `0.14 m`, khảm ấn đỏ ruby phát sáng rực (bề mặt phẳng sạch ở tâm, không đặt trụ).
- `Puzzle_Ball_Orb`: cầu khối đồng khảm dải ngọc lam phát sáng `r = 0.55 m`, có rãnh xích đạo giúp nhìn rõ chuyển động xoay lăn.
- `Rail_Day_Night_Totem`: trụ đôi Mặt Trời (vàng cam) / Mặt Trăng (tím lam) trên bệ `1.0 × 1.0 m`, cao tổng `2.35 m`, có vòng hào quang nổi bật giữa sân puzzle.

Đồng thời lưu file `.blend` tại `assets/models/puzzles/desert/rail_kit/desert_rail_kit.blend` và render 1 ảnh tổng quan (`Cycles`/`EEVEE_NEXT`, `samples=16`) ra `assets/models/puzzles/desert/rail_kit/renders/rail_kit_overview.png` để kiểm tra thị giác.

- [ ] **Step 2: Tạo script xuất `assets/models/puzzles/desert/rail_kit/export_rail_puzzle_kit.py`**

Mỗi collection `Col_<AssetName>` được chọn riêng, đặt gốc về `(0, 0, 0)` (apply rotation/scale), xuất GLB bằng `bpy.ops.export_scene.gltf(..., export_format='GLB', use_selection=True, export_apply=True)` ra đúng tên file `.glb` thường viết theo quy ước snake_case.

- [ ] **Step 3: Chạy Blender 5.2 sinh và xuất toàn bộ `.glb` + render kiểm tra**

Chạy lần lượt:
```powershell
& "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python assets/models/puzzles/desert/rail_kit/build_rail_puzzle_kit.py
& "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background assets/models/puzzles/desert/rail_kit/desert_rail_kit.blend --python assets/models/puzzles/desert/rail_kit/export_rail_puzzle_kit.py
```
Kiểm tra: toàn bộ 14 file `.glb` và `renders/rail_kit_overview.png` tồn tại với kích thước `> 0`; mở `rail_kit_overview.png` bằng `read_file` để xác nhận hình khối, màu sắc và không có lưới bị đảo normal.

- [ ] **Step 4: Import tài nguyên vào Godot headless để xác thực không lỗi mesh/material**

Chạy:
```powershell
godot --headless --quit --path .
```
Kiểm tra đầu ra console không có lỗi import cho bất kỳ `.glb` nào trong `assets/models/puzzles/desert/rail_kit/`.

- [ ] **Step 5: Commit Giai đoạn asset Rail Kit**

```powershell
git add assets/models/puzzles/desert/rail_kit/
git commit -m "assets: add Blender 5.2 desert rail puzzle 3D kit (.glb)"
```

---

### Task 2: Sửa Đồ thị Quiz 1 & Quiz 2 và Nâng cấp `PuzzleRailManager` lên `CELL_SIZE = 2.0 m`

**Files:**
- Modify: `levels/desert/rail_puzzle/puzzle_rail_manager.gd`
- Create: `tests/test_rail_quiz_logic.gd`

**Interfaces:**
- Consumes: `assets/models/puzzles/desert/rail_kit/rail_*.glb`.
- Produces on `PuzzleRailManager`:
  - `@export var cell_size: float = 2.0` (mặc định `2.0`, thay `const CELL_SIZE := 4.0`)
  - `func get_grid_size() -> Vector2i` (`(10, 11)` cho level 1, `(11, 12)` cho level 2)
  - `func get_start_cell() -> Vector2i` (`(8, 1)` level 1; `(9, 1)` level 2)
  - `func get_goal_cell() -> Vector2i` (`(5, 5)` level 1; `(4, 6)` level 2)
  - `func get_station_cells() -> Array[Vector2i]` (`[(7,3), (1,4), (3,5), (6,9)]` level 1; `[(8,2), (3,3), (6,3), (4,8), (8,8)]` level 2)
  - `func get_totem_cell() -> Vector2i` (`(4, 4)` level 1; `(5, 5)` level 2)
  - `func compute_roll_path(start_cell: Vector2i, push_dir: Vector2i) -> Dictionary`
  - `func set_night_state(night: bool) -> void` (cập nhật logic đồ thị lẫn độ cao/phát sáng của thanh ray `.glb`)

- [ ] **Step 1: Viết test thất bại `tests/test_rail_quiz_logic.gd` (TDD + Edge Case #1)**

Tạo `tests/test_rail_quiz_logic.gd` kiểm chứng:
1. **Quiz 1 (`puzzle_level = 1`):**
   - `cell_size == 2.0`, `get_grid_size() == Vector2i(10, 11)`, `get_totem_cell() == Vector2i(4, 4)`.
   - Kiểm chứng **Tuyến Đông**: Start `(8,1)` đẩy Trái khi Ngày → dừng Trạm `(7,3)`; chuyển Đêm đẩy Xuống từ `(7,3)` → dừng Trạm `(6,9)`; chuyển Ngày đẩy Trái từ `(6,9)` → về Đích `(5,5)` (`hit_goal == true`).
   - Kiểm chứng **Tuyến Tây**: Start `(8,1)` đẩy Trái khi Đêm → dừng Trạm `(1,4)`; giữ Đêm đẩy Xuống → dừng Trạm `(3,5)`; giữ Đêm đẩy Xuống → dừng Trạm `(6,9)`; chuyển Ngày đẩy Trái → Đích `(5,5)` (`hit_goal == true`).
   - Kiểm chứng nhánh cụt Ngày `(8,1)` đẩy Xuống khi Ngày → dừng ngõ cụt `(7,8)` không tới Đích.
2. **Quiz 2 (`puzzle_level = 2`):**
   - `get_grid_size() == Vector2i(11, 12)`, `Start == (9, 1)`, `Goal == (4, 6)`, `get_totem_cell() == Vector2i(5, 5)`.
   - Kiểm chứng **Lời giải 4 nhịp**: Đêm đẩy Trái `(9,1)→(3,3)` → Đêm đẩy Xuống `(3,3)→(4,8)` → Ngày đẩy Phải `(4,8)→(6,3)` → Đêm đẩy Trái `(6,3)→(4,6)` (`hit_goal == true`).
   - Kiểm chứng bẫy ngày tại `(2,6)`: từ `(4,8)` đẩy Lên/Trái không lăn sang `(3,5)` hay vào Đích `(4,6)` khi đang Ban ngày (phải dừng ở đầu cụt `(1,6)`).
3. **Edge Case (Review Focus #1):** Spam `set_night_state(true/false)` liên tiếp không làm hỏng đồ thị cạnh (`_edges` không tự rò rỉ hoặc sai số); đồng thời thử mọi đẩy 2 chiều ngược lại trên cùng nhánh ray để khẳng định đồ thị hoàn toàn đối xứng 2 chiều.

- [ ] **Step 2: Chạy test mới để xác nhận ĐỎ (FAIL như kỳ vọng)**

```powershell
godot --headless --fixed-fps 60 --path . --script res://tests/test_rail_quiz_logic.gd
```
Kỳ vọng: Thoát mã lỗi `1` vì Quiz 1 thiếu nhánh cột `6`, sai nhánh Đêm `(7,5)` và Quiz 2 vẫn đang dùng đồ thị cũ + `CELL_SIZE = 4.0`.

- [ ] **Step 3: Sửa toàn diện `levels/desert/rail_puzzle/puzzle_rail_manager.gd`**

Cập nhật theo chuẩn thiết kế trong Spec §2.3 & §2.4:
1. Đổi `const CELL_SIZE` sang `@export var cell_size: float = 2.0`, cập nhật `cell_to_world()` / `world_to_cell()` / mọi tính toán kích thước theo `cell_size`.
2. Thêm `get_totem_cell()` và `get_station_cells()` public rõ ràng.
3. Thay toàn bộ `_load_level_1()` và `_load_level_2()` bằng đúng danh sách nhánh cố định & nhánh công tắc Ngày/Đêm đã chốt trong Spec (lưu thêm các đầu cụt đơn lẻ như `(2,9)` của Quiz 1 và `(1,6)` của Quiz 2 vào danh sách render ray để hình ảnh hiện đủ 100%).
4. Nâng cấp `_build_rail_visuals()` sang lắp ghép modular bằng `.glb` từ `assets/models/puzzles/desert/rail_kit/`:
   - Tạo helper chung `_build_cell_track_piece(cell: Vector2i, dirs: Array[Vector2i], kit_prefix: String)` dựa trên tập hướng láng giềng `{N, S, E, W}`:
     - 2 hướng đối xứng → `straight.glb`
     - 2 hướng vuông góc → `corner.glb`
     - 1 hướng (đầu cụt) → `half.glb`
     - 3 hướng (ngã 3 T) → `straight.glb` (trên 2 hướng thẳng hàng) + `half.glb` (trên nhánh rẽ)
     - 4 hướng → `2× straight.glb` trực giao
   - Với công tắc Ngày & Đêm: thay vì ẩn biến mất hoàn toàn, dùng `_update_switches_visual()` để nhánh **active** ở `y = +0.02 m`, hiển thị rõ độ sáng; nhánh **inactive** hạ nhẹ xuống `y = -0.04 m` và giảm độ đậm vật liệu, giúp người chơi quan sát được cả lộ trình đối lập.

- [ ] **Step 4: Chạy lại `tests/test_rail_quiz_logic.gd` để xác nhận XANH**

```powershell
godot --headless --fixed-fps 60 --path . --script res://tests/test_rail_quiz_logic.gd
```
Kỳ vọng: Exit code `0`, toàn bộ assert của Quiz 1 (2 tuyến thắng + ngõ cụt), Quiz 2 (lời giải 4 nhịp + bẫy `(1,6)`), tính 2 chiều và spam toggle ĐỀU PASS.

- [ ] **Step 5: Commit `puzzle_rail_manager.gd` và test logic**

```powershell
git add levels/desert/rail_puzzle/puzzle_rail_manager.gd tests/test_rail_quiz_logic.gd
git commit -m "feat(rail-puzzle): fix Quiz 1 & Quiz 2 graphs at 2m cell scale and use modular glb rails"
```

---

### Task 3: Nâng cấp `PuzzleBall`, `RailPuzzleController` & Hoàn thiện `quiz_1.tscn`, `quiz_2.tscn` + CỔNG DUYỆT GIAI ĐOẠN 1

**Files:**
- Modify: `levels/desert/rail_puzzle/puzzle_ball.gd`
- Modify: `levels/desert/rail_puzzle/rail_puzzle_demo.gd`
- Create: `tools/build_rail_quizzes.gd`
- Modify: `levels/desert/rail_puzzle/quiz_1.tscn`
- Modify: `levels/desert/rail_puzzle/quiz_2.tscn`
- Create: `tests/test_rail_quiz_scenes.gd`

**Interfaces:**
- Produces on `PuzzleBall`:
  - `@export var ball_radius: float = 0.55`, `@export var roll_speed: float = 8.0`
  - `func on_tail_hit(attacker_pos: Vector3, _from_echo: bool = false) -> void` (chỉ nhận khi đứng yên; bỏ qua nếu `_rolling == true`)
  - Nhận phím `interact` (`T`), **gỡ `KEY_E`**
- Produces on `RailPuzzleController` (`rail_puzzle_demo.gd`):
  - `signal puzzle_solved`
  - `@export var embedded_mode: bool = false`
  - `@export var puzzle_level: int = 1`
  - `var is_on: bool = false` (tương thích trực tiếp với `RootGate.sources`)
  - Đặt 1 `SunMoonTotem` (`rail_day_night_totem.glb`) ở `rail_manager.get_totem_cell()` (không đặt đè lên `GoalPlatform`)
  - Reset bóng bằng phím `F` (`KEY_F`, **gỡ `KEY_R`**) hoặc qua `ResetPedestal` (`desert_reset_pedestal.glb`) đặt ngoài rìa bàn ray.

- [ ] **Step 1: Viết test thất bại `tests/test_rail_quiz_scenes.gd` (TDD + Edge Case #1 & #3)**

Kiểm tra khi nạp `res://levels/desert/rail_puzzle/quiz_1.tscn` và `res://levels/desert/rail_puzzle/quiz_2.tscn`:
1. Trong cả 2 scene, kiểm tra có đúng Start Pad (`pad_start_blue`), 4/5 Grey Stations (`pad_station_grey`), 1 Red Goal (`pad_goal_red`), 1 `SunMoonTotem` tại ô giữa sân không trùng vị trí với GoalPlatform hay bất kỳ ô ray nào.
2. Xác nhận `PuzzleBall` có `ball_radius <= 0.6` (`0.55`), nhận `on_tail_hit()`, từ chối lệnh đẩy thứ 2 khi đang `_rolling == true` (**Review Focus #1**).
3. Xác nhận chiều cao ray collider/bề mặt `<= 0.16 m` tại mặt phẳng sàn `Y = 0` (**Review Focus #3**), và không đụng phím `KEY_E`/`KEY_R`.
4. Xác nhận khi khởi tạo `rail_puzzle_demo.gd` với `embedded_mode = true`, scene KHÔNG sinh thêm `Foxy3D`, `SunLight`, `WorldEnvironment`, `SandFloor` hay `PuzzleHUD` trùng lặp, và phát `puzzle_solved` + đặt `is_on = true` khi bóng chạm Goal.

- [ ] **Step 2: Chạy test scene mới để xác nhận ĐỎ**

```powershell
godot --headless --fixed-fps 60 --path . --script res://tests/test_rail_quiz_scenes.gd
```
Kỳ vọng: FAIL do `quiz_1.tscn`/`quiz_2.tscn` đang dùng bản phác thảo cũ (`ball_radius = 0.75`, thiếu `embedded_mode`, totem nằm trên GoalPlatform, còn `KEY_E`/`KEY_R`).

- [ ] **Step 3: Cập nhật `puzzle_ball.gd`, `rail_puzzle_demo.gd` và tạo `tools/build_rail_quizzes.gd`**

1. Trong `levels/desert/rail_puzzle/puzzle_ball.gd`:
   - Đặt `@export var ball_radius: float = 0.55`, `@export var roll_speed: float = 8.0`.
   - Trong `_build_visuals()`: nạp `puzzle_ball_orb.glb` thay thế `SphereMesh` tạm (có fallback sạch nếu thiếu file), căn tâm theo `ball_radius`, cập nhật `HintArrow` gọn đẹp không che ray.
   - Trong `_unhandled_input`: chỉ dùng `event.is_action_pressed("interact")` (bỏ `KEY_E`); trong `try_push_from_player()` và `on_tail_hit()` luôn return sớm nếu `_rolling`.
2. Trong `levels/desert/rail_puzzle/rail_puzzle_demo.gd`:
   - Thêm `@export var embedded_mode: bool = false`, `var is_on: bool = false`, `signal puzzle_solved`.
   - Khi `embedded_mode == false`: dựng `Environment`, `SandFloor` có khung viền sa thạch vừa đủ bàn, `DayNightZone` bao trùm toàn bàn, `Foxy3D` đặt gần điểm bắt đầu, và HUD gọn bằng tiếng Việt (`"T / Chuột trái: Đẩy cầu | Q / Trụ giữa: Ngày ↔ Đêm | F / Bệ Reset: Đặt lại"`).
   - Khi `embedded_mode == true`: chỉ dựng `PuzzleRailManager`, `BoardVisuals` (bệ Xanh/Xám/Đỏ `.glb`, sàn ô trống dẹt khớp `Y = 0`), `PuzzleBall`, `MiddleTotem` (`SunMoonTotem` gắn `rail_day_night_totem.glb` đặt đúng `rail_manager.get_totem_cell()`), và `ResetPedestal` (`desert_reset_pedestal.glb` + script kích hoạt `reset_ball_position()`). Khi bóng về Đích: `is_on = true`, đổi màu hào quang Đích, phát `puzzle_solved.emit()`.
   - Bỏ `KEY_R`, đổi sang `KEY_F`. Không tự ý đổi trạng thái `DayNight` toàn cục nếu đang nằm trong `DayNightZone`.
3. Tạo `tools/build_rail_quizzes.gd` (`extends SceneTree`) gói sạch `quiz_1.tscn` (`puzzle_level = 1`, `embedded_mode = false`) và `quiz_2.tscn` (`puzzle_level = 2`, `embedded_mode = false`) bằng `PackedScene` + `ResourceSaver.save()`, rồi chạy sinh lại 2 file `.tscn`.

- [ ] **Step 4: Chạy build `quiz_1.tscn` & `quiz_2.tscn` và chạy `tests/test_rail_quiz_scenes.gd`**

```powershell
godot --headless --fixed-fps 60 --path . --script res://tools/build_rail_quizzes.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_rail_quiz_logic.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_rail_quiz_scenes.gd
```
Kỳ vọng: Cả 3 lệnh exit code `0`, toàn bộ kiểm thử logic & scene đều PASS.

- [ ] **Step 5: Commit Giai đoạn 1 và DỪNG GỬI NGƯỜI DÙNG DUYỆT**

```powershell
git add levels/desert/rail_puzzle/puzzle_ball.gd levels/desert/rail_puzzle/rail_puzzle_demo.gd levels/desert/rail_puzzle/quiz_1.tscn levels/desert/rail_puzzle/quiz_2.tscn tools/build_rail_quizzes.gd tests/test_rail_quiz_scenes.gd
git commit -m "feat(rail-puzzle): complete quiz_1 and quiz_2 standalone & embeddable scenes"
```

> **🛑 CỔNG DUYỆT GIAI ĐOẠN 1 (User Approval Gate):**
> Trước khi bước sang **Task 4 (Giai đoạn 2)**, dừng báo cáo người dùng mở trực tiếp `levels/desert/rail_puzzle/quiz_1.tscn` và `levels/desert/rail_puzzle/quiz_2.tscn` trong Godot (F6) để chơi thử và xác nhận layout, tỉ lệ ray, màu Ngày/Đêm, vị trí Trụ Nhật Nguyệt giữa sân và cảm giác đẩy cầu. Chỉ thực hiện Task 4–7 sau khi người dùng duyệt xong Giai đoạn 1.

---

# GIAI ĐOẠN 2: QUÁI SA MẠC & THIẾT KẾ LẠI `desert_region_2.tscn`

---

### Task 4: Xây dựng 6 Lớp Quái Sa Mạc (`entities/enemies/desert/`) Kế thừa `ForestEnemy`

**Files:**
- Create: `entities/enemies/desert/scarab.gd`
- Create: `entities/enemies/desert/scorpion.gd`
- Create: `entities/enemies/desert/vulture.gd`
- Create: `entities/enemies/desert/sand_lizard.gd`
- Create: `entities/enemies/desert/sandstone_golem.gd`
- Create: `entities/enemies/desert/sandstorm_wraith.gd`
- Create: `tests/test_desert_enemies.gd`

**Interfaces:**
- Consumes: `ForestEnemy` (`entities/enemies/forest/forest_enemy.gd`) và 6 `.glb` tại `assets/models/enemies/desert/`.
- Produces: 6 class `DesertScarab`, `DesertScorpion`, `DesertVulture`, `DesertSandLizard`, `DesertSandstoneGolem`, `DesertStormWraith` khởi tạo trực tiếp qua `.new()`, tự nạp `model_path` và thông số chuẩn theo bảng Spec §3.1.

- [ ] **Step 1: Viết test thất bại `tests/test_desert_enemies.gd` (TDD)**

Kiểm tra cả 6 class:
1. Nạp và `add_child()` thành công vào `SceneTree`, thuộc `ForestEnemy`, nhóm `"enemies"`, **KHÔNG** thuộc nhóm `"tail_hittable"`.
2. Đã nạp đúng model `.glb`, có `AnimationPlayer` với các clip cốt lõi (`Idle`, `Move`, `Attack`, `Hurt`) và có `Hurtbox` trên đúng layer `combat_enemy_hurtbox`.
3. Kiểm tra phân loại `SizeClass`: 4 quái thường là `SMALL`/`MEDIUM`; `DesertSandstoneGolem` & `DesertStormWraith` là `ELITE` với `knockback_immune == true` và HP `>= 150`.

- [ ] **Step 2: Chạy test quái Sa Mạc để xác nhận ĐỎ**

```powershell
godot --headless --fixed-fps 60 --path . --script res://tests/test_desert_enemies.gd
```
Kỳ vọng: FAIL do chưa có thư mục/script trong `entities/enemies/desert/`.

- [ ] **Step 3: Tạo 6 file quái Sa Mạc kế thừa `ForestEnemy`**

Theo đúng mẫu cấu trúc `entities/enemies/forest/rabbit.gd` & `armored_beetle.gd`, cấu hình thông số theo Spec §3.1 trong `_init()` (dùng tab indentation, comment tiếng Việt):
- `scarab.gd` (`class_name DesertScarab`): `model_path = "res://assets/models/enemies/desert/scarab/scarab.glb"`, `max_hp = 40`, `damage = 10`, `move_speed = 4.6`, `size_class = SizeClass.SMALL`.
- `scorpion.gd` (`class_name DesertScorpion`): `model_path = "res://assets/models/enemies/desert/scorpion/scorpion.glb"`, `max_hp = 65`, `damage = 14`, `move_speed = 3.8`, `windup_time = 0.55`, `size_class = SizeClass.MEDIUM`.
- `vulture.gd` (`class_name DesertVulture`): `model_path = "res://assets/models/enemies/desert/vulture/vulture.glb"`, `max_hp = 45`, `damage = 12`, `move_speed = 5.0`, `detect_radius = 12.0`, `size_class = SizeClass.SMALL`.
- `sand_lizard.gd` (`class_name DesertSandLizard`): `model_path = "res://assets/models/enemies/desert/sand_lizard/sand_lizard.glb"`, `max_hp = 55`, `damage = 13`, `move_speed = 4.2`, `attack_range = 3.2`, `size_class = SizeClass.MEDIUM`.
- `sandstone_golem.gd` (`class_name DesertSandstoneGolem`): `model_path = "res://assets/models/enemies/desert/sandstone_golem/sandstone_golem.glb"`, `max_hp = 180`, `damage = 24`, `move_speed = 2.6`, `knockback_immune = true`, `interruptible = false`, `size_class = SizeClass.ELITE`.
- `sandstorm_wraith.gd` (`class_name DesertStormWraith`): `model_path = "res://assets/models/enemies/desert/sandstorm_wraith/sandstorm_wraith.glb"`, `max_hp = 150`, `damage = 20`, `move_speed = 3.4`, `knockback_immune = true`, `size_class = SizeClass.ELITE`.

- [ ] **Step 4: Chạy lại `tests/test_desert_enemies.gd` để xác nhận XANH**

```powershell
godot --headless --fixed-fps 60 --path . --script res://tests/test_desert_enemies.gd
```
Kỳ vọng: Exit code `0`, toàn bộ 6 quái Sa Mạc khởi tạo sạch, animation & hurtbox đúng chuẩn.

- [ ] **Step 5: Commit hệ quái Sa Mạc**

```powershell
git add entities/enemies/desert/ tests/test_desert_enemies.gd
git commit -m "feat(enemies): add 6 desert enemy classes inheriting ForestEnemy"
```

---

### Task 5: Đồng bộ `SunMoonTotem` với `DayNightZone` & Kiểm thử `WeaponObstacle` / `RootGate`

**Files:**
- Modify: `components/puzzle/sun_moon_totem.gd`
- Create: `tests/test_desert_puzzles_sync.gd`

**Interfaces:**
- Consumes: `DayNightZone` (`components/day_night_zone.gd`), `WeaponObstacle` (`components/puzzle/weapon_obstacle.gd`), `RootGate` (`components/puzzle/root_gate.gd`), `DayNight` autoload (`autoload/day_night.gd`).
- Produces on `SunMoonTotem`: `func _find_enclosing_zone() -> DayNightZone` — khi trụ nằm bên trong một `DayNightZone`, gọi `zone.toggle()` (và bỏ qua nếu `DayNight.is_switching` đang bận) để đồng bộ biến `zone_night` của vùng; khi đặt ngoài vùng vẫn fallback gọi `DayNight.toggle()` như cũ để tương thích ngược `desert_region.tscn`.

- [ ] **Step 1: Viết test thất bại `tests/test_desert_puzzles_sync.gd` (Review Focus #2 & #4 & #5)**

Tạo `tests/test_desert_puzzles_sync.gd` kiểm chứng 3 cơ chế phối hợp:
1. **Review Focus #2 (`SunMoonTotem` + `DayNightZone`):** Đặt `SunMoonTotem` bên trong 1 `DayNightZone` (có Foxy hoặc player giả định `player_inside = true`):
   - Gọi `totem.on_tail_hit(...)` → cả `DayNight.is_night` lẫn `zone.zone_night` đều phải đổi sang `true`.
   - Cho player rời khỏi `DayNightZone` (`_on_exit`) → `DayNight.is_night` trả về `false`, còn `zone.zone_night` vẫn giữ `true`; khi quay lại vùng → `DayNight.is_night` khôi phục về `true`.
   - Đánh liên tiếp trong lúc `DayNight.is_switching == true` → không gây lệch pha `zone_night != DayNight.is_night`.
2. **Review Focus #4 (`WeaponObstacle` `Kind.BOULDER`):**
   - Kiểm tra chỉ tấn công từ vũ khí `&"Hammer"` mới gọi được `clear_obstacle()`, đánh bởi `&"Sword"` / `&"Fan"` / `&"Gun"` không phá được.
3. **Review Focus #5 (`RootGate` `require_all = true`, `stay_open = true`):**
   - Gán 2 nguồn `src_a` & `src_b` (`is_on`): khi chỉ bật 1 nguồn → `gate.is_open == false`; bật cả 2 → `gate.is_open == true` và không tự đóng lại.

- [ ] **Step 2: Chạy test để xác nhận ĐỎ**

```powershell
godot --headless --fixed-fps 60 --path . --script res://tests/test_desert_puzzles_sync.gd
```
Kỳ vọng: FAIL ở test #1 vì hiện tại `SunMoonTotem` gọi thẳng `DayNight.toggle()` mà không cập nhật `DayNightZone.zone_night`.

- [ ] **Step 3: Sửa `components/puzzle/sun_moon_totem.gd`**

Tìm `DayNightZone` chứa trụ theo cây cha hoặc danh sách nhóm vùng (`get_tree().get_nodes_in_group(...)` / duyệt node cùng vùng dùng `zone.contains(global_position)`). Nếu tìm thấy `zone` có hàm `toggle()`:
- Nếu `DayNight != null and DayNight.get("is_switching") == true`: bỏ qua kích hoạt tránh spam.
- Nếu không: gọi `zone.toggle()`, sau đó đồng bộ góc xoay biểu tượng & phát `activated.emit(bool(zone.get("zone_night")))`.
- Nếu không nằm trong `DayNightZone` nào: giữ nguyên logic `DayNight.toggle()` hiện hữu để không ảnh hưởng các màn khác.

- [ ] **Step 4: Chạy lại `tests/test_desert_puzzles_sync.gd` để xác nhận XANH**

```powershell
godot --headless --fixed-fps 60 --path . --script res://tests/test_desert_puzzles_sync.gd
```
Kỳ vọng: Exit code `0`, toàn bộ 3 nhóm kiểm thử đều PASS.

- [ ] **Step 5: Commit sửa `SunMoonTotem`**

```powershell
git add components/puzzle/sun_moon_totem.gd tests/test_desert_puzzles_sync.gd
git commit -m "fix(puzzle): sync SunMoonTotem activations with enclosing DayNightZone"
```

---

### Task 6: Tái cấu trúc `DesertRegion2Builder` & Sinh lại `levels/desert/desert_region_2.tscn`

**Files:**
- Create: `levels/desert/desert_region_2.gd`
- Modify: `tools/desert_region_2_builder.gd`
- Create: `tools/build_desert_region_2.gd`
- Create: `tools/run_build_desert_region_2.gd`
- Modify: `levels/desert/desert_region_2.tscn`

**Interfaces:**
- Consumes:
  - `scripts/level.gd` (lớp cha của `desert_region_2.gd`)
  - `levels/desert/rail_puzzle/quiz_1.tscn` & `quiz_2.tscn` (nhúng với `embedded_mode = true`)
  - `entities/enemies/desert/*.gd`
  - `entities/objects/desert/*.tscn`, `assets/models/puzzles/desert/desert_{ruin_gate,ruin_pillar,obstacle_block}.glb`
  - `ui/hud/game_hud.tscn` + `ui/hud/hud_host.gd`, `components/{day_night_zone,level_goal}.gd`, `components/puzzle/{weapon_obstacle,root_gate}.gd`
- Produces:
  - `DesertRegion2Builder.build(path := "res://levels/desert/desert_region_2.tscn", overwrite := true) -> Error`

- [ ] **Step 1: Tạo `levels/desert/desert_region_2.gd` và viết `tools/desert_region_2_builder.gd` khớp hoàn toàn Spec §3.2 & 2 ảnh phác thảo**

1. Tạo `levels/desert/desert_region_2.gd` kế thừa `res://scripts/level.gd`: trong `_ready()`, gọi `super._ready()`, tìm `HudHost`, `Quiz1`, `Quiz2`, 2 bia đèn rune và `PyramidChest`; nối tín hiệu `puzzle_solved` để bật phát sáng bia đèn rune tương ứng & hiện thông báo (`"Đã giải Quiz 1 (1/2)..."` hoặc `"Cả 2 Quiz hoàn thành — Cổng Kim Tự Tháp đã mở!"` qua `HudHost.flash_message()`), đồng thời nối `PyramidChest.opened` để hiện `"Nhận kho báu cổ đại Sa Mạc!"`. Gắn script này làm root script cho `desert_region_2.tscn` trong builder.

2. Sắp xếp module code rõ ràng trong `DesertRegion2Builder` (nhớ dùng Tab indentation, tách helper nhỏ, tái sử dụng `RootGate`, `WeaponObstacle`, `DayNightZone`, `HudHost`):
1. **Lưới & Cao độ (`W = 152, D = 88`, `CELL = 2.0 m`, `BASE_LEVEL = -2`, `_y(h) = h * 2.0 + 1.0`):**
   - Tường viền & cồn cát chắn rìa bản đồ (`InvisibleBoundaryWalls` chống rơi).
   - **Bãi xuất phát Tây Nam** (`x: 8..24, z: 54..68, h=2`) + **Ngã tư trung tâm** (`x: 42..64, z: 38..52, h=2`) nối bằng con đường cát rộng `8–12 m` uốn lượn.
   - **Nhánh Tây Bắc → Khu vực Khóa:** Đường nhánh đi lên (`h=2`), Cổng đá cổ (`desert_ruin_gate.glb` + trụ `desert_ruin_pillar.glb`) chặn bằng **Khối đá Búa (`WeaponObstacle` `Kind.BOULDER` bọc `desert_obstacle_block.glb`)** tại `x: 35..38, z: 27..30`. Bên trong là 2 bậc địa hình (tầng cam `h=6`, tầng đỏ `h=8`), đặt 1 `DesertSandstoneGolem` + 1 `PyramidChest` lớn.
   - **Nhánh Đông Nam → Ốc đảo:** Hồ nước `h=0` + bờ cát `h=1` (`x: 72..104, z: 58..78`), xung quanh bố trí cây cọ (`palm_tree_3d.tscn`), thực vật (`agave_plant.tscn`, `desert_grass.tscn`) và 2–3 quái `DesertScorpion` / `DesertScarab`.
   - **Nhánh Đông Bắc → Dốc thang bậc lên Cao nguyên NE (`h = 6`, `y = 13.0 m`):** Đường dốc 4 bậc (`h=2→3→4→5→6`) rộng `>= 4` ô (`8m`), mép cao nguyên phía Nam cắt bậc gãy khúc giống ảnh 3D.
   - **2 Hố Lõm Quiz 1 & Quiz 2 (`h = 5`, `y = 11.0 m`):**
     - Khoét `h = 5` cho **Hố Quiz 1** (`x: 84..95, z: 10..22`, `12×13` ô) và **Hố Quiz 2** (`x: 124..136, z: 42..55`, `13×14` ô).
     - Đặt cầu thang 1 block (`stair_small_left/right`, **xóa ô sàn `h=6` tại đúng vị trí bậc thang để không chồng mesh**) tại cả **4 cạnh Bắc/Nam/Tây/Đông** của mỗi hố, giữ 4 góc vuông chắc chắn.
     - Nhúng `quiz_1.tscn` và `quiz_2.tscn` (`embedded_mode = true`) vào tâm từng hố ở độ cao `_y(5) = 11.0 m`, bọc mỗi hố bởi 1 `DayNightZone` (`Quiz1Zone`, `Quiz2Zone`).
   - **Kim Tự Tháp Bậc Thang hình chữ L (`x: 123..144, z: 6..27`):**
     - **Tầng 1 Vàng Nhạt (`h = 8`):** rộng **4 ô (`8 m`)** dọc cạnh Tây (`x: 123..126, z: 6..27`) & cạnh Nam (`x: 123..144, z: 24..27`), phủ lát viền màu vàng nhạt chuẩn bề mặt đi bộ, đặt 3 quái thường (`DesertScarab`, `DesertVulture`).
     - **Tầng 2 Cam (`h = 10`):** rộng **4 ô (`8 m`)** dọc cạnh Tây (`x: 127..130, z: 6..23`) & cạnh Nam (`x: 127..144, z: 20..23`), phủ lát viền cam đất, đặt 3 quái thường (`DesertScorpion`, `DesertSandLizard`).
     - **Tầng 3 Đỉnh Đỏ (`h = 11`):** rộng `14 × 14` ô (`28m × 28m`, `x: 131..144, z: 6..19`), phủ nền đỏ ruby + trụ lan can (`sandstone_pillar.tscn`) bao các cạnh hở khớp ảnh 3D, đặt **2 Tinh anh (`DesertSandstoneGolem` + `DesertStormWraith`)** + **`LevelGoal` (`start_active = true`)**.
     - **2 Cầu thang Tây (phía Quiz 1) & Nam (phía Quiz 2)** leo từ `h=6 → h=8 → h=10 → h=11` kèm trụ lan can. Chắn ngay chân thang Tây và chân thang Nam bởi **2 cổng `RootGate` (`PyramidGateWest`, `PyramidGateSouth`, `stay_open = true`, `require_all = true`, `sources = [Quiz1, Quiz2]`)** kèm 2 trụ đèn rune báo tiến độ từng Quiz.
2. **Thay 25 khối nâu placeholder bằng Vật thể Sa Mạc đa dạng (thiên Bắc, phía Nam thấp `<= 2.0 m`):**
   - Dùng bảng xoay vòng nhà (`desert_modular_house.tscn`, `ruined_house_a.tscn`, `ruined_house_b.tscn`), lều (`torn_tent_large.tscn`, `torn_tent_small.tscn`), sạp chợ/xe hàng (`desert_market_stall_stocked.tscn`, `desert_market_canopy.tscn`, `desert_cart_supplies.tscn`), cùng cây cọ & xương rồng dọc hai bên con đường chính — chỉ đặt công trình cao phía Bắc (`dz < 0`) và chỉ đặt vại gốm/cọc thấp/cây bụi `<= 2m` ở phía Nam (`dz > 0`).
3. **Ánh sáng & HUD chuẩn mới:**
   - Gán `sun.set("handle_input", false)` (sửa bug cũ `allow_manual_switch`) để phím `Q` không đổi Ngày/Đêm ngoài vùng Quiz.
   - Gắn `res://ui/hud/game_hud.tscn` + `HudHost` theo đúng trình tự `JungleBuilder` (`host.set("hud", game_hud)` trước, rồi `host.set("player", player)` sau khi tạo `Foxy3D`).

- [ ] **Step 2: Tạo `tools/build_desert_region_2.gd` (`@tool EditorScript`) và `tools/run_build_desert_region_2.gd` (`SceneTree`)**

Viết 2 runner gọn: `build_desert_region_2.gd` giống hệt `tools/build_desert_region.gd` để bấm `Ctrl+Shift+X` trong Editor; `run_build_desert_region_2.gd` gọi `DesertRegion2Builder.new().build(OUTPUT, true)` rồi `quit(0)` để chạy headless trong terminal.

- [ ] **Step 3: Chạy headless build dựng mới `levels/desert/desert_region_2.tscn`**

```powershell
godot --headless --fixed-fps 60 --path . --script res://tools/run_build_desert_region_2.gd
```
Kỳ vọng: Exit code `0`, in thông báo dựng xong `res://levels/desert/desert_region_2.tscn`, không có lỗi runtime hay cảnh báo missing resource.

- [ ] **Step 4: Commit code builder và scene mới**

```powershell
git add levels/desert/desert_region_2.gd tools/desert_region_2_builder.gd tools/build_desert_region_2.gd tools/run_build_desert_region_2.gd levels/desert/desert_region_2.tscn
git commit -m "feat(desert): rebuild desert_region_2 with embedded rail quizzes, stepped pyramid, oasis and enemies"
```

---

### Task 7: Kiểm thử Tích hợp Toàn màn `desert_region_2_autotest.gd` & Xác minh Hồi quy

**Files:**
- Create: `tests/desert_region_2_autotest.gd`

**Interfaces:**
- Consumes: `levels/desert/desert_region_2.tscn`, `GameHud`, `HudHost`, `DayNightZone`, `RootGate`, `WeaponObstacle`, `RailPuzzleController`, `ForestEnemy` subclasses.
- Verifies all 5 Review Focus requirements on the baked scene.

- [ ] **Step 1: Viết bộ kiểm thử tích hợp `tests/desert_region_2_autotest.gd` (TDD verify-all)**

Nạp `res://levels/desert/desert_region_2.tscn`, chờ 10 `physics_frame` rồi xác minh tuần tự mọi yêu cầu:
1. **Cấu trúc cốt lõi & HUD:** Có `Foxy3D` tại bãi SW, `GameHud` + `HudHost` đã bind player (không còn `ForestHud`), `Sun.get("handle_input") == false`, toàn bộ placeholder `BoxMesh` nâu cũ = `0`, có quái thường & tinh anh thuộc nhóm `"enemies"` và không thuộc `"tail_hittable"`.
2. **Camera Visibility (`CLAUDE.md`):** Kiểm tra mọi prop trang trí đặt phía Nam tim đường/hố có chiều cao bounding `<= 2.05 m`.
3. **Khu vực Khóa Tây Bắc (Review Focus #4):** Tìm `WeaponObstacle` (`Kind.BOULDER`) ở cổng Tây Bắc → xác nhận đang khóa va chạm; mô phỏng đòn `Sword` không phá được; mô phỏng đòn `Hammer` phá sạch và xác nhận `DesertSandstoneGolem` + `PyramidChest` tồn tại bên trong.
4. **Hố Quiz 1 & Quiz 2 + `DayNightZone` (Review Focus #2 & #3):**
   - Kiểm tra cả 2 node Quiz nằm tại `h = 5` (`global_position.y ≈ 11.0 m`), `embedded_mode == true`, và có đủ 4 cụm ô `stair_small_*` ở 4 mặt xung quanh mỗi hố trên `GridMap`.
   - Kiểm tra kích hoạt `SunMoonTotem` bên trong `Quiz1Zone` làm `zone_night` đổi đồng bộ với `DayNight.is_night`; khi mô phỏng rời `Quiz1Zone` thì `DayNight` về Ban ngày; quay lại vùng thì khôi phục đúng trạng thái đêm.
5. **Mở khóa Kim Tự Tháp 2 Quiz (Review Focus #5):**
   - Giải riêng **chỉ Quiz 1** (`Quiz1` chạm Đích → `is_on == true`): xác nhận `PyramidGateWest.is_open == false` & `PyramidGateSouth.is_open == false`.
   - Giải tiếp **Quiz 2** (`Quiz2` chạm Đích → `is_on == true`): chờ các frame kiểm tra của `RootGate` → xác nhận **cả 2 cổng `PyramidGateWest` & `PyramidGateSouth` chuyển sang `is_open == true`**.
   - Xác nhận cấu trúc cao độ L-Kim Tự Tháp (`h=8` vàng nhạt 4 ô, `h=10` cam 4 ô, `h=11` đỉnh đỏ) + 2 Elite (`DesertSandstoneGolem`, `DesertStormWraith`) + `LevelGoal` trên Đỉnh Đỏ.

- [ ] **Step 2: Chạy kiểm thử toàn màn & chạy lại toàn bộ bộ test mới để khẳng định không hồi quy**

```powershell
godot --headless --fixed-fps 60 --path . --script res://tests/desert_region_2_autotest.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_rail_quiz_logic.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_rail_quiz_scenes.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_desert_enemies.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_desert_puzzles_sync.gd
```
Kỳ vọng: Cả 5 file test thoát với mã `0`, không `ERROR` hoặc `SCRIPT ERROR`.

- [ ] **Step 3: Mở scene kiểm tra trực quan trong Godot (khuyến nghị kiểm tra nhanh bằng editor/F6) và commit autotest**

```powershell
git add tests/desert_region_2_autotest.gd
git commit -m "test(desert): add end-to-end integration autotest for desert_region_2 and embedded quizzes"
```

---

## Execution Handoff

Plan complete and saved to `docs/superpowers/plans/2026-11-13-desert-region-2-and-rail-quizzes.md`. Two execution options:

1. **Subagent-Driven (recommended)** - I dispatch fresh subagent per task, review between tasks, fast iteration. (Phù hợp nhất vì Giai đoạn 1 cần kiểm soát kỹ chất lượng từng chặng trước cổng duyệt người dùng và Giai đoạn 2 tách gọn giữa quái Sa Mạc với builder map lớn.)
2. **Inline Execution (Native)** - Execute tasks in this session using executing-plans, batch execution with checkpoints.

Which approach?
