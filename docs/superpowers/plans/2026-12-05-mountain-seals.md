# Map Núi – 3 Ấn Ký phong ấn boss – Kế hoạch triển khai

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Thay hệ 3 Ấn Ký cũ của Map Núi (cọc Skill E, Đại Cổng đếm ngầm) bằng 3 bệ ấn ngoài trời giải theo thứ tự, mỗi bệ 3 cọc Búa + 1 vật che cần vũ khí khác, có cắt cảnh về Đài Phong Ấn, và Cổng Đại Lò Rèn mở sang màn boss sau Ấn 3.

**Architecture:** Model đã duyệt (Blender → .glb) được bake thành scene trong `entities/objects/mountain/` bởi `tools/build_mountain_object_scenes.gd`, mỗi scene gắn script riêng (vật che, đài, cổng). Một node điều phối `MountainSealDirector` nghe tín hiệu khóa cụm cọc, chạy cắt cảnh kiểu `SealFace` (dừng game, camera đặt sẵn, cắt cứng) và gọi `reveal()` của vật được mở. Builder (`mountain_gameplay.gd`, `mountain_builder.gd`, `mountain_caves_builder.gd`, `mountain_layout.gd`) là nguồn gốc scene – mọi thay đổi bố cục nằm trong builder rồi dựng lại.

**Tech Stack:** Godot 4.7.2 (GDScript, GL Compatibility, Jolt), Blender 5.2 (model đã xong), autotest `extends SceneTree`.

**Spec:** `docs/superpowers/specs/2026-12-05-mountain-seals-design.md`

## Global Constraints

- Chạy Godot bằng đường dẫn đầy đủ (không có trong PATH): `$GODOT = "C:\Users\thuan_fr3ixwx\OneDrive\Desktop\Godot_v4.7.2-stable_win64.exe"`. Mọi lệnh dưới đây viết `& $GODOT ...` trong PowerShell.
- Bake scene vật thể: `& $GODOT --headless --path . --script tools/build_mountain_object_scenes.gd [-- --only=<tên>]`.
- Dựng map ngoài trời (CẦN renderer, không `--headless`): `& $GODOT --path . -s tools/build_mountain.gd --quit`. Dựng hang: `& $GODOT --path . -s tools/build_mountain_caves.gd --quit`. Builder GHI ĐÈ scene – không sửa tay `mountain_region.tscn` / `mountain_caves.tscn`.
- GDScript kiểu tĩnh, thụt lề tab, `class_name` cho lớp dùng lại, comment / chữ HUD tiếng Việt, tên biến / node tiếng Anh.
- Không nhúng ảnh vào `.tscn`: mọi vật liệu có texture của model mới phải map về texture dùng chung trong `assets/textures/mountain` (bảng `_mats` của baker).
- Quy ước trục: kit Blender +Z lên, mặt trước +Y. Sau khi nạp glb vào Godot mặt trước là −Z; scene bake bọc mesh trong node `Model` quay `rotation.y = PI` để **mặt trước scene quay về +Z (phía Nam / camera)**.
- Vật cao đặt phía Bắc lối đi; phía Nam lối đi ≤ 2 m (camera nhìn từ Nam).
- Vũ khí: `&"Sword"`, `&"Fan"`, `&"Gun"`, `&"Hammer"` (`Foxy3D.current_weapon`).
- Màn boss Núi chưa có: cổng boss trỏ tạm `res://levels/forest/forest_boss.tscn` (như cổng cũ).
- Không commit `__pycache__` / `.godot/`; không xóa `.uid` / `.import`.
- Model Blender đã duyệt chưa commit: mỗi task commit kèm thư mục model của nó (`assets/models/mountain/<tên>/` – .py, .blend, .glb, `.import`). Task 2 commit thêm `mountain_kit_utils.py`, `render_preview.py` và spec.

## Review Focus

1. **Vào lại map giữa chừng** (đã xong Ấn 1, chưa xong Ấn 2; hoặc đã chém dây leo nhưng chưa khóa cọc): trạng thái phải dựng lại tức thì, không phát cắt cảnh, không dừng game – trụ bazan đã nổi, cửa mỏ vẫn đóng, dây leo vẫn đứt. Test: `t_persist` (Task 8).
2. **Mở túi đồ / menu trong lúc cắt cảnh** (`InventoryUI` đặt `paused = false` khi đóng): cắt cảnh phải giữ màn dừng tới hết, camera về Foxy đúng lúc. Test: `t_cut_repause` (Task 8).
3. **Đạn Súng trúng bia chuông từ chỗ đứng bình thường**: đạn chỉ dò vật trong cột −2 m…+1,6 m quanh chân Foxy, bia vẽ ở 3,45 m. Hộp nhận đạn phải phủ tầm cao Foxy. Test: `t_bell_target_height` (Task 5).
4. **Skill E Búa và giữ tụ lực trúng cả vật che lẫn cọc bị che**: cọc bị che không sáng, cụm không khóa, vật che không bị phá bằng vũ khí sai. Test: `t_stake_cover` (Task 1), `t_cover_wrong_weapon` (Task 3–5).
5. **Đi vòng Cổng Đại Lò Rèn**: không có khe nào ở độ cao bước chân dọc tuyến cổng khi cổng còn khóa. Test: `t_forge_gate_sealed` (Task 9).

---

### Task 1: Cọc Cộng Hưởng – bỏ Skill E, thêm vật che, tín hiệu khóa

**Files:**
- Modify: `entities/objects/mountain/mountain_resonance_stake.gd`
- Create: `tests/mountain_seal_fake_player.gd` (CharacterBody3D giả lập Foxy cho test vật thể)
- Create: `tests/mountain_seals_autotest.gd` (autotest mới, chạy theo nhóm `-- <nhóm>`; task sau thêm nhóm)

