---
name: build-map
description: Use when modifying, adding, deleting objects or redesigning maps/levels in Godot (e.g. desert_region_v3, desert_region, forest_main, jungle), or when synchronizing manual scene (.tscn) edits into procedural builder scripts (.gd) before rebuilding maps.
---

# Build Map & Scene-to-Code Synchronization

## Overview

Trong dự án Foxy Adventure, các màn chơi (như Sa mạc `desert_region_v3.tscn`, `desert_region.tscn`, Rừng rậm `jungle.tscn`, `forest_main.tscn`) được dựng khung và địa hình bằng các builder script chuyên dụng nằm trong `tools/`.

**Nguyên tắc bắt buộc (2 luật cốt lõi):**
1. **BẢO TOÀN DỮ LIỆU BẢN ĐỒ:**
   > [!CAUTION]
   > **TUYỆT ĐỐI KHÔNG ĐƯỢC CHẠY SCRIPT BUILD (`build_<map>.gd`) KHI CHƯA ĐỒNG BỘ!**
   > Việc chạy script runner trong `tools/` với cờ `OVERWRITE = true` (hoặc script build ghi đè `.tscn`) sẽ **GHI ĐÈ HOÀN TOÀN** file `.tscn`. Mọi chỉnh sửa thủ công trong Godot Editor sẽ bị **XÓA SẠCH** nếu chưa trích xuất vào code `.gd`.
2. **CHỈ INSTANCE SCENE OBJECT CÓ SẴN:**
   - Script dựng map (`tools/*_builder.gd`, `*_decor.gd`, `*_gameplay.gd`) **chỉ được instance scene `.tscn` có sẵn**, tuyệt đối không tự tạo `BoxMesh`/`ArrayMesh`/`CSG` trực tiếp trong map builder (chỉ trừ địa hình `ForestTerrain`, nước `FlowWater`, và trigger/collider vô hình).
   - Trước khi thêm object vào map, bắt buộc tra [entities/objects/CATALOG.md](../../../entities/objects/CATALOG.md).
   - **REQUIRED SUB-SKILL:** Nếu object chưa có trong `CATALOG.md` hoặc cần sửa hình khối của object hiện có, PHẢI dùng skill **`build-object`** (tạo scene riêng + render 4 góc + chờ người dùng duyệt) **trước** khi quay lại `build-map` để đặt vào map.

---

## Bảng Ánh Xạ Bản Đồ (Mapping Table)

| Khu vực / Màn chơi | File Scene (.tscn) | Script Builder (.gd) | Script Runner (.gd) | Ghi chú |
|---|---|---|---|---|
| **Sa Mạc V3** (Desert V3) | `levels/desert/desert_region_v3.tscn` | `tools/desert_v3_builder.gd` (+ `_layout`, `_decor`, `_gameplay`) | `tools/build_desert_v3.gd` | Bản V3 chính dùng `ForestTerrain` |
| **Sa Mạc cũ** (Desert Region) | `levels/desert/desert_region.tscn` | `tools/desert_region_builder.gd` | `tools/build_desert_region.gd` | Bản cũ (GridMap) |
| **Rừng Rậm** (Jungle - Màn 1-1) | `levels/forest/jungle.tscn` | `tools/jungle_builder.gd` | `tools/build_jungle.gd` | Main scene, Foxy3D |
| **Rừng Chính** (Forest Main) | `levels/forest/forest_main.tscn` | `tools/forest_main_builder.gd` | `tools/build_forest_main.gd` | Bản đồ rừng mở rộng |
| **Rừng Cũ** (Forest Region) | `levels/forest/forest_region.tscn` | `tools/forest_region_builder.gd` | `tools/build_forest_region.gd` | Di sản (Echo) – Hạn chế can thiệp |

---

## Luồng Xử Lý Chuẩn (Standard Workflow)

