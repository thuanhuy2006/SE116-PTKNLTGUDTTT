@tool
class_name SwampMudCroc
extends DesertScorpion

## Cá sấu chúa ẩn bùn (bãi bùn Đông) – Lớn. Lúc nước Thấp nằm vùi dưới bùn (chỉ thấy gò bùn sủi bọt, không đánh trúng
## được). Nước ngập mặt bùn (`water` – SwampWaterLevel: mặt nước ≥ chỗ nó nằm + `wet_above`, ví dụ bắn van dâng tạm) và
## Foxy trong `wake_radius` → trồi lên, đuổi cắn; nước rút → lặn lại xuống bùn (máu giữ nguyên). Chết → phát `died`
## (ấn đá giữ bằng `GaugeGear.reveal_on` hiện ra).
## Phục kích (12/2026, chỉ kiểu vùi bùn – `always_up` tắt): gò bùn không trườn theo. Bắn trúng gò `pokes_to_wake` lần
## → nổi giận trồi lên đánh `forced_up_time` s (kể cả lúc nước rút). Búa đập trúng gò → bị hất lên, choáng `flip_time` s.

@export var water: NodePath
@export var wet_above := 0.1
## Nước sâu quá mức này (so với chỗ nằm) thì vẫn nằm im dưới bùn – chỉ nước NÔNG (dâng tạm) mới lôi được lên
@export var wet_max := 1.5
@export var wake_radius := 18.0
## Van dâng tạm bị quật hỏng khi máu xuống 50%
@export var break_valve: NodePath

## Boss thường (map Đầm lầy v8): KHÔNG vùi bùn – luôn nhìn thấy, luôn đánh được (đợt quái đưa ra trận). Ba đòn:
## quật đuôi (Foxy sát người: vòng đỏ quanh thân, `tail_radius`), lao cắn (vệt đỏ `lunge_len` m, cắn xong nằm sõng
## `lunge_exposed` s nhận ×`exposed_mult`), phun bùn (mỗi đòn thứ 3 khi Foxy xa: vòng đỏ ở chỗ Foxy, cục bùn bay vòng
## cung – trúng thì mất máu + chậm). Tắt = kiểu cũ (vùi bùn, chỉ trồi khi nước nông).
@export var always_up := false
@export var tail_radius := 3.4
@export var lunge_len := 6.5
@export var lunge_time := 0.45
@export var lunge_exposed := 0.9
@export var exposed_mult := 1.3
@export var spit_radius := 1.8
@export var spit_damage := 8
@export var spit_slow := 0.5
@export var spit_slow_time := 2.0

var _valve_broken := false
var _croc_move := 0          # 0 quật đuôi · 1 lao cắn · 2 phun bùn
var _n_moves := 0
var _spit_target := Vector3.ZERO
var _spit_ring: MeshInstance3D

var _was_wet := false
@export var pokes_to_wake := 3
@export var forced_up_time := 15.0
var _pokes := 0
var _forced_up_t := 0.0


func _init() -> void:
	super()
	display_name = "Cá sấu chúa"
	model_path = "res://assets/models/enemies/swamp/crocodile/crocodile.glb"
	model_scale = 1.6
	size_class = SizeClass.LARGE
	max_hp = 240.0
	damage = 14
	move_speed = 3.4
	turn_speed = 3.2
	attack_range = 2.8
	windup_time = 0.7
	recover_time = 1.1
	detect_radius = 16.0
	leash_radius = 20.0
	front_armor = 1.0
	sting_reach = 3.2
	emerge_radius = 0.0
	heal_drop_chance = 0.0
	knockback_immune = true


func body_radius() -> float:
	return 0.9


func body_height() -> float:
	return 1.0


func _build_fx() -> void:
	super()
	var m := _mound.material_override as StandardMaterial3D
	m.albedo_color = Color(0.25, 0.22, 0.14)
	_mound.scale = Vector3(2.6, 0.5, 3.4)


func is_wet() -> bool:
	var c := get_node_or_null(water)
	if c == null:
		return false
	var wy := float(c.call("water_y"))
	return wy >= home.y + wet_above and wy < home.y + wet_max


func _ready() -> void:
	super()
	if always_up and not Engine.is_editor_hint():
		_burrowed = false
		_emerging = -1.0
		body_pivot.position.y = 0.0
		_mound.visible = false
		_hurt_area.collision_layer = 16 if active else 0
		attack_range = lunge_len + 0.5
		windup_time = 0.85


