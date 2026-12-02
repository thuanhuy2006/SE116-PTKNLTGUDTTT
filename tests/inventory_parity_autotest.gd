extends SceneTree

## Kiểm tra "chẵn lẻ scene" (scene parity) của Túi đồ theo ADR 0004 / 0006 / 0008:
## - Host `InventoryUI` chỉ điều chỉnh: không dựng cây, không tự vẽ, không khai lớp node lồng nhau.
## - Component `InventorySlot` / `PreviewArtwork` (và các script chỉ-vẽ trong ui/inventory/) không
##   chứa luồng game, autoload, input, pause; component không dựng node lúc chạy.
## - Bố cục đúng ở canvas chuẩn 1152x648, 4:3 1024x768 và ultrawide 2560x1080: lưới bên trái
##   không chồng lên ô Preview / vùng mô tả / dòng gợi ý bên phải, sách nằm trong khung hình.
## - Chẵn lẻ scene: mọi node lúc chạy đều do file .tscn khai (owner != null), tập đường dẫn node
##   khớp đúng file, giá trị authored không bị host ghi đè, và pack + save lại scene (đúng đường
##   đi editor dùng khi Ctrl+S) cho ra cùng cây node + cùng giá trị thuộc tính.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/inventory_parity_autotest.gd

const INVENTORY_SCENE := "res://ui/inventory/inventory_ui.tscn"
const SLOT_SCENE := "res://ui/inventory/inventory_slot.tscn"
const HOST_SCRIPT := "res://ui/inventory/inventory_ui.gd"

## Registry quét toàn bộ component Túi đồ: hai component hiển thị và năm script chỉ-vẽ của vỏ
## sách. Không có ngoại lệ; component mới trong ui/inventory/ phải thêm vào đây.
const COMPONENT_REGISTRY: Array[Dictionary] = [
	{"path": "res://ui/inventory/inventory_slot.gd", "tool": false},
	{"path": "res://ui/inventory/preview_artwork.gd", "tool": false},
	{"path": "res://ui/inventory/book_flip_overlay.gd", "tool": false},
	{"path": "res://ui/inventory/book_page_edges.gd", "tool": true},
	{"path": "res://ui/inventory/book_rough_paper.gd", "tool": true},
	{"path": "res://ui/inventory/book_spine.gd", "tool": true},
	{"path": "res://ui/inventory/close_book_button.gd", "tool": true},
]

## Token thuộc host: luồng game, autoload, input, pause. Component không được chứa.
const FLOW_TOKENS: Array[String] = [
	"GameManager", "AudioManager", "SettingsManager", "SaveManager", "GameMaterials",
	"AmberPickup", "DayNight", "Sfx.", "Input.", "InputMap", "get_tree", "change_scene",
	"quit(", "mouse_mode", "paused", "process_mode", "current_scene", "_input",
	"_unhandled_input", "_gui_input", "set_input_as_handled", "tr(",
]

## Token dựng cây / dựng node thuộc host; component chỉ nhận node do scene khai.
const CONSTRUCTION_TOKENS: Array[String] = [
	"add_child", "instantiate(", ".new(", "load(", "preload(", "set_script(", "PackedScene",
]

## Token hành động thuộc host (ADR 0006): nối signal, gán disabled, dò group.
const HOST_ACTION_TOKENS: Array[String] = [
	".connect(", "disabled =", "get_nodes_in_group",
]

## Canvas kiểm tra bố cục: chuẩn 1152x648, 4:3 1024x768, ultrawide 2560x1080.
const CANVASES: Array[Vector2i] = [
	Vector2i(1152, 648),
	Vector2i(1024, 768),
	Vector2i(2560, 1080),
]

## Thuộc tính host cố ý đổi lúc chạy (hoạt ảnh mở/đóng sách). Giá trị authored vẫn là chuẩn
## trong file; đây chỉ là trạng thái diễn hoạt, không phải bố cục.
const ANIMATED_PROPS := {
	"BookFrame": ["position", "scale", "modulate"],
	"LeftWing": ["scale"],
	"RightWing": ["scale"],
	"LeftContent": ["modulate"],
	"RightContent": ["modulate"],
	"DimLayer": ["modulate"],
}

