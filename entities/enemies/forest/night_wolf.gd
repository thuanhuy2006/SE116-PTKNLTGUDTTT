@tool
class_name NightWolf
extends ForestEnemy

## Sói đêm (GDD 5.1.3) – Tinh anh, chỉ có ban đêm trong khu ngày đêm (bật / tắt bằng NightSpawner).
## Đi theo cặp, vồ liên tục (`combo` lần).
## VỜN QUANH – ĐÁNH RỒI LÙI (12/2026 bản 3): không đi thẳng vào Foxy – chạy vòng quanh Foxy ở `orbit_radius` m (mỗi
## con một chiều, hai con hai phía) trong `stalk_min`–`stalk_max` s, rồi gồng và VỒ 1 cú từ vòng ngoài vào (vệt đỏ),
## vồ xong NHẢY LÙI về vòng ngoài. Cả bầy mỗi lúc chỉ 1 con vồ (con kia tiếp tục vờn).
## TRU GỌI THỎ (12/2026, kỹ năng định kỳ): đứng tru `howl_time` s (vòng cam quanh thân) gọi `howl_rabbits` Thỏ nhiễm,
## hồi `howl_cooldown` s, tối đa `max_rabbits` thỏ của nó còn sống. Đã nổi điên thì thôi tru.
## Không bị đẩy lùi, không bị ngắt đòn.
## Báo đòn đọc được: lúc gồng hiện VỆT ĐỎ trên đất chỉ đúng hướng + độ dài cú vồ; `aim_lock_time` giây cuối
## sói ngừng quay theo Foxy (vệt sáng hẳn) → lướt ngang là né. Giữa 2 cú vồ sói khựng `pounce_pause` giây,
## hiện lại vệt, chỉ xoay được tối đa `repounce_max_turn_deg` so với cú trước.
## NỔI ĐIÊN (12/2026): sói cùng bầy (trong `pack_radius` m) bị hạ → con còn lại tru, mắt đỏ, biểu tượng "!" trên thanh
## máu: vồ `enraged_combo` cú liền, chạy / gồng nhanh hơn, nhưng mỗi cú chỉ ×`enraged_damage_mult` sát thương (cả chuỗi
## ≈ chuỗi 2 cú thường) và vồ xong THỞ DỐC thêm `enraged_tired` s (nhận ×`tired_mult`) – cân cho lúc Foxy mới có Kiếm.
## Đã nổi điên thì không tru gọi thỏ nữa.

@export var pounce_speed := 11.0
@export var pounce_time := 0.5
## Số cú vồ liên tiếp mỗi lượt
@export var combo := 1
@export var howl_rabbits := 2
@export var howl_cooldown := 14.0
@export var howl_first := 5.0
@export var howl_time := 1.2
@export var max_rabbits := 3
## Bán kính vòng vờn quanh Foxy (m) và tốc độ chạy vòng (× move_speed)
@export var orbit_radius := 6.5
@export var orbit_speed := 0.65
## Thời gian vờn giữa 2 lượt vồ (s)
@export var stalk_min := 2.2
@export var stalk_max := 3.6
## Nhảy lùi sau cú vồ (m/s)
@export var retreat_speed := 9.0
## Giây cuối lúc gồng không quay theo Foxy nữa (khóa hướng vồ)
@export var aim_lock_time := 0.2
## Khựng giữa 2 cú vồ (báo đòn cú sau) và góc xoay tối đa so với cú trước
@export var pounce_pause := 0.35
@export var repounce_max_turn_deg := 45.0
## Tầm trúng quanh tâm sói trong lúc vồ (m) – thân sói chạm thân Foxy ở ~1,4 m nên không nhỏ hơn được (vệt đỏ rộng đúng 2 × tầm này)
@export var pounce_hit_reach := 1.45
@export_group("Nổi điên")
@export var pack_radius := 20.0
@export var enraged_combo := 3
@export_range(0.1, 1.0) var enraged_damage_mult := 0.7
@export var enraged_speed_mult := 1.15
@export var enraged_windup_mult := 0.85
@export var enraged_tired := 0.7
@export var tired_mult := 1.3
@export_group("")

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
var _enraged := false
var _howl_cd := 5.0
var _rabbits: Array = []
var _orbit_dir := 1.0
var _orbit_flip := 0.0
var _stalk_t := 1.2
var _cur_pounce_speed := 11.0
var _lane_len_k := 1.0
## Bán kính vờn hiện tại: chỗ hẹp (bị vực / vách chặn) thì thu nhỏ dần, rộng thì nở lại `orbit_radius`
var _orbit_cur := 6.5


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
	attack_range = 6.2
	windup_time = 0.5
	recover_time = 1.2
	interruptible = false
	knockback_immune = true
	detect_radius = 10.0
	leash_radius = 16.0
	patrol_radius = 2.0
	heal_drop_chance = 1.0


