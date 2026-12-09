# Thiết kế Chi tiết: Quiz 1, Quiz 2 (Rail Puzzle) & Thiết kế lại `desert_region_2.tscn`

**Ngày:** 2026-11-13  
**Nhánh làm việc:** `feat/desert-map`  
**Phạm vi:** Tài liệu đặc tả thiết kế gồm 2 giai đoạn, chốt toàn bộ quyết định từ phiên hỏi đáp `/grill-me` và đối chiếu trực tiếp 4 ảnh tham chiếu `quiz_1_day`, `quiz_1_night`, `quiz_2_day`, `quiz_2_night` cùng 2 bản phác thảo tổng thể map `desert_region_2`.

---

## 1. Chiến lược Triển khai 2 Giai đoạn

1. **Giai đoạn 1 (Hoàn thiện Quiz 1 & Quiz 2 trước để duyệt):**
   - Thiết kế bộ asset 3D bằng script Blender 5.2 và xuất `.glb` cho toàn bộ đường ray, quả cầu, điểm xuất phát xanh dương, trạm dừng xám, đích đỏ và Trụ Nhật Nguyệt độc lập đặt giữa bàn chơi.
   - Sửa hoàn chỉnh đồ thị đường ray, công tắc Ngày/Đêm và điều khiển 2 chiều cho `quiz_1.tscn` và `quiz_2.tscn` theo đúng 4 ảnh gốc ở tỉ lệ **`CELL_SIZE = 2.0 m`** (khớp 1:1 với 1 ô GridMap của `desert_region_2`).
   - Dừng lại tại **Cổng duyệt Giai đoạn 1** để người dùng test trực tiếp `quiz_1.tscn` và `quiz_2.tscn` trước khi nhúng sang Giai đoạn 2.
2. **Giai đoạn 2 (Thiết kế lại `desert_region_2.tscn` & Quái Sa Mạc):**
   - Bổ sung hệ sinh thái quái Sa Mạc (`entities/enemies/desert/`) kế thừa `ForestEnemy` từ 6 model `.glb` sẵn có.
   - Tái cấu trúc `tools/desert_region_2_builder.gd` và thêm `tools/build_desert_region_2.gd` + `tests/desert_region_2_autotest.gd` dựng lại toàn bộ `levels/desert/desert_region_2.tscn` khớp 2 ảnh phác thảo, nhúng trực tiếp `quiz_1` và `quiz_2` vào 2 hố lõm trên cao nguyên Đông Bắc.

---

## 2. Đặc tả Giai đoạn 1: Rail Puzzle (`quiz_1` & `quiz_2`)

### 2.1. Quy tắc & Điều khiển Chung
- **Tỉ lệ ô lưới:** `CELL_SIZE = 2.0 m` (1 ô puzzle = đúng 1 ô GridMap `2m × 2m`). Bán kính cầu `0.55 m`, độ rộng khổ ray `~0.75 m`, mặt ray cao `~0.10–0.14 m` để Foxy đi bộ ngang qua mượt không vấp.
- **Vai trò các ô đặc biệt:**
  - **Ô Xanh dương (`pad_start_blue.glb`):** Điểm xuất phát ban đầu của quả cầu.
  - **Ô Xám (`pad_station_grey.glb`):** Trạm dừng cố định; quả cầu lăn qua tự động dừng tại đây để người chơi đẩy hướng tiếp theo.
  - **Ô Đỏ (`pad_goal_red.glb`):** Bệ đích; quả cầu lăn tới ô đỏ là giải xong puzzle (không đặt Trụ Nhật Nguyệt đè lên bệ đích).
  - **Đường ray 2 chiều:** Mọi nhánh ray đều đi được cả 2 chiều thuận và nghịch; các mũi tên trắng trong ảnh gốc chỉ mang tính minh họa trực quan các hướng đi chính.
- **Điều khiển không xung đột phím `project.godot`:**
  - **Đẩy cầu:** Bấm `interact` (`T`) gần quả cầu hoặc đánh cận chiến (`attack` / Chuột trái → `on_tail_hit()`) theo hướng quay của Foxy (hoặc hướng từ Foxy tới cầu). Gỡ bỏ fallback `KEY_E` (đang trùng `skill_e`).
  - **Chuyển Ngày/Đêm:** Bấm `time_switch` (`Q`) trong `DayNightZone` của Quiz, hoặc tương tác/đánh **Trụ Nhật Nguyệt đặt giữa khoảng trống của bàn Quiz** (`SunMoonTotem` / `rail_day_night_totem.glb`).
  - **Reset bóng:** Bấm phím `F` hoặc đánh/tương tác bệ reset (`desert_reset_pedestal.glb`) ở rìa bàn puzzle (gỡ bỏ `KEY_R` đang trùng `ultimate`).
