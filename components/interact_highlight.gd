class_name InteractHighlight
extends Node

## Làm vật tương tác được (group `tail_hittable`, hoặc `highlightable` cho vật tương tác không cần chém) phát sáng nhẹ khi Foxy đứng gần – dễ phân biệt với đồ trang trí.
## Gắn làm con của Foxy (Foxy3D tự thêm trong `_ready`). Cứ `scan_interval` giây quét vật trong `radius` quanh Foxy,
## đặt `material_overlay` (shader interact_highlight) cho các MeshInstance3D của vật, sáng / tắt dần theo `fade_speed`.
## Vật có thể khai báo:
##   - `can_highlight() -> bool`: false thì không sáng (đã chém đứt, đã mở, đã vỡ…)
##   - `highlight_point(from) -> Vector3`: điểm đo khoảng cách (vật dài / treo cao)
## Không có `can_highlight()` thì tự đoán theo biến thường gặp: `_done`, `is_cut`, `is_open` = true → bỏ qua.
## Bỏ qua quái, sóc (đã có mũi tên / hành vi riêng) và mesh tên bắt đầu bằng Halo / Icon.
##
## Viền nền (12/2026 – góp ý playtest "màu vật tương tác chìm trong nền cỏ / cây"): vật còn tương tác được trong
## `ambient_radius` LUÔN có viền xanh lơ mảnh + phủ nhẹ (tham số shader `ambient`) để tách khỏi nền ngay từ xa – không
## thêm biểu tượng nổi. Vào tầm `radius` thì sáng đậm, nhấp nháy như cũ (`strength`).
## Vật có thể tắt viền nền bằng `show_ambient() -> bool`; vật không có script riêng (bia trò bắn bia) không có viền nền.

const SHADER := preload("res://assets/shaders/interact_highlight.gdshader")
## Vật dài có `highlight_point` (mành dây leo, thước nước) có thể vươn xa gốc node từng này mét
const FAR_MARGIN := 16.0
const GRASS_WIND := "res://assets/shaders/grass_wind.gdshader"

@export var radius := 3.5
@export var max_height_diff := 4.0
@export var scan_interval := 0.15
@export var fade_speed := 5.0
## Màu xanh lơ – nổi trên nền cỏ xanh / lá vàng / đất nâu (vàng cũ bị lẫn với nền)
@export var glow_color := Color(0.1, 0.9, 1.0)
## Tầm hiện viền nền (m) – 0 = tắt
@export var ambient_radius := 26.0

## node → { "s": độ sáng gần, "a": độ viền nền, "on": đang trong tầm gần, "amb": trong tầm viền nền,
##          "mats": [[mesh, material, overlay cũ], ...] }
var _items := {}
var _scan_t := 0.0
var _player: Node3D


func _ready() -> void:
	_player = get_parent() as Node3D


func _exit_tree() -> void:
	for n in _items.keys():
		if is_instance_valid(n):
			_release(n, _items[n])
	_items.clear()


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = scan_interval
		_scan()
	for n in _items.keys():
		if not is_instance_valid(n):
			_items.erase(n)
			continue
		var it: Dictionary = _items[n]
		var target := 1.0 if it.on else 0.0
		it.s = move_toward(it.s, target, fade_speed * delta)
		it.a = move_toward(it.a, 1.0 if it.amb else 0.0, delta * 2.0)
		for e: Array in it.mats:
			if is_instance_valid(e[0]):
				(e[1] as ShaderMaterial).set_shader_parameter("strength", it.s)
				(e[1] as ShaderMaterial).set_shader_parameter("ambient", it.a)
		if it.s <= 0.0 and not it.on and it.a <= 0.0 and not it.amb:
			_release(n, it)
			_items.erase(n)


func _scan() -> void:
	if not is_instance_valid(_player):
		return
	var from := _player.global_position
	for n in _items.keys():
		if not is_instance_valid(n):
			_items.erase(n)
			continue
		_items[n].on = false
		_items[n].amb = false
	var all: Array = get_tree().get_nodes_in_group("tail_hittable") + get_tree().get_nodes_in_group("highlightable")
	var far := maxf(ambient_radius, radius) + FAR_MARGIN
	var far2 := far * far
	for n in all:
		# vật ở xa hẳn: loại ngay bằng 1 phép đo (map có ~70 vật, đa số ở xa – 12/2026: lượt quét 1,2 ms trên điện thoại)
		if is_instance_valid(n) and n is Node3D and (n as Node3D).global_position.distance_squared_to(from) > far2:
			continue
		var near := _eligible(n, from)
		var amb := ambient_radius > 0.0 and _ambient_ok(n) and _eligible(n, from, ambient_radius, max_height_diff * 2.5)
		if not near and not amb:
			continue
		if _items.has(n):
			# Vật đổi model (ví dụ dây leo nở hoa) → gắn lại lớp sáng cho mesh mới
			var stale := false
			for e: Array in _items[n].mats:
				if not is_instance_valid(e[0]) or not (e[0] as Node).is_inside_tree():
					stale = true
					break
			if stale:
				_release(n, _items[n])
				_items[n].mats = _apply(n)
		else:
			_items[n] = {"s": 0.0, "a": 0.0, "on": false, "amb": false, "mats": _apply(n)}
		_items[n].on = near
		_items[n].amb = amb


