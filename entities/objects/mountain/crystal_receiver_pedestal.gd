class_name CrystalReceiverPedestal
extends StaticBody3D

## Bệ Thu Cổ Ngữ Hang Pha Lê:
## - Khi nhận tia sáng phản xạ từ `CrystalReflectorPillar`, phát sáng mạnh và đặt `is_on = true`
##   làm nguồn kích hoạt cho `MountainRuneGate` hoặc rương khóa.

signal state_changed(on: bool)

@export var latch_when_lit: bool = true
@export var hold_grace_time: float = 0.25

var is_on: bool = false
var _lit_timer: float = 0.0
var _latched: bool = false
var _core: MeshInstance3D
var _light: OmniLight3D
var _mat: StandardMaterial3D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group("crystal_receiver")
	_core = get_node_or_null("CoreCrystal") as MeshInstance3D
	_light = get_node_or_null("OmniLight3D") as OmniLight3D
	if _core != null:
		_mat = StandardMaterial3D.new()
		_core.material_override = _mat
	var sm := get_node_or_null("/root/SaveManager")
	if latch_when_lit and sm != null and sm.has_method("is_cleared") and bool(sm.call("is_cleared", self)):
		_latched = true
		is_on = true
	_update_visual()


func receive_beam(_is_night_beam: bool = false) -> void:
	_lit_timer = hold_grace_time
	if latch_when_lit and not _latched:
		_latched = true
		var sm := get_node_or_null("/root/SaveManager")
		if sm != null and sm.has_method("mark_cleared"):
			sm.call("mark_cleared", self)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_lit_timer = maxf(_lit_timer - delta, 0.0)
	var want_on := _latched or (_lit_timer > 0.0)
	if want_on != is_on:
		is_on = want_on
		_update_visual()
		state_changed.emit(is_on)


func _update_visual() -> void:
	var glow_col := Color(1.0, 0.82, 0.30) if is_on else Color(0.32, 0.42, 0.56)
	if _mat != null:
		_mat.albedo_color = glow_col if is_on else glow_col.darkened(0.40)
		_mat.emission_enabled = true
		_mat.emission = glow_col
		_mat.emission_energy_multiplier = 3.0 if is_on else 0.35
	if _light != null:
		_light.light_color = glow_col
		_light.light_energy = 2.6 if is_on else 0.25
