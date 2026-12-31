class_name MountainBossController
extends Node3D

## Điều phối màn boss Núi – Rồng Đỏ (levels/mountain/mountain_boss.tscn, dựng bằng tools/mountain_boss_builder.gd):
## - Vào sân: đá thấp mọc lên quanh nửa nam + chắn miệng cầu thang (`_raise_gate`).
## - Foxy xuất hiện ở bậc đầu cầu thang phía nam (cạnh checkpoint). Bước lên sàn tròn (`ArenaTrigger`) → CẮT CẢNH:
##   rồng trồi lên ở mép bắc rồi bay lên → camera vòng ra sau lưng rồng, nhìn xuống thấy rồng đáp → camera lướt qua
##   đầu rồng tới mặt Foxy → tối màn → về góc nhìn trận (khóa theo Foxy, rộng hơn, ngước lên hơn) → vào trận.
##   Đánh lại (sau khi thua, nạp lại scene) thì bỏ cắt cảnh: rồng đứng sẵn, bước lên sàn là đánh.
## - Camera trận `BossCam` (Camera3D riêng): người chơi xoay vòng NGANG quanh Foxy (con trỏ khóa giữa màn hình + tâm ngắm;
##   rê chuột hoặc ← → / Z / C; dưới đất không xoay dọc, rồng bay cho ngóc lên / cúi xuống trong giới hạn). Rồng bay: camera tự quay ngang về phía rồng (bấm xoay thì tạm nhường người chơi
##   `manual_hold` s), hạ thấp + FOV rộng, ngước lên thấy cả thân rồng, Foxy ở dưới khung (điểm nhìn ≤ `air_look_max_h`).
##   Dưới đất: cao, xa, FOV rộng – thấy toàn cảnh sân.
## - Búa đập đòn 2 / chém lướt búa (`Foxy3D.hammer_ground_slam`) → dựng `DragonRockWall` phía trước Foxy.
## - Thua: hết máu → "Foxy đã gục ngã..." → nạp lại màn này (Foxy ở checkpoint
##   cầu thang, đánh lại từ đầu). Level của màn đặt `death_handled_externally = true`.
## - Hạ rồng: báo HUD → `ending_delay` s sau lời thoại kết (`mountain.ending`: Ignis tái sinh) → hoàn thành map Núi.
## - Lần phun lửa đầu tiên (mở màn trận, chỉ lần đánh đầu – `_rock_demo_seen`): cắt cảnh 4 góc máy Foxy tự dựng đá chắn lửa.
##   Lần phun thứ hai nhắc "tới lượt cậu"; đánh lại sau khi thua thì chỉ hiện dòng nhắc, không cắt cảnh.
## - Sang pha 2 KHÔNG có thoại / gầm / sét / tặng Nộ: rồng khựng một nhịp rồi bay lên, người chơi không bị khóa điều khiển.
## - Mây: vòng mây khối tròn (MultiMesh hình cầu) bao quanh đấu trường, dựng lúc chạy (`_build_clouds`).
## - Rồng hết máu: cắt cảnh rồng tự chết (`_on_dying`), Foxy bất tử, không mất gì.

@export var boss_path: NodePath
@export var hud_path: NodePath
@export var arena_trigger_path: NodePath
@export var rocks_parent_path: NodePath
## Trận trong Đấu trường Vô Tận (levels/endless/bosses/dragon_set.tscn): camera + ngắm như lúc đánh quái thường, không mây, không
## đá chắn cầu thang, không khóa chuột, không cắt cảnh dạy dựng đá / cảnh chết; cảnh Boss gọi `begin_in_arena`
@export var in_arena := false
@export var arena_zoom := 1.6
## Chỗ rồng trồi lên (mép bắc sân, dưới vực) và chỗ rồng đáp
@export var emerge_point := Vector3(0, 0, -34)
@export var land_point := Vector3(0, 0, -8)
## Khoảng cách đá dựng trước mặt Foxy (m)
@export var rock_forward := 2.6
## Tầm tự nhắm súng khi rồng BAY (cao 20 m); rồng dưới đất thì trả về tầm thường của Foxy
@export var gun_aim_radius := 42.0

@export_group("Mây")
@export var cloud_count := 1300
@export var cloud_inner := 50.0
@export var cloud_outer := 175.0
## Sân (builder ghi): bán kính sàn + bề rộng cầu thang phía nam – dùng cho vòng đá mọc lên chặn lối ra
@export var floor_radius := 45.0
## Đá hỏa tinh thưởng khi hạ Hỏa Long (mọi boss 40)
@export var reward_material := 40
@export var stair_width := 6.0
## chờ rồng gục hẳn rồi mới nói lời kết (s)
@export var ending_delay := 1.8
## Vòng đá chặn: số cụm đá quanh nửa nam (nửa bắc đã có cột bazan), độ cao tối đa (hệ số scale y)
@export var gate_rock_count := 72
@export var gate_rock_height := 0.85
@export var gate_rise_time := 0.9
@export var cloud_color := Color(0.36, 0.27, 0.27)

@export_group("Camera trận")
@export var cam_fov := 62.0
@export var air_fov := 72.0
@export var ground_dist := 24.0
@export var ground_pitch := 42.0
@export var air_dist := 22.0
@export var air_pitch := 4.0
## Rồng bay: điểm nhìn lệch từ Foxy về phía rồng theo tỉ lệ này, nhưng không cao hơn mặt sàn quá `air_look_max_h` m
@export var air_look_mix := 0.55
@export var air_look_max_h := 14.0
@export var follow_sharpness := 6.0
@export var yaw_sharpness := 2.2
## Trong trận con trỏ bị KHÓA giữa màn hình (ẩn, có tâm ngắm): rê chuột trái / phải xoay ngang (độ / pixel), giữ
## ← → / Z / C cũng xoay (độ / giây). Foxy ngắm theo tâm màn hình (_test_mouse_pos_override). Dưới đất không xoay
## dọc; rồng bay thì rê lên / xuống ngóc camera trong khoảng [−air_pitch_down, air_pitch_up] độ để canh bắn.
@export var manual_yaw_speed := 120.0
@export var mouse_yaw_sens := 0.18
@export var mouse_pitch_sens := 0.12
@export var air_pitch_up := 60.0
## ngóc lên thì Foxy không được tụt xuống dưới mức này (tỉ lệ chiều cao màn hình) – tránh bị thanh máu boss che
@export var foxy_screen_max := 0.84
## vị trí tâm ngắm khi rồng bay (tỉ lệ từ mép trên màn hình: 0,25 = cao 3/4 tính từ dưới)
@export var air_cursor_y := 0.25
## Độ nhạy vuốt xoay camera trên màn hình cảm ứng (so với rê chuột)
@export var touch_look_scale := 1.6
@export var air_pitch_down := 12.0
@export var manual_hold := 2.0

