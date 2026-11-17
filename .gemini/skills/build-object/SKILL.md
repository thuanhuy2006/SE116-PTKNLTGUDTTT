---
name: build-object
description: Use when creating a new 3D object, prop, tree, rock, puzzle piece, or building for a game map, modifying an existing object's mesh/visuals, or before adding any inline BoxMesh/ArrayMesh/CSG geometry inside a map builder script.
---

# Build Object (Scene-First & Blender Preview Pipeline)

## Overview

Mọi vật thể 3D trong map phải là một **scene riêng có thể tái sử dụng** (`entities/objects/<biome>/<object>.tscn`), được tạo và duyệt hình khối trước khi đưa vào Godot hoặc đặt vào map.

**Nguyên tắc tối thượng:** Vi phạm câu chữ của quy trình là vi phạm tinh thần quy trình. Không viện lý do "gấp" hay "chỉ là cục đá nhỏ" để bỏ qua khâu tạo scene riêng hoặc khâu duyệt ảnh.

## Luồng làm việc

```mermaid
flowchart TD
    A["Cần 1 object cho map"] --> B{"Tra entities/objects/CATALOG.md"}
    B -->|"Có sẵn & dùng được"| Z["Instance .tscn trong map"]
    B -->|"Chưa có hoặc cần sửa"| C{"Chọn cách tạo mesh"}
    C -->|"Đơn giản: đá, trụ, hộp, bệ"| D["Script GDScript → .tres (xuất tạm .glb)"]
    C -->|"Phức tạp: cây, công trình, tượng, đạo cụ"| E["Python + Blender 5.2 headless → .blend + .glb"]
    D --> F["Chạy render_preview.py → 4 ảnh + stats.json"]
    E --> F
    F --> G["Gửi artifact 4 góc + bảng thông số → DỪNG chờ duyệt"]
    G -->|"Chưa ổn"| C
    G -->|"Người dùng duyệt"| H["Tạo/cập nhật .tscn + ghi CATALOG.md"]
    H --> Z
```

## Quy tắc bắt buộc

1. **Tra danh mục trước:** Đọc `entities/objects/CATALOG.md` trước khi thiết kế bất kỳ object nào. Có sẵn → dùng lại (hoặc đề xuất sửa object đó nếu gần giống).
2. **Builder map không dựng mesh nội tuyến:** Script trong `tools/*_builder.gd`, `*_gameplay.gd`, `*_decor.gd` chỉ được instance `.tscn` có sẵn. **Ngoại lệ duy nhất:** địa hình (`ForestTerrain`), nước (`FlowWater`), vùng trigger/collider vô hình (`TriggerArea`, `KillZone`).
3. **Thư mục nguồn & scene theo `CLAUDE.md` (tên `snake_case`):**
   - Nguồn model của object: `assets/models/<biome>/<object>/` (chứa script sinh `.py`/`.gd`, `.blend`, `.glb`/`.tres`, texture riêng nếu có).
   - Scene + script hành vi: `entities/objects/<biome>/<object>.tscn` (và `<object>.gd` nếu có logic).
4. **Quy cách mesh & style:** Low-poly stylized khớp game hiện có; đơn vị mét thật; pivot tại tâm đáy (`min_y = 0` trong Godot / `min_z = 0` trong Blender); mặt trước hướng `-Z` trong Godot (`+Y` trong Blender sau khi export glTF `export_yup=True`); texture chọn loại phù hợp từng object.
5. **Cấu trúc scene linh hoạt:** Tự chọn node root (`StaticBody3D`, `Node3D`, `Area3D`, `AnimatableBody3D`), hình va chạm và layer phù hợp chức năng của từng object.
6. **Sửa object cũ:** Ghi đè vào file nguồn của chính object đó (nếu là `.blend` đã có, mở file `.blend` hiện có sửa hoặc giữ đồng bộ theo yêu cầu; KHÔNG tạo bản `_v2` bừa bãi trừ khi được yêu cầu), rồi **phải render 4 góc và chờ duyệt lại** trước khi cập nhật `.tscn`.
7. **Cổng duyệt bắt buộc (Approval Gate):** Tuyệt đối KHÔNG tạo/sửa `.tscn`, cập nhật `CATALOG.md` hay đặt vào map khi người dùng chưa duyệt artifact ảnh xem trước.

## Hai nhánh tạo Mesh

