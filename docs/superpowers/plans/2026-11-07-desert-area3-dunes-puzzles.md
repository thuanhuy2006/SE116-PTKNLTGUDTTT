# Desert Area 3 (Sand Dunes) Puzzles Implementation Plan

> **For agentic workers:** REQUIRED: Follow the user-selected execution approach (subagent-driven or inline) to implement this plan. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Thêm hệ thống giải đố (Puzzle Tầng 1: đẩy khối đá 1 ô & 2 ô vừa mở cổng vừa nối bậc nhảy lên mái nhà Khu 2 lấy rương ẩn; Puzzle Tầng 3: đứng trên bục áp lực bắn Súng dội 90° qua 2 trụ phản xạ kết hợp dùng Quạt thổi đụn cát; đại tu Cánh Đông thành thung lũng phế tích trang trí) vào Khu vực 3 – Cồn Cát (`R03_ConCat`) trong `levels/desert/desert_region.tscn` với đồ họa `LowPolyKit` sa mạc chỉnh chu.

**Architecture:** Xây dựng bộ component puzzle độc lập theo phong cách sa mạc bằng `LowPolyKit` (`DesertStepBlock`, `DesertSocketPlate`, `DesertResetPedestal`, `BlowableSandPile`, `DesertReflectorBlock`) và nâng cấp trực quan cho `PlatePopupTarget` (thay thế hoàn toàn các khối `BoxMesh`/`CylinderMesh` thô sơ bằng phiến đá sa thạch vát cạnh, viền vàng cổ đại, cổ tự phát sáng và trụ obelisk bia ngắm). Mở rộng `GunBullet` hỗ trợ dội tia 90° qua `DesertReflectorBlock` và dừng khi gặp vật cản đá, điều chỉnh auto-aim của `Foxy3D` để không tự xoay lệch vào khối đẩy puzzle, và cập nhật `levels/desert/desert_region.tscn` bằng script patch chính xác mà không làm mất thay đổi thủ công trên `Terrain` GridMap.

**Tech Stack:** Godot 4.6 (GDScript), `LowPolyKit` (`res://entities/objects/desert/low_poly_kit.gd`), `desert_foliage.gdshader`, Gut / SceneTree headless test scripts.

**Spec:** `docs/superpowers/specs/2026-11-07-desert-area3-dunes-puzzles-design.md`

---

## Global Constraints

- **Không chạy lại `tools/desert_region_builder.gd`:** File `levels/desert/desert_region.tscn` đã được chỉnh sửa thủ công trong Godot Editor (thêm cầu thang trong `Terrain` GridMap và đổi `Player` sang `Foxy3D`). Mọi cập nhật vào `levels/desert/desert_region.tscn` phải thực hiện qua script patch chọn lọc (`tools/patch_desert_area3.gd`).
- **Không di dời nhà ở Khu 2 (`R02_ThungLungLang`):** Giữ nguyên vị trí `House_UpperNorth_3F_Tower` tại `(41, 7, 109)` và `House_UpperWest_2F` tại `(41, 7, 119)` cùng `VillageRoofSecretChest` tại `(42.88, 12.72, 118.22)`.
- **Đồ họa sa mạc chỉnh chu (`LowPolyKit`):** Tuyệt đối không dùng `BoxMesh`/`CylinderMesh` nguyên bản cho các vật thể mới hoặc `PlatePopupTarget`. Tất cả phải được tạo bằng `LowPolyKit` với bảng màu sa thạch ấm, viền đồng/vàng cổ đại, và tinh thể/cổ tự ngọc lam phát sáng.
- **Quy ước ngôn ngữ (`CLAUDE.md`):** Toàn bộ comment giải thích trong code viết bằng tiếng Việt; tên biến, hàm, class, node viết bằng tiếng Anh.

## Review Focus

- **Accuracy:** Kiểm tra tọa độ lưới (`CELL = 2.0`, công thức tâm ô `world_x = cx * 2.0 + 1.0`, `world_z = cz * 2.0 + 1.0`) trên Tầng 1 (`y = 9.0 m`) và Tầng 3 (`y = 17.0 m`) để đảm bảo lộ trình đẩy đá Sokoban và đường đạn dội chữ U hoạt động chính xác 100%.
- **Physics & Collision Layers:**
  - Các khối đá (`DesertStepBlock`, `DesertReflectorBlock`, `DuneGridBlocker`, `BlowableSandPile`) phải có `collision_layer = 1 | 4` (vừa chặn nhân vật/khối đá khác ở layer 1, vừa nhận đòn vũ khí/đạn ở layer 4).
  - `GunBullet` (`Area3D` với `collision_mask = 5`) phải kiểm tra va chạm với khối chặn (`DuneGridBlocker` / tường) để dừng đạn, và kiểm tra cổng vào của `DesertReflectorBlock` để đổi hướng 90° mà không tự hủy.
  - `Foxy3D.aim_at_nearest_enemy()` không được tự xoay người về phía các khối đá `tail_hittable` không phải kẻ địch khi bấm bắn Súng trên bục áp lực.

