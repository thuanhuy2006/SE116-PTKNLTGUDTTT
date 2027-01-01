@tool
class_name DesertSandSphinx
extends DesertSkullBeast

## Nhân Sư (31/12/2026) – tinh anh thứ hai map Sa mạc: dưới sân thì VỒ (né sang bên), trên tường thì thổi SÓNG CÁT (nhảy qua).
## CHÀO SÂN: lúc đầu nó đứng sẵn trên tường bắc. Foxy vừa bước tới cửa sân (`GREET` m) là nó thổi ngay một sóng xuống – sóng này dạy nhảy (popup
## của Destina, `_teach`; lần đầu camera lia tới nó lúc quạt rồi theo sóng lia về Foxy) – rồi lao xuống giữa sân, vào trận. Foxy bỏ đi xa thì nó lại lên tường chờ.
## DƯỚI SÂN chỉ có MỘT đòn, lặp mãi: xoay mặt về Foxy → rình (hạ ức, xòe cánh, lắc mông, nén người – khóa hướng) → vồ tới chỗ Foxy vừa đứng →
## đáp hụt thì đuối sức `TIRED_TIME` giây (rũ cánh, lắc đầu, thở dốc) → gượng dậy. Đánh lúc nào cũng mất máu, lúc nó đuối thì mất nhiều hơn
## (`exposed_mult`). Không gì đẩy được nó.
## Hoạt ảnh vồ là clip nướng sẵn `sphinx_moves.res` (`tools/build_sphinx_moves.gd`): code chỉ dời gốc con quái theo mốc OFF / LAND của clip.
## HÌNH theo nhịp vẽ của màn hình, luật theo nhịp vật lý: `_process` trộn vị trí, hướng và giờ trong clip giữa hai bước vật lý gần nhất.
## Để AnimationPlayer tự chạy thì trên màn 144 Hz chân tay đi trước thân rồi bị kéo lùi, nhìn giật.
## LÊN TƯỜNG (hai lần cả trận, máu còn 2/3 và 1/3 – `WALL_AT`): nó bay lên bệ trên đỉnh tường bắc (group `PERCH`) rồi thổi BA lần xuống sân,
## mỗi lần một sóng dài vừa bề ngang nền sân, quét từ tường tới cửa: chỉ nhảy (hoặc lướt) qua được, không bước sang bên né được. Hết thì nó đáp xuống giữa sân, thở dốc cho đánh. Trên tường không gì chạm được nó. Lần hai khó hơn: sóng nhanh hơn, dồn dập hơn.
## Kế thừa `DesertSkullBeast` để dùng chung phần chặn đòn, lộ lõi, đứng giữa sân, hiệu ứng; bỏ khối cát ném và luật quạt phản.
## Thanh máu liền như quái thường. Model `winged_sphinx.glb` không có clip báo đòn / choáng → cắt từ clip có sẵn (`_anim_update`).
## Bản boss nhiều chiêu của cùng model: `desert_winged_sphinx.gd` (sân thử riêng), không dùng ở đây.

const MOVES := preload("res://assets/models/enemies/desert/winged_sphinx/sphinx_moves.res")
# mốc trong clip vồ (giây) – khớp `tools/build_sphinx_rig.gd`
const COIL := 0.84                     # nén người hết cỡ: hết báo đòn, chốt chỗ rơi
const OFF := 1.02                      # chân sau rời đất
const CLAW := 1.30                     # từ đây tới lúc ngực đập xuống thì vuốt trúng người
const LAND := 1.46                     # chân trước chạm đất
const THUD := 1.58                     # ngực đập xuống
const PANT := Vector2(2.52, 2.76)      # đoạn thở dốc, lặp được
const RISE_LEN := 0.49                 # từ PANT.y tới hết clip: gượng dậy
const TIRED_TIME := 1.5                # vồ xong đuối sức bấy lâu
const LEAP := Vector2(3.5, 9.5)        # vồ gần nhất, xa nhất (mét)
const COURT := 8.3                     # chỗ rơi không ra khỏi vòng này quanh giữa sân
const SKID_T := 0.34                   # đáp xuống còn trượt thêm bấy lâu
const CLAW_REACH := 1.4
const GREET := 11.5                    # Foxy cách giữa sân bấy nhiêu mét (qua khỏi hai tượng, sắp đặt chân lên nền sân) thì thổi sóng chào
const GREET_ROUND := [9.0, 0.9]
const GREET_REACH := 31.0              # sóng này lăn ra tận cửa sân, chỗ Foxy đang đứng
## lần đầu: camera lia tới nó · giữ lại xem nó quạt, sóng lăn đi · theo sóng lia về Foxy (giây) – về tới nơi thì sóng cũng sắp tới chân
const GREET_PAN := [0.8, 1.55, 1.3]
const SIT_BACK := 21.0                 # Foxy đi xa quá bấy nhiêu mét thì nó lại lên tường chờ
const GUIDE := "desert.guide_sand_wave"
const PERCH := &"sphinx_perch"
const WALL_AT := [2.0 / 3.0, 1.0 / 3.0]        # máu còn bấy nhiêu phần thì bay lên tường
## mỗi lần lên tường: [tốc độ sóng (m/s), lúc đập cánh (giây, từ khi đáp lên tường), …]
const WALL_ROUNDS := [
	[9.0, 1.3, 3.3, 5.3],
	[10.5, 1.1, 2.7, 4.3]]