static var _intro_seen := false
## Cắt cảnh dạy dựng đá đã chiếu (trong lượt chạy game này)
static var _rock_demo_seen := false

var boss: RedDragonBoss
var player: Node3D
var hud: Node
var cam: Camera3D
var _rocks_parent: Node
var _fighting := false
var _cutscene := false
var _lost := false
var _gun_radius := -1.0   # tầm tự nhắm gốc của Foxy
var _yaw := 0.0
var _air_k := 0.0
var _cam_ready := false
var _manual_t := 0.0
var _env: Environment
var _sun: DirectionalLight3D
var _clouds: MultiMeshInstance3D
var _mouse_dx := 0.0
var _gate: Node3D
var _mouse_dy := 0.0
var _aim_pitch := 0.0
var _crosshair: CanvasLayer
var _cross_root: Control
var _bars: CanvasLayer
var _dying_step := 0
## vật có thể chắn camera (núi, cột đá viền sân / cầu thang, đá chắn lối): bị ẩn khi nằm giữa camera và Foxy / rồng
var _occluders: Array[Dictionary] = []
var _occ_t := 0.0
var _batches: Array = []        # ProxyBatch của đá viền sân + bậc thang + đá chắn
var _gate_batches: Array = []   # riêng đá chắn (đang mọc lên thì chép vị trí mỗi khung)
var _gate_sync_t := 0.0
## con trỏ ảo (pixel, theo chiều dọc màn hình): dưới đất rê lên / xuống di chuyển con trỏ (ngang luôn ở giữa);
## rồng bay thì về giữa màn hình, rê dọc là ngóc camera
var _cursor_y := -1.0

const GATE_ROCK_SCENE := "res://entities/objects/mountain/basalt_column_cluster.tscn"
## Đá cùng mẫu vẽ chung 1 MultiMesh (đá viền sân / bậc thang / đá chắn: ~200 lần vẽ → vài lần) – node đá vẫn là chỗ đứng
const ProxyBatch := preload("res://components/perf/proxy_batch.gd")


func _ready() -> void:
	add_to_group(&"rock_wall_handler")   # màn Rồng tự dựng đá (Foxy3D không dựng tường đá chung)
	if not in_arena:
		add_to_group(&"touch_look")          # bản điện thoại: vuốt nửa phải màn hình xoay camera (TouchHost)
	boss = get_node_or_null(boss_path) as RedDragonBoss
	hud = get_node_or_null(hud_path)
	_rocks_parent = get_node_or_null(rocks_parent_path)
	if _rocks_parent == null:
		_rocks_parent = self
	var lvl := get_parent()
	player = lvl.get("player") as Node3D if lvl and "player" in lvl else null
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Node3D
	if in_arena:
		if boss:
			boss.defeated.connect(_on_defeated)
			boss.set("_fire_demo_done", true)
		return
	# chạy cả khi tạm dừng (Esc / túi đồ) để thả chuột ra, rồi khóa lại khi chơi tiếp
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_crosshair()
	cam = Camera3D.new()
	cam.name = "BossCam"
	cam.fov = cam_fov
	cam.far = 400.0
	add_child(cam)
	if boss:
		boss.defeated.connect(_on_defeated)
		boss.intro_step.connect(_on_intro_step)
		boss.dying_started.connect(_on_dying)
		boss.dying_step.connect(func(st: int) -> void: _dying_step = st)
		if boss.has_signal("first_fire_demo_started"):
			boss.first_fire_demo_started.connect(_on_first_fire_demo)
			boss.fire_charging.connect(_on_fire_charging)
			boss.set("_fire_demo_done", _rock_demo_seen or endless_mode())
	var trig := get_node_or_null(arena_trigger_path) as Area3D
	if trig:
		trig.body_entered.connect(_on_trigger)
	if player:
		_connect_player()
		var h := player.get_node_or_null("Health")
		if h:
			h.died.connect(_on_player_died)
	var root := get_parent() if get_parent() else self
	var we := root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	_env = we.environment if we else null
	_sun = root.find_child("Sun", true, false) as DirectionalLight3D
	_build_clouds()
	_collect_occluders.call_deferred()
	# đánh lại / chế độ Vô Tận: rồng đứng sẵn giữa sân
	if (_intro_seen or endless_mode()) and boss:
		boss.skip_intro(land_point)


func _connect_player() -> void:
	if player.has_signal("hammer_ground_slam"):
		player.connect("hammer_ground_slam", _on_hammer_slam)
	if "gun_auto_aim_radius" in player:
		_gun_radius = player.get("gun_auto_aim_radius")


## Đấu trường Vô Tận: rồng bay vào từ `from`, đáp xuống, gầm rồi đánh luôn (~4 s, camera chơi lia tới rồi về)
func begin_in_arena(p: Node3D, game_hud: Node, from: Vector3) -> void:
	player = p
	hud = game_hud
	_connect_player()
	HudContract.bind(hud, boss)
	_lock_player(true)
	player.call("set_camera_zoom", arena_zoom, 0.8)
	player.call("focus_camera_on", land_point + Vector3(0, 1.0, 2.0), 1.3)
	boss.fly_in(from, land_point)
	while is_instance_valid(boss) and boss.act == RedDragonBoss.Act.INTRO:
		if int(await boss.intro_step) == 3:
			break
	for _i in 20:      # camera về tới Foxy rồi mới đánh
		if not is_inside_tree() or not bool(player.get("_focusing")):
			break
		await get_tree().create_timer(0.1).timeout
	if not is_inside_tree():
		return
	_fighting = true
	_lock_player(false)
	boss.start_fight()


## Đang trong lượt chơi Vô Tận: không cắt cảnh, không lời thoại, hết máu không nạp lại màn (EndlessBossBridge mở hộp
## Hồi sinh), hạ rồng không thưởng Đá hỏa tinh / không lời thoại kết.
func endless_mode() -> bool:
	var erm := get_node_or_null("/root/EndlessRunManager")
	return erm != null and bool(erm.get("is_active"))