**Interfaces:**
- Produces (`MountainResonanceStake`):
  - `signal latched` – phát đúng 1 lần khi cọc khóa vĩnh viễn (cả lúc khóa do cọc khác trong cụm).
  - `@export var cover_source: NodePath` – node vật che có `is_on: bool` (true = đã gỡ) và `blocked_hint: String`.
  - `func is_covered() -> bool` – true khi `cover_source` trỏ node còn `is_on == false`.
  - `on_hammer_wave_hit(from, source_kind)`: bỏ qua `&"hammer_skill_e"`; bỏ qua khi bị che.
  - `on_tail_hit(...)`: khi bị che → HUD `blocked_hint` của vật che (cooldown 2,2 s), không sáng.
  - `can_highlight()` → `not is_latched and not is_covered()`.
  - `hint_text` mặc định: `"Cọc Cộng Hưởng – đập Búa vào từng cọc (sáng 6 giây) hoặc giữ chuột tụ lực đập trúng cả 3!"`.
- Produces (`tests/mountain_seal_fake_player.gd`): `extends CharacterBody3D`, tự vào group `player` trong `_ready`, `var current_weapon: StringName = &"Hammer"`, `var camera_focus_enabled := false`.

- [ ] **Step 1: Viết test hỏng** – `tests/mountain_seals_autotest.gd` (khung giống `tests/mountain_region_autotest.gd`: `check()`, `frames()`, đọc nhóm từ `OS.get_cmdline_user_args()`, `all` = mọi nhóm; in tổng PASS / FAIL, `quit(1)` nếu có FAIL). Nhóm `stake` dựng 3 cọc `mountain_resonance_stake.tscn` cách nhau 3 m dưới 1 Node3D gốc + fake player, nối `latch_partners`:
  - `t_stake_skill_e`: `on_hammer_wave_hit(pos, &"hammer_skill_e")` lên cả 3 → `is_on == false` cả 3.
  - `t_stake_single`: weapon Hammer, `on_tail_hit` cọc 1 → `is_on` true; chờ 6,5 s (`frames(390)`) → false; `is_latched` false.
  - `t_stake_hold`: `on_hammer_wave_hit(pos, &"hammer_hold")` lên cả 3 → cả 3 `is_latched`; tín hiệu `latched` đếm đúng 3 lần (1 mỗi cọc).
  - `t_stake_sword`: weapon Sword, `on_tail_hit` → không sáng.
  - `t_stake_cover`: cọc 3 có `cover_source` = Node3D giả `is_on = false`, `blocked_hint = "X"`; hold wave lên cả 3 → cọc 3 `is_on` false, không cọc nào latched; `can_highlight()` của cọc 3 false; đặt `is_on = true` cho vật che rồi hold wave → cả 3 latched.
- [ ] **Step 2: Chạy, thấy hỏng** – `& $GODOT --headless --fixed-fps 60 --path . --script res://tests/mountain_seals_autotest.gd -- stake` → FAIL ở `t_stake_skill_e`, `t_stake_cover`.
- [ ] **Step 3: Sửa `mountain_resonance_stake.gd`** theo Interfaces; sửa comment đầu file (bỏ mọi chữ Skill E). Phát `latched` trong `latch_permanent()` sau khi đặt `is_latched`.
- [ ] **Step 4: Chạy lại** → mọi `t_stake_*` PASS.
- [ ] **Step 5: Commit** – `git add entities/objects/mountain/mountain_resonance_stake.gd tests/mountain_seal_fake_player.gd tests/mountain_seals_autotest.gd` → `"Cọc Cộng Hưởng: bỏ Skill E, thêm vật che + tín hiệu latched"`.

### Task 2: Baker – nạp model kèm vị trí, bảng vật liệu, chặn ảnh nhúng, bake lại cọc

**Files:**
- Modify: `tools/build_mountain_object_scenes.gd`
- Regenerate: `entities/objects/mountain/mountain_resonance_stake.tscn` (model đơn giản mới)

**Interfaces:**
- Produces (trong baker):
  - `func _load_glb_parts(obj_name: String) -> Dictionary` → `{ "<tên object>": { "mesh": Mesh, "xform": Transform3D } }` (transform của node trong scene glb, đã theo trục Godot). `_load_glb_meshes` gọi lại hàm này (giữ API cũ).
  - `func _add_model_root(root: Node3D) -> Node3D` – thêm node `Model` con `rotation.y = PI`, owner = root.
  - `func _add_part(model: Node3D, parts: Dictionary, part_name: String, owner_root: Node) -> MeshInstance3D` – MeshInstance3D tên `part_name`, `transform = parts[part_name].xform`.
  - `--only=<tên>` chạy được cho mọi hàm bake (bảng `{ "mountain_resonance_stake": _bake_mountain_resonance_stake, ... }`), không chỉ hinged ramp.
  - Kiểm tra sau `_apply_material_table`: mọi surface material có `albedo_texture` với `resource_path` rỗng → `push_error("Ảnh nhúng: <scene>/<material>")` và bake thất bại (`quit(1)` cuối lượt).
- Bảng `_mats` thêm: `AshBasalt`, `BellBasalt`, `AltarBasalt`, `ForgeGateBasalt` → `mat_basalt`; `BellStone`, `AltarWall`, `ForgeGateWall` → `mat_wall`; `BellIron`, `AltarIron`, `ForgeGateIron` → `mat_iron`; `BellBronze`, `AltarBronze`, `ForgeGateBronze` → `mat_bronze`; `AshEmber` → `mat_ember`. Vật liệu màu trơn còn lại (lá, tro, xương bóng tối, kính tím…) giữ vật liệu glb (không có ảnh).