const WALL_DROP := 0.22                # cát đổ từ đỉnh tường xuống chân tường rồi mới thành sóng
const WALL_BACK := 30.0                # tâm cung sóng lùi sau chân tường bấy nhiêu mét: cung gần thẳng
const WALL_REACH := 26.0
const FAN_WALL := 0.33                 # nửa góc (rad) của cung đó: ở chân tường rộng bằng tường, ngang giữa sân dài ~25 m (nền sân 20 m)
const WALL_ZOOM := 1.70                # camera lùi ra và nhìn cố định vào giữa tường với sân, để thấy cả nó lẫn Foxy
const WALL_VIEW := 0.50                # chỗ camera nhìn: từ tường về phía giữa sân bấy nhiêu phần
const RISE := Vector2(0.55, 1.15)      # gượng dậy · bay lên
const DIVE := 0.95
const WALL_TIRED := 3.2                # đáp xuống thì thở dốc bấy lâu
const GREET_GAP := 4.2                 # sóng còn cách Foxy bấy nhiêu mét thì hướng dẫn mở: ngay lúc camera vừa về tới Foxy
# Attack_WingSandWave: hai cánh giơ hết cỡ · hai cánh vừa quật xuống sát đất (đúng lúc này sóng mới ra)
const RAISED := 0.74
const SLAM := 0.95
# trước nhát đập: bắt đầu giơ cánh · giơ hết cỡ, khựng lại · quật xuống (giây)
const LIFT_T := 0.78
const HOLD_T := 0.28
const STRIKE_T := 0.15
const PAWS := {&"Truoc3P": &"FrontPaw.R", &"Truoc3T": &"FrontPaw.L", &"Sau3P": &"BackPaw.R", &"Sau3T": &"BackPaw.L"}

var pounces := 0               # đã vồ mấy lần, hụt mấy lần (bài kiểm tra đọc)
var dodged := 0
var _told := false
var _leap_from := Vector3.ZERO
var _leap_to := Vector3.ZERO
var _leap_dir := Vector3.BACK
var _clawed := false
var _rise_t := 9.0             # đang gượng dậy được bấy lâu (< 0: còn đang đáp xuống · ≥ RISE_LEN = đã đứng vững)
var _skid := 0.0
var _yaw_v := 0.0              # tốc độ xoay người (rad/s), tăng giảm từ từ
var _stepping := false         # đang nhấc chân xoay người
# hai bước vật lý gần nhất: [giờ trạng thái, giờ trên tường, giờ gượng dậy] · vị trí · hướng – và số đang vẽ (trộn giữa hai bước)
var _clock := [Vector3.ZERO, Vector3.ZERO]
var _spot2: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _yaw2 := [0.0, 0.0]
var _now := Vector3.ZERO
var _was := Vector2i(-1, -1)
var _blend_t := 0.0
var _wall_due := false         # máu đã tới mốc lên tường mà nó còn đang bay: đáp xuống rồi mới lên
var _guide_mark: Node3D
var wall_rounds := 0           # đã lên tường mấy lần (bài kiểm tra đọc)
var wall_dodged := 0
var _wall := 0                 # 0 dưới sân · 1 bay lên · 2 trên tường thổi sóng · 3 bay xuống · 4 đứng trên tường chờ Foxy
var _wall_t := 0.0
var _wall_i := 0
var _wall_crests: Array[SandCrest] = []
var _shot := 0.0               # cát đang đổ xuống chân tường, còn bấy nhiêu giây thì thành sóng (0 = không có)
var _greeting := false
var _sat := false
static var _taught := false    # đã xem hướng dẫn nhảy trong lượt mở game này: vào lại thì thôi lia, thôi nhắc
var _perch: Node3D
var _from := Vector3.ZERO
var _layers := Vector2i.ZERO   # lớp va chạm và vùng nhận đòn lúc ở dưới sân
var _chest := -1
var _step_t := 0.0
var _beat_t := 0.0


func _init() -> void:
	super()
	display_name = "Nhân Sư"
	model_path = "res://assets/models/enemies/desert/winged_sphinx/winged_sphinx.glb"
	model_scale = 1.55
	three_bars = false
	max_hp = 420.0
	damage = 14
	exposed_mult = 2.0
	attack_range = 16.0
	turn_speed = 3.6
	windup_aim_lock = 0.10
	leash_radius = 17.0


func body_radius() -> float:
	return 1.25


func body_height() -> float:
	return 3.2


func _build_visual() -> void:
	add_part(box(Vector3(1.4, 1.3, 2.2)), Color(0.92, 0.84, 0.72), Vector3(0.0, 1.3, 0.0))


func _build_bar() -> void:
	super()
	_bar.scale = Vector3.ONE * 1.5       # thân to: thanh máu to theo cho dễ đọc


func _bind_model() -> void:
	_sk = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_head = _sk.find_bone("Head")
	_chest = _sk.find_bone("Chest")
	if anim:
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		anim.add_animation_library(&"vo", MOVES)
		for c in [&"Idle", &"Run", &"Attack_WingSandWave"]:
			anim.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	_add_head_shape()


