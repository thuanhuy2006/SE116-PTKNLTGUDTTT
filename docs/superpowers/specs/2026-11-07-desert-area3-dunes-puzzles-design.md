# Thiết Kế Cơ Chế Giải Đố & Cải Tạo Khu Vực 3 – Cồn Cát (`R03_ConCat`)

**Ngày:** 2026-11-07  
**Scene mục tiêu:** `res://levels/desert/desert_region.tscn` (nhánh `Regions/R03_ConCat`, `Regions/R02_ThungLungLang`, `DesertFlora`, `RouteWaypoints`, `DesertBorder`)

---

## 1. Mục tiêu & Tầm nhìn thiết kế

1. **Tái cấu trúc không gian Khu vực 3 – Cồn Cát (`R03_ConCat`)**:
   - **Cánh Đông (`x: 35..48, z: 19..51`)**: Chuyển hoàn toàn thành **Thung Lũng Tàn Tích Sa Mạc (khu vực trang trí)**, không làm đường đi. Chặn kín 2 đầu (phía Bắc giáp Sân Tháp Canh Cổ tại `z = 18..19` và phía Nam/Đông tại `z = 43..51`) bằng cụm cột đá sa thạch, hàng rào cổ và tường va chạm vô hình; gỡ bỏ các hàng rào dẫn đường 1 chiều cũ (`EastOneWayStepFence*`), đuốc dẫn đường cũ (`EastDescentStartTorch*`) và các cọc tiêu `BlueRoute_RiverToDunes` nằm trong Cánh Đông; bố trí quần thể phế tích cột đá cổ, hộp sọ thú khổng lồ, xương rồng Saguaro, cây khô và lều du mục rách bị cát vùi.
   - **Cánh Tây (`x: 16..31, z: 19..50`)**: Trục tiến trình chính gồm 4 bậc thềm đá sa thạch nối nhau bằng cầu thang zíc-zắc (`h = 4 -> 6 -> 8 -> 10 -> 11`), đan xen nhịp nhàng giữa **Giải đố** và **Chiến đấu**:
     - **Thềm Tây 1 (`z: 44..50, h = 4, y = 9.0 m`)**: Giải đố đẩy 2 Khối Đá Cổ Sa Thạch (1 ô & 2 ô) vượt chướng ngại vật để vừa mở Cổng Đá lên Thềm 2, vừa ghép thành bậc thang nhảy lên mái Tháp Làng 3 tầng (`House_UpperNorth_3F_Tower`, `y = 15.0 m`) -> nhảy sang mái nhà 2 tầng (`House_UpperWest_2F`, `y = 12.72 m`) mở rương ẩn `VillageRoofSecretChest`.
     - **Thềm Tây 2 (`z: 36..42, h = 6, y = 13.0 m`)**: Đấu trường chiến đấu thoáng đãng (dọn bỏ hố cát lún vướng chỗ, bố trí cụm `MobSpawn_DuneTerrace1_*`).
     - **Thềm Tây 3 (`z: 28..34, h = 8, y = 17.0 m`)**: Giải đố kết hợp **Quạt** (thổi bay các Đống Cát Lấp) + **Đẩy Khối Đá Phản Xạ 90°** (vượt qua các Khối Đá Chặn cố định) + **Bệ Dẫm Bắn Súng (`PlatePopupTarget`)** để viên đạn Súng phản xạ gấp khúc 90° vòng qua tường chắn, bắn trúng Bia Ngắm Đích mở Cổng Đá lên Thềm 4.
     - **Thềm Tây 4 (`z: 20..26, h = 10, y = 21.0 m`)**: Đấu trường quái canh gác trước cầu thang lên Sân Tháp Canh Cổ (Khu 4, bố trí cụm `MobSpawn_DuneTerrace3_*`).