func _physics_process(delta: float) -> void:
	if always_up and not Engine.is_editor_hint():
		super(delta)
		return
	if not Engine.is_editor_hint() and active and state != State.DEAD:
		_forced_up_t = maxf(_forced_up_t - delta, 0.0)
		var wet := is_wet() or _forced_up_t > 0.0
		if wet and _burrowed and _emerging < 0.0:
			_player = _find_player()
			if _player and _player_in_range(wake_radius):
				_emerge()
				get_tree().call_group("hud", "flash_message", "Cá sấu chúa trồi khỏi bùn!", 1.8)
		elif not wet and not _burrowed and _emerging < 0.0 and _was_wet:
			_set_state(State.IDLE)
			_set_burrowed(true)
			get_tree().call_group("hud", "flash_message", "Nước rút – cá sấu lặn xuống bùn.", 1.8)
		_was_wet = wet
	super(delta)


func _do_patrol(_delta: float) -> Vector3:
	if always_up:
		return super(_delta)
	return Vector3.ZERO


## Trồi khỏi bùn, không phải cát
func _emerge_sfx() -> void:
	pass


func is_ambush_hidden() -> bool:
	return not always_up and super()


func ambush_marker_radius() -> float:
	return 1.8


func ambush_hit(kind: StringName, _from: Vector3) -> bool:
	match kind:
		&"gun":
			_pokes += 1
			_burst(Color(0.35, 0.3, 0.18), 8)
			if _pokes >= pokes_to_wake:
				_pokes = 0
				_forced_up_t = forced_up_time
				_was_wet = true
				_emerge()
				get_tree().call_group("hud", "flash_message", "Cá sấu chúa nổi giận trồi khỏi bùn!", 1.8)
			return true
		&"hammer":
			_force_out()
			_forced_up_t = forced_up_time
			_was_wet = true
			reveal_stun(flip_time)
			return true
	return false


## Ban đêm không đổi nhịp đòn khi là boss thường (giữ thời gian báo đòn từng đòn)
func _apply_night() -> void:
	if not always_up:
		super()


func damage_multiplier(_hit_dir: Vector3) -> float:
	if always_up and state == State.ATTACK and _croc_move == 1 and _state_time >= lunge_time:
		return exposed_mult
	return 1.0


func _windup_start() -> void:
	if not always_up:
		super()
		return
	_n_moves += 1
	var d := _to_player().length() if _player else 99.0
	if d <= tail_radius:
		_croc_move = 0
		windup_time = 0.8
	elif _n_moves % 3 == 0 and d > 4.0:
		_croc_move = 2
		windup_time = 0.75
	else:
		_croc_move = 1
		windup_time = 0.9
	_ring.visible = _croc_move == 0
	_ring.position = Vector3(0, 0.05, 0)
	_ring_mat.albedo_color.a = 0.85
	if _croc_move == 2:
		if _spit_ring == null:
			_spit_ring = make_ground_ring(spit_radius)
		_spit_ring.scale = Vector3(spit_radius, 0.05, spit_radius)
		_spit_ring.visible = true


func _windup_update(delta: float) -> void:
	if not always_up:
		super(delta)
		return
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	set_tint(Color(1, 0.15, 0.1), 0.45 + 0.4 * sin(_state_time * 30.0))
	var locked := windup_locked()
	if _player and not locked:
		face(_to_player())
	if locked:
		_target_facing = _facing
	match _croc_move:
		0:
			var r := tail_radius * (0.3 + 0.7 * k)
			_ring.scale = Vector3(r, 0.05, r)
		1:
			show_lane(lunge_len, 1.8, k, locked, 0.6)
		2:
			if _player and not locked:
				_spit_target = _player.global_position
			if _spit_ring:
				_spit_ring.global_position = _spit_target + Vector3(0, 0.06, 0)
				var r := spit_radius * (0.5 + 0.5 * k)
				_spit_ring.scale = Vector3(r, 0.05, r)


func _attack_start() -> void:
	super()
	if always_up:
		hide_lane()
		_ring.visible = false
		if _croc_move == 2:
			_launch_spit()
		elif _croc_move == 1:
			ENEMY_SFX.act(self, ENEMY_SFX.BITE, 0.75, 0.0)


