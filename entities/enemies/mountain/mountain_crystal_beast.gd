@tool
class_name MountainCrystalBeast
extends ForestEnemy

## Thú pha lê (map Núi, 12/2026 – chưa có trong GDD) – Vừa · TẦM XA, ĐỨNG YÊN (model không có clip Move: cắm chân
## một chỗ như tháp canh, không bị đẩy). Luân phiên 2 đòn:
## - GAI PHA LÊ: vệt đỏ thẳng về phía Foxy (`spike_len` m, khóa hướng giây cuối) → gai pha lê đâm lên lần lượt dọc vệt
##   (mỗi `spike_step` s một gai) – đứng trên vệt lúc gai trồi là trúng.
## - TINH THỂ BẮN: bắn mảnh tinh thể bay thẳng (CrystalShard – Quạt phản lại được).
## - LĂNG KÍNH: đạn Súng bắn TỪ PHÍA TRƯỚC bị bẻ lệch (chỉ còn `prism_mult` sát thương, chữ "LỆCH ĐẠN!") – vòng ra
##   sau bắn tinh thể trên lưng (điểm yếu ×2), hoặc áp sát đánh cận chiến.

@export var spike_len := 9.0
@export var spike_step := 0.07
@export var spike_radius := 0.8
@export var shard_speed := 13.0
@export_range(0.0, 1.0) var prism_mult := 0.2
@export var prism_half_angle := 70.0

const CRYSTAL := Color(0.55, 0.85, 1.0)

var _move_kind := 0      # 0 gai · 1 bắn
var _n_attacks := 0
var _done := false
var _spike_i := 0
var _spike_t := 0.0
var _spike_from := Vector3.ZERO
var _spike_dir := Vector3.FORWARD
var _prism_cd := 0.0


func _init() -> void:
	display_name = "Thú pha lê"
	model_path = "res://assets/models/enemies/mountain/crystal_beast/crystal_beast.glb"
	size_class = SizeClass.MEDIUM
	max_hp = 110.0
	damage = 12
	move_speed = 0.0
	turn_speed = 3.5
	attack_range = 10.0
	windup_time = 0.9
	recover_time = 1.2
	detect_radius = 11.0
	patrol_radius = 0.0
	interruptible = false
	knockback_immune = true
	weak_point_radius = 0.45
	weak_point_offset = Vector3(0.0, 1.15, -0.55)
	weak_point_color = Color(0.5, 0.85, 1.0)


func body_radius() -> float:
	return 0.6

func body_height() -> float:
	return 1.1


func attack_anim_time() -> float:
	return 0.5


## Đồng đội tuyến sau (hộ vệ đứng chắn trước)
func is_backline() -> bool:
	return true


func _build_visual() -> void:
	add_part(sphere(0.5), Color(0.35, 0.4, 0.55), Vector3(0, 0.5, 0), Vector3(1.0, 0.8, 1.1))
	for i in 4:
		add_crystal(Vector3(randf_range(-0.3, 0.3), 0.9, randf_range(-0.4, 0.2)), 0.3)


func _physics_process(delta: float) -> void:
	_prism_cd = maxf(_prism_cd - delta, 0.0)
	super(delta)
	if active and state == State.ATTACK and _move_kind == 0 and _done:
		_spike_update(delta)


## Đứng yên: chỉ quay theo Foxy và ra đòn khi trong tầm
func _do_chase(delta: float) -> Vector3:
	if _player == null:
		_set_state(State.RETURN)
		return Vector3.ZERO
	var to := _to_player()
	face(to)
	if to.length() <= attack_range and not attack_on_cooldown() and _can_start_attack() and _take_token():
		_set_state(State.WINDUP)
		_windup_start()
	return Vector3.ZERO


func _do_return(_delta: float) -> Vector3:
	if _player_in_range(detect_radius) and _player_reachable():
		_set_state(State.CHASE)
	else:
		_set_state(State.IDLE)
	return Vector3.ZERO


func _windup_start() -> void:
	super()
	_n_attacks += 1
	_move_kind = 0 if _n_attacks % 2 == 1 else 1
	_ring.visible = false


func _windup_update(delta: float) -> void:
	super(delta)
	_ring.visible = false
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	set_tint(CRYSTAL, 0.3 + 0.3 * sin(_state_time * 25.0))
	if _move_kind == 0:
		show_lane(spike_len, spike_radius * 2.0, k, windup_locked(), 0.6)


