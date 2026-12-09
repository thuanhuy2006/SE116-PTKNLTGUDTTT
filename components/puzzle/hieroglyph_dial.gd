class_name HieroglyphDial
extends StaticBody3D

## Trụ Xoay Phù Điêu 4 Mặt (`HieroglyphDial`):
## - Quất đuôi (J - group "tail_hittable") để xoay thân trụ 90° sang mặt kế tiếp (`0..3`).
## - Khi `current_face == target_face`, `is_on = true` và đỉnh trụ phát sáng.
## - Dùng kết hợp 2–4 trụ làm nguồn (`sources`) mở cổng `RootGate` hoặc kích hoạt Thang Máy Hoàng Gia.

signal face_changed(face: int, matched: bool)

@export_range(0, 3) var current_face: int = 1
@export_range(0, 3) var target_face: int = 0

var is_on: bool = false
var _drum: Node3D
var _crest: MeshInstance3D
var _crest_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("tail_hittable")
	add_to_group("hieroglyph_dial")
	_drum = get_node_or_null("Visual/DialDrum") as Node3D
	_crest = get_node_or_null("Visual/TopCrest") as MeshInstance3D
	if _crest != null:
		_crest_mat = StandardMaterial3D.new()
		_crest.material_override = _crest_mat
	var saved_face: Variant = SaveManager.get_node_state(self, null)
	if saved_face != null:
		current_face = posmod(int(saved_face), 4)
	_apply_state(true)


func on_tail_hit(_attacker_pos: Vector3, _from_echo: bool) -> void:
	current_face = (current_face + 1) % 4
	SaveManager.set_node_state(self, current_face)
	_apply_state(false)
	face_changed.emit(current_face, is_on)


func _apply_state(instant: bool) -> void:
	is_on = (current_face == target_face)
	var target_yaw := float(current_face) * (PI * 0.5)
	if _drum != null:
		if instant:
			_drum.rotation.y = target_yaw
		else:
			var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(_drum, "rotation:y", target_yaw, 0.24)
	if _crest_mat != null:
		var col := Color(0.25, 0.96, 0.85) if is_on else Color(0.75, 0.56, 0.24)
		_crest_mat.albedo_color = col
		_crest_mat.emission_enabled = is_on
		_crest_mat.emission = col
		_crest_mat.emission_energy_multiplier = 2.0 if is_on else 0.0