2. **Chuẩn hóa Đồ họa 3D Sa Mạc Cổ Đại (`LowPolyKit` + `desert_foliage.gdshader`)**:
   - Tuyệt đối không dùng các hình học nguyên thủy đơn điệu (`CylinderMesh`, `SphereMesh`, `BoxMesh` trơn).
   - Toàn bộ vật thể mới và cả cơ quan `PlatePopupTarget` (tại cổng Bắc Khu 2 `VillageNorthGatePlateTarget` và tại Thềm 3 Khu 3) đều được dựng mesh 3D đa diện vát cạnh chi tiết bằng `LowPolyKit`: đá sa thạch phân tầng (`C_ROCK_MAIN`, `C_ROCK_MID`, `C_ROCK_DARK`), viền đồng vàng cổ đại (`Color(0.88, 0.68, 0.24)`), rãnh cổ ngữ phát sáng ngọc lam (`Color(0.25, 0.95, 0.88)`) và hiệu ứng hạt bụi cát khi tương tác.

---

## 2. Chi tiết Cơ chế Giải đố ở Thềm Tây 1 (`y = 9.0 m`)

### 2.1. Thành phần cơ quan
1. **Hai Khối Đá Cổ Sa Thạch đẩy từng ô (`DesertStepBlock`, script `res://components/puzzle/desert_step_block.gd`)**:
   - Di chuyển theo lưới ô `step = 2.0 m` trên mặt phẳng Thềm 1 (`y = 9.0 m`).
   - **Tương tác**: Thuộc group `tail_hittable` và `switch_weight`. Bất kỳ vũ khí cận chiến nào của Foxy (`Sword`, `Fan`, `Hammer`) đánh vào khối đá sẽ đẩy khối đá trượt **1 ô (`2.0 m`)** theo hướng trục chính (`±X` hoặc `±Z`) ra xa vị trí người chơi, nếu ô tiếp theo trống và có sàn cùng độ cao.
   - **Phân loại độ cao**:
     - `Block_1Cell` (`height_cells = 1`, kích thước `1.85 × 2.0 × 1.85 m`): Mặt trên ở `y = 11.0 m`. Thân đá sa thạch chạm khắc 1 vòng đai vàng + biểu tượng 1 vạch ngọc lam trên đỉnh và 4 mặt bên.
     - `Block_2Cell` (`height_cells = 2`, kích thước `1.85 × 4.0 × 1.85 m`): Mặt trên ở `y = 13.0 m`. Thân trụ đá sa thạch 2 tầng chạm khắc 2 vòng đai vàng + biểu tượng 2 vạch ngọc lam.
2. **Hai Bệ Đá Khảm Đích (`DesertSocketPlate`, script `res://components/puzzle/desert_socket_plate.gd`)**:
   - Đặt sát vách Tây Nam Thềm 1, ngay phía Bắc của tòa tháp 3 tầng `House_UpperNorth_3F_Tower` (`pos = (41.0, 7.0, 109.0)`, mái cao `y = 15.0 m`):
     - `Socket_2Cell` tại ô `(cx = 20, cz = 50)` -> tọa độ thế giới `(41.0, 9.0, 101.0)`: Yêu cầu đúng `required_height_cells = 2`.
     - `Socket_1Cell` tại ô `(cx = 21, cz = 50)` -> tọa độ thế giới `(43.0, 9.0, 101.0)`: Yêu cầu đúng `required_height_cells = 1`.
   - Khi cả 2 bệ đều có đúng khối đá tương ứng đè lên (`is_on == true`):
     - Mở khóa vĩnh viễn **Cổng Đá Sa Thạch Thềm 1 (`DuneGate_T1`)** tại chân cầu thang lên Thềm 2 (`pos = (40.0, 9.0, 89.2)`).
     - Đồng thời, một **Bậc Đá Cổ Phụ Trợ (`RoofStepLedge`)** gắn trên bờ tường Nam (`z = 51`, tại `(41.0, 11.0, 103.2)`) trồi nhẹ lên cao độ `y = 13.8 m`, kết hợp với `Block_1Cell` (`y = 11.0 m`) và `Block_2Cell` (`y = 13.0 m`) tạo thành chuỗi bậc thang hoàn hảo:
       `Sàn Thềm 1 (9.0m) -> Đỉnh Block_1Cell (11.0m) -> Đỉnh Block_2Cell (13.0m) -> Bậc Đá Vách Nam (13.8m) -> Mái Tháp 3F House_UpperNorth_3F_Tower (15.0m) -> Nhảy sang Mái Nhà 2F House_UpperWest_2F (12.72m) nhặt rương VillageRoofSecretChest`.
   - **Lưu ý bảo toàn**: Tuyệt đối không thay đổi vị trí của bất kỳ ngôi nhà nào trong Khu 2 (`House_UpperNorth_3F_Tower` giữ nguyên tại `(41, 7, 109)`, `House_UpperWest_2F` giữ nguyên tại `(41, 7, 119)`).