func _attack_start() -> void:
	super()
	_done = false
	hide_lane()


func _attack_update(_delta: float) -> Vector3:
	velocity = Vector3(0.0, velocity.y, 0.0)
	if not _done and _state_time >= 0.1:
		_done = true
		if _move_kind == 0:
			_spike_i = 0
			_spike_t = 0.0
			_spike_from = global_position + forward() * 0.6
			_spike_dir = forward()
			Sfx.play_3d(&"armor_break", global_position, -3.0, 0.06, 1.4)
		else:
			_shoot()
	var dur := 0.1 + spike_step * (spike_len / 0.9) + 0.2 if _move_kind == 0 else 0.45
	if _state_time >= dur:
		end_attack()
	return Vector3.ZERO


## Gai trồi lần lượt dọc vệt, cách nhau 0,9 m
func _spike_update(delta: float) -> void:
	_spike_t += delta
	var n := int(spike_len / 0.9)
	while _spike_i < n and _spike_t >= float(_spike_i) * spike_step:
		var p := _spike_from + _spike_dir * (0.9 * float(_spike_i) + 0.45)
		CrystalSpike.spawn(get_parent(), p, CRYSTAL)
		if _player:
			var d := _player.global_position - p
			if absf(d.y) < 1.4 and Vector2(d.x, d.z).length() <= spike_radius:
				hurt_player(damage)
				_spike_i = n
				return
		_spike_i += 1


func _shoot() -> void:
	if _player == null:
		return
	var from := global_position + Vector3.UP * 0.9 + forward() * 0.6
	var to := _player.global_position + Vector3.UP * 0.6
	var s := CrystalShard.new()
	s.name = "CrystalShard"
	s.owner_enemy = self
	s.damage = damage
	s.velocity = (to - from).normalized() * shard_speed
	s.max_dist = attack_range + 3.0
	var parent: Node = get_tree().current_scene if get_tree().current_scene else get_parent()
	parent.add_child(s)
	s.global_position = from
	Sfx.play_3d(&"enemy_spit", global_position, -2.0, 0.08, 1.4)


## Lăng kính: đạn Súng từ phía trước bị bẻ lệch
func damage_multiplier(hit_dir: Vector3) -> float:
	if _hit_weapon() != &"Gun":
		return 1.0
	var d := -hit_dir
	d.y = 0.0
	if d.length_squared() < 0.0001:
		return 1.0
	if rad_to_deg(forward().angle_to(d.normalized())) <= prism_half_angle:
		if _prism_cd <= 0.0:
			_prism_cd = 1.2
			float_text("LỆCH ĐẠN!", CRYSTAL, global_position + Vector3.UP * 1.6)
		return prism_mult
	return 1.0


func _purify_model(_hit_dir: Vector3) -> void:
	DesertSandstoneGolem.dissolve(self, 1.0)


## Gai pha lê trồi lên rồi tan
class CrystalSpike:
	extends MeshInstance3D

	static func spawn(parent: Node, at: Vector3, col: Color) -> void:
		if parent == null:
			return
		var s := CrystalSpike.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.35
		cm.height = 1.3
		cm.radial_segments = 5
		s.mesh = cm
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.6
		m.metallic = 0.3
		m.roughness = 0.2
		s.material_override = m
		parent.add_child(s)
		s.global_position = at + Vector3.DOWN * 0.7
		s.rotation = Vector3(randf_range(-0.25, 0.25), randf() * TAU, randf_range(-0.25, 0.25))
		var tw := s.create_tween()
		tw.tween_property(s, "global_position:y", at.y + 0.55, 0.09).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.5)
		tw.tween_property(s, "scale", Vector3(1, 0.05, 1), 0.25)
		tw.tween_callback(s.queue_free)


## Mảnh tinh thể bay thẳng – dùng chung đường bay / va chạm / Quạt phản của SandOrb (Thằn lằn)
class CrystalShard:
	extends DesertSandLizard.SandOrb

	func _ready() -> void:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.14
		cm.height = 0.6
		cm.radial_segments = 4
		mi.mesh = cm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.6, 0.9, 1.0)
		mi.material_override = m
		mi.rotation.x = PI / 2.0
		var holder := Node3D.new()
		add_child(holder)
		if velocity.length_squared() > 0.001:
			var dir := velocity.normalized()
			holder.basis = Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT)
		holder.add_child(mi)
		_spin = Node3D.new()
		add_child(_spin)