# ================================================================== vào trận / cắt cảnh

func _on_trigger(b: Node3D) -> void:
	if _fighting or _cutscene or _lost or boss == null or not b.is_in_group("player"):
		return
	_raise_gate()
	if _intro_seen or endless_mode():
		_begin_fight(false)
	else:
		_intro_seen = true
		_play_cutscene()


func _play_cutscene() -> void:
	_cutscene = true
	_lock_player(true)
	_face_player_to(land_point)
	cam.make_current()
	_cam_ready = false
	# góc đầu: sau lưng Foxy, ngước nhìn về mép bắc nơi rồng sắp trồi lên
	var p := player.global_position
	var to := _flat(emerge_point - p).normalized()
	cam.global_position = p - to * 6.0 + Vector3.UP * 3.0
	cam.look_at(emerge_point + Vector3.UP * 6.0, Vector3.UP)
	boss.play_intro(emerge_point, land_point)


func _on_intro_step(step: int) -> void:
	if not _cutscene:
		return
	match step:
		1:
			# rồng đã bay lên → camera vòng ra sau lưng rồng, cao, nhìn xuống sân (thấy Foxy rất nhỏ)
			var p := player.global_position
			var back := _flat(land_point - p).normalized()
			var dest := land_point + back * 26.0 + Vector3.UP * 30.0
			_tween_cam(dest, (land_point + p) * 0.5, 2.6)
		2:
			# rồng đáp: giữ góc sau lưng, hạ dần cho thấy rồng chạm đất
			var p2 := player.global_position
			var back2 := _flat(land_point - p2).normalized()
			_tween_cam(land_point + back2 * 20.0 + Vector3.UP * 18.0, land_point.lerp(p2, 0.35), _boss_clip("ground_takeoff"))
		3:
			_finish_cutscene()


func _finish_cutscene() -> void:
	# lướt qua đầu rồng tới mặt Foxy
	var p := player.global_position
	var to_dragon := _flat(land_point - p).normalized()
	var face := p + to_dragon * 2.6 + Vector3.UP * 1.3
	var over := boss.head_position() + Vector3.UP * 3.0
	var start := cam.global_position
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(k: float) -> void:
		var pos := start.lerp(over, k * 2.0) if k < 0.5 else over.lerp(face, (k - 0.5) * 2.0)
		cam.global_position = pos
		var target := p + Vector3.UP * 1.0 if k > 0.3 else boss.head_position()
		if pos.distance_to(target) > 0.05:
			cam.look_at(target, Vector3.UP), 0.0, 1.0, 1.8)
	await tw.finished
	await get_tree().create_timer(0.5).timeout
	await ScreenFade.fade_out(self, 0.45)
	_cutscene = false
	_cam_ready = false
	_begin_fight(true)
	await ScreenFade.fade_in(self, 0.6)


func _begin_fight(from_cutscene: bool) -> void:
	if _fighting:
		return
	_fighting = true
	_lock_player(false)
	cam.make_current()
	_cam_ready = false
	if hud:
		HudContract.bind(hud, boss)
	Sfx.play(&"wave_horn", 0.0, 0.02, 0.8)
	if not from_cutscene:
		Sfx.play_3d(&"roar_dragon", boss.focus_point(), 1.0, 0.04, 1.0)
	boss.start_fight()


## Rồng hít hơi phun lửa: lần 2 của trận đầu → Kiko nhắc tới lượt người chơi; đánh lại sau khi thua → dòng nhắc ở lần 1
func _on_fire_charging(count: int) -> void:
	if _lost:
		return
	if count == 2 and _say("mountain.boss_rock"):
		return
	if count <= 2:
		get_tree().call_group("hud", "flash_message", "Rồng tụ lửa! Đập Búa dựng đá rồi nấp phía sau!", 2.6)


