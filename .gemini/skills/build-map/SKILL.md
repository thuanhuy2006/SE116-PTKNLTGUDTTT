---
name: build-map
description: Use when modifying, adding, deleting objects or redesigning maps/levels in Godot (e.g. desert_region, forest_main, jungle), or when synchronizing manual scene (.tscn) edits into procedural builder scripts (.gd) before rebuilding maps.
---

# Build Map & Scene-to-Code Synchronization

## Overview

Trong dự án Foxy Adventure, các màn chơi (như Sa mạc `desert_region.tscn`, Rừng rậm `jungle.tscn`, `forest_main.tscn`) được dựng khung và địa hình bằng các builder script chuyên dụng nằm trong `tools/` (ví dụ `desert_region_builder.gd`, `forest_main_builder.gd`).

**Nguyên tắc tối thượng: BẢO TOÀN DỮ LIỆU BẢN ĐỒ**
> [!CAUTION]
> **TUYỆT ĐỐI KHÔNG ĐƯỢC CHẠY SCRIPT BUILD (`build_<map>.gd`) KHI CHƯA ĐỒNG BỘ!**
> Việc chạy script runner trong `tools/` với cờ `OVERWRITE = true` sẽ **GHI ĐÈ HOÀN TOÀN** file `.tscn`. Mọi object, decor, quái, câu đố, ánh sáng được thêm hoặc tinh chỉnh thủ công trong Godot Editor sẽ bị **XÓA SẠCH KHÔNG THỂ KHÔI PHỤC** nếu chưa được trích xuất vào code `.gd`.

---

## Bảng Ánh Xạ Bản Đồ (Mapping Table)

Trước khi thực hiện bất kỳ thao tác nào liên quan đến bản đồ, tra cứu đúng bộ 3 file tương ứng:

| Khu vực / Màn chơi | File Scene (.tscn) | Script Builder (.gd) | Script Runner (.gd) | Ghi chú |
|---|---|---|---|---|
| **Sa Mạc** (Desert Region) | `levels/desert/desert_region.tscn` | `tools/desert_region_builder.gd` | `tools/build_desert_region.gd` | 17 khu vực, Kim tự tháp, Sa mạc 3D |
| **Rừng Rậm** (Jungle - Màn 1-1) | `levels/forest/jungle.tscn` | `tools/jungle_builder.gd` | `tools/build_jungle.gd` | Main scene hiện tại, Foxy3D |
| **Rừng Chính** (Forest Main) | `levels/forest/forest_main.tscn` | `tools/forest_main_builder.gd` | `tools/build_forest_main.gd` | Bản đồ rừng mở rộng |
| **Rừng Cũ** (Forest Region) | `levels/forest/forest_region.tscn` | `tools/forest_region_builder.gd` | `tools/build_forest_region.gd` | Di sản (Echo) – Hạn chế can thiệp |

---

## Luồng Xử Lý Chuẩn (Standard Workflow)

Hệ thống hoạt động theo chiến lược **Scene-First**:

```mermaid
flowchart TD
    A[Yêu cầu liên quan đến bản đồ] --> B{Loại yêu cầu?}
    B -->|Thêm / Sửa / Xóa Object nhỏ lẻ| C[Sửa trực tiếp file .tscn]
    C --> D[Kiểm tra & Báo cáo kết quả]
    B -->|Đổi địa hình GridMap / Yêu cầu Rebuild| E[BƯỚC 1: Quét và So sánh .tscn với .gd]
    E --> F[BƯỚC 2: Trích xuất Object/Thuộc tính từ .tscn sang .gd]
    F --> G[BƯỚC 3: Cập nhật thay đổi địa hình mới vào .gd]
    G --> H[BƯỚC 4: Kiểm tra trạng thái Git]
    H --> I[BƯỚC 5: Hướng dẫn chạy Runner Script trong Godot Editor]
```

