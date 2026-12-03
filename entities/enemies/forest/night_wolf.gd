@tool
class_name NightWolf
extends ForestEnemy

## Sói đêm (GDD 5.1.3) – Tinh anh, chỉ có ban đêm trong khu ngày đêm (bật / tắt bằng NightSpawner).
## Đi theo cặp, vồ liên tục (`combo` lần), dưới 50% máu thì tru gọi `howl_rabbits` Thỏ nhiễm tới.
## Không bị đẩy lùi, không bị ngắt đòn.
## Báo đòn đọc được: lúc gồng hiện VỆT ĐỎ trên đất chỉ đúng hướng + độ dài cú vồ; `aim_lock_time` giây cuối
## sói ngừng quay theo Foxy (vệt sáng hẳn) → lướt ngang là né. Giữa 2 cú vồ sói khựng `pounce_pause` giây,
## hiện lại vệt, chỉ xoay được tối đa `repounce_max_turn_deg` so với cú trước.

@export var pounce_speed := 11.0
@export var pounce_time := 0.42
## Số cú vồ liên tiếp mỗi lượt
@export var combo := 2
@export var howl_rabbits := 2
## Giây cuối lúc gồng không quay theo Foxy nữa (khóa hướng vồ)
@export var aim_lock_time := 0.2
## Khựng giữa 2 cú vồ (báo đòn cú sau) và góc xoay tối đa so với cú trước
@export var pounce_pause := 0.35
@export var repounce_max_turn_deg := 45.0
## Tầm trúng quanh tâm sói trong lúc vồ (m) – thân sói chạm thân Foxy ở ~1,4 m nên không nhỏ hơn được (vệt đỏ rộng đúng 2 × tầm này)
@export var pounce_hit_reach := 1.45

var _hit := false
var _pausing := false
var _prev_yaw := 0.0
var _lane: Node3D
var _lane_mesh: MeshInstance3D
var _lane_mat: StandardMaterial3D
var _pounces := 0
var _howled := false
var _howling := 0.0
var _tail: MeshInstance3D
var _head: MeshInstance3D


func _init() -> void:
	# 12/2026 (góp ý playtest): to hơn + dấu hiệu bị nhiễm (gân / viền tím, tinh thể trên lưng)
	visual_scale = 1.2
	infection = 1.0
	display_name = "Sói đêm"
	model_path = "res://assets/models/enemies/forest/wolf/wolf.glb"
	model_scale = 1.3
	size_class = SizeClass.ELITE
	max_hp = 200.0
	damage = 20
	move_speed = 5.2
	turn_speed = 8.0
	attack_range = 4.0
	windup_time = 0.5
	recover_time = 1.2
	interruptible = false
	knockback_immune = true
	detect_radius = 10.0
	leash_radius = 16.0
	patrol_radius = 2.0
	heal_drop_chance = 1.0


func body_radius() -> float:
	return 0.5

func body_height() -> float:
	return 1.45


func attack_anim_time() -> float:
	return 0.45


func _build_visual() -> void:
	var fur := Color(0.3, 0.32, 0.42)
	add_part(sphere(0.5), fur, Vector3(0, 0.85, 0), Vector3(0.75, 0.7, 1.55))
	_head = add_part(sphere(0.5), fur.lightened(0.1), Vector3(0, 1.15, 0.85), Vector3(0.6, 0.55, 0.7))
	add_part(box(Vector3(0.28, 0.22, 0.45)), fur.lightened(0.2), Vector3(0, 1.05, 1.2))
	for s in [-1, 1]:
		add_part(cone(0.12, 0.3, 4), fur.darkened(0.2), Vector3(0.18 * s, 1.5, 0.78))
		add_part(sphere(0.06, 6), Color(1.0, 0.7, 0.1), Vector3(0.15 * s, 1.25, 1.12), Vector3.ONE, Vector3.ZERO, null, 2.5)
		for f in [-1, 1]:
			add_part(box(Vector3(0.16, 0.6, 0.18)), fur.darkened(0.3), Vector3(0.28 * s, 0.3, 0.5 * f))
	_tail = add_part(cone(0.16, 0.8, 5), fur.darkened(0.1), Vector3(0, 1.0, -0.9), Vector3.ONE, Vector3(-2.2, 0, 0))
	for i in 3:
		add_crystal(Vector3(0, 1.25, 0.35 - i * 0.35), 0.4, Vector3(-0.4, 0, 0))


## Vệt báo hướng vồ (dài = quãng vồ + tầm trúng, rộng = 2 × tầm trúng)
func _ensure_lane() -> void:
	if _lane != null:
		return
	_lane = Node3D.new()
	_lane.name = "PounceLane"
	add_child(_lane)
	var len := pounce_speed * pounce_time + pounce_hit_reach
	var pm := PlaneMesh.new()
	pm.size = Vector2(pounce_hit_reach * 2.0, len)
	_lane_mesh = MeshInstance3D.new()
	_lane_mesh.mesh = pm
	_lane_mesh.position = Vector3(0, 0.06, len / 2.0)
	_lane_mat = StandardMaterial3D.new()
	_lane_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lane_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lane_mat.albedo_color = Color(1, 0.15, 0.1, 0.3)
	_lane_mesh.material_override = _lane_mat
	_lane_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lane.add_child(_lane_mesh)
	_lane.visible = false