## Cắt cảnh dạy dựng đá (~6 s), khớp với cú phun lửa mở màn của rồng (báo trước `fire_demo_warn`):
##   1. cận miệng rồng tụ lửa – lúc này Foxy được dời ngầm về chỗ chuẩn giữa sân (đứng sát rìa cũng không bị đá che)
##   2. trước mặt Foxy, góc thấp: rút Búa, nhảy lên nện xuống (chậm lại đúng lúc sắp chạm đất)
##   3. ngang hông: đá trồi lên, luồng lửa đập vào đá tách hai bên, camera trôi nhẹ
##   4. lướt về sau lưng Foxy, trả điều khiển
func _on_first_fire_demo() -> void:
	if not _fighting or _cutscene or _lost or boss == null or player == null or not is_instance_valid(player):
		return
	_rock_demo_seen = true
	_cutscene = true
	_lock_player(true)
	_set_bars(true)
	var fsm: Variant = player.get("fsm")
	if fsm != null:
		fsm.change_state(fsm.states.idle)
	var dir := _flat(player.global_position - boss.global_position)
	dir = dir.normalized() if dir.length() > 0.5 else boss.call("_fwd")
	var side := Vector3(-dir.z, 0.0, dir.x)
	var toward := -dir
	var ground := boss.arena_center.y
	# --- 1. miệng rồng
	var t0 := Time.get_ticks_msec()
	var cam_t := 0.0
	var moved := false
	while cam_t < 1.35:
		var head := boss.head_position()
		var k := smoothstep(0.0, 1.35, cam_t)
		cam.fov = lerpf(50.0, 38.0, k)
		cam.global_position = head + dir * 7.0 + side * lerpf(4.6, 2.6, k) + Vector3.UP * lerpf(0.4, -0.5, k)
		cam.look_at(head + dir * 0.6, Vector3.UP)
		if not moved and cam_t > 0.15:
			moved = true
			_stage_foxy(boss.global_position + dir * 15.0, toward, ground)
		if not await _demo_frame():
			return
		cam_t += get_process_delta_time()
	# --- 2. Foxy rút Búa, nện xuống
	if player.has_method("switch_weapon"):
		player.call("switch_weapon", Foxy3D.WEAPON_HAMMER)
	get_tree().call_group("hud", "flash_message", "Đập Búa xuống đất – đá mọc lên chắn lửa!", 3.6)
	var spot := player.global_position
	var anim: Node = player.get("animator")
	var len := float(anim.call("get_length", &"attack_2", 1.0)) if anim else 1.0
	var hit := len * 0.9
	# rút búa đứng thế 0,3 s → vung nhanh tới 65% clip → chậm lại → chạm đất
	var a_draw := 0.3
	var a_fast := 0.55
	var a_slow := 0.4
	cam_t = 0.0
	var phase := 0
	while cam_t < a_draw + a_fast + a_slow:
		if anim:
			if phase == 0 and cam_t >= a_draw:
				phase = 1
				anim.call("play", &"attack_2", 0.08, hit * 0.8 / a_fast, true, true)
			elif phase == 1 and cam_t >= a_draw + a_fast:
				phase = 2
				anim.call("play", &"attack_2", 0.0, hit * 0.2 / a_slow, false, true)
		var k2 := smoothstep(0.0, a_draw + a_fast + a_slow, cam_t)
		cam.fov = lerpf(48.0, 42.0, k2)
		cam.global_position = spot + toward * lerpf(5.4, 4.4, k2) + side * lerpf(2.6, 1.6, k2) + Vector3.UP * lerpf(0.7, 0.9, k2)
		cam.look_at(spot + Vector3.UP * lerpf(1.2, 1.5, k2), Vector3.UP)
		if not await _demo_frame():
			return
		cam_t += get_process_delta_time()
	# --- 3. đá trồi, lửa tách hai bên
	var rock_pos := spot + toward * rock_forward
	rock_pos.y = ground
	DragonRockWall.spawn(_rocks_parent, rock_pos, toward, player)
	if player.has_method("trigger_screen_shake"):
		player.call("trigger_screen_shake", 0.25, 0.3)
	cam_t = 0.0
	var idle_back := false
	while boss.act == RedDragonBoss.Act.FIRE and cam_t < 4.5:
		if not idle_back and cam_t > 0.45 and anim:
			idle_back = true
			anim.call("play", &"idle", 0.2)
		var k3 := clampf(cam_t / 3.2, 0.0, 1.0)
		var bump := Vector3.UP * sin(cam_t * 60.0) * 0.16 * maxf(0.0, 1.0 - cam_t * 3.0)
		cam.fov = 52.0
		cam.global_position = spot - toward * lerpf(0.8, 3.4, k3) + side * lerpf(8.6, 7.0, k3) + Vector3.UP * lerpf(1.7, 2.9, k3) + bump
		cam.look_at(spot + toward * lerpf(1.8, 2.4, k3) + Vector3.UP * 1.9, Vector3.UP)
		if not await _demo_frame():
			return
		cam_t += get_process_delta_time()
	# --- 4. trả điều khiển (camera trận tự lướt từ chỗ này về sau lưng Foxy)
	if anim and not idle_back:
		anim.call("play", &"idle", 0.15)
	_set_bars(false)
	_cutscene = false
	_yaw = atan2(dir.x, dir.z)
	_cam_ready = true
	_lock_player(false)
	if OS.is_stdout_verbose():
		print("rock demo ", Time.get_ticks_msec() - t0, " ms")


## Chờ 1 khung trong cắt cảnh; false = phải bỏ dở (thua / rời màn)
func _demo_frame() -> bool:
	await get_tree().process_frame
	if not is_inside_tree():
		return false
	while get_tree().paused:
		await get_tree().process_frame
	if _lost or boss == null or not is_instance_valid(boss) or not is_instance_valid(player):
		_set_bars(false)
		_cutscene = false
		return false
	return true


## Đặt Foxy ở `p` (giữ trong 26 m quanh tâm sân), quay mặt về `face`
func _stage_foxy(p: Vector3, face: Vector3, ground: float) -> void:
	var off := (_flat(p) - _flat(boss.arena_center)).limit_length(26.0)
	player.global_position = Vector3(boss.arena_center.x + off.x, ground + 0.05, boss.arena_center.z + off.z)
	player.reset_physics_interpolation()
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	player.call("face_direction", face, true)


## Hai dải đen trên / dưới lúc cắt cảnh
func _set_bars(on: bool) -> void:
	if _bars == null:
		_bars = CanvasLayer.new()
		_bars.layer = 0   # dưới HUD
		add_child(_bars)
		for top: bool in [true, false]:
			var r := ColorRect.new()
			r.color = Color.BLACK
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.anchor_right = 1.0
			r.anchor_top = 0.0 if top else 1.0
			r.anchor_bottom = r.anchor_top
			_bars.add_child(r)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	var h := get_viewport().get_visible_rect().size.y * 0.085 if on else 0.0
	tw.tween_property(_bars.get_child(0), "offset_bottom", h, 0.3)
	tw.tween_property(_bars.get_child(1), "offset_top", -h, 0.3)


# ================================================================== vòng đá chặn lối ra

## Vào sân: đá thấp mọc lên quanh nửa nam sân (cả miệng cầu thang) + tường va chạm chắn cầu thang.
## Nạp lại màn (thua) thì đá biến mất, Foxy lại đi từ cầu thang lên.
func _raise_gate() -> void:
	if _gate != null:
		return
	_gate = Node3D.new()
	_gate.name = "ArenaGate"
	_gate.top_level = true
	add_child(_gate)
	var c := boss.arena_center if boss else Vector3.ZERO
	# chắn cầu thang (bật ngay – Foxy đã ở trong sân, cách mép ≥ 3 m)
	var wall := StaticBody3D.new()
	wall.name = "StairBlock"
	wall.collision_layer = 1
	wall.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(stair_width + 3.0, 10.0, 2.0)
	cs.shape = bs
	wall.add_child(cs)
	_gate.add_child(wall)
	wall.global_position = c + Vector3(0, 4.0, floor_radius + 0.4)
	var ps := load(GATE_ROCK_SCENE) as PackedScene
	if ps == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var tw := create_tween().set_parallel(true)
	for k in gate_rock_count:
		# cả vòng, sát mép sân; bắt đầu từ cầu thang (góc π/2 = nam)
		var a := PI * 0.5 + TAU * (float(k) + 0.5) / float(gate_rock_count) + rng.randf_range(-0.02, 0.02)
		var r := floor_radius + rng.randf_range(0.7, 1.2)
		var rock: Node3D = ps.instantiate()
		rock.name = "GateRock%02d" % k
		_gate.add_child(rock)
		_occluders.append({"node": rock, "cone": false})
		var s := rng.randf_range(1.1, 1.6)
		rock.scale = Vector3(s, s * rng.randf_range(0.55, 1.0) * gate_rock_height, s)
		rock.rotation.y = rng.randf() * TAU
		var to := c + Vector3(cos(a) * r, -0.3, sin(a) * r)
		rock.global_position = to + Vector3.DOWN * 7.0
		# mọc lần lượt từ cầu thang tỏa sang 2 bên
		var delay := absf(wrapf(a - PI * 0.5, -PI, PI)) / PI * 0.9
		tw.tween_property(rock, "global_position", to, gate_rise_time).set_delay(delay) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var rock_meshes: Array = []
	for r in _gate.get_children():
		if String(r.name).begins_with("GateRock"):
			rock_meshes.append(r.get_node_or_null("Mesh"))
	_gate_batches = ProxyBatch.build(rock_meshes, _gate, "GateRockBatch")
	_batches.append_array(_gate_batches)
	_gate_sync_t = 0.9 + gate_rise_time + 0.1
	if player and player.has_method("trigger_screen_shake"):
		player.call("trigger_screen_shake", 0.35, 1.2)