func _ready() -> void:
	super()
	add_to_group("night_wolf")
	_howl_cd = howl_first
	_orbit_dir = 1.0 if get_instance_id() % 2 == 0 else -1.0
	_orbit_flip = randf_range(3.0, 6.0)


func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint() and active and state != State.DEAD:
		_howl_cd = maxf(_howl_cd - delta, 0.0)
		if _howling > 0.0:
			_howling -= delta
			if _howling <= 0.0 and _ring:
				_ring.visible = false
				_ring_mat.albedo_color = Color(1, 0.15, 0.1, 0.85)
	super(delta)


## Tinh anh: không chờ lượt tấn công (giống Bọ sừng)
func _take_token() -> bool:
	_has_token = true
	return true


func _release_token() -> void:
	_has_token = false


## VỜN QUANH Foxy: giữ vòng `orbit_radius`, chạy vòng (tránh đứng trùng chỗ con sói kia), tới lượt thì vồ / tru
func _do_chase(delta: float) -> Vector3:
	if _player == null:
		_set_state(State.RETURN)
		return Vector3.ZERO
	var from_home := _player.global_position - home
	from_home.y = 0.0
	if from_home.length() > leash_radius:
		_away_time += delta
		if _away_time > leash_time:
			_away_time = 0.0
			_set_state(State.RETURN)
			return Vector3.ZERO
	else:
		_away_time = 0.0
	var to := _to_player()
	var dist := to.length()
	face(to)
	if _howling > 0.0:
		return Vector3.ZERO
	if not _enraged and _howl_cd <= 0.0 and _alive_rabbits() < max_rabbits:
		_start_howl()
		return Vector3.ZERO
	# tầm vồ tính từ vòng vờn (scene có thể đặt attack_range nhỏ hơn – vẫn vồ được từ vòng ngoài)
	var pounce_from := maxf(attack_range, _orbit_cur + 0.8)
	_stalk_t -= delta
	if _stalk_t <= 0.0 and dist <= pounce_from and dist >= 2.0 and not attack_on_cooldown() and _can_start_attack() \
			and not _packmate_attacking():
		_take_token()
		_set_state(State.WINDUP)
		_windup_start()
		return Vector3.ZERO
	_orbit_flip -= delta
	if _orbit_flip <= 0.0:
		_orbit_flip = randf_range(3.0, 6.0)
		_orbit_dir = -_orbit_dir
	var dir := to.normalized()
	var tang := dir.cross(Vector3.UP) * _orbit_dir
	# lệch khỏi con sói kia (hai con đứng hai phía Foxy)
	for w in get_tree().get_nodes_in_group("night_wolf"):
		if w != self and w is NightWolf and (w as NightWolf).state != State.DEAD:
			var dw := global_position - (w as Node3D).global_position
			dw.y = 0.0
			if dw.length() < orbit_radius:
				tang += dw.normalized() * 0.6
	_orbit_cur = minf(_orbit_cur + delta * 0.6, orbit_radius)
	var radial := clampf((dist - _orbit_cur) * 0.8, -1.0, 1.0)
	var v := (tang.normalized() * orbit_speed + dir * radial) * move_speed
	if not _ground_ahead(v.normalized()):
		# chỗ hẹp: thu vòng vờn lại gần Foxy, đổi chiều
		_orbit_cur = maxf(_orbit_cur - 1.0, 3.5)
		_orbit_dir = -_orbit_dir
		return dir * move_speed * 0.5 if _ground_ahead(dir) else Vector3.ZERO
	return v + _separation() * move_speed * 0.4


## Con sói cùng bầy đang gồng / vồ → chờ (mỗi lúc chỉ 1 con vồ)
func _packmate_attacking() -> bool:
	for w in get_tree().get_nodes_in_group("night_wolf"):
		if w != self and w is NightWolf:
			var nw := w as NightWolf
			if nw.active and nw.state in [State.WINDUP, State.ATTACK] and nw.global_position.distance_to(global_position) < pack_radius:
				return true
	return false


func _alive_rabbits() -> int:
	var n := 0
	for r in _rabbits:
		if is_instance_valid(r) and int(r.get("state")) != State.DEAD:
			n += 1
	return n


