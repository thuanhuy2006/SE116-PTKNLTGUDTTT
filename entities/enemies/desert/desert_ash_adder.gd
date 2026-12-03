@tool
class_name DesertAshAdder
extends ForestEnemy

## Rắn tro (bổ sung 11/2026, chưa có trong GDD) – Nhỏ · Tầm xa. Giữ khoảng cách, ngóc cổ rồi phun cục nọc
## theo đường vòng cung tới CHỖ Foxy đang đứng (vòng đỏ dưới đất báo chỗ rơi). Nọc rơi xuống thành vũng độc
## `PoisonPuddle` vài giây: đứng trong vũng bị chậm và mất máu theo nhịp. Bị áp sát thì mổ nhanh tầm gần.
## Khác Thằn lằn phun cát (bắn thẳng, né ngang) ở chỗ đạn bay vòng – phải rời khỏi vòng đỏ.
## Dùng chung model với Rắn cát (`sand_viper.glb`), chỉ khác bảng màu.

@export var glob_flight_time := 0.9
@export var bite_range := 2.0
@export var keep_distance := 6.5

var _bite := false
var _shot := false
var _aim := Vector3.ZERO
var _hit := false


func _init() -> void:
	display_name = "Rắn tro"
	model_path = "res://assets/models/enemies/desert/sand_snake/ash_adder.glb"
	model_scale = 1.1
	size_class = SizeClass.SMALL
	max_hp = 30.0
	damage = 5
	move_speed = 3.3
	turn_speed = 7.0
	attack_range = 8.0
	windup_time = 0.7
	recover_time = 1.4
	detect_radius = 10.0
	leash_radius = 14.0
	patrol_radius = 2.0
	knockback_strength = 5.0


func body_radius() -> float:
	return 0.36

func body_height() -> float:
	return 0.8


func attack_anim_time() -> float:
	return 0.45


func _build_visual() -> void:
	var skin := Color(0.5, 0.48, 0.47)
	add_part(sphere(0.5), skin, Vector3(0, 0.15, 0.1), Vector3(0.8, 0.3, 0.8))
	add_part(sphere(0.5), skin, Vector3(0, 0.45, -0.1), Vector3(0.22, 0.6, 0.22))
	add_part(sphere(0.5), skin.lightened(0.1), Vector3(0, 0.75, -0.25), Vector3(0.4, 0.25, 0.5))


func _do_chase(delta: float) -> Vector3:
	var v := super(delta)
	if state != State.CHASE:
		return v
	var to := _to_player()
	var dist := to.length()
	# Giữ khoảng cách như quái tầm xa; quá sát thì đứng mổ
	if dist > bite_range and dist < keep_distance - 1.0:
		return -to.normalized() * move_speed * 0.55 + _separation() * move_speed * 0.4
	if dist >= keep_distance - 1.0 and dist < keep_distance + 1.0:
		return to.normalized().cross(Vector3.UP) * move_speed * 0.3 * (1.0 if (get_instance_id() % 2) == 0 else -1.0)
	return v


func _windup_start() -> void:
	super()
	_bite = _to_player().length() < bite_range
	if _player:
		_aim = _player.global_position
	if not _bite:
		# Vòng đỏ đặt ở chỗ nọc sẽ rơi
		_ring.top_level = true


func _windup_update(delta: float) -> void:
	super(delta)
	if _bite:
		var kb := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
		_ring.scale = Vector3(1.0, 0.05, 1.0) * (bite_range * kb + 0.2)
		return
	if _player and _state_time < windup_time - 0.2:
		_aim = _player.global_position
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	_ring.global_position = _aim + Vector3.UP * 0.06
	_ring.scale = Vector3(1.0, 0.05, 1.0) * PoisonPuddle.RADIUS * (0.4 + 0.6 * k)


func _attack_start() -> void:
	_ring.visible = false
	_ring.top_level = false
	_ring.position = Vector3(0, 0.05, 0)
	set_tint(Color.WHITE, 0.0)
	Sfx.play_3d(&"enemy_spit", global_position, -1.5, 0.08)
	_shot = false
	_hit = false