## Viền nền: chỉ cho vật có script riêng (bỏ bia trò bắn bia…) và không tự tắt bằng show_ambient()
func _ambient_ok(n: Variant) -> bool:
	if not is_instance_valid(n) or not (n is Node):
		return false
	var sc: Script = (n as Node).get_script()
	if sc == null or sc.resource_path == "":
		return false
	return not ((n as Node).has_method("show_ambient") and not bool((n as Node).call("show_ambient")))


func _eligible(n: Variant, from: Vector3, r := -1.0, dy := -1.0) -> bool:
	if not is_instance_valid(n) or not (n is Node3D):
		return false
	var node := n as Node3D
	if node.is_queued_for_deletion() or node == _player or not node.is_visible_in_tree():
		return false
	if node.is_in_group("enemy") or node.is_in_group("squirrel"):
		return false
	if node.has_method("can_highlight"):
		if not bool(node.call("can_highlight")):
			return false
	else:
		for prop in ["_done", "is_cut", "is_open"]:
			if node.get(prop) == true:
				return false
	var p: Vector3 = node.call("highlight_point", from) if node.has_method("highlight_point") else node.global_position
	if absf(p.y - from.y) > (max_height_diff if dy < 0.0 else dy):
		return false
	return Vector2(p.x - from.x, p.z - from.z).length() <= (radius if r < 0.0 else r)


func _apply(n: Variant) -> Array:
	var out: Array = []
	if not is_instance_valid(n) or not (n is Node):
		return out
	var root := n as Node
	# vật chỉ muốn sáng viền một phần (ví dụ cửa xả: đống rác, không sáng cả miệng cống đá)
	if root.has_method("highlight_root"):
		var hr: Variant = root.call("highlight_root")
		if hr is Node and is_instance_valid(hr):
			root = hr
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if not is_instance_valid(c):
			continue
		for k in c.get_children():
			if is_instance_valid(k):
				stack.append(k)
		if not (c is MeshInstance3D) or c == root:
			continue
		var mi := c as MeshInstance3D
		var nm := String(mi.name)
		# Lửa, khối hắt sáng… (group no_highlight): phủ viền lên sẽ lộ hình khối
		if mi.mesh == null or mi.is_in_group(&"no_highlight") or nm.begins_with("Halo") or nm.begins_with("Icon") or (mi.get_parent() and String(mi.get_parent().name).begins_with("Icon")):
			continue
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("glow_color", glow_color)
		m.set_shader_parameter("strength", 0.0)
		m.set_shader_parameter("sway", _sway_of(mi))
		out.append([mi, m, mi.material_overlay])
		mi.material_overlay = m
	return out


func _release(_n: Variant, it: Dictionary) -> void:
	if not it.has("mats"):
		return
	for e: Array in it.mats:
		if is_instance_valid(e[0]) and (e[0] as MeshInstance3D).material_overlay == e[1]:
			(e[0] as MeshInstance3D).material_overlay = e[2]


## Mesh lay gió (shader grass_wind) → lấy hệ số `sway` để lớp sáng lay cùng
func _sway_of(mi: MeshInstance3D) -> float:
	if not is_instance_valid(mi) or mi.mesh == null:
		return 0.0
	var mat: Material = mi.material_override
	if mat == null and mi.mesh.get_surface_count() > 0:
		mat = mi.get_surface_override_material(0)
		if mat == null:
			mat = mi.mesh.surface_get_material(0)
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader and (mat as ShaderMaterial).shader.resource_path == GRASS_WIND:
		var v = (mat as ShaderMaterial).get_shader_parameter("sway")
		return float(v) if v != null else 1.0
	return 0.0


## Vật tương tác bằng chém (group `tail_hittable`) đang sáng viền trong tầm – cho hỗ trợ nhắm khi chém (Foxy3D).
## Trả về [[node, điểm nhắm], ...]
func aim_candidates() -> Array:
	var out: Array = []
	var from := _player.global_position if is_instance_valid(_player) else Vector3.ZERO
	for n in _items.keys():
		if not is_instance_valid(n):
			_items.erase(n)
			continue
		var it: Dictionary = _items[n]
		if it.on and (n is Node) and (n as Node).is_in_group("tail_hittable"):
			var p: Vector3 = n.call("highlight_point", from) if n.has_method("highlight_point") else (n as Node3D).global_position
			out.append([n, p])
	return out