3. **Vật chặn trên lưới & Đống Cát Lấp**:
   - Các **Khối Đá Chặn Cố Định (`DuneGridBlocker`)** (trụ đá sa thạch thấp `1.8 × 1.5 × 1.8 m`) đặt tại các ô `(19, 48)`, `(22, 47)`, `(24, 49)` buộc người chơi phải tính toán đường đi vòng để đưa `Block_2Cell` (xuất phát tại `(21, 46)`) vào ô `(20, 50)` trước, rồi mới đưa `Block_1Cell` (xuất phát tại `(24, 47)`) vào ô `(21, 50)`.
   - Một **Đống Cát Lấp (`BlowableSandPile`)** phủ lên ô đường đi `(20, 49)` trước mặt `Socket_2Cell`, yêu cầu dùng **Quạt** thổi bay trước khi đẩy đá vào.
4. **Nút Reset Đá Cổ (`DesertResetPedestal`, script `res://components/puzzle/desert_reset_pedestal.gd`)**:
   - Đặt sát vách tường tại `(49.0, 9.0, 101.0)` (ngay cạnh lối vào Thềm 1, dễ tiếp cận mọi lúc).
   - Khi người chơi đánh vào Nút Reset: nút đá lún xuống phát sáng cam vàng, toàn bộ các khối đá thuộc cụm giải đố Thềm 1 lập tức nâng nhẹ lên và trượt mượt về vị trí xuất phát ban đầu.

---

## 3. Chi tiết Cơ chế Giải đố ở Thềm Tây 3 (`y = 17.0 m`)

### 3.1. Thành phần cơ quan
1. **Bệ Dẫm & Bia Ngắm Đích (`PlatePopupTarget` nâng cấp đồ họa sa mạc, tại `DuneGunPuzzle_T3`)**:
   - **Bệ Dẫm (`PlateArea`)**: Đặt tại ô `(cx = 28, cz = 32)` -> tọa độ thế giới `(57.0, 17.0, 65.0)`. Khi người chơi đứng trên bệ, đĩa đá sa thạch khắc cổ ngữ lún xuống và kích hoạt Bia Ngắm Đích trồi lên.
   - **Bia Ngắm Đích (`TargetPillar`)**: Đặt tại ô `(cx = 22, cz = 32)` -> tọa độ thế giới `(45.0, 17.0, 65.0)`.
   - **Tường Đá Chắn Giữa (`DuneShotBlocker_Center`)**: Đặt tại `(cx = 25, cz = 32)` và `(cx = 25, cz = 31)` -> tọa độ `(51.0, 17.0, 65.0)` và `(51.0, 17.0, 63.0)`, chặn hoàn toàn đường bắn thẳng từ Bệ Dẫm `(28, 32)` sang Bia Ngắm `(22, 32)`.
