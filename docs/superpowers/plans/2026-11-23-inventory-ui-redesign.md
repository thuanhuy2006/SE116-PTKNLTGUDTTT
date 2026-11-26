# Inventory UI Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Xây dựng và tích hợp giao diện Inventory UI (`1440 × 800 px`) theo phong cách Cuốn Sách Giấy Kem Ấm & Bìa Rừng vào game Foxy Adventure, với font chữ hỗ trợ đầy đủ tiếng Việt không lỗi dấu.

**Architecture:** Tách thành 3 phần gọn nhẹ: (1) `ui/inventory/inventory_slot.gd` cho từng ô nguyên liệu phẳng (138×138px, vẽ icon nguyên liệu sắc nét, số lượng to ở góc dưới phải không chữ `x`, và 4 dấu góc vuông `#D4953B` khi được chọn); (2) `ui/inventory/inventory_ui.gd` + `ui/inventory/inventory_ui.tscn` dựng khung sách `1440 × 800 px` (trang trái chứa tiêu đề `INVENTORY` + lưới 4×4 `600 × 600 px`, trang phải chứa ô Preview phẳng `300 × 300 px` chỉ hiện ảnh + vùng mô tả không khung bo với Tên, Nhãn vị trí rơi và Mô tả tác dụng bằng font tiếng Việt chuẩn); (3) nối vào `GameManager` để người chơi bấm `Tab` / `I` (hoặc `B`) mở/đóng ngay trong màn chơi, đồng bộ với `AmberPickup.total`.

**Tech Stack:** Godot 4.7, GDScript, Control / StyleBoxFlat / SystemFont (Vietnamese-safe serif & sans-serif stack).

**Spec:** `docs/superpowers/specs/2026-11-23-inventory-ui-redesign-design.md`

## Global Constraints

- Khung sách chính kích thước chuẩn `1440 × 800 px` (tự co giãn vừa viewport để không bị tràn trên cửa sổ `1152 × 648` mặc định mà vẫn giữ nguyên tỷ lệ `1440 × 800`).
- Lưới nguyên liệu `4 × 4` kích thước đúng `600 × 600 px` ở trang trái (`4` ô `138 × 138 px` + `3` khoảng cách `16 px` = `600 px`).
- Ô ảnh Preview ở trang phải kích thước đúng `300 × 300 px`, phẳng hoàn toàn (`#D5C7AC`), chỉ hiển thị hình nguyên liệu.
- Mọi ô trong lưới 4×4 và ô Preview đều phẳng (`border_width = 0`, `shadow_size = 0`, màu nền `#D5C7AC` trên giấy `#E5DAC3`).
- Số lượng ở góc dưới phải mỗi ô chỉ hiện con số (không có tiền tố `x`), cỡ chữ lớn (`26–28 px`), khi số lượng `<= 0` hoặc ô trống thì ẩn số.
- Vùng mô tả bên dưới ô Preview không có khung bo, gồm: Tên nguyên liệu, Nhãn (pill badge `#D5C7AC`) ghi vị trí rơi, và đoạn văn mô tả tác dụng; không có bất kỳ nút bấm Sử dụng/Trang bị nào.
- Font chữ phải dùng `SystemFont` với danh sách font hỗ trợ tiếng Việt đầy đủ trên Windows (`Palatino Linotype`, `Georgia`, `Cambria`, `Segoe UI`) để không bao giờ bị lỗi dấu tiếng Việt.

## Review Focus

- Chọn phải ô trống trong lưới 16 ô: khi click vào ô trống hoặc danh sách nguyên liệu rỗng, UI không được văng lỗi null mà xóa trắng vùng Preview + mô tả hoặc giữ nguyên ô có nguyên liệu đang chọn.
- Chuỗi tiếng Việt có đầy đủ dấu phức tạp (`Hổ Phách Rừng`, `Mầm Lá Cổ Thụ`, `Tinh Thể Ánh Trăng`, `Đầm Lầy`, `Cường hóa kỹ năng`): font phải hiển thị đủ glyph tiếng Việt và tự xuống dòng (`AUTOWRAP_WORD_SMART`) gọn trong trang phải.
- Số lượng `AmberPickup.total` thay đổi trong lúc chơi: mỗi lần mở `InventoryUI.open()`, số lượng Hổ Phách Rừng phải cập nhật đúng theo `AmberPickup.total`.
- Cửa sổ game ở độ phân giải nhỏ hơn `1440 × 800` (ví dụ `1152 × 648`): khung `1440 × 800` phải tự scale từ tâm để nằm gọn trong màn hình mà bên trong vẫn giữ đúng tọa độ `1440 × 800`, `600 × 600`, `300 × 300`.
- Đóng Inventory bằng `Esc` (`ui_cancel`) hoặc phím tắt (`Tab` / `I`): phải tiêu thụ input để không làm xung đột với các menu khác.

