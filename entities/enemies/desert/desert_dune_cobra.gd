@tool
class_name DesertDuneCobra
extends ForestEnemy

## Hổ mang cồn cát (bổ sung 11/2026, chưa có trong GDD) – Tinh anh (ban ngày, canh khu riêng).
## Không bị đẩy lùi, không bị ngắt đòn. Luân phiên 3 đòn:
## - PHUN (đòn chính, 12/2026: 2 lần phun mới 1 lần độn thổ): bành mang, phun `spit_count` cục nọc vòng cung tỏa hình
##   quạt về phía Foxy → vũng độc. Cục nọc rơi TRÚNG Foxy: mất máu + TRÚNG ĐỘC `poison_secs` s (mất `poison_tick`
##   máu mỗi giây, màn hình viền tím – Foxy3D.apply_poison). Quạt phản nọc về rắn.
## - ĐỘN THỔ: chui xuống cát (không đánh trúng), gò cát trườn theo Foxy tối đa `burrow_chase_time` giây,
##   rồi dừng – vòng đỏ khóa dưới chân Foxy `burrow_lock_time` giây – phóng lên gây `erupt_damage` trong
##   `erupt_radius` m. Lúc trồi lên đứng sõng `erupt_exposed` giây → cơ hội dồn đòn.
## - QUẬT ĐUÔI: Foxy đứng sát (< `sweep_radius`) thì cả thân XOAY 1 VÒNG quét đuôi hết vòng đỏ (12/2026: chỉ trúng khi
##   đuôi quét qua chỗ Foxy) – lướt ra ngoài vòng.
## LỘT DA (12/2026, thay cho gọi Rắn cát): dưới 50% máu lột xác – để lại BỘ DA y hệt đứng bành mang tại chỗ (mồi nhử:
## không đánh, không rơi gì; trúng đòn bất kỳ là tan biến; tự vỡ sau `skin_life` s), còn con
## thật độn thổ ngay (gò cát trườn theo Foxy – dấu hiệu duy nhất để biết con thật). `summon_vipers` > 0 thì vẫn gọi rắn
## cùng lúc (mặc định 0).
## Phục kích (12/2026) – lúc đang độn thổ (gò cát trườn / khóa vòng đỏ):
## - Búa đập đất / sóng chấn trúng gò → bị ÉP TRỒI, choáng `forced_stun` s (×1,5, Kiếm ×2).
## - Gò cát đâm vào TƯỜNG ĐÁ của Búa (DragonRockWall, group "dragon_rock") → đâm đầu, trồi lên choáng `wall_stun` s.
## - Súng bắn trúng gò → trồi lên sớm ngay tại chỗ (vẫn quật vòng trồi, nhưng thường là xa Foxy), không choáng.
## - Quạt thổi trúng gò (12/2026 – lần đầu ở Sa mạc chưa có Búa / Súng) → bị thổi lộ, trồi lên choáng `fan_stun` s.

const VIPER_SCRIPT := "res://entities/enemies/desert/desert_sand_viper.gd"

enum Move { SPIT, BURROW, SWEEP }

@export var spit_count := 3
@export var spit_spread_deg := 22.0
@export var burrow_speed := 6.0
@export var burrow_chase_time := 2.2
@export var burrow_lock_time := 0.65
@export var erupt_radius := 1.9
@export var erupt_damage := 20
@export var erupt_exposed := 0.9
## Tầm quật đuôi (m) – khớp đuôi model (đo clip Sweep: xương đuôi xa nhất ~1,95 m ở cỡ trong game); vòng đỏ = tầm này
@export var sweep_radius := 2.2
@export var summon_vipers := 0
@export var poison_secs := 4.0
@export var poison_tick := 3
## Số lần phun liên tiếp trước 1 lần độn thổ
@export var spits_per_burrow := 2
@export var fan_stun := 1.2
@export var skin_hp := 40.0
@export var skin_life := 12.0
## Là bộ da lột (mồi nhử) – do con thật tạo ra, không đặt tay
var is_skin := false
## Bộ da vừa để lại (con thật bị hạ → da tan theo)
var _skin: DesertDuneCobra
@export var forced_stun := 2.0
@export var wall_stun := 2.6