2. **Hai Khối Đá Phản Xạ 90° (`DesertReflectorBlock`, script `res://components/puzzle/desert_reflector_block.gd`)**:
   - Kế thừa cơ chế đẩy từng ô (`1 ô = 2.0 m` mỗi lần đánh bằng bất kỳ vũ khí nào) giống khối đá ở Thềm 1, không xoay góc.
   - **Cấu tạo hình ảnh**: Khối đá sa thạch vuông vức `1.8 × 1.8 × 1.8 m`, ở tâm có rãnh dẫn năng lượng vuông góc 90° bằng đồng vàng và gương tinh thể ngọc lam đặt chéo 45° tại góc phản xạ, thể hiện rõ 2 cửa nhận/phản đạn vuông góc nhau.
   - **Quy tắc phản xạ đạn (`GunBullet`)**:
     - `Reflector_SW` (cửa nhận/phản ở mặt **Nam (`+Z`)** và mặt **Tây (`-X`)**): Đạn bay theo hướng Bắc (`-Z`, từ Nam tới) chạm vào khối sẽ đổi hướng **90° sang Tây (`-X`)** (và ngược lại). Cần đẩy vào ô đích `(cx = 28, cz = 29)` -> `(57.0, 17.0, 59.0)`.
     - `Reflector_ES` (cửa nhận/phản ở mặt **Đông (`+X`)** và mặt **Nam (`+Z`)**): Đạn bay theo hướng Tây (`-X`, từ Đông tới) chạm vào khối sẽ đổi hướng **90° xuống Nam (`+Z`)** (và ngược lại). Cần đẩy vào ô đích `(cx = 22, cz = 29)` -> `(45.0, 17.0, 59.0)`.
3. **Đống Cát Lấp (cần dùng Quạt thổi bay) & Khối Đá Chặn (không thổi bay được)**:
   - **Đống Cát Lấp (`BlowableSandPile`, script `res://components/puzzle/blowable_sand_pile.gd`)**:
     - Đặt tại các ô `(28, 29)` và `(24, 29)`.
     - Chặn không cho đẩy khối đá qua và chặn đạn cho đến khi người chơi dùng **Quạt** (`FanWindWave`, `FanTornado`, hoặc đòn đánh khi cầm `Fan`) thổi tung đống cát (hiệu ứng cát bay tản mát và biến mất).
   - **Khối Đá Chặn Cố Định (`DuneGridBlocker`)**:
     - Đặt tại `(25, 32)`, `(25, 31)`, `(26, 29)`, `(21, 30)` làm vật cản cố định trên lưới (Quạt thổi không bay) để người chơi phải tính toán đường đẩy 2 khối phản xạ `Reflector_SW` (xuất phát tại `(27, 31)`) và `Reflector_ES` (xuất phát tại `(23, 31)`) vào đúng 2 góc `(28, 29)` và `(22, 29)`.
4. **Nút Reset Đá Cổ Thềm 3 (`DuneResetSwitch_T3`)**:
   - Đặt sát tường Đông Thềm 3 tại `(61.0, 17.0, 67.0)` để reset vị trí 2 khối phản xạ 90° (và khôi phục trạng thái nếu đẩy kẹt vào góc tường).
5. **Hành vi đường đạn trên Bệ Dẫm (`GunBullet` + `Foxy3D`)**:
   - Khi người chơi đứng trên `PlatePopupTarget` và bắn Súng:
     - Hướng bắn không bị hút lệch sang các vật thể `tail_hittable` thông thường quanh người chơi (chỉ tự nhắm vào quái sống hoặc `TargetBody` nếu nhìn thẳng và không bị tường chắn; còn lại bắn chuẩn theo hướng người chơi đang nhìn / điều khiển).
     - Khi đạn chạm `DesertReflectorBlock` đúng cửa nhận: tâm đạn căn chỉnh vào trục tâm khối phản xạ, xoay vector `direction` đúng 90°, đặt lại quãng đường bay để bay tiếp cho tới khi chạm tường/vật cản cứng hoặc trúng `TargetBody` của `PlatePopupTarget`.
     - Khi trúng `TargetBody`, mở khóa vĩnh viễn **Cổng Đá Sa Thạch Thềm 3 (`DuneGate_T3`)** tại `(40.0, 17.0, 57.2)` dẫn lên Thềm 4!
