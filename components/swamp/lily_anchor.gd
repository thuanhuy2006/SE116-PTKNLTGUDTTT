class_name LilyAnchor
extends Node3D

## Vòng lau neo trên hồ (group `lily_anchor`): lá sen tự do (`FloatingProp.pushable`) bị đạn đẩy trôi vào trong
## `radius` m thì mắc lại đúng tâm vòng (`occupant`) – thành bậc đá nổi. Hình: 7 cây lau + vòng dây nổi theo mặt nước
## (group `water_follow`). Chưa có lá: vòng phát sáng nhẹ; có lá thì tắt.

signal anchored(pad: Node3D)

@export var radius := 2.2

var occupant: Node3D = null
var _glow: StandardMaterial3D


func _ready() -> void:
	add_to_group("lily_anchor")
	add_to_group("water_follow")
	var reed := StandardMaterial3D.new()
	reed.albedo_color = Color(0.5, 0.55, 0.28)
	for i in 7:
		var a := i * TAU / 7.0
		var r := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.08
		cm.height = 2.2 + 0.3 * sin(i * 2.3)
		r.mesh = cm
		r.material_override = reed
		r.position = Vector3(cos(a) * 2.0, cm.height * 0.5 - 0.6, sin(a) * 2.0)
		r.rotation.z = cos(a) * 0.12
		r.rotation.x = -sin(a) * 0.12
		add_child(r)
	_glow = StandardMaterial3D.new()
	_glow.albedo_color = Color(0.55, 0.85, 0.45)
	_glow.emission_enabled = true
	_glow.emission = Color(0.5, 0.95, 0.45)
	_glow.emission_energy_multiplier = 0.9
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.95
	tm.outer_radius = 2.08
	ring.mesh = tm
	ring.material_override = _glow
	ring.position.y = 0.04
	add_child(ring)


func on_anchor(pad: Node3D) -> void:
	_glow.emission_energy_multiplier = 0.0
	_glow.albedo_color = Color(0.45, 0.42, 0.3)
	anchored.emit(pad)
	get_tree().call_group("hud", "flash_message", "Lá sen mắc vào vòng lau!", 1.4)