func _start_howl() -> void:
	_howl_cd = howl_cooldown
	_howling = howl_time
	velocity = Vector3.ZERO
	if _ring:
		_ring.visible = true
		_ring.scale = Vector3(2.0, 0.05, 2.0)
		_ring_mat.albedo_color = Color(1.0, 0.6, 0.15, 0.8)
	Sfx.play_3d(ENEMY_SFX.HOWL, global_position, 0.0, 0.04)
	_howl()


func _die(hit_dir: Vector3) -> void:
	super(hit_dir)
	for w in get_tree().get_nodes_in_group("night_wolf"):
		if w == self or not is_instance_valid(w) or not (w is NightWolf):
			continue
		var nw := w as NightWolf
		if nw.state == State.DEAD or not nw.active:
			continue
		if nw.global_position.distance_to(global_position) <= pack_radius:
			nw.enrage.call_deferred()


## Con cùng bầy bị hạ → nổi điên (chỉ một lần)
func enrage() -> void:
	if _enraged or state == State.DEAD:
		return
	_enraged = true
	_howled = true
	combo = enraged_combo
	damage = maxi(roundi(damage * enraged_damage_mult), 1)
	move_speed *= enraged_speed_mult
	windup_time *= enraged_windup_mult
	recover_time += enraged_tired
	float_text("NỔI ĐIÊN!", Color(1.0, 0.25, 0.15), global_position + Vector3.UP * (scaled_height() + 0.6))
	flash(Color(1.0, 0.2, 0.1), 0.35)
	if state in [State.IDLE, State.PATROL, State.CHASE, State.RETURN]:
		play_once(&"Howl", 0.9)
	_burst(Color(1.0, 0.25, 0.15), 10)
	_update_bar()


func is_enraged() -> bool:
	return _enraged


func status_enraged() -> bool:
	return _enraged


## Vồ xong thở dốc: dễ bị đánh hơn
func damage_multiplier(hit_dir: Vector3) -> float:
	var m := super(hit_dir)
	if _enraged and state == State.RECOVER:
		m *= tired_mult
	return m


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
	_lane.visible = shows_warn_lane()
	_lane.global_rotation = Vector3(0, _facing, 0)
	# độ dài vệt = quãng vồ thật (vồ co giãn theo khoảng cách tới Foxy)
	var base_len := pounce_speed * pounce_time + pounce_hit_reach
	var want := base_len
	if _player and not is_aim_locked():
		var d := _to_player().length()
		want = clampf(d - 0.5, pounce_speed * 0.6 * pounce_time, pounce_speed * 1.25 * pounce_time) + pounce_hit_reach
		_lane_len_k = want / base_len
	_lane.scale = Vector3(1, 1, maxf(k, 0.05) * _lane_len_k)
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
	if state == State.ATTACK and s == State.RECOVER and not Engine.is_editor_hint():
		_retreat()
	if s == State.CHASE and state != State.CHASE:
		_stalk_t = randf_range(stalk_min, stalk_max) * (0.6 if _enraged else 1.0)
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
	# vồ vừa tới chỗ Foxy lúc khóa hướng (từ vòng vờn xa / gần đều tới nơi), tối đa ×1,25 tốc vồ
	var sp := pounce_speed
	if _player:
		var d := _to_player().length()
		sp = clampf((d - 0.5) / pounce_time, pounce_speed * 0.6, pounce_speed * 1.25)
	_cur_pounce_speed = sp
	velocity = Vector3(f.x * sp, 5.0, f.z * sp)
	_pounces += 1
	ENEMY_SFX.act(self, ENEMY_SFX.SWIPE, 0.85, -1.0)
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


## Vồ xong nhảy lùi ra xa Foxy (về vòng vờn)
func _retreat() -> void:
	var p := _player if _player else _find_player()
	if p == null:
		return
	var away := global_position - p.global_position
	away.y = 0.0
	if away.length() < 0.05:
		away = -forward()
	away = away.normalized()
	if not _ground_ahead(away):
		away = away.rotated(Vector3.UP, PI * 0.5 * _orbit_dir)
		if not _ground_ahead(away):
			return
	_knock_push(away * retreat_speed, 14.0)
	_slam_t = 0.0
	if is_on_floor():
		velocity.y = 4.5


## Tru gọi thỏ tới (GDD: tru gọi thỏ)
func _howl() -> void:
	float_text("TRU GỌI BẦY!", Color(1.0, 0.7, 0.2), global_position + Vector3.UP * (scaled_height() + 0.6))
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
		r.drops_material = false
		r.spawn_in()
		_rabbits.append(r)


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
