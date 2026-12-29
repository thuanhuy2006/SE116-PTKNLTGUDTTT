@tool
class_name ForestSpider
extends ForestEnemy

## Nhện rừng – Nhỏ · Tầm xa (quái mới cho màn Rừng). Đứng cách Foxy vài mét, báo đòn (rung, vòng đỏ nhỏ) rồi
## phun tơ: cục tơ bay thẳng tới chỗ Foxy đứng lúc phun, trúng thì mất `damage` máu và bị tơ quấn chân –
## chậm `slow_mult` trong `slow_time` giây. Foxy áp sát (gần hơn `bite_range`) thì nhện nhảy cắn.
## Dạy: né sang ngang khi thấy nhện báo đòn, hoặc lướt áp sát chém (máu 3 nhát, bị chém thì ngắt đòn).

@export var web_speed := 10.0
@export var web_range := 9.0
@export_range(0.1, 1.0) var slow_mult := 0.5
@export var slow_time := 2.0
## Gần hơn khoảng này thì cắn thay vì phun tơ
@export var bite_range := 2.4
@export var bite_speed := 7.0

var _bite := false
var _shot := false
var _hit := false
var _aim := Vector3.ZERO


func _init() -> void:
	role = Role.RANGED
	ranged_keep = 6.0
	# 12/2026 (góp ý playtest): to hơn + dấu hiệu bị nhiễm (gân / viền tím, tinh thể trên lưng)
	visual_scale = 1.3
	infection = 1.0
	display_name = "Nhện rừng"
	model_path = "res://assets/models/enemies/forest/spider/spider.glb"
	model_scale = 1.2
	size_class = SizeClass.SMALL
	max_hp = 30.0
	damage = 5
	move_speed = 3.6
	turn_speed = 9.0
	attack_range = 6.5
	windup_time = 0.65
	recover_time = 1.1
	detect_radius = 9.0
	patrol_radius = 2.5
	knockback_strength = 5.0


func body_radius() -> float:
	return 0.45

func body_height() -> float:
	return 0.75


func attack_anim_time() -> float:
	return 0.45


## Hình dựng bằng code khi không có model
func _build_visual() -> void:
	var body := Color(0.22, 0.18, 0.32)
	add_part(sphere(0.5), body, Vector3(0, 0.45, -0.15), Vector3(0.8, 0.6, 0.9))
	add_part(sphere(0.5), body.lightened(0.1), Vector3(0, 0.42, 0.35), Vector3(0.45, 0.4, 0.45))
	for s in [-1, 1]:
		add_part(sphere(0.05, 6), Color(1, 0.85, 0.3), Vector3(0.1 * s, 0.5, 0.56), Vector3.ONE, Vector3.ZERO, null, 1.5)
		for i in 4:
			add_part(box(Vector3(0.7, 0.06, 0.06)), body.darkened(0.3), Vector3(0.45 * s, 0.3, 0.3 - i * 0.22), Vector3.ONE, Vector3(0, (i - 1.5) * 0.25 * s, -0.6 * s))


func _windup_start() -> void:
	super()
	_bite = _to_player().length() < bite_range
	if _player:
		_aim = _player.global_position


func _windup_update(delta: float) -> void:
	super(delta)
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	if not _bite:
		# Phun tơ: vòng báo nhỏ quanh nhện (không phải vùng cắn) + vệt mảnh chỉ đường tơ bay; giây cuối khóa hướng
		_ring.scale = Vector3(1.0, 0.05, 1.0) * (0.3 + 0.7 * k)
		if _player and not windup_locked():
			_aim = _player.global_position
		var d := _aim - global_position
		d.y = 0.0
		show_lane(minf(d.length(), web_range), 0.35, 0.3 + 0.7 * k, windup_locked(), 0.4)
	else:
		# Nhảy cắn: vệt đúng quãng nhảy + tầm cắn
		_ring.visible = false
		show_lane(bite_speed * 0.3 + 1.0, body_radius() * 2.0 + 0.4, 0.3 + 0.7 * k, windup_locked())
	body_pivot.position.x = sin(_state_time * 50.0) * 0.03


func _attack_start() -> void:
	super()
	_shot = false
	_hit = false
	if not _bite:
		Sfx.play_3d(&"enemy_spit", global_position, -1.5, 0.08)
	if _bite:
		ENEMY_SFX.act(self, ENEMY_SFX.BITE, 1.2, -4.0)
		var f := forward()
		velocity = Vector3(f.x * bite_speed, 3.5, f.z * bite_speed)


func _attack_update(_delta: float) -> Vector3:
	if _bite:
		if not _hit and try_hit_player(1.0):
			_hit = true
		if _state_time >= 0.3 and is_on_floor():
			velocity.x *= 0.3
			velocity.z *= 0.3
			end_attack()
		return Vector3.ZERO
	velocity.x = 0.0
	velocity.z = 0.0
	if not _shot and _state_time >= 0.18:
		_shot = true
		_fire()
	if _state_time >= 0.45:
		end_attack()
	return Vector3.ZERO


