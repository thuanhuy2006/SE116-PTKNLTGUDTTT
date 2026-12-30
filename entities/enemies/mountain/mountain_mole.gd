@tool
class_name MountainMole
extends DesertScorpion

## Chuột chũi (map Núi, 12/2026 – chưa có trong GDD) – Nhỏ · PHỤC KÍCH. Kế thừa Bọ cạp (DesertScorpion): vùi dưới đất,
## gò đất trườn theo Foxy, tới gần thì trồi lên cắn (clip Dig / Emerge). Không có càng chắn phía trước.
## - Mỗi lần chui lên để lại HỐ ĐẤT (`DirtHole`) – Foxy bước vào bị chậm `hole_slow` trong lúc đứng trong hố.
## - Búa đập trúng gò → bật lên ngửa bụng choáng (như Bọ cạp); Súng bắn trúng gò → trồi sớm + nổi giận.

@export var hole_life := 6.0
@export_range(0.1, 1.0) var hole_slow := 0.6


func _init() -> void:
	super()
	display_name = "Chuột chũi"
	model_path = "res://assets/models/enemies/mountain/mole/mole.glb"
	model_scale = 1.0
	size_class = SizeClass.SMALL
	max_hp = 70.0
	damage = 9
	move_speed = 3.6
	attack_range = 1.8
	windup_time = 0.55
	recover_time = 0.9
	detect_radius = 9.0
	emerge_radius = 3.5
	front_armor = 1.0
	sting_reach = 1.7
	knockback_strength = 4.5
	interruptible = true


func body_radius() -> float:
	return 0.4

func body_height() -> float:
	return 0.7


func _build_fx() -> void:
	super()
	var m := _mound.material_override as StandardMaterial3D
	m.albedo_color = Color(0.42, 0.32, 0.24)
	_mound.scale = Vector3(1.0, 0.45, 1.0)


func _set_burrowed(on: bool, instant := false) -> void:
	super(on, instant)
	if on and not instant:
		Sfx.play_3d(&"land", global_position, -1.5, 0.08, 0.85)
		if anim and anim.has_animation(&"Dig"):
			play_once(&"Dig", 0.6)


func _emerge() -> void:
	super()
	Sfx.play_3d(&"hammer_shockwave", global_position, -2.5, 0.08, 1.25)
	ENEMY_SFX.cry(self)
	DirtHole.spawn(get_parent(), global_position, hole_life, hole_slow)


func _emerge_sfx() -> void:
	ENEMY_SFX.act(self, ENEMY_SFX.SAND, 1.2, -4.0)


func _force_out() -> void:
	super()
	Sfx.play_3d(&"armor_break", global_position, -1.0, 0.06, 1.15)
	DirtHole.spawn(get_parent(), global_position, hole_life, hole_slow)


## Hố đất: đĩa đất tối + viền đất xới, Foxy đứng trong bị chậm. Tự lấp sau `life` s.
class DirtHole:
	extends Node3D

	const RADIUS := 1.1
	var life := 6.0
	var slow := 0.6
	var _t := 0.0
	var _mat: StandardMaterial3D

	static func spawn(parent: Node, at: Vector3, secs: float, slow_mult: float) -> DirtHole:
		if parent == null:
			return null
		var h := DirtHole.new()
		h.name = "DirtHole"
		h.life = secs
		h.slow = slow_mult
		parent.add_child(h)
		h.global_position = at + Vector3.UP * 0.03
		return h

	func _ready() -> void:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = RADIUS
		cm.bottom_radius = RADIUS * 0.8
		cm.height = 0.05
		cm.radial_segments = 16
		mi.mesh = cm
		_mat = StandardMaterial3D.new()
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.albedo_color = Color(0.2, 0.14, 0.1, 0.9)
		_mat.roughness = 1.0
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var rim := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = RADIUS * 0.9
		tm.outer_radius = RADIUS * 1.2
		tm.rings = 16
		tm.ring_segments = 5
		rim.mesh = tm
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.45, 0.34, 0.24)
		rm.roughness = 1.0
		rim.material_override = rm
		rim.scale = Vector3(1, 0.5, 1)
		add_child(rim)

	func _physics_process(delta: float) -> void:
		_t += delta
		for pl in get_tree().get_nodes_in_group("player"):
			var pn := pl as Node3D
			var d := pn.global_position - global_position
			if absf(d.y) < 1.2 and Vector2(d.x, d.z).length() <= RADIUS and pn.has_method("apply_player_slow"):
				pn.call("apply_player_slow", slow, 0.3)
		if _t > life - 0.6:
			scale = Vector3.ONE * clampf((life - _t) / 0.6, 0.05, 1.0)
		if _t >= life:
			queue_free()
