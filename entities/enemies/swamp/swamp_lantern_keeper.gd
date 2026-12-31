@tool
class_name SwampLanternKeeper
extends ForestEnemy

## ĐÈN HỒN (kẻ xâm lấn, 12/2026 – làm lại) – Nhỏ · HỖ TRỢ (Role.SUPPORT). Kẻ trùm mũ gầy gò mang cây đèn mọc từ đầu.
## Không lao vào đánh: đứng sau đồng đội, thả DÂY LINH HỒN
## xanh (shader support_beam, đốm sáng chạy dọc dây) tới tối đa `max_tethers` quái trong `tether_range` m (ưu tiên con
## mất máu nhiều): mỗi dây hồi `tether_heal` máu/s và tăng tốc ×`tether_speed`. Dây đứt khi quái ra quá `tether_break` m.
## Không bị ngắt: dây chỉ đứt khi Đèn Hồn CHẾT (hoặc quái được nối chạy quá xa / Đèn Hồn bị choáng).
## Một mình: mò tới gần, giơ đèn (vòng đỏ `zap_radius`) rồi giật Foxy.

@export var keep_distance := 6.0
@export var zap_radius := 2.4
@export var alone_range := 2.0
@export_group("Dây linh hồn")
@export var max_tethers := 2
@export var tether_range := 7.0
@export var tether_break := 9.5
@export var tether_heal := 6.0
@export var tether_speed := 1.2
@export var retether_cd := 2.0

const HEAL_COLOR := Color(0.45, 1.0, 0.65)

var _pulsed := false
var _tethers: Array = []
var _tether_mesh := {}
var _retether_t := 0.5
var _orbs: Array = []        # [Node3D, ForestEnemy, tuổi]
var _orb_t := 0.0


func _init() -> void:
	display_name = "Đèn Hồn"
	model_path = "res://assets/models/enemies/swamp/lantern_keeper/lantern_keeper.glb"
	size_class = SizeClass.SMALL
	role = Role.SUPPORT
	support_back = 3.5
	support_flee = 4.0
	max_hp = 40.0
	damage = 5
	move_speed = 2.8
	attack_range = 2.0
	windup_time = 1.0
	recover_time = 1.6
	detect_radius = 11.0
	leash_radius = 14.0
	patrol_radius = 2.0
	knockback_strength = 5.5


func body_radius() -> float:
	return 0.36

func body_height() -> float:
	return 1.3


func attack_anim_time() -> float:
	return 0.55


func _build_visual() -> void:
	add_part(cone(0.4, 0.9, 8), Color(0.23, 0.29, 0.42), Vector3(0, 0.45, 0))
	add_part(sphere(0.5), Color(0.14, 0.16, 0.24), Vector3(0, 1.0, 0), Vector3.ONE * 0.42)
	add_part(sphere(0.5), HEAL_COLOR, Vector3(0, 1.35, 0.4), Vector3.ONE * 0.22, Vector3.ZERO, null, 1.5)


## Hỗ trợ không chiếm lượt tấn công của bầy
func _take_token() -> bool:
	_has_token = true
	return true


func _release_token() -> void:
	_has_token = false


## Có đồng đội thì không "đánh" (chỉ nối dây); một mình mới giơ đèn giật Foxy
func _can_start_attack() -> bool:
	return allies_near(12.0).is_empty()


func _physics_process(delta: float) -> void:
	if not Engine.is_editor_hint() and active and state != State.DEAD:
		_retether_t -= delta
		_update_tethers(delta)
	super(delta)