func _fire() -> void:
	var from := global_position + Vector3.UP * 0.55 + forward() * 0.5
	var to := _aim + Vector3.UP * 0.5
	var shot := WebShot.new()
	shot.name = "WebShot"
	shot.spider = self
	shot.velocity = (to - from).normalized() * web_speed
	shot.max_dist = web_range
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	parent.add_child(shot)
	shot.global_position = from


## Cục tơ trúng Foxy: mất máu + tơ quấn chân (chậm)
func web_hit(player: Node3D) -> void:
	if not is_instance_valid(player):
		return
	if player.has_method("apply_player_slow"):
		player.call("apply_player_slow", slow_mult, slow_time)
	if is_instance_valid(self) and not is_dead():
		_player = player
		hurt_player(damage)
	else:
		var h := player.get_node_or_null("Health")
		if h:
			h.damage_light(damage, player.global_position)
	WebSnare.attach(player, slow_time)


## Cục tơ bay thẳng; chạm Foxy (≤ 0,6 m) → web_hit; chạm địa hình / bay quá tầm → tan
class WebShot:
	extends Node3D

	var spider: Node
	var velocity := Vector3.ZERO
	var max_dist := 9.0
	var _dist := 0.0
	var deflected := false

	func _enter_tree() -> void:
		add_to_group("enemy_projectile")

	## Quạt phản: tơ bay ngược về nhện, trúng quái → mất máu + dính tơ choáng 1,2 s
	func fan_deflect(src: Vector3) -> void:
		if deflected:
			return
		deflected = true
		var PD = load("res://entities/enemies/projectile_deflect.gd")
		var t: Vector3 = PD.target_for(get_tree(), spider, global_position)
		var dir := (t - global_position) if t != Vector3.INF else (global_position - src)
		dir.y = 0.0 if t == Vector3.INF else dir.y
		velocity = dir.normalized() * velocity.length() * 1.3
		_dist = 0.0
		max_dist = 14.0
		PD.mark(self)

	func _ready() -> void:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.95, 1.0)
		m.emission_enabled = true
		m.emission = Color(0.8, 0.85, 1.0)
		m.emission_energy_multiplier = 0.5
		var core := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.18
		sm.height = 0.36
		sm.radial_segments = 8
		sm.rings = 4
		core.mesh = sm
		core.material_override = m
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(core)
		# Vài sợi tơ kéo phía sau
		for i in 3:
			var strand := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.03, 0.03, 0.5)
			strand.mesh = bm
			strand.material_override = m
			strand.position = Vector3((i - 1) * 0.08, 0.0, -0.3)
			add_child(strand)

	func _physics_process(delta: float) -> void:
		var step := velocity * delta
		var from := global_position
		var to := from + step
		if step.length_squared() > 0.0001:
			look_at(to, Vector3.UP)
		var q := PhysicsRayQueryParameters3D.create(from, to, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if deflected:
			for e in get_tree().get_nodes_in_group("enemy"):
				var en := e as ForestEnemy
				if en and en.active and not en.is_dead() and Geometry3D.get_closest_point_to_segment(en.global_position + Vector3.UP * 0.5, from, to).distance_to(en.global_position + Vector3.UP * 0.5) < 0.9:
					en.take_hit(15.0, velocity.normalized())
					if not en.is_dead():
						en._react_stun(1.2)
						en.float_text("DÍNH TƠ!", Color(0.9, 0.95, 1.0), en.global_position + Vector3.UP * 1.6)
					queue_free()
					return
			if not hit.is_empty() or _dist >= max_dist:
				queue_free()
				return
			global_position = to
			_dist += step.length()
			return
		for p in get_tree().get_nodes_in_group("player"):
			var pn := p as Node3D
			if pn and Geometry3D.get_closest_point_to_segment(pn.global_position + Vector3.UP * 0.6, from, to).distance_to(pn.global_position + Vector3.UP * 0.6) < 0.6:
				if is_instance_valid(spider):
					spider.call("web_hit", pn)
				else:
					WebSnare.attach(pn, 2.0)
				queue_free()
				return
		if not hit.is_empty() or _dist >= max_dist:
			queue_free()
			return
		global_position = to
		_dist += step.length()


## Tơ quấn quanh chân Foxy trong lúc bị chậm (chỉ để nhìn)
class WebSnare:
	extends Node3D

	static func attach(player: Node3D, secs: float) -> void:
		if player.has_method("trigger_web_screen_effect"):
			player.call("trigger_web_screen_effect", secs)
		var old := player.get_node_or_null("WebSnare")
		if old:
			old.queue_free()
		var w := WebSnare.new()
		w.name = "WebSnare"
		player.add_child(w)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.95, 0.95, 1.0, 0.85)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for i in 3:
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.32 - i * 0.04
			tm.outer_radius = 0.36 - i * 0.04
			ring.mesh = tm
			ring.material_override = m
			ring.position.y = 0.15 + i * 0.18
			ring.rotation = Vector3(randf_range(-0.3, 0.3), 0, randf_range(-0.3, 0.3))
			w.add_child(ring)
		var t := w.create_tween()
		t.tween_interval(maxf(secs - 0.3, 0.0))
		t.tween_property(m, "albedo_color:a", 0.0, 0.3)
		t.tween_callback(w.queue_free)
