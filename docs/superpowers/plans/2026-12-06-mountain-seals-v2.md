# Map Núi – 3 Ấn Ký bản 2 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Dời Ấn 1 xuống Bãi Khai Đá Đông (mở cổng lên Mỏ 1), Ấn 2 sang chỗ Ấn 1 cũ (trụ bazan), bỏ cửa Mỏ Dung Nham / Đài Phong Ấn / rồng bóng tối, phong ấn ngay trên Cổng Đại Lò Rèn (vách đá 3 đĩa như Sa mạc), trang trí xưởng rèn đổ nát quanh Ấn 3, lò lửa Quạt phụt lửa hình quạt theo hướng nhìn + câu đố Lõi Nhiệt Đỉnh mới có trụ đá chắn lửa, sửa nhánh Tây Mỏ Dung Nham bị chặn.

**Architecture:** Lửa phụt là chế độ bật thêm (`jet_mode`) của `WindFlameBrazier` (Sa mạc giữ cách nối cũ). Phong ấn cổng là node mới `MountainForgeSeal` do `MountainForgeGate` tự tạo lúc `_ready` (dựng hình bằng code như `SunSealSlab`); `MountainSealDirector` bỏ Đài / boss, cắt cảnh tới cổng. Bố cục map nằm trong builder (`tools/mountain_*.gd`, `tools/mountain_caves_builder.gd`) → dựng lại scene.

**Tech Stack:** Godot 4.7.2, GDScript (kiểu tĩnh, tab), GL Compatibility, Jolt. Godot exe: `C:\Users\thuan_fr3ixwx\OneDrive\Desktop\Godot_v4.7.2-stable_win64.exe` (gọi là `$GODOT` bên dưới).

**Spec:** `docs/superpowers/specs/2026-12-06-mountain-seals-v2-design.md`

## Global Constraints

