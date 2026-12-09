class_name LightObelisk
extends StaticBody3D

## Cột đá Obelisk thu nhận ánh sáng từ Gương Phản Chiếu (`SolarMirror`).
## - `require_night = false`: Nhận tia Mặt Trời (Ban ngày).
## - `require_night = true`: Nhận tia Ánh Trăng (Ban đêm).
## - `any_time = true`: Nhận bất kỳ tia sáng nào.
## Khi nhận đúng tia sáng, `is_on = true` (dùng làm nguồn cho RootGate, LiftPlatform...).

signal state_changed(on: bool)

@export var require_night: bool = false
@export var any_time: bool = false
@export var latch_when_lit: bool = false
@export var hold_grace_time: float = 0.25

var is_on: bool = false
var _lit_timer: float = 0.0
var _latched: bool = false
var _crystal: MeshInstance3D
var _light: OmniLight3D
var _mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("light_obelisk")
	_crystal = get_node_or_null("Visual/TopCrystal") as MeshInstance3D
	_light = get_node_or_null("OmniLight3D") as OmniLight3D
	if _crystal != null:
		_mat = StandardMaterial3D.new()
		_crystal.material_override = _mat
	if latch_when_lit and SaveManager.is_cleared(self):
		_latched = true
		is_on = true
	_update_visual()


func receive_beam(is_night_beam: bool) -> void:
	if any_time or (is_night_beam == require_night):
		_lit_timer = hold_grace_time
		if latch_when_lit and not _latched:
			_latched = true
			SaveManager.mark_cleared(self)


func _physics_process(delta: float) -> void:
	_lit_timer = maxf(_lit_timer - delta, 0.0)
	var want_on := _latched or (_lit_timer > 0.0)
	if want_on != is_on:
		is_on = want_on
		_update_visual()
		state_changed.emit(is_on)


func _update_visual() -> void:
	var base_col := Color(0.35, 0.78, 1.0) if require_night else Color(1.0, 0.82, 0.24)
	if _mat != null:
		_mat.albedo_color = base_col if is_on else base_col.darkened(0.45)
		_mat.emission_enabled = true
		_mat.emission = base_col
		_mat.emission_energy_multiplier = 2.2 if is_on else 0.35
	if _light != null:
		_light.light_color = base_col
		_light.light_energy = 1.9 if is_on else 0.2