var _cur_move: Move = Move.SPIT
var _next_ranged: Move = Move.SPIT
var _phase := 0
var _phase_t := 0.0
var _done := false
var _target := Vector3.ZERO
var _burrowing := false
var _mound: MeshInstance3D
var _summoned := false
var _spit_streak := 0
const SWEEP_START := 0.1
const SWEEP_SPIN := 0.45
## Vòng đỏ báo chỗ từng cục nọc sẽ rơi (đòn PHUN), tạo lần đầu dùng
var _spit_rings: Array[MeshInstance3D] = []


func _init() -> void:
	display_name = "Hổ mang cồn cát"
	model_path = "res://assets/models/enemies/desert/dune_cobra/dune_cobra.glb"
	model_scale = 1.15   # model đã to gấp 1,55 lần rắn thường → trong game ~1,6 lần
	size_class = SizeClass.ELITE
	max_hp = 280.0
	damage = 15
	move_speed = 3.0
	turn_speed = 5.0
	attack_range = 9.0
	windup_time = 0.8
	recover_time = 1.2
	interruptible = false
	knockback_immune = true
	detect_radius = 10.0
	leash_radius = 16.0
	patrol_radius = 1.5
	heal_drop_chance = 1.0
	add_to_group("ambush")


func _ready() -> void:
	super()
	if is_skin and not Engine.is_editor_hint():
		max_hp = skin_hp
		hp = skin_hp
		drops_material = false
		material_drop = 0
		heal_drop_chance = 0.0
		weapon_reactions = false
		remove_from_group("ambush")
		_update_bar()


func _physics_process(delta: float) -> void:
	if is_skin and not Engine.is_editor_hint() and state != State.DEAD:
		skin_life -= delta
		if skin_life <= 0.0:
			_crumble()
			return
	super(delta)


## Bộ da: không đi, không đánh – chỉ quay mặt bành mang về phía Foxy
func _can_start_attack() -> bool:
	return not is_skin and super()


func _do_chase(delta: float) -> Vector3:
	if is_skin:
		if _player:
			face(_to_player())
		return Vector3.ZERO
	return super(delta)


func _do_patrol(delta: float) -> Vector3:
	if is_skin:
		return Vector3.ZERO
	return super(delta)


func _do_return(delta: float) -> Vector3:
	if is_skin:
		return Vector3.ZERO
	return super(delta)


func anim_for_state(speed: float) -> StringName:
	if is_skin:
		return &"Alert" if anim and anim.has_animation(&"Alert") else &"Idle"
	return _anim_for_state_real(speed)


## Bộ da: trúng đòn bất kỳ → tan biến ngay (12/2026 – chỉ là vỏ rỗng, không nổ độc)
func take_hit(amount: float, hit_dir: Vector3) -> void:
	if is_skin:
		if state == State.DEAD or not active:
			return
		float_text("XÁC RẮN!", Color(0.85, 0.75, 0.55), global_position + Vector3.UP * 1.8)
		ForestEnemy.SUPPORT_FX.burst(get_parent(), global_position + Vector3.UP * 0.8, Color(0.85, 0.75, 0.55), 16, 3.0, 0.2)
		_crumble()
		return
	super(amount, hit_dir)


## Hết giờ: da khô vỡ vụn, không nổ độc
func _crumble() -> void:
	if state == State.DEAD:
		return
	_release_token()
	_burst(Color(0.75, 0.65, 0.5), 12)
	ENEMY_SFX.act(self, ENEMY_SFX.MIST, 0.9, -3.0)
	collision_layer = 0
	_hurt_area.collision_layer = 0
	remove_from_group("enemy")
	_set_state(State.DEAD)
	_bar.visible = false
	# đợt quái / đấu trường đếm cả bộ da (con của node đợt) – không báo `died` thì hạ con thật trước khi da tan là đợt
	# kẹt mãi ở "còn 1 quái", rương thưởng không mở khóa
	died.emit(self)
	DesertSandstoneGolem.dissolve(self, 0.8)