- Comment / chuỗi HUD tiếng Việt, tên biến / hàm / node tiếng Anh; GDScript kiểu tĩnh, thụt lề tab, `class_name` + `##` cho lớp dùng lại.
- Test chạy bằng `--script`: script test KHÔNG tham chiếu tĩnh autoload / `class_name` mới (dùng `load()` / `preload()` theo đường dẫn, `get_node_or_null("/root/SaveManager")`).
- Builder GHI ĐÈ scene và cần renderer (không `--headless`): `& $GODOT --path . -s tools/build_mountain.gd --quit`, `& $GODOT --path . -s tools/build_mountain_caves.gd --quit`. Không sửa `.tscn` của map bằng tay.
- Lửa phụt: dài **6 m**, xòe **±25°**, hướng = hướng Foxy đang quay mặt (sóng gió Quạt: hướng bay của sóng). Vật cản (thân tĩnh layer 1, địa hình) chắn lửa; lò lửa KHÔNG chắn lửa.
- `WindFlameBrazier.jet_mode` mặc định `false` – map Sa mạc (`desert.tscn`, `FireRitualArena`) không đổi hành vi.
- Cắt cảnh giữ cơ chế `MountainSealDirector`: dừng cây, camera riêng, cắt cứng, xếp hàng, `PROCESS_MODE_ALWAYS` cho node được chiếu, `_apply_instant` khi khôi phục / bị gỡ khỏi cây. HUD giữ "Ấn Ký %d / 3 đã thắp sáng!".
- Vật cao đặt ở phía Bắc lối đi / sân (camera nhìn từ Nam); phía Nam giữ thấp ≤ 2 m.
- Mọi API đích của cắt cảnh an toàn khi cây pause (tween tạo trên chính node, gọi lặp không chạy lại hoạt ảnh).
- Commit nhỏ, kết thúc message bằng `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Không push / merge.

## Review Focus

1. Quạt đánh lò đang cháy khi không quay về lò nào → không lò nào bén, không lỗi, vẫn có hình lửa phụt (Task 1 `t_jet_miss`).
2. Sóng gió Quạt bắn từ xa trúng lò → lửa theo hướng bay của sóng, không theo hướng Foxy đang nhìn lúc sóng chạm (Task 1 `t_jet_wave_dir`).
3. Vào lại màn với save đã khóa đủ 3 ấn → đĩa sáng, vách đã chìm, cổng mở, không cắt cảnh (Task 2 `t_persist_all`).
4. Foxy đứng sát vách phong ấn lúc vách bắt đầu hạ → va chạm vách tắt ngay đầu lúc hạ, không kẹt (Task 2 `t_slab_sink`).
5. Map Sa mạc dùng lò cũ (`linked_target`) vẫn chạy như trước (Task 1 `t_legacy` + chạy `tests/desert_progression_autotest.gd` ở Task 5).

---

### Task 1: Lửa phụt hình quạt cho `WindFlameBrazier`

**Files:**
- Modify: `components/puzzle/wind_flame_brazier.gd`
- Create: `tests/flame_jet_autotest.gd`, `tests/flame_jet_fake_player.gd`

**Interfaces:**
- Produces (dùng ở Task 4):
  - `@export var jet_mode := false`, `@export var jet_length := 6.0`, `@export var jet_half_angle_deg := 25.0`, `@export var jet_damage := 5`
  - `func jet_targets(dir: Vector3) -> Array[Node3D]` – các lò chưa cháy (group `wind_flame_brazier`, khác self) trong nón và không bị chắn; KHÔNG kiểm `prerequisite`.
  - `func line_clear(target: Node3D) -> bool` – tia ngang ở độ cao `JET_HEIGHT` 1.2 m từ tâm lò tới tâm đích, mask layer 1, loại trừ RID của mọi lò + node group `player`; trúng gì khác = chắn.
  - `var last_jet_dir: Vector3`, `var last_jet_reach: PackedFloat32Array` (độ dài từng tia của hình lửa, `JET_RAYS` 13 tia đều trong ±25°, mỗi tia dừng ở vật cản đầu tiên, tối đa `jet_length`).
  - Mọi lò tự vào group `wind_flame_brazier` trong `_ready`.

- [ ] **Step 1: Viết test hỏng** – `tests/flame_jet_autotest.gd` (`extends SceneTree`, cùng khung `check()` / `frames()` / tổng kết `=== x PASS / y FAIL ===` như `tests/mountain_seals_autotest.gd`; lò nạp bằng `load("res://entities/objects/desert/wind_flame_brazier.tscn")`, đặt `persist = false`). `tests/flame_jet_fake_player.gd`: `CharacterBody3D`, group `player`, `var current_weapon := "fan"`, `var facing := Vector3(0, 0, -1)`, `func forward() -> Vector3: return facing`. Ca (lò nguồn S ở gốc, `start_lit = true`, `jet_mode = true`; đánh bằng `S.on_tail_hit(fake_player)`; chờ 0,6 s rồi kiểm):
  - `t_jet_cone`: A (0,0,−4) bén; B (3.5,0,−3.5) (lệch 45°) không; C (0,0,−7) (quá 6 m) không.
  - `t_jet_blocked`: StaticBody3D hộp 1×3×1 ở (0,1.5,−2) → A (0,0,−4) không bén; `last_jet_reach[6] < 2.6` (tia giữa).
  - `t_jet_wave_dir`: đánh bằng node giả group `fan_wind_wave` có `var cast_forward := Vector3(1,0,0)` trong khi fake player nhìn −Z → lò ở (4,0,0) bén, lò (0,0,−4) không.
  - `t_jet_miss`: nhìn +Z, không lò nào phía đó → không lò nào bén, `last_jet_reach.size() == 13`, có node con hình lửa được thêm vào cây trong 0,1 s.
  - `t_jet_unlit`: đánh Quạt vào lò chưa cháy (`jet_mode`) → không bén, HUD stub (group `hud`, `flash_message`) nhận 1 dòng.
  - `t_jet_through_lit`: lò đã cháy L ở (0,0,−2) giữa S và A (0,0,−4) → A vẫn bén (lò không chắn).
  - `t_legacy`: `jet_mode = false`, `linked_target` = lò D ở (10,0,0) → đánh S thì D bén (cách cũ).
  - `t_jet_cooldown`: đánh S 2 lần trong 0,1 s → chỉ 1 hình lửa được tạo.
- [ ] **Step 2: Chạy, thấy hỏng** – `& $GODOT --headless --fixed-fps 60 --path . --script res://tests/flame_jet_autotest.gd` → FAIL (thiếu `jet_targets` / `last_jet_reach`).
- [ ] **Step 3: Cài đặt trong `wind_flame_brazier.gd`.**
  - `_handle_fan_hit(source)` nhận thêm nguồn đòn (sửa `on_tail_hit` / `apply_wind_impulse` truyền vào; `apply_wind_impulse` không có nguồn → dùng hướng Foxy). Nhánh lò đang cháy + `jet_mode`: `_wind_cd = 0.35`, tính `dir` = `source.cast_forward` nếu nguồn có thuộc tính đó, không thì `player.forward()`, không thì (lò − Foxy); bỏ y, chuẩn hóa. Tạo hình lửa, với mỗi đích trong `jet_targets(dir)` gọi `ignite()` sau `dist / jet_length * JET_GROW` (JET_GROW 0,25 s) nếu `_prerequisite_satisfied()` của đích đúng. `relay_lock_message` vẫn chặn như cũ.
  - Hình lửa `_spawn_flame_jet(dir)`: ArrayMesh quạt tam giác theo `last_jet_reach` (mép lửa dừng đúng chỗ vật cản), vật liệu unshaded cộng sáng cam → vàng nhạt ở mép, lớn dần 0,25 s rồi mờ 0,35 s, rung nhẹ; CPUParticles3D tia lửa một lần; OmniLight3D chớp; tự `queue_free`. Gắn vào cha của lò, tween trên node lửa.
  - Quái trong nón (group `enemy`, `is_dead()` false, không bị chắn) nhận `jet_damage` qua cùng API sát thương `fan_wind_wave.gd` dùng (`HurtArea3D.take_damage` hoặc `take_damage`), mỗi lần phụt 1 lần / quái.
  - Lò chưa cháy + `jet_mode` + Quạt: rung + HUD "Lò chưa cháy – thổi lửa từ lò đang cháy sang!" (cooldown 2 s như cũ).