- **Tích hợp nhúng (`embedded_mode`):** `RailPuzzleController` (`levels/desert/rail_puzzle/rail_puzzle_demo.gd`) hỗ trợ `@export var embedded_mode := false`:
  - Khi `false` (chạy lẻ `quiz_1.tscn`, `quiz_2.tscn` bằng F6): tự dựng nền cát, `Foxy3D`, ánh sáng + `DayNightZone`, HUD hướng dẫn gọn.
  - Khi `true` (nhúng trong `desert_region_2.tscn`): lược bỏ `Foxy3D`, ánh sáng/nền cát trùng, dùng `DayNightZone` bao quanh hố, giữ tín hiệu `signal puzzle_solved` và thuộc tính `var is_on := false` để `RootGate` ở Kim Tự Tháp đọc trực tiếp.

### 2.2. Bộ Asset Blender 5.2 (`assets/models/puzzles/desert/rail_kit/`)
Sinh bằng script Python Blender 5.2 (`build_rail_puzzle_kit.py` + `export_rail_puzzle_kit.py`), dùng chung bảng texture sa mạc tại `assets/models/puzzles/desert/textures/`:
- `rail_fixed_straight.glb`, `rail_fixed_corner.glb`, `rail_fixed_half.glb`: Ray đá sa mạc + thanh đồng cổ điêu khắc theo module (hỗ trợ ghép thẳng, cua 90°, ngã 3 T và đầu cụt).
- `rail_switch_day_straight.glb`, `rail_switch_day_corner.glb`, `rail_switch_day_half.glb`: Ray công tắc **Ban ngày** sắc cam/hổ phách phát sáng ấm.
- `rail_switch_night_straight.glb`, `rail_switch_night_corner.glb`, `rail_switch_night_half.glb`: Ray công tắc **Ban đêm** sắc tím/hồng ánh trăng phát sáng lạnh.
  - Trạng thái **đang kích hoạt**: nổi cao nhẹ (`y = +0.02 m`), phát sáng rõ. Trạng thái **tạm ngưng**: hạ rãnh (`y = -0.04 m`), mờ để người chơi vẫn đọc được bố cục cả 2 pha Ngày/Đêm.
- `pad_start_blue.glb`: Bệ đá khắc vòng ngọc xanh dương (`2.0 × 2.0 m`).
- `pad_station_grey.glb`: Bệ đá bazan xám có gờ hãm bóng (`2.0 × 2.0 m`).
- `pad_goal_red.glb`: Bệ ấn mặt trời đỏ ruby (`2.0 × 2.0 m`, không chứa trụ ở giữa).
- `puzzle_ball_orb.glb`: Quả cầu đồng khảm ngọc lam phát sáng, bán kính `0.55 m`.
- `rail_day_night_totem.glb`: Trụ Nhật Nguyệt 2 mặt Mặt Trời / Mặt Trăng cao `~2.4 m`, đế gọn `~1.0 m`, đặt tại ô trống trung tâm bàn Quiz.

### 2.3. Tọa độ Chuẩn Xác của Quiz 1 (`10 × 11`, `x: 0..9, y: 0..10`)
*Ghi chú quy đổi:* Trên ảnh vẽ gốc `quiz_1_day/night`, lề trái dư 1 cột nên tọa độ in trên ảnh lệch `+1` theo trục X (`x_engine = x_anh - 1`, `y_engine = y_anh`). Bảng dưới dùng tọa độ engine 0-based khớp trực tiếp với `PuzzleRailManager`:

