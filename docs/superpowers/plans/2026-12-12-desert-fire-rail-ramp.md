# Sa mạc – Thổi lửa + Ray đẩy bóng, khó dần – Kế hoạch thực hiện

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Thay gương / máng nước / cát / đẩy khối đá ở map Sa mạc bằng chuỗi đài lửa + bàn ray khó dần, có bài dạy lần đầu, lời thoại Destina và model Destina.

**Architecture:** Bàn ray đọc bố cục từ Resource `RailLayout` (dựng lúc chạy, không bake). Đài lửa dùng `WindFlameBrazier.jet_mode`. Bài dạy là component `MechanicLesson` đặt trong builder, lưu "đã học" vào SaveManager. Lời thoại trong `data/dialogue/desert.json`; Destina là `DestinaModel` như `SylphModel`.

**Tech Stack:** Godot 4.7, GDScript, builder `tools/desert_v3_*.gd` (ghi đè `desert.tscn`).

**Spec:** `docs/superpowers/specs/2026-12-11-desert-fire-rail-ramp-design.md`

## Global Constraints
- Tối đa 6 thao tác / câu đố; mỗi cổng 1 điều kiện; không trạng thái kẹt; mọi bàn ray có bệ đặt lại.
- Câu dạy ≤ 60 ký tự, chỉ hiện ở lần gặp đầu tiên của mỗi cơ chế (`fire`, `rail`, `rail_switch`), tắt sau cú đúng đầu tiên.
- Cứu kẹt: đứng trong câu đố 90 s không tiến triển → 1 câu nhắc, 1 lần mỗi câu đố.
- `WindFlameBrazier` dùng chung với map Núi: không đổi giá trị mặc định.
- Không đổi địa hình; giữ 2 chỉnh tay của nhóm trong `desert.tscn` (bóng mặt trời 35 m / 2 tầng, transform `Bridge_SongBac_Upper`) và việc gỡ lối tắt Sông Bắc (`fix_map(2)`).

## Review Focus
1. Foxy bị lửa / quả cầu / trụ chắn ở đúng ô phải đứng để đẩy → test đi bộ thật tới chỗ đứng, đẩy được.
2. Chết / về checkpoint giữa câu đố → bàn ray vẫn đặt lại được, đài lửa đã cháy vẫn cháy.
3. Vào lại màn sau khi đã giải → cổng / cầu mở sẵn, quả cầu nằm ở đích, không lia camera lại.
4. Bỏ qua câu phụ → bài dạy hiện ở câu chính kế tiếp (Ray 3 trước Ray 2, Ray 4 khi chưa gặp trụ xoay).
5. Đẩy quả cầu nguội trước khi đài lửa hố Nam cháy → rung từ chối + nhắc, không kẹt.

---

### Task 1: `RailLayout` + bàn ray đọc dữ liệu + quả cầu nguội
**Files:** Create `levels/desert/rail_puzzle/rail_layout.gd`, `data/puzzles/rail/{con_cat,basin,cave,pyramid_north,pyramid_south}.tres`; Modify `puzzle_rail_manager.gd`, `rail_puzzle_demo.gd`, `puzzle_ball.gd`; Test `tests/rail_layout_autotest.gd`.
**Interfaces (Produces):** `RailLayout` {`grid_size: Vector2i`, `start_cell`, `goal_cell`, `stations: Array[Vector2i]`, `totem_cell: Vector2i` (−1,−1 = không có trụ), `reset_cell: Vector2i`, `fixed_chains / orange_chains / purple_chains: Array[PackedVector2Array]`, `start_orange: bool`}; `PuzzleRailManager.layout`; `RailPuzzleController.layout`, `.cold_start`; `PuzzleBall.cold`, `.is_on`, `ignite()`, signal `ignited`.
- [ ] Test: mỗi `.tres` giải được đúng 2 / 3 / 3 / 4 / 5 thao tác (BFS trên `compute_roll_path` + đổi mode), 0 trạng thái kẹt; bàn không trụ thì không có node `RailSwitch`; bệ đặt lại ở `reset_cell`; cầu nguội đẩy thì rung + `is_rolling` false; `ignite()` → đẩy lăn được; `reset_to_start()` giữ trạng thái cháy.
- [ ] Code; chạy test PASS; 3 bàn cũ (`quiz_1/2/3.tscn`, `test_rail_quiz_logic.gd`) vẫn đạt.

### Task 2: `MechanicLesson`
**Files:** Create `components/puzzle/mechanic_lesson.gd`; Modify `autoload/game_manager.gd` (`clear_section("lessons")`); Test `tests/mechanic_lesson_autotest.gd`.
**Interfaces:** exports `lesson_key: StringName` (trống = chỉ cứu kẹt), `radius`, `watch: Array[NodePath]` (NodePath có `:prop`), `puzzle: NodePath` (`is_on`), `lesson_line`, `rescue_line`, `rescue_after := 90.0`; gốc node = chỗ đứng, −Z = hướng vung; `static learned(key) -> bool`; signals `lesson_shown(key)`, `lesson_done(key)`, `rescue_shown`.
- [ ] Test: 2 bài cùng khóa → chỉ bài gặp trước hiện; mũi tên tắt khi giá trị `watch[0]` đổi; khóa lưu SaveManager; cứu kẹt hiện sau 90 s đứng yên, không hiện lại, reset khi có tiến triển; không hiện khi `puzzle.is_on`.

### Task 3: Model Destina
**Files:** Create `entities/npc/spirits/destina_model.gd`, `assets/ui/portraits/destina.png`; Modify `components/dialogue/spirit_presence.gd` (đọc `head_height` của model), `data/dialogue/speakers.json`.
- [ ] Ảnh chụp `SpiritPresence` với Destina ở strength 0,2 / 1.

### Task 4: Builder + dựng lại map
**Files:** Modify `tools/desert_v3_gameplay.gd`, `tools/desert_v3_wayfinding.gd`, `tools/desert_v3_builder.gd`, `components/puzzle/pyramid_quiz_guide.gd`, `levels/desert/desert_v3_pyramid_gate_controller.gd`; output `levels/desert/desert.tscn`, `desert_decor.scn`.
Vị trí / thông số: đúng bảng "Thay thế từng vị trí" và "Chi tiết" trong spec (bỏ Lửa 3 – nhóm đã gỡ lối tắt). Hố Bắc / Nam giữ tên node `Quiz1` / `Quiz2`. HUD "Ổ khóa thứ nhất / thứ hai".
- [ ] Dựng có renderer; so node với bản trước: chỉ khác ở các cụm câu đố.

### Task 5: Lời thoại Sa mạc
**Files:** Create `data/dialogue/desert.json`; Test `tests/dialogue_autotest.gd` (thêm phần desert) hoặc test riêng.
Giọng Destina theo tài liệu cốt truyện (ta / ngươi / "người bảo vệ nhỏ", chậm, hình ảnh nắng và bóng); bỏ mọi câu về gương, máng nước, cát, đẩy khối.

### Task 6: Test tuyến chính + dọn test cũ + CLAUDE.md
**Files:** Rewrite `tests/desert_progression_autotest.gd`; sửa phần test đã gỡ trong `test_desert_area3_puzzles.gd`, `test_desert_region_v3.gd`, `test_desert_v3_layout_and_terrain.gd`, `desert_region_autotest.gd`; chạy `flame_jet_autotest`, `mountain_caves_autotest`; cập nhật mục "Map Sa mạc" trong CLAUDE.md.