- [ ] **Step 1: Sửa baker** theo Interfaces. `_bake_mountain_resonance_stake` giữ tên node `BasePlinth` / `StakeShaft` / `RuneRing` / `OmniLight3D`; va chạm trụ `Vector3(0, 0.98, 0)`, r 0.6, cao 1.95; đèn y 1.4.
- [ ] **Step 2: Bake lại cọc** – `& $GODOT --headless --path . --script tools/build_mountain_object_scenes.gd -- --only=mountain_resonance_stake` → in `BAKED`, không có dòng `Ảnh nhúng`.
- [ ] **Step 3: Bake toàn bộ** (không `--only`) → 22 scene bake lại không lỗi; `git status` chỉ đổi các `.tscn` có model đổi (cọc). Nếu `.tscn` khác đổi chỉ vì thứ tự sub-resource thì `git checkout` chúng.
- [ ] **Step 4: Chạy test** – `-- stake` vẫn PASS; `& $GODOT --headless --fixed-fps 60 --path . --script res://tests/mountain_caves_autotest.gd` chưa đổi kết quả so với trước task (ghi lại số FAIL hiện có trước khi bắt đầu để so).
- [ ] **Step 5: Commit** – baker + cọc bake mới + `assets/models/mountain/mountain_resonance_stake/*` + `assets/models/mountain/mountain_kit_utils.py`, `render_preview.py`, `docs/superpowers/specs/2026-12-05-mountain-seals-design.md` → `"Baker núi: nạp transform glb, chặn ảnh nhúng; cọc cộng hưởng đơn giản"`.

### Task 3: Màn dây leo hốc cây (vật che Ấn 1 – Kiếm)

**Files:**
- Create: `entities/objects/mountain/mountain_hollow_vines.gd`
- Modify: `tools/build_mountain_object_scenes.gd` (`_bake_mountain_hollow_vines`)
- Generate: `entities/objects/mountain/mountain_hollow_vines.tscn`
- Modify: `tests/mountain_seals_autotest.gd` (nhóm `covers`)

**Interfaces:**
- Produces `class_name MountainHollowVines extends StaticBody3D`:
  - `signal cleared`; `var is_on := false` (true = đã chém đứt).
  - `@export var required_weapon: StringName = &"Sword"`, `@export var hits_needed := 2`, `@export var blocked_hint := "Cọc bị dây leo che kín – dùng Kiếm chém đứt!"`, `@export var wrong_hint := "Dây leo dai quá – phải chém bằng Kiếm!"`.
  - `func on_tail_hit(from: Vector3, _from_echo: bool) -> void` – đúng vũ khí: nhát 1 rung + vụn lá, nhát `hits_needed` → `set_cleared(false)`; sai vũ khí: rung + HUD `wrong_hint` (cooldown 2,2 s).
  - `func set_cleared(instant: bool) -> void` – `is_on = true`, tắt va chạm, `Curtain` + `Blooms` rơi 0,6 m và thu nhỏ biến mất (0,7 s) rồi ẩn, `Crown` ngả màu héo (nhân albedo về `Color(0.55, 0.45, 0.3)`, material nhân bản), `SaveManager.mark_cleared(self)`, phát `cleared`. `instant` = bỏ tween.
  - `func can_highlight() -> bool` → `not is_on`.
  - `_ready`: group `tail_hittable`; `SaveManager.is_cleared(self)` → `set_cleared(true)`.
- Scene bake: gốc `MountainHollowVines` (script), `Model` (quay PI) chứa `Crown`, `Curtain`, `Blooms`; `Col` hộp tâm `(0, 1.9, 0.15)` cỡ `(3.2, 3.8, 0.5)`. Gốc scene = giữa miệng hốc ngang đất, mặt trước +Z.

- [ ] **Step 1: Test hỏng** – nhóm `covers`: `t_vines_sword` (2 nhát Sword → `is_on`, va chạm `Col.disabled`, `Curtain` ẩn sau 1 s, tín hiệu `cleared` 1 lần), `t_vines_wrong` (Hammer / Fan / Gun → `is_on` false), `t_vines_one_hit` (1 nhát Sword → chưa `is_on`).
- [ ] **Step 2: Chạy** `-- covers` → FAIL (scene chưa có).
- [ ] **Step 3: Viết script + hàm bake**, bake `--only=mountain_hollow_vines`.
- [ ] **Step 4: Chạy** `-- covers` → PASS.
- [ ] **Step 5: Commit** – script, scene, baker, `assets/models/mountain/mountain_hollow_vines/*`, test → `"Ấn 1: màn dây leo hốc cây (chém Kiếm)"`.

### Task 4: Đống tro núi lửa (vật che Ấn 2 – Quạt)

**Files:**
- Create: `entities/objects/mountain/mountain_ash_heap.gd`
- Modify: `tools/build_mountain_object_scenes.gd` (`_bake_mountain_ash_heap`)
- Generate: `entities/objects/mountain/mountain_ash_heap.tscn`
- Modify: `tests/mountain_seals_autotest.gd` (nhóm `covers`)

**Interfaces:**
- Produces `class_name MountainAshHeap extends StaticBody3D`: cùng khung như `MountainHollowVines` (`signal cleared`, `is_on`, `blocked_hint := "Cọc bị tro núi lửa vùi kín – dùng Quạt thổi bay!"`, `wrong_hint := "Tro mịn quá – phải dùng Quạt thổi!"`, `set_cleared(instant)`, `can_highlight()`), khác:
  - `func apply_wind_impulse(vel: Vector3 = Vector3.ZERO) -> void` → `set_cleared(false)` (hướng hạt tro = `vel` nếu khác 0, không thì hướng từ Foxy ra).
  - `on_tail_hit`: chỉ Fan mới phá (1 nhát).
  - `set_cleared`: `Mound` co `scale` → `(1.25, 0.08, 1.25)` trong 0,8 s, `Charcoal` + `Embers` mờ / ẩn, `CPUParticles3D` 160 hạt xám (one_shot, bay theo hướng gió 6 m/s), `Rocks` giữ nguyên, tắt `Col`.
  - group `tail_hittable`, `wind_pushable`, `no_gun_auto_aim`.
- Scene bake: `Model` chứa `Mound`, `Charcoal`, `Embers`, `Rocks`; `Col` trụ r 1.9 cao 2.6 tâm y 1.3; `Rocks` không có va chạm (đá thấp, đi qua được).