- **Kích thước:** `10 × 11` (`20m × 22m`), **Bắt đầu (Xanh):** `(8, 1)`, **Đích (Đỏ):** `(5, 5)`, **Trụ Nhật Nguyệt giữa sân:** `(4, 4)` (khoảng trống trung tâm, không vướng ray).
- **Trạm dừng Xám (4):** `(7, 3)`, `(1, 4)`, `(3, 5)`, `(6, 9)`.
- **Đường ray cố định:**
  - `[(8,1), (7,1), (6,1), (5,1), (4,1), (4,2)]`
  - `[(8,1), (8,2), (8,3), (8,4), (8,5)]`
  - `[(1,4), (1,3), (2,3), (3,3)]`
  - `[(5,3), (6,3), (7,3)]` và `[(7,3), (7,4)]`
  - `[(7,6), (7,7), (7,8)]`
  - `[(6,5), (6,6), (6,7), (6,8), (6,9)]` *(bổ sung nhánh cột `x=6` bị thiếu trong bản nháp)*
  - `[(5,5), (5,6), (5,7), (5,8), (4,8)]` *(nối thẳng lên Đích `(5,5)`)*
  - `[(3,5), (3,6), (3,7)]`, `[(2,5), (3,5)]`, `[(1,4), (1,5), (1,6), (1,7), (1,8)]`, `[(2,5), (2,6), (2,7)]`
  - `[(2,9)]` *(đầu cụt)* và `[(3,9), (4,9), (5,9), (6,9)]`
- **Công tắc Ngày (Cam) vs Đêm (Tím):**
  - Ngã `(4, 3)`: **Ngày** `[(4,2), (4,3), (5,3)]` | **Đêm** `[(4,2), (4,3), (3,3)]`
  - Ngã `(7, 5)`: **Ngày** `[(8,5), (7,5), (7,6)]` | **Đêm** `[(7,4), (7,5), (6,5)]` *(sửa hướng rẽ Đêm nối lên `(7,4)` và sang trái `(6,5)` đúng ảnh)*
  - Ngã `(2, 8)`: **Ngày** `[(1,8), (2,8), (2,9)]` | **Đêm** `[(1,8), (2,8), (2,7)]`
  - Ngã `(3, 8)`: **Ngày** `[(3,9), (3,8), (4,8)]` | **Đêm** `[(3,7), (3,8), (3,9)]`
- **2 Tuyến lời giải chuẩn xác:**
  - *Tuyến Tây:* Đêm `(8,1)→(1,4)` → Đêm `(1,4)→(3,5)` → Đêm `(3,5)→(6,9)` → **Ngày** `(6,9)→(5,5)` Đích.
  - *Tuyến Đông:* Ngày `(8,1)→(7,3)` → Đêm `(7,3)→(6,9)` → **Ngày** `(6,9)→(5,5)` Đích.

### 2.4. Tọa độ Chuẩn Xác của Quiz 2 (`11 × 12`, `x: 0..10, y: 0..11`)
- **Kích thước:** `11 × 12` (`22m × 24m`), **Bắt đầu (Xanh):** `(9, 1)`, **Đích (Đỏ):** `(4, 6)`, **Trụ Nhật Nguyệt giữa sân:** `(5, 5)` (vùng trống 2×2 giữa bàn).
- **Trạm dừng Xám (5):** `(8, 2)`, `(3, 3)`, `(6, 3)`, `(4, 8)`, `(8, 8)`.
- **Đường ray cố định:**
  - `[(9,1), (8,1), (7,1), (6,1), (5,1), (4,1), (3,1), (2,1), (1,1), (1,2), (1,3), (2,3), (3,3)]`
  - `[(9,1), (9,2), (9,3), (9,4), (9,5), (9,6), (9,7), (9,8), (8,8)]`
  - `[(4,2), (5,2), (6,2), (7,2), (8,2)]`, `[(5,3), (6,3)]`, `[(3,3), (3,4), (3,5)]`
  - `[(4,4), (4,5), (4,6)]`, `[(6,3), (6,4), (6,5), (6,6), (6,7)]`
  - `[(8,2), (8,3), (8,4)]`, `[(8,6), (8,7), (8,8)]`, `[(7,8), (8,8)]`, `[(4,8), (5,8)]`
  - `[(2,7), (2,8), (3,8), (4,8)]`, `[(1,6)]` *(đầu cụt bẫy Ngày)*, `[(6,9), (6,10), (5,10), (4,10), (3,10)]`
- **Công tắc Ngày (Cam) vs Đêm (Hồng):**
  - Ngã `(4, 3)`: **Ngày** `[(3,3), (4,3), (4,2)]` | **Đêm** `[(5,3), (4,3), (4,4)]`
  - Ngã `(2, 6)-(3, 6)`: **Ngày** `(2,7)↔(2,6)↔(1,6)` (và nhánh thẳng `(3,6)` hướng vào Đích tách rời không nối với `(2,6)`/`(3,5)`) | **Đêm** `[(2,7), (2,6), (3,6), (3,5)]`
  - Ngã `(6, 8)`: **Ngày** `[(5,8), (6,8), (6,7)]` | **Đêm** `[(7,8), (6,8), (6,9)]`
  - Ngã `(8, 5)`: **Ngày** bị chặn hai đầu (không thông dọc) | **Đêm** `[(8,4), (8,5), (8,6)]`
