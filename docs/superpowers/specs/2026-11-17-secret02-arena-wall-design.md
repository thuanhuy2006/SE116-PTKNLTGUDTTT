# Design Spec: `Secret02` Curved Arena Walls & Broken-Wall Gun Puzzle

**Date:** 2026-11-17  
**Target Map:** `res://levels/desert/desert_region_v3.tscn` (via `DesertV3Layout`, `DesertV3Builder`, `DesertV3Gameplay`)  
**Target Area:** `Secret02_FanBuriedOasisVault` (tâm `(-4.5, 28.0)`, phía Đông Cổng Làng / bờ Tây Hồ Ốc Đảo)

---

## 1. Intent & Why

Hiện tại `Secret02_FanBuriedOasisVault` đang dùng khối địa hình núi cao (`h_wall = 5` / `11.0m` so với sàn `h_floor = 1` / `3.0m`) trong `ENCLOSURES`, đồng thời hàm `_enclosure_wall_y` tự động hạ vách Nam xuống còn `floor_h + 2.2m`. Điều này gây ra 2 vấn đề:
1. Góc Nam bị thấp/phẳng khiến người chơi nhảy thẳng qua vách vào mở `Chest_S02` mà không cần bắn `GunTarget_S02`.
2. Khối địa hình núi nhô cao bị lặp lại quá nhiều trên map và trông lạc lõng giữa vùng đồng bằng thấp ven Hồ Ốc Đảo.

Thay vì dựng núi địa hình, khu vực này sẽ được chuyển thành **một đấu trường nhỏ khép kín bằng bộ model tường cong/bo tròn dựng trên Blender**, dùng texture đá sa thạch **`Bricks 084`** (ambientCG, CC0). Cổng `Gate_S02` dời sang hướng **Nam**, `GunTarget_S02` đặt bên trong ở góc **Tây-Bắc**, rương kho báu `Chest_S02` đặt ở hướng **Bắc**, và người chơi bắn đạn xuyên qua **góc tường bị vỡ ở phía Đông-Nam** từ bên ngoài để mở cổng.

---

## 2. Goals, Non-Goals & Anti-Goals

### Goals
- Tích hợp bộ texture **`Bricks 084`** (ambientCG, CC0 — gói `1K-PNG` hoặc `2K-PNG`) vào `assets/textures/desert/` theo đúng phong cách vật liệu của `desert_region_v3`.
- Thiết kế trong Blender 5.2 bộ module **tường đấu trường sa mạc dạng cong / góc bo tròn** (`.glb` + `.tscn` wrappers kèm `StaticBody3D` / `CollisionShape3D`), chiều cao tường **`4.20m`** (ngang bằng chiều cao `Gate_S02` đã scale `4.2m` tại `Secret02`).
- Thay thế hoàn toàn khối núi `ENCLOSURES` của `Secret02_FanBuriedOasisVault` bằng nền bằng phẳng `h = 1` (`y = 3.0m`), đồng thời **thu nhẹ mép Đông của `Crossroads` (`h = 2`, `y = 5.0m`) lùi về phía Tây** để tạo vành đai đất thấp `h = 1` (`y = 3.0m`) rộng tối thiểu `>= 8.0m` quanh toàn bộ vòng tường, ngăn người chơi chạy đà nhảy vượt qua đỉnh tường `4.2m` (`y = 7.2m`).
- Dời cổng `Gate_S02` (`desert_root_gate.tscn`) từ phía Đông sang **phía Nam**.
- Đặt `GunTarget_S02` **bên trong** đấu trường ở góc **Tây-Bắc**, đặt `Chest_S02` (+ `Seed_S02`) ở phía **Bắc**, và bố trí **1 góc tường bị vỡ ở phía Đông-Nam** sao cho chỉ viên đạn (`GunBullet`) bay lọt qua được để kích hoạt `GunTarget_S02` mở cổng, còn nhân vật `Foxy3D` không thể chui qua hay nhảy vượt qua khe vỡ.
- Dời rương gỗ `Chest_Crossroads` (trước đây nằm trên triền cao phía Tây) xuống **bên ngoài đấu trường, phía bên trái (Tây) của cổng Nam và đặt sát mép ngoài tường** để tránh chặn đường đi.

