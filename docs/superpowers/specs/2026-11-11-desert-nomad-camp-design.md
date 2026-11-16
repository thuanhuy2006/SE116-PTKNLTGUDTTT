# Thiết kế Kỹ thuật & Mỹ thuật: Bộ Đạo cụ Lều Trại Du Mục & Tiền Trạm Cổng Nối Khu 2 - Khu 3 (Desert Region)

## 1. Mục tiêu & Bối cảnh
- **Mục tiêu:** Nâng cấp toàn diện chất lượng mỹ thuật của các model lều trại du mục và lửa trại trong `desert_region` từ `ArrayMesh` tạo bằng mã nguồn sang model 3D chuyên nghiệp dựng bằng Blender 5.2 (với vật liệu PBR, thớ vải, vân gỗ và chi tiết sắc nét).
- **Quy hoạch cảnh quan:** Tái cấu trúc khu vực trước cổng nối Khu 2 (Thung Lũng Làng) và Khu 3 (Cồn Cát) tại `VillageNorthGate` ($x=56, y=7, z=103.6$), nâng cấp cổng phế tích và tạo thành một tiền trạm du mục sinh động, logic về mặt dẫn dắt giải đố.

---

## 2. Chi tiết Thiết kế 3 Model Đạo Cụ

### Model 1: Lều du mục lớn (TornTentLarge)
- **Kích thước bao:** Khung $6.2\text{m} \times 4.6\text{m} \times 4.2\text{m}$, cửa lều cao thoáng lọt nhân vật Fox di chuyển.
- **Tạo hình & Vật liệu:**
  - Mái bạt sọc du mục sa mạc phong hóa: Đỏ gạch (terracotta), cam đất và trắng ngà; thớ vải dệt thô ráp, nếp gấp mềm mại tự nhiên.
  - Hàng cờ đuôi nheo tam giác (pennants) rủ xuống trước mái lều.
  - Bộ khung gỗ: Xà nóc lớn tròn đầu, 4 cọc đứng góc vát mộc mạc, các dây thừng néo căng cọc đóng chặt xuống cát.
  - Chiếu cói dệt thô (straw mat) lót sàn có viền thổ cẩm đỏ cam.
  - Bên trong lều có các cọc đỡ và chiều sâu bóng đổ chân thực (không bị hốc đen bệt).

### Model 2: Lều du mục nhỏ chữ A (TornTentSmall)
- **Kích thước bao:** Khung $4.2\text{m} \times 3.2\text{m} \times 3.1\text{m}$.
- **Tạo hình & Vật liệu:**
  - Dáng lều chữ A dốc nghiêng: cọc nóc chéo và cọc chống trước bằng gỗ phong hóa.
  - Vải bạt màu vàng cát phong hóa, có miếng vá bạt màu đỏ gạch đồng bộ với lều lớn.
  - Cuộn chiếu ngủ/bạt cuốn bọc dây da nép sát chân sườn lều.

### Model 3: Lửa trại tàn có giá 3 chân treo nồi (DesertExtinguishedCampfire)
- **Kích thước bao:** Đường kính $\sim 1.8\text{m} - 2.0\text{m}$, chiều cao giá 3 chân $\sim 1.6\text{m}$.
- **Tạo hình & Vật liệu:**
  - Vòng đá sa thạch tự nhiên quây tròn lòng bếp.
  - Các khúc củi than hóa đen xám xếp chéo, tro tàn sẫm màu loang trên nền cát.
  - Giá 3 chân (Tripod) bằng cành gỗ khô buộc dây thừng ở đỉnh.
  - Một nồi kim loại cổ/ấm nước treo lơ lửng bằng móc xích ở giữa lòng bếp.

---

## 3. Quy hoạch Khu vực Trước Cổng Nối Khu 2 - Khu 3 (VillageNorthGate)
- **Cổng đá `VillageNorthGate`:**
  - Thay thế khối hộp màu nâu tạm thời bằng cánh cổng phiến đá cự thạch [`desert_ruin_gate.glb`](file:///c:/Github/SE116-PTKNLTGUDTTT/assets/models/puzzles/desert/desert_ruin_gate.glb).
  - Lắp đặt cặp trụ đá cự thạch [`desert_ruin_pillar.glb`](file:///c:/Github/SE116-PTKNLTGUDTTT/assets/models/puzzles/desert/desert_ruin_pillar.glb) ở hai bên ray trượt cổng.
- **Tiền trạm du mục trước cổng:**
  - Bố trí 1 lều du mục và 1 đống lửa trại tàn nép gọn gàng ở góc sân (không chắn tầm nhìn giải đố).
  - Đặt thêm bình gốm phế tích và thùng gỗ vỡ tạo không khí trạm dừng chân.
- **Cơ chế câu đố Súng (`VillageNorthGatePlateTarget`):**
  - Căn chỉnh bệ dẫm `PlateArea` và trụ bia ngắm `TargetPillar` ở góc ngắm thuận lợi, tầm nhìn thoáng thẳng về hướng cổng, mở cổng bước lên cầu thang vào Khu 3.

---

## 4. Lộ trình Thực hiện Tuần tự
1. **Bước 1 (Hiện tại):** Dựng script Blender, tạo texture và render ảnh xem trước cho **Model 1: Lều du mục lớn (`TornTentLarge`)**.
2. **Bước 2:** Trình bày ảnh render cho người dùng duyệt; sau khi duyệt thì xuất GLB và tích hợp vào dự án.
3. **Bước 3:** Tiến hành dựng và duyệt **Model 2: Lều du mục nhỏ (`TornTentSmall`)**.
4. **Bước 4:** Tiến hành dựng và duyệt **Model 3: Lửa trại (`DesertExtinguishedCampfire`)**.
5. **Bước 5:** Nâng cấp cổng `VillageNorthGate` và quy hoạch hoàn thiện cảnh quan tiền trạm trước cổng trong `desert_region.tscn`, chạy toàn bộ unit tests kiểm tra $100\%$ đạt chuẩn.