---

### Task 1: Ô nguyên liệu phẳng `InventorySlot` & bộ vẽ hình nguyên liệu (`ui/inventory/inventory_slot.gd`)

**Files:**
- Create: `ui/inventory/inventory_slot.gd`
- Test: `tests/inventory_ui_autotest.gd`

**Interfaces:**
- Produces:
  - `class_name InventorySlot extends Button`
  - `InventorySlot.set_item(data: Dictionary) -> void` (keys: `"id"`, `"name"`, `"count"`, `"drop_location"`, `"effect"`, `"icon_type"`, `"color"`, `"accent"`)
  - `InventorySlot.set_selected(active: bool) -> void`
  - `InventorySlot.get_quantity_text() -> String`
  - `InventorySlot.draw_material_artwork(canvas: CanvasItem, rect: Rect2, icon_type: String, base_color: Color, accent_color: Color) -> void`

- [ ] **Step 1: Viết autotest kiểm tra `InventorySlot` trong `tests/inventory_ui_autotest.gd`**

```gdscript
extends SceneTree

var _fails := 0
var _checks := 0

func check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("  OK   ", msg)
	else:
		_fails += 1
		print("  FAIL ", msg)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var slot_script: GDScript = load("res://ui/inventory/inventory_slot.gd")
	check(slot_script != null, "load được ui/inventory/inventory_slot.gd")
	var slot: Button = slot_script.new()
	root.add_child(slot)
	await process_frame
	check(slot.custom_minimum_size == Vector2(138, 138), "ô slot đúng kích thước 138x138 (4x138 + 3x16 = 600)")
	var st := slot.get_theme_stylebox("normal") as StyleBoxFlat
	check(st != null and st.border_width_left == 0 and st.shadow_size == 0, "ô slot phẳng hoàn toàn, không viền nổi, không bóng đổ")
	slot.call("set_item", {"id": "amber", "name": "Hổ Phách Rừng", "count": 24, "icon_type": "amber"})
	check(slot.call("get_quantity_text") == "24", "số lượng chỉ hiện con số '24', không có chữ 'x'")
	var qty_label := slot.get_node("QuantityLabel") as Label
	check(qty_label.get_theme_font_size("font_size") >= 26, "cỡ chữ số lượng to rõ (>= 26px)")
	slot.call("set_item", {})
	check(slot.call("get_quantity_text") == "" and not qty_label.visible, "ô trống ẩn nhãn số lượng")
	slot.free()
	quit(1 if _fails > 0 else 0)
```

- [ ] **Step 2: Chạy test để xác nhận fail trước khi code**

Run: `godot --headless --path . --script res://tests/inventory_ui_autotest.gd`
Expected: FAIL vì chưa có `res://ui/inventory/inventory_slot.gd`.

- [ ] **Step 3: Cài đặt `ui/inventory/inventory_slot.gd`**

Tạo `InventorySlot` kế thừa `Button` kích thước `138 × 138 px`, nền phẳng `#D5C7AC` (hover `#DCD0B8`, active `#E0D3BA`, `border_width = 0`, `shadow_size = 0`), vẽ hình nguyên liệu ở giữa bằng hàm tĩnh `draw_material_artwork(...)`, hiển thị `QuantityLabel` ở góc dưới phải (font size `28`, màu `#3E2F20`, chỉ hiện số khi `count > 0`, không có chữ `x`), và vẽ 4 dấu góc vuông (`corner brackets` màu `#D4953B`, dày `4 px`, dài `16 px`) khi `_selected == true`.

- [ ] **Step 4: Chạy lại test để xác nhận Task 1 PASS**

Run: `godot --headless --path . --script res://tests/inventory_ui_autotest.gd`
Expected: PASS tất cả check của Task 1.

---

### Task 2: Khung sách `InventoryUI` (`1440 × 800 px`) & Scene `ui/inventory/inventory_ui.tscn`

**Files:**
- Create: `ui/inventory/inventory_ui.gd`
- Create: `ui/inventory/inventory_ui.tscn`
- Modify: `tests/inventory_ui_autotest.gd`

