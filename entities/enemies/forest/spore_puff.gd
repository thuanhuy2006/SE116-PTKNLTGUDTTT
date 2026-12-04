@tool
class_name ForestSporePuff
extends ForestEnemy

## Nấm Phình (kẻ xâm lấn, 12/2026 – chưa có trong GDD) – Nhỏ · Nổ vùng. Lạch bạch tới gần Foxy, phình mũ
## (vòng đỏ đúng tầm nổ) rồi NỔ BÀO TỬ quanh mình: trúng thì mất máu + chậm; chỗ nổ còn đám bào tử lơ lửng
## `cloud_time` giây – đứng trong đó bị chậm. Dạy người chơi: thấy vòng đỏ thì lùi ra, đợi nó nổ xong mới vào chém.

@export var burst_radius := 2.6
## Đám bào tử còn lại sau khi nổ (giây) và tốc độ còn lại của Foxy khi đứng trong đó
@export var cloud_time := 2.5
@export_range(0.1, 1.0) var cloud_slow := 0.55

var _burst_done := false


func _init() -> void:
	display_name = "Nấm Phình"
	model_path = "res://assets/models/enemies/forest/spore_puff/spore_puff.glb"
	size_class = SizeClass.SMALL
	max_hp = 30.0
	damage = 10
	move_speed = 2.6
	attack_range = 1.9
	windup_time = 0.9
	recover_time = 1.2
	patrol_radius = 2.5
	knockback_strength = 5.0


func body_radius() -> float:
	return 0.36

func body_height() -> float:
	return 0.85


func attack_anim_time() -> float:
	return 0.5


## Tầm nổ thật (thân to hơn thì tầm tính từ tâm cũng dài ra – khớp `try_hit_player`)
func burst_reach() -> float:
	return burst_radius + maxf(total_scale() - 1.0, 0.0) * body_radius()


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.8, 0.75, 0.68), Vector3(0, 0.3, 0), Vector3(0.45, 0.6, 0.45))
	add_part(sphere(0.5), Color(0.45, 0.2, 0.55), Vector3(0, 0.62, -0.05), Vector3(0.85, 0.45, 0.85))


func _windup_update(delta: float) -> void:
	super(delta)
	# Vòng báo đúng tầm nổ
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	var r := burst_reach() * (0.35 + 0.65 * k)
	_ring.scale = Vector3(r, 0.05, r)


func _attack_start() -> void:
	super()
	_burst_done = false


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _burst_done and _state_time >= 0.12:
		_burst_done = true
		_burst(Color(0.36, 1.0, 0.88), 16)
		shake_camera(0.12)
		Sfx.play_3d(&"enemy_spit", global_position, -1.0, 0.08)
		if try_hit_player(burst_radius) and _player and _player.has_method("apply_player_slow"):
			_player.call("apply_player_slow", cloud_slow, 1.5)
		var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
		SporeCloud.spawn(parent, global_position, burst_reach() * 0.85, cloud_time, cloud_slow)
	if _state_time >= 0.5:
		end_attack()
	return Vector3.ZERO


## Đám bào tử lơ lửng sau cú nổ: không gây sát thương, Foxy đứng trong thì chậm. Tự tan.
class SporeCloud:
	extends Node3D

	var radius := 2.2
	var life := 2.5
	var slow_mult := 0.55
	var _t := 0.0
	var _mat: StandardMaterial3D

	static func spawn(parent: Node, at: Vector3, r: float, secs: float, slow: float) -> SporeCloud:
		var c := SporeCloud.new()
		c.name = "SporeCloud"
		c.radius = r
		c.life = secs
		c.slow_mult = slow
		parent.add_child(c)
		c.global_position = at + Vector3.UP * 0.05
		return c

	func _ready() -> void:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.albedo_color = Color(0.36, 1.0, 0.88, 0.32)
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = radius
		cm.bottom_radius = radius
		cm.height = 0.04
		cm.radial_segments = 20
		disc.mesh = cm
		disc.material_override = _mat
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(disc)
		# vài cụm bào tử trôi lên
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		sm.radial_segments = 6
		sm.rings = 4
		for i in 9:
			var p := MeshInstance3D.new()
			p.mesh = sm
			p.material_override = _mat
			p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var a := TAU * float(i) / 9.0
			var rr := radius * (0.3 + 0.6 * fposmod(float(i) * 0.37, 1.0))
			p.position = Vector3(cos(a) * rr, 0.2, sin(a) * rr)
			add_child(p)
			var tw := p.create_tween().set_loops()
			tw.tween_property(p, "position:y", 0.9, 0.9 + 0.1 * float(i % 3)).set_trans(Tween.TRANS_SINE)
			tw.tween_property(p, "position:y", 0.2, 0.9 + 0.1 * float(i % 3)).set_trans(Tween.TRANS_SINE)
		scale = Vector3(0.3, 1, 0.3)
		create_tween().tween_property(self, "scale", Vector3.ONE, 0.18)

	func _physics_process(delta: float) -> void:
		_t += delta
		for pl in get_tree().get_nodes_in_group("player"):
			var pn := pl as Node3D
			if pn == null:
				continue
			var d := pn.global_position - global_position
			if absf(d.y) < 1.6 and Vector2(d.x, d.z).length() <= radius and pn.has_method("apply_player_slow"):
				pn.call("apply_player_slow", slow_mult, 0.3)
		_mat.albedo_color.a = 0.32 * clampf((life - _t) / 0.6, 0.0, 1.0)
		if _t >= life:
			queue_free()