func _attack_update(delta: float) -> Vector3:
	if not always_up:
		return super(delta)
	match _croc_move:
		0:
			velocity.x = 0.0
			velocity.z = 0.0
			body_pivot.rotation.y = sin(clampf(_state_time / 0.35, 0.0, 1.0) * PI) * 1.4
			if not _hit and _state_time >= 0.15:
				_hit = true
				try_hit_player(tail_radius)
				shake_camera(0.12)
			if _state_time >= 0.6:
				body_pivot.rotation.y = 0.0
				end_attack()
		1:
			if _state_time < lunge_time:
				var f := forward()
				var sp := lunge_len / lunge_time
				velocity.x = f.x * sp
				velocity.z = f.z * sp
				if not _hit and try_hit_player(1.7):
					_hit = true
			else:
				velocity.x = 0.0
				velocity.z = 0.0
				if _state_time >= lunge_time + lunge_exposed:
					end_attack()
		2:
			velocity.x = 0.0
			velocity.z = 0.0
			if _state_time >= 0.7:
				end_attack()
	return Vector3.ZERO


## Cục bùn bay vòng cung tới chỗ đã khóa; rơi trúng Foxy trong `spit_radius` → mất máu + chậm; để lại vệt bùn 2 s
func _launch_spit() -> void:
	var from := global_position + Vector3(0, 1.0, 0) + forward() * 1.2
	var to := _spit_target
	Sfx.play_3d(&"enemy_spit", from, -1.0, 0.08, 0.82)
	var glob := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	glob.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.28, 0.22, 0.14)
	m.roughness = 0.4
	glob.material_override = m
	glob.top_level = true
	add_child(glob)
	glob.global_position = from
	var ring := _spit_ring
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		if is_instance_valid(glob):
			glob.global_position = from.lerp(to, t) + Vector3(0, sin(t * PI) * 3.0, 0), 0.0, 1.0, 0.7)
	tw.tween_callback(func() -> void:
		if is_instance_valid(ring):
			ring.visible = false
		if is_instance_valid(glob):
			glob.queue_free()
		Sfx.play_3d(&"water_splash", to, -1.5, 0.08, 0.85)
		var p := _find_player()
		if p and p.visible:
			var d := p.global_position - to
			d.y = 0.0
			if d.length() <= spit_radius and absf(p.global_position.y - to.y) < 1.8:
				_player = p
				hurt_player(spit_damage)
				if p.has_method("apply_player_slow"):
					p.call("apply_player_slow", spit_slow, spit_slow_time)
		var splat := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = spit_radius
		cm.bottom_radius = spit_radius
		cm.height = 0.04
		splat.mesh = cm
		var sm2 := StandardMaterial3D.new()
		sm2.albedo_color = Color(0.22, 0.18, 0.12, 0.85)
		sm2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		splat.material_override = sm2
		splat.top_level = true
		add_child(splat)
		splat.global_position = to + Vector3(0, 0.04, 0)
		var t2 := splat.create_tween()
		t2.tween_interval(1.5)
		t2.tween_property(sm2, "albedo_color:a", 0.0, 0.6)
		t2.tween_callback(splat.queue_free))


func take_hit(amount: float, hit_dir: Vector3) -> void:
	super(amount, hit_dir)
	if not _valve_broken and hp > 0.0 and hp <= max_hp * 0.5 and not break_valve.is_empty():
		_valve_broken = true
		var v := get_node_or_null(break_valve)
		if v and v.has_method("break_lever"):
			v.call("break_lever")
			Sfx.play_3d(&"armor_break", global_position, 0.5, 0.05, 0.85)
			shake_camera(0.2)
			get_tree().call_group("hud", "flash_message", "Cá sấu quật đuôi – van giữa bãi vỡ nát!", 2.0)


## Thân to (model × 1,6): vùi sâu hơn bọ cạp để không lộ lưng khỏi mặt bùn
func _set_burrowed(on: bool, instant := false) -> void:
	if always_up and on:
		return
	super(on, instant)
	if on:
		if instant:
			body_pivot.position.y = -2.2
		else:
			Sfx.play_3d(&"water_splash", global_position, -2.0, 0.06, 0.80)
			create_tween().tween_property(body_pivot, "position:y", -2.2, 0.9)