---

### Task 1: Nâng cấp đồ họa sa mạc `LowPolyKit` cho `PlatePopupTarget` và hỗ trợ hướng ngắm trên bục

**Files:**
- Modify: `components/puzzle/plate_popup_target.gd`
- Modify: `tests/test_gun_gate_and_hammer_geyser.gd`

**Interfaces:**
- `PlatePopupTarget.ensure_desert_visuals() -> void`: Tự động thay thế `BoxMesh`/`CylinderMesh` thô sơ trong `PlateMesh` và `TargetBody/TargetMesh` bằng mô hình điêu khắc sa thạch `LowPolyKit` (bệ đá vát cạnh chữ bát giác/vuông khắc rãnh cổ tự, trụ obelisk sa thạch trồi lên kèm phù điêu mắt thần & vòng tròn đồng/ngọc lam ở tâm ngắm `y = 1.25 m`).
- `PlatePopupTarget.update_visual_state() -> void`: Đổi màu phát sáng của cổ tự trên bệ đá và đường dẫn năng lượng khi người chơi đứng lên bục (`_plate_occupied`) hoặc khi bia đã bị bắn trúng (`_solved`).

- [ ] **Step 1: Viết bổ sung kiểm thử đồ họa sa mạc cho `PlatePopupTarget` trong `tests/test_gun_gate_and_hammer_geyser.gd`**

Thêm kiểm tra trong `tests/test_gun_gate_and_hammer_geyser.gd` (cuối hàm `_test_gun_plate_popup_gate`) xác nhận `PlatePopupTarget` tự động khởi tạo cụm đồ họa `DesertPlateVisuals` và `DesertTargetVisuals` sử dụng shader sa mạc khi đưa vào scene tree:

```gdscript
	# Kiểm tra đồ họa sa mạc chỉnh chu đã được tạo trên PlatePopupTarget
	var desert_plate_vis := puzzle.get_node_or_null("PlateArea/DesertPlateVisuals")
	var desert_target_vis := puzzle.get_node_or_null("TargetBody/DesertTargetVisuals")
	_check(desert_plate_vis != null and desert_plate_vis.get_child_count() >= 4,
		"PlatePopupTarget tạo cụm đồ họa bệ đá sa mạc chi tiết (DesertPlateVisuals)")
	_check(desert_target_vis != null and desert_target_vis.get_child_count() >= 4,
		"PlatePopupTarget tạo cụm đồ họa trụ bia ngắm obelisk sa mạc (DesertTargetVisuals)")
```

- [ ] **Step 2: Chạy test để xác nhận test mới fail**

Run:
```powershell
godot --headless --path . -s tests/test_gun_gate_and_hammer_geyser.gd
```
Expected: `FAIL: PlatePopupTarget tạo cụm đồ họa bệ đá sa mạc chi tiết (DesertPlateVisuals)`

- [ ] **Step 3: Triển khai đồ họa `LowPolyKit` trong `components/puzzle/plate_popup_target.gd`**

Cập nhật `components/puzzle/plate_popup_target.gd`:
- Nạp `const _KIT := preload("res://entities/objects/desert/low_poly_kit.gd")` và `const _SHADER := preload("res://assets/shaders/desert_foliage.gdshader")`.
- Trong `_ready()`, gọi `ensure_desert_visuals()` và `update_visual_state()`.
- Trong `_on_plate_body_entered()`, `_on_plate_body_exited()`, và `_on_target_hit()`, gọi `update_visual_state()`.
- Hàm `ensure_desert_visuals()`:
  - Ẩn `PlateArea/PlateMesh` (nếu là mesh đơn giản) và tạo node con `PlateArea/DesertPlateVisuals` (`Node3D`) gồm:
    - Đế sa thạch vát cạnh bậc dưới (`_KIT.box(Vector3(2.2, 0.10, 2.2), sandstone_dark, 0.03, 701)` tại `y = 0.05`).
    - Phiến đá trung tâm khắc chìm (`_KIT.box(Vector3(1.75, 0.14, 1.75), sandstone_light, 0.02, 702)` tại `y = 0.10`).
    - 4 trụ góc viền đồng cổ đại (`_KIT.box(Vector3(0.28, 0.18, 0.28), bronze_col, 0.02, 703 + i)` ở 4 góc `(±0.85, 0.09, ±0.85)`).
    - Vòng cổ tự phát sáng ở mặt trên (`_KIT.cyl(0.55, 0.62, 0.16, 8, rune_col, 0.0, 710)` + 2 thanh chữ thập cổ tự `_KIT.box(...)` lưu vào mảng `_rune_meshes` để đổi màu giữa trạng thái nghỉ / đang đứng / đã giải).
  - Ẩn `TargetBody/TargetMesh` (nếu là mesh đơn giản) và tạo node con `TargetBody/DesertTargetVisuals` (`Node3D`) gồm:
    - Chân đế obelisk sa thạch (`_KIT.box(Vector3(1.15, 0.45, 1.15), sandstone_dark, 0.03, 720)` tại `y = 0.225`).
    - Thân trụ obelisk thuôn lên (`_KIT.cyl(0.36, 0.48, 1.75, 8, sandstone_light, 0.03, 721)` tại `y = 1.05`).
    - Đỉnh chóp kim tự tháp nhỏ (`_KIT.cone(0.38, 0.42, 4, bronze_col, 0.02, 722)` tại `y = 2.12`, xoay `PI * 0.25`).
    - Phù điêu bia ngắm Mặt Trời / Mắt Thần ở cao độ `y = 1.25 m` (khớp với tâm bắn của đạn Súng): đĩa viền đồng (`_KIT.cyl(0.52, 0.52, 0.26, 12, bronze_col, 0.01, 723)` xoay dựng đứng `rotation.x = PI * 0.5`), vòng ngọc lam (`_KIT.cyl(0.34, 0.34, 0.30, 12, rune_col, 0.0, 724)` dựng đứng), và hồng tâm vàng rực (`_KIT.cyl(0.16, 0.16, 0.34, 10, gold_col, 0.0, 725)` dựng đứng).