### Non-Goals
- Không thay đổi 3 khu ẩn còn lại (`Secret01`, `Secret03`, `Secret04`) hay `NWLockedZone` — giữ nguyên hệ thống hốc núi hiện có của chúng.
- Không thêm loại vũ khí Cung mới; giữ nguyên cơ quan `GunTarget_S02` dùng vũ khí tầm xa hiện có (`&"Gun"`).
- Không làm bộ tường thẳng quy mô lớn cho các khu khác trong đợt này (chỉ làm bộ cong/bo tròn và đoạn nối cổng đủ ghép khép kín cho đấu trường `Secret02`).

### Anti-Goals
- Không để khe hở giữa các mảnh tường hoặc giữa tường và khung cổng `Gate_S02` đủ rộng cho `Foxy3D` (`CapsuleShape3D` `radius = 0.45m`, `height = 1.90m`) đi lọt.
- Không để khe vỡ của tường làm đạn `GunBullet` (`SphereShape3D` `hit_radius = 0.58m`) bị kẹt collider hoặc bị `_has_gun_line_of_sight` (raycast ở `y_ground + 1.0m`) coi là khuất tầm nhìn.
- Không để `Crossroads` / `ConCatULoop` (`h = 2`, `y = 5.0m`) hay tảng đá/cây trang trí nằm gần vòng tường tạo bàn đạp nhảy vượt tường `4.2m`.

---

## 3. Technical Constraints (Đã xác minh từ codebase)

- **`Foxy3D` (`entities/player_3d/foxy_3d.tscn`, `foxy_3d.gd`, `base_character.gd`):**
  - Capsule collider: `radius = 0.45m` (đường kính `0.90m`), `height = 1.90m`.
  - Độ cao nhảy: `jump_speed = 12.0`, `gravity = 24.0` → đỉnh nhảy `3.0m` so với mặt đất đang đứng; tốc độ chạy nước rút `9.9 m/s`.
  - Tự ngắm Súng (`_has_gun_line_of_sight`): bắn ray trên **layer 1** tại độ cao `global_position.y + 1.0m` hướng tới mục tiêu.
  - Vị trí đạn xuất phát (`spawn_gun_bullet`): `y` kẹp trong `[global_position.y + 0.55, global_position.y + 1.15]`.
- **`GunBullet` (`entities/player_3d/gun_bullet.gd`):**
  - Quét va chạm bằng `SphereShape3D(radius = 0.58m)` (`collision_mask = 25`, gồm layer 1 `StaticBody3D`).
  - Trong `_is_bullet_blocker(col)`: bỏ qua node có tên chứa `"floor"`, `"ground"`, `"terrain"` (nếu không thuộc group `"bullet_blocker"`), còn lại coi mọi `StaticBody3D` là vật cản đạn.
- **`Gate_S02` (`entities/objects/desert/desert_root_gate.tscn`, `desert_v3_gameplay.gd`):**
  - Kích thước gốc khung cổng: rộng `4.35m`, cao `4.06m`, dày `0.92m`.
  - Khi gọi `_root_gate(..., width = 4.8, height = 4.2)`, scale thực tế trong scene là `(~1.263, ~1.0345, 1.0)` → khung cổng cao **`4.20m`**, rộng **`~5.5m`**.
- **`GunTarget_S02` (`entities/objects/desert/desert_weapon_target.tscn`):**
  - Tâm mắt mục tiêu nằm ở `y = 1.60m` (tổng cao `2.34m`), collider `BoxShape3D(1.5, 2.35, 0.65)`.

---

## 4. Architecture & Design Decisions

### A. Vật liệu & Texture (`Bricks 084` — ambientCG CC0)
- Tải texture `Bricks084` (`1K-PNG` hoặc `2K-PNG` từ `https://ambientcg.com/view?id=Bricks084`), trích lấy:
  - `bricks_084_albedo.png` (Color)
  - `bricks_084_normal.png` (NormalGL — tùy chọn cho `StandardMaterial3D` trong Godot)
  - `bricks_084_roughness.png` (Roughness — tùy chọn)
- Lưu vào `assets/textures/desert/` và chỉnh UV tiling trong Blender/Godot sao cho kích thước viên đá sa thạch hài hòa với gạch nền `sandstone_paving_v3.png` (`roughness` ~0.85–0.92, giữ nét low-poly sắc gọn ở chân đế, gờ mũ tường và cạnh vỡ).