- [ ] **Step 1: Test hỏng** – `t_ash_wind` (`apply_wind_impulse(Vector3(3,0,0))` → `is_on`, `Col.disabled`, `Rocks.visible` vẫn true, `Embers` ẩn sau 1 s), `t_ash_fan_hit` (weapon Fan + `on_tail_hit` → `is_on`), `t_ash_wrong` (Hammer `on_tail_hit` và `on_hammer_wave_hit` nếu có → `is_on` false).
- [ ] **Step 2: Chạy** `-- covers` → các `t_ash_*` FAIL.
- [ ] **Step 3: Viết script + bake** `--only=mountain_ash_heap`.
- [ ] **Step 4: Chạy** `-- covers` → PASS.
- [ ] **Step 5: Commit** → `"Ấn 2: đống tro núi lửa (thổi Quạt)"`.

### Task 5: Giá chuông xích (vật che Ấn 3 – Súng)

**Files:**
- Create: `entities/objects/mountain/mountain_chain_bell.gd`
- Modify: `tools/build_mountain_object_scenes.gd` (`_bake_mountain_chain_bell`)
- Generate: `entities/objects/mountain/mountain_chain_bell.tscn`
- Modify: `tests/mountain_seals_autotest.gd` (nhóm `covers`)

**Interfaces:**
- Produces `class_name MountainChainBell extends StaticBody3D`: `signal cleared`, `is_on`, `blocked_hint := "Cọc bị chuông sắt chụp kín – bắn vỡ khóa xích bằng Súng!"`, `wrong_hint := "Khóa xích ở trên cao – dùng Súng bắn vào bia!"`, `set_cleared(instant)`, `can_highlight()`.
  - `func on_part_hit(part_id: StringName, from: Vector3, _from_echo: bool) -> void` – từ `MountainHitPart` con `TargetBody` (`part_id = &"target"`); weapon Gun → `set_cleared(false)`; khác → HUD `wrong_hint`.
  - `set_cleared`: `ChainLock` vỡ (ẩn + 40 hạt tím), `Counterweight` rơi xuống chân trụ (0,5 s, ease in), `Bell` nâng +2,6 m (1,2 s, ease out, cùng lúc), `Pulley` / `Pulley2` quay 2 vòng quanh trục trục ròng rọc, `Target` ngả xuống 80°, tắt va chạm `BellCol`; va chạm 2 trụ giữ nguyên.
  - Không tự vào `tail_hittable` (chỉ `TargetBody` vào – qua `MountainHitPart`).
- Scene bake: gốc `MountainChainBell`, `Model` (quay PI) chứa `Gantry`, `Pulley`, `Pulley2`, `Bell`, `BellChain`, `WeightChain`, `Counterweight`, `ChainLock`, `Target` theo `xform` glb; `PostColL/R` hộp 0.95×5.0×0.95 tại 2 trụ (x = ±2.0, tâm y 2.5); `BellCol` trụ r 1.05 cao 2.45 tâm y 1.22; `TargetBody` (`MountainHitPart`, `part_id &"target"`) đặt **dưới bia theo phương đứng, ở mặt trước trụ mang bia** (sau khi quay PI trụ đó ở x = −2.0): vị trí `(-2.0, 1.0, 0.55)`, hộp `(0.9, 4.2, 0.9)` tâm y +1.0 (phủ 0…4,2 m – nằm trong cột dò đạn khi Foxy đứng đất).

- [ ] **Step 1: Test hỏng** – `t_bell_gun` (weapon Gun, `TargetBody.on_tail_hit(...)` → `is_on`, sau 1,5 s `Bell.position.y` cao hơn lúc đầu ≥ 2,4, `BellCol.disabled`), `t_bell_wrong` (Sword / Hammer → `is_on` false), `t_bell_target_height` (`TargetBody.global_position.y − gốc.y` trong [0.5, 1.5] và hộp phủ tới ≥ 4.0 m).
- [ ] **Step 2: Chạy** → FAIL.
- [ ] **Step 3: Viết script + bake** `--only=mountain_chain_bell`.
- [ ] **Step 4: Chạy** `-- covers` → PASS (gồm cả Task 3, 4).
- [ ] **Step 5: Commit** → `"Ấn 3: giá chuông xích (bắn Súng)"`.

### Task 6: Đài Phong Ấn + bóng tối boss tạm

**Files:**
- Create: `entities/objects/mountain/mountain_seal_altar.gd`, `entities/objects/mountain/mountain_shadow_boss.gd`
- Modify: `tools/build_mountain_object_scenes.gd` (`_bake_mountain_shadow_boss`, `_bake_mountain_seal_altar`)
- Generate: `entities/objects/mountain/mountain_shadow_boss.tscn`, `entities/objects/mountain/mountain_seal_altar.tscn`
- Modify: `tests/mountain_seals_autotest.gd` (nhóm `altar`)

**Interfaces:**
- Produces `class_name MountainShadowBoss extends Node3D` (scene: `Model` quay PI chứa `Body`, `Glow`, `WingL`, `WingR` theo `xform`): `_process` thở nhẹ (scale y ±2%, 2,4 s) + cánh khép hờ ±6°; `func set_flying(on: bool) -> void` – cánh vỗ ±28°, 0,35 s/nhịp quanh trục Z của `Model`.
- Produces `class_name MountainSealAltar extends StaticBody3D`:
  - `func set_seal_lit(index: int, instant: bool) -> void` (index 0..2): `SealGlyph_<i+1>` xanh lơ sáng mạnh, `Chain_<i+1>` nhá sáng rồi dịu; `lit_count()` tăng.
  - `func lit_count() -> int`.
  - `func break_chains(instant: bool) -> void` – ẩn `Chain_1..3`, `PrisonCrystals`, 3 chùm hạt tím ở điểm neo, `SealCircle` tắt sáng.
  - `func release_boss(fly_to: Vector3, instant: bool) -> void` (coroutine, `await` được): `Boss.set_flying(true)`, bay lên 6 m (1,0 s) rồi lao tới `fly_to` (1,6 s, thu nhỏ còn 0,3) rồi ẩn; `instant` → ẩn ngay. `var boss_released := false`.
  - Node con: `Model` (quay PI: `Dais`, `SealCircle`, `Pillar_1..3`, `SealGlyph_1..3`, `Chain_1..3`, `PrisonCrystals`), `Boss` (instance `mountain_shadow_boss.tscn` tại `(0, 1.05, 0)`), `DaisCol` trụ r 6.4 cao 1.05 tâm y 0.52, `PillarCol_1..3` hộp 1.2×6×1.2 ở vị trí trụ (theo `xform`), `OmniLight3D` tím y 3.
  - Material glyph / chain / circle: `material_override` nhân bản trong `_ready` (không sửa material dùng chung).

