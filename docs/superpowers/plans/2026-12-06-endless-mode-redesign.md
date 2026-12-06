# Endless Mode Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Đại tu toàn bộ giao diện (Shop neo đáy kiểu TFT, Chọn Lõi/Echo khung thiên nhiên lồng ghép, HUD La Hoàn + Echo `[Q]`, Hồi sinh, Tổng kết), hệ thống 20 Trang bị gắn Tag cho 4 Vũ khí, hệ thống 6 Echo (`1 Chính [Q] + 2 Dự Bị [Bị động]`), và kinh tế Chiến Tranh Tiền Tệ + áp lực Cường Hóa Quái theo thời gian cho Chế độ Vô Tận.

**Architecture:** Mở rộng tầng dữ liệu thuần (`EndlessRules`, `EndlessCatalog`, `EndlessItemDef`, `EndlessAugmentDef`, `EndlessEchoDef`) và `EndlessRunManager` (`SAVE_VERSION = 2`) làm nguồn sự thật duy nhất; `EndlessCombatModifier` + `EndlessEchoSquad` điều phối proc Tag, `[Q]` Echo Chính và tối đa 2 Echo Dự Bị; `EndlessWaveDirector` & `EndlessBossBridge` quản lý `overtime_tier` kiểu La Hoàn; bộ UI Godot mới (`ui/endless/*`, `assets/ui/endless/frames/*.png`) dựng trên `CanvasLayer` riêng giữ nguyên `GameHud` và chế độ Cốt truyện.

**Tech Stack:** Godot 4.7, GDScript, GL Compatibility, Jolt Physics, `godot --headless --script` autotests, 2D painterly PNG frames (`512×768` RGBA) + vector `_draw()` icons.

**Spec:** `docs/superpowers/specs/2026-12-06-endless-mode-redesign-design.md`

## Global Constraints
- Godot `4.7`, GDScript, Renderer **GL Compatibility**, Physics **Jolt**; các script core/logic (`endless_rules.gd`, `endless_catalog.gd`, `endless_combat_modifier.gd`, `endless_run_manager.gd`) không phụ thuộc `class_name` toàn cục khi preload trong CLI `--headless --script`.
- **Không sửa `ui/hud/game_hud.gd` hay `ui/hud/game_hud.tscn`** (tuân thủ ADR 0005); `EndlessHudOverlay` đặt trên `CanvasLayer` riêng và né `DayNightIndicator`.
- **`ui/title/endless_entry_overlay.gd` phải giữ nguyên tính thụ động** (ADR 0006, nằm trong `COMPONENT_REGISTRY` của `tests/ui_acceptance_autotest.gd`: không `@tool`, `connect(`, `load(`, `preload(`, `add_child`, `_draw`, `disabled =`, `get_tree`, `SaveManager`, `GameManager`, `_input`, `_unhandled_input`, `process_mode`, `mouse_mode`, `paused`).
- **Không làm hỏng Cốt truyện**: Mọi hook trên `foxy_3d.gd`, `hurt_area_3d.gd`, `player_health.gd`, boss scripts phải no-op khi `EndlessRunManager.is_active == false`.
- **Phím `Q`** dành riêng cho Kĩ năng Chủ động của Echo Chính khi `EndlessRunManager.is_active == true`; bộ chiêu gốc của vũ khí (`Đánh thường`, `Dash Attack`, `Hold`, `Skill E`, `Ultimate R`) hoạt động nguyên vẹn như Cốt truyện.
- **Số liệu cân bằng chuẩn**: Vàng khởi đầu `8G`, quái rơi `0G`, lương thường `min(5 + int((Stage - 1)/2), 9)`, Boss `10 + Stage * 2`, lãi `1G/10G` (trần `50G` / `100G`), Chuỗi thắng `+0/+1/+2/+3G` (đứt về `0` nếu `overtime_tier >= 1`), EXP Shop `[4, 8, 16, 28, 44]`, tỉ lệ roll `50% Trang bị / 30% Chỉ số / 20% Thiên Phú`, Cục máu `10%` (trận) / `25%` (Boss), `par_time` (`45s / 45s / 55s / 55s / 90s`), bước `overtime` `15s` (`+25%` ST, tốc chạy & recover/cd chia `min(1 + 0.12*tier, 1.60)`, **giữ nguyên windup**), Hồi sinh `5 -> 20 -> 40 -> 80...` và hồi `50% Max HP`.
- **Tiến trình Giai đoạn**: GĐ 1–3 chọn Vũ khí + Lõi (`16` Lõi); GĐ 4 chọn Vũ khí cuối + Echo #1 (vào `main_echo`); GĐ 5–6 chọn Echo #2/#3 (vào `sub_echoes`); GĐ 7+ vào thẳng `SHOP`.
- Toàn bộ UI phải vừa khít không tràn/chồng lấn ở cả `1152×648` và `1920×1080`, tiếng Việt đủ dấu.