| Tiêu chí | Nhánh GDScript (đơn giản) | Nhánh Blender (phức tạp) |
|---|---|---|
| Áp dụng | Đá tảng, trụ, bậc, khối hộp, bệ | Cây, nhà, cổng, tượng, cầu, đạo cụ nhiều chi tiết |
| Đầu ra nguồn | Script sinh + `<object>_mesh.tres` trong `assets/models/<biome>/<object>/` | Script `.py` + `<object>.blend` (nguồn sửa tay) + `<object>.glb` |
| Chuẩn bị xem trước | Xuất tạm `.glb` bằng `scripts/export_glb.gd` | Đã có `<object>.blend` / `<object>.glb` |

**Lệnh xuất `.glb` tạm cho nhánh GDScript:**
```powershell
godot --headless --path . --script res://.gemini/skills/build-object/scripts/export_glb.gd -- res://assets/models/<biome>/<object>/<object>_mesh.tres "<scratch>/<object>.glb"
```

**Lưu ý Blender 5.2** (đường dẫn cài trên máy: `C:\Program Files\Blender Foundation\Blender 5.2\blender.exe`):
- Không dùng `mesh.use_auto_smooth` (đã bỏ ở Blender 5.x); dùng `poly.use_smooth = False` cho khối faceted low-poly.
- Khi xuất `.glb`: `export_apply=True`, `export_yup=True`, lưu đồng thời `.blend` (`bpy.ops.wm.save_as_mainfile`).

## Quy trình gửi duyệt (4 góc + bảng thông số)

Chạy script render đóng gói sẵn trong skill (mở file chỉ đọc, không sửa nguồn):

```powershell
& "C:\Program Files\Blender Foundation\Blender 5.2\blender.exe" -b --factory-startup --python .gemini/skills/build-object/scripts/render_preview.py -- <duong_dan_blend_hoac_glb> "<artifact_dir>/preview_<object>" 1.0
```

Script xuất `front.png`, `side.png`, `top.png`, `three_quarter.png` (kèm hình người màu cam cao `1.0 m` và thước chia từng `1 m`) + `stats.json`.

**Bắt buộc kiểm tra trực quan** tất cả ảnh PNG vừa render (tỉ lệ, mặt trước/sau, lỗ hổng mặt, chân chạm đất `min_height_godot ≈ 0`), rồi tạo artifact trình bày cho người dùng với `RequestFeedback: true`:
- Nhúng đủ **4 ảnh** (carousel hoặc lưới rõ ràng).
- Bảng thông số: kích thước `(X × Y × Z m)`, `triangles`, vật liệu/texture dự kiến, loại node gốc & va chạm dự kiến (nếu đưa vào Godot).
- **Dừng ở đây và chờ người dùng duyệt** trước khi sang bước tạo `.tscn`.

## Sau khi được duyệt

1. Tạo hoặc cập nhật `entities/objects/<biome>/<object>.tscn` (bọc `.glb` hoặc `.tres` + gắn va chạm/script phù hợp).
2. Cập nhật `entities/objects/CATALOG.md`.
3. Chuyển sang dùng skill **`build-map`** để đặt scene vào map (`tools/` hoặc `.tscn`) và chạy kiểm thử map.

## Ngụy biện thường gặp (STOP ngay khi nghĩ thế)

| Ngụy biện | Thực tế |
|---|---|
| "Chỉ là cái bục/tường nhỏ, tạo `BoxMesh` trong builder cho nhanh" | Sai. Mọi mesh nhìn thấy ngoài địa hình & nước đều phải qua `.tscn` riêng + duyệt. |
| "Người dùng đang vội, dựng luôn `.tscn` rồi cho xem sau" | Sai. Tạo `.tscn`/chạy Godot trước khi duyệt gây rác asset nếu phải làm lại. |
| "Đã xem bảng thông số text rồi, khỏi render 4 góc" | Sai. Lỗi tỉ lệ, lơ lửng, lệch mặt trước chỉ lộ rõ trên ảnh 4 góc kèm thước 1 m. |
| "Tạo thẳng vào `v3_kit/` chung cho tiện" | Sai. Mỗi object mới phải có thư mục nguồn riêng `assets/models/<biome>/<object>/`. |
| "Sửa nhẹ kích thước thôi, khỏi duyệt lại" | Sai. Mọi chỉnh sửa object đều phải ghi đè nguồn và gửi 4 góc duyệt lại. |
