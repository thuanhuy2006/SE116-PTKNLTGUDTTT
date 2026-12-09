# Kế hoạch Thực hiện: Bộ Đạo Cụ Lều Trại Du Mục & Tiền Trạm Cổng Nối Khu 2 - Khu 3

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Dựng lại 3 model đạo cụ sa mạc (Lều lớn, Lều nhỏ, Lửa trại có giá treo nồi) bằng Blender 5.2 đạt chuẩn chất lượng PBR/stylized, sau đó nâng cấp cổng `VillageNorthGate` và quy hoạch tiền trạm dừng chân nối Khu 2 và Khu 3 trong `desert_region.tscn`.

**Architecture:** Sử dụng Blender 5.2 Cycles để sinh hình học bmesh, vật liệu nẹp thớ vải du mục và vân gỗ tự nhiên; xuất GLB sang Godot; cập nhật scene `levels/desert/desert_region.tscn` và kiểm thử tự động bằng bộ test Godot headless.

**Tech Stack:** Blender 5.2.3 (Python API, Cycles Render), Godot 4.7.2, GDScript, GLTF/GLB PBR.

**Spec:** `docs/superpowers/specs/2026-11-11-desert-nomad-camp-design.md`

## Global Constraints
- Phong cách mỹ thuật: Sa mạc phong hóa, vải bạt màu đỏ gạch / cam đất / trắng ngà, gỗ mộc, đá sa thạch vàng ấm.
- Tuân thủ quy trình nghiêm ngặt: Dựng từng model -> render ảnh góc nhìn đa chiều -> gửi người dùng duyệt trước -> khi người dùng đồng ý mới xuất GLB và tích hợp vào Godot.
- Đảm bảo 100% các unit test hiện có không bị gãy vỡ sau khi cập nhật scene.

## Review Focus
- Kích thước Lều lớn: Chiều cao cửa lều $\ge 3.0\text{m}$ để nhân vật Fox đi lại tự nhiên không bị kẹt va chạm.
- Lều nhỏ: Khung chữ A và cọc xà nóc không nhô quá khổ $4.2\text{m} \times 3.2\text{m}$.
- Lửa trại: Chân đế và vòng đá tiếp xúc phẳng tại $Z = 0$, không lơ lửng trên mặt cát.
- Cổng nối Khu 2 - Khu 3: Cánh cổng phiến đá và 2 trụ cổng căn đúng cao độ $y = 7.0\text{m}$, không lệch khớp hèm trượt.
- Cơ chế giải đố Súng: Tầm nhìn từ bệ dẫm đến bia ngắm không bị che khuất bởi lều hay lửa trại.

---

### Task 1: Model 1 - Lều Du Mục Lớn (TornTentLarge)

**Files:**
- Create: `assets/models/desert/build_torn_tent_large.py`
- Create: `assets/models/desert/export_torn_tent_large.py`
- Produce: `assets/models/desert/desert_tent_large.glb`
- Modify: `entities/objects/desert/torn_tent_large.tscn`

- [x] **Step 1: Viết script `build_torn_tent_large.py` dựng hình và render trên Blender 5.2**
  - Khung xà nóc gỗ tròn, 4 cọc góc nghiêng, cọc cắm cát và dây néo thừng.
  - Mái bạt sọc đỏ gạch - cam đất - trắng ngà có viền và hàng cờ đuôi nheo tam giác rủ xuống.
  - Thảm cói dệt thô lót sàn có viền đỏ.
  - Thiết lập camera 3 góc: Toàn cảnh Isometric 3/4, Cận cảnh mái hiên & thảm cói, và Phối cảnh tầm mắt nhân vật.
- [x] **Step 2: Chạy Blender render 3 ảnh và lưu `.blend`**
  - Run: `& "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python assets/models/desert/build_torn_tent_large.py`
  - Output: `assets/models/desert/renders/tent_large_overview.png`, `tent_large_closeup.png`, `tent_large_eye_level.png`
- [x] **Step 3: Cập nhật artifact review và trình bày cho người dùng duyệt**
- [x] **Step 4: Sau khi duyệt, chạy script xuất file `desert_tent_large.glb`**
- [x] **Step 5: Re-import vào Godot và cập nhật `torn_tent_large.tscn`**