- [ ] **Step 4: Chạy lại test để xác nhận PASS**

Run:
```powershell
godot --headless --path . -s tests/test_gun_gate_and_hammer_geyser.gd
```
Expected: Tất cả kiểm thử trong `test_gun_gate_and_hammer_geyser.gd` đều `PASS (0 thất bại)`.

---

### Task 2: Xây dựng bộ cơ chế Puzzle Tầng 1 (`DesertStepBlock`, `DesertSocketPlate`, `DesertResetPedestal`)

**Files:**
- Create: `components/puzzle/desert_step_block.gd`
- Create: `components/puzzle/desert_socket_plate.gd`
- Create: `components/puzzle/desert_reset_pedestal.gd`
- Create: `tests/test_desert_area3_puzzles.gd`

**Interfaces:**
- `DesertStepBlock` (`AnimatableBody3D`, `class_name DesertStepBlock`):
  - `@export var height_cells: int = 1` (`1` tương ứng cao `2.0 m`, `2` tương ứng cao `4.0 m`).
  - `@export var step_size: float = 2.0`, `@export var move_duration: float = 0.22`.
  - Thuộc nhóm `"tail_hittable"` và `"desert_step_block"`, `collision_layer = 1 | 4`, `collision_mask = 1`.
  - `on_tail_hit(source: Node3D) -> void`: Đẩy khối đi đúng 1 ô (`2.0 m`) theo hướng trục X hoặc Z rời xa `source` nếu ô đích không bị cản (kiểm tra bằng `PhysicsRayQueryParameters3D` ở cả cao độ chân khối `+0.5 m` và giữa khối `+1.5 m`) và có sàn đỡ bên dưới (`y - 0.5 m` tại tâm ô đích có va chạm layer 1).
  - `reset_to_spawn() -> void`: Đưa khối về vị trí `spawn_global_position` ban đầu.
- `DesertSocketPlate` (`Area3D`, `class_name DesertSocketPlate`):
  - `@export var required_height_cells: int = 1` (`1` cho ổ 1 ô, `2` cho ổ 2 ô).
  - `@export var linked_gate: NodePath`, `@export var sibling_sockets: Array[NodePath] = []`.
  - `signal state_changed(occupied: bool)`
  - `is_satisfied() -> bool`: Trả về `true` khi có một `DesertStepBlock` có `height_cells == required_height_cells` đang nằm trong phạm vi tâm ổ (`horizontal_dist <= 0.65 m` và khối đã dừng trượt). Khi bản thân và tất cả `sibling_sockets` đều `is_satisfied()`, tự động gọi `linked_gate.open()`.
- `DesertResetPedestal` (`StaticBody3D`, `class_name DesertResetPedestal`):
  - `@export var target_nodes: Array[NodePath] = []`
  - Thuộc nhóm `"tail_hittable"`, `collision_layer = 1 | 4`.
  - `on_tail_hit(_source: Node3D) -> void`: Gọi `reset_to_spawn()` trên tất cả node trong `target_nodes` và nháy sáng viên ngọc hổ phách trên đỉnh trụ.

- [ ] **Step 1: Tạo file test `tests/test_desert_area3_puzzles.gd` kiểm tra Puzzle Tầng 1**

Viết `tests/test_desert_area3_puzzles.gd` kiểm tra:
1. `DesertStepBlock` tạo đúng chiều cao va chạm và đồ họa `LowPolyKit` (`2.0 m` khi `height_cells = 1`, `4.0 m` khi `height_cells = 2`).
2. Khi đánh `on_tail_hit()`, khối dịch chuyển đúng `2.0 m` theo trục lưới và dừng lại nếu phía trước có vật cản.
3. `DesertSocketPlate` chỉ báo `is_satisfied() == true` khi khối có đúng `height_cells == required_height_cells` đặt lên (đặt khối 1 ô vào ổ 2 ô sẽ không kích hoạt).
4. Khi cả 2 ổ (`required_height_cells = 1` và `required_height_cells = 2`) đều có đúng khối tương ứng, `RootGate` liên kết sẽ mở (`_is_open == true`).
5. Khi đánh vào `DesertResetPedestal`, cả hai khối lập tức quay về vị trí xuất phát ban đầu.

