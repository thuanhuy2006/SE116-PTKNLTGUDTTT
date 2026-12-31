@tool
class_name DesertSandSphinx
extends DesertSkullBeast

## Nhân Sư (31/12/2026) – tinh anh thứ hai map Sa mạc: tập NHẢY NÉ, rồi phản công vào CÁNH.
## NHỊP lặp mãi: giơ cánh → đập ra ba sóng cát, TỪNG SÓNG MỘT (`WAVES`), Foxy nhảy qua → khuỵu xuống thở dốc `TIRED_TIME` giây rồi làm lại.
## CÁNH HỨNG GIÓ: đập xong mỗi sóng, hai cánh còn xòe khựng một lúc (`sail_open()`). Chỉ lúc đó Quạt mới đẩy được nó: cánh hứng gió như
## cánh buồm, nó trượt dài; trúng cột đá quanh sân (group `PILLARS`) thì khuỵu ngay và lâu hơn (`SLAM_TIME`), bỏ luôn các sóng còn lại.
## Trượt hụt cột thì nó ghì lại rồi đánh tiếp. Không dùng Quạt vẫn hạ được, chỉ lâu hơn.
## LÊN TƯỜNG (hai lần cả trận, máu còn 2/3 và 1/3 – `WALL_AT`): nó bay lên bệ trên đỉnh tường bắc (group `PERCH`) rồi thổi BA lần xuống sân,
## mỗi lần một tia sóng cát hình quạt nhỏ nhắm đúng chỗ Foxy đang đứng; hết thì nó đáp xuống giữa sân, thở dốc cho đánh. Trên tường không gì chạm
## được nó. Lần hai khó hơn: mỗi lần HAI tia ra cùng lúc, mỗi cánh một tia, từ hai bên tường chụm vào chỗ Foxy.
## Chỉ lúc khuỵu mới mất máu, đánh vũ khí gì cũng được; ngoài lúc đó thân nó chặn mọi đòn.
## Kế thừa `DesertSkullBeast` để dùng chung phần chặn đòn, lộ lõi, đứng giữa sân, hiệu ứng; bỏ khối cát ném và luật quạt phản.
## Thanh máu liền như quái thường. Model `winged_sphinx.glb` không có clip báo đòn / choáng → cắt từ clip có sẵn (`_anim_update`).
## Bản boss nhiều chiêu của cùng model: `desert_winged_sphinx.gd` (sân thử riêng), không dùng ở đây.

const WAVES := [0.06, 2.46, 4.86]      # đập cánh lúc nào (giây, tính từ khi bắt đầu đánh)
const TIRED_AT := 6.9                  # sau sóng cuối bấy lâu thì khuỵu
const TIRED_TIME := 3.6                # tự khuỵu vì mệt
const SLAM_TIME := 6.0                 # bị quạt đập vào cột
const SLAM_DAMAGE := 30.0
const PILLARS := &"wing_pillar"
const SAIL := Vector2(0.28, 1.80)      # cánh xòe từ lúc nào tới lúc nào sau nhát đập (giây)
const SAIL_POSE := 1.10                # Attack_WingSandWave: hai cánh dang rộng nhất
const SLIDE_SPEED := 14.0
const SLIDE_BRAKE := 10.0
const SLIDE_FAR := 8.8                 # không trượt xa giữa sân quá bấy nhiêu mét (khỏi lọt vào bão)
const AIM_HELP := 10.0                 # hướng quạt lệch cột không quá bấy nhiêu độ thì bẻ vào cột
const AIM_LESSON := 62.0               # lần hướng dẫn: đứng góc nào quạt cũng trúng một cột
const GUIDE_WING := "desert.guide_wing_wind"
const LOCK := 0.3                      # khóa hướng trước nhát đập
const GUIDE := "desert.guide_sand_wave"
const PERCH := &"sphinx_perch"
const WALL_AT := [2.0 / 3.0, 1.0 / 3.0]        # máu còn bấy nhiêu phần thì bay lên tường
## mỗi lần lên tường: [tốc độ sóng (m/s), [lúc thổi (giây, từ khi đáp lên tường), số tia], …]
const WALL_ROUNDS := [
	[9.0, [1.1, 1], [2.9, 1], [4.7, 1]],
	[9.5, [1.0, 2], [2.8, 2], [4.6, 2]]]