- **Lời giải 4 nhịp chuẩn xác:**
  1. **Đêm:** đẩy Trái `(9,1) → (3,3)`
  2. **Đêm:** đẩy Xuống `(3,3) → (4,8)` (qua S-bend `(3,5)-(3,6)-(2,6)-(2,7)`)
  3. **Ngày:** đẩy Phải `(4,8) → (6,3)` (qua `(6,8)-(6,7)`)
  4. **Đêm:** đẩy Trái `(6,3) → (5,3) → (4,3) → (4,4) → (4,5) → (4,6)` **Đích**.

---

## 3. Đặc tả Giai đoạn 2: Quái Sa Mạc & Thiết kế lại `desert_region_2.tscn`

### 3.1. Hệ Sinh Thái Quái Sa Mạc (`entities/enemies/desert/`)
Tạo các class mới kế thừa `ForestEnemy` (`entities/enemies/forest/forest_enemy.gd`) dùng 6 model `.glb` đã có sẵn đầy đủ clip animation tại `assets/models/enemies/desert/`:

| Tên Class & Scene | Phân loại | Model `.glb` | HP / Sát thương | Hành vi & Vị trí phân bổ |
|---|---|---|---|---|
| `DesertScarab` (`scarab.gd`) | Thường (`SMALL`) | `scarab/scarab.glb` | 40 HP / 10 dmg | Tốc độ cao, lao cắn ngắn; rải ở đường nhánh & tầng vàng nhạt Kim Tự Tháp |
| `DesertScorpion` (`scorpion.gd`) | Thường (`MEDIUM`) | `scorpion/scorpion.glb` | 65 HP / 14 dmg | Có đòn chích có telegraph, giáp trung bình; quanh Ốc đảo & tầng cam Kim Tự Tháp |
| `DesertVulture` (`vulture.gd`) | Thường (`SMALL`) | `vulture/vulture.glb` | 45 HP / 12 dmg | Lượn thấp đánh xáp lá cà, áp sát nhanh; ven cao nguyên Đông & tầng vàng nhạt |
| `DesertSandLizard` (`sand_lizard.gd`) | Thường (`MEDIUM`) | `sand_lizard/sand_lizard.glb` | 55 HP / 13 dmg | Giữ khoảng cách trung bình, bật lùi (`Backstep` + `sand_orb.glb`); tầng cam Kim Tự Tháp |
| `DesertSandstoneGolem` (`sandstone_golem.gd`) | Tinh anh (`ELITE`) | `sandstone_golem/sandstone_golem.glb` | 180 HP / 24 dmg | Đánh chậm lực mạnh, miễn đẩy lùi; **Đỉnh đỏ Kim Tự Tháp** & **Khu vực khóa Tây Bắc** |
| `DesertStormWraith` (`sandstorm_wraith.gd`) | Tinh anh (`ELITE`) | `sandstorm_wraith/sandstorm_wraith.glb` | 150 HP / 20 dmg | Áp lực phép/đánh tầm trung kèm `storm_wisp.glb`; **Đỉnh đỏ Kim Tự Tháp** |

*Lưu ý tuân thủ `CLAUDE.md`:* Tuyệt đối **không** đặt quái vào nhóm `"tail_hittable"`, luôn dùng `Combat` Hurtbox (layer `combat_enemy_hurtbox`) + Hitbox để tránh sát thương kép.

### 3.2. Bố cục Địa hình & Kết nối Khu vực `desert_region_2.tscn`
Mở rộng nhẹ lưới GridMap lên **`W = 152, D = 88` (`CELL = 2.0 m` → `304m × 176m`, `BASE_LEVEL = -2`)**, công thức cao độ mặt sàn: `_y(h) = h * CELL + 1.0`.