- [ ] **Step 2: Chạy test để xác nhận fail (chưa có các script component)**

Run:
```powershell
godot --headless --path . -s tests/test_desert_area3_puzzles.gd
```
Expected: Lỗi preload do chưa tồn tại `desert_step_block.gd`, `desert_socket_plate.gd`, `desert_reset_pedestal.gd`.

- [ ] **Step 3: Viết `components/puzzle/desert_step_block.gd`, `components/puzzle/desert_socket_plate.gd`, và `components/puzzle/desert_reset_pedestal.gd`**

Triển khai 3 file với đồ họa `LowPolyKit`:
- `DesertStepBlock`:
  - Tự động tạo `CollisionShape3D` (`BoxShape3D` kích thước `Vector3(1.85, height_cells * 2.0, 1.85)` đặt tâm tại `y = height_cells * 1.0`).
  - Tạo cụm đồ họa `Visuals` bằng `LowPolyKit`:
    - Với `height_cells = 1` (`2.0 m`): Đế đá vát cạnh (`1.92 x 0.25 x 1.92`), thân sa thạch chạm khắc (`1.80 x 1.50 x 1.80`), nắp đá phẳng để đứng nhảy (`1.92 x 0.25 x 1.92`), kèm **1 vạch phù điêu vàng/ngọc lam** trên cả 4 mặt bên.
    - Với `height_cells = 2` (`4.0 m`): Trụ đá 2 tầng xếp chồng (`tầng dưới 1.90m`, đai đồng ở giữa `y = 2.0m`, `tầng trên 1.90m`, nắp đá phẳng ở đỉnh `y = 4.0m`), kèm **2 vạch phù điêu vàng/ngọc lam song song** trên cả 4 mặt bên để người chơi dễ dàng phân biệt khối 1 ô và khối 2 ô.
  - Hỗ trợ `complete_slide_instantly()` hoặc tự động hoàn tất dịch chuyển để cả gameplay thực tế (Tween `0.22s`) và headless test đều mượt mà.
- `DesertSocketPlate`:
  - Tự động tạo `CollisionShape3D` (`BoxShape3D` `Vector3(1.8, 0.6, 1.8)` tại `y = 0.3`) và cụm đồ họa `Visuals` bằng `LowPolyKit`: khung viền đá sa thạch âm sàn (`2.15 x 0.12 x 2.15`), lòng ổ đá sẫm màu, và **1 hoặc 2 vòng cổ tự ngọc lam/vàng** tương ứng với `required_height_cells`.
  - Kiểm tra trong `_physics_process` cũng như qua hàm `evaluate_socket()` để phát hiện `DesertStepBlock` khớp chiều cao và kích hoạt cổng khi tất cả `sibling_sockets` đều thỏa mãn.
- `DesertResetPedestal`:
  - Tự động tạo `CollisionShape3D` (`CylinderShape3D` bán kính `0.55`, cao `1.5`) và đồ họa `LowPolyKit`: chân đế bát giác sa thạch, cột đá khía rãnh, bệ đỡ vàng cổ đại, và viên tinh thể hổ phách 2 chóp (`_KIT.cone` ghép đôi) ở đỉnh `y = 1.35 m`.

- [ ] **Step 4: Chạy lại test để xác nhận PASS**

Run:
```powershell
godot --headless --path . -s tests/test_desert_area3_puzzles.gd
```
Expected: Tất cả kiểm thử Tầng 1 trong `test_desert_area3_puzzles.gd` đều `PASS`.

---

### Task 3: Xây dựng bộ cơ chế Puzzle Tầng 3 (`BlowableSandPile`, `DesertReflectorBlock`, dội đạn 90° trong `GunBullet` và sửa Auto-Aim trong `Foxy3D`)

**Files:**
- Create: `components/puzzle/blowable_sand_pile.gd`
- Create: `components/puzzle/desert_reflector_block.gd`
- Modify: `entities/player_3d/gun_bullet.gd`
- Modify: `entities/player_3d/foxy_3d.gd`
- Modify: `tests/test_desert_area3_puzzles.gd`