# ================================================================== camera trận

# _input (không phải _unhandled_input): HUD / Control phủ màn hình có thể nuốt sự kiện chuột trước khi tới đây
func _input(event: InputEvent) -> void:
	if not _fighting or _lost:
		return
	if event is InputEventMouseMotion and not get_tree().paused and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_apply_look((event as InputEventMouseMotion).relative)


## Vuốt trên màn hình cảm ứng (TouchHost gọi qua group "touch_look") – như rê chuột lúc khóa con trỏ
func touch_look(rel: Vector2) -> void:
	if _fighting and not _lost and not get_tree().paused:
		_apply_look(rel * touch_look_scale)


func _apply_look(rel: Vector2) -> void:
	_mouse_dx += rel.x
	# dưới đất: rê dọc di chuyển con trỏ; trên không: ngóc camera (phần còn lại – theo _air_k)
	var h := get_viewport().get_visible_rect().size.y
	if _cursor_y < 0.0:
		_cursor_y = h * 0.5
	_cursor_y = clampf(_cursor_y + rel.y * (1.0 - _air_k), h * 0.06, h * 0.94)
	_mouse_dy += rel.y * _air_k


## Khóa chuột giữa màn hình khi đang đánh; thả ra khi tạm dừng / thua / thắng / rời màn
func _update_mouse_lock() -> void:
	var want := _fighting and not _cutscene and not _lost and not get_tree().paused and boss != null and not boss.is_dead()
	# điều khiển cảm ứng: điện thoại không khóa được chuột – vuốt thay rê chuột, tâm ngắm vẫn hiện, Súng ngắm theo tâm
	var touch: bool = player != null and is_instance_valid(player) and player.get("touch_mode") == true
	if touch:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		player.set("gun_mouse_aim_enabled", want)
	elif want and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif not want and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var locked := want if touch else Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	var vs := get_viewport().get_visible_rect().size
	if _cursor_y < 0.0:
		_cursor_y = vs.y * 0.5
	# rồng bay: tâm ngắm trôi về 3/4 chiều cao màn hình (tính từ dưới) – ngắm lên rồng mà Foxy vẫn ở dưới khung
	_cursor_y = lerpf(_cursor_y, vs.y * air_cursor_y, clampf(_air_k, 0.0, 1.0) * 0.15)
	var cur := Vector2(vs.x * 0.5, _cursor_y)
	if _crosshair:
		_crosshair.visible = locked
	if _cross_root:
		_cross_root.position = cur
	if player and is_instance_valid(player) and "_test_mouse_pos_override" in player:
		if locked:
			player.set("_test_mouse_pos_override", cur)
			player.set("_has_mouse_aim", true)
		else:
			player.set("_test_mouse_pos_override", Vector2(-1.0, -1.0))


func _build_crosshair() -> void:
	_crosshair = CanvasLayer.new()
	_crosshair.name = "Crosshair"
	_crosshair.layer = 50
	_crosshair.visible = false
	add_child(_crosshair)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.add_child(root)
	_cross_root = root
	# 4 vạch + chấm giữa, viền tối cho dễ thấy trên nền sáng
	for spec in [[Vector2(-13, -1), Vector2(8, 2)], [Vector2(5, -1), Vector2(8, 2)], [Vector2(-1, -13), Vector2(2, 8)],
			[Vector2(-1, 5), Vector2(2, 8)], [Vector2(-1.5, -1.5), Vector2(3, 3)]]:
		var shadow := ColorRect.new()
		shadow.color = Color(0, 0, 0, 0.55)
		shadow.position = spec[0] - Vector2(1, 1)
		shadow.size = spec[1] + Vector2(2, 2)
		shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(shadow)
		var bar := ColorRect.new()
		bar.color = Color(1.0, 0.95, 0.85, 0.95)
		bar.position = spec[0]
		bar.size = spec[1]
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(bar)