## k: 0..1 độ dài vệt đã hiện; locked: đã khóa hướng (sáng hẳn)
func _show_lane(k: float, locked: bool) -> void:
	_ensure_lane()
	_lane.visible = true
	_lane.global_rotation = Vector3(0, _facing, 0)
	_lane.scale = Vector3(1, 1, maxf(k, 0.05))
	_lane_mat.albedo_color.a = 0.75 if locked else 0.3 + 0.15 * sin(_state_time * 30.0)


func _hide_lane() -> void:
	if _lane:
		_lane.visible = false


func is_aim_locked() -> bool:
	return (state == State.WINDUP and _state_time >= windup_time - aim_lock_time) or (_pausing and _state_time >= pounce_pause - aim_lock_time * 0.6)


func _windup_start() -> void:
	super()
	_ring.visible = false


## Gồng: quay theo Foxy, `aim_lock_time` giây cuối khóa hướng; vệt đỏ dài dần
func _windup_update(_delta: float) -> void:
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	_ring.visible = false
	set_tint(Color(1, 0.15, 0.1), 0.45 + 0.4 * sin(_state_time * 30.0))
	var locked := is_aim_locked()
	if _player and not locked:
		face(_to_player())
	elif locked:
		_target_facing = _facing
	_show_lane(k, locked)


func _set_state(s: State) -> void:
	if s != State.ATTACK and s != State.WINDUP:
		_hide_lane()
		_pausing = false
	super(s)


func set_active(on: bool) -> void:
	super(on)
	if not on:
		_hide_lane()
		_pausing = false


func _attack_start() -> void:
	super()
	_pounces = 0
	_pausing = false
	_pounce()


func _pounce() -> void:
	_hit = false
	_pausing = false
	_state_time = 0.0
	_hide_lane()
	hide_alert()
	set_tint(Color.WHITE, 0.0)
	# Vồ theo hướng đã khóa (không quay ngoắt về Foxy)
	_target_facing = _facing
	_prev_yaw = _facing
	var f := forward()
	velocity = Vector3(f.x * pounce_speed, 5.0, f.z * pounce_speed)
	_pounces += 1
	if anim and anim.has_animation(&"Attack"):
		anim.play(&"Attack")
		anim.seek(0.0, true)


func _attack_update(_delta: float) -> Vector3:
	if _pausing:
		# Khựng báo cú vồ sau: quay về Foxy nhưng không quá repounce_max_turn_deg so với cú trước, rồi khóa hướng
		velocity.x = 0.0
		velocity.z = 0.0
		set_tint(Color(1, 0.15, 0.1), 0.45 + 0.4 * sin(_state_time * 30.0))
		var locked := is_aim_locked()
		if _player and not locked:
			var want := atan2(_to_player().x, _to_player().z)
			var lim := deg_to_rad(repounce_max_turn_deg)
			_target_facing = _prev_yaw + clampf(angle_difference(_prev_yaw, want), -lim, lim)
		elif locked:
			_target_facing = _facing
		_show_lane(1.0, locked)
		show_alert(_state_time, pounce_pause - _state_time)   # báo cú vồ sau
		if _state_time >= pounce_pause:
			_pounce()
		return Vector3.ZERO
	if not _hit and try_hit_player(pounce_hit_reach):
		_hit = true
	if _state_time >= pounce_time and is_on_floor():
		velocity.x *= 0.2
		velocity.z *= 0.2
		if _pounces < combo and _player and _to_player().length() < attack_range * 1.6:
			_pausing = true
			_state_time = 0.0
		else:
			end_attack()
	return Vector3.ZERO


func _on_hit_reaction(_heavy: bool) -> void:
	if not _howled and hp <= max_hp * 0.5:
		_howled = true
		_howl.call_deferred()


## Tru gọi thỏ tới (GDD: tru gọi thỏ)
func _howl() -> void:
	get_tree().call_group("hud", "flash_message", "Sói đêm tru gọi bầy thỏ!", 1.6)
	play_once(&"Howl", 1.2)
	_burst(Color(1.0, 0.7, 0.2), 8)
	var script: Script = load("res://entities/enemies/forest/rabbit.gd")
	for i in howl_rabbits:
		var r: ForestEnemy = script.new()
		r.name = "HowlRabbit%d" % i
		get_parent().add_child(r)
		var a := randf() * TAU
		var p := global_position + Vector3(cos(a), 0.2, sin(a)) * 3.0
		r.global_position = p if _ground_at(p) else global_position + Vector3.UP * 0.2
		r.home = r.global_position
		r.detect_radius = 20.0
		r.spawn_in()


func _ground_at(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN * 2.0, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _animate(delta: float, speed: float) -> void:
	super(delta, speed)
	var t := Time.get_ticks_msec() / 1000.0
	_tail.rotation.y = sin(t * 5.0) * 0.4
	if state == State.WINDUP:
		body_pivot.position.y = -0.15
		body_pivot.rotation.x = 0.15
	elif state == State.ATTACK:
		body_pivot.rotation.x = -0.25 if velocity.y > 0.0 else 0.2
	else:
		body_pivot.rotation.x = lerpf(body_pivot.rotation.x, 0.0, minf(delta * 8.0, 1.0))