const WALL_SIDE := 7.2                 # hai tia: mỗi tia mọc ở chân tường, lệch sang mỗi bên bấy nhiêu mét
const WALL_DROP := 0.22                # cát đổ từ đỉnh tường xuống chân tường rồi mới thành sóng
const WALL_REACH := 21.0
const FAN_WALL := 0.21                 # nửa góc hình quạt (rad): cách tường 12 m thì sóng rộng ~5 m
const FAN := 0.36                      # nửa góc sóng đập dưới sân: cách 5 m thì rộng ~3,6 m
const WALL_ZOOM := 1.70                # camera lùi ra và nhìn cố định vào giữa tường với sân, để thấy cả nó lẫn Foxy
const WALL_VIEW := 0.50                # chỗ camera nhìn: từ tường về phía giữa sân bấy nhiêu phần
const RISE := Vector2(0.55, 1.15)      # gượng dậy · bay lên
const DIVE := 0.95
const WALL_TIRED := 4.4                # đáp xuống thì thở dốc bấy lâu
const GUIDE_GAP := 3.3                 # sóng cách Foxy bấy nhiêu mét thì hướng dẫn mở
const FLAP := 0.80           # Attack_WingSandWave: hai cánh giơ hết cỡ, sắp đập xuống
const PAWS := {&"Truoc3P": &"FrontPaw.R", &"Truoc3T": &"FrontPaw.L", &"Sau3P": &"BackPaw.R", &"Sau3T": &"BackPaw.L"}

var crests: Array[SandCrest] = []
var dodged := 0                # đã né được mấy sóng (bài kiểm tra đọc)
var _told := false
var _wave := 0
var slams := 0                 # bị quạt đập vào cột mấy lần (bài kiểm tra đọc)
var _slide := Vector3.ZERO     # đang bị gió đẩy trượt
var _blown := false            # lần xòe cánh này đã ăn một nhát gió
var _wing_told := false
var _missed := 0               # số lần cánh xòe mà Foxy chưa quạt
var _wing_hold := 0.0          # vừa hướng dẫn xong: giữ cánh xòe thêm cho kịp quạt
var _trail_t := 0.0
var _guide_mark: Node3D
var wall_rounds := 0           # đã lên tường mấy lần (bài kiểm tra đọc)
var wall_dodged := 0
var _wall := 0                 # 0 dưới sân · 1 bay lên · 2 trên tường · 3 bay xuống
var _wall_t := 0.0
var _wall_i := 0
var _wall_crests: Array[SandCrest] = []
var _shots: Array[Vector2] = []    # các tia đang chờ thành sóng: [còn bấy nhiêu giây, lệch sang bên (m)]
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
	max_hp = 720.0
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
	for i in 6:
		var w := SandCrest.new()
		w.name = "SongTuong_%d" % (i + 1)
		w.half_angle = FAN_WALL
		w.narrow = true
		w.tail = 6.5
		w.start = 0.9
		w.reach = WALL_REACH
		w.on_hit = func() -> void: hurt_player(damage)
		w.on_puff = func(at: Vector3, dir: Vector3) -> void: fx.puff(at, 1.0, dir * 3.0, 0.5, 0.34)
		visual.add_child(w)
		_wall_crests.append(w)
	_guide_mark = Node3D.new()
	_guide_mark.top_level = true
	add_child(_guide_mark)


func _attack_start() -> void:
	super()
	_wave = 0
	_slide = Vector3.ZERO
	_blown = false