## Nhãn do host đẩy nội dung vào lúc chạy (tên / nhãn rơi / mô tả). Chữ authored là "".
const CONTENT_TEXT_NODES: Array[String] = ["ItemTitle", "DropLocationLabel", "EffectLabel"]

## Khóa chỉ dành cho editor, editor tự tính lại khi save; không phải bố cục.
const EDITOR_HINT_KEYS: Array[String] = ["layout_mode", "anchors_preset"]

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


## Bỏ comment để quét mã nguồn (các script UI không có '#' bên trong chuỗi ký tự).
func _strip_comments(source: String) -> String:
	var out := PackedStringArray()
	for line in source.split("\n"):
		var hash := line.find("#")
		out.append(line.substr(0, hash) if hash != -1 else line)
	return "\n".join(out)


func _is_word_char(c: String) -> bool:
	return (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c == "_"


## Tìm token theo ranh giới từ: 'tr(' không khớp 'str(' và '_input' không khớp '_unhandled_input'.
## Token mở đầu bằng dấu câu ('.new(') không cần ranh giới trước vì dấu câu không nằm trong tên.
func _has_token(source: String, token: String) -> bool:
	var needs_boundary := _is_word_char(token[0])
	var idx := source.find(token)
	while idx != -1:
		if not needs_boundary or idx == 0 or not _is_word_char(source[idx - 1]):
			return true
		idx = source.find(token, idx + 1)
	return false


func _tokens_found(source: String, tokens: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for token in tokens:
		if _has_token(source, token):
			out.append(token)
	return out


# --- Đọc file .tscn ---------------------------------------------------------

## Đọc một thuộc tính trong header khối .tscn; hỗ trợ cả dạng chuỗi `type="Control"` và dạng
## không chuỗi `instance=ExtResource("...")`.
func _attr(header: String, key: String) -> String:
	var marker := key + "="
	var start := header.find(marker)
	if start < 0:
		return ""
	start += marker.length()
	if start < header.length() and header[start] == "\"":
		var quote_end := header.find("\"", start + 1)
		return header.substr(start + 1, quote_end - start - 1) if quote_end >= 0 else ""
	var end := start
	while end < header.length() and header[end] != " " and header[end] != "]":
		end += 1
	return header.substr(start, end - start)


## Tách khối [node ...] của file .tscn thành {đường_dẫn: {type, parent, instance, props}}.
## Đường dẫn tính từ node gốc của scene (gốc = tên node, con = "<cha>/<tên>").
func _parse_scene_nodes(text: String) -> Dictionary:
	var nodes := {}
	var mode := ""
	var path := ""
	var entry := {}
	var props := {}
	for raw: String in text.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("["):
			if mode == "node" and not path.is_empty():
				entry["props"] = props
				nodes[path] = entry
			mode = ""
			path = ""
			entry = {}
			props = {}
			if line.begins_with("[node "):
				var header := line.substr(0, line.find("]") + 1)
				var node_name := _attr(header, "name")
				var parent := _attr(header, "parent")
				path = node_name if parent.is_empty() or parent == "." else parent + "/" + node_name
				entry = {
					"type": _attr(header, "type"),
					"instance": _attr(header, "instance"),
				}
				mode = "node"
		elif mode == "node" and line.contains(" = "):
			var idx := line.find(" = ")
			var key := line.substr(0, idx)
			if not key in EDITOR_HINT_KEYS:
				props[key] = line.substr(idx + 3)
	if mode == "node" and not path.is_empty():
		entry["props"] = props
		nodes[path] = entry
	return nodes


## Tách mọi khối [connection ...] thành chuỗi chuẩn hoá để so sánh: signal | from | to | method.
## File .tscn hiện đại ghi connection trên một dòng; bản save lại không được thêm / đổi connection.
func _parse_scene_connections(text: String) -> Array[String]:
	var out: Array[String] = []
	for raw: String in text.split("\n"):
		var line := raw.strip_edges()
		if not line.begins_with("[connection "):
			continue
		var header := line.substr(0, line.find("]") + 1)
		out.append("%s|%s|%s|%s" % [
			_attr(header, "signal"), _attr(header, "from"),
			_attr(header, "to"), _attr(header, "method")])
	out.sort()
	return out


## Chuẩn hoá tham chiếu tài nguyên để so sánh: id sub-resource / ext-resource do editor sinh lại
## không phải sai khác bố cục.
func _normalize_value(value: String) -> String:
	for prefix: String in ["ExtResource(", "SubResource(", "NodePath("]:
		if value.begins_with(prefix):
			return "<%s>" % prefix.trim_suffix("(")
	return value.trim_prefix("&")


## Đường dẫn tương đối (không gồm tên gốc) của node trong cây scene.
func _rel_path(node: Node, scene_root: Node) -> String:
	var parts := PackedStringArray()
	var cur := node
	while cur != null and cur != scene_root:
		parts.append(String(cur.name))
		cur = cur.get_parent()
	parts.reverse()
	return "/".join(parts)


## Node do chính file scene khai (owner == gốc scene). Node owner == null là node dựng lúc chạy.
func _collect_nodes(node: Node, scene_root: Node, owned: Array[String], orphans: Array[String]) -> void:
	if node != scene_root:
		if node.owner == scene_root:
			owned.append(_rel_path(node, scene_root))
		elif node.owner == null:
			orphans.append(_rel_path(node, scene_root))
	for child in node.get_children():
		_collect_nodes(child, scene_root, owned, orphans)


## Thuộc tính khai trong file mà node thật sự có (bỏ khóa chỉ dành cho editor và tham chiếu tài nguyên).
func _compare_authored(node: Node, block: Dictionary, skipped: Array[String]) -> Array[String]:
	var diffs: Array[String] = []
	var props: Dictionary = block.get("props", {})
	for key: String in props:
		if key in EDITOR_HINT_KEYS or key in skipped or key.contains("/"):
			continue
		var raw := String(props[key])
		if raw.begins_with("ExtResource(") or raw.begins_with("SubResource(") or raw.begins_with("NodePath("):
			continue
		if not _has_stored_property(node, key):
			continue
		var expected: Variant = str_to_var(raw)
		var actual: Variant = node.get(key)
		if not _values_equal(expected, actual):
			diffs.append("%s.%s: file=%s runtime=%s" % [node.name, key, raw, str(actual)])
	return diffs


func _has_stored_property(node: Node, key: String) -> bool:
	for prop: Dictionary in node.get_property_list():
		if String(prop["name"]) == key and (int(prop["usage"]) & PROPERTY_USAGE_STORAGE) != 0:
			return true
	return false


func _values_equal(a: Variant, b: Variant) -> bool:
	if typeof(a) == TYPE_FLOAT and typeof(b) == TYPE_FLOAT:
		return is_equal_approx(float(a), float(b))
	return a == b


## So sánh hai cây node đã pack: cùng tập đường dẫn, cùng loại node, cùng giá trị authored.
func _diff_scene_files(original: Dictionary, resaved: Dictionary) -> Array[String]:
	var diffs: Array[String] = []
	for path: String in original:
		if not resaved.has(path):
			diffs.append("thiếu node %s sau khi save lại" % path)
			continue
		var a: Dictionary = original[path]
		var b: Dictionary = resaved[path]
		# Node gốc của scene con (instance=ExtResource) thuộc file scene con: bố cục của nó được
		# kiểm riêng khi chạy chẵn lẻ cho inventory_slot.tscn. Ở đây chỉ cần giữ đúng tham chiếu.
		if not String(a.get("instance", "")).is_empty():
			if _normalize_value(String(a.get("instance", ""))) != _normalize_value(String(b.get("instance", ""))):
				diffs.append("%s: mất tham chiếu scene con" % path)
			continue
		for key: String in ["type", "instance"]:
			if _normalize_value(String(a.get(key, ""))) != _normalize_value(String(b.get(key, ""))):
				diffs.append("%s.%s: %s -> %s" % [path, key, str(a.get(key, "")), str(b.get(key, ""))])
		var pa: Dictionary = a.get("props", {})
		var pb: Dictionary = b.get("props", {})
		for key: String in pa:
			if not pb.has(key):
				diffs.append("%s mất thuộc tính %s" % [path, key])
			elif _normalize_value(String(pa[key])) != _normalize_value(String(pb[key])):
				diffs.append("%s.%s: %s -> %s" % [path, key, str(pa[key]), str(pb[key])])
		for key: String in pb:
			if not pa.has(key):
				diffs.append("%s thêm thuộc tính %s = %s" % [path, key, str(pb[key])])
	return diffs


# --- Các nhóm kiểm tra ------------------------------------------------------

## Host không dựng cây, không tự vẽ, không khai lớp node lồng nhau (ADR 0004 Rule 2).
func _check_host_is_passive() -> void:
	print("== A: InventoryUI là host, không dựng / không vẽ (ADR 0004)")
	var raw := FileAccess.get_file_as_string(HOST_SCRIPT)
	check(not raw.is_empty(), "đọc được %s" % HOST_SCRIPT)
	if raw.is_empty():
		return
	var src := _strip_comments(raw)
	var found := _tokens_found(src, CONSTRUCTION_TOKENS)
	check(found.is_empty(), "host không dựng node / không nạp scene lúc chạy (%s)" % str(found))
	check(not src.contains("func _draw("), "host không tự vẽ (không có _draw)")
	check(not src.contains("class "), "host không khai lớp node lồng nhau trong script")
	check(not src.contains("BadgeDotCanvas") and not src.contains("COLOR_BADGE_DOT"),
		"đã bỏ lớp vẽ chấm badge chết (BadgeDotCanvas / COLOR_BADGE_DOT)")
	check(not src.contains("func _build"), "host không còn hàm dựng màn hình (_build...)")
	check(src.contains("func open(") and src.contains("func close(") and src.contains("func toggle("),
		"host giữ nguyên hợp đồng mở / đóng / bật-tắt")
	check(src.contains("func sync_from_game_state("), "host giữ nguyên đồng bộ nguyên liệu")
	check(src.contains("func select_slot(") and src.contains("signal slot_selected"),
		"host giữ nguyên chọn ô + signal slot_selected")


## Hành vi tạm dừng: mở sách thì cây tạm dừng, đóng sách thì chạy lại (không đọc mã nguồn).
func _check_pause_behaviour(inv: Control) -> void:
	print("== A3: mở / đóng sách tạm dừng game (kiểm bằng hành vi)")
	check(not paused, "trước khi mở: game chưa tạm dừng")
	inv.call("open", 0)
	check(paused, "mở Túi đồ: game tạm dừng")
	inv.call("close")
	await process_frame
	await process_frame
	check(not paused, "đóng Túi đồ: game chạy lại")


## Sáu vùng của màn hình phải do file .tscn khai; host không được dựng lại vùng nào.
func _check_authored_areas(scene_text: String, inv: Control) -> void:
	print("== A2: Sáu vùng màn hình do scene khai (sách, lưới, ô, Preview, mô tả, chân trang)")
	var areas := {
		"khung sách": ["DimLayer", "BookFrame", "LeftWing", "RightWing", "BookSpine"],
		"lưới": ["MaterialGrid"],
		"ô": ["Slot_00", "Slot_15"],
		"Preview": ["PreviewBox", "PreviewArtwork"],
		"mô tả": ["DescriptionArea", "ItemTitle", "DropLocationLabel", "EffectLabel"],
		"chân trang": ["FooterHintLabel"],
	}
	for label: String in areas:
		var missing: Array[String] = []
		for node_name: String in areas[label]:
			if not scene_text.contains("[node name=\"%s\"" % node_name):
				missing.append(node_name)
		check(missing.is_empty(), "%s: cả vùng do inventory_ui.tscn khai (thiếu: %s)" % [label, str(missing)])
	var grid := inv.get_node_or_null("%MaterialGrid") as GridContainer
	check(grid != null and grid.get_child_count() == 16 and grid.get_child(0) is InventorySlot and grid.get_child(15) is InventorySlot,
		"lưới lúc chạy gồm đúng 16 InventorySlot do scene đặt (không dựng thêm)")
	for unique_name: String in ["BookFrame", "MaterialGrid", "PreviewBox", "PreviewArtwork",
			"DescriptionArea", "FooterHintLabel", "CloseButton", "BookFlipOverlay"]:
		check(inv.get_node_or_null(String("%") + unique_name) != null,
			"%%%s truy cập được bằng unique name (đúng hợp đồng test seam)" % unique_name)


## Component trong ui/inventory/ thuần trình bày (ADR 0004 / 0006): không luồng game, không
## dựng node, không nối signal, không gán disabled, không dò group. Registry quét đủ 7 script.
func _check_component_scripts() -> void:
	print("== B: Component Túi đồ thuần trình bày (ADR 0004 / 0006)")
	for entry: Dictionary in COMPONENT_REGISTRY:
		var path := String(entry["path"])
		var raw := FileAccess.get_file_as_string(path)
		check(not raw.is_empty(), "đọc được %s" % path)
		if raw.is_empty():
			continue
		var src := _strip_comments(raw)
		check(src.contains("@tool") == bool(entry["tool"]),
			"%s: %s tool script" % [path.get_file(), "là" if bool(entry["tool"]) else "không phải"])
		var flow := _tokens_found(src, FLOW_TOKENS)
		check(flow.is_empty(), "%s: không có token luồng game / autoload / input / pause (%s)" % [path.get_file(), str(flow)])
		var built := _tokens_found(src, CONSTRUCTION_TOKENS)
		check(built.is_empty(), "%s: không dựng node lúc chạy (%s)" % [path.get_file(), str(built)])
		var actions := _tokens_found(src, HOST_ACTION_TOKENS)
		check(actions.is_empty(), "%s: không nối signal / gán disabled / dò group (%s)" % [path.get_file(), str(actions)])


## Trạng thái rỗng: không có nguyên liệu thì ẩn nhãn vị trí rơi; có nguyên liệu thì hiện lại.
func _check_empty_state(inv: Control) -> void:
	print("== E: Nhãn vị trí rơi ở trạng thái rỗng")
	var badge := inv.get_node_or_null("%DropLocationBadge") as Control
	check(badge != null, "%DropLocationBadge truy cập được")
	if badge == null:
		return
	var empty: Array[Dictionary] = []
	inv.call("set_materials", empty)
	check(not badge.visible, "không có nguyên liệu: ẩn %DropLocationBadge")
	var item := {
		"id": "amber", "name": "Hổ Phách Rừng", "count": 1,
		"drop_location": "Vị trí rơi: Rừng Rậm", "effect": "Nâng cấp kỹ năng.",
		"icon_type": "amber", "color": Color("#E88823"), "accent": Color("#FFD27D"),
	}
	var items: Array[Dictionary] = [item]
	inv.call("set_materials", items)
	check(badge.visible, "có nguyên liệu: hiện %DropLocationBadge")
	inv.call("set_materials", empty)


## Bố cục ba canvas: lưới trái không chồng lên trang phải, sách nằm trong khung hình.
func _check_layout(inv: Control) -> void:
	print("== C: Bố cục ở canvas chuẩn / 4:3 / ultrawide")
	var grid := inv.get_node_or_null("%MaterialGrid") as Control
	var preview := inv.get_node_or_null("%PreviewBox") as Control
	var desc := inv.get_node_or_null("%DescriptionArea") as Control
	var footer := inv.get_node_or_null("%FooterHintLabel") as Control
	var spine := inv.get_node_or_null("BookFrame/BookSpine") as Control
	var book := inv.get_node_or_null("%BookFrame") as Control
	check(grid != null and preview != null and desc != null and footer != null and spine != null and book != null,
		"đủ node bố cục để đo: lưới, Preview, mô tả, chân trang, gáy, khung sách")
	if grid == null or preview == null or desc == null or footer == null or book == null or spine == null:
		return
	for canvas: Vector2i in CANVASES:
		root.size = canvas
		await process_frame
		await process_frame
		inv.call("open", 0)
		await process_frame
		var grid_rect := grid.get_global_rect()
		var page_rect := book.get_global_rect().grow(-1.0)
		var right_rects := {
			"Preview": preview.get_global_rect(),
			"Mô tả": desc.get_global_rect(),
			"Chân trang": footer.get_global_rect(),
		}
		for label: String in right_rects:
			var right: Rect2 = right_rects[label]
			check(not grid_rect.intersects(right),
				"canvas %s: lưới không chồng lên %s" % [str(canvas), label])
		check(grid_rect.end.x <= spine.get_global_rect().position.x + 0.5,
			"canvas %s: lưới nằm trọn bên trái gáy sách" % str(canvas))
		check(page_rect.encloses(grid_rect) and page_rect.encloses(preview.get_global_rect())
			and page_rect.encloses(desc.get_global_rect()) and page_rect.encloses(footer.get_global_rect()),
			"canvas %s: lưới và trang phải nằm trong khung sách" % str(canvas))
		var viewport_rect := Rect2(Vector2.ZERO, Vector2(canvas))
		check(viewport_rect.encloses(book.get_global_rect()),
			"canvas %s: cả cuốn sách nằm trong khung hình" % str(canvas))


## Chẵn lẻ scene: cây lúc chạy = cây trong file; save lại (pack) không đổi cây / giá trị.
func _check_scene_parity(scene_path: String) -> void:
	print("== D: Chẵn lẻ scene %s" % scene_path.get_file())
	var text := FileAccess.get_file_as_string(scene_path)
	check(not text.is_empty(), "đọc được nội dung %s" % scene_path)
	if text.is_empty():
		return
	var authored := _parse_scene_nodes(text)
	var packed := load(scene_path) as PackedScene
	check(packed != null, "load được %s" % scene_path)
	if packed == null:
		return
	var inst := packed.instantiate()
	var owned: Array[String] = []
	var orphans: Array[String] = []
	_collect_nodes(inst, inst, owned, orphans)
	check(orphans.is_empty(), "%s: không có node dựng lúc chạy (owner null: %s)" % [scene_path.get_file(), str(orphans)])
	owned.sort()
	var declared: Array[String] = []
	for path: String in authored:
		if path != String(inst.name):
			declared.append(path)
	declared.sort()
	check(owned == declared, "%s: tập node lúc chạy khớp đúng file (%d node, lệch: %s)"
		% [scene_path.get_file(), owned.size(), str(_array_diff(owned, declared))])
	var authored_diffs: Array[String] = []
	for path: String in owned:
		var node := inst.get_node_or_null(NodePath(path))
		if node == null:
			continue
		authored_diffs.append_array(_compare_authored(node, authored.get(path, {}), []))
	check(authored_diffs.is_empty(), "%s: giá trị authored khớp file trước khi vào cây (%s)"
		% [scene_path.get_file(), str(authored_diffs.slice(0, 6))])
	# Pack + save đúng đường đi editor dùng khi Ctrl+S; so lại với file gốc.
	var tmp_path := "user://inventory_parity_%s.tscn" % scene_path.get_file().get_basename()
	var repacked := PackedScene.new()
	var err := repacked.pack(inst)
	check(err == OK, "%s: pack lại được scene" % scene_path.get_file())
	if err == OK:
		var save_err := ResourceSaver.save(repacked, tmp_path)
		check(save_err == OK, "%s: save lại scene không lỗi" % scene_path.get_file())
		if save_err == OK:
			var resaved_text := FileAccess.get_file_as_string(tmp_path)
			var resaved := _parse_scene_nodes(resaved_text)
			var diffs := _diff_scene_files(authored, resaved)
			check(diffs.is_empty(), "%s: save lại không đổi cây node / thuộc tính (%d lệch: %s)"
				% [scene_path.get_file(), diffs.size(), str(diffs.slice(0, 6))])
			var authored_connections := _parse_scene_connections(text)
			var resaved_connections := _parse_scene_connections(resaved_text)
			check(authored_connections == resaved_connections,
				"%s: save lại không thêm / đổi khối [connection] (file: %s, save: %s)"
				% [scene_path.get_file(), str(authored_connections), str(resaved_connections)])
			DirAccess.remove_absolute(tmp_path)
	# Vào cây (chạy _ready) rồi so lại: host không ghi đè giá trị authored ngoài hoạt ảnh.
	root.add_child(inst)
	await process_frame
	await process_frame
	var runtime_diffs: Array[String] = []
	for path: String in owned:
		var node := inst.get_node_or_null(NodePath(path))
		if node == null:
			continue
		var skipped: Array[String] = []
		skipped.append_array(ANIMATED_PROPS.get(String(node.name), []))
		if String(node.name) in CONTENT_TEXT_NODES:
			skipped.append("text")
		runtime_diffs.append_array(_compare_authored(node, authored.get(path, {}), skipped))
	check(runtime_diffs.is_empty(), "%s: host không ghi đè bố cục authored sau _ready (%d lệch: %s)"
		% [scene_path.get_file(), runtime_diffs.size(), str(runtime_diffs.slice(0, 6))])
	inst.get_parent().remove_child(inst)
	inst.free()


func _array_diff(a: Array[String], b: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for item in a:
		if not b.has(item):
			out.append("+" + item)
	for item in b:
		if not a.has(item):
			out.append("-" + item)
	return out


## Bộ đọc connection phải bắt được khối thật (negative control: so sánh không được rỗng giả).
func _check_connection_parser() -> void:
	print("== D0: Bộ đọc [connection] của file .tscn")
	var probe := "[connection signal=\"pressed\" from=\".\" to=\".\" method=\"_on_pressed\"]"
	check(_parse_scene_connections(probe) == ["pressed|.|.|_on_pressed"],
		"bộ đọc bắt đúng signal / from / to / method")
	check(_parse_scene_connections("[node name=\"A\" type=\"Control\"]").is_empty(),
		"file không có connection trả danh sách rỗng")


## Xem trước editor: scale authored của %BookFrame phải làm cả khung sách nằm trong canvas
## 1152x648 tại đúng offsets authored, không cần @tool trên host.
func _check_authored_preview(scene_text: String) -> void:
	print("== A4: Xem trước editor của khung sách (1152x648)")
	var nodes := _parse_scene_nodes(scene_text)
	var props: Dictionary = nodes.get("BookFrame", {}).get("props", {})
	check(not props.is_empty(), "đọc được khối BookFrame trong inventory_ui.tscn")
	if props.is_empty():
		return
	var left := float(str_to_var(String(props.get("offset_left", "0"))))
	var top := float(str_to_var(String(props.get("offset_top", "0"))))
	var right := float(str_to_var(String(props.get("offset_right", "0"))))
	var bottom := float(str_to_var(String(props.get("offset_bottom", "0"))))
	var pivot: Vector2 = str_to_var(String(props.get("pivot_offset", "Vector2(0, 0)")))
	var authored_scale: Vector2 = str_to_var(String(props.get("scale", "Vector2(1, 1)")))
	check(not authored_scale.is_equal_approx(Vector2.ONE),
		"scene authored scale cho khung sách để preview đúng (không phó mặc host): %s" % str(authored_scale))
	var size := Vector2(right - left, bottom - top)
	var preview_rect := Rect2(Vector2(left, top) + pivot - pivot * authored_scale, size * authored_scale)
	var canvas := Rect2(Vector2.ZERO, Vector2(1152, 648))
	check(canvas.encloses(preview_rect),
		"scale authored làm cả cuốn sách nằm trong canvas editor 1152x648: %s" % str(preview_rect))


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = CANVASES[0]

	_check_host_is_passive()
	_check_connection_parser()
	var scene_text := FileAccess.get_file_as_string(INVENTORY_SCENE)
	_check_authored_preview(scene_text)

	var packed := load(INVENTORY_SCENE) as PackedScene
	check(packed != null, "load được %s" % INVENTORY_SCENE)
	var inv: Control = null
	if packed != null:
		inv = packed.instantiate() as Control
		root.add_child(inv)
		await process_frame
		await process_frame
		_check_authored_areas(scene_text, inv)
		await _check_pause_behaviour(inv)
		_check_empty_state(inv)
		var book := inv.get_node_or_null("%BookFrame") as Control
		check(book != null and book.size.is_equal_approx(book.get_combined_minimum_size()),
			"host đọc kích thước sách từ scene, không đặt lại hằng số BOOK_SIZE")
	_check_component_scripts()
	if inv != null:
		await _check_layout(inv)
		inv.call("close")
		await process_frame
		inv.free()
	root.size = CANVASES[0]

	await _check_scene_parity(SLOT_SCENE)
	await _check_scene_parity(INVENTORY_SCENE)

	print("\nKẾT QUẢ: %d/%d đạt" % [_checks - _fails, _checks])
	print("DONE fails=%d" % _fails)
	quit(1 if _fails > 0 else 0)