@tool
class_name DesertSandSphinx
extends DesertSkullBeast

## Nhân Sư (31/12/2026) – tinh anh thứ hai map Sa mạc: tập NHẢY NÉ.
## CHÀO SÂN: lúc đầu nó đứng sẵn trên tường bắc. Foxy vừa bước tới cửa sân (`GREET` m) là nó thổi ngay một sóng xuống – sóng này dạy nhảy (popup
## của Destina, `_teach`; lần đầu camera lia tới nó lúc quạt rồi theo sóng lia về Foxy) – rồi lao xuống giữa sân, vào trận. Foxy bỏ đi xa thì nó lại lên tường chờ.
## NHỊP lặp mãi: giơ cánh → đập ra ba sóng cát, TỪNG SÓNG MỘT (`WAVES`), Foxy nhảy qua → khuỵu xuống thở dốc `TIRED_TIME` giây rồi làm lại.
## LÊN TƯỜNG (hai lần cả trận, máu còn 2/3 và 1/3 – `WALL_AT`): nó bay lên bệ trên đỉnh tường bắc (group `PERCH`) rồi thổi BA lần xuống sân,
## mỗi lần một sóng dài vừa bề ngang nền sân, quét từ tường tới cửa: chỉ nhảy (hoặc lướt) qua được, không bước sang bên né như sóng hình quạt dưới
## sân. Hết thì nó đáp xuống giữa sân, thở dốc cho đánh. Trên tường không gì chạm được nó. Lần hai khó hơn: sóng nhanh hơn, dồn dập hơn.
## Chỉ lúc khuỵu mới mất máu, đánh vũ khí gì cũng được; ngoài lúc đó thân nó chặn mọi đòn.
## Kế thừa `DesertSkullBeast` để dùng chung phần chặn đòn, lộ lõi, đứng giữa sân, hiệu ứng; bỏ khối cát ném và luật quạt phản.
## Thanh máu liền như quái thường. Model `winged_sphinx.glb` không có clip báo đòn / choáng → cắt từ clip có sẵn (`_anim_update`).
## Bản boss nhiều chiêu của cùng model: `desert_winged_sphinx.gd` (sân thử riêng), không dùng ở đây.

const WAVES := [0.06, 1.86, 3.66]      # đập cánh lúc nào (giây, tính từ khi bắt đầu đánh)
const TIRED_AT := 5.4                  # sau sóng cuối bấy lâu thì khuỵu
const TIRED_TIME := 3.6                # tự khuỵu vì mệt
const SPREAD := 1.10                   # Attack_WingSandWave: hai cánh dang rộng nhất
const LOCK := 0.3                      # khóa hướng trước nhát đập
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
const FAN := 0.36                      # nửa góc sóng đập dưới sân: cách 5 m thì rộng ~3,6 m
const WALL_ZOOM := 1.70                # camera lùi ra và nhìn cố định vào giữa tường với sân, để thấy cả nó lẫn Foxy
const WALL_VIEW := 0.50                # chỗ camera nhìn: từ tường về phía giữa sân bấy nhiêu phần
const RISE := Vector2(0.55, 1.15)      # gượng dậy · bay lên
const DIVE := 0.95
const WALL_TIRED := 4.4                # đáp xuống thì thở dốc bấy lâu
const GUIDE_GAP := 3.3                 # sóng cách Foxy bấy nhiêu mét thì hướng dẫn mở
const GREET_GAP := 4.2                 # sóng chào: mở ngay lúc camera vừa về tới Foxy
# Attack_WingSandWave: hai cánh giơ hết cỡ · hai cánh vừa quật xuống sát đất (đúng lúc này sóng mới ra)
const RAISED := 0.74
const SLAM := 0.95
# trước nhát đập: bắt đầu giơ cánh · giơ hết cỡ, khựng lại · quật xuống (giây)
const LIFT_T := 0.78
const HOLD_T := 0.28
const STRIKE_T := 0.10
const PAWS := {&"Truoc3P": &"FrontPaw.R", &"Truoc3T": &"FrontPaw.L", &"Sau3P": &"BackPaw.R", &"Sau3T": &"BackPaw.L"}

var crests: Array[SandCrest] = []
var dodged := 0                # đã né được mấy sóng (bài kiểm tra đọc)
var _told := false
var _wave := 0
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
var _rose := false


func _init() -> void:
	super()
	display_name = "Nhân Sư"
	model_path = "res://assets/models/enemies/desert/winged_sphinx/winged_sphinx.glb"
	model_scale = 1.55
	three_bars = false
	max_hp = 300.0
	damage = 14
	exposed_mult = 1.5
	attack_range = 13.0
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
		for c in [&"Idle", &"Run"]:
			anim.get_animation(c).loop_mode = Animation.LOOP_LINEAR
	_add_head_shape()


func _on_head(_p: Vector3) -> Vector3:
	return _sk.global_transform * _sk.get_bone_global_pose(_head).origin


func _core_pos() -> Vector3:
	return _sk.global_transform * _sk.get_bone_global_pose(_chest).origin + Vector3.UP * 0.35


func _foot(n: StringName) -> Vector3:
	return super(PAWS.get(n, n))


