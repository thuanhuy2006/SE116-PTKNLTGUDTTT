class_name KillCountEncounter
extends Node3D

## Trận "đếm quái" (mở màn Đầm lầy – trận bè, `Gameplay/RaftStage/RaftEncounter` trong swamp.tscn): sau `intro_delay` giây yên tĩnh, quái liên tục kéo tới; hạ đủ
## `target` con thì thắng (quái còn lại rút đi, bè cập bến `dock` (RaftLanding), lưu cờ `save_key`).
## - Đỉa (SwampLeech) trồi lên từ nước ở `water_points[i]` rồi nhảy lên bè tại `land_points[i]` (hai mảng cùng độ dài).
## - Ếch phun độc (SwampPoisonFrog) ngồi trên các chỗ nấp xa `frog_perches` (SwampPerch) – chỉ bắn Súng mới hạ được;
##   bị hạ thì chỗ đó `frog_respawn` giây sau mới có ếch mới. Ếch tính 1 con như đỉa.
## - `phases`: mỗi phần tử [từ_số_quái_đã_hạ, số_đỉa_tối_đa, số_ếch, giãn_cách_ra_đỉa_s]; lấy phần tử cuối có
##   từ_số_quái_đã_hạ <= kills. Lần đầu có ếch → lia camera tới chỗ nấp + nhắc dùng Súng.
## - Foxy chết / rơi xuống nước (Level gọi `on_player_respawned` qua group "arena"): chơi lại trận từ 0.
## - Mỗi lần vào / chơi lại màn đều phải đánh lại trận bè (cờ `save_key` chỉ ghi nhận đã qua). `skip_if_done` = true:
##   đã có cờ thì vào màn là bè đã cập bến, Foxy đứng ở bến (mặc định tắt).
## HUD (group "challenge"): `running` + `status_text()` → "Hạ quái: x / 20".

signal started
signal kill_counted(kills: int)
signal cleared

@export var title := "Trận bè"
@export var target := 20
@export var intro_delay := 6.0
@export var water_points := PackedVector3Array()
@export var land_points := PackedVector3Array()
@export var frog_perches: Array[NodePath] = []
@export var frog_respawn := 12.0
@export var phases: Array = [[0, 3, 0, 1.2], [5, 4, 1, 1.1], [10, 4, 2, 0.9], [15, 5, 3, 0.75]]
@export var save_key := "swamp_raft_done"
@export var skip_if_done := false
## Vào màn mà Level tiếp tục từ checkpoint đã lưu của màn này (SaveManager "resume") – Foxy đã qua trận bè từ trước →
## coi như đã thắng: bè đặt sẵn ở bến, không chạy trận (không thì quái vẫn kéo tới bè ở xa trong khi Foxy ở đảo khác)
@export var skip_on_resume := true
@export var drift: NodePath
@export var dock: NodePath
## Bè (SwampRaft): thắng thì mở cạnh viền phía bến (`open_north`)
@export var raft: NodePath
@export var dock_time := 3.5
## Tốc độ trôi lúc bè vào bến (m/s; lúc đánh 2,2)
@export var dock_cruise := 3.4
## Từ số quái đã hạ này trở đi ếch phun 2 cục nọc mỗi lần
@export var frog_volley_from := 10
## Điểm camera lia tới lúc mở màn (hướng bè đang trôi tới)
@export var intro_look := Vector3(0, 0, -30)

var running := false
var done := false
var kills := 0
var _leeches: Array = []
var _frogs := {}          # chỉ số chỗ nấp → ếch
var _perch_cd := {}       # chỉ số chỗ nấp → giây chờ có ếch mới
var _spawn_t := 0.0
var _frog_shown := false
var _round := 0           # tăng mỗi lần bắt đầu lại → hủy các hẹn giờ cũ
var _last_point := -1


func _ready() -> void:
	add_to_group("challenge")
	add_to_group("arena")
	if Engine.is_editor_hint():
		return
	_begin.call_deferred()


func _begin() -> void:
	if skip_on_resume and _resumed_here():
		finish_silently()
		return
	if skip_if_done and is_saved_done():
		_set_done_state()
		return
	_intro()