func _process(delta: float) -> void:
	if in_arena:
		if _fighting and _gun_radius > 0.0 and is_instance_valid(player) and is_instance_valid(boss):
			player.set("gun_auto_aim_radius", gun_aim_radius if boss.gun_air_open() else _gun_radius)
		return
	_update_mouse_lock()
	if get_tree().paused:
		return
	if _gate_sync_t > 0.0:   # đá chắn đang mọc lên (cả lúc cắt cảnh mở màn)
		_gate_sync_t -= delta
		for b in _gate_batches:
			b.call("sync")
	if _cutscene and player != null and is_instance_valid(player) and cam.current:
		_update_occluders(delta)   # cắt cảnh cũng ẩn đá / núi chắn camera
	if _cutscene or player == null or not is_instance_valid(player):
		return
	if not (_fighting or _lost) and not cam.current:
		return
	var air := boss != null and boss.is_airborne() and _fighting
	# chuyển nhanh để lúc rồng đang cất cánh / đáp đã ngóc lên ngắm được
	if _gun_radius > 0.0:
		player.set("gun_auto_aim_radius", gun_aim_radius if boss != null and boss.gun_air_open() else _gun_radius)
	_air_k = move_toward(_air_k, 1.0 if air else 0.0, delta * 1.6)
	# xoay tay quanh Foxy (chỉ ngang)
	var turn := 0.0
	if not _lost:
		if Input.is_physical_key_pressed(KEY_Z) or Input.is_physical_key_pressed(KEY_LEFT):
			turn += 1.0
		if Input.is_physical_key_pressed(KEY_C) or Input.is_physical_key_pressed(KEY_RIGHT):
			turn -= 1.0
	var manual := deg_to_rad(turn * manual_yaw_speed) * delta - deg_to_rad(_mouse_dx * mouse_yaw_sens)
	_mouse_dx = 0.0
	# xoay dọc: chỉ khi rồng bay (canh bắn), giới hạn; xuống đất thì trả về 0
	var p_up := deg_to_rad(air_pitch_up) * _air_k
	var p_down := deg_to_rad(air_pitch_down) * _air_k
	_aim_pitch = clampf(_aim_pitch - deg_to_rad(_mouse_dy * mouse_pitch_sens) * _air_k, -p_down, p_up)
	_mouse_dy = 0.0
	if absf(manual) > 0.00001:
		_yaw = wrapf(_yaw + manual, -PI, PI)
		_manual_t = manual_hold
	_manual_t = maxf(_manual_t - delta, 0.0)
	# rồng bay: tự quay ngang về phía rồng (khi người chơi không xoay)
	if air and _manual_t <= 0.0:
		var d := _flat(boss.global_position - player.global_position)
		if d.length() > 2.0:
			_yaw = lerp_angle(_yaw, atan2(-d.x, -d.z), 1.0 - exp(-yaw_sharpness * delta))
	var dist := lerpf(ground_dist, air_dist, _air_k)
	var pitch := deg_to_rad(lerpf(ground_pitch, air_pitch, _air_k))
	# ngóc lên ngắm: camera hạ thấp sát mặt sàn sau lưng Foxy (nhìn từ dưới lên) để Foxy vẫn ở trong khung
	pitch = maxf(pitch - maxf(_aim_pitch, 0.0) * 0.6 * _air_k, deg_to_rad(1.0) if _air_k > 0.5 else pitch)
	dist += rad_to_deg(maxf(_aim_pitch, 0.0)) * 0.05 * _air_k
	# ngóc lên: mở rộng FOV (tối đa ~92°) để vừa thấy rồng trên cao vừa giữ Foxy trong khung
	cam.fov = minf(lerpf(cam_fov, air_fov, _air_k) + rad_to_deg(maxf(_aim_pitch, 0.0)) * 0.45 * _air_k, 92.0)
	var back := Vector3(sin(_yaw), 0, cos(_yaw))   # yaw 0 → camera ở phía nam (+Z) nhìn về bắc
	var p := player.global_position
	var want_pos := p + back * cos(pitch) * dist + Vector3.UP * (sin(pitch) * dist + 1.0)
	var look := p + Vector3.UP * 1.0 - back * lerpf(6.0, 3.0, _air_k)
	if boss and _air_k > 0.0:
		var toward := look.lerp(boss.focus_point(), air_look_mix)
		toward.y = minf(toward.y, p.y + air_look_max_h)
		look = look.lerp(toward, _air_k)
	# rung màn hình của Foxy (trigger_screen_shake đẩy CameraPivot)
	var pivot := player.get("camera_pivot") as Node3D
	var shake := pivot.position if pivot and not pivot.top_level else Vector3.ZERO
	if not _cam_ready:
		cam.global_position = want_pos
		_cam_ready = true
	else:
		cam.global_position = cam.global_position.lerp(want_pos, 1.0 - exp(-follow_sharpness * delta))
	cam.look_at(look, Vector3.UP)
	if absf(_aim_pitch) > 0.0001:
		cam.rotate_object_local(Vector3.RIGHT, _aim_pitch)
		# giữ Foxy trên mức foxy_screen_max: ngóc quá thì bớt góc ngóc lại
		var vh := get_viewport().get_visible_rect().size.y
		var foxy_pt := p + Vector3.UP * 0.4
		if _aim_pitch > 0.0 and vh > 0.0 and not cam.is_position_behind(foxy_pt):
			var fy := cam.unproject_position(foxy_pt).y
			if fy > vh * foxy_screen_max:
				var excess := (fy - vh * foxy_screen_max) / vh * deg_to_rad(cam.fov)
				cam.rotate_object_local(Vector3.RIGHT, -minf(excess, _aim_pitch))
				_aim_pitch = maxf(_aim_pitch - excess, 0.0)
	cam.global_position += cam.global_basis * Vector3(shake.x, shake.y, 0.0)
	_update_occluders(delta)


# ================================================================== ẩn vật chắn camera

func _collect_occluders() -> void:
	var root := get_parent() if get_parent() else self
	var rocks: Array = []
	for n in root.find_children("*", "Node3D", true, false):
		var nm := String(n.name)
		if nm.begins_with("NearPeak") or nm.begins_with("Peak"):
			var mi := n as MeshInstance3D
			var cm := mi.mesh as CylinderMesh if mi else null
			if cm:
				_occluders.append({"node": mi, "cone": true, "rb": cm.bottom_radius, "rt": cm.top_radius, "h": cm.height})
		elif nm.begins_with("RimBasalt") or nm.begins_with("StairRock") or nm.begins_with("StairBoulder"):
			_occluders.append({"node": n, "cone": false})
			rocks.append(n.get_node_or_null("Mesh"))
	_batches.append_array(ProxyBatch.build(rocks, self, "RockBatch"))


func _update_occluders(delta: float) -> void:
	_occ_t -= delta
	if _occ_t > 0.0 or _occluders.is_empty() or cam == null or not cam.current or player == null:
		return
	_occ_t = 0.08
	var changed := false
	var from := cam.global_position
	var targets: Array[Vector3] = [player.global_position + Vector3.UP * 1.0]
	if boss and boss.visible and boss.is_airborne():
		targets.append(boss.focus_point())
	for o in _occluders:
		var n := o["node"] as Node3D
		if n == null or not is_instance_valid(n):
			continue
		var block := false
		for to in targets:
			if bool(o["cone"]):
				block = _cone_blocks(n, float(o["rb"]), float(o["rt"]), float(o["h"]), from, to)
			else:
				block = _aabb_blocks(n, from, to)
			if block:
				break
		if n.visible == block:
			n.visible = not block
			changed = true
	if changed:
		for b in _batches:
			b.call("sync")