### 1. Khi chỉ Thêm / Sửa / Xóa Object nhỏ lẻ (Props, Decor, Puzzle)
- **Thực hiện trực tiếp trên file `.tscn`**: Không cần chạy script build lại map.
- Đảm bảo khai báo đúng `[ext_resource]`, `[node]`, `transform`, parent path và các thuộc tính tương ứng trong file `.tscn`.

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
- Tìm đúng hàm khu vực trong `.gd` (ví dụ node parent là `Regions/R01_AoLang` -> tìm đoạn code xử lý R01 trong `_build_17_regions_and_puzzles()`).
- Nếu là object đã có trong `.gd`: Cập nhật lại dòng tọa độ hoặc tham số của nó.
- Nếu là object mới:
  1. Kiểm tra hằng số scene ở đầu file `.gd`. Nếu chưa có, thêm:
     ```gdscript
     const MY_NEW_OBJECT_SCENE := "res://entities/objects/path/to/object.tscn"
     ```
  2. Thêm lệnh khởi tạo và đặt vị trí:
     ```gdscript
     _place_scene(r1, MY_NEW_OBJECT_SCENE, "NodeName", Vector3(x, y, z), rot_y, scale)
     ```
  3. Cập nhật thuộc tính tùy biến, group, metadata và signal (nếu có):
     ```gdscript
     var obj: Node3D = ... # hoặc gán thuộc tính sau khi _place_scene
     obj.add_to_group("tail_hittable")
     obj.custom_prop = true
     obj.some_signal.connect(_on_some_signal)
     ```

#### BƯỚC 3: Cập nhật các thay đổi địa hình hoặc layout mới vào `.gd`
Sau khi các object thủ công đã được bảo toàn trong `.gd`, tiến hành sửa logic địa hình, GridMap, bậc thang, hoặc vách đá theo yêu cầu của người dùng trong file `.gd`.

#### BƯỚC 4: Kiểm tra trạng thái an toàn (Git Pre-flight)
Trước khi người dùng chạy script build:
- Kiểm tra `git status`.
- Nhắc nhở người dùng đảm bảo đã commit hoặc có thể khôi phục bằng Git nếu kết quả build không như ý muốn.

#### BƯỚC 5: Hướng dẫn chạy Runner Script
1. Đảm bảo cờ `const OVERWRITE := true` trong file runner (ví dụ `tools/build_desert_region.gd`).
2. Hướng dẫn người dùng:
   - Mở file runner tương ứng trong Godot Script Editor.
   - Nhấn **`Ctrl+Shift+X`** (hoặc chọn menu **File → Run**).
   - Kiểm tra thông báo hoàn thành tại bảng Output của Godot.

---

## Hướng Dẫn Trích Xuất Cú Pháp từ `.tscn` sang GDScript

### 1. Phân tích Node trong `.tscn`
Cấu trúc mẫu trong `.tscn`:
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
- **Position (Vị trí)**: `Vector3(px, py, pz)` -> `Vector3(30.5, 2.0, 95.0)`.
- **Scale (Tỷ lệ)**: Độ dài vector của cột X/Y/Z: `scale = Vector3(xx, xy, xz).length()` (thường tỷ lệ đều = 1.0).
- **Rotation Y (Góc quay quanh trục Y)**: `atan2(xz, xx)` -> `atan2(0.5, 0.866025) ≈ 0.5236` rad (tức 30°).

### 3. Sinh mã tương ứng trong builder `.gd`
```gdscript
# 1. Hằng số ở đầu file builder .gd (nếu chưa có):
const DESERT_TREE_SCENE := "res://entities/objects/desert/desert_tree.tscn"

# 2. Trong hàm _build_17_regions_and_puzzles() tại mục R01_AoLang:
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
| **Chạy build script khi chưa kiểm tra `.tscn`** | Mất sạch các node người dùng tự thêm trong Godot Editor. | BẮT BUỘC đọc và đối chiếu diff của `.tscn` trước khi chạm vào runner script. |
| **Gom bừa object mới vào cuối file thay vì đúng Region** | Cây node bị xáo trộn, logic camera/area/unload theo khu vực bị lỗi. | Phải phân tích `parent` path trong `.tscn` để đưa vào đúng block hàm khu vực tương ứng. |
| **Bỏ quên rotation và scale** | Object quay sai hướng hoặc bị biến dạng khi tái sinh. | Trích xuất chính xác góc xoay Y và scale từ ma trận Transform3D. |
| **Quên đặt `OVERWRITE := true`** | Runner script chạy nhưng không cập nhật file `.tscn`. | Kiểm tra file runner `tools/build_<map>.gd`, bật `OVERWRITE := true`. |
| **Quên kết nối Signal / Custom property** | Cơ chế gameplay hoặc giải đố của vật thể bị tê liệt sau khi build. | Trích xuất đầy đủ các khối `[connection]` và biến tùy biến vào code sinh node. |