**Interfaces:**
- `BlowableSandPile` (`StaticBody3D`, `class_name BlowableSandPile`):
  - Thuộc nhóm `"tail_hittable"` và `"wind_pushable"`, `collision_layer = 1 | 4`, `collision_mask = 0`.
  - Đồ họa `LowPolyKit`: 3 lớp cồn cát xếp tầng mềm mại + các viên sỏi sa thạch nhỏ xung quanh.
  - `apply_wind_impulse(_velocity: Vector3) -> void`: Được gọi tự động bởi `FanWindWave` hoặc `FanTornado` khi luồng gió Quạt chạm vào -> gọi `blow_away()`.
  - `on_tail_hit(source: Node3D) -> void`: Nếu `source` có `current_weapon == &"Fan"`, gọi `blow_away()`. Nếu dùng vũ khí khác (Tay không, Búa, Súng), chỉ rung nhẹ chứ không tan biến.
  - `blow_away() -> void`: Tắt ngay `collision_layer = 0` (để giải phóng ô lưới cho khối đá trượt qua), chạy hiệu ứng bung hạt cát và thu nhỏ biến mất.
  - `reset_to_spawn() -> void`: Khôi phục lại đụn cát nếu người chơi bấm Reset (hoặc giữ nguyên đã thổi tùy cấu hình `@export var restore_on_reset: bool = false`).
- `DesertReflectorBlock` (`AnimatableBody3D`, `class_name DesertReflectorBlock`):
  - Kế thừa hoặc dùng chung cơ chế đẩy từng ô (`2.0 m`) của `DesertStepBlock`, nhưng trên đỉnh khối (`cao 2.0 m`) gắn cụm **Gương Tinh Thể Phản Xạ 90° (`LowPolyKit`)**:
    - `@export_enum("SW", "ES", "NE", "WN") var mirror_variant: String = "SW"`:
      - `"SW"` (Nam `+Z` ↔ Tây `-X`): Cổng mở ở mặt Nam (`Vector3(0, 0, 1)`) và mặt Tây (`Vector3(-1, 0, 0)`).
        - Đạn bay hướng Bắc (`Vector3(0, 0, -1)`) đi vào từ cổng Nam -> dội sang hướng Tây (`Vector3(-1, 0, 0)`).
        - Đạn bay hướng Đông (`Vector3(1, 0, 0)`) đi vào từ cổng Tây -> dội sang hướng Nam (`Vector3(0, 0, 1)`).
      - `"ES"` (Đông `+X` ↔ Nam `+Z`): Cổng mở ở mặt Đông (`Vector3(1, 0, 0)`) và mặt Nam (`Vector3(0, 0, 1)`).
        - Đạn bay hướng Tây (`Vector3(-1, 0, 0)`) đi vào từ cổng Đông -> dội sang hướng Nam (`Vector3(0, 0, 1)`).
        - Đạn bay hướng Bắc (`Vector3(0, 0, -1)`) đi vào từ cổng Nam -> dội sang hướng Đông (`Vector3(1, 0, 0)`).
      - Hỗ trợ đầy đủ cả `"NE"` và `"WN"` theo cùng quy tắc 2 cổng vuông góc.
    - `try_reflect_bullet(in_dir: Vector3) -> Vector3`: Nếu `in_dir` đi vào đúng 1 trong 2 cổng mở (dot product với hướng pháp tuyến cổng `< -0.7`), trả về vector hướng ra vuông góc đã chuẩn hóa; ngược lại trả về `Vector3.ZERO` (đạn đập vào lưng trụ và bị chặn).
    - `on_tail_hit(source: Node3D) -> void`: Nếu `source` là `GunBullet` (hoặc đòn đánh từ xa của Súng), **không** đẩy khối; chỉ đẩy khối 1 ô khi `source` là người chơi đánh cận chiến/vũ khí đẩy.
- `GunBullet` (`entities/player_3d/gun_bullet.gd`):
  - Lưu `_last_reflector: Node3D = null` để tránh dội lặp 2 lần trên cùng 1 trụ phản xạ.
  - Khi chạm `body` là `DesertReflectorBlock`:
    - Gọi `var out_dir: Vector3 = body.try_reflect_bullet(direction)`.
    - Nếu `out_dir != Vector3.ZERO`: đặt `global_position = Vector3(body.global_position.x, global_position.y, body.global_position.z) + out_dir * 0.65`, cập nhật `direction = out_dir`, đặt lại `_traveled = 0.0` (tối đa 4 lần dội `_bounce_count < 4`), và phát tia lửa ngọc lam tại gương!
    - Nếu `out_dir == Vector3.ZERO` (bắn vào mặt lưng trụ): hủy viên đạn (`_Despawn()`).
  - Khi chạm `body` là vật cản tĩnh trên đường đạn (`body is StaticBody3D` hoặc thuộc nhóm `"bullet_blocker"`, không phải người chơi và không phải mục tiêu bắn): hủy viên đạn (`_Despawn()`) để đạn không xuyên tường đá!
- `Foxy3D` (`entities/player_3d/foxy_3d.gd`):
  - Trong `aim_at_nearest_enemy()`, không tự xoay hướng ngắm vào các vật thể `tail_hittable` mang tính chất khối đẩy/đụn cát (`DesertStepBlock`, `DesertReflectorBlock`, `BlowableSandPile`, `DesertResetPedestal`) hoặc mục tiêu bị khuất sau tường chặn, để khi đứng trên bục áp lực và hướng mặt về phía Bắc bấm bắn, Foxy bắn thẳng vào lộ trình gương phản xạ.