```mermaid
flowchart TD
    A[Yêu cầu liên quan đến bản đồ] --> O{Object mới hoặc sửa hình khối?}
    O -->|Có| BO[Dùng skill build-object: tạo/sửa + render 4 góc + chờ duyệt]
    BO --> B{Loại thao tác trên map?}
    O -->|Đã có sẵn trong CATALOG.md| B
    B -->|Thêm / Sửa / Xóa Object nhỏ lẻ| C[Sửa trực tiếp file .tscn hoặc placement nhỏ nếu chưa cần rebuild]
    C --> D[Kiểm tra & Báo cáo kết quả]
    B -->|Đổi địa hình / Yêu cầu Rebuild| E[BƯỚC 1: Quét và So sánh .tscn với .gd]
    E --> F[BƯỚC 2: Trích xuất Object/Thuộc tính từ .tscn sang .gd]
    F --> G[BƯỚC 3: Cập nhật thay đổi địa hình mới vào .gd]
    G --> H[BƯỚC 4: Kiểm tra trạng thái Git]
    H --> I[BƯỚC 5: Chạy Runner Script & kiểm thử]
```

### 1. Khi chỉ Thêm / Sửa / Xóa Object nhỏ lẻ (Props, Decor, Puzzle)
- Kiểm tra object trong `entities/objects/CATALOG.md`. Nếu thiếu hoặc cần sửa mesh -> dừng và chạy `build-object` trước.
- Với thao tác đặt/di chuyển nhỏ trên scene chỉnh tay: sửa trên file `.tscn` (đảm bảo đúng `[ext_resource]`, `[node]`, `transform`, parent path), hoặc cập nhật thẳng script `desert_v3_*.gd` nếu map đó hoàn toàn do builder quản lý và chưa có sửa tay ngoài code (phải đối chiếu git/diff `.tscn` trước).

### 2. Khi cần Đổi địa hình lớn hoặc có yêu cầu "Build lại map"
Bắt buộc thực hiện đầy đủ quy trình 5 bước sau:

#### BƯỚC 1: Quét và đối chiếu `.tscn` với builder `.gd`
Đọc file `.tscn` hiện tại và so sánh với file builder `.gd` để lập danh sách:
1. **Node mới**: Có trong `.tscn` nhưng chưa có hàm `_place_scene` / khai báo trong `.gd`.
2. **Node bị thay đổi Transform**: Node đã có trong `.gd` nhưng tọa độ (`transform`) trong `.tscn` bị xê dịch do user kéo thả trong Editor.
3. **Node bị xóa**: Có trong `.gd` nhưng đã bị xóa khỏi `.tscn`.
4. **Thuộc tính tùy biến / Signal / Metadata**: Các biến export, signal connection, groups gắn trên node trong `.tscn`.

#### BƯỚC 2: Trích xuất và cập nhật vào file builder `.gd`
Định vị đúng theo **Node Cha / Region**:
- Tìm đúng hàm khu vực trong `.gd` (ví dụ node parent là `Regions/R01_AoLang` -> đoạn code R01; hoặc đúng module `desert_v3_layout.gd` / `desert_v3_decor.gd` / `desert_v3_gameplay.gd`).
- Nếu là object đã có trong `.gd`: Cập nhật lại dòng tọa độ hoặc tham số của nó.
- Nếu là object mới (đã có `.tscn` đã được duyệt trong `CATALOG.md`):
  1. Khai báo hằng số scene ở đầu file `.gd`:
     ```gdscript
     const MY_NEW_OBJECT_SCENE := "res://entities/objects/<biome>/<object>.tscn"
     ```
  2. Thêm lệnh khởi tạo và đặt vị trí (KHÔNG dựng mesh bằng `BoxMesh`/`ArrayMesh` trong builder):
     ```gdscript
     _place_scene(parent_node, MY_NEW_OBJECT_SCENE, "NodeName", Vector3(x, y, z), rot_y, scale)
     ```
  3. Cập nhật thuộc tính tùy biến, group, metadata và signal (nếu có).

#### BƯỚC 3: Cập nhật các thay đổi địa hình hoặc layout mới vào `.gd`
Sau khi các object thủ công đã được bảo toàn trong `.gd`, tiến hành sửa logic địa hình, `ForestTerrain`/GridMap, bậc thang, hoặc vách đá trong file `.gd`.