## Hạ con thật → bộ da còn đứng đó tan theo
func _die(hit_dir: Vector3) -> void:
	if is_instance_valid(_skin):
		_skin._crumble()
	_skin = null
	super(hit_dir)


func body_radius() -> float:
	return 0.6

func body_height() -> float:
	return 1.4


func _build_visual() -> void:
	var skin := Color(0.37, 0.3, 0.25)
	add_part(sphere(0.5), skin, Vector3(0, 0.25, 0.15), Vector3(1.3, 0.5, 1.3))
	add_part(sphere(0.5), skin, Vector3(0, 0.8, -0.15), Vector3(0.35, 1.0, 0.35))
	add_part(sphere(0.5), Color(0.72, 0.63, 0.48), Vector3(0, 1.0, -0.12), Vector3(1.2, 0.9, 0.15))
	add_part(sphere(0.5), skin.lightened(0.1), Vector3(0, 1.35, -0.4), Vector3(0.6, 0.4, 0.75))


func _build_fx() -> void:
	_mound = MeshInstance3D.new()
	_mound.name = "SandMound"
	var s := SphereMesh.new()
	s.radius = 0.8
	s.height = 0.6
	s.radial_segments = 10
	s.rings = 4
	_mound.mesh = s
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.7, 0.45)
	m.roughness = 1.0
	_mound.material_override = m
	_mound.scale = Vector3(1.2, 0.45, 1.6)
	_mound.visible = false
	add_child(_mound)


# ---------- Chọn đòn ----------

func _windup_start() -> void:
	super()
	var dist := _to_player().length()
	if dist < sweep_radius:
		_cur_move = Move.SWEEP
	else:
		if _spit_streak >= spits_per_burrow:
			_cur_move = Move.BURROW
			_spit_streak = 0
		else:
			_cur_move = Move.SPIT
			_spit_streak += 1
	if _player:
		_target = _player.global_position


func _windup_update(delta: float) -> void:
	set_tint(Color(1, 0.15, 0.1), 0.45 + 0.4 * sin(_state_time * 30.0))
	var k := clampf(_state_time / maxf(windup_time, 0.01), 0.0, 1.0)
	match _cur_move:
		Move.SWEEP:
			var r := sweep_radius * (0.3 + 0.7 * k)
			_ring.scale = Vector3(r, 0.05, r)
		Move.SPIT:
			# Vòng đỏ ở đúng chỗ các cục nọc sẽ rơi; `windup_aim_lock` giây cuối khóa chỗ rơi
			_ring.visible = false
			if _player and not windup_locked():
				face(_to_player())
				_target = _player.global_position
			elif windup_locked():
				_target_facing = _facing
			_show_spit_rings(k)
		Move.BURROW:
			_ring.scale = Vector3(1, 0.05, 1) * (1.2 - 0.8 * k)
			if _player:
				face(_to_player())


func _anim_for_state_real(speed: float) -> StringName:
	if state == State.ATTACK:
		match _cur_move:
			Move.SWEEP:
				return &"Sweep"
			Move.SPIT:
				return &"Spit"
			Move.BURROW:
				return &"Idle"
	return super.anim_for_state(speed)


func attack_anim_time() -> float:
	return 0.5 if _cur_move != Move.SWEEP else SWEEP_START + SWEEP_SPIN


func _attack_start() -> void:
	super()
	_phase = 0
	_phase_t = 0.0
	_done = false
	if _cur_move == Move.SWEEP:
		ENEMY_SFX.act(self, ENEMY_SFX.SWIPE, 0.65, 0.0)
	if _cur_move == Move.BURROW:
		play_once(&"Burrow", 0.5, anim.get_animation(&"Burrow").length / 0.5 if anim and anim.has_animation(&"Burrow") else 1.0)


