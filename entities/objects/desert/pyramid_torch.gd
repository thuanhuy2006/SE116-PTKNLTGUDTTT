class_name PyramidTorch
extends StaticBody3D

## Đuốc lửa cổ đại trong Kim Tự Tháp:
## Nhấp nháy nhẹ ngọn lửa 3D và đèn OmniLight3D để tạo bầu không khí hầm mộ cổ đại.
## Hỗ trợ bật sáng phản ứng qua unlock_sources (không dùng CameraFocus).

@export var start_lit: bool = true
@export var unlock_sources: Array[NodePath] = []

var is_lit: bool = true
var _flame: Node3D
var _light: OmniLight3D
var _base_energy := 1.35
var _seed := 0.0


func _ready() -> void:
	_flame = get_node_or_null("Flame") as Node3D
	_light = get_node_or_null("OmniLight3D") as OmniLight3D
	if _light != null:
		_base_energy = _light.light_energy
	var ref_pos := global_position if is_inside_tree() else position
	_seed = ref_pos.x * 1.7 + ref_pos.z * 2.3
	set_lit(start_lit)


## Bật hoặc tắt ngọn lửa và ánh sáng của đuốc.
func set_lit(lit: bool) -> void:
	is_lit = lit
	var f := _flame if _flame != null else get_node_or_null("Flame") as Node3D
	var l := _light if _light != null else get_node_or_null("OmniLight3D") as OmniLight3D
	if f != null:
		f.visible = lit
	if l != null:
		l.visible = lit


func _process(_delta: float) -> void:
	if not is_lit:
		for src_path in unlock_sources:
			if src_path.is_empty():
				continue
			var src := get_node_or_null(src_path)
			if src != null and is_instance_valid(src) and src.get("is_on") == true:
				set_lit(true)
				break
		if not is_lit:
			return
	var t := Time.get_ticks_msec() * 0.006 + _seed
	var wave := sin(t) * 0.5 + sin(t * 2.3) * 0.3
	if _flame != null:
		_flame.scale = Vector3(1.0 + wave * 0.08, 1.0 + wave * 0.16, 1.0 - wave * 0.08)
	if _light != null:
		_light.light_energy = _base_energy + wave * 0.22
