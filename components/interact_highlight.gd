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

const SHADER := preload("res://assets/shaders/interact_highlight.gdshader")
const GRASS_WIND := "res://assets/shaders/grass_wind.gdshader"

@export var radius := 3.5
@export var max_height_diff := 4.0
@export var scan_interval := 0.15
@export var fade_speed := 5.0
## Màu xanh lơ – nổi trên nền cỏ xanh / lá vàng / đất nâu (vàng cũ bị lẫn với nền)
@export var glow_color := Color(0.1, 0.9, 1.0)

## node → { "s": độ sáng hiện tại, "on": đang trong tầm, "mats": [[mesh, material, overlay cũ], ...] }
var _items := {}
var _scan_t := 0.0
var _player: Node3D


func _ready() -> void:
	_player = get_parent() as Node3D


func _process(delta: float) -> void:
	if _player == null:
		return
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = scan_interval
		_scan()
	for n: Node in _items.keys():
		var it: Dictionary = _items[n]
		if not is_instance_valid(n):
			_items.erase(n)
			continue
		var target := 1.0 if it.on else 0.0
		it.s = move_toward(it.s, target, fade_speed * delta)
		for e: Array in it.mats:
			if is_instance_valid(e[0]):
				(e[1] as ShaderMaterial).set_shader_parameter("strength", it.s)
		if it.s <= 0.0 and not it.on:
			_release(n, it)
			_items.erase(n)


func _scan() -> void:
	var from := _player.global_position
	for n: Node in _items.keys():
		if is_instance_valid(n):
			_items[n].on = false
	for n in get_tree().get_nodes_in_group("tail_hittable") + get_tree().get_nodes_in_group("highlightable"):
		if not _eligible(n, from):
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
			_items[n] = {"s": 0.0, "on": true, "mats": _apply(n)}
		_items[n].on = true


func _eligible(n: Node, from: Vector3) -> bool:
	if not (n is Node3D) or n == _player or not (n as Node3D).is_visible_in_tree():
		return false
	if n.is_in_group("enemy") or n.is_in_group("squirrel"):
		return false
	if n.has_method("can_highlight"):
		if not bool(n.call("can_highlight")):
			return false
	else:
		for prop in ["_done", "is_cut", "is_open"]:
			if n.get(prop) == true:
				return false
	var p: Vector3 = n.call("highlight_point", from) if n.has_method("highlight_point") else (n as Node3D).global_position
	if absf(p.y - from.y) > max_height_diff:
		return false
	return Vector2(p.x - from.x, p.z - from.z).length() <= radius


func _apply(n: Node) -> Array:
	var out: Array = []
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		for k in c.get_children():
			stack.append(k)
		if not (c is MeshInstance3D) or c == n:
			continue
		var mi := c as MeshInstance3D
		var nm := String(mi.name)
		if mi.mesh == null or nm.begins_with("Halo") or nm.begins_with("Icon") or (mi.get_parent() and String(mi.get_parent().name).begins_with("Icon")):
			continue
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("glow_color", glow_color)
		m.set_shader_parameter("strength", 0.0)
		m.set_shader_parameter("sway", _sway_of(mi))
		out.append([mi, m, mi.material_overlay])
		mi.material_overlay = m
	return out


func _release(_n: Node, it: Dictionary) -> void:
	for e: Array in it.mats:
		if is_instance_valid(e[0]) and (e[0] as MeshInstance3D).material_overlay == e[1]:
			(e[0] as MeshInstance3D).material_overlay = e[2]


## Mesh lay gió (shader grass_wind) → lấy hệ số `sway` để lớp sáng lay cùng
func _sway_of(mi: MeshInstance3D) -> float:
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
	var from := _player.global_position if _player else Vector3.ZERO
	for n: Node in _items.keys():
		if is_instance_valid(n) and _items[n].on and n.is_in_group("tail_hittable"):
			var p: Vector3 = n.call("highlight_point", from) if n.has_method("highlight_point") else (n as Node3D).global_position
			out.append([n, p])
	return out