func _on_head(_p: Vector3) -> Vector3:
	return _sk.global_transform * _sk.get_bone_global_pose(_head).origin


func _core_pos() -> Vector3:
	return _sk.global_transform * _sk.get_bone_global_pose(_chest).origin + Vector3.UP * 0.35


func _foot(n: StringName) -> Vector3:
	return super(PAWS.get(n, n))


func attack_anim_time() -> float:
	return LAND - COIL


# thân không có giáp: trúng là mất máu, như quái thường
func _armored() -> bool:
	return false


func has_directional_armor() -> bool:
	return false


func damage_multiplier(_hit_dir: Vector3) -> float:
	return exposed_mult if _exposed else 1.0


func hit_feel() -> StringName:
	return &"weak" if _exposed else &""


## Trúng đòn: thân to mà chớp trắng xóa cả con mỗi nhát thì nhìn như hình bị giật → chỉ ửng sáng nhẹ
func set_hit_flash(amount: float) -> bool:
	if _tint_mat == null:
		return super(amount)
	set_tint(Color(1.0, 0.93, 0.80), amount * 0.34)
	return true


func hit_spray_color() -> Color:
	return Color(1.0, 0.60, 0.16, 0.95)


func _build_attack() -> void:
	for i in 3:
		var w := SandCrest.new()
		w.name = "SongTuong_%d" % (i + 1)
		w.half_angle = FAN_WALL
		w.narrow = true
		w.tail = 4.5
		w.start = WALL_BACK
		w.reach = WALL_BACK + GREET_REACH
		w.high = 1.3
		w.puffs = 2
		w.on_hit = func() -> void: hurt_player(damage)
		w.on_puff = func(at: Vector3, dir: Vector3) -> void: fx.puff(at, 1.0, dir * 3.0, 0.5, 0.34)
		visual.add_child(w)
		_wall_crests.append(w)
	_guide_mark = Node3D.new()
	_guide_mark.top_level = true
	add_child(_guide_mark)


## Mọi sóng đang dùng (bài kiểm tra và bot né đọc)
func all_crests() -> Array[SandCrest]:
	return _wall_crests


# ------------------------------------------------------------------ dưới sân: vồ

func _windup_start() -> void:
	super()
	fx.suck(false)
	_rise_t = 9.0


func _windup_update(delta: float) -> void:
	super(delta)
	fx.suck(false)
	# hai chân sau giậm đổi lúc lắc mông
	if _state_time > 0.4 and int(_state_time / 0.12) != int((_state_time - delta) / 0.12):
		fx.puff(global_position - forward() * 1.3 + Vector3.UP * 0.05, 0.8, Vector3.ZERO, 0.4, 0.35)


## Nén người xong: chốt chỗ rơi, từ đây không bẻ hướng nữa
func _attack_start() -> void:
	super()
	pounces += 1
	_clawed = false
	_leap_from = global_position
	_leap_dir = forward()
	var far := (_to_player() * Vector3(1, 0, 1)).dot(_leap_dir) if _player else LEAP.x
	var to := (_leap_from + _leap_dir * clampf(far - 0.4, LEAP.x, LEAP.y) - home) * Vector3(1, 0, 1)
	to = home + to.limit_length(COURT)
	_leap_to = Vector3(to.x, global_position.y, to.z)
	_skid = minf(0.55 * _leap_from.distance_to(_leap_to) / (LAND - OFF) * SKID_T / 2.2, 1.2)
	_yaw_v = 0.0
	_target_facing = _facing