- [ ] **Step 4: Chạy lại** – lệnh Step 2 → tất cả PASS. Chạy thêm `tests/mountain_caves_autotest.gd` (lò cũ vẫn `linked_target`) → 75 PASS.
- [ ] **Step 5: Commit** – `git add components/puzzle/wind_flame_brazier.gd tests/flame_jet_autotest.gd tests/flame_jet_fake_player.gd` + `git commit -m "Lò lửa Quạt: chế độ phụt lửa hình quạt theo hướng nhìn, vật cản chắn lửa"`.

---

### Task 2: Phong ấn Cổng Đại Lò Rèn + bộ điều phối không Đài / boss

**Files:**
- Create: `entities/objects/mountain/mountain_forge_seal.gd`
- Modify: `entities/objects/mountain/mountain_forge_gate.gd`, `components/mountain/mountain_seal_director.gd`, `tests/mountain_seals_autotest.gd`, `tools/build_mountain_object_scenes.gd` (bỏ `_bake_mountain_shadow_boss`, `_bake_mountain_seal_altar`, 2 preload, 2 mục bảng)
- Delete: `entities/objects/mountain/mountain_seal_altar.gd/.tscn`, `mountain_shadow_boss.gd/.tscn` (kèm `.uid`), thư mục `assets/models/mountain/mountain_seal_altar/`, `assets/models/mountain/mountain_shadow_boss/`
- Không đụng `levels/mountain/mountain_region.tscn` / `tools/mountain_gameplay.gd` ở task này (Task 3 dựng lại map; tới lúc đó scene cũ còn trỏ tới Đài – chấp nhận vì Task 3 làm ngay sau).