## Review Focus
- `from_save_dict()` nhận bản lưu cũ `version == 1` hoặc dữ liệu thiếu khóa (`echo_slots`, `shop_locked`) phải từ chối an toàn (`return false`) không crash runtime.
- Bấm **Đổi Lại (`1/1`)** nhiều lần ở **GĐ 6** (khi đã sở hữu 2/6 Echo và hiện 3/6 trên màn hình) không bao giờ trả về mảng thiếu, rỗng, hoặc trùng 2 thẻ còn lại.
- Mở **Soi Sân Đấu (`Peek`)** hoặc **Đóng (`B`)** rồi quay lại hoặc chuyển cảnh sang Phòng Boss / về Đấu trường không làm kẹt `get_tree().paused = true` hay `Input.mouse_mode`.
- Khi mở hộp **Hồi sinh** giữa trận, `overtime` timer trên `EndlessWaveDirector` / `EndlessBossBridge` phải tạm dừng (`not get_tree().paused`), và khi chọn hồi sinh từ `0 HP`, Foxy hồi đúng `50% Max HP` và không mất `overtime_tier` hiện tại.
- Lắp trang bị chuyên biệt theo Tag (ví dụ `sword_tassel` lên `Gun` hoặc `echo_item`) chỉ cộng `base_stats`, tuyệt đối không kích hoạt nội tại Tag lệch vũ khí; đồng thời `whetstone` và `lightning_gauntlet` trên `echo_item` vẫn kích hoạt đầy đủ qua chiêu `[Q]`.

---

### Task 1: Khôi Phục Autoload, Luật Thuần & Toàn Bộ Dữ Liệu (`20 Items / 16 Augments / 6 Echoes`)

**Files:**
- Modify: `project.godot`
- Modify: `data/endless/endless_item_def.gd`, `data/endless/endless_augment_def.gd`, `data/endless/endless_catalog.gd`, `data/endless/endless_rules.gd`
- Create: `data/endless/endless_echo_def.gd`
- Create: 6 files `data/endless/echoes/{echo_sword,echo_fan,echo_gun,echo_hammer,echo_guardian,echo_striker}.tres`
- Modify: 12 existing `data/endless/items/*.tres` (add `tags = ["universal"]`)
- Create: 8 new `data/endless/items/{sword_tassel,gun_powder_pouch,fan_gale_charm,hammer_heavy_core,sword_echo_crest,fan_cyclone_jade,gun_ricochet_scope,hammer_seismic_anvil}.tres`
- Modify/Create/Remove: `data/endless/augments/*.tres` (16 augments with `pool = 0` and `biome_frame`, including new `root_aegis.tres`; remove old `echo_*`, `ultimate_boost`, `infinite_vault`)
- Test: `tests/endless_core_logic_autotest.gd`

**Interfaces:**
- Produces:
  - `Catalog.echoes() -> Dictionary`, `Catalog.echo(id: String) -> Resource`, `Catalog.echo_ids() -> Array[String]`
  - `Catalog.item_ids_for_weapons(rarity: int, unlocked: Array) -> Array[String]`
  - `Rules.round_reward(stage: int) -> int`, `Rules.boss_reward(stage: int) -> int`, `Rules.streak_bonus(streak: int) -> int`
  - `Rules.par_time_for(round_no: int) -> float`, `Rules.compute_overtime_tier(elapsed: float, par_time: float) -> int`, `Rules.overtime_dmg_mult(tier: int) -> float`, `Rules.overtime_speed_mult(tier: int) -> float`
  - `Rules.draw_stage_augments(owned: Array, rng: RandomNumberGenerator, count: int = 3, exclude: Array = [], reroll_avoid: String = "") -> Array[String]`
  - `Rules.draw_stage_echoes(owned: Array, rng: RandomNumberGenerator, count: int = 3, exclude: Array = [], reroll_avoid: String = "") -> Array[String]`
  - `Rules.revive_cost(n: int, has_insurance: bool = false) -> int`