#### BƯỚC 4: Kiểm tra trạng thái an toàn (Git Pre-flight)
Trước khi chạy script build: kiểm tra `git status` để chắc chắn không làm mất sửa đổi thủ công chưa lưu.

#### BƯỚC 5: Chạy Runner Script & kiểm thử
- Với `desert_v3`: `godot --path . -s tools/build_desert_v3.gd --quit` (chú ý non-headless để nạp đủ buffer MultiMesh nếu sửa decor), rồi chạy bộ test trong `tests/`.
- Với map dùng `OVERWRITE` runner trong Editor: mở file `tools/build_<map>.gd`, đảm bảo `OVERWRITE := true`, nhấn `Ctrl+Shift+X` (hoặc **File → Run**).

---

## Hướng Dẫn Trích Xuất Cú Pháp từ `.tscn` sang GDScript

### 1. Phân tích Node trong `.tscn`
```tscn
[ext_resource type="PackedScene" uid="uid://c6p1v8m2t4q1" path="res://entities/objects/desert/desert_tree.tscn" id="1_abcde"]

[node name="NomadTree_01" parent="Regions/R01_AoLang" instance=ExtResource("1_abcde")]
transform = Transform3D(0.866025, 0, 0.5, 0, 1, 0, -0.5, 0, 0.866025, 30.5, 2.0, 95.0)
size = 2
metadata/custom_tag = "special"

[connection signal="tree_cut" from="NomadTree_01" to="." method="_on_nomad_tree_cut"]
```

### 2. Quy đổi Transform3D sang GDScript
Ma trận `Transform3D(xx, xy, xz, yx, yy, yz, zx, zy, zz, px, py, pz)`:
- **Position**: `Vector3(px, py, pz)` -> `Vector3(30.5, 2.0, 95.0)`.
- **Scale**: Độ dài vector cột X/Y/Z: `Vector3(xx, xy, xz).length()`.
- **Rotation Y**: `atan2(xz, xx)` -> `atan2(0.5, 0.866025) ≈ 0.5236` rad (30°).

### 3. Sinh mã tương ứng trong builder `.gd`
```gdscript
const DESERT_TREE_SCENE := "res://entities/objects/desert/desert_tree.tscn"

var tree_inst: Node3D = _place_scene(r1, DESERT_TREE_SCENE, "NomadTree_01", Vector3(30.5, 2.0, 95.0), 0.5236, 1.0)
if tree_inst:
    tree_inst.set("size", 2)
    tree_inst.set_meta("custom_tag", "special")
    if tree_inst.has_signal("tree_cut") and _root.has_method("_on_nomad_tree_cut"):
        tree_inst.connect("tree_cut", Callable(_root, "_on_nomad_tree_cut"))
```

---

## Danh Sách Lỗi Thường Gặp (Red Flags & Pitfalls)

| Vi phạm | Hậu quả | Biện pháp bắt buộc |
|---|---|---|
| **Tạo `BoxMesh`/mesh trực tiếp trong map builder** | Không tái sử dụng được, không có cảnh duyệt Blender/Godot. | Dừng ngay, chuyển sang skill `build-object` tạo scene `.tscn` và duyệt trước. |
| **Chạy build script khi chưa kiểm tra `.tscn`** | Mất sạch các node người dùng tự thêm trong Godot Editor. | Đọc và đối chiếu diff của `.tscn` trước khi chạy runner script. |
| **Gom bừa object mới vào cuối file thay vì đúng Region** | Cây node bị xáo trộn, logic camera/area theo khu vực bị lỗi. | Phân tích `parent` path trong `.tscn` để đưa vào đúng hàm khu vực. |
| **Bỏ quên rotation, scale, signal hoặc custom property** | Quay sai hướng, biến dạng, hoặc hỏng cơ chế giải đố. | Trích xuất đầy đủ Transform3D, `[connection]`, biến export và metadata. |
| **Quên đặt `OVERWRITE := true`** | Runner script chạy nhưng không cập nhật file `.tscn`. | Kiểm tra `tools/build_<map>.gd` trước khi chạy. |