**Interfaces:**
- Produces:
  - `class_name MountainForgeSeal extends StaticBody3D`: `var is_sunk := false`; `func set_disc_lit(i: int, instant: bool) -> void` (idempotent, i 0..2); `func lit_count() -> int`; `func disc_energy(i: int) -> float`; `func sink(instant: bool) -> void`; `func sink_duration() -> float` (= `SINK_TIME` 2.2).
  - `MountainForgeGate`: `@export var slab_offset := Vector3(0, 0, <đo>)`; tạo con `SealSlab` (MountainForgeSeal, script nạp bằng `preload`) trong `_ready` nếu chưa có; `func seal_slab() -> Node3D`; `func set_seal_lit(i: int, instant: bool) -> void` (thắp đĩa i của vách + `set_sockets_lit(lit_count)`); `reveal(instant)` = vách hạ (`sink`) rồi mới mở 2 cánh; `func reveal_duration() -> float` = `SINK_TIME + DOOR_TIME`. `set_sockets_lit`, `is_open`, `locked_hint`, `Goal` giữ nguyên.
  - `MountainSealDirector`: bỏ `altar`, `AltarScript`, `BOSS_FLY_HEIGHT`, `_boss_target`, `altar_cam_offset`; thêm `@export var gate_cam_offset := Vector3(0, 7.5, 14.0)`. `reveals` = [thứ Ấn 1 mở, thứ Ấn 2 mở] (Ấn 3 không có). `HUD_REVEAL` = `["Cổng đá lên Mỏ 1 đã mở!", "Trụ bazan đã trồi lên khỏi sông dung nham!", "Phong ấn vỡ – Cổng Đại Lò Rèn đã mở!"]`.

- [ ] **Step 1: Sửa test hỏng trong `tests/mountain_seals_autotest.gd`.** Bỏ nhóm `altar` khỏi `GROUPS` và hàm `_group_altar*`, `ALTAR_SCENE`; `_make_director` không tạo Đài, `reveals` = `[rune.get_path(), stones.get_path()]` (Ấn 1 → cổng rune = cổng Mỏ 1, Ấn 2 → trụ bazan). Thêm / sửa:
  - `_group_gate`: `t_slab_exists` (con `SealSlab`, va chạm bật, đứng trước cánh cửa: tâm vách có `to_local(...).z > 0` ở phía `LockedArea`), `t_slab_disc` (`g.set_seal_lit(1, false)` → `lit_count()==1`, `disc_energy(1) > disc_energy(0)`; gọi lại → vẫn 1; socket 1 sáng), `t_slab_sink` (`g.reveal(false)` → va chạm vách tắt NGAY; sau `reveal_duration() + 0.3` s: `is_sunk`, đỉnh vách ≤ `g.global_position.y + 0.05`, cửa xoay ≥ 90°, `Goal.monitoring`), `t_slab_instant` (`reveal(true)` → chìm ngay), `t_gate_pause` đổi thời gian chờ thành `reveal_duration() + 0.3`. Giữ các ca cũ của cổng (hint, sockets, repeat).
  - `_group_director`: `t_seal1_reveal` (Ấn 1 → cổng rune mở, `slab.lit_count()==1`, đĩa 0 sáng), `t_seal2_reveal` (đá trồi), `t_seal_order` (Ấn 3 trước → chỉ đĩa 2 sáng, `gate.is_open` false; đủ 3 → vách chìm + cổng mở), `t_cut_gate_first` (cắt cảnh: trong 0,3 s đầu camera cắt cảnh `current` và cách cổng ≤ `gate_cam_offset.length() + 1`), `t_persist_all` (khóa đủ 3 cụm, dựng lại với `clear_marks = false` → không cắt cảnh, `playing` false, vách `is_sunk`, cổng mở, 3 đĩa sáng), các ca thoát cây giữa cắt cảnh giữ nguyên ý (bỏ phần Đài).