- [ ] **Step 1:** Khôi phục `EndlessRunManager="*res://autoload/endless_run_manager.gd"` trong `project.godot` dưới `DialogueManager` và chạy `godot --headless --import` để cập nhật cache lớp.
- [ ] **Step 2 (RED):** Cập nhật `t_data`, `t_interest`, `t_shop_odds`, `t_revive_cost`, `t_augment_draw` trong `tests/endless_core_logic_autotest.gd` theo các thông số & interface mới (20 items + Tag filter, 16 augments + `biome_frame`, 6 echoes, kinh tế mới, overtime math, `draw_stage_echoes` GĐ 4–6 không kẹt khi Reroll ở GĐ 6). Chạy test và xác nhận FAIL.
- [ ] **Step 3 (GREEN):** Tạo `endless_echo_def.gd`, sửa `endless_item_def.gd` (`tags`), `endless_augment_def.gd` (`biome_frame`), tạo/cập nhật `.tres` items/augments/echoes, cập nhật `endless_catalog.gd` & `endless_rules.gd`.
- [ ] **Step 4:** Chạy `godot --headless --fixed-fps 60 --path . --script res://tests/endless_core_logic_autotest.gd` kiểm tra phần `[1]..[6]` PASS (các phần `[7]+` thuộc Task 2).
- [ ] **Step 5:** Commit dữ liệu & luật thuần.

---

### Task 2: Đại Tu `EndlessRunManager` (`SELECT_ECHO`, Khóa Từng Ô Shop, Chuỗi Thắng, `SAVE_VERSION = 2`) & `EndlessEntryOverlay`

**Files:**
- Modify: `autoload/endless_run_manager.gd`
- Modify: `ui/title/endless_entry_overlay.gd`, `ui/title/endless_entry_overlay.tscn`, `ui/title/title_screen.gd`
- Test: `tests/endless_core_logic_autotest.gd`

**Interfaces:**
- Consumes: Task 1 `Rules` & `Catalog`.
- Produces:
  - `EndlessRunManager.RunState`: `INACTIVE, SELECT_WEAPON, SELECT_AUGMENT, SELECT_ECHO, SHOP, BOSS_COMBAT, COMBAT_WAVE, REVIVE_PROMPT, RUN_SUMMARY`
  - `EndlessRunManager.win_streak: int`, `best_win_streak: int`
  - `EndlessRunManager.unlocked_echoes: Array[String]`, `main_echo: String`, `sub_echoes: Array[String]`, `echo_item: Variant`, `echo_choices: Array[String]`, `echo_rerolls_used: Array[bool]`
  - `EndlessRunManager.toggle_offer_lock(index: int) -> bool`, `reroll_echo_choice(index: int) -> bool`, `choose_echo(index: int) -> bool`, `set_main_echo(echo_id: String) -> bool`, `equip_echo_from_bench(bench_index: int) -> bool`, `unequip_echo() -> bool`, `count_owned_copies(item_id: String) -> int`, `swap_or_move_item(src: Dictionary, dst: Dictionary) -> bool`
  - `EndlessRunManager.complete_round(overtime_tier: int = 0) -> Dictionary`, `complete_boss(overtime_tier: int = 0) -> Dictionary`

