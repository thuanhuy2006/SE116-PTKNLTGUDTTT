@tool
class_name MountainLavaGolem
extends DesertSandstoneGolem

## Golem dung nham (map Núi) – Lớn · Có giáp. Đấm đất tỏa SÓNG LỬA (nhảy qua là né, như Golem sa thạch) và văng ra
## `puddle_count` VŨNG LỬA trước mặt cháy vài giây. Giáp vỡ rồi mà `regen_delay` giây không trúng đòn nào thì đứng lại
## HỒI GIÁP (`regen_time` giây, người sáng cam) – đánh trúng lúc đó là ngắt → giáp vỡ phải đánh dồn.

@export var puddle_count := 3
@export var puddle_distance := 2.8
@export var regen_delay := 6.0
@export var regen_time := 1.5

var _since_hit := 0.0
var _regen := -1.0


func _init() -> void:
	super()
	display_name = "Golem dung nham"
	model_path = "res://assets/models/enemies/mountain/lava_golem/lava_golem.glb"
	model_scale = 1.0
	debris_color = Color(1.0, 0.5, 0.15)
	wave_color = Color(1.0, 0.45, 0.1, 0.9)
	max_hp = 160.0
	damage = 20
	move_speed = 1.7
	turn_speed = 2.2
	attack_range = 3.6
	windup_time = 1.0
	recover_time = 1.4
	detect_radius = 9.0
	armor_max = 60.0


func body_radius() -> float:
	return 0.95

func body_height() -> float:
	return 2.8


func is_regenerating() -> bool:
	return _regen >= 0.0


func _physics_process(delta: float) -> void:
	if active and state != State.DEAD:
		_since_hit += delta
		if _regen < 0.0 and armor <= 0.0 and state == State.CHASE and _since_hit >= regen_delay:
			_regen = 0.0
			if anim and anim.has_animation(&"ArmorRegen"):
				play_once(&"ArmorRegen", regen_time, anim.get_animation(&"ArmorRegen").length / regen_time)
		if _regen >= 0.0:
			_regen += delta
			_hold_player_outside(delta)
			velocity = Vector3.ZERO
			set_tint(MountainFx.LAVA_COLOR, 0.4 + 0.5 * _regen / regen_time)
			if _regen >= regen_time:
				_finish_regen()
			return
	super(delta)


func _stop_regen() -> void:
	_regen = -1.0
	_anim_lock = 0.0
	set_tint(Color.WHITE, 0.0)


func _finish_regen() -> void:
	_stop_regen()
	armor = armor_max
	_since_hit = 0.0
	flash(MountainFx.LAVA_COLOR, 0.3)
	_burst(debris_color, 10)
	if model:
		create_tween().tween_property(model, "scale", Vector3.ONE * model_scale, 0.2)


func take_hit(amount: float, hit_dir: Vector3) -> void:
	_since_hit = 0.0
	if _regen >= 0.0:
		_stop_regen()
	super(amount, hit_dir)


func set_active(on: bool) -> void:
	if _regen >= 0.0:
		_stop_regen()
	super(on)


func _slam_fx() -> void:
	super()
	for i in puddle_count:
		var a := deg_to_rad(50.0) * (i - (puddle_count - 1) * 0.5)
		var d := forward().rotated(Vector3.UP, a)
		LavaPuddle.spawn(self, global_position + d * (puddle_distance + scaled_radius()), 5)


## Vũng lửa: đứng trong vũng mất `damage` máu mỗi `tick` giây. Tồn tại `life` giây; nhảy qua không sao.
class LavaPuddle:
	extends Node3D

	const RADIUS := 1.2
	var damage := 5
	var life := 3.5
	var tick := 0.8
	var _t := 0.0
	var _tick_t := 0.45     # vừa văng ra chưa bỏng ngay – kịp bước ra

	## Không có mặt đất ở đó (mép vực) → không tạo
	static func spawn(e: ForestEnemy, at: Vector3, dmg: int) -> void:
		var g := MountainFx.ground_at(e, at)
		if g == Vector3.INF:
			return
		var p := LavaPuddle.new()
		p.name = "LavaPuddle"
		p.damage = dmg
		MountainFx.fx_parent(e).add_child(p)
		p.add_to_group("lava_puddle")
		p.global_position = g + Vector3.UP * 0.05

	func _ready() -> void:
		for k in 2:
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = RADIUS * (1.0 if k == 0 else 0.62)
			cm.bottom_radius = cm.top_radius
			cm.height = 0.04 + 0.02 * k
			cm.radial_segments = 14
			mi.mesh = cm
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(0.85, 0.22, 0.05) if k == 0 else Color(1.0, 0.68, 0.2)
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
		scale = Vector3(0.3, 1, 0.3)
		create_tween().tween_property(self, "scale", Vector3.ONE, 0.18)

	func _physics_process(delta: float) -> void:
		_t += delta
		_tick_t -= delta
		if _tick_t <= 0.0:
			_tick_t = tick
			for pl in get_tree().get_nodes_in_group("player"):
				var pn := pl as Node3D
				var d := pn.global_position - global_position
				if d.y < 0.6 and d.y > -1.2 and Vector2(d.x, d.z).length() <= RADIUS:
					var h := pn.get_node_or_null("Health")
					if h:
						h.damage(damage, global_position)
		if _t >= life:
			queue_free()
		elif _t > life - 0.4:
			scale = Vector3.ONE * maxf((life - _t) / 0.4, 0.02)


## Cục dung nham bay vòng cung tới `to`, rơi trúng Foxy trong `LavaPuddle.RADIUS` m thì mất `damage`, rồi thành vũng lửa.
class LavaGlob:
	extends Node3D

	var owner_enemy: ForestEnemy
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var secs := 1.0
	var damage := 10
	var _t := 0.0

	static func launch(e: ForestEnemy, a: Vector3, b: Vector3, flight: float, dmg: int) -> void:
		var g := LavaGlob.new()
		g.name = "LavaGlob"
		g.owner_enemy = e
		g.from = a
		g.to = b
		g.secs = flight
		g.damage = dmg
		MountainFx.fx_parent(e).add_child(g)
		g.global_position = a

	func _ready() -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = ForestEnemy.sphere(0.32, 8)
		var m := StandardMaterial3D.new()
		m.albedo_color = MountainFx.LAVA_COLOR
		m.emission_enabled = true
		m.emission = MountainFx.LAVA_COLOR
		m.emission_energy_multiplier = 1.4
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

	func _physics_process(delta: float) -> void:
		_t += delta
		var k := clampf(_t / secs, 0.0, 1.0)
		var p := from.lerp(to, k)
		p.y += sin(k * PI) * 3.0
		global_position = p
		if k < 1.0:
			return
		for pl in get_tree().get_nodes_in_group("player"):
			var pn := pl as Node3D
			var d := pn.global_position - to
			if absf(d.y) < 1.6 and Vector2(d.x, d.z).length() <= LavaPuddle.RADIUS:
				var h := pn.get_node_or_null("Health")
				if h:
					h.damage(damage, to)
		if is_instance_valid(owner_enemy) and not owner_enemy.is_dead():
			LavaPuddle.spawn(owner_enemy, to, 5)
		queue_free()