- [ ] **Step 1: Bổ sung các bài kiểm thử Puzzle Tầng 3 vào `tests/test_desert_area3_puzzles.gd`**

Thêm các test case vào `tests/test_desert_area3_puzzles.gd`:
1. `BlowableSandPile` chặn đường trượt của khối đá khi chưa thổi; sau khi nhận `apply_wind_impulse()` từ Quạt, `BlowableSandPile` tắt va chạm và khối đá trượt qua được ô đó.
2. `DesertReflectorBlock` (`"SW"` và `"ES"`):
   - Trả về đúng vector dội 90° khi đạn bay vào cổng mở (`(0,0,-1)` -> `(-1,0,0)` trên `"SW"`, và `(-1,0,0)` -> `(0,0,1)` trên `"ES"`).
   - Trả về `Vector3.ZERO` khi đạn bắn vào mặt lưng.
3. Mô phỏng trọn vẹn bài toán Tầng 3:
   - Đặt `PlatePopupTarget` có bục tại `(57, 17, 65)` và bia tại `(45, 17, 65)`, ở giữa `(51, 17, 65)` có khối đá chặn `DuneShotBlocker`.
   - Khi bắn thẳng từ `(57, 17, 65)` sang `(-1, 0, 0)`, `GunBullet` bị `DuneShotBlocker` chặn lại, cổng không mở.
   - Đặt `Reflector_SW` tại `(57, 17, 59)` và `Reflector_ES` tại `(45, 17, 59)`, người chơi đứng trên bục `(57, 17, 65)` bắn về hướng Bắc `(0, 0, -1)`: viên đạn `GunBullet` bay tới `Reflector_SW` -> dội sang Tây tới `Reflector_ES` -> dội sang Nam trúng `TargetBody` tại `(45, 17, 65)` -> mở cổng!

- [ ] **Step 2: Chạy test để xác nhận test mới fail**

Run:
```powershell
godot --headless --path . -s tests/test_desert_area3_puzzles.gd
```
Expected: Fail do chưa có `blowable_sand_pile.gd`, `desert_reflector_block.gd` và logic dội đạn trong `gun_bullet.gd`.

- [ ] **Step 3: Triển khai `blowable_sand_pile.gd`, `desert_reflector_block.gd`, cập nhật `gun_bullet.gd` và `foxy_3d.gd`**

- Viết `components/puzzle/blowable_sand_pile.gd` với đồ họa cồn cát xếp lớp `LowPolyKit`, hỗ trợ `apply_wind_impulse()` và `on_tail_hit()` với vũ khí Quạt (`&"Fan"`).
- Viết `components/puzzle/desert_reflector_block.gd` với đồ họa trụ đá sa thạch có khe dẫn sáng chữ L và tấm gương tinh thể ngọc lam đặt chéo 45° ở độ cao `y = 1.25 m` (khớp tầm bay của `GunBullet`).
- Cập nhật `entities/player_3d/gun_bullet.gd` để xử lý dội đạn 90° qua `DesertReflectorBlock`, chặn đạn khi gặp tường/vật cản (`bullet_blocker`), và không truyền `source = self` làm dịch chuyển khối phản xạ.
- Cập nhật `entities/player_3d/foxy_3d.gd` (`find_enemies_in_sphere` / `aim_at_nearest_enemy`) để bỏ qua các vật thể trong nhóm `"no_gun_auto_aim"` (gán nhóm `"no_gun_auto_aim"` cho `DesertStepBlock`, `DesertReflectorBlock`, `BlowableSandPile`, `DesertResetPedestal`) và kiểm tra tia nhìn không bị tường chặn khi nhắm tự động vào mục tiêu không phải kẻ địch.

- [ ] **Step 4: Chạy lại cả 2 bộ test để xác nhận PASS**

Run:
```powershell
godot --headless --path . -s tests/test_desert_area3_puzzles.gd
godot --headless --path . -s tests/test_gun_gate_and_hammer_geyser.gd
```
Expected: Cả 2 bộ test đều `PASS (0 thất bại)`.

---

### Task 4: Tích hợp toàn bộ Khu vực 3 (`R03_ConCat`) vào `levels/desert/desert_region.tscn` và cập nhật `desert_region_autotest.gd`

**Files:**
- Create: `tools/patch_desert_area3.gd`
- Modify: `levels/desert/desert_region.tscn`
- Modify: `tests/desert_region_autotest.gd`

**Interfaces & Scene Structure (`Regions/R03_ConCat`):**
- **Dọn dẹp node cũ trong `R03_ConCat` và `NavigationIndicators`:**
  - Xóa `DuneQuicksand_1`, `DuneQuicksand_2`, `DuneQuicksand_3` (để không cản mặt bằng giải đố và đấu trường).
  - Xóa `EastOneWayStepFence_1..4`, `EastDescentStartTorch_L`, `EastDescentStartTorch_R`, `WestAscentStartTorch_L`, `WestAscentStartTorch_R` (thay bằng cổng và bố cục mới).
  - Xóa `NavigationIndicators/BlueRoute_RiverToDunes` (tuyến chỉ đường cũ đi xuyên qua Cánh Đông).