## Cát bị hút vào giữa hai cánh lúc lấy đà
func _mouth() -> Vector3:
	return global_position + (forward() * 1.8 + Vector3.UP * 1.3) * total_scale()


func attack_anim_time() -> float:
	return TIRED_AT


func _build_attack() -> void:
	for i in WAVES.size():
		var w := SandCrest.new()
		w.name = "SongCat_%d" % (i + 1)
		w.half_angle = FAN
		w.narrow = true
		w.tail = 4.5
		w.on_hit = func() -> void: hurt_player(damage)
		w.on_puff = func(at: Vector3, dir: Vector3) -> void: fx.puff(at, 1.0, dir * 3.0, 0.5, 0.34)
		visual.add_child(w)
		crests.append(w)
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
	return crests + _wall_crests


func _attack_start() -> void:
	super()
	_wave = 0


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


func _attack_update(delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if _wall > 0:
		_wall_update(delta)
		return Vector3.ZERO
	if _wave < WAVES.size():
		if _state_time < float(WAVES[_wave]) - LOCK:
			face(_to_player())
		if _state_time >= WAVES[_wave]:
			_flap()
	elif _state_time >= TIRED_AT:
		exposed_time = TIRED_TIME
		_open_up()
	return Vector3.ZERO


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
	if _wall > 0:
		return
	if _exposed and state == State.STUN and wall_rounds < WALL_AT.size() and _find_perch():
		var stop: float = max_hp * float(WALL_AT[wall_rounds])
		var mult := maxf(exposed_mult, _mechanic_bonus())
		if hp - amount * mult <= stop:
			super(maxf(hp - stop, 0.0) / mult, hit_dir)
			if state != State.DEAD:
				hp = stop
				_update_bar()
				_wall_start()
			return
	super(amount, hit_dir)


func _find_perch() -> Node3D:
	if _perch == null or not is_instance_valid(_perch):
		_perch = null
		for p: Node3D in get_tree().get_nodes_in_group(PERCH):
			if p.global_position.distance_to(home) < 25.0:
				_perch = p
	return _perch


func _wall_start() -> void:
	wall_rounds += 1
	_set_state(State.ATTACK)
	for w in crests:
		w.stop()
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
		_attack_cd = 0.7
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


func _flap() -> void:
	crests[_wave].launch(global_position, forward())
	_wave += 1
	_fired = true
	_regroup_t = 0.0
	fx.suck(false)
	var side := forward().cross(Vector3.UP)
	for x: float in [-2.2, 0.0, 2.2]:            # bụi bốc lên dưới hai đầu cánh và trước ngực
		fx.puff(global_position + forward() * (1.9 - 0.25 * absf(x)) + side * x, 2.0, forward() * 4.0 + side * x * 0.6, 0.7, 0.55)
	fx.ring(global_position + forward() * 1.4 + Vector3.UP * 0.8, forward(), 2.2, Color(1.0, 0.88, 0.62, 0.8), 0.24)
	Sfx.play_3d(&"fan_wind_wave", global_position, 1.0, 0.05, 0.72)
	Sfx.play_3d(&"hammer_shockwave", global_position, -7.0, 0.05, 1.2)
	shake_camera(0.12)


func _physics_process(delta: float) -> void:
	super(delta)
	if Engine.is_editor_hint() or _asleep or not active:
		return
	for w in _wall_crests:
		if w.passed:
			w.passed = false
			wall_dodged += 1
		if w.live and not _told:
			_teach(w)
	for w in crests:
		if w.passed:
			w.passed = false
			dodged += 1
		if w.live and not _told:
			_teach(w)


## Sóng đầu tiên sắp tới chân: game dừng, Destina nhắc một câu – bấm nhảy là Foxy nhảy qua luôn
func _teach(w: SandCrest) -> void:
	var f := _player as Foxy3D
	if f == null or not f.is_on_floor():
		return
	var g := w.gap_to(f.global_position)
	if g > (GREET_GAP if _greeting else GUIDE_GAP) or g < 1.2:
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


func _anim_update(delta: float, speed: float) -> void:
	var k := minf(delta * 10.0, 1.0)
	body_pivot.position = body_pivot.position.lerp(Vector3.ZERO, k)
	body_pivot.rotation = body_pivot.rotation.lerp(Vector3.ZERO, k)
	if anim == null or state == State.DEAD:
		return
	match state:
		State.WINDUP:
			_hold_pose(&"Attack_WingSandWave", _swing(windup_time - _state_time + float(WAVES[0]), 9.0))
		State.ATTACK:
			if _wall == 1 and _wall_t < RISE.x:                    # đang khuỵu thì gượng dậy
				_hold_pose(&"Death", lerpf(1.15, 0.05, smoothstep(0.0, RISE.x, _wall_t)))
			else:
				_hold_pose(&"Attack_WingSandWave", _wall_pose() if _wall > 0 else _flap_pose())
		State.STUN:                          # khuỵu xuống, thở dốc, gần hết giờ thì gượng dậy
			var down := smoothstep(0.0, 0.4, _state_time) * (1.0 - smoothstep(_rise_at(), exposed_time, _state_time))
			_hold_pose(&"Death", lerpf(0.35, 1.15, down) + 0.045 * sin(_state_time * 3.6) * down)
		_:
			var clip := &"Run" if speed > 0.4 else &"Idle"
			anim.speed_scale = clampf(speed / 4.5, 0.55, 1.2) if clip == &"Run" else 1.0
			if anim.current_animation != clip:
				anim.play(clip, 0.2)


func _rise_at() -> float:
	return exposed_time - 0.88


## Một nhát quạt: thu mình → giơ cánh chậm, khựng lại trên cao → quật nhanh xuống sát đất (sóng ra đúng lúc này) → ghì lại một chút rồi mới thu về.
## `left`: còn mấy giây tới nhát đập kế · `since`: đã đập nhát trước được mấy giây. Trả về chỗ trong clip Attack_WingSandWave
func _swing(left: float, since: float) -> float:
	if left < LIFT_T:
		if left <= STRIKE_T:
			return lerpf(RAISED + 0.02, SLAM, 1.0 - maxf(left, 0.0) / STRIKE_T)
		if left <= HOLD_T:
			return lerpf(RAISED + 0.02, RAISED, (left - STRIKE_T) / (HOLD_T - STRIKE_T))
		return lerpf(RAISED, 0.10, smoothstep(HOLD_T, LIFT_T, left))
	if since < 0.16:
		return SLAM + 0.3 * since
	return minf(SLAM + 0.05 + (since - 0.16) * 1.3, 1.85)


## [còn mấy giây tới nhát đập kế, đã đập nhát trước được mấy giây]
func _swing_clock() -> Vector2:
	if state == State.WINDUP:
		return Vector2(windup_time - _state_time + float(WAVES[0]), 9.0)
	if _wall == 2:
		var plan := _plan()
		return Vector2(float(plan[_wall_i + 1]) - _wall_t if _wall_i < plan.size() - 1 else 9.0, _wall_t - float(plan[_wall_i]) if _wall_i > 0 else 9.0)
	return Vector2(float(WAVES[_wave]) - _state_time if _wave < WAVES.size() else 9.0, _state_time - float(WAVES[_wave - 1]) if _wave > 0 else 9.0)


func _flap_pose() -> float:
	var c := _swing_clock()
	return _swing(c.x, c.y)


## Cả thân theo nhát quạt: chồm lên ngả ra sau lúc giơ cánh, dồn người xuống đất lúc quật. Trên tường thì mạnh hơn hẳn: sóng ở đó lớn gấp mấy lần
func _pose_update(delta: float) -> void:
	if _pose == null:
		return
	if state != State.WINDUP and (state != State.ATTACK or _wall in [1, 3]):
		var s := minf(delta * 12.0, 1.0)
		_pose.rotation = _pose.rotation.lerp(Vector3.ZERO, s)
		_pose.position = _pose.position.lerp(Vector3.ZERO, s)
		_pose.scale = _pose.scale.lerp(Vector3.ONE, s)
		return
	var c := _swing_clock()
	var big := 1.5 if _wall == 2 else 1.0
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


func _wall_pose() -> float:
	if _wall == 1:
		return 0.72 + 0.44 * sin((_wall_t - RISE.x) * 13.0)          # vỗ cánh
	if _wall == 3:
		return SPREAD + 0.06 * sin(_wall_t * 18.0)                 # dang cánh lượn xuống
	return _flap_pose()


func _hold_pose(clip: StringName, at: float) -> void:
	if anim.current_animation != clip:
		anim.play(clip, 0.0)          # không hòa clip: speed_scale gần 0 thì hòa mãi không xong
	anim.speed_scale = 0.0001
	anim.seek(minf(at, anim.get_animation(clip).length - 0.02), true)


## Tiếng, bụi theo thời gian trạng thái (model này không có mốc trong clip)
func _clip_events() -> void:
	var dt := get_physics_process_delta_time()
	if state == State.CHASE and Vector2(velocity.x, velocity.z).length() > 0.8:
		_step_t -= dt
		if _step_t <= 0.0:
			_step_t = 0.34
			fx.puff(_foot(&"Truoc3P" if randf() < 0.5 else &"Truoc3T"), 0.7, Vector3.ZERO, 0.6, 0.4)
			Sfx.play_3d(&"footstep_stone", global_position, -9.0, 0.08, 0.72)
	if state != State.STUN:
		_beat_t = 0.0
		_rose = false
		return
	_beat_t -= dt
	if _beat_t <= 0.0 and _state_time < _rise_at():
		_beat_t = 0.86
		fx.beat()
		Sfx.play_3d(&"heartbeat", global_position, 0.0, 0.0, 0.9)
	if not _rose and _state_time >= _rise_at():          # gượng dậy: sắp thủ lại
		_rose = true
		_regroup_t = 5.0
		_stars.stop()
		fx.set_glow(0.0, 2.0)
		fx.puff(_foot(&"Truoc3P"), 1.3)
		fx.puff(_foot(&"Truoc3T"), 1.3)
		Sfx.play_3d(&"roar_pharaoh", global_position, -6.0, 0.04, 1.3)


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