- [ ] **Step 2: Chạy, thấy hỏng** – `& $GODOT --headless --fixed-fps 60 --path . --script res://tests/mountain_seals_autotest.gd -- all` → FAIL ở các ca mới.
- [ ] **Step 3: Viết `mountain_forge_seal.gd`.** Đọc `components/puzzle/sun_seal_slab.gd` làm mẫu dựng hình bằng code. Vách bazan sẫm, rộng = khẩu độ 2 cánh cửa (đo AABB `Model/DoorLeft` + `Model/DoorRight`) + 0,6 m, cao = khẩu độ + 0,4 m, dày 1,2 m; 3 đĩa tròn khắc vạch I / II / III (hình khối đơn giản) xếp ngang mặt trước; tắt: đá tím than phát sáng yếu (0,3), sáng: xanh lơ `Color(0.3, 0.95, 1.0)` năng lượng 3 + chớp sáng nhỏ khi `instant` false; vật liệu riêng mỗi đĩa. `sink`: tắt va chạm ngay, hạ xuống (cao + 0,2) m trong `SINK_TIME` với rung ngang ±0,05 m + bụi CPUParticles3D + đèn; idempotent, `instant` chốt vị trí cuối.
- [ ] **Step 4: Sửa `mountain_forge_gate.gd`** theo Interfaces (đo `slab_offset` để vách cách mặt cửa ~1 m, không chạm `LockedArea`; ca hint cũ phải còn PASS). `reveal(false)`: tween tuần tự vách hạ → cửa mở → `_finish_open`; `reveal(true)` hoặc ngoài cây: chốt tức thì cả hai.
- [ ] **Step 5: Sửa `mountain_seal_director.gd`.** `_apply_instant(i)`: `g.set_seal_lit(i, true)`, `reveal(true)` của thứ ấn i mở (i < 2), đủ 3 → `g.reveal(true)`. `_play_one(i, cut)` cắt cảnh: Cảnh 1 camera `gate_cam_offset` nhìn cổng, `g.set_seal_lit(i, false)`, giữ `cut_hold`; Cảnh 2 (nếu ấn i có thứ mở) camera `reveal_cam_offset`, `reveal(false)`, giữ `max(cut_hold + 0.6, reveal_duration + 0.3)`; Cảnh 3 (khi đủ 3 ấn) quay lại camera cổng, `g.reveal(false)`, giữ `g.reveal_duration() + 0.3`. Không cắt cảnh: gọi y như trên không chờ. Ấn 3 sớm: nhắc `locked_hint`. Cập nhật comment đầu file. Xóa file Đài / boss + thư mục model + phần bake.
- [ ] **Step 6: Chạy lại** – lệnh Step 2 → 0 FAIL. `grep -rn "seal_altar\|shadow_boss\|SealAltar\|ShadowBoss" --include=*.gd components entities tests tools` chỉ còn `tools/mountain_gameplay.gd` (Task 3 xử lý).
- [ ] **Step 7: Commit** – `git commit -m "Cổng Đại Lò Rèn: vách phong ấn 3 đĩa, bỏ Đài Phong Ấn và rồng bóng tối"`.

---

### Task 3: Dời ấn, cổng Mỏ 1, bỏ cửa Mỏ Dung Nham, trang trí xưởng rèn đổ nát

**Files:**
- Modify: `tools/mountain_layout.gd`, `tools/mountain_gameplay.gd`, `tests/mountain_region_autotest.gd`
- Create: `entities/objects/mountain/forge_ruin_prop.gd`
- Regenerate: `levels/mountain/mountain_region.tscn` (builder)

**Interfaces:**
- Consumes: `MountainForgeGate.set_seal_lit` / `reveal_duration`, director `reveals` 2 phần tử (Task 2).
- Produces:
  - Layout: `SEAL1_TREE := Vector2(12.0, 74.5)`, `SEAL1_TREE_YAW_DEG := 0.0` (khởi điểm – chỉnh theo test), `MINE1_GATE_POS := Vector2(23.5, 68.5)`, `SEAL2_CENTER` = tâm 3 cọc `Seal1_Stake_*` hiện tại trong `mountain_region.tscn` (đọc TRƯỚC khi dựng lại, làm tròn 0,5 m – khu (64; −99,5)), `FORGE_RUINS: Array` = `[kind, x, z, yaw_deg, scale]`; xóa `MAGMA_DOOR_POS`, `ALTAR_POS`, `ALTAR_SCALE`.
  - `class_name MountainForgeRuinProp extends StaticBody3D` (`@tool`): `@export_enum("anvil", "bellows", "weapon_rack", "chain_post", "banner", "slag_trough", "cold_hearth") var kind := "anvil"`; dựng hình bằng khối cơ bản (sắt rỉ sẫm, đá ám khói, gỗ cháy, vải đỏ rách; máng xỉ có xỉ nguội phát sáng đỏ rất mờ), va chạm hộp thấp cho anvil / slag_trough / cold_hearth / bellows, không va chạm cho banner / chain_post / weapon_rack nằm ngoài lối đi; group `xray_ignore`.
  - Node map: `Gameplay/MainPuzzles/Mine1Gate` (cổng rune, `sources` rỗng, `announce = false`), `Gameplay/MainPuzzles/ForgeRuins/<kind>_<n>`.