## Màn đang là current_scene và còn điểm lưu checkpoint của chính màn này → Level sẽ đưa Foxy tới đó
func _resumed_here() -> bool:
	var sc := get_tree().current_scene
	if sc == null or sc.scene_file_path == "" or not (sc == self or sc.is_ancestor_of(self)):
		return false
	var sm := get_tree().root.get_node_or_null("SaveManager")
	if sm == null:
		return false
	var r: Array = sm.call("checkpoint_of", sc.scene_file_path)
	return r.size() >= 2 and str(r[0]) == sc.scene_file_path


func is_saved_done() -> bool:
	var sm := get_tree().root.get_node_or_null("SaveManager")
	return sm != null and bool(sm.call("get_value", "progress", save_key, false))


## Màn đã qua: bè cập sẵn, Foxy đứng trên bến
func _set_done_state() -> void:
	done = true
	_open_raft()
	var d := get_node_or_null(dock)
	if d and d.has_method("set_arrived"):
		d.call("set_arrived")
	var dr := get_node_or_null(drift)
	if dr and dr.has_method("set_speed_now"):
		dr.call("set_speed_now", 0.0)
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if d and p and d.has_method("land_spawn"):
		var at: Vector3 = d.call("land_spawn")
		p.global_position = at
		var lv := get_parent()
		if lv and "respawn_position" in lv:
			lv.set("respawn_position", at)


func _intro() -> void:
	_round += 1
	var r := _round
	get_tree().call_group("hud", "flash_message", "Chiếc bè trôi vào Đầm lầy…", 2.5)
	await get_tree().create_timer(1.2, false).timeout   # đứng yên khi khung thoại mở màn đang dừng game
	if r != _round:
		return
	CameraFocus.show(self, intro_look, 1.6)
	await get_tree().create_timer(maxf(intro_delay - 1.2, 0.1), false).timeout
	if r != _round or done:
		return
	start()


func start() -> void:
	running = true
	kills = 0
	_spawn_t = 0.3
	started.emit()


func status_text() -> String:
	return "Hạ quái: %d / %d" % [kills, target]


func remaining() -> int:
	return maxi(target - kills, 0)


func phase() -> Array:
	var cur: Array = phases[0]
	for ph in phases:
		if kills >= int(ph[0]):
			cur = ph
	return cur


func alive_leeches() -> int:
	var n := 0
	for e in _leeches:
		if is_instance_valid(e) and not (e as ForestEnemy).is_dead():
			n += 1
	return n


func alive_frogs() -> int:
	var n := 0
	for k in _frogs:
		var f: Variant = _frogs[k]
		if is_instance_valid(f) and not (f as ForestEnemy).is_dead():
			n += 1
	return n


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not running:
		return
	var ph := phase()
	for k in _perch_cd.keys():
		_perch_cd[k] = float(_perch_cd[k]) - delta
	_spawn_t -= delta
	if _spawn_t <= 0.0 and alive_leeches() < int(ph[1]) and water_points.size() > 0:
		_spawn_t = float(ph[3])
		_spawn_leech()
	if alive_frogs() < int(ph[2]):
		_spawn_frog()


func _spawn_leech() -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var n := mini(water_points.size(), land_points.size())
	var picks: Array[int] = []
	for i in n:
		if i == _last_point:
			continue
		if p and Vector2(land_points[i].x - p.global_position.x, land_points[i].z - p.global_position.z).length() < 3.5:
			continue   # không trồi ngay sát chân Foxy
		picks.append(i)
	if picks.is_empty():
		for i in n:
			picks.append(i)
	var i: int = picks.pick_random()
	_last_point = i
	var e := SwampLeech.new()
	e.name = "Leech"
	e.detect_radius = 40.0
	e.leash_radius = 60.0
	add_child(e)
	_leeches.append(e)
	e.died.connect(_on_died)
	e.emerge(to_global(water_points[i]), to_global(land_points[i]))


func _spawn_frog() -> void:
	for idx in frog_perches.size():
		if _frogs.has(idx) and is_instance_valid(_frogs[idx]) and not (_frogs[idx] as ForestEnemy).is_dead():
			continue
		if float(_perch_cd.get(idx, 0.0)) > 0.0:
			continue
		var perch := get_node_or_null(frog_perches[idx]) as Node3D
		if perch == null:
			continue
		var at: Vector3 = perch.call("stand_point") if perch.has_method("stand_point") else perch.global_position
		var f := SwampPoisonFrog.new()
		f.name = "Frog"
		f.volley = 2 if kills >= frog_volley_from else 1
		add_child(f)
		f.global_position = at
		f.home = at
		var c := global_position + Vector3(0, 0, 0)
		f.face(c - at)
		_frogs[idx] = f
		f.died.connect(_on_frog_died.bind(idx))
		if not _frog_shown:
			_frog_shown = true
			f.restart_cycle(2.6)
			CameraFocus.show(self, at, 1.8)
			get_tree().call_group("hud", "flash_message", "Ếch phun độc nấp ngoài xa – chỉ Súng bắn tới! (bỏ qua cũng được)", 3.2)
		return   # mỗi khung tối đa 1 ếch