**Interfaces:**
- Consumes: `InventorySlot` từ `ui/inventory/inventory_slot.gd`
- Produces:
  - `class_name InventoryUI extends Control`
  - `const BOOK_SIZE := Vector2(1440, 800)`
  - `const GRID_SIZE := Vector2(600, 600)`
  - `const PREVIEW_SIZE := Vector2(300, 300)`
  - `InventoryUI.set_materials(items: Array[Dictionary]) -> void`
  - `InventoryUI.select_slot(index: int) -> void`
  - `InventoryUI.open() -> void` / `InventoryUI.close() -> void` / `InventoryUI.toggle() -> void`

- [ ] **Step 1: Mở rộng `tests/inventory_ui_autotest.gd` để kiểm tra bố cục 1440×800, lưới 4×4 600×600, ô Preview 300×300 phẳng chỉ chứa ảnh, mô tả không khung bo với nhãn vị trí rơi + tác dụng, và font tiếng Việt**

```gdscript
	var packed: PackedScene = load("res://ui/inventory/inventory_ui.tscn")
	check(packed != null, "load được ui/inventory/inventory_ui.tscn")
	var inv: Control = packed.instantiate()
	root.add_child(inv)
	await process_frame
	await process_frame

	var book := inv.get_node("%BookFrame") as Control
	var grid := inv.get_node("%MaterialGrid") as GridContainer
	var preview := inv.get_node("%PreviewBox") as Panel
	var desc_box := inv.get_node("%DescriptionArea") as Control
	var item_title := inv.get_node("%ItemTitle") as Label
	var drop_badge := inv.get_node("%DropLocationBadge") as PanelContainer
	var drop_label := inv.get_node("%DropLocationLabel") as Label
	var effect_label := inv.get_node("%EffectLabel") as Label

	check(book.size == Vector2(1440, 800), "khung chính BookFrame đúng 1440x800")
	check(grid.columns == 4 and grid.get_child_count() == 16, "lưới vật phẩm đúng 4x4 = 16 ô")
	check(grid.size == Vector2(600, 600), "lưới vật phẩm đúng 600x600")
	check(preview.size == Vector2(300, 300), "ô Preview bên phải đúng 300x300")
	var prev_style := preview.get_theme_stylebox("panel") as StyleBoxFlat
	check(prev_style != null and prev_style.border_width_left == 0 and prev_style.shadow_size == 0, "ô Preview phẳng hoàn toàn")
	check(preview.get_child_count() == 1, "ô Preview chỉ chứa duy nhất node vẽ ảnh nguyên liệu")
	check(not (desc_box is Panel) and not (desc_box is PanelContainer), "vùng mô tả không có khung bo")
	check(drop_badge != null and drop_label.text.begins_with("Vị trí rơi:"), "vị trí rơi nằm trong một nhãn (badge)")
	check(effect_label.text.length() > 10, "có hiển thị mô tả tác dụng của nguyên liệu")
	check(inv.find_child("*Button*", true, false) == null, "không có nút Sử dụng / Trang bị")
	check(item_title.get_theme_font("font") != null and effect_label.get_theme_font("font") != null, "đã gắn font hỗ trợ tiếng Việt")
```

- [ ] **Step 2: Chạy test để xác nhận fail**

Run: `godot --headless --path . --script res://tests/inventory_ui_autotest.gd`
Expected: FAIL vì chưa có `ui/inventory/inventory_ui.tscn`.

- [ ] **Step 3: Viết `ui/inventory/inventory_ui.gd` và `ui/inventory/inventory_ui.tscn`**

Dựng cấu trúc cuốn sách `1440 × 800`:
- Lớp phủ mờ phía sau (`DimLayer`).
- `BookFrame` (`1440 × 800`, căn giữa và tự scale vừa viewport nếu cửa sổ nhỏ hơn `1440 × 800`):
  - Bìa sách xanh rừng thẫm `#28362E` bo góc `20 px` + bóng bìa dưới `#1A241E`.
  - Hai lớp mép giấy xếp chồng dưới đáy (`#9E9178` và `#C4B79E`) + hai trang giấy kem ấm `#E5DAC3` (trang trái `688 × 752` tại `(18, 14)`, trang phải `688 × 752` tại `(734, 14)`) + gáy sách ở giữa (`x = 700, w = 40`).
  - Trang trái: Tiêu đề `INVENTORY` (`position = (62, 36)`, `size = (600, 64)`, cỡ chữ `42`, màu `#6E5A44`) và `%MaterialGrid` (`GridContainer` 4 cột, `h_separation = 16`, `v_separation = 16`, `position = (62, 120)`, `size = (600, 600)` chứa 16 `InventorySlot` `138 × 138`).
  - Trang phải: `%PreviewBox` (`position = (928, 74)`, `size = (300, 300)`, nền phẳng `#D5C7AC`, bo góc `10 px`, chỉ chứa duy nhất node `PreviewArtwork` vẽ ảnh lớn của nguyên liệu đang chọn); bên dưới là `%DescriptionArea` (`position = (798, 412)`, `size = (560, 320)`, không khung bo) gồm `%ItemTitle` (cỡ `36`, đậm, màu `#3E2F20`), `%DropLocationBadge` (nhãn bo tròn nền `#D5C7AC` chứa chấm tròn cam `#C9822B` + `%DropLocationLabel` cỡ `21` màu `#5A442E`), và `%EffectLabel` (cỡ `24`, nghiêng nhẹ, màu `#4A3928`, `AUTOWRAP_WORD_SMART`).
