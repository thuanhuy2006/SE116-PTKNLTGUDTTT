class_name MothCocoon
extends Node3D

## Kén gai bọc ngọn đèn tắt trong pha sương trận Bướm đêm: cùng dây gai nụ mắt với cổng sân (`MothGate`) – thấy gai tím là "đang khóa".
## MothArena dựng (`_wrap`) và xé (`tear`) khi sóng lớn quét qua.

const VINE_A := preload("res://assets/models/forest_night/moth_gate/vine_a.res")
const VINE_B := preload("res://assets/models/forest_night/moth_gate/vine_b.res")
const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")

var _k := 0.0
var _torn := false
var _eye: StandardMaterial3D
var _t := 0.0


func _ready() -> void:
	add_to_group("xray_ignore")
	var vm := MothGate.color_material()
	_eye = MothGate.glow_material(Color.WHITE)
	for i in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = VINE_B if i == 1 else VINE_A
		mi.set_surface_override_material(0, vm)
		mi.set_surface_override_material(1, _eye)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.rotation.y = PI / 3.0 * i + 0.2
		mi.scale = Vector3(0.62, 0.78, 0.8)
		add_child(mi)
	scale = Vector3.ONE * 0.02


func tear() -> void:
	if _torn:
		return
	_torn = true
	_t = 0.0
	SUPPORT_FX.burst(self, global_position + Vector3.UP * 1.3, Color(0.8, 0.55, 1.0), 34, 6.5, 0.36)
	SUPPORT_FX.ground_pulse(self, global_position + Vector3.UP * 0.1, 3.2, Color(1.0, 0.85, 0.5))
	Sfx.play_3d(&"wood_break", global_position, 2.0, 0.04, 0.85)


func _process(delta: float) -> void:
	_t += delta
	if _torn:
		_k = maxf(0.0, _k - delta * 3.0)
		scale = Vector3(1.0 + (1.0 - _k) * 0.5, maxf(_k, 0.02), 1.0 + (1.0 - _k) * 0.5)
		if _k <= 0.0:
			queue_free()
		return
	_k = minf(1.0, _k + delta * 1.8)
	var e := _k * _k * (3.0 - 2.0 * _k)
	scale = Vector3.ONE * maxf(e, 0.02)
	_eye.albedo_color = Color.WHITE * (0.85 + 0.15 * sin(_t * 3.0))