- [ ] **Step 1 (RED):** Cập nhật `t_run_flow`, `t_shop_ops`, `t_save_reload`, `t_title_entry` trong `tests/endless_core_logic_autotest.gd` cho lịch trình GĐ 1–3 Lõi / GĐ 4–6 Echo / GĐ 7+ thẳng Shop, Shop sẵn có ở `1-1` (`gold == 8`), `toggle_offer_lock(i)` từng ô, `win_streak` tăng/reset theo `overtime_tier`, hoán đổi `main_echo` giữ `echo_item`, hồi sinh `5 -> 20 -> 40 -> 80` hồi `50%`, `SAVE_VERSION = 2` từ chối bản lưu cũ `version = 1`, và `best_win_streak` trên `EndlessEntryOverlay`. Chạy test xác nhận FAIL.
- [ ] **Step 2 (GREEN):** Viết lại các phần tương ứng trong `autoload/endless_run_manager.gd`, cập nhật `endless_entry_overlay.tscn` (phong cách đá/gỗ viền vàng kim + `%RecordStreak`), `endless_entry_overlay.gd` (giữ thụ động ADR 0006), và `title_screen.gd`.
- [ ] **Step 3:** Chạy `endless_core_logic_autotest.gd`, `ui_acceptance_autotest.gd`, `menu_scenes_autotest.gd`, `title_menu_autotest.gd` → tất cả PASS 100%.
- [ ] **Step 4:** Commit Task 2.

---

### Task 3: Combat Cho 20 Trang Bị Tag, 16 Lõi & 6 Echo (`1 Chính [Q] + 2 Dự Bị`)

**Files:**
- Modify: `entities/player_3d/endless_combat_modifier.gd`
- Modify: `entities/endless/endless_echo.gd`, `entities/endless/endless_echo_squad.gd`
- Modify: `entities/endless/endless_ui_flow.gd`, `entities/endless/endless_vfx_helper.gd`
- Modify: `entities/player_3d/foxy_3d.gd` (chỉ nếu cần hook nảy đạn Súng / combo finisher / Q fallback an toàn)
- Test: `tests/endless_combat_modifier_autotest.gd`, `tests/endless_echo_autotest.gd`

**Interfaces:**
- Consumes: Task 2 `EndlessRunManager` (`main_echo`, `sub_echoes`, `echo_item`, `RunState`).
- Produces:
  - `EndlessCombatModifier._in_combat()` dùng `run.RunState.COMBAT_WAVE` & `BOSS_COMBAT`
  - `EndlessCombatModifier.trigger_main_echo_active() -> bool`, `get_echo_hud_state() -> Dictionary`
  - `EndlessEchoSquad.trigger_active_skill() -> bool`, `get_hud_state() -> Dictionary`

- [ ] **Step 1 (RED):** Cập nhật `tests/endless_combat_modifier_autotest.gd` & `tests/endless_echo_autotest.gd` kiểm tra quy tắc Tag lệch/khớp vũ khí, đủ 8 trang bị mới (`1★/3★`), `root_aegis`, 1 mô hình 3D duy nhất cho `main_echo`, `[Q]` active skills của cả 6 Echo, `echo_item` kích hoạt qua `[Q]` (bao gồm `whetstone` & `lightning_gauntlet` + giảm CD theo `ATK Spd%`), `sub_echoes` kích hoạt Passive + chỉ số phụ khi không nằm ở Chính, hoán đổi Chính↔Dự Bị, và hồi sinh `50% Max HP`. Chạy xác nhận FAIL.
- [ ] **Step 2 (GREEN):** Triển khai trong `endless_combat_modifier.gd`, `endless_echo.gd`, `endless_echo_squad.gd`, `endless_ui_flow.gd`, `endless_vfx_helper.gd`.
- [ ] **Step 3:** Chạy `endless_combat_modifier_autotest.gd`, `endless_echo_autotest.gd`, `foxy_3d_autotest.gd` → 100% PASS.
- [ ] **Step 4:** Commit Task 3.

---

### Task 4: Đồng Hồ Cường Hóa Quái La Hoàn (Trận Thường & 3 Boss), Cắt Vàng Quái & Cục Máu `10% / 25%`

**Files:**
- Modify: `entities/endless/endless_wave_director.gd`
- Modify: `entities/endless/endless_boss_bridge.gd`
- Modify: `levels/endless/endless_arena.gd`
- Test: `tests/endless_wave_director_autotest.gd`