```text
  z=0..4   (Tường đá rìa Bắc & cồn cát cao)
  z=5..36  [KHU VỰC KHÓA (Tây Bắc)]          [HỐ QUIZ 1 (h=5)]     [KIM TỰ THÁP BẬC THANG (Đông Bắc)]
           Tầng đỏ(h=8) + Tầng cam(h=6)       12×13 ô, 4 mặt cầu    Đỉnh Đỏ (h=11, 14×14 ô, x:131..144, z:6..19)
           x: 6..42, z: 5..34                 x: 84..95, z: 10..22  Tầng Cam (h=10, rộng 4 ô bao Tây & Nam)
                \ (Cổng Búa WeaponObstacle)                         Tầng Vàng Nhạt (h=8, rộng 4 ô bao Tây & Nam)
  z=38..52        +--- [NGÃ TƯ ĐƯỜNG CÁT (h=2)] ---(dốc h=2..6)--- [CAO NGUYÊN ĐÔNG BẮC h=6] ---+
                 /                               \                                             |
  z=54..70 [BÃI XUẤT PHÁT (Tây Nam, h=2)]        [ỐC ĐẢO SE (h=0 nước / h=1 bờ cát)]       [HỐ QUIZ 2 (h=5)]
           x: 8..24, z: 54..68                    x: 72..104, z: 58..78                    13×14 ô, 4 mặt cầu
                                                                                            x: 124..136, z: 42..55
```

1. **Con đường chính & Vật thể sa mạc (`road` + props):**
   - Nối từ **Bãi xuất phát Tây Nam** (`h=2`) chéo lên Ngã tư trung tâm, tỏa nhánh tới **Cổng Tây Bắc**, **Ốc đảo Đông Nam** và **Dốc lên Cao nguyên Đông Bắc** (`h=2 → 3 → 4 → 5 → 6`).
   - Toàn bộ 25 khối hộp nâu `BoxMesh` cũ được thay bằng tổ hợp vật thể thật ở `entities/objects/desert/`: nhà sa mạc (`desert_modular_house.tscn`, `ruined_house_a/b.tscn`), lều du mục (`torn_tent_large/small.tscn`), sạp chợ & xe hàng (`desert_market_stall*.tscn`, `desert_cart_*.tscn`), cùng cây cọ, xương rồng, agave và đá. Tuân thủ quy tắc góc nhìn camera: công trình cao đặt phía Bắc con đường, phía Nam chỉ dùng bụi thấp/cọc gỗ `<= 2m`.
2. **Khu vực Khóa Tây Bắc ("Quay lại có lý do"):**
   - Cửa hang/cổng (`x: 35..38, z: 27..30`) bị chặn bởi khối đá nứt (`WeaponObstacle` với `Kind.BOULDER` + hình khối `desert_obstacle_block.glb` & vòm `desert_ruin_gate.glb`), chỉ phá được bằng **Búa (Hammer)**.
   - Bên trong gồm 2 bậc thềm (tầng cam `h=6` + tầng đỏ `h=8`), đặt 1 `DesertSandstoneGolem` (Elite) + 1 rương báu lớn (`PyramidChest`) có thông báo phần thưởng qua `HudHost`.
3. **2 Hố Lõm Quiz 1 & Quiz 2 trên Cao Nguyên Đông Bắc (`h = 6`, `y = 13.0m`):**
   - **Hố Quiz 1:** Sàn hố tại `h = 5` (`y = 11.0m`), kích thước `12 × 13` ô (`x: 84..95, z: 10..22`), nhúng `quiz_1.tscn` ở giữa với viền hành lang 1 ô bao quanh; cả **4 cạnh Bắc/Nam/Tây/Đông** đều có cầu thang 1 block leo lên xuống cao nguyên `h = 6` (4 góc giữ khối góc vuông vắn tránh chồng mesh thang).
   - **Hố Quiz 2:** Sàn hố tại `h = 5` (`y = 11.0m`), kích thước `13 × 14` ô (`x: 124..136, z: 42..55`), nhúng `quiz_2.tscn` ở giữa với viền 1 ô; cả **4 cạnh** đều có cầu thang leo lên xuống `h = 6`.
   - Mỗi hố được bao bởi 1 `DayNightZone` riêng (`Quiz1Zone`, `Quiz2Zone`). Trong `SunMoonTotem` (`components/puzzle/sun_moon_totem.gd`), nếu trụ nằm bên trong một `DayNightZone`, việc kích hoạt trụ sẽ ủy quyền `zone.toggle()` thay vì gọi thẳng `DayNight.toggle()` lẻ loi, giúp trạng thái nhớ Ngày/Đêm của từng vùng luôn đồng bộ. Ngoài Map chính, đặt `Sun.set("handle_input", false)` (sửa lỗi cũ viết nhầm `allow_manual_switch`).