- **Cánh Đông (`R03_ConCat/EastWingRuins`) – Thung lũng phế tích trang trí + chặn 2 đầu:**
  - Chặn đầu Nam-Đông (cầu thang từ bờ sông `x = 49..50, z = 44..49`, world `x = 97..101, z = 88..99`, `y = 7.0..9.0 m`) bằng cụm vách đá sa thạch `SandstoneBoulder`, cột đổ `RuinPillar`, hàng rào cổ `Fence_Long` và tường chặn vô hình `EastSouthBlocker` (`StaticBody3D`).
  - Chặn đầu Bắc-Đông (cầu thang lên sân Tháp Canh `x = 41..42, z = 19`, world `x = 82..86, z = 37..40`, `y = 21.0..23.0 m`) bằng cụm đá tảng, hàng rào cổ và tường chặn vô hình `EastNorthBlocker` (`StaticBody3D`).
  - Bố trí quần thể phế tích trang trí dọc thung lũng Cánh Đông (`x = 72..94, z = 42..96`): `RuinPillar`, `SandstonePillar`, `DesertSkull`, `TornTentSmall`, `CactusSaguaro`, `DeadTree`, `SandstoneBoulder`, `TorchSconce`.
- **Tầng 1 Cánh Tây (`R03_ConCat/Terrace1_BlockPuzzle`, `y = 9.0 m`):**
  - Cổng đá `DuneGate_T1` (`root_gate.tscn`, `stay_open = true`) tại `(40.0, 9.0, 89.2)` chặn cầu thang lên Tầng 2 (`x = 19..20, z = 43..44`) kèm 2 trụ đá chắn hai bên cầu thang để không lách qua mép.
  - 2 ổ đá đích (`DesertSocketPlate`) sát mép tường Nam-Tây:
    - `Socket_2Cell` (`required_height_cells = 2`) tại ô `(20, 50)` -> world `(41.0, 9.0, 101.0)`.
    - `Socket_1Cell` (`required_height_cells = 1`) tại ô `(21, 50)` -> world `(43.0, 9.0, 101.0)`.
  - Gờ đá bậc nhảy `RoofStepLedge` (`StaticBody3D` tạo bằng `LowPolyKit`) tại `(41.0, 11.0, 103.2)` (nhô cao tới `y = 13.8 m`) giúp nối mượt cú nhảy từ đỉnh `Block_2Cell` (`y = 13.0 m`) lên mái `House_UpperNorth_3F_Tower` (`y = 15.0 m`) rồi sang mái `House_UpperWest_2F` (`y = 13.0 m`) lấy `VillageRoofSecretChest`.
  - 2 khối đá đẩy (`DesertStepBlock`):
    - `Block_1Cell` (`height_cells = 1`) xuất phát tại ô `(24, 48)` -> world `(49.0, 9.0, 97.0)`.
    - `Block_2Cell` (`height_cells = 2`) xuất phát tại ô `(20, 46)` -> world `(41.0, 9.0, 93.0)`.
  - Vật cản cố định (`DuneGridBlocker`) tại `(22, 49)` -> `(45.0, 9.0, 99.0)` và `(19, 48)` -> `(39.0, 9.0, 97.0)`; đụn cát (`BlowableSandPile`) tại `(20, 48)` -> `(41.0, 9.0, 97.0)`.
  - Trụ Reset (`DesertResetPedestal`) tại `(49.0, 9.0, 101.5)` sát vách Nam để đặt lại 2 khối đá và đụn cát.
- **Tầng 2 Cánh Tây (Combat Arena 1, `y = 13.0 m`):**
  - Thêm 3 điểm spawn quái `MobSpawn_DuneTerrace1_1`, `MobSpawn_DuneTerrace1_2`, `MobSpawn_DuneTerrace1_3` (`Marker3D` tại `(42.0, 13.0, 79.0)`, `(50.0, 13.0, 77.0)`, `(56.0, 13.0, 81.0)`).
