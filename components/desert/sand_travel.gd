class_name SandTravel
extends RefCounted

## Đưa Foxy đi bằng cát (map Sa mạc làm lại, 12/2026): bị hút chìm xuống, rơi vào phố ngầm, được cột cát bắn lên mặt đất.
## Hố / giếng (`SandPit`) và bãi lún khu 1 (`SandSinkArena`) dùng chung. Không chỗ nào làm mất máu.

const FADE_COLOR := Color(0.13, 0.09, 0.05)
const DROP_HEIGHT := 5.2          # < 6 m: không tính rơi cao

static var busy := false
## Chuyển động đang tự kéo Foxy (tween) – PHẢI dừng trước khi dời Foxy đi chỗ khác, không thì nhịp cuối của tween
## kéo Foxy về độ cao cũ (rơi xuyên sàn phố ngầm, tùy tốc độ khung hình)
static var motion: Tween


static func foxy_of(tree: SceneTree) -> Foxy3D:
	return tree.get_first_node_in_group("player") as Foxy3D if tree != null else null


static func level_of(n: Node) -> Level:
	while n != null:
		if n is Level:
			return n as Level
		n = n.get_parent()
	return null


## Khóa điều khiển + tự cầm vị trí Foxy (không trọng lực, không trúng đòn)
static func hold(foxy: Foxy3D, on: bool, immune := 4.0) -> void:
	foxy.cinematic_lock = on
	foxy.velocity = Vector3.ZERO
	foxy.set_physics_process(not on)
	if on:
		var h := foxy.get_node_or_null("Health")
		if h:
			h.call("grant_quiet_immunity", immune)
	else:
		foxy.set("_air_top_y", foxy.global_position.y)
		foxy.reset_physics_interpolation()


static func stop_motion() -> void:
	if motion != null and motion.is_valid():
		motion.kill()
	motion = null


static func reset_look(foxy: Foxy3D) -> void:
	var vis := foxy.get_node("VisualRoot") as Node3D
	vis.position = Vector3.ZERO
	vis.rotation.x = 0.0
	vis.rotation.z = 0.0
	vis.scale = Vector3.ONE


## Rơi xuống phố ngầm: màn tối màu cát → Foxy rơi cùng cột cát từ trần xuống `to` → chạm đất tung bụi.
static func drop_to(foxy: Foxy3D, to: Vector3, respawn := Vector3.INF) -> void:
	busy = true
	var host := foxy.get_parent()
	await ScreenFade.fade_out(foxy, 0.38, "", FADE_COLOR)
	stop_motion()
	reset_look(foxy)
	foxy.unlock_camera()
	foxy.global_position = to + Vector3.UP * DROP_HEIGHT
	hold(foxy, false)
	foxy.cinematic_lock = true
	if respawn != Vector3.INF:
		var lv := level_of(host)
		if lv:
			lv.respawn_position = respawn
	host.get_tree().call_group("sand_underground", "refresh")
	foxy.set_camera_zoom(0.62, 0.01)
	var fall := SandFx.falling_column(host, to, DROP_HEIGHT + 4.0, 1.5)
	await host.get_tree().create_timer(0.12).timeout
	if not is_instance_valid(foxy) or not is_instance_valid(host):      # màn bị thay giữa chừng
		busy = false
		return
	ScreenFade.fade_in(foxy, 0.35)
	var t := 0.0
	while not foxy.is_on_floor() and t < 2.0:
		await host.get_tree().physics_frame
		t += foxy.get_physics_process_delta_time()
	if not foxy.is_on_floor():                 # phòng khi kẹt giữa chừng
		foxy.global_position = to + Vector3.UP * 0.05
		foxy.velocity = Vector3.ZERO
	SandFx.puff(host, foxy.global_position, 1.5, 26)
	Sfx.play(&"land", 0.0, 0.05, 0.8)
	foxy.trigger_screen_shake(0.22, 0.25)
	foxy.set_camera_zoom(1.0, 1.1)
	await host.get_tree().create_timer(0.35).timeout
	foxy.cinematic_lock = false
	busy = false
	if is_instance_valid(fall):
		SandFx.stop_column(fall)