- [ ] **Step 1: Sửa test hỏng trong `tests/mountain_region_autotest.gd`** (giữ khung hiện có):
  - Không còn: `Mine1ApproachBoulder`, `MagmaMineDoor`, `SealAltar`, `Hint_SealAltar`.
  - `Seal1_Site` tâm cụm cọc nằm trong elip `EastQuarry_Approach` (22, 82, 13,5 × 10,5) và cách tâm `Arena01B_MineApproach` (22, 82) > 9,8 m; cây ở phía Bắc cụm (z cây < z tâm cụm − 2); độ cao 3 cọc lệch nhau ≤ 0,6 m.
  - `Mine1Gate` ở `MINE1_GATE_POS` ±0,5 m; đầu dò Foxy3D thật đi từ (22, 76) thẳng Bắc 6 s: cổng đóng → z cuối > 66; `reveal(true)` rồi đi lại → tới z ≤ 61 (Sân Cửa Mỏ 1).
  - Cụm `Seal2_Stake_*` cách `SEAL2_CENTER` ≤ 3,5 m, `AshHeap` che `Seal2_Stake_A`.
  - Director: `reveals` = [`Mine1Gate`, `SteppingStones`], `forge_gate` = `ForgeGate`, gate có `SealSlab`.
  - Lối vào Mỏ Dung Nham thông: đầu dò Foxy3D đi qua chỗ cửa cũ (−30; −123) theo hướng vào cổng hang (dò đúng hướng từ vị trí `CavePortal`/cổng hang gần nhất) tới trong 3 m của cổng hang.
  - `ForgeRuins`: ≥ 9 vật, có đủ 7 `kind`; không vật nào trong 4,2 m quanh `SEAL3_CENTER`; `banner` / `chain_post` / `weapon_rack` / `cold_hearth` có z ≤ `SEAL3_CENTER.y − 4`; không vật nào trong 1,5 m của đường thẳng từ lối vào sân tới tâm cụm (đo lối vào từ ZONE / PATH của Tiền Sảnh Đỉnh trong layout).
- [ ] **Step 2: Chạy, thấy hỏng** – `& $GODOT --headless --fixed-fps 60 --path . --script res://tests/mountain_region_autotest.gd` → FAIL các ca mới.
- [ ] **Step 3: Sửa builder.** `mountain_gameplay.gd`: xóa tảng `Mine1ApproachBoulder` (2B), tạo `Mine1Gate` bằng `_rune_gate(...)` đặt ngang khe (đo bề rộng khe, chỉnh `scale` để kín khe; giữ `_attach_anti_jump_col` nếu cổng thấp hơn tầm nhảy). `_build_seals`: `Seal1_Site` dùng layout mới (đổi comment), Ấn 2 cụm + tro ở `SEAL2_CENTER`, bỏ `MagmaMineDoor`, `SealAltar`, `SEAL_ALTAR_SCENE`; director đặt tại cổng, `reveals` = [Mine1Gate, SteppingStones], không đặt `altar`. Xóa `Hint_SealAltar`; rà mọi chuỗi gợi ý / lời thoại (`grep -rn "Đài Phong Ấn\|cửa Mỏ Dung Nham\|Cửa Mỏ Dung Nham" tools data`) cho đúng thiết kế mới. Thêm `_build_forge_ruins()` đặt `FORGE_RUINS` (dò mặt đất bằng `BUILDER.p_at`).
- [ ] **Step 4: Dựng lại map** – `& $GODOT --path . -s tools/build_mountain.gd --quit`; không có lỗi đỏ trong log.
- [ ] **Step 5: Chạy lại** – region → 0 FAIL; `tests/mountain_seals_autotest.gd -- all` → 0 FAIL.
- [ ] **Step 6: Commit** – `git add` builder, layout, prop script, test, scene + resource dựng lại → `git commit -m "Map Núi: Ấn 1 ở Bãi Khai Đá Đông mở cổng Mỏ 1, Ấn 2 dời sang sông dung nham, bỏ cửa Mỏ Dung Nham, trang trí xưởng rèn đổ nát"`.