**Interfaces:**
- Consumes: `Rules.par_time_for`, `Rules.compute_overtime_tier`, `Rules.overtime_dmg_mult`, `Rules.overtime_speed_mult`, `EndlessRunManager.complete_round(overtime_tier)`, `complete_boss(overtime_tier)`.
- Produces:
  - `EndlessWaveDirector.get_combat_timer_info() -> Dictionary` (`{elapsed, par_time, overtime_tier, next_step_in, active}`)
  - `EndlessBossBridge.get_combat_timer_info() -> Dictionary`

- [ ] **Step 1 (RED):** Cập nhật `tests/endless_wave_director_autotest.gd` kiểm tra `gold_awarded == 0`, `popups_spawned == 0`, Cục máu `10%` / `25%`, `par_time` & `overtime_tier` tăng damage + move_speed + giảm recover/cooldown (giữ nguyên `windup_time`), áp dụng cho cả quái sống/mới spawn và cả 3 Boss (giữ Supernova `85%`, tạm dừng timer khi `get_tree().paused`), cập nhật `win_streak` đúng khi `complete_round(overtime_tier)`. Chạy xác nhận FAIL.
- [ ] **Step 2 (GREEN):** Triển khai trên `endless_wave_director.gd`, `endless_boss_bridge.gd`, `endless_arena.gd`.
- [ ] **Step 3:** Chạy `endless_wave_director_autotest.gd` → 100% PASS.
- [ ] **Step 4:** Commit Task 4.

---

### Task 5: Bộ 5 Texture Khung Viền Thiên Nhiên (`assets/ui/endless/frames/*.png`) & `ui/endless/endless_ui_theme.gd`

**Files:**
- Create: `assets/ui/endless/frames/{frame_forest_swamp,frame_desert,frame_lava,frame_moon_spirit,frame_forest_sword}.png`
- Create: `ui/endless/endless_ui_theme.gd`

- [ ] **Step 1:** Dùng `image-generator` sinh 5 khung thẻ dọc theo phong cách ảnh mẫu (`media_1796530335160_54685b63.jpg`), dùng script Python PIL trong thư mục scratch để tách nền ngoài trong suốt sạch sẽ và chuẩn hóa về `512×768` RGBA.
- [ ] **Step 2:** Kiểm tra từng ảnh bằng `read_file` và chạy `godot --headless --import`.
- [ ] **Step 3:** Viết `ui/endless/endless_ui_theme.gd` (bộ Font tiếng Việt, `StyleBoxFlat` theo phẩm chất/trạng thái, `EndlessIconCanvas` vẽ vector toàn bộ 20 Trang bị, 7 Thẻ Chỉ số, 4 Vũ khí, 6 Echo, 16 Lõi, khóa, xu vàng, lửa chuỗi, xúc xắc, mắt soi sân).
- [ ] **Step 4:** Commit Task 5.

---

### Task 6: Làm Lại Màn Hình Chọn Lõi / Echo, Chọn Vũ Khí, Hồi Sinh & Tổng Kết Run

**Files:**
- Modify: `ui/endless/endless_modal_base.gd` (thêm `peek_mode` `👁 Soi Sân Đấu`)
- Modify: `ui/endless/endless_augment_select.gd/.tscn` (xử lý cả `SELECT_AUGMENT` GĐ 1–3 & `SELECT_ECHO` GĐ 4–6, 3 khung viền thiên nhiên, nút `🎲 ĐỔI LẠI 1/1` chân thẻ, nút Soi sân)
- Modify: `ui/endless/endless_weapon_select.gd/.tscn` (4 khung vùng đất vừa `1152×648`)
- Modify: `ui/endless/endless_revive_modal.gd/.tscn` (bậc giá `5→20→40→80`, hồi `50% HP`)
- Modify: `ui/endless/endless_summary_screen.gd/.tscn` (bảng tổng kết trực quan 12 đồ, 1 Echo Chính + 2 Dự Bị, 3 Lõi, Kỷ lục & Chuỗi thắng)