func _on_frog_died(e: ForestEnemy, idx: int) -> void:
	_perch_cd[idx] = frog_respawn
	_on_died(e)


func _on_died(_e: ForestEnemy) -> void:
	if not running:
		return
	kills += 1
	kill_counted.emit(kills)
	if kills >= target:
		_win()


func _win() -> void:
	running = false
	done = true
	_round += 1
	_clear_all(true)
	var sm := get_tree().root.get_node_or_null("SaveManager")
	if sm:
		sm.call("set_value", "progress", save_key, true)
	get_tree().call_group("hud", "flash_message", "Đã hạ đủ %d quái! Bè đang cập bến…" % target, 3.0)
	# bè trôi nhanh hơn một chút (`dock_cruise`), bờ hiện dần ra khỏi sương rồi chậm lại cập bến; cập xong mới mở viền
	var dr := get_node_or_null(drift)
	var d := get_node_or_null(dock)
	if d and d.has_method("approach"):
		if not d.is_connected("docked", _open_raft):
			d.connect("docked", _open_raft, CONNECT_ONE_SHOT)
		d.call("approach", dr, dock_cruise)
	elif dr and dr.has_method("stop"):
		dr.call("stop", dock_time)
		_open_raft()
	cleared.emit()


func _open_raft() -> void:
	var r := get_node_or_null(raft)
	if r and r.has_method("open_north"):
		r.call("open_north")


## Debug / test: coi như đã thắng trận bè – không cảnh, không lưu cờ: dọn quái, bè đặt sẵn ở bến, cảnh trôi dừng
func finish_silently() -> void:
	running = false
	done = true
	_round += 1
	_clear_all(false)
	var d := get_node_or_null(dock)
	if d and d.has_method("set_arrived"):
		d.call("set_arrived")
	var dr := get_node_or_null(drift)
	if dr and dr.has_method("set_speed_now"):
		dr.call("set_speed_now", 0.0)
	_open_raft()


## Dọn hết quái / nọc / vũng độc. `retreat`: quái lặn đi (thắng trận) thay vì biến mất ngay (chơi lại)
func _clear_all(retreat: bool) -> void:
	var all: Array = []
	all.append_array(_leeches)
	for k in _frogs:
		all.append(_frogs[k])
	for e in all:
		if not is_instance_valid(e) or (e as Node).is_queued_for_deletion():
			continue
		var fe := e as ForestEnemy
		if fe.died.is_connected(_on_died):
			fe.died.disconnect(_on_died)
		if fe.is_dead():
			continue   # đang chìm – tự xóa
		fe.set_active(false)
		if retreat:
			fe.visible = true
			fe.set_physics_process(false)
			var tw := fe.create_tween()
			tw.tween_property(fe, "global_position", fe.global_position + Vector3(0, -1.6, 0), 0.6)
			tw.tween_callback(fe.queue_free)
		else:
			fe.queue_free()
	_leeches.clear()
	_frogs.clear()
	_perch_cd.clear()
	var root := get_tree().current_scene if get_tree().current_scene else get_parent()
	for n in _all_children(root) + _all_children(get_parent()):
		if is_instance_valid(n) and (n is DesertAshAdder.VenomGlob or n is DesertAshAdder.PoisonPuddle or n is SwampPoisonFrog.FrogGlob):
			n.queue_free()


func _all_children(n: Node) -> Array[Node]:
	var out: Array[Node] = []
	if n:
		for c in n.get_children():
			out.append(c)
	return out


## Foxy chết / rơi xuống nước giữa trận → chơi lại từ 0
func on_player_respawned() -> void:
	if done:
		return
	running = false
	kills = 0
	_clear_all(false)
	_frog_shown = false
	get_tree().call_group("hud", "flash_message", "Thất bại – trận bè bắt đầu lại!", 2.0)
	_intro()