## Lốc đưa Foxy từ phố ngầm lên: vọt thẳng lên giữa lốc (không xoay vòng – góp ý "lâu và thừa") → chớp tối → bay ra khỏi miệng giếng
## `rim`, đáp `land`. Cả đoạn khoảng 1,5 s.
static func lift_to(foxy: Foxy3D, center: Vector3, rim: Vector3, land: Vector3) -> void:
	busy = true
	hold(foxy, true, 4.0)
	foxy.animator.play(&"jump", 0.05)
	Sfx.play(&"fan_wind_wave", 0.0, 0.04, 0.9)
	foxy.trigger_screen_shake(0.18, 0.35)
	foxy.lock_camera_to((foxy.get_node("CameraPivot") as Node3D).global_position + Vector3.UP * 1.2)
	var up := foxy.create_tween().set_parallel(true)
	motion = up
	up.tween_property(foxy, "global_position:x", center.x, 0.16)
	up.tween_property(foxy, "global_position:z", center.z, 0.16)
	up.tween_property(foxy, "global_position:y", foxy.global_position.y + 9.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await foxy.get_tree().create_timer(0.3).timeout
	await ScreenFade.fade_out(foxy, 0.16, "", FADE_COLOR)
	stop_motion()
	await _surface(foxy, rim, land)


## Lốc trên mặt đất: vọt thẳng lên giữa lốc rồi vòng xuống bậc trên, camera theo liền. Khoảng 1 s.
static func hop_to(foxy: Foxy3D, center: Vector3, land: Vector3) -> void:
	busy = true
	hold(foxy, true, 3.0)
	foxy.animator.play(&"jump", 0.05)
	Sfx.play(&"fan_wind_wave", 0.0, 0.04, 0.9)
	foxy.trigger_screen_shake(0.16, 0.3)
	var tree := foxy.get_tree()
	var from := foxy.global_position
	var top := Vector3(center.x, maxf(center.y, land.y) + 2.6, center.z)
	const UP := 0.42
	const OVER := 0.58
	var t := 0.0
	while t < UP + OVER:
		t += foxy.get_physics_process_delta_time()
		if t < UP:
			var k := t / UP
			var p := from.lerp(top, k * k)
			var c := smoothstep(0.0, 0.4, k)
			foxy.global_position = Vector3(lerpf(from.x, center.x, c), p.y, lerpf(from.z, center.z, c))
		else:
			var k := clampf((t - UP) / OVER, 0.0, 1.0)
			var p := top.lerp(land, k)
			p.y = lerpf(top.y, land.y, k * k) + 1.1 * 4.0 * k * (1.0 - k) * 0.5
			foxy.global_position = p
			foxy.face_direction((land - center) * Vector3(1, 0, 1), true)
			foxy.animator.play(&"fall")
		await tree.physics_frame
		if not is_instance_valid(foxy):
			busy = false
			return
	foxy.global_position = land
	hold(foxy, false)
	SandFx.puff(foxy.get_parent(), land, 1.2, 18)
	Sfx.play(&"land", 0.0, 0.05, 0.9)
	foxy.trigger_screen_shake(0.14, 0.2)
	busy = false


## Bay vọt khỏi miệng giếng trên mặt đất rồi đáp xuống `land` (màn đang tối)
static func _surface(foxy: Foxy3D, rim: Vector3, land: Vector3) -> void:
	var host := foxy.get_parent()
	var tree := host.get_tree()
	reset_look(foxy)
	foxy.unlock_camera()
	tree.call_group("sand_underground", "refresh")
	foxy.global_position = rim + Vector3.DOWN * 1.0
	foxy.set_camera_zoom(1.5, 0.01)            # lùi xa: thấy cơn bão vừa vượt qua ở sau lưng
	foxy.reset_physics_interpolation()
	tree.call_group("sand_underground", "refresh")
	var col := SandFx.spout(host, rim, 1.6, 5.0, 0.9)
	ScreenFade.fade_in(foxy, 0.16)
	Sfx.play(&"fan_wind_wave", 0.0, 0.04, 0.75)
	SandFx.puff(host, rim, 2.0, 30)
	foxy.trigger_screen_shake(0.28, 0.35)
	# vòng cung: lên cao 4,4 m rồi rơi xuống chỗ đáp
	foxy.face_direction((land - rim) * Vector3(1, 0, 1), true)
	var dur := 0.85
	var t := 0.0
	var a := rim + Vector3.DOWN * 0.6
	while t < dur:
		t += foxy.get_physics_process_delta_time()
		var k := clampf(t / dur, 0.0, 1.0)
		var p := a.lerp(land, smoothstep(0.12, 1.0, k))
		p.y = lerpf(a.y, land.y, k) + 4.0 * 4.4 * k * (1.0 - k)
		foxy.global_position = p
		foxy.animator.play(&"jump" if k < 0.45 else &"fall")
		await tree.physics_frame
	foxy.global_position = land
	hold(foxy, false)
	SandFx.puff(host, land, 1.2, 18)
	Sfx.play(&"land", 0.0, 0.05, 0.9)
	foxy.trigger_screen_shake(0.16, 0.2)
	foxy.set_camera_zoom(1.0, 1.2)
	busy = false
	if is_instance_valid(col):
		SandFx.stop_column(col)


## Đi bộ qua cầu thang đá: bước nốt vài bậc vào cửa → chớp tối → bước ra khỏi cửa bên kia tới chân cầu thang. Khoảng 1,2 s.
static func walk_between(foxy: Foxy3D, from: StoneStairs, to: StoneStairs) -> void:
	busy = true
	var host := foxy.get_parent()
	var tree := foxy.get_tree()
	hold(foxy, true, 3.0)
	foxy.lock_camera_to((foxy.get_node("CameraPivot") as Node3D).global_position)
	var z0 := from.to_local(foxy.global_position).z
	foxy.face_direction(-from.global_basis.z, true)
	foxy.animator.play(&"run")
	motion = foxy.create_tween()
	motion.tween_method(func(k: float) -> void: foxy.global_position = foxy.global_position.lerp(from.spot(lerpf(z0, z0 - 1.5, k)), 0.35 + 0.65 * k), 0.0, 1.0, 0.34)
	await ScreenFade.fade_out(foxy, 0.32, "", FADE_COLOR)
	if not is_instance_valid(foxy) or not is_instance_valid(host):
		busy = false
		return
	stop_motion()
	foxy.unlock_camera()
	var inner := -2.4 if to.way == StoneStairs.Way.DOWN else -2.7
	foxy.global_position = to.spot(inner)
	foxy.face_direction(to.global_basis.z, true)
	foxy.reset_physics_interpolation()
	tree.call_group("sand_underground", "refresh")
	var lv := level_of(host)
	if lv:
		lv.respawn_position = to.spot(1.5) + Vector3.UP * 0.3
	ScreenFade.fade_in(foxy, 0.3)
	var t := 0.0
	while t < 0.55:
		t += foxy.get_physics_process_delta_time()
		foxy.global_position = to.spot(lerpf(inner, 1.2, clampf(t / 0.55, 0.0, 1.0)))
		foxy.animator.play(&"run")
		await tree.physics_frame
		if not is_instance_valid(foxy):
			busy = false
			return
	hold(foxy, false)
	busy = false