---

### Task 2: Model 2 - Lều Du Mục Nhỏ Chữ A (TornTentSmall)

**Files:**
- Create: `assets/models/desert/build_torn_tent_small.py`
- Create: `assets/models/desert/export_torn_tent_small.py`
- Produce: `assets/models/desert/desert_tent_small.glb`
- Modify: `entities/objects/desert/torn_tent_small.tscn`

- [x] **Step 1: Viết script `build_torn_tent_small.py` dựng hình và render trên Blender 5.2**
  - Dáng chữ A: cọc nóc dốc nghiêng và cọc chống đứng phía trước.
  - Vải bạt vàng cát phong hóa, miếng vá bạt đỏ gạch may nẹp.
  - Cuộn thảm/chiếu ngủ bọc da cuộn tròn nép bên sườn lều.
- [x] **Step 2: Chạy Blender render và lưu `.blend`**
  - Run: `& "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python assets/models/desert/build_torn_tent_small.py`
- [x] **Step 3: Cập nhật artifact review và trình bày cho người dùng duyệt**
- [x] **Step 4: Sau khi duyệt, xuất GLB và tích hợp vào `torn_tent_small.tscn`**

---

### Task 3: Model 3 - Lửa Trại Tàn Có Giá 3 Chân (DesertExtinguishedCampfire)

**Files:**
- Create: `assets/models/desert/build_campfire.py`
- Create: `assets/models/desert/export_campfire.py`
- Produce: `assets/models/desert/desert_campfire.glb`
- Modify: `entities/objects/desert/desert_extinguished_campfire.tscn`

- [ ] **Step 1: Viết script `build_campfire.py` dựng hình và render trên Blender 5.2**
  - Vòng đá sa thạch quây tròn tự nhiên.
  - Lõi củi than hóa đen xám xếp chéo, vết tro tàn sẫm màu trên cát.
  - Giá 3 chân (tripod) bằng 3 cọc gỗ buộc dây thừng, móc xích treo nồi kim loại cổ.
- [ ] **Step 2: Chạy Blender render và lưu `.blend`**
  - Run: `& "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" --background --python assets/models/desert/build_campfire.py`
- [ ] **Step 3: Cập nhật artifact review và trình bày cho người dùng duyệt**
- [ ] **Step 4: Sau khi duyệt, xuất GLB và tích hợp vào `desert_extinguished_campfire.tscn`**

---

### Task 4: Quy Hoạch Tiền Trạm Cổng Nối Khu 2 - Khu 3 (VillageNorthGate)

**Files:**
- Modify: `tools/patch_desert_area3.gd` (hoặc tạo tool patch tiền trạm `tools/patch_village_north_gate.gd`)
- Modify: `levels/desert/desert_region.tscn`
- Test: `tests/test_desert_area3_puzzles.gd`
- Test: `tests/desert_region_autotest.gd`

- [ ] **Step 1: Viết logic nâng cấp `VillageNorthGate`**
  - Gắn model cánh cổng phiến đá `desert_ruin_gate.glb`.
  - Bổ sung cặp trụ đá cự thạch `desert_ruin_pillar.glb` ở $x = 53.45$ và $x = 58.55$.
- [ ] **Step 2: Bố trí Tiền trạm du mục trước cổng**
  - Đặt Lều du mục nép tại góc đường ($x \approx 49, z \approx 111$).
  - Đặt Lửa trại tàn có giá treo nồi bên cạnh lều ($x \approx 52, z \approx 115$).
  - Đặt bình gốm phế tích `DestructibleContainer`.
- [ ] **Step 3: Cân chỉnh cụm giải đố Súng `VillageNorthGatePlateTarget`**
  - Bệ dẫm `PlateArea` đặt tại vị trí trung tâm thoáng đãng.
  - Bia ngắm `TargetPillar` nhô lên ở góc tường phế tích đối diện, đảm bảo góc bắn thẳng hàng, rõ ràng.
- [ ] **Step 4: Áp dụng bản patch vào `desert_region.tscn`**
- [ ] **Step 5: Chạy toàn bộ unit tests và autotest xác nhận 100% PASS**