4. **Kim Tự Tháp Bậc Thang hình chữ L (Góc Đông Bắc):**
   - **Tầng 1 Vàng Nhạt (`h = 8`, `+2` ô = `+4m` trên cao nguyên `h=6`):** Rộng **4 ô (`8m`)** ôm dọc cạnh Tây & Nam (`x: 123..126, z: 6..27` và `x: 123..144, z: 24..27`), phủ lớp gạch/viền sa thạch vàng nhạt rõ nét, bố trí quái thường đi tuần.
   - **Tầng 2 Cam (`h = 10`, `+2` ô = `+4m` trên Tầng 1):** Rộng **4 ô (`8m`)** ôm dọc cạnh Tây & Nam (`x: 127..130, z: 6..23` và `x: 127..144, z: 20..23`), phủ viền sắc cam đất, bố trí quái thường.
   - **Tầng 3 Đỉnh Đỏ (`h = 11`, `+1` ô = `+2m` trên Tầng 2):** Mặt bằng rộng `14 × 14` ô (`28m × 28m`, `x: 131..144, z: 6..19`), phủ nền đá đỏ ruby + cột lan can theo đúng ảnh 3D, đặt **2 Quái Tinh Anh (`DesertSandstoneGolem` + `DesertStormWraith`)** cùng cổng đích `LevelGoal` (`res://components/level_goal.gd`).
   - **Cầu thang & Cơ chế Mở Khóa 2 Quiz:**
     - Hai cụm cầu thang nối từ cao nguyên `h=6` lên Tầng 1 → Tầng 2 → Đỉnh Đỏ được đặt tại **mặt Tây (hướng nối từ Quiz 1)** và **mặt Nam (hướng nối từ Quiz 2)** kèm trụ lan can (balustrade pillars) đúng theo ảnh phác thảo 3D.
     - Tại chân thang mặt Tây và chân thang mặt Nam đặt 2 cổng `RootGate` (`stay_open = true`, `require_all = true`, `sources = [Quiz1, Quiz2]`) kèm 2 bia đèn rune báo tiến độ Quiz 1 & Quiz 2: **chỉ mở vĩnh viễn khi giải xong CẢ HAI Quiz 1 và Quiz 2**.
5. **HUD & Môi trường:** Nâng cấp từ `ForestHud` cũ sang **`GameHud` (`res://ui/hud/game_hud.tscn`) + `HudHost` (`res://ui/hud/hud_host.gd`)** chuẩn theo `JungleBuilder`.

---

## 4. Điểm kiểm soát Rủi ro / Edge Cases
1. **Spam phím `Q` / Trụ Nhật Nguyệt hoặc đẩy cầu giữa lúc lăn:** Bóng bỏ qua lệnh đẩy mới khi đang roll (`_rolling`), công tắc khóa nhẹ hoặc bỏ qua toggle trùng khi `DayNight.is_switching == true`.
2. **Rời khỏi `DayNightZone` sau khi giải xong Quiz:** Rời vùng phải trả ánh sáng/ray về trạng thái ngoài vùng (Ban ngày) nhưng biến `is_on` của Quiz vẫn giữ `true`; khi quay lại vùng, hình ảnh công tắc ray phải đồng bộ đúng với `zone_night`.
3. **Khớp độ cao nhúng & va chạm 4 mặt thang:** Sàn ray đặt sát mặt `h = 5` (`y = 11.0m`), bề mặt ray cao `<= 0.14m` với hộp va chạm dẹt/trơn để Foxy đi xuống 4 mặt thang vào hố không bị vướng chân.
4. **Kiểm tra vũ khí mở Khối đá Tây Bắc:** Đánh bằng Sword/Fan/Gun vào `WeaponObstacle` (`Kind.BOULDER`) không phá được và hiện gợi ý cần Búa; đánh bằng Hammer phá dứt điểm một lần.
5. **Điều kiện mở khóa Kim Tự Tháp & Góc nhìn Camera:** Chỉ giải 1 trong 2 Quiz thì cả 2 `RootGate` Kim Tự Tháp vẫn đóng; giải đủ cả 2 mới mở; toàn bộ vật thể phía Nam đường đi/hố/kim tự tháp giữ cao `<= 2m`.