---

### Task 4: Mỏ Dung Nham – câu đố Lõi Nhiệt Đỉnh mới + sửa nhánh Tây

**Files:**
- Modify: `tools/mountain_caves_builder.gd` (khoang Cave3, ~dòng 1040–1100), `tests/mountain_caves_autotest.gd`
- Regenerate: `levels/mountain/mountain_caves.tscn` (+ terrain .res nếu builder ghi)

**Interfaces:**
- Consumes: `WindFlameBrazier.jet_mode`, `jet_targets(dir)`, `line_clear(target)` (Task 1).
- Produces: node `Gameplay/Cave3_MagmaMine/CoreFlame_Source`, `CoreFlame_Relay1`, `CoreFlame_ForgeA`, `CoreFlame_Relay2`, `CoreFlame_ForgeB`, `CoreFlame_Decoy`, `CoreFlame_Pillar_1..2` (StaticBody3D group `flame_blocker`, trụ đá Ø ~1,6 m cao ~3,5 m), `MagmaExitRuneGate` (sources [ForgeA, ForgeB]), `Chest_MagmaCore`.

- [ ] **Step 1: Chẩn đoán nhánh Tây** – viết ca `t_west_branch_walk` trong caves test: Foxy3D thật đặt ở sảnh (150, −66) mặt đất, mở `MagmaCave_InnerGate` (`reveal(true)`), đi thẳng Tây 8 s → phải tới x ≤ 125 (phòng Tinh Anh); trước khi mở cổng thì bị chặn ở x ≥ 136. Thêm 2 đầu dò rà cả hang: `t_cave3_main_walk` (cổng Nam `CavePortal_Magma3_South` → khe dung nham → sảnh (155, −66), tới trong 3 m) và `t_core_walk` (đỉnh Bệ Nâng `Magma_ForgeLift` ở y 9 → trước `MagmaExitRuneGate` khi cổng mở). Chạy, ghi nguyên nhân thật (tường vô hình `ChasmBarrier_GunSlot` / `_pinch_chokepoint_ew` / bậc cao / cổng scale…) vào báo cáo task.
- [ ] **Step 2: Sửa test câu đố lửa hỏng** – thay `t_core_flame` cũ bằng:
  - `t_core_flame_layout`: đủ 6 lò, `jet_mode` true, chỉ Source cháy, `linked_target` rỗng; 2 trụ thuộc `flame_blocker`; cổng ra đóng, rương khóa.
  - `t_core_flame_graph`: dựng đồ thị "X thắp được Y" = khoảng cách ngang ≤ 6 và `X.line_clear(Y)` và chỗ đứng Foxy `X − dir·1.4` đi được (mặt đất trong 0,5 m độ cao lò, không trong trụ). Kiểm: Source không thắp thẳng ForgeA / ForgeB; có ít nhất 1 cặp trong 6 m bị trụ chắn; ForgeA, ForgeB tới được; đường ngắn nhất Source → ForgeB ≥ 4 lần phụt.
  - `t_core_flame_solve`: Foxy giả cầm Quạt lần lượt đứng sau lò theo lời giải, gọi `on_tail_hit` → ForgeA, ForgeB cháy, `MagmaExitRuneGate.is_open`, rương mở khóa.
  - `t_core_flame_decoy`: phụt từ Source về Decoy → Decoy cháy, ForgeA không.