- [ ] **Step 1: Test hỏng** – nhóm `altar`: `t_altar_lit` (`set_seal_lit(0,true)`, `set_seal_lit(1,true)` → `lit_count() == 2`, emission `SealGlyph_1` > emission `SealGlyph_3`), `t_altar_release` (`break_chains(true)`, `await release_boss(Vector3(0,30,-40), false)` → `Boss.visible` false, `Chain_2.visible` false, `boss_released`).
- [ ] **Step 2: Chạy** `-- altar` → FAIL.
- [ ] **Step 3: Viết 2 script + 2 hàm bake** (boss bake trước altar), bake `--only=mountain_shadow_boss` rồi `--only=mountain_seal_altar`.
- [ ] **Step 4: Chạy** `-- altar` → PASS.
- [ ] **Step 5: Commit** → `"Đài Phong Ấn + bóng tối boss tạm"`.

### Task 7: Cổng Đại Lò Rèn

**Files:**
- Create: `entities/objects/mountain/mountain_forge_gate.gd`
- Modify: `tools/build_mountain_object_scenes.gd` (`_bake_mountain_forge_gate`)
- Generate: `entities/objects/mountain/mountain_forge_gate.tscn`
- Modify: `tests/mountain_seals_autotest.gd` (nhóm `gate`)

**Interfaces:**
- Produces `class_name MountainForgeGate extends StaticBody3D`:
  - `@export_file("*.tscn") var next_scene := "res://levels/forest/forest_boss.tscn"`, `@export var locked_hint := "Cổng Đại Lò Rèn còn phong ấn – thắp đủ 3 Ấn Ký!"`.
  - `var is_open := false`; `func set_sockets_lit(count: int) -> void` (`GateSocket_1..count` sáng xanh lơ).
  - `func reveal(instant: bool) -> void` – `set_sockets_lit(3)`, `DoorLeft` / `DoorRight` xoay quanh bản lề vào trong (về −Z, ±100°, 1,6 s), tắt va chạm cửa, `LavaGlow` emission ×3, bật `Goal` (`LevelGoal.activate()`), `is_open = true`.
  - Node con: `Model` (quay PI: `Frame`, `GateSocket_1..3`, `LavaGlow`, `Recess`; `DoorLeft` / `DoorRight` là Node3D bản lề theo `xform` glb chứa mesh cửa + `CollisionShape3D` hộp 3.5×6.6×0.4), `FrameCol_*` hộp cho 2 tháp (4.6×13.5×4.0 tại x = ±5.8) và 2 tường cánh (5.0×9.0×1.2 tại x = ±10.6), `Goal` (`LevelGoal`, `start_active = false`, `next_scene` = `next_scene`, hộp 6×6×2 sau khung cửa tại z = −1.5), `LockedArea` (Area3D mask layer 2, hộp 7×4×3 trước cửa – Foxy vào khi còn khóa → HUD `locked_hint`, cooldown 3 s).
  - Bề rộng tổng 26,2 m, mặt trước +Z.

- [ ] **Step 1: Test hỏng** – nhóm `gate`: `t_gate_locked` (`Goal.monitoring == false`, va chạm cửa bật), `t_gate_reveal` (`reveal(false)` + chờ 2 s → `is_open`, `Goal.monitoring`, va chạm cửa tắt, `DoorLeft.rotation.y` lệch ≥ 90° so với ban đầu), `t_gate_sockets` (`set_sockets_lit(2)` → socket 1, 2 sáng, 3 tối).
- [ ] **Step 2: Chạy** `-- gate` → FAIL.
- [ ] **Step 3: Viết script + bake** `--only=mountain_forge_gate`.
- [ ] **Step 4: Chạy** `-- gate` → PASS.
- [ ] **Step 5: Commit** → `"Cổng Đại Lò Rèn (khóa tới khi xong 3 ấn)"`.

### Task 8: Trụ bazan trồi + Bộ điều phối cắt cảnh

**Files:**
- Create: `components/mountain/mountain_rising_stones.gd`, `components/mountain/mountain_seal_director.gd`
- Modify: `entities/objects/mountain/mountain_rune_gate.gd` (thêm `reveal`)
- Modify: `tests/mountain_seals_autotest.gd` (nhóm `director`)