func _update_tethers(delta: float) -> void:
	var lamp := global_position + Vector3.UP * (scaled_height() * 1.05)
	# bỏ dây hỏng / quá xa / đèn tắt
	for e in _tethers.duplicate():
		if not is_instance_valid(e):   # đã bị giải phóng: ép kiểu là lỗi
			_cut(e, false)
			continue
		var fe := e as ForestEnemy
		if fe.is_dead() or not fe.active \
				or fe.global_position.distance_to(global_position) > tether_break or state == State.STUN:
			_cut(fe, false)
			continue
		fe.heal(tether_heal * delta, self)
		fe.apply_buff(0.3, tether_speed)
		update_tether(_tether_mesh[fe], lamp, fe.global_position + Vector3.UP * fe.scaled_height() * 0.6,
				0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.005))
	_update_orbs(delta, lamp)
	# nối dây mới
	if _retether_t <= 0.0 and _tethers.size() < max_tethers and state != State.STUN:
		var best: ForestEnemy = null
		var best_k := 9.0
		for e in allies_near(tether_range):
			var fe := e as ForestEnemy
			if _tethers.has(fe):
				continue
			var k := fe.hp / maxf(fe.max_hp, 1.0)
			if k < best_k:
				best_k = k
				best = fe
		if best:
			_tethers.append(best)
			_tether_mesh[best] = make_tether(Color(HEAL_COLOR.r, HEAL_COLOR.g, HEAL_COLOR.b, 0.8), 0.05)
			_retether_t = 0.6
			ENEMY_SFX.act(self, ENEMY_SFX.GHOST, 1.5, -6.0)
			SUPPORT_FX.ground_pulse(get_parent(), best.global_position, 1.6, HEAL_COLOR, 0.4)


## Đốm sáng xanh chạy dọc từng dây từ đèn sang đồng đội (mỗi 0,45 s một đốm, bay 0,5 s, chạm đích bùng "+")
func _update_orbs(delta: float, lamp: Vector3) -> void:
	_orb_t -= delta
	if _orb_t <= 0.0 and not _tethers.is_empty():
		_orb_t = 0.45
		for e in _tethers:
			var o := SUPPORT_FX.glow_orb(HEAL_COLOR, 0.09, false)
			o.top_level = true
			add_child(o)
			o.global_position = lamp
			_orbs.append([o, e, 0.0])
	for item in _orbs.duplicate():
		var o: Node3D = item[0]
		var e = item[1]
		item[2] = float(item[2]) + delta
		var k := clampf(float(item[2]) / 0.5, 0.0, 1.0)
		if not is_instance_valid(o) or not is_instance_valid(e) or not _tethers.has(e):
			if is_instance_valid(o):
				o.queue_free()
			_orbs.erase(item)
			continue
		var fe := e as ForestEnemy
		var to := fe.global_position + Vector3.UP * fe.scaled_height() * 0.6
		o.global_position = lamp.lerp(to, k)
		if k >= 1.0:
			SUPPORT_FX.burst(get_parent(), to, HEAL_COLOR, 5, 1.6, 0.2, &"plus")
			o.queue_free()
			_orbs.erase(item)


func _cut(fe, by_player: bool) -> void:
	_tethers.erase(fe)
	if _tether_mesh.has(fe):
		var mi: Node = _tether_mesh[fe]
		if is_instance_valid(mi):
			mi.queue_free()
		_tether_mesh.erase(fe)
	if by_player and is_instance_valid(fe):
		var mid := (global_position + (fe as Node3D).global_position) * 0.5 + Vector3.UP * 1.0
		SUPPORT_FX.burst(get_parent(), mid, HEAL_COLOR, 16, 3.5, 0.2)


func _cut_all() -> void:
	for e in _tethers.duplicate():
		_cut(e, false)


func _die(hit_dir: Vector3) -> void:
	_cut_all()
	for item in _orbs:
		if is_instance_valid(item[0]):
			(item[0] as Node).queue_free()
	_orbs.clear()
	super(hit_dir)


func zap_reach() -> float:
	return zap_radius + maxf(total_scale() - 1.0, 0.0) * body_radius()


func _windup_update(delta: float) -> void:
	super(delta)
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	var r := zap_reach() * (0.4 + 0.6 * k)
	_ring.scale = Vector3(r, 0.05, r)


func _attack_start() -> void:
	super()
	_pulsed = false


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if not _pulsed and _state_time >= 0.12:
		_pulsed = true
		_burst(HEAL_COLOR, 12)
		flash(HEAL_COLOR, 0.25)
		ENEMY_SFX.act(self, ENEMY_SFX.ZAP, 1.0, -2.0)
		try_hit_player(zap_radius)
	if _state_time >= 0.55:
		end_attack()
	return Vector3.ZERO