- **Tầng 3 Cánh Tây (`R03_ConCat/Terrace3_RicochetPuzzle`, `y = 17.0 m`):**
  - Cổng đá `DuneGate_T3` (`root_gate.tscn`, `stay_open = true`) tại `(40.0, 17.0, 57.2)` chặn cầu thang lên Tầng 4 (`x = 19..20, z = 27..28`).
  - Cụm `DuneGunPuzzle_T3` (`plate_popup_target.tscn`, `linked_gate = NodePath("../DuneGate_T3")`) đặt tại `(57.0, 17.0, 65.0)`:
    - `PlateArea` tại `(0, 0, 0)` -> world `(57.0, 17.0, 65.0)` (ô `28, 32`).
    - `TargetBody` có `hidden_offset = Vector3(-12.0, -2.6, 0.0)` và `popup_offset = Vector3(-12.0, 0.0, 0.0)` -> trồi lên tại world `(45.0, 17.0, 65.0)` (ô `22, 32`) khi người chơi đứng trên bục!
  - Các trụ đá sa thạch cố định (`DuneShotBlocker` / `DuneGridBlocker`, thuộc nhóm `"bullet_blocker"`) tại:
    - `(25, 32)` -> `(51.0, 17.0, 65.0)` và `(25, 31)` -> `(51.0, 17.0, 63.0)` (chặn hoàn toàn đường bắn thẳng từ bục sang bia ngắm).
    - `(26, 29)` -> `(53.0, 17.0, 59.0)` và `(21, 30)` -> `(43.0, 17.0, 61.0)` (trụ chặn định hướng lộ trình đẩy gương).
  - 2 đụn cát (`BlowableSandPile`) tại `(28, 29)` -> `(57.0, 17.0, 59.0)` và `(24, 29)` -> `(49.0, 17.0, 59.0)`.
  - 2 trụ phản xạ 90° (`DesertReflectorBlock`):
    - `Reflector_SW` (`mirror_variant = "SW"`) xuất phát tại ô `(28, 30)` -> `(57.0, 17.0, 61.0)` (thổi đụn cát ở `(28, 29)` rồi đẩy Bắc 1 ô vào `(28, 29)` -> `(57.0, 17.0, 59.0)`).
    - `Reflector_ES` (`mirror_variant = "ES"`) xuất phát tại ô `(22, 30)` -> `(45.0, 17.0, 61.0)` (đẩy Bắc 1 ô vào `(22, 29)` -> `(45.0, 17.0, 59.0)`).
  - Trụ Reset (`DesertResetPedestal`) tại `(61.0, 17.0, 67.0)` sát vách Đông-Nam Tầng 3.
- **Tầng 4 Cánh Tây (Combat Arena 2, `y = 21.0 m`):**
  - Thêm 3 điểm spawn quái `MobSpawn_DuneTerrace3_1`, `MobSpawn_DuneTerrace3_2`, `MobSpawn_DuneTerrace3_3` (`Marker3D` tại `(42.0, 21.0, 47.0)`, `(50.0, 21.0, 45.0)`, `(56.0, 21.0, 49.0)`).

- [ ] **Step 1: Cập nhật `tests/desert_region_autotest.gd` để kiểm tra cấu trúc mới của Khu vực 3**

Mở rộng `_check_dunes()` trong `tests/desert_region_autotest.gd` để kiểm tra:
- Tồn tại `Terrace1_BlockPuzzle` với `DuneGate_T1`, `Socket_1Cell`, `Socket_2Cell`, `Block_1Cell`, `Block_2Cell`, `RoofStepLedge`, `ResetPedestal_T1`.
- Tồn tại `Terrace3_RicochetPuzzle` với `DuneGate_T3`, `DuneGunPuzzle_T3`, `Reflector_SW`, `Reflector_ES`, `ResetPedestal_T3`.
- Tồn tại `EastWingRuins` với `EastSouthBlocker` và `EastNorthBlocker` chặn 2 đầu Cánh Đông.
- Đủ 3 `MobSpawn_DuneTerrace1_*` và 3 `MobSpawn_DuneTerrace3_*`.
- `VillageNorthGatePlateTarget` và `DuneGunPuzzle_T3` đều có đồ họa sa mạc `DesertPlateVisuals` và `DesertTargetVisuals`.

- [ ] **Step 2: Chạy `desert_region_autotest.gd` để xác nhận fail trước khi patch scene**

Run:
```powershell
godot --headless --path . -s tests/desert_region_autotest.gd
```
Expected: Fail ở các điều kiện kiểm tra Khu vực 3 (`R03_ConCat`).

- [ ] **Step 3: Viết và chạy `tools/patch_desert_area3.gd` để cập nhật `levels/desert/desert_region.tscn`**

Viết script `tools/patch_desert_area3.gd` (`extends SceneTree`):
- Nạp `res://levels/desert/desert_region.tscn`, chỉnh sửa node `Regions/R03_ConCat` và `NavigationIndicators` theo đúng thiết kế ở trên (giữ nguyên toàn bộ `Terrain` GridMap, `Player`, và các khu vực khác).
- Gán `owner = root` đệ quy cho tất cả các node mới tạo và lưu lại `res://levels/desert/desert_region.tscn` bằng `ResourceSaver.save()`.

Run:
```powershell
godot --headless --path . -s tools/patch_desert_area3.gd
```
Expected: In ra thông báo patch thành công và lưu `res://levels/desert/desert_region.tscn`.

- [ ] **Step 4: Chạy toàn bộ bộ kiểm thử tự động để xác nhận PASS 100%**

Run:
```powershell
godot --headless --path . -s tests/desert_region_autotest.gd
godot --headless --path . -s tests/test_desert_area3_puzzles.gd
godot --headless --path . -s tests/test_gun_gate_and_hammer_geyser.gd
```
Expected: Tất cả 3 bộ test đều chạy hoàn tất với `0 thất bại`.