**Interfaces:**
- Produces `class_name MountainRisingStones extends Node3D` (con = các `BasaltSteppingStone_*`): `@export var sink_depth := 3.2`, `@export var rise_time := 1.3`, `@export var stagger := 0.35`; `var revealed := false`; `_ready` (chưa revealed): hạ mọi con `sink_depth`, tắt mọi `CollisionShape3D` con; `func reveal(instant: bool) -> void` – trồi lần lượt (bụi + hạt lửa nhỏ quanh chân), bật va chạm khi trồi xong.
- Produces trên `MountainRuneGate`: `func reveal(instant: bool) -> void` – như `open()`; `instant` thì đặt cửa về vị trí mở ngay (không tween). `revealed` = `is_open`.
- Produces `class_name MountainSealDirector extends Node3D`:
  - `@export var seals: Array[NodePath]` (3 cọc đại diện, mỗi cụm 1 cọc), `@export var altar: NodePath`, `@export var reveals: Array[NodePath]` (3 node có `reveal(instant)`; phần tử 3 = Cổng Đại Lò Rèn), `@export var forge_gate: NodePath`, `@export var cut_hold := 1.4`, `@export var altar_cam_offset := Vector3(0, 6.5, 11.0)`, `@export var reveal_cam_offset := Vector3(0, 9.0, 12.5)`.
  - `signal seal_done(index: int)`; `var done: Array[bool]`; `var playing := false`.
  - `_ready` (deferred 1 khung): cọc nào đã `is_latched` → áp trạng thái tức thì (không cắt cảnh): `altar.set_seal_lit(i, true)`, `reveals[i].reveal(true)` với i < 2; đủ 3 → `break_chains(true)`, `release_boss(..., true)`, `forge_gate.reveal(true)`. Luôn `forge_gate.set_sockets_lit(số ấn xong)`. Nối `latched` của từng cọc → xếp hàng `_queue`.
  - Cắt cảnh (khi Foxy có `camera_focus_enabled` true): `process_mode = ALWAYS`; lưu camera đang dùng; `get_tree().paused = true`; HUD chạy ALWAYS như `SealFace._run_queue`; camera riêng `_cam` (FOV 45) đặt `look_at_from_position(altar_pos + altar_cam_offset, altar_pos + Vector3(0,2,0))` → `altar.set_seal_lit(i,false)` (altar ALWAYS tạm thời) → chờ `cut_hold` → Ấn 3: `break_chains(false)` + `await release_boss(forge_gate_pos + Vector3(0,25,0), false)` → cắt sang `reveal_pos + reveal_cam_offset` nhìn `reveal_pos` → `reveals[i]` ALWAYS tạm thời + `reveal(false)` → chờ `cut_hold + 0.6` → trả camera, khôi phục process_mode, `paused = false`, Foxy bất tử thêm 0,8 s. Trong lúc `playing`, `_process` đặt lại `paused = true` nếu bị bên khác bỏ dừng.
  - Không cắt cảnh (`camera_focus_enabled` false – autotest): gọi `set_seal_lit`, `reveal(false)` (Ấn 3: `break_chains`, `release_boss(.., false)`) ngay, không dừng game.
  - HUD sau mỗi ấn: `"Ấn Ký %d / 3 đã thắp sáng!"` + dòng riêng: Ấn 1 `"Trụ bazan đã trồi lên khỏi sông dung nham!"`, Ấn 2 `"Cửa Mỏ Dung Nham đã mở!"`, Ấn 3 `"Phong ấn đã vỡ – Cổng Đại Lò Rèn mở khóa!"`.

- [ ] **Step 1: Test hỏng** – nhóm `director` dựng tay: altar, cổng, 1 `MountainRisingStones` (2 bản `basalt_stepping_stone.tscn`), 1 `mountain_rune_gate.tscn` (không sources), 3 cụm × 3 cọc, director nối tất cả, fake player:
  - `t_stones_sunk`: mọi `CollisionShape3D` của đá `disabled`, đá thấp hơn chỗ đặt ≥ 3 m.
  - `t_seal1_reveal`: hold wave cụm 1 → sau 2 s đá về đúng cao độ, va chạm bật, `altar.lit_count() == 1`, `forge_gate` socket 1 sáng, cửa rune đóng.
  - `t_seal3_gate`: khóa cụm 2, 3 → cửa rune `is_open`, `altar.boss_released`, `forge_gate.is_open`.
  - `t_cut_pause`: `camera_focus_enabled = true`, khóa cụm 1 → trong lúc phát `get_tree().paused` true và camera hiện tại là camera của director; sau ≤ 6 s (`create_timer(.., true)`) → `paused` false, camera hiện tại là camera của fake player (thêm 1 Camera3D con).
  - `t_cut_repause`: giữa cắt cảnh đặt `paused = false` → khung sau `paused` lại true.
  - `t_persist`: đặt `SaveManager` cleared cho 3 cọc cụm 1 (`mark_cleared`), dựng lại cảnh → đá đã trồi tức thì, `paused` không bật, `lit_count() == 1`, cửa rune đóng. Lưu / trả lại `progress_world/cleared_nodes` như `mountain_region_autotest`.
- [ ] **Step 2: Chạy** `-- director` → FAIL.
- [ ] **Step 3: Viết 2 component + `reveal` cho rune gate.**
- [ ] **Step 4: Chạy** `-- all` → mọi nhóm PASS.
- [ ] **Step 5: Commit** → `"Bộ điều phối 3 Ấn Ký: cắt cảnh, trụ bazan trồi, mở cửa"`.

### Task 9: Map ngoài trời – đặt 3 bệ ấn, đài, cổng; gỡ hệ cũ

**Files:**
- Modify: `tools/mountain_layout.gd`, `tools/mountain_gameplay.gd`, `tools/mountain_builder.gd` (`_build_stepping_stones` gắn `MountainRisingStones`)
- Regenerate: `levels/mountain/mountain_region.tscn`
- Modify: `tests/mountain_region_autotest.gd`