## Núi hình nón (CylinderMesh): lấy mẫu dọc đoạn camera → mục tiêu, có điểm nào nằm trong nón thì chắn
func _cone_blocks(n: Node3D, rb: float, rt: float, h: float, from: Vector3, to: Vector3) -> bool:
	var c := n.global_position
	var y0 := c.y - h * 0.5
	for i in 13:
		var q := from.lerp(to, float(i) / 12.0)
		var k := (q.y - y0) / h
		if k < 0.0 or k > 1.0:
			continue
		var r := lerpf(rb, rt, k) + 1.5
		if Vector2(q.x - c.x, q.z - c.z).length() < r:
			return true
	return false


func _aabb_blocks(n: Node3D, from: Vector3, to: Vector3) -> bool:
	var box := AABB()
	var first := true
	if not n.has_meta(&"occ_meshes"):   # tìm 1 lần (trước đây ~170 lần find_children mỗi 0,08 s)
		n.set_meta(&"occ_meshes", n.find_children("*", "MeshInstance3D", true, false))
	for m in n.get_meta(&"occ_meshes"):
		var mb := (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
		box = mb if first else box.merge(mb)
		first = false
	if first:
		return false
	box = box.grow(0.5)
	return box.has_point(from) or box.intersects_segment(from, to)


func _tween_cam(pos: Vector3, look: Vector3, time: float) -> void:
	var from_pos := cam.global_position
	var from_look := from_pos + (-cam.global_basis.z) * 10.0
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(k: float) -> void:
		# vòng cung: nâng giữa đường cho camera "vòng" ra sau thay vì đi xuyên rồng
		var mid_lift := Vector3.UP * sin(k * PI) * 6.0
		cam.global_position = from_pos.lerp(pos, k) + mid_lift
		var lk := from_look.lerp(look, k)
		if boss and boss.visible:
			lk = lk.lerp(boss.focus_point(), 0.35)
		cam.look_at(lk, Vector3.UP), 0.0, 1.0, maxf(time, 0.3))


# ================================================================== đá chắn

func _on_hammer_slam(_center: Vector3, facing: Vector3, _from_dash: bool) -> void:
	if not _fighting or _lost or boss == null or boss.is_dead():
		return
	var f := _flat(facing)
	if f.length_squared() < 0.0001:
		return
	f = f.normalized()
	var pos := player.global_position + f * rock_forward
	pos.y = boss.arena_center.y
	DragonRockWall.spawn(_rocks_parent, pos, f, player)


# ================================================================== thua / thắng

func _on_player_died() -> void:
	if _lost or endless_mode():
		return
	_lost = true
	_lock_player(true)
	# 12/2026: cùng hiệu ứng gục ngã với các màn khác (khựng hình, chậm 0,4×, mất màu + viền đỏ, camera tiến gần)
	FallDeathFx.death_begin(self, player)
	await get_tree().create_timer(FallDeathFx.DEATH_TOTAL_REAL_SEC, true, false, true).timeout
	_lose()


func _lose() -> void:
	if not is_inside_tree():
		return
	Sfx.play(&"jingle_defeat", -1.0, 0.0)
	await ScreenFade.fade_out(self, 1.0, "Foxy đã gục ngã...")
	FallDeathFx.death_end(self)
	await get_tree().create_timer(0.9).timeout
	ScreenFade.get_or_create(self).reveal_after_scene_change(0.8)
	get_tree().reload_current_scene()


func _exit_tree() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Cảnh chết của rồng, 3 góc máy: (đang bay) sau lưng Foxy ngước nhìn rồng rơi → cận đầu rồng gượng dậy gầm → toàn thân đổ gục.
## Foxy được dời ngầm ra chỗ thoáng cách rồng 15 m, bất tử suốt cảnh.
func _on_dying(from_air: bool, land: Vector3) -> void:
	if endless_mode() or _lost or player == null or not is_instance_valid(player):
		return
	_cutscene = true
	_lock_player(true)
	BurnStatus.extinguish(player)
	_set_bars(true)
	for r in get_tree().get_nodes_in_group("dragon_rock"):
		r.call("shatter")
	for o in get_tree().get_nodes_in_group("boss_heal_orb"):   # trận xong, bình chưa nhặt chỉ vướng khung hình
		o.queue_free()
	var fsm: Variant = player.get("fsm")
	if fsm != null:
		fsm.change_state(fsm.states.idle)
	cam.make_current()
	var c := boss.arena_center
	# Foxy đứng về phía tâm sân nếu rồng ở gần rìa, không thì giữ hướng đang đứng
	var dir := _flat(c - land) if _flat(land - c).length() > 11.0 else _flat(player.global_position - land)
	dir = dir.normalized() if dir.length() > 0.5 else Vector3.BACK
	var side := Vector3(-dir.z, 0.0, dir.x)
	# xoay quanh rồng tìm chỗ không có dung nham (hết cảnh Foxy đứng ngay đó)
	for a: float in [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0]:
		var d2 := dir.rotated(Vector3.UP, deg_to_rad(a))
		if not LavaFlow.any_covers(get_tree(), land + d2 * 15.0, 1.6):
			dir = d2
			break
	side = Vector3(-dir.z, 0.0, dir.x)
	_stage_foxy(land + dir * 15.0, -dir, c.y)
	boss.rotation.y = atan2(-dir.x, -dir.z)
	var spot := player.global_position
	_dying_step = 0 if from_air else 1
	var t := 0.0
	# --- 1. rơi từ trên trời
	while _dying_step < 1 and t < 6.0:
		cam.fov = 62.0
		cam.global_position = spot + dir * 6.5 + side * 2.2 + Vector3.UP * 1.9
		var f := boss.focus_point()
		cam.look_at(Vector3(land.x, maxf(f.y, 2.5), land.z), Vector3.UP)
		if not await _dying_frame():
			return
		t += get_process_delta_time()
	# --- 2. cận cảnh: gượng dậy, ngửa cổ gầm
	t = 0.0
	while _dying_step < 2 and t < 5.0:
		var k := smoothstep(0.0, 2.0, t)
		cam.fov = lerpf(54.0, 46.0, k)
		cam.global_position = land + dir * lerpf(14.5, 12.5, k) + side * lerpf(5.5, 4.0, k) + Vector3.UP * lerpf(1.3, 1.7, k)
		cam.look_at(boss.head_position().lerp(land + dir * 5.0 + Vector3.UP * 4.0, 0.5), Vector3.UP)
		if not await _dying_frame():
			return
		t += get_process_delta_time()
	# --- 3. toàn cảnh: đổ gục, tàn lửa bay lên
	t = 0.0
	while not boss.is_dead() and t < 6.0:
		var k3 := smoothstep(0.0, 3.0, t)
		cam.fov = 56.0
		cam.global_position = land + dir * lerpf(15.0, 23.0, k3) + side * lerpf(7.0, 4.0, k3) + Vector3.UP * lerpf(3.2, 5.0, k3) \
			+ Vector3.UP * sin(t * 55.0) * 0.18 * maxf(0.0, 1.0 - absf(t - 0.4) * 3.0)
		cam.look_at(land + dir * 3.0 + Vector3.UP * 1.8, Vector3.UP)
		if not await _dying_frame():
			return
		t += get_process_delta_time()
	_set_bars(false)
	_cutscene = false
	_yaw = atan2(dir.x, dir.z)
	_cam_ready = true
	_lock_player(false)