### B. Bộ Model Tường Blender 5.2 (`assets/models/desert/v3_kit/`)
Xây dựng theo phong cách low-poly faceted đồng bộ với `build_desert_v3_architecture.py` (tường có chân đế plinth + thân tường hơi thuôn nhẹ + gờ mũ coping trên đỉnh, dày tường ~`0.9m–1.1m`, cao chuẩn **`4.20m`** khớp `Gate_S02`):
1. **`arena_wall_curved.glb` / `.tscn`**: Mảnh tường cong cung tròn (`45°`, bán kính trong ~`5.5m–6.0m`, dày ~`1.0m`, cao `4.20m`) để ghép thành vòng đấu trường bo tròn khép kín.
2. **`arena_wall_broken_corner.glb` / `.tscn`**: *(Quyết định kỹ thuật của builder để đảm bảo cả raycast tự ngắm lẫn hình cầu đạn đi lọt mượt mà)* Mảnh tường cong `45°` cao `4.20m` có **lỗ cửa sổ vỡ ở thân tường**:
   - Bệ tường vỡ phía dưới cao **`0.75m`** (`y = 0.0m .. 0.75m`) — đủ chặn đi bộ qua, đồng thời thấp hơn tia `_has_gun_line_of_sight` (`y + 1.00m`) một khoảng an toàn `0.25m`.
   - Khoảng trống vỡ rộng **`~2.10m`**, cao **`1.45m`** (`y = 0.75m .. 2.20m`) — thấp hơn chiều cao capsule `Foxy3D` (`1.90m`) nên nhân vật không thể chui hoặc nhảy lọt qua khe vỡ; còn ngang `2.10m` trừ `2 × 0.58m` bán kính đạn vẫn còn hành lang hiệu dụng `~0.94m` cho góc bắn chéo.
   - Dầm/mái vỡ phía trên từ `y = 2.20m .. 4.20m`.
   - **Xử lý collider cho đạn:** Trong `gun_bullet.gd` (`_is_bullet_blocker`), thêm kiểm tra `if cur.is_in_group("bullet_pass_through"): return false`. Gắn group `"bullet_pass_through"` **duy nhất** cho collider phần **bệ dưới (`0..0.75m`) và dầm trên (`2.20..4.20m`)** của lỗ vỡ trên `arena_wall_broken_corner.tscn` (hai trụ tường hai bên lỗ vỡ vẫn chặn đạn bình thường trên layer 1). Nhờ vậy `Foxy3D` bị chặn 100% trên layer 1, trong khi `GunBullet` (`hit_radius = 0.58m`) bay qua tâm lỗ vỡ mà không bị sượt mép bệ dưới/trên.
3. **`arena_wall_gate_pillar.glb` / `.tscn`**: Hai trụ/đoạn nối ngắn cao `4.20m` kẹp khít hai mép khung cổng `Gate_S02` vào hai đầu vòng tường cong, tránh khe hở ở góc tiếp giáp cổng.

### C. Bố cục Đấu Trường `Secret02` & Các Đối Tượng Liên Quan
- **Tâm & kích thước đấu trường:** Tâm `(-4.5, 28.0)`, bán kính trong gọn `~5.8m` (đường kính ~`11.6m`), mặt sàn `h = 1` (`y = 3.0m`) phẳng sạch (`FLAT_PADS`) và lát gạch `paving`.
- **Cổng `Gate_S02` (Dời sang hướng Nam):** Đặt tại mép Nam vòng tường (`~(-4.5, 3.0, 34.0)`), `rotation.y = 0.0` (quay mặt ra hướng Nam `+Z`), nối trực tiếp vào đường mòn phía Nam (`P_SongNamNorth_Oasis`).
- **Góc tường vỡ & `GunTarget_S02`:**
  - Mảnh tường vỡ `arena_wall_broken_corner` đặt ở **góc Đông-Nam** vòng tường (nhìn hướng thẳng vào tâm đấu trường từ phía Đông-Nam / bờ Tây Hồ Ốc Đảo).
  - `GunTarget_S02` đặt **bên trong đấu trường ở góc Tây-Bắc** (`~(-7.5, 3.0, 25.2)`), xoay mặt bia hướng về góc Đông-Nam để người chơi đứng ngoài góc Đông-Nam nhìn xuyên khe vỡ bắn trúng bia → mở `Gate_S02`.