func anim_for_state(speed: float) -> StringName:
	if state == State.ATTACK and not _bite:
		return &"Spit"
	return super(speed)


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if _bite:
		if not _hit and _state_time >= 0.12:
			_hit = true
			try_hit_player(bite_range + 0.3)
	elif not _shot and _state_time >= 0.15:
		_shot = true
		VenomGlob.launch(self, global_position + Vector3.UP * 0.75 + forward() * 0.45, _aim, glob_flight_time, damage)
	if _state_time >= 0.45:
		end_attack()
	return Vector3.ZERO


func _set_state(s: State) -> void:
	if _ring and s != State.WINDUP:
		_ring.top_level = false
		_ring.position = Vector3(0, 0.05, 0)
	super(s)


## Cục nọc bay vòng cung từ `from` tới `to` trong `secs` giây, rơi xuống thành vũng độc.
class VenomGlob:
	extends Node3D

	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var secs := 0.9
	var damage := 5
	var _t := 0.0

	static func launch(owner_node: Node3D, a: Vector3, b: Vector3, flight: float, dmg: int) -> VenomGlob:
		var g := VenomGlob.new()
		g.name = "VenomGlob"
		g.from = a
		g.to = b
		g.secs = flight
		g.damage = dmg
		var parent: Node = owner_node.get_tree().current_scene if owner_node.get_tree().current_scene else owner_node.get_parent()
		parent.add_child(g)
		g.global_position = a
		return g

	func _ready() -> void:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		sm.radial_segments = 8
		sm.rings = 4
		mi.mesh = sm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.62, 0.35, 0.85)
		m.emission_enabled = true
		m.emission = Color(0.7, 0.35, 1.0)
		m.emission_energy_multiplier = 0.8
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	func _physics_process(delta: float) -> void:
		_t += delta
		var k := clampf(_t / secs, 0.0, 1.0)
		var p := from.lerp(to, k)
		p.y += sin(k * PI) * 2.2
		global_position = p
		if k >= 1.0:
			PoisonPuddle.spawn(get_parent(), to, damage)
			queue_free()


## Vũng độc: đứng trong vũng → chậm `slow_mult` và mất `damage` máu mỗi `tick` giây. Tồn tại `life` giây.
class PoisonPuddle:
	extends Node3D

	const RADIUS := 1.4
	var damage := 5
	var life := 3.0
	var tick := 0.8
	var slow_mult := 0.6
	var _t := 0.0
	var _tick_t := 0.25
	var _mat: StandardMaterial3D

	static func spawn(parent: Node, at: Vector3, dmg: int) -> PoisonPuddle:
		var p := PoisonPuddle.new()
		p.name = "PoisonPuddle"
		p.damage = dmg
		parent.add_child(p)
		# Bám mặt đất chỗ rơi
		var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 4.0, 1)
		var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
		p.global_position = (hit.position if not hit.is_empty() else at) + Vector3.UP * 0.04
		return p

	func _ready() -> void:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = RADIUS
		cm.bottom_radius = RADIUS
		cm.height = 0.04
		cm.radial_segments = 20
		mi.mesh = cm
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.albedo_color = Color(0.55, 0.3, 0.8, 0.6)
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		scale = Vector3(0.3, 1, 0.3)
		create_tween().tween_property(self, "scale", Vector3.ONE, 0.15)

	func _physics_process(delta: float) -> void:
		_t += delta
		_tick_t -= delta
		for pl in get_tree().get_nodes_in_group("player"):
			var pn := pl as Node3D
			var d := pn.global_position - global_position
			if absf(d.y) > 1.2 or Vector2(d.x, d.z).length() > RADIUS:
				continue
			if pn.has_method("apply_player_slow"):
				pn.call("apply_player_slow", slow_mult, 0.3)
			if pn.has_method("trigger_poison_screen_effect"):
				pn.call("trigger_poison_screen_effect", 0.55)
			if _tick_t <= 0.0:
				var h := pn.get_node_or_null("Health")
				if h:
					h.damage(damage, global_position)
		if _tick_t <= 0.0:
			_tick_t = tick
		if _t > life - 0.5:
			_mat.albedo_color.a = 0.6 * clampf((life - _t) / 0.5, 0.0, 1.0)
		if _t >= life:
			queue_free()