func _attack_update(delta: float) -> Vector3:
	_phase_t += delta
	match _cur_move:
		Move.SPIT:
			velocity.x = 0.0
			velocity.z = 0.0
			if not _done and _state_time >= 0.18:
				_done = true
				_spit_fan()
			if _state_time >= 0.6:
				end_attack()
		Move.SWEEP:
			# QUẬT ĐUÔI XOAY VÒNG (12/2026): cả thân xoay 1 vòng trong SWEEP_SPIN s – đuôi quét hết vòng đỏ;
			# chỉ trúng khi ĐUÔI quét qua chỗ Foxy (không gây sát thương phía trước lúc đuôi chưa tới)
			velocity.x = 0.0
			velocity.z = 0.0
			var k := clampf((_state_time - SWEEP_START) / SWEEP_SPIN, 0.0, 1.0)
			var spin := TAU * (1.0 - pow(1.0 - k, 2.0))
			body_pivot.rotation.y = spin
			if k > 0.0 and k < 1.0 and int(_state_time * 30.0) % 3 == 0:
				var tail := (-forward()).rotated(Vector3.UP, spin)
				ForestEnemy.SUPPORT_FX.burst(get_parent(), global_position + tail * sweep_radius * 0.8 + Vector3.UP * 0.2, Color(0.9, 0.75, 0.5), 3, 2.0, 0.15)
			if not _done and k > 0.0 and k < 1.0 and _player:
				var tail := (-forward()).rotated(Vector3.UP, spin)
				var to := _player.global_position - global_position
				var dy := absf(to.y)
				to.y = 0.0
				if dy < 1.8 and to.length() <= sweep_radius + 0.3 and (to.length() < 0.8 or rad_to_deg(tail.angle_to(to.normalized())) <= 40.0):
					_done = true
					Sfx.play_3d(&"hammer_swing", global_position, -1.0, 0.08, 0.95)
					shake_camera(0.12)
					hurt_player(damage)
			if _state_time >= SWEEP_START + SWEEP_SPIN + 0.15:
				body_pivot.rotation.y = 0.0
				end_attack()
		Move.BURROW:
			_burrow_update(delta)
	return Vector3.ZERO


## Chỗ rơi của từng cục nọc trong đòn phun (tỏa hình quạt về phía `_target`)
func _spit_landings() -> Array[Vector3]:
	var to := _target - global_position
	to.y = 0.0
	var dist := clampf(to.length(), 2.5, 9.0)
	var dir := to.normalized() if to.length() > 0.01 else forward()
	var out: Array[Vector3] = []
	for i in spit_count:
		var a := deg_to_rad(spit_spread_deg) * (i - (spit_count - 1) * 0.5)
		var land := global_position + dir.rotated(Vector3.UP, a) * dist
		land.y = _target.y
		out.append(land)
	return out


func _show_spit_rings(k: float) -> void:
	var lands := _spit_landings()
	while _spit_rings.size() < lands.size():
		_spit_rings.append(make_ground_ring())
	for i in _spit_rings.size():
		var r := _spit_rings[i]
		r.visible = i < lands.size()
		if r.visible:
			r.global_position = lands[i] + Vector3.UP * 0.06
			r.scale = Vector3(1.0, 0.05, 1.0) * DesertAshAdder.PoisonPuddle.RADIUS * (0.4 + 0.6 * k)


func _hide_spit_rings() -> void:
	for r in _spit_rings:
		r.visible = false


func _spit_fan() -> void:
	var mouth := global_position + Vector3.UP * 1.4 + forward() * 0.7
	Sfx.play_3d(&"enemy_spit", mouth, -0.5, 0.08, 0.90)
	var lands := _spit_landings()
	for i in lands.size():
		var g := DesertAshAdder.VenomGlob.launch(self, mouth, lands[i], 0.85 + 0.05 * i, 5)
		g.poison_secs = poison_secs
		g.poison_tick_damage = poison_tick
	_hide_spit_rings()


# ---------- Độn thổ ----------

func _set_burrowed(on: bool) -> void:
	_burrowing = on
	_hurt_area.collision_layer = 0 if on else 16
	_mound.visible = on
	_bar.visible = not on and active