- [ ] **Step 1 (RED):** Viết kiểm tra layout + tương tác các modal mới (peek mode không kẹt `paused`, `SELECT_AUGMENT` dùng đúng `biome_frame`, `SELECT_ECHO` dùng `frame_moon_spirit` và hiển thị `[Q] Chủ động` + `[Dự bị] Bị động`, `EndlessWeaponSelect` 4 thẻ vừa `1152×648`) trong `tests/endless_phase1_e2e_autotest.gd` / `endless_phase2_e2e_autotest.gd`.
- [ ] **Step 2 (GREEN):** Triển khai `endless_modal_base.gd`, `endless_augment_select`, `endless_weapon_select`, `endless_revive_modal`, `endless_summary_screen`.
- [ ] **Step 3:** Chạy kiểm tra không tràn khung ở `1152×648` và `1920×1080`, commit Task 6.

---

### Task 7: Làm Lại `EndlessShopOverlay` (Neo Đáy TFT + Khóa Từng Ô + Kéo Thả) & Tạo Mới `EndlessHudOverlay`

**Files:**
- Modify: `ui/endless/endless_shop_overlay.gd/.tscn`
- Create: `ui/endless/endless_hud_overlay.gd/.tscn`
- Modify: `entities/endless/endless_ui_flow.gd`, `levels/endless/endless_arena.gd`, `entities/endless/endless_boss_bridge.gd`

- [ ] **Step 1 (RED):** Cập nhật kiểm tra `EndlessShopOverlay` mới (Dock neo đáy 5 thẻ + `Lock_0..4` khóa riêng từng ô + sáng viền gộp sao + `MainEchoCard` / `EchoItemSlot` / `SubEcho_0..1` hoán đổi Chính↔Dự Bị + 4 Vũ khí × 3 ô + Kho 10 ô + kéo thả + vừa khít `1152×648` và `1920×1080`) và `EndlessHudOverlay` (Đồng hồ La Hoàn đỉnh giữa, Vàng/Chuỗi phải trên không đè `DayNightIndicator`, Cụm `[Q]` Echo Chính + 2 Echo Phụ phải dưới) vào `tests/endless_phase2_e2e_autotest.gd`.
- [ ] **Step 2 (GREEN):** Triển khai `endless_shop_overlay.gd/.tscn`, `endless_hud_overlay.gd/.tscn`, nối qua `endless_ui_flow.gd`, `endless_arena.gd` (xử lý `RS_SELECT_ECHO` & phím `B`/`Tab`), `endless_boss_bridge.gd`.
- [ ] **Step 3:** Chạy `endless_phase2_e2e_autotest.gd` kiểm chứng layout & tương tác → PASS, commit Task 7.

---

### Task 8: Kiểm Chứng Thị Giác Bằng Ảnh Chụp Thật, Toàn Bộ Autotest Suite & Rà Soát Code Toàn Nhánh

- [ ] **Step 1:** Cập nhật hoàn chỉnh `tests/endless_phase1_e2e_autotest.gd` & `tests/endless_phase2_e2e_autotest.gd` và chạy xanh cả 2 suite E2E.
- [ ] **Step 2:** Viết script chụp ảnh renderer tại thư mục scratch, chụp ảnh PNG thật của cả 7 màn hình (`EndlessEntryOverlay`, `EndlessWeaponSelect`, `EndlessAugmentSelect` Lõi, `EndlessAugmentSelect` Echo, `EndlessShopOverlay` ở `1152×648` & `1920×1080`, `EndlessHudOverlay` lúc thường & Overtime, `EndlessReviveModal`, `EndlessSummaryScreen`). Dùng `read_file` soi kỹ từng ảnh và tinh chỉnh UI nếu phát hiện bất kỳ lỗi chữ/căn lề/màu sắc nào (sau đó commit phần tinh chỉnh).
- [ ] **Step 3:** Chạy toàn bộ 12 autotest suite của dự án và xác nhận `0 FAIL`.
- [ ] **Step 4:** Chạy subagent `research` kiểm tra code review toàn bộ diff từ `0c87989..HEAD` đối chiếu với Spec; sửa mọi vấn đề `Critical/Important` nếu có rồi chạy lại toàn bộ suite.
- [ ] **Step 5:** Xác nhận `git status` sạch, báo cáo kết quả và kết thúc bằng `<!-- GOAL_COMPLETE -->`.