func _attack_update(delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if _wall > 0:
		_wall_update(delta)
		return Vector3.ZERO
	if _slide != Vector3.ZERO:
		_state_time -= delta            # đang trượt thì chưa tính giờ sóng sau
		_slide_update(delta)
		return Vector3.ZERO
	if _wing_hold > 0.0 and sail_open():
		_wing_hold -= delta
		_state_time -= delta
	if _wave < WAVES.size():
		if _state_time < float(WAVES[_wave]) - LOCK and _state_time > (float(WAVES[_wave - 1]) + SAIL.y if _wave > 0 else 0.0):
			face(_to_player())
		if _state_time >= WAVES[_wave]:
			_flap()
	elif _state_time >= TIRED_AT:
		exposed_time = TIRED_TIME
		_open_up()
	return Vector3.ZERO


# ------------------------------------------------------------------ cánh hứng gió

## Vừa đập sóng xong, hai cánh còn dang rộng: gió Quạt đẩy được nó
func sail_open() -> bool:
	if state != State.ATTACK or _wall > 0 or _wave == 0 or _blown:
		return false
	var since := _state_time - float(WAVES[_wave - 1])
	return since >= SAIL.x and since <= SAIL.y


func weapon_react(kind: StringName, vel: Vector3, stun_hint := 0.0) -> bool:
	if _wall > 0:
		return true
	if kind == &"fan_push" and active and sail_open():
		_catch_wind((vel * Vector3(1, 0, 1)).normalized())
		return true
	if _slide != Vector3.ZERO:
		return true
	return super(kind, vel, stun_hint)


func _catch_wind(dir: Vector3) -> void:
	if dir == Vector3.ZERO:
		return
	_blown = true
	_missed = 0
	var help := deg_to_rad(AIM_LESSON if _wing_hold > 0.0 else AIM_HELP)
	_wing_hold = 0.0
	var best := help
	var aim := dir
	for p: Node3D in get_tree().get_nodes_in_group(PILLARS):
		var to := (p.global_position - global_position) * Vector3(1, 0, 1)
		if to.length() < SLIDE_FAR + 3.5 and dir.angle_to(to) < best:
			best = dir.angle_to(to)
			aim = to.normalized()
	_slide = aim * SLIDE_SPEED
	_trail_t = 0.0
	fx.puff(global_position + Vector3.UP * 0.1, 2.4, aim * 5.0, 0.7, 0.6)
	Sfx.play_3d(&"fan_wind_wave", global_position, 1.0, 0.05, 1.05)
	Sfx.play_3d(&"roar_pharaoh", global_position, -7.0, 0.05, 1.5)


func _slide_update(delta: float) -> void:
	velocity.x = _slide.x
	velocity.z = _slide.z
	_trail_t -= delta
	if _trail_t <= 0.0:
		_trail_t = 0.07
		fx.puff(global_position + Vector3.UP * 0.05, 1.3, -_slide * 0.12, 0.6, 0.5)
	for p: Node3D in get_tree().get_nodes_in_group(PILLARS):
		var to := (p.global_position - global_position) * Vector3(1, 0, 1)
		if to.length() < scaled_radius() + 1.15 and to.dot(_slide) > 0.0:
			_slam(to.normalized())
			return
	_slide = _slide.move_toward(Vector3.ZERO, SLIDE_BRAKE * delta)
	var out := (global_position - home) * Vector3(1, 0, 1)
	if _slide.length() < 2.5 or (out.length() > SLIDE_FAR and out.dot(_slide) > 0.0) or (is_on_wall() and _trail_t < 0.03):
		_slide_end()


## Trượt hụt cột: ghì chân lại, lấy lại đà rồi đánh nốt các sóng còn lại
func _slide_end() -> void:
	_slide = Vector3.ZERO
	_brace_fx(-forward())
	_state_time = float(WAVES[_wave]) - 0.9 if _wave < WAVES.size() else TIRED_AT - 0.5


func _slam(dir: Vector3) -> void:
	_slide = Vector3.ZERO
	velocity = Vector3.ZERO
	slams += 1
	var at := global_position + dir * scaled_radius() + Vector3.UP * 1.3
	fx.chips(at, Fx.STONE, 18, 0.2)
	fx.puff(at - Vector3.UP * 1.1, 2.8, -dir * 2.0, 0.9, 0.6)
	shake_camera(0.26)
	Sfx.play_3d(&"hammer_slam", global_position, -1.0, 0.05, 0.95)
	Sfx.play_3d(&"stone_break", global_position, -1.0, 0.05, 0.72)
	Sfx.play_3d(&"bell_chime", global_position, -7.0, 0.04, 1.75)
	exposed_time = SLAM_TIME
	_open_up()
	if show_damage_numbers:
		get_tree().call_group("hud", "pop_text", global_position + Vector3.UP * (scaled_height() + 1.25), "CHOÁNG!", Color(1.0, 0.82, 0.18), 27, true)
	take_hit(SLAM_DAMAGE, dir)


## Quạt trúng lúc cánh đang hứng gió thì không kêu leng keng như trúng giáp
func damage_multiplier(hit_dir: Vector3) -> float:
	if player_weapon() == W_FAN and (_slide != Vector3.ZERO or sail_open()):
		return 0.0
	return super(hit_dir)


# ------------------------------------------------------------------ lên tường bắc thổi sóng

## Đang ở trên tường hoặc đang bay: không gì chạm được nó
func on_wall() -> bool:
	return _wall > 0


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
	_slide = Vector3.ZERO
	_wall = 1
	_wall_t = 0.0
	_wall_i = 0
	_shots.clear()
	_from = global_position
	_layers = Vector2i(collision_mask, _hurt_area.collision_layer)
	collision_mask = 0
	_hurt_area.collision_layer = 0
	remove_from_group("enemy")                  # vũ khí thôi tự nhắm vào nó
	var out := (home - _perch.global_position) * Vector3(1, 0, 1)
	for w in _wall_crests:
		w.speed = WALL_ROUNDS[wall_rounds - 1][0]
	face(-out)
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
			var plan: Array = WALL_ROUNDS[wall_rounds - 1]
			for i in range(_shots.size() - 1, -1, -1):
				_shots[i].x -= delta
				if _shots[i].x <= 0.0:
					_wall_wave(out, _shots[i].y)
					_shots.remove_at(i)
			face(_wall_aim(out, _wall_foot()))
			if _wall_i < plan.size() - 1:
				var next: Array = plan[_wall_i + 1]
				if _wall_t >= float(next[0]):
					_wall_i += 1
					_wall_flap(out, int(next[1]) > 1)
					for q in int(next[1]):
						_shots.append(Vector2(WALL_DROP, 0.0 if int(next[1]) == 1 else WALL_SIDE * (2 * q - 1)))
			elif _shots.is_empty() and not _wall_crests.any(func(w: SandCrest) -> bool: return w.live and w.gap_to(_player.global_position if _player else home) > -1.5):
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
	exposed_time = WALL_TIRED
	_open_up()


## Một nhát đập cánh trên tường: cát dồn sau tường đổ ào qua mặt tường, thành sóng ở chân tường
func _wall_flap(out: Vector3, two: bool) -> void:
	var side := out.cross(Vector3.UP)
	for x: float in ([-8.0, -6.6, -5.0, 5.0, 6.6, 8.0] if two else [-2.0, -0.7, 0.7, 2.0]):
		fx.puff(global_position + side * x + out * 1.5 + Vector3.UP * (0.2 - 0.35 * maxf(absf(x) - 4.0, 0.0)), 2.2, out * 1.6 + Vector3.DOWN * 4.5, 0.75, 0.62)
	fx.ring(global_position + out * 1.3 + Vector3.UP * 1.2, out, 2.4, Color(1.0, 0.88, 0.62, 0.8), 0.24)
	Sfx.play_3d(&"fan_wind_wave", global_position, 2.0, 0.05, 0.68)
	shake_camera(0.14)


func _wall_wave(out: Vector3, side := 0.0) -> void:
	var foot := _wall_foot() + out.cross(Vector3.UP) * side
	var aim := _wall_aim(out, foot)
	for w in _wall_crests:
		if not w.live:
			w.launch(foot, aim)
			fx.puff(foot + aim * 1.0, 1.7, aim * 4.0, 0.6, 0.6)
			Sfx.play_3d(&"hammer_shockwave", foot, -5.0, 0.05, 1.1)
			return


## Chân tường ngay dưới chỗ nó đứng: sóng cát mọc ra từ đây
func _wall_foot() -> Vector3:
	var out := ((home - _perch.global_position) * Vector3(1, 0, 1)).normalized()
	var at := _perch.global_position + out * 1.5
	at.y = home.y
	return at


## Từ chân tường tới đúng chỗ Foxy đang đứng (không thổi ngược vào mặt tường)
func _wall_aim(out: Vector3, foot: Vector3) -> Vector3:
	if _player == null:
		return out
	var to := (_player.global_position - foot) * Vector3(1, 0, 1)
	if to.length() < 0.6:
		return out
	return out.rotated(Vector3.UP, clampf(out.signed_angle_to(to, Vector3.UP), -1.3, 1.3))


func _exit_tree() -> void:
	if _wall in [1, 2] and not Engine.is_editor_hint():
		_zoom(false, 0.5)


func _flap() -> void:
	if _wave > 0 and not _blown:
		_missed += 1
	_blown = false
	crests[_wave].launch(global_position, forward())
	_wave += 1
	_fired = true
	_regroup_t = 0.0
	fx.suck(false)
	fx.puff(global_position + forward() * 1.8, 2.4, forward() * 4.0, 0.7, 0.6)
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
	for w in crests:
		if w.passed:
			w.passed = false
			dodged += 1
		if w.live and not _told:
			_teach(w)
	if not _wing_told and dodged > 0 and sail_open():
		_teach_wing()


## Sóng đầu tiên sắp tới chân: game dừng, Destina nhắc một câu – bấm nhảy là Foxy nhảy qua luôn
func _teach(w: SandCrest) -> void:
	var f := _player as Foxy3D
	if f == null or not f.is_on_floor():
		return
	var g := w.gap_to(f.global_position)
	if g > GUIDE_GAP or g < 1.2:
		return
	var dm := get_node_or_null("/root/DialogueManager")
	if dm == null or not dm.call("is_active"):
		return
	var to := (f.global_position - w.global_position) * Vector3(1, 0, 1)
	_guide_mark.global_position = w.global_position + to.normalized() * w.radius + Vector3.UP * 0.4
	_told = dm.call("guide_now", GUIDE, _guide_mark, 2.0)


## Đã nhảy được sóng, cánh nó đang xòe và Foxy tới gần: dừng lại dạy quạt nó vào cột. Bỏ lỡ hai lần thì nhắc dù đứng xa
func _teach_wing() -> void:
	var f := _player as Foxy3D
	if f == null or not f.is_on_floor():
		return
	var to := (global_position - f.global_position) * Vector3(1, 0, 1)
	if to.length() > (3.6 if _missed < 2 else 9.0):
		return
	var dm := get_node_or_null("/root/DialogueManager")
	if dm == null or not dm.call("is_active"):
		return
	_guide_mark.global_position = global_position + Vector3.UP * 1.4
	if not dm.call("guide_now", GUIDE_WING, _guide_mark, 2.8):
		return
	_wing_told = true
	_wing_hold = 2.6
	if f.current_weapon != Foxy3D.WEAPON_FAN:
		f.switch_weapon(Foxy3D.WEAPON_FAN)
	f.velocity = Vector3.ZERO
	f.face_direction(to.normalized(), true)


func sand_back(_dir: Vector3) -> void:
	pass


func on_death_cleanup() -> void:
	for w in crests + _wall_crests:
		w.stop()


func _anim_update(delta: float, speed: float) -> void:
	var k := minf(delta * 10.0, 1.0)
	body_pivot.position = body_pivot.position.lerp(Vector3.ZERO, k)
	body_pivot.rotation = body_pivot.rotation.lerp(Vector3.ZERO, k)
	if anim == null or state == State.DEAD:
		return
	match state:
		State.WINDUP:
			_hold_pose(&"Attack_WingSandWave", FLAP * clampf(_state_time / maxf(windup_time, 0.1), 0.0, 1.0))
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


## Đập xong thì dang cánh khựng lại hứng gió (rung nhẹ), rồi cụp xuống và giơ lên cho kịp nhát sau
func _flap_pose() -> float:
	if _slide != Vector3.ZERO:
		return SAIL_POSE + 0.05 * sin(Time.get_ticks_msec() * 0.03)
	var since := _state_time - float(WAVES[_wave - 1]) if _wave > 0 else -float(WAVES[0])
	var lift := FLAP - (float(WAVES[_wave]) - _state_time) if _wave < WAVES.size() else -1.0
	if _wave == 0 or lift > 0.30:
		return clampf(lift, 0.12, FLAP)
	if since < 0.3:
		return FLAP + maxf(since, 0.0)
	if since < SAIL.y:
		return SAIL_POSE + 0.035 * sin(since * 16.0)
	return minf(SAIL_POSE + (since - SAIL.y) * 2.4, 1.85)


func _wall_pose() -> float:
	if _wall == 1:
		return 0.72 + 0.44 * sin((_wall_t - RISE.x) * 13.0)          # vỗ cánh
	if _wall == 3:
		return SAIL_POSE + 0.06 * sin(_wall_t * 18.0)                 # dang cánh lượn xuống
	var plan: Array = WALL_ROUNDS[wall_rounds - 1]
	var since := _wall_t - float(plan[_wall_i][0]) if _wall_i > 0 else 9.0
	var lift := FLAP - (float(plan[_wall_i + 1][0]) - _wall_t) if _wall_i < plan.size() - 1 else -1.0
	if since < 0.45:
		return FLAP + since
	return maxf(lift, 0.12) if lift > 0.05 or _wall_i == 0 else minf(1.25 + (since - 0.45) * 1.8, 1.85)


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