func _attack_update(delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if _wall > 0:
		_wall_update(delta)
		return Vector3.ZERO
	var t := COIL + _state_time
	var was := t - delta
	var side := _leap_dir.cross(Vector3.UP)
	if was < 0.97 and t >= 0.97:
		for s: float in [-0.4, 0.4]:
			fx.puff(_leap_from - _leap_dir + side * s + Vector3.UP * 0.08, 2.0, _leap_dir * -3.5, 0.6, 0.6)
		Sfx.play_3d(&"fan_swing", global_position, 1.0, 0.05, 0.7)
		solid_to_player = false                    # đang bay thì không lấy thân húc Foxy: chỉ vuốt mới trúng
	var k := _leap_k(t)
	global_position.x = lerpf(_leap_from.x, _leap_to.x, k)
	global_position.z = lerpf(_leap_from.z, _leap_to.z, k)
	if t >= CLAW:
		_claw()
	if t >= LAND:
		_touch_down(side)
	return Vector3.ZERO


## Phần đường đã bay: lấy đà 0,1 giây rồi bay đều, không vọt đi đột ngột
func _leap_k(t: float) -> float:
	var x := clampf(t - OFF + 0.06, 0.0, LAND - OFF + 0.06)
	var full := LAND - OFF + 0.01
	return x * x / 0.2 / full if x < 0.1 else (x - 0.05) / full


## Hai chân trước vồ trúng: đứng dưới đất thì dính, nhảy cao qua lưng nó thì không
func _claw() -> void:
	if _clawed or _player == null:
		return
	var d := _player.global_position - (global_position + _leap_dir * 0.9)
	if absf(d.y) < 1.7 and Vector2(d.x, d.z).length() < CLAW_REACH:
		_clawed = true
		hurt_player(damage)


func _touch_down(side: Vector3) -> void:
	solid_to_player = true
	for s: float in [-0.35, 0.35]:
		fx.puff(global_position + _leap_dir * 1.3 + side * s + Vector3.UP * 0.06, 2.2, _leap_dir * 3.0 + side * s * 4.0, 0.7, 0.6)
	shake_camera(0.10)
	if _wall_due:
		_wall_start()
		return
	exposed_time = TIRED_TIME
	_release_token()
	_no_stars_once = true                          # đuối sức chứ không choáng: nhìn dáng là biết, khỏi cần sao
	_set_state(State.STUN)
	_stun_len = TIRED_TIME
	_exposed = true
	_spent = false
	fx.set_glow(0.55, 8.0)


## Đáp xuống: trượt thêm một đoạn, ngực đập xuống sàn, rồi hai cánh sập theo
func _stun_update(delta: float) -> void:
	super(delta)
	if _stars.visible:                             # vừa lao từ trên tường xuống, không phải vồ
		return
	var t := LAND + _state_time
	var was := t - delta
	var side := _leap_dir.cross(Vector3.UP)
	if was < LAND + SKID_T:
		var go := func(x: float) -> float: return 1.0 - pow(1.0 - clampf((x - LAND) / SKID_T, 0.0, 1.0), 2.2)
		global_position += _leap_dir * _skid * (go.call(t) - go.call(was))
		if Engine.get_physics_frames() % 3 == 0:
			fx.puff(global_position + _leap_dir * 1.1 + side * randf_range(-0.5, 0.5), 1.3, _leap_dir * -0.8, 0.5, 0.45)
	if t < THUD:
		_claw()
	elif was < THUD:
		dodged += int(not _clawed)
		fx.puff(global_position + _leap_dir * 0.8 + Vector3.UP * 0.1, 3.2, _leap_dir * 2.5, 0.9, 0.6)
		fx.ring(global_position + _leap_dir * 0.7 + Vector3.UP * 0.12, Vector3.UP, 3.0, Color(1.0, 0.88, 0.62, 0.7), 0.3)
		Sfx.play_3d(&"hammer_slam", global_position, -5.0, 0.05, 0.9)
		shake_camera(0.18)
	if was < 1.68 and t >= 1.68:
		for s: float in [-1.0, 1.0]:
			fx.puff(global_position + _leap_dir * 0.9 + side * s * 2.2 + Vector3.UP * 0.05, 1.8, side * s * 2.0, 0.7, 0.5)


## Đứng tại chỗ xoay mặt theo Foxy rồi vồ; Foxy ở tận đầu kia sân mới bước tới
func _spot() -> Vector3:
	if _player == null or _to_player().length() < attack_range - 2.0:
		return global_position
	return home + ((_player.global_position - home) * Vector3(1, 0, 1)).limit_length(COURT)


func _do_chase(delta: float) -> Vector3:
	if _rise_t < RISE_LEN:                         # còn đang gượng dậy
		_rise_t += delta
		_target_facing = _facing
		return Vector3.ZERO
	return super(delta)


## Xoay người tăng giảm từ từ, không khựng lúc bắt đầu và lúc dừng. Hướng của hình thì `_process` đặt
func _update_facing(delta: float) -> void:
	var top := turn_speed * (2.0 if _wall > 0 else 1.0)
	_yaw_v = move_toward(_yaw_v, clampf(angle_difference(_facing, _target_facing) * 7.0, -top, top), (40.0 if _wall > 0 else 18.0) * delta)
	_facing = wrapf(_facing + _yaw_v * delta, -PI, PI)


func _set_state(s: State) -> void:
	if state == State.STUN and s == State.CHASE:
		_rise_t = 0.0
	super(s)


## Chờ trên tường. Foxy vừa tới cửa sân: thổi một sóng xuống ngay rồi mới lao xuống đánh
func _do_patrol(delta: float) -> Vector3:
	var far := ((_player.global_position - home) * Vector3(1, 0, 1)).length() if _player else INF
	if _wall == 4:
		if far < GREET and not _greeting:
			_greet()
		return Vector3.ZERO
	if (far > SIT_BACK or not _sat) and _find_perch():
		_sit()
		return Vector3.ZERO
	return super(delta)


func _sit() -> void:
	_sat = true
	_leave_ground()
	_wall = 4
	_greeting = false
	_told = _told or _taught
	wall_rounds = 0
	velocity = Vector3.ZERO
	global_position = _perch.global_position
	reset_physics_interpolation()
	face((home - _perch.global_position) * Vector3(1, 0, 1))


func _greet() -> void:
	_greeting = true
	Sfx.play_3d(&"roar_pharaoh", global_position, 0.0, 0.04, 1.2)
	var f := _player as Foxy3D
	if f and not _told:
		f.focus_camera_on(_perch.global_position * Vector3(1, 0.62, 1), GREET_PAN[1], _greet_blow, GREET_PAN[0], GREET_PAN[2])
	else:
		_zoom(true, 0.9)
		_greet_blow()


func _greet_blow() -> void:
	if state == State.DEAD or _wall != 4:
		return
	_set_state(State.ATTACK)
	_wall = 2
	_wall_t = 0.0
	_wall_i = 0
	_shot = 0.0


## Rời mặt sân: không va chạm, không trúng đòn, vũ khí thôi tự nhắm vào nó
func _leave_ground() -> void:
	if _wall > 0:
		return
	_layers = Vector2i(collision_mask, _hurt_area.collision_layer)
	collision_mask = 0
	_hurt_area.collision_layer = 0
	remove_from_group("enemy")


# ------------------------------------------------------------------ lên tường bắc thổi sóng

## Đang ở trên tường hoặc đang bay: không gì chạm được nó
func on_wall() -> bool:
	return _wall > 0


func weapon_react(kind: StringName, vel: Vector3, stun_hint := 0.0) -> bool:
	return true if _wall > 0 else super(kind, vel, stun_hint)


func uses_gravity() -> bool:
	return _wall == 0 and super()


func can_hazard_respawn() -> bool:
	return _wall == 0 and super()


## Mỗi mốc máu chỉ qua được bằng một lần lên tường: nhát đánh quá tay dừng đúng mốc, không bỏ lỡ lần nào
func take_hit(amount: float, hit_dir: Vector3) -> void:
	if _wall > 0 or _wall_due:
		return
	if wall_rounds < WALL_AT.size() and _find_perch():
		var stop: float = max_hp * float(WALL_AT[wall_rounds])
		var base := damage_multiplier(hit_dir)
		var mult := maxf(base, _mechanic_bonus())
		if hp - amount * mult <= stop:
			super(maxf(hp - stop, 0.0) / mult, hit_dir)
			if state != State.DEAD:
				hp = stop
				_update_bar()
				_wall_due = true
				if solid_to_player:                # không ở giữa cú bay
					_wall_start()
			return
	super(amount, hit_dir)
	_freeze = 0.0                                  # đánh liên tục cũng không làm nó chậm lại hay giật từng nấc


func _find_perch() -> Node3D:
	if _perch == null or not is_instance_valid(_perch):
		_perch = null
		for p: Node3D in get_tree().get_nodes_in_group(PERCH):
			if p.global_position.distance_to(home) < 25.0:
				_perch = p
	return _perch


func _wall_start() -> void:
	wall_rounds += 1
	_wall_due = false
	_rise_t = 9.0
	_set_state(State.ATTACK)
	_leave_ground()
	_wall = 1
	_wall_t = 0.0
	_wall_i = 0
	_shot = 0.0
	_from = global_position
	face((_perch.global_position - home) * Vector3(1, 0, 1))
	_zoom(true, 1.3)
	fx.puff(global_position + Vector3.UP * 0.1, 2.6, Vector3.ZERO, 0.8, 0.6)
	Sfx.play_3d(&"roar_pharaoh", global_position, 0.0, 0.04, 1.15)
	shake_camera(0.16)


func _zoom(on: bool, secs: float) -> void:
	var f := _find_player() as Foxy3D
	if f == null:
		return
	f.set_camera_zoom(WALL_ZOOM if on else 1.0, secs)
	if on:
		var at := _perch.global_position.lerp(home, WALL_VIEW)
		at.y = home.y
		f.camera_watch(at, secs)
	else:
		f.stop_camera_watch(secs)


func _wall_update(delta: float) -> void:
	var was := _wall_t
	_wall_t += delta
	velocity = Vector3.ZERO
	var out := ((home - _perch.global_position) * Vector3(1, 0, 1)).normalized()
	match _wall:
		1:
			var k := clampf((_wall_t - RISE.x) / RISE.y, 0.0, 1.0)
			if was < RISE.x and _wall_t >= RISE.x:                # vỗ cánh bốc lên
				_from = global_position
				fx.puff(global_position + Vector3.UP * 0.1, 3.4, Vector3.ZERO, 0.9, 0.7)
				fx.ring(global_position + Vector3.UP * 0.2, Vector3.UP, 3.2, Color(1.0, 0.88, 0.62, 0.7), 0.35)
				Sfx.play_3d(&"fan_wind_wave", global_position, 1.0, 0.05, 0.8)
			if k > 0.0:
				_fly(_from, _perch.global_position, k, 2.6)
			if k > 0.72:
				face(out)
			if k >= 1.0:
				_wall = 2
				_wall_t = 0.0
				face(out)
				fx.puff(global_position + Vector3.UP * 0.1, 2.4, out * 2.0, 0.8, 0.6)
				Sfx.play_3d(&"hammer_slam", global_position, -6.0, 0.05, 1.1)
				shake_camera(0.12)
		2:
			var plan := _plan()
			if _shot > 0.0:
				_shot -= delta
				if _shot <= 0.0:
					_shot = 0.0
					_wall_wave(out, plan[0])
			face(out)
			if _wall_i < plan.size() - 1:
				if _wall_t >= float(plan[_wall_i + 1]):
					_wall_i += 1
					_wall_flap(out)
					_shot = WALL_DROP
			elif _shot <= 0.0 and not _wall_crests.any(func(w: SandCrest) -> bool: return w.live and w.gap_to(_player.global_position if _player else home) > -1.5):
				_wall = 3                                        # sóng cuối đã qua khỏi Foxy
				_wall_t = 0.0
				_from = global_position
				_zoom(false, 1.1)
				Sfx.play_3d(&"roar_pharaoh", global_position, -3.0, 0.04, 1.3)
		3:
			var k := clampf(_wall_t / DIVE, 0.0, 1.0)
			_fly(_from, home, k * k * (1.6 - 0.6 * k), 1.6)
			if k >= 1.0:
				_wall_land()


## Lịch thổi của lần đang đứng trên tường: [tốc độ sóng, các lúc đập cánh…]
func _plan() -> Array:
	return GREET_ROUND if _greeting else WALL_ROUNDS[wall_rounds - 1]


func _fly(a: Vector3, b: Vector3, k: float, arc: float) -> void:
	var p := a.lerp(b, smoothstep(0.0, 1.0, k) if _wall == 1 else k)
	p.y = lerpf(a.y, b.y, sin(k * PI * 0.5) if _wall == 1 else k * k) + arc * sin(k * PI)
	global_position = p


func _wall_land() -> void:
	_wall = 0
	global_position = home
	collision_mask = _layers.x
	_hurt_area.collision_layer = _layers.y
	add_to_group("enemy")
	fx.puff(global_position + Vector3.UP * 0.1, 3.4, Vector3.ZERO, 0.9, 0.7)
	fx.ring(global_position + Vector3.UP * 0.2, Vector3.UP, 3.4, Color(1.0, 0.88, 0.62, 0.8), 0.35)
	Sfx.play_3d(&"hammer_slam", global_position, -2.0, 0.05, 0.9)
	shake_camera(0.24)
	if _greeting:                                    # mới chào sân: xuống là vào trận
		_greeting = false
		_set_state(State.CHASE)
		_rise_t = -0.34
		_attack_cd = attack_cooldown + 0.34
		return
	exposed_time = WALL_TIRED
	_open_up()


## Một nhát đập cánh trên tường: cát dồn sau tường đổ ào qua cả mặt tường, thành sóng ở chân tường
func _wall_flap(out: Vector3) -> void:
	var side := out.cross(Vector3.UP)
	for x: float in [-7.6, -5.4, -3.2, -1.0, 1.0, 3.2, 5.4, 7.6]:
		fx.puff(global_position + side * x + out * 1.5 + Vector3.UP * (0.2 - 0.35 * maxf(absf(x) - 4.0, 0.0)), 2.2, out * 1.6 + Vector3.DOWN * 4.5, 0.75, 0.62)
	fx.ring(global_position + out * 1.3 + Vector3.UP * 1.0, out, 3.4, Color(1.0, 0.88, 0.62, 0.8), 0.26)
	Sfx.play_3d(&"fan_wind_wave", global_position, 2.0, 0.05, 0.68)
	shake_camera(0.2)


## Sóng dài vừa bề ngang nền sân
func _wall_wave(out: Vector3, speed: float) -> void:
	var foot := _wall_foot()
	for w in _wall_crests:
		if not w.live:
			w.speed = speed
			w.reach = WALL_BACK + (GREET_REACH if _greeting else WALL_REACH)
			w.launch(foot - out * WALL_BACK, out)
			for x: float in [-6.6, -2.2, 2.2, 6.6]:
				fx.puff(foot + out * 0.8 + out.cross(Vector3.UP) * x, 1.8, out * 4.0, 0.6, 0.55)
			Sfx.play_3d(&"hammer_shockwave", foot, -3.0, 0.05, 0.9)
			return


## Chân tường ngay dưới chỗ nó đứng: sóng cát mọc ra từ đây
func _wall_foot() -> Vector3:
	var out := ((home - _perch.global_position) * Vector3(1, 0, 1)).normalized()
	var at := _perch.global_position + out * 1.5
	at.y = home.y
	return at


func _exit_tree() -> void:
	if _wall in [1, 2] and not Engine.is_editor_hint():
		_zoom(false, 0.5)


func _physics_process(delta: float) -> void:
	super(delta)
	_remember(delta)
	if Engine.is_editor_hint() or _asleep or not active or state == State.DEAD:
		return
	if _bar and not _stars.visible:
		_bar.position.y = scaled_height() + 0.55
	for w in _wall_crests:
		if w.passed:
			w.passed = false
			wall_dodged += 1
		if w.live and not _told:
			_teach(w)


## Sóng đầu tiên sắp tới chân: game dừng, Destina nhắc một câu – bấm nhảy là Foxy nhảy qua luôn
func _teach(w: SandCrest) -> void:
	var f := _player as Foxy3D
	if f == null or not f.is_on_floor():
		return
	var g := w.gap_to(f.global_position)
	if g > GREET_GAP or g < 1.2:
		return
	var dm := get_node_or_null("/root/DialogueManager")
	if dm == null or not dm.call("is_active"):
		return
	var to := (f.global_position - w.global_position) * Vector3(1, 0, 1)
	_guide_mark.global_position = w.global_position + to.normalized() * w.radius + Vector3.UP * 0.4
	_told = dm.call("guide_now", GUIDE, _guide_mark, 2.0)
	_taught = _taught or _told


func sand_back(_dir: Vector3) -> void:
	pass


func on_death_cleanup() -> void:
	for w in all_crests():
		w.stop()


## Ghi lại bước vật lý vừa xong để `_process` trộn
func _remember(delta: float) -> void:
	var c := Vector3(_state_time, _wall_t, _rise_t)
	var key := Vector2i(state, _wall)
	_clock[0] = _clock[1] if key == _was else c - Vector3.ONE * delta
	if _rise_t < _clock[0].z:
		_clock[0].z = _rise_t - delta
	_clock[1] = c
	_was = key
	_spot2[0] = _spot2[1] if _spot2[1].distance_to(global_position) < 2.0 else global_position
	_spot2[1] = global_position
	_yaw2[0] = _yaw2[1]
	_yaw2[1] = _facing


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or anim == null or _asleep:
		return
	if state == State.DEAD:
		anim.advance(delta)
		return
	if not active:
		return
	var k := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	_now = (_clock[0] as Vector3).lerp(_clock[1], k)
	visual.position = _spot2[0].lerp(_spot2[1], k) - global_position
	visual.rotation.y = lerp_angle(_yaw2[0], _yaw2[1], k)
	_show_clip(delta)
	_lean(delta)


func _anim_update(delta: float, _speed: float) -> void:
	var k := minf(delta * 10.0, 1.0)
	body_pivot.position = body_pivot.position.lerp(Vector3.ZERO, k)
	body_pivot.rotation = body_pivot.rotation.lerp(Vector3.ZERO, k)


func _show_clip(delta: float) -> void:
	match state:
		State.WINDUP:
			_hold_pose(delta, &"vo/Pounce", _now.x / windup_time * COIL, 0.16)
		State.ATTACK:
			match _wall:
				0: _hold_pose(delta, &"vo/Pounce", COIL + _now.x, 0.05)
				1 when _now.y < RISE.x:              # thu mình rồi bật lên tường
					_hold_pose(delta, &"vo/Pounce", lerpf(0.42, 0.95, _now.y / RISE.x), 0.22)
				3:                                    # lượn xuống, vươn chân trước đón đất
					_hold_pose(delta, &"vo/Pounce", lerpf(1.16, LAND, _now.y / DIVE), 0.2)
				1: _play_loop(delta, &"vo/Fly", 1.0)
				_: _hold_pose(delta, &"Attack_WingSandWave", _flap_pose(), 0.25)
		State.STUN:
			_hold_pose(delta, &"vo/Land", _slump_at(_now.x), 0.06)
		_:
			_stepping = absf(_yaw_v) > (0.25 if _stepping else 0.7)
			var speed := Vector2(velocity.x, velocity.z).length()
			if _now.z < 0.0:                          # vừa lao từ tường xuống
				_hold_pose(delta, &"vo/Land", LAND + 0.34 + _now.z, 0.06)
			elif _now.z < RISE_LEN:
				_hold_pose(delta, &"vo/Rise", PANT.y + _now.z, 0.16)
			elif speed > 0.4:
				_play_loop(delta, &"Run", clampf(speed / 4.5, 0.55, 1.2))
			elif _stepping:
				_play_loop(delta, &"vo/Turn", clampf(absf(_yaw_v) / 2.4, 0.75, 1.25))      # nhấc chân bước xoay người
			else:
				_play_loop(delta, &"Idle", 1.0)


func _play_loop(delta: float, clip: StringName, rate: float) -> void:
	anim.speed_scale = rate
	if anim.current_animation != clip:
		anim.play(clip, 0.2)
	anim.advance(delta)


## Đáp xuống → lắc đầu → thở dốc (lặp) tới hết giờ. Trả về chỗ trong clip
func _slump_at(t: float) -> float:
	var at := LAND + t
	if at <= PANT.x:
		return at
	return PANT.x + fposmod((at - PANT.x) * 0.55, PANT.y - PANT.x)


## Một nhát quạt: thu mình → giơ cánh chậm, khựng lại trên cao → quật nhanh xuống sát đất (sóng ra đúng lúc này) → ghì lại một chút rồi mới thu về.
## `left`: còn mấy giây tới nhát đập kế · `since`: đã đập nhát trước được mấy giây. Trả về chỗ trong clip Attack_WingSandWave
func _swing(left: float, since: float) -> float:
	if left < LIFT_T:
		if left <= STRIKE_T:
			return lerpf(RAISED + 0.02, SLAM, smoothstep(STRIKE_T, 0.0, left))
		if left <= HOLD_T:
			return lerpf(RAISED + 0.02, RAISED, (left - STRIKE_T) / (HOLD_T - STRIKE_T))
		return lerpf(RAISED, 0.10, smoothstep(HOLD_T, LIFT_T, left))
	if since < 0.16:
		return SLAM + 0.3 * since
	return minf(SLAM + 0.05 + (since - 0.16) * 1.3, 1.85)


## [còn mấy giây tới nhát đập kế, đã đập nhát trước được mấy giây]
func _swing_clock() -> Vector2:
	var plan := _plan()
	return Vector2(float(plan[_wall_i + 1]) - _now.y if _wall_i < plan.size() - 1 else 9.0, _now.y - float(plan[_wall_i]) if _wall_i > 0 else 9.0)


func _flap_pose() -> float:
	var c := _swing_clock()
	return _swing(c.x, c.y)


## Trên tường: cả thân theo nhát quạt – chồm lên ngả ra sau lúc giơ cánh, dồn người xuống lúc quật
func _pose_update(_delta: float) -> void:
	pass


func _lean(delta: float) -> void:
	if _pose == null:
		return
	if state != State.ATTACK or _wall != 2:
		var s := minf(delta * 12.0, 1.0)
		_pose.rotation = _pose.rotation.lerp(Vector3.ZERO, s)
		_pose.position = _pose.position.lerp(Vector3.ZERO, s)
		_pose.scale = _pose.scale.lerp(Vector3.ONE, s)
		return
	var c := _swing_clock()
	var big := 1.5
	var up := 0.0                                 # 1 = chồm lên hết cỡ
	var down := 0.0                               # 1 = vừa dồn người xuống
	if c.x < LIFT_T:
		up = 1.0 - smoothstep(HOLD_T, LIFT_T, c.x)
		if c.x < STRIKE_T:
			down = 1.0 - maxf(c.x, 0.0) / STRIKE_T
			up *= 1.0 - down
	elif c.y < 0.55:
		down = 1.0 - smoothstep(0.10, 0.55, c.y)
	var lean := (-0.24 * up + 0.15 * down) * big
	_pose.rotation = Vector3(lean, 0.0, 0.0)
	_pose.position = Vector3(0.0, 0.95 * sin(maxf(-lean, 0.0)) + 0.30 * sin(maxf(lean, 0.0)), (-0.20 * up + 0.30 * down) * big)
	_pose.scale = Vector3(1.0 + 0.05 * down * big, 1.0 + 0.04 * up * big - 0.08 * down * big, 1.0 + 0.05 * down * big)


## Đặt clip đúng chỗ theo đồng hồ của trạng thái; vừa đổi clip thì hòa dần sang dáng mới trong `blend` giây
func _hold_pose(delta: float, clip: StringName, at: float, blend := 0.0) -> void:
	anim.speed_scale = 1.0
	if anim.current_animation != clip:
		anim.play(clip, blend)
		_blend_t = blend
	if _blend_t > 0.0:
		_blend_t -= delta
		anim.advance(delta)
	anim.seek(clampf(at, 0.0, anim.get_animation(clip).length - 0.005), true)


## Tiếng, bụi theo thời gian trạng thái (model này không có mốc trong clip)
func _clip_events() -> void:
	var dt := get_physics_process_delta_time()
	if state == State.CHASE and Vector2(velocity.x, velocity.z).length() > 0.8:
		_step_t -= dt
		if _step_t <= 0.0:
			_step_t = 0.34
			fx.puff(_foot(&"Truoc3P" if randf() < 0.5 else &"Truoc3T"), 0.7, Vector3.ZERO, 0.6, 0.4)
			Sfx.play_3d(&"footstep_stone", global_position, -9.0, 0.08, 0.72)
	elif state == State.CHASE and _turning():
		_step_t -= dt
		if _step_t <= 0.0:
			_step_t = 0.26
			fx.puff(_foot(&"Truoc3P" if randf() < 0.5 else &"Sau3T"), 0.6, Vector3.ZERO, 0.5, 0.32)
			Sfx.play_3d(&"footstep_stone", global_position, -12.0, 0.08, 0.8)
	if state != State.STUN:
		_beat_t = 0.0
		return
	_beat_t -= dt
	if _beat_t <= 0.0:
		_beat_t = 0.86
		fx.beat()
		Sfx.play_3d(&"heartbeat", global_position, -2.0, 0.0, 0.9)


func _turning() -> bool:
	return anim != null and anim.current_animation == &"vo/Turn"


## Khuỵu xuống rồi chìm vào cát
func _purify_model(_hit_dir: Vector3) -> void:
	set_tint(Color.WHITE, 0.0)
	velocity = Vector3.ZERO
	on_death_cleanup()
	_stars.stop()
	fx.set_glow(1.0, 8.0)
	if anim:
		anim.speed_scale = 1.0
		anim.play(&"Death", 0.12)
	Sfx.play_3d(&"roar_pharaoh", global_position, -2.0, 0.03, 0.95)
	var g := global_position + Vector3.UP * 0.05
	var tw := create_tween()
	var at := func(t: float, f: Callable) -> void: tw.parallel().tween_callback(f).set_delay(t)
	tw.tween_interval(0.01)
	at.call(0.95, func() -> void:
		fx.puff(g, 3.0, Vector3.ZERO, 1.0, 0.65)
		fx.chips(g + Vector3.UP * 1.4, Fx.AMBER, 16, 0.2)
		Sfx.play_3d(&"hammer_slam", global_position, -4.0, 0.05, 0.75)
		shake_camera(0.18)
		fx.set_glow(0.0, 1.3))
	for i in 6:
		at.call(2.1 + i * 0.16, func() -> void:
			var a := randf() * TAU
			fx.puff(g + Vector3(cos(a), 0, sin(a)) * randf_range(0.4, 1.9), 2.3, Vector3.ZERO, 1.0, 0.6))
	tw.parallel().tween_property(body_pivot, "position:y", -4.2, 1.2).set_delay(2.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_interval(0.9)
	tw.chain().tween_callback(func() -> void:
		purified.emit(self)
		queue_free())