- [ ] **Step 3: Chạy, thấy hỏng** – `& $GODOT --headless --fixed-fps 60 --path . --script res://tests/mountain_caves_autotest.gd`.
- [ ] **Step 4: Sửa builder.** Nhánh Tây: sửa đúng nguyên nhân Step 1 (giữ ý Bia Súng → cổng rune → phòng Tinh Anh + rương; khe dung nham vẫn không nhảy qua được nhưng đạn Súng bay qua). Lõi Nhiệt Đỉnh (sàn y 9): toạ độ khởi điểm (x, z) – chỉnh nếu đè bệ / rương / sàn hỏng, rồi để test đồ thị quyết định:
  - Source (147.5, −100.0) cháy sẵn · Relay1 (150.5, −104.5) · ForgeA (153.0, −100.0) · Relay2 (157.0, −101.5) · ForgeB (157.5, −96.5) · Decoy (149.0, −94.5)
  - Pillar_1 (150.3, −100.0) chắn Source → ForgeA · Pillar_2 (155.3, −98.2) chắn ForgeA → ForgeB
  - Lời giải: Source → Relay1 → ForgeA → Relay2 → ForgeB.
  - Dời `MagmaCore_Dais` / `MagmaCore_Brazier_*` / `Chest_MagmaCore` nếu cách lò / trụ < 2,5 m. Viết lại `Hint_CoreFlame`: "Lõi Nhiệt Đỉnh: Quạt vào lò đang cháy – lửa phụt theo hướng em nhìn. Trụ đá chắn lửa: tìm lò trung gian để vòng qua!" và cập nhật `Hint_MagmaHub` nếu còn nhắc lối cũ.
- [ ] **Step 5: Dựng lại hang** – `& $GODOT --path . -s tools/build_mountain_caves.gd --quit`.
- [ ] **Step 6: Chạy lại** – caves → 0 FAIL (gồm `t_west_branch_walk`, 4 ca lửa, ca Bia Súng cũ).
- [ ] **Step 7: Commit** – `git commit -m "Mỏ Dung Nham: câu đố lửa phụt có trụ đá chắn, mở lại nhánh Tây"`.

---

### Task 5: Ảnh kiểm tra, tài liệu, chạy toàn bộ

**Files:**
- Modify: `tools/capture_mountain_seal_sites.gd`, `CLAUDE.md` (mục "Map Núi – 3 Ấn Ký", thêm dòng `jet_mode` vào phần câu đố)

- [ ] **Step 1: Cập nhật tool chụp** – ảnh góc camera game + ảnh từ trên cho: Ấn 1 (Bãi Khai Đá Đông + `Mine1Gate`), Ấn 2 (sông dung nham), Ấn 3 + `ForgeRuins`, Cổng Đại Lò Rèn (vách đóng, 1 đĩa sáng, mở hẳn). Chạy `& $GODOT --path . -s tools/capture_mountain_seal_sites.gd -- <scratchpad>/seals_v2`; ảnh Lõi Nhiệt Đỉnh + nhánh Tây chụp bằng cùng cách trên `mountain_caves.tscn` (thêm chế độ trong tool hoặc script nhỏ trong scratchpad).
- [ ] **Step 2: CLAUDE.md** – viết lại mục Map Núi theo thiết kế mới (Ấn 1 Bãi Khai Đá Đông → `Mine1Gate`; Ấn 2 sông dung nham → trụ bazan; Ấn 3; `MountainForgeSeal`; không còn Đài / rồng / `MagmaMineDoor`; câu đố lửa phụt; lệnh test `flame_jet_autotest`).
- [ ] **Step 3: Chạy toàn bộ** – `flame_jet_autotest`, `mountain_seals_autotest -- all`, `mountain_region_autotest`, `mountain_caves_autotest`, `desert_progression_autotest` (xóa `user://save.cfg` trước) → 0 FAIL (desert: so với trước khi sửa).
- [ ] **Step 4: Commit** – `git commit -m "Map Núi 3 Ấn Ký bản 2: tool chụp, tài liệu"`.
