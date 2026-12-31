@tool
class_name DesertSandSphinx
extends DesertSkullBeast

## Nhân Sư (31/12/2026) – tinh anh thứ hai map Sa mạc, dạy NÉ (Quạt đã là bài của tinh anh thứ nhất – ở đây không cần).
## NHỊP lặp mãi: giơ cánh → đập ra ba sóng cát, TỪNG SÓNG MỘT (`WAVES`), Foxy nhảy qua từng sóng → khuỵu xuống thở dốc `exposed_time`
## giây, lúc này đánh vũ khí gì cũng mất máu → gượng dậy, làm lại. Đang đánh thì thân nó chặn mọi đòn, không gì xô đẩy được.
## Kế thừa `DesertSkullBeast` để dùng chung phần chặn đòn, lộ lõi, đứng giữa sân, hiệu ứng; bỏ khối cát ném và luật quạt phản.
## Thanh máu liền như quái thường. Model `winged_sphinx.glb` không có clip báo đòn / choáng → cắt từ clip có sẵn (`_anim_update`).
## Bản boss nhiều chiêu của cùng model: `desert_winged_sphinx.gd` (sân thử riêng), không dùng ở đây.

const WAVES := [0.06, 1.56, 3.06]      # đập cánh lúc nào (giây, tính từ khi bắt đầu đánh)
const TIRED_AT := 4.2                  # sau sóng cuối bấy lâu thì khuỵu
const LOCK := 0.3                      # khóa hướng trước nhát đập
const GUIDE := "desert.guide_sand_wave"
const GUIDE_GAP := 3.3                 # sóng cách Foxy bấy nhiêu mét thì hướng dẫn mở
const FLAP := 0.80           # Attack_WingSandWave: hai cánh giơ hết cỡ, sắp đập xuống
const PAWS := {&"Truoc3P": &"FrontPaw.R", &"Truoc3T": &"FrontPaw.L", &"Sau3P": &"BackPaw.R", &"Sau3T": &"BackPaw.L"}

var crests: Array[SandCrest] = []
var dodged := 0                # đã né được mấy sóng (bài kiểm tra đọc)
var _told := false
var _wave := 0
var _guide_mark: Node3D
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
		w.on_hit = func() -> void: hurt_player(damage)
		w.on_puff = func(at: Vector3, dir: Vector3) -> void: fx.puff(at, 1.0, dir * 3.0, 0.5, 0.34)
		visual.add_child(w)
		crests.append(w)
	_guide_mark = Node3D.new()
	_guide_mark.top_level = true
	add_child(_guide_mark)


func _attack_start() -> void:
	super()
	_wave = 0


func _attack_update(_delta: float) -> Vector3:
	velocity.x = 0.0
	velocity.z = 0.0
	if _wave < WAVES.size():
		if _state_time < float(WAVES[_wave]) - LOCK and _state_time > (float(WAVES[_wave - 1]) + 0.35 if _wave > 0 else 0.0):
			face(_to_player())
		if _state_time >= WAVES[_wave]:
			_flap()
	elif _state_time >= TIRED_AT:
		_open_up()
	return Vector3.ZERO


func _flap() -> void:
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
	if g > GUIDE_GAP or g < 1.2:
		return
	var dm := get_node_or_null("/root/DialogueManager")
	if dm == null or not dm.call("is_active"):
		return
	var to := (f.global_position - w.global_position) * Vector3(1, 0, 1)
	_guide_mark.global_position = w.global_position + to.normalized() * w.radius + Vector3.UP * 0.4
	_told = dm.call("guide_now", GUIDE, _guide_mark, 2.0)


func sand_back(_dir: Vector3) -> void:
	pass


func on_death_cleanup() -> void:
	for w in crests:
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
			_hold_pose(&"Attack_WingSandWave", _flap_pose())
		State.STUN:                          # khuỵu xuống, thở dốc, gần hết giờ thì gượng dậy
			var down := smoothstep(0.0, 0.4, _state_time) * (1.0 - smoothstep(CLOSE_AT, exposed_time, _state_time))
			_hold_pose(&"Death", lerpf(0.35, 1.15, down) + 0.045 * sin(_state_time * 3.6) * down)
		_:
			var clip := &"Run" if speed > 0.4 else &"Idle"
			anim.speed_scale = clampf(speed / 4.5, 0.55, 1.2) if clip == &"Run" else 1.0
			if anim.current_animation != clip:
				anim.play(clip, 0.2)


## Vừa đập xong thì phát nốt nhát đập, rồi lại giơ cánh cho kịp nhát sau
func _flap_pose() -> float:
	var since := _state_time - float(WAVES[_wave - 1]) if _wave > 0 else -float(WAVES[0])
	if _wave >= WAVES.size() or since < 0.85:
		return FLAP + maxf(since, 0.0)
	return clampf(FLAP - (float(WAVES[_wave]) - _state_time), 0.12, FLAP)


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
	if _beat_t <= 0.0 and _state_time < CLOSE_AT:
		_beat_t = 0.86
		fx.beat()
		Sfx.play_3d(&"heartbeat", global_position, 0.0, 0.0, 0.9)
	if not _rose and _state_time >= CLOSE_AT:          # gượng dậy: sắp thủ lại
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