func _burrow_update(delta: float) -> void:
	match _phase:
		0:  # chui xuống
			velocity.x = 0.0
			velocity.z = 0.0
			body_pivot.position.y = lerpf(0.0, -1.8, clampf(_phase_t / 0.5, 0.0, 1.0))
			if _phase_t >= 0.5:
				_set_burrowed(true)
				_phase = 1
				_phase_t = 0.0
		1:  # gò cát trườn theo Foxy
			body_pivot.position.y = -1.8
			var to := _to_player()
			if _player:
				_target = _player.global_position
			if to.length() < 0.6 or _phase_t >= burrow_chase_time:
				velocity.x = 0.0
				velocity.z = 0.0
				_phase = 2
				_phase_t = 0.0
				_ring.visible = true
				_ring.top_level = true
				_ring_mat.albedo_color.a = 0.85
			else:
				var v := to.normalized() * burrow_speed
				if _rock_wall_ahead(to.normalized()):
					_forced_out(wall_stun, "ĐÂM TƯỜNG!")
					return
				if not _ground_ahead(to.normalized()):
					v = Vector3.ZERO
				velocity.x = v.x
				velocity.z = v.z
				_mound.rotation.y = atan2(v.x, v.z)
		2:  # khóa vòng đỏ dưới chân Foxy
			velocity.x = 0.0
			velocity.z = 0.0
			var k := clampf(_phase_t / burrow_lock_time, 0.0, 1.0)
			_ring.global_position = _target + Vector3.UP * 0.06
			_ring.scale = Vector3(erupt_radius, 0.05, erupt_radius) * (0.3 + 0.7 * k)
			if _phase_t >= burrow_lock_time:
				_erupt()
		3:  # trồi lên, đứng sõng
			velocity.x = 0.0
			velocity.z = 0.0
			body_pivot.position.y = lerpf(-1.8, 0.0, clampf(_phase_t / 0.3, 0.0, 1.0))
			if _phase_t >= 0.3 + erupt_exposed:
				end_attack()


# ---------- Phục kích ----------
func is_ambush_hidden() -> bool:
	return _burrowing and state == State.ATTACK and _cur_move == Move.BURROW and (_phase == 1 or _phase == 2)


func ambush_marker_radius() -> float:
	return 1.2


func ambush_hit(kind: StringName, _from: Vector3) -> bool:
	match kind:
		&"hammer":
			_forced_out(forced_stun, "")
			return true
		&"gun":
			_target = global_position
			_erupt()
			return true
		&"fan":
			_forced_out(fan_stun, "THỔI LỘ!")
			return true
	return false


## Tường đá Búa ngay trước gò cát (trong 1,2 m theo hướng trườn)
func _rock_wall_ahead(dir: Vector3) -> bool:
	var probe := global_position + dir * 1.2
	for w in get_tree().get_nodes_in_group("dragon_rock"):
		if not (w is Node3D) or not is_instance_valid(w):
			continue
		if w.has_method("is_broken") and bool(w.call("is_broken")):
			continue
		var loc: Vector3 = (w as Node3D).global_transform.affine_inverse() * probe
		var hw := float(w.get("half_width")) if "half_width" in w else 2.0
		if absf(loc.x) <= hw + 0.3 and absf(loc.z) <= 1.3:
			return true
	return false


## Bị lôi lên khỏi cát: không gây sát thương trồi, đứng choáng `t` s
func _forced_out(t: float, text: String) -> void:
	_set_burrowed(false)
	body_pivot.position.y = 0.0
	_ring.visible = false
	_ring.top_level = false
	_ring.position = Vector3(0, 0.05, 0)
	_burst(Color(0.9, 0.75, 0.5), 16)
	if text != "":
		float_text(text, Color(1.0, 0.6, 0.3), global_position + Vector3.UP * 2.2)
	reveal_stun(t)