func _dying_frame() -> bool:
	await get_tree().process_frame
	while is_inside_tree() and get_tree().paused:
		await get_tree().process_frame
	return is_inside_tree() and not _lost and is_instance_valid(boss) and is_instance_valid(player)


func _on_defeated() -> void:
	if not in_arena:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fighting = false
	if endless_mode():
		for r in get_tree().get_nodes_in_group("dragon_rock"):
			r.call("shatter")
		return
	Sfx.play(&"jingle_victory", 0.0, 0.0)
	get_tree().call_group("hud", "flash_message", "Hỏa Long đã bị đánh bại!", 4.0)
	# thưởng boss: 40 Đá hỏa tinh như mọi boss (rơi giữa sàn, tự bay về Foxy)
	if reward_material > 0:
		GameMaterials.spawn(get_parent(), global_position + Vector3(0, 1.0, 6.0), GameMaterials.FIRE_STONE, reward_material, true)
	for r in get_tree().get_nodes_in_group("dragon_rock"):
		r.call("shatter")
	_ending()


# ================================================================== lời thoại

func _dialogue() -> Node:
	var dm := get_node_or_null("/root/DialogueManager")
	return dm if dm != null and bool(dm.call("is_active")) else null


func _say(id: String) -> bool:
	var dm := _dialogue()
	return dm != null and bool(dm.call("start", id))


## Rồng gục xong → lời thoại kết, rồi hoàn thành map (về Bản đồ thế giới). Autotest (không có lời thoại) thì thôi.
func _ending() -> void:
	if _dialogue() == null:
		return
	await get_tree().create_timer(ending_delay, false).timeout
	var dm := _dialogue()
	if dm == null or _lost:
		return
	if bool(dm.call("start", "mountain.ending", true)):
		while String(await dm.dialogue_finished) != "mountain.ending":
			pass
	var lvl := get_parent()
	if lvl and lvl.has_method("finish"):
		lvl.call("finish")


# ================================================================== mây + bão sét

func _build_clouds() -> void:
	if cloud_count <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cloud_color
	mat.roughness = 1.0
	mat.vertex_color_use_as_albedo = true
	mat.rim_enabled = true
	mat.rim = 0.35
	mat.rim_tint = 0.6
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = cloud_count
	var c := Vector3(global_position.x, 0.0, global_position.z)
	var i := 0
	# mây thành từng cụm: mỗi cụm 6–12 khối cầu chồng lên nhau
	while i < cloud_count:
		var a := rng.randf() * TAU
		var size := rng.randf_range(5.0, 11.0)
		# cụm mây (toả ±1,6×size) không được lấn vào sân: tâm cụm cách mép sàn đủ xa
		var r := maxf(lerpf(cloud_inner, cloud_outer, pow(rng.randf(), 0.8)), floor_radius + 8.0 + size * 1.8)
		# phía nam (+Z, sau lưng camera) mây thấp hơn để không che Foxy
		var south := clampf(sin(a), 0.0, 1.0)
		var base_y := rng.randf_range(-22.0, 6.0) - south * 10.0
		# vòng gần sân: mây nằm thấp dưới mặt sàn (camera nhìn từ trên xuống không bị che)
		if r < floor_radius + 45.0:
			base_y = minf(base_y, -10.0 - size * 0.9)
		var hub := c + Vector3(cos(a) * r, base_y, sin(a) * r)
		# chừa trống quanh cầu thang / chỗ Foxy xuất hiện (phía nam): mây ở đó hạ hẳn xuống dưới
		var to_stairs := Vector2(hub.x - c.x, maxf(0.0, (hub.z - c.z) - floor_radius - 25.0) if hub.z - c.z > floor_radius + 25.0 else 0.0)
		if hub.z - c.z > floor_radius - 10.0 and to_stairs.length() < 30.0:
			hub.y = rng.randf_range(-48.0, -36.0)
		var n := mini(rng.randi_range(6, 12), cloud_count - i)
		for k in n:
			var off := Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(-0.4, 0.8), rng.randf_range(-1.6, 1.6)) * size
			var sc := size * rng.randf_range(0.55, 1.0)
			var t := Transform3D(Basis().scaled(Vector3(sc * 1.25, sc * 0.8, sc * 1.25)), hub + off)
			mm.set_instance_transform(i, t)
			# dưới cụm hắt ánh dung nham đỏ, trên đỉnh xám sáng
			var lift := clampf((off.y / size + 0.4) / 1.2, 0.0, 1.0)
			mm.set_instance_color(i, Color(1.0, 0.72, 0.62).lerp(Color(1.15, 1.1, 1.1), lift))
			i += 1
	_clouds = MultiMeshInstance3D.new()
	_clouds.name = "CloudRing"
	_clouds.multimesh = mm
	_clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_clouds.top_level = true
	add_child(_clouds)
	_clouds.global_transform = Transform3D.IDENTITY


# ================================================================== tiện ích

func _lock_player(on: bool) -> void:
	if player == null:
		return
	if "cinematic_lock" in player:
		player.set("cinematic_lock", on)
	var h := player.get_node_or_null("Health")
	if h and not _lost:
		h.set("immune", on)
	if on and player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO


func _face_player_to(p: Vector3) -> void:
	if player and player.has_method("face_direction"):
		var d := _flat(p - player.global_position)
		if d.length_squared() > 0.01:
			player.call("face_direction", d.normalized(), true)


func _boss_clip(clip: String) -> float:
	return float(boss.call("_clip_len", clip)) if boss else 2.0


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