**Interfaces:**
- Consumes: mọi scene / class của Task 1–8.
- Produces hằng trong `mountain_layout.gd` (tọa độ XZ; y lấy từ địa hình bằng `BUILDER.p_at`; đây là vị trí khởi đầu – Task 11 xác nhận bằng ảnh):
  - `SEAL1_TREE := Vector2(61.0, -94.0)`, `SEAL1_TREE_YAW_DEG := -30.0` (hốc quay Tây Nam). Trong node `Seal1_Site` (vị trí + góc như cây): `AncientTree` (`entities/objects/trees/ancient_tree.tscn`, scale 1), `HollowVines` tại `(0.25, 0, 2.66)`, cọc `Seal1_Stake_A` (che bởi dây leo) tại `(0.25, -0.15, 1.86)`, `Seal1_Stake_B` / `_C` tại `(0.25 ∓ 2.6, 0, 4.8)`.
  - `SEAL2_CENTER := Vector2(-35.0, -118.0)`: `Seal2_Stake_A` tại tâm + `(-2.5, -1.5)` có `AshHeap` cùng chỗ; `_B` tâm + `(2.5, -1.5)`; `_C` tâm + `(0, 2.5)`.
  - `MAGMA_DOOR_POS := Vector2(-30.0, -123.0)`: `MagmaMineDoor` = `mountain_rune_gate.tscn` (không sources, `announce = false`, scale `(1.0, 1.0, 1.0)` – chỉnh cho kín lòng vòm), đặt trước `Portal_Magma3_South`.
  - `SEAL3_CENTER := Vector2(5.0, -149.0)`: `Seal3_Stake_A` tâm + `(0, -2.5)` dưới `ChainBell` (cùng gốc), `_B` tâm + `(-2.2, 1.5)`, `_C` tâm + `(2.2, 1.5)`.
  - `ALTAR_POS := Vector2(-5.0, -149.5)`, `ALTAR_SCALE := 0.6`.
  - `FORGE_GATE_POS := Vector2(70.0, -151.0)` (mặt trước quay Nam, thay vị trí `BOSS_PORTAL_POS`); `ForgeGateWalls` – StaticBody 2 hộp cao 10 m dày 1 m từ mép tường cánh ra quá mép vùng `NenDaiLoRen`: x 46…57 và 83…94 tại z −151.
  - `Chest_CalderaGold` dời tới `(80.0, -146.0)` (phía Nam tuyến cổng).
- Cụm cọc: `_resonance_stake(..., 6.0)` + `_link_stake_partners`, cọc A đặt `cover_source`.
- `SealDirector` (Gameplay/MainPuzzles): `seals` = [Seal1_Stake_A, Seal2_Stake_A, Seal3_Stake_A], `altar` = `SealAltar`, `reveals` = [`SteppingStones`, `MagmaMineDoor`, `ForgeGate`], `forge_gate` = `ForgeGate`.
- Gỡ: `ForgeResStake_1..3`, `CrystalSealRelay`, `MagmaSealRelay`, `GrandCalderaGate`, `MountainBossPortal` (+ `reward_gates` của Arena06 chỉ còn rương), `Hint_HoldResonanceSE`, `Hint_GrandGate`. Sửa chữ: `Hint_HubHammer` → `"Chân Núi Thông Đá: Nhấn [4] cầm Búa. Thắp 3 Ấn Ký trên núi để phá phong ấn và mở Cổng Đại Lò Rèn!"`; thêm `Hint_SealAltar` cạnh đài: `"Đài Phong Ấn: 3 Ấn Ký đang trói kẻ xâm lược. Mỗi bệ có 3 Cọc Cộng Hưởng – một cọc bị che, cần vũ khí khác để gỡ."`; `Hint_LavaParkour` giữ.

- [ ] **Step 1: Sửa test hỏng** – trong `tests/mountain_region_autotest.gd` thay đoạn 352–380 (ForgeResStake / relay / GrandCalderaGate) và 449–455 (MountainBossPortal), sửa dòng 202 (forecourt không còn GrandCalderaGate – kiểm `Portal_Magma3_East` còn sân phẳng ≥ 10 m phía Đông), thêm:
  - `t_region_nodes`: tồn tại `Seal1_Site/AncientTree`, `Seal1_Site/HollowVines`, 9 cọc `Seal<n>_Stake_<A|B|C>`, `AshHeap`, `ChainBell`, `SealAltar`, `ForgeGate`, `MagmaMineDoor`, `SealDirector`; không còn `GrandCalderaGate`, `ForgeResStake_1`, `CrystalSealRelay`, `MountainBossPortal`.
  - `t_cluster_reach`: 3 cọc mỗi cụm cách tâm cụm ≤ 3,5 m (1 cú giữ tụ lực bán kính 4,2 trúng cả 3); không cọc nào chồng va chạm với rễ cây (`intersect_shape` hộp cọc, loại trừ chính nó → không trúng thân `AncientTree`).
  - `t_seal_flow`: tắt `camera_focus_enabled`; đứng Foxy (cầm Sword) trước dây leo, gọi `on_tail_hit` 2 lần → cleared; Hammer + hold wave cụm 1 → `SteppingStones` va chạm bật; tương tự Fan / cụm 2 → `MagmaMineDoor.is_open`; Gun / cụm 3 → `ForgeGate.is_open`.
  - `t_forge_gate_sealed`: khi cổng khóa, bắn ray ngang tại y = mặt đất + 0,6 và + 1,6 từ `(x, y, -149)` tới `(x, y, -153)` với x từ 50 tới 90 bước 0,5 → mọi tia đều trúng (cửa đóng, tường, cánh, tường vô hình); sau `reveal(true)` tia tại x = 70 không trúng.
  - `t_magma_door_blocks`: khi chưa ấn 2, ray từ `(-30, y+1, -120)` tới `(-30, y+1, -126)` trúng cửa.
- [ ] **Step 2: Chạy** `& $GODOT --headless --fixed-fps 60 --path . --script res://tests/mountain_region_autotest.gd` → các mục mới FAIL.
- [ ] **Step 3: Sửa builder** theo Interfaces; dựng lại `& $GODOT --path . -s tools/build_mountain.gd --quit`.
- [ ] **Step 4: Chạy lại** region autotest → PASS (ghi rõ mục FAIL có sẵn từ trước, nếu có, và không thêm FAIL mới); `-- all` của `mountain_seals_autotest` vẫn PASS.
- [ ] **Step 5: Commit** – builder, layout, test, `mountain_region.tscn` (+ `.res` / `.scn` nếu builder ghi lại) → `"Map Núi: 3 bệ ấn ngoài trời, Đài Phong Ấn, Cổng Đại Lò Rèn"`.

### Task 10: Hang – thay 2 phòng cọc bằng câu đố khác

**Files:**
- Modify: `tools/mountain_caves_builder.gd`
- Regenerate: `levels/mountain/mountain_caves.tscn`
- Modify: `tests/mountain_caves_autotest.gd`