func _erupt() -> void:
	_ring.visible = false
	_ring.top_level = false
	_ring.position = Vector3(0, 0.05, 0)
	# Trồi lên đúng chỗ vòng đỏ nếu dưới đó có đất
	var q := PhysicsRayQueryParameters3D.create(_target + Vector3.UP * 1.5, _target + Vector3.DOWN * 3.0, 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		global_position = hit.position + Vector3.UP * 0.05
	_set_burrowed(false)
	_phase = 3
	_phase_t = 0.0
	if anim and anim.has_animation(&"Emerge"):
		play_once(&"Emerge", 0.6)
	_burst(Color(0.9, 0.75, 0.5), 16)
	Sfx.play_3d(&"hammer_knockup_slam", global_position, 0.0, 0.06, 1.05)
	ENEMY_SFX.act(self, ENEMY_SFX.SAND, 0.7, 0.0)
	shake_camera(0.22)
	try_hit_player(erupt_radius, erupt_damage)


func end_attack() -> void:
	if _burrowing:
		_set_burrowed(false)
	body_pivot.position.y = 0.0
	super()


func _anim_update(delta: float, speed: float) -> void:
	# Lúc độn thổ, độ cao thân do code điều khiển (không để lớp cha kéo về 0)
	if state == State.ATTACK and _cur_move == Move.BURROW:
		if anim and _anim_lock > 0.0:
			_anim_lock -= delta
		elif anim and anim.current_animation != &"Idle":
			anim.play(&"Idle")
		return
	super(delta, speed)


# ---------- Gọi rắn ----------

func _on_hit_reaction(_heavy: bool) -> void:
	if is_skin:
		return
	if not _summoned and hp <= max_hp * 0.5 and not _burrowing:
		_summoned = true
		_molt.call_deferred()
		if summon_vipers > 0:
			_summon.call_deferred()


## Lột da: để lại bộ da mồi nhử, con thật độn thổ ngay
func _molt() -> void:
	if state == State.DEAD or not is_inside_tree() or _burrowing:
		return
	var skin: DesertDuneCobra = (get_script() as Script).new()
	skin.is_skin = true
	skin.name = "CobraSkin"
	skin.set_meta("no_reward", true)
	_skin = skin
	get_parent().add_child(skin)
	skin.global_position = global_position
	skin.home = global_position
	skin.detect_radius = 14.0
	skin._facing = _facing
	skin._target_facing = _facing
	float_text("LỘT DA!", Color(0.95, 0.8, 0.5), global_position + Vector3.UP * 2.2)
	_burst(Color(0.85, 0.75, 0.55), 18)
	get_tree().call_group("hud", "flash_message", "Hổ mang lột da – con thật đã độn thổ!", 1.6)
	# con thật: chui xuống cát ngay tại chỗ, bám theo Foxy
	_release_token()
	_cur_move = Move.BURROW
	_set_state(State.ATTACK)
	_phase = 0
	_phase_t = 0.4
	_done = false
	_player = _find_player()


func _summon() -> void:
	if state == State.DEAD:
		return
	get_tree().call_group("hud", "flash_message", "Hổ mang cồn cát gọi bầy rắn!", 1.6)
	play_once(&"Alert", 0.5)
	var script: Script = load(VIPER_SCRIPT)
	for i in summon_vipers:
		var v: ForestEnemy = script.new()
		v.set("camo", false)   # rắn được gọi ra lao vào đánh ngay, không ngụy trang
		v.name = "SummonViper%d" % i
		get_parent().add_child(v)
		var a := TAU * i / maxi(summon_vipers, 1) + randf() * 0.6
		v.global_position = global_position + Vector3(cos(a), 0.2, sin(a)) * 2.5
		v.home = v.global_position
		v.detect_radius = 16.0
		v.spawn_in()


func _set_state(s: State) -> void:
	if body_pivot and s != State.ATTACK:
		body_pivot.rotation.y = 0.0
	if s != State.WINDUP and s != State.ATTACK:
		_hide_spit_rings()
	if _ring and s != State.WINDUP and not (s == State.ATTACK and _cur_move == Move.BURROW):
		_ring.top_level = false
		_ring.position = Vector3(0, 0.05, 0)
	super(s)


func set_active(on: bool) -> void:
	super(on)
	if _mound:
		_mound.visible = false
	_hide_spit_rings()