- Font chữ: Tạo helper nạp `SystemFont` ưu tiên `["Palatino Linotype", "Georgia", "Cambria", "Segoe UI"]` cho tiêu đề/văn bản sách và `["Segoe UI", "Tahoma", "Arial"]` cho con số & nhãn vị trí rơi, bật `multichannel_signed_distance_field` / `oversampling` để dấu tiếng Việt sắc nét tuyệt đối ở mọi độ phân giải.

- [ ] **Step 4: Chạy autotest để xác nhận Task 2 PASS**

Run: `godot --headless --path . --script res://tests/inventory_ui_autotest.gd`
Expected: PASS tất cả check.

---

### Task 3: Tích hợp bật/tắt Inventory trong game (`Tab` / `I` / `B`) & đồng bộ `AmberPickup.total`

**Files:**
- Modify: `autoload/game_manager.gd`
- Modify: `autoload/settings_manager.gd`
- Modify: `tests/inventory_ui_autotest.gd`

**Interfaces:**
- Consumes: `InventoryUI` (`res://ui/inventory/inventory_ui.tscn`)
- Produces:
  - Trong `GameManager`: tự gắn `CanvasLayer` chứa `InventoryUI` khi vào màn chơi (`Level`) hoặc cho phép bật/tắt bằng phím `Tab` / `I` / `B`; cập nhật số lượng `Hổ Phách Rừng` theo `AmberPickup.total`.
  - Ghi nhận phím cố định `Tab / I: Túi nguyên liệu` vào `SettingsManager.FIXED_KEYS`.

- [ ] **Step 1: Bổ sung test tích hợp đồng bộ `AmberPickup.total` và phím bật/tắt trong `tests/inventory_ui_autotest.gd`**

```gdscript
	AmberPickup.total = 37
	inv.call("open")
	check(inv.visible, "open() hiện InventoryUI")
	var slot0 := grid.get_child(0) as Button
	check(slot0.call("get_quantity_text") == "37", "ô Hổ Phách Rừng đồng bộ đúng với AmberPickup.total = 37")
	inv.call("select_slot", 15) # click vào ô trống
	check(item_title.text == "Hổ Phách Rừng", "click ô trống vẫn giữ nguyên hiển thị nguyên liệu đang chọn, không lỗi")
	inv.call("close")
	check(not inv.visible, "close() ẩn InventoryUI")
```

- [ ] **Step 2: Cập nhật `ui/inventory/inventory_ui.gd`, `autoload/game_manager.gd` và `autoload/settings_manager.gd`**

- Khi `InventoryUI.open()` được gọi, lấy `AmberPickup.total` cập nhật vào nguyên liệu `Hổ Phách Rừng` (nếu `AmberPickup.total > 0` thì dùng số thật, nếu đang xem thử ngoài màn chơi và `AmberPickup.total == 0` thì hiển thị bộ nguyên liệu mẫu của thế giới Foxy để xem trước đầy đủ như bản thiết kế).
- Trong `GameManager._on_scene_changed(scene)`: khi `scene is Level`, gắn một `CanvasLayer` (`layer = 20`) chứa instance `InventoryUI` vào màn chơi để người chơi bấm `Tab` hoặc `I` / `B` mở túi nguyên liệu bất cứ lúc nào.

- [ ] **Step 3: Chạy toàn bộ autotest để xác nhận PASS và không làm hỏng test cũ**

Run:
- `godot --headless --path . --script res://tests/inventory_ui_autotest.gd`
- `godot --headless --path . --script res://tests/game_ui_autotest.gd`
Expected: Cả 2 bộ test đều PASS 100%.