- **Phần thưởng bên trong (`Chest_S02` & `Seed_S02`):**
  - Đặt ở phía **Bắc** bên trong đấu trường (`~(-4.5, 3.0, 23.8)`).
  - *(Quyết định của builder)* Giữ `Chest_S02` không khóa phong ấn riêng (`start_locked = false`, giống `Secret01/03/04`) vì vòng tường `4.2m` + cổng Nam + địa hình thấp đã khóa kín đường vào.
- **Rương gỗ `Chest_Crossroads`:**
  - Dời từ `(-15.5, 25.0)` xuống **bên ngoài đấu trường, phía bên trái (Tây) của cổng Nam và sát mép ngoài tường** (`~(-8.2, 3.0, 33.2)`), vừa gọn sát tường không chắn lối vào cổng, vừa có tổng độ cao `3.0 + ~0.8 = 3.8m` (đứng lên nhảy +`3.0m` chỉ tới `6.8m < 7.2m` đỉnh tường, không thể dùng làm bệ nhảy vượt tường).
- **`Hint_AoLangOasis`:**
  - *(Quyết định của builder)* Dời nhẹ từ `(-4.0, 35.5)` sang bên phải lối vào cổng Nam (`~(-0.5, 3.0, 36.5)`) để không nằm ngay giữa đường ra vào trước `Gate_S02`.

### D. Địa hình Xung Quanh (Hướng 1 — Thu mép Đông `Crossroads` lùi về Tây)
- **Xóa `Secret02_FanBuriedOasisVault` khỏi `ENCLOSURES`** trong `tools/desert_v3_layout.gd` (bỏ hoàn toàn khối núi `h_wall = 5`).
- **Thu gọn mép Đông của `Crossroads` và `ConCatULoop` (`h = 2`, `y = 5.0m`):** Giảm/dời `Crossroads` (từ `(-20, 22), rx=16` về khoảng `(-25, 22), rx=11`) và `ConCatULoop` (không cho lấn sang phía Đông `x > -14`) để toàn bộ vùng quanh đấu trường `Secret02` (cách mép ngoài tường tối thiểu `>= 8.0m` về mọi phía, tức tới khoảng `x = -18.5`) đều ở cao độ **`h = 1` (`y = 3.0m`)**.
- **Chống nhảy từ mọi vị trí xung quanh:**
  - Mở rộng `FLAT_PADS` trùm ra ngoài góc Đông-Nam (chỗ đứng bắn xuyên khe vỡ) và trước cổng Nam để mặt đất đứng bắn phẳng đều ở `y = 3.0m` (không bị gợn cồn cát làm lệch tia `y + 1.0m`).
  - Dùng `WALK_CLEAR_CIRCLES` (bán kính `~11.5m` quanh `(-4.5, 28.0)`) để `DesertV3Decor` không rải tảng đá, cây cọ, hay cột đá sát mép ngoài tường làm bàn đạp nhảy hoặc che khe vỡ.

---

## 5. What's Left to the Builder

- Thông số chi tiết mesh Blender (tỉ lệ UV cho `Bricks 084`, số lớp đá gờ đỉnh/chân tường, hình dạng khối đá sứt mẻ quanh khe vỡ).
- Tinh chỉnh tọa độ đến `0.1m` để ghép khít các mảnh cong `45°`, 2 trụ kẹp cổng `Gate_S02`, đường nối Nam và vị trí `Chest_Crossroads` sát mép tường ngoài bên trái cổng.
- Cập nhật test tự động (`tests/test_desert_region_v3.gd`, `tests/test_desert_v3_layout_and_terrain.gd`, `tests/test_desert_v3_models.gd`) thay kiểm tra `Secret02Mouth_SealWalls` cũ bằng kiểm tra bộ tường đấu trường mới, vị trí cổng Nam, góc vỡ Đông-Nam, tia bắn xuyên khe vỡ tới `GunTarget_S02`, và cao độ `h = 1` vùng đệm chống nhảy vượt tường.