**Interfaces:**
- Lõi Cộng Hưởng (Cave2): bỏ `Hint_CoreResonance` cũ, `CoreResStake_1..3`; thêm `CoreBeamEmitter` (`crystal_reflector_pillar.tscn`, `is_emitter = true`, `beam_angle_deg = 180`, `step_angle_deg = 45`) tại `_p(30.5, -82.0, 0.10)`, `CoreBeamReflector` (`beam_angle_deg = 90`) tại `_p(39.5, -82.0, 0.10)`, `CoreBeamReceiver` (`crystal_receiver_pedestal.tscn`) tại `_p(39.5, -74.0, 0.10)`. Lời giải: emitter 2 nhát Búa → 270 (Đông), reflector 2 nhát → 180 (Nam). `CoreExitRuneGate.sources = [CoreBeamReceiver]`; `Chest_ResonanceCore` dời `_p(44.0, -84.5)`, mở bởi receiver, gợi ý khóa `"Xoay 2 trụ pha lê bằng Búa dẫn tia sáng vào Bệ Thu!"`; `Hint_CoreBeam` tại `_p(27.0, -73.0)`: `"Lõi Cộng Hưởng: Đập Búa xoay trụ phát và trụ phản chiếu, dẫn tia sáng vào Bệ Thu để mở cổng ra!"`.
- Lõi Nhiệt Đỉnh (Cave3): bỏ `Hint_MagmaCore`, `MagmaCoreStake_1..3`; thêm 3 `entities/objects/desert/wind_flame_brazier.tscn`: `CoreFlame_Source` (`start_lit = true`, `linked_target` → `CoreFlame_ForgeA`) tại `_p(150.5, -96.0)`, `CoreFlame_ForgeA` (`linked_target` → `CoreFlame_ForgeB`) tại `_p(155.0, -99.5)`, `CoreFlame_ForgeB` tại `_p(159.5, -96.0)`. `MagmaExitRuneGate.sources = [ForgeA, ForgeB]`; `Chest_MagmaCore` mở bởi [ForgeA, ForgeB], gợi ý `"Thổi Quạt truyền lửa sang 2 lò rèn!"`; `Hint_CoreFlame` tại `_p(149.0, -95.5)`: `"Lõi Nhiệt Đỉnh: Đứng cạnh lò đang cháy, thổi Quạt truyền lửa sang lò rèn kế bên – thắp đủ 2 lò để mở cổng ra!"`.
- Giữ mọi câu đố khác trong hang.

- [ ] **Step 1: Sửa test hỏng** – trong `tests/mountain_caves_autotest.gd` thay đoạn 636–647 và 660–746 (cọc) bằng: `t_core_beam` (gọi `on_tail_hit` Búa 2 lần emitter + 2 lần reflector, chờ 1 s → receiver `is_on`, `CoreExitRuneGate.is_open`, rương mở khóa); `t_core_flame` (`apply_wind_impulse` lên Source → ForgeA cháy; lên ForgeA → ForgeB cháy; `MagmaExitRuneGate.is_open`). Xóa đoạn 850–871 (relay sang map ngoài – không còn). Thêm `t_no_cave_stakes`: cả scene hang không còn node nào thuộc group `resonance_stake`.
- [ ] **Step 2: Chạy** `& $GODOT --headless --fixed-fps 60 --path . --script res://tests/mountain_caves_autotest.gd` → mục mới FAIL.
- [ ] **Step 3: Sửa builder; dựng lại** `& $GODOT --path . -s tools/build_mountain_caves.gd --quit`.
- [ ] **Step 4: Chạy lại** caves autotest → mục mới PASS, không thêm FAIL so với số đã ghi ở Task 2.
- [ ] **Step 5: Commit** → `"Hang Núi: thay phòng cọc bằng tia pha lê + thổi lửa lò rèn"`.

### Task 11: Ảnh kiểm tra 4 khu, dọn model cũ, tài liệu

**Files:**
- Create: `tools/capture_mountain_seal_sites.gd` (SceneTree, cần renderer)
- Delete: `assets/models/mountain/mountain_moss_shroud/` (đã thay bằng dây leo hốc cây; kiểm `grep -r mountain_moss_shroud` không còn tham chiếu)
- Modify: `CLAUDE.md` (mục mới "Map Núi – 3 Ấn Ký" ngắn: vị trí 3 bệ, vật che + vũ khí, director, cổng, lệnh test)

**Interfaces:**
- `capture_mountain_seal_sites.gd`: nạp `mountain_region.tscn`, tắt HUD, với mỗi khu `[Seal1, Seal2, Seal3+Altar, ForgeGate]` đặt Camera3D ở `tâm + Vector3(0, 13, 15)` nhìn tâm (góc camera game), chờ 20 khung, lưu `get_viewport().get_texture().get_image().save_png(<thư mục tham số>/<khu>.png)`; chụp thêm Ấn 3 sau `reveal(true)` để thấy cổng mở. Lệnh: `& $GODOT --path . -s tools/capture_mountain_seal_sites.gd -- <thư mục>`.

- [ ] **Step 1: Viết tool chụp, chạy** ra thư mục scratchpad; xem từng ảnh: cây không che cọc trước camera, cụm cọc nằm gọn trên thềm, đài không lấn lối đi, chuông không che Foxy, cổng chắn kín bề ngang nền lò rèn.
- [ ] **Step 2: Nếu ảnh lộ vấn đề** (rễ cây đè lối dốc, đài lấn đường, …) chỉnh hằng trong `mountain_layout.gd`, dựng lại, chạy lại region autotest và chụp lại.
- [ ] **Step 3: Gửi ảnh cho người dùng duyệt** (SendUserFile) trước khi commit bước cuối.
- [ ] **Step 4: Xóa model rêu cũ, cập nhật CLAUDE.md**; chạy cả 3 autotest (`mountain_seals_autotest -- all`, region, caves).
- [ ] **Step 5: Commit** → `"Map Núi 3 Ấn Ký: tool chụp kiểm tra, tài liệu, dọn model cũ"`.
