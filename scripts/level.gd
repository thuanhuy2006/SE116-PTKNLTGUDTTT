class_name Level
extends Node3D

## Gốc của một màn chơi: quản lý điểm hồi sinh, rơi xuống vực và về đích.
## Tự tìm các node trong group "checkpoint", "kill_zone", "level_goal" (xem components/).

signal level_completed

@export var player: BaseCharacter
@export var spawn_point: Marker3D
## Hiện các nhãn ghi chú (node EditorNotes) khi chạy game
@export var show_notes_in_game := false

var respawn_position := Vector3.ZERO
@export var respawn_delay := 1.0
## LƯU / CHẾT (chỉ khi màn là current_scene – autotest add tay thì hồi sinh tại chỗ như cũ):
## - Chạm checkpoint nào cũng lưu (SaveManager "resume" = [map, tên checkpoint]) – thoát game giữa chừng, vào lại map
##   từ Bản đồ thế giới thì bắt đầu ở checkpoint đó (`_apply_resume`).
## - Rơi vực / rơi nước / chết đuối (KillZone `player_fell`): về checkpoint gần nhất, KHÔNG trừ máu (giữ nguyên máu).
## - Hết máu (`Health.died`) với `restart_on_death`:
##   · map (`restart_scene` trống): thua – chơi lại map từ ĐẦU (xóa điểm lưu + trạng thái vật đã phá / câu đố đã giải /
##     rương đã mở của map và màn boss của nó; Hổ phách về đúng số lúc bắt đầu lượt chơi map này).
##   · màn boss (`restart_scene` = map chứa nó): thua trận boss – nạp lại map đó ở CHECKPOINT GẦN NHẤT đã lưu (thoát game
##     giữa trận boss cũng vậy: màn boss không có checkpoint, điểm lưu vẫn là checkpoint của map).
## - Đang chơi dở map (chưa về đích): thoát ra vào lại vẫn giữ tiến trình (checkpoint + vật đã phá / câu đố đã giải).
## - Về đích (hoàn thành map): xóa sạch trạng thái của map + màn boss → khiêu chiến lại map cũ là chơi lại TỪ ĐẦU
##   (câu đố, đấu trường, quái canh, Hổ phách rơi sẵn, rương đều mới). Giữ: map đã mở / đã xong, vũ khí, tổng Hổ phách.
@export var restart_on_death := false
@export_file("*.tscn") var restart_scene := ""
## Thông báo khi về đích (hoàn thành map)
@export var complete_message := "Hoàn thành khu Rừng! Hệ sinh thái đã hồi sinh."
## Checkpoint group cũ (checkpoint trước boss) – giờ mọi checkpoint đều lưu; giữ hằng số cho code cũ tham chiếu
const RESUME_GROUP := "resume_checkpoint"
var is_respawning := false
## Chết (hết máu) khi đang chơi thật: chờ hoạt ảnh gục ngã bấy nhiêu giây → màn tối + chữ → về Menu chính
## Tối ưu theo khoảng cách (DistanceCuller): ẩn mesh nhỏ, mờ đèn, dừng hạt khi ở xa
@export var distance_culling := true
## Lưới an toàn (12/2026): Foxy ra ngoài vùng chơi (mặt phẳng XZ: x = position.x … end.x, z = position.y … end.y)
## hoặc rơi thấp hơn `bounds_min_y` → về checkpoint như rơi vực. Rect2 rỗng = tắt.
@export var play_bounds := Rect2()
@export var bounds_min_y := -30.0
var _bounds_t := 0.0
@export var death_anim_time := FallDeathFx.DEATH_TOTAL_REAL_SEC
## Chế độ Vô Tận: EndlessBossBridge đặt true và tự xử lý Foxy hết máu (Hồi sinh bằng Vàng / Tổng kết Run) –
## Level không chạy luồng chết của Cốt truyện (về Menu / chơi lại map). Mặc định false (Cốt truyện giữ nguyên).
@export var death_handled_externally := false
## Rơi vực / nước: màn tối dần (giây) → đưa về checkpoint → sáng dần
@export var fall_fade_out := 0.6
@export var fall_fade_in := 0.55
## Nhìn Foxy rơi / chìm bao lâu (giây) trước khi màn mờ đi
@export var fall_watch_time := 0.6
## Giữ màn tối có dòng chữ bao lâu (giây) trước khi sáng lại ở chỗ an toàn
@export var fall_text_hold := 0.7

func _ready() -> void:
	# Vật khôi phục trạng thái đã giải (cổng / cầu / bụi gai) không được lia camera lúc vừa vào màn
	if not Engine.is_editor_hint():
		CameraFocus.block()
	respawn_position = spawn_point.global_position if spawn_point else Vector3.ZERO
	if player:
		player.add_to_group("player")
		player.global_position = respawn_position
		var health := player.get_node_or_null("Health")
		if health:
			health.died.connect(func(): _on_player_died(player))
	for cp in get_tree().get_nodes_in_group("checkpoint"):
		cp.reached.connect(_on_checkpoint_reached)
	for kz in get_tree().get_nodes_in_group("kill_zone"):
		kz.player_fell.connect(_on_player_fell.bind(bool(kz.get("instant_respawn"))))
	for goal in get_tree().get_nodes_in_group("level_goal"):
		goal.reached.connect(_on_goal_reached)
	# Ẩn vật / tắt đèn / dừng hạt ở xa (chỉ lúc chơi – xem components/distance_culler.gd)
	if distance_culling and not Engine.is_editor_hint():
		var dc: Node = preload("res://components/distance_culler.gd").new()
		dc.name = "DistanceCuller"
		add_child(dc)
	# Mức đồ họa người chơi chọn (bóng mặt trời / glow) – autoload SettingsManager
	var settings := get_tree().root.get_node_or_null("SettingsManager")
	if settings and not Engine.is_editor_hint():
		settings.call("apply_graphics_to", self)
	var notes := get_node_or_null("EditorNotes")
	if notes:
		notes.visible = show_notes_in_game
	if not Engine.is_editor_hint():
		_persist_enemies()
	# 12/2026: vào lại từ checkpoint đã lưu → đặt Foxy + camera ngay tại checkpoint trong _ready (không chờ khung sau –
	# trước đây có lúc thấy đầu map vài khung rồi mới dịch chuyển). Màn che đen tới khi khung đầu tiên vẽ xong.
	if not Engine.is_editor_hint() and is_inside_tree() and get_tree().current_scene == self:
		_apply_resume()
	else:
		_apply_resume.call_deferred()


static func _save_manager() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("SaveManager") if ml else null


## Vào màn từ menu mà còn điểm lưu checkpoint trước boss của màn này → bắt đầu ở đó
func _apply_resume() -> void:
	if not is_inside_tree() or get_tree().current_scene != self or scene_file_path == "":
		return
	var sm := _save_manager()
	if sm == null:
		return
	var r: Variant = sm.call("get_value", "resume", "checkpoint", null)
	var resuming: bool = r is Array and (r as Array).size() >= 2 and r[0] == scene_file_path
	# bắt đầu lượt chơi map mới (không tiếp tục từ checkpoint) → nhớ tổng Hổ phách lúc này
	if map_path() == scene_file_path and (not resuming or sm.call("get_value", "run", _amber_key(scene_file_path), null) == null):
		sm.call("set_value", "run", _amber_key(scene_file_path), GameMaterials.snapshot())
	if not resuming:
		return
	CameraFocus.block()
	_cover_until_drawn()
	var cp := find_child(str(r[1]), true, false) as Node3D
	if cp == null:
		return
	if cp is Checkpoint:
		(cp as Checkpoint).activated = true
		Checkpoint._current = cp as Checkpoint
		cp.call("_apply_look")
	respawn_position = cp.call("get_respawn_position") if cp.has_method("get_respawn_position") else cp.global_position + Vector3.UP * 0.5
	if player:
		player.global_position = respawn_position
		player.velocity = Vector3.ZERO
		if player.has_method("reset_physics_interpolation"):
			player.reset_physics_interpolation()


## 12/2026: quái ĐẶT SẴN trong màn bị hạ thì nhớ lại (SaveManager "progress_world", như cổng / câu đố đã giải) → thoát
## game / thua trận boss rồi vào lại từ checkpoint, quái đã hạ không xuất hiện lại. Xóa theo luật cũ của tiến trình map
## (`reset_map_progress`): chết trong map (chơi lại từ đầu) hoặc hoàn thành map rồi chơi lại.
## KHÔNG nhớ: quái sinh ra lúc chơi (thỏ sói tru gọi, ấu trùng, lính boss, quái phục kích – không có `owner`), quái trong
## trận đấu trường / đợt quái (tự quản lý đợt), boss.
func _persist_enemies() -> void:
	var sm := _save_manager()
	if sm == null or scene_file_path == "":
		return
	for e in get_tree().get_nodes_in_group("enemy"):
		var n := e as Node
		if n == null or n.owner == null or n.is_in_group("boss") or not is_ancestor_of(n) or _in_encounter(n):
			continue
		if bool(sm.call("is_cleared", n)):
			n.remove_from_group("enemy")
			n.process_mode = Node.PROCESS_MODE_DISABLED
			n.queue_free()
			continue
		var argc := 0
		if n.has_signal("died"):
			for sg in n.get_signal_list():
				if sg.name == "died":
					argc = (sg.args as Array).size()
			n.connect("died", _mark_enemy.bind(n).unbind(argc), CONNECT_ONE_SHOT)
		# quái không có tín hiệu died: hạ xong tự queue_free → nhớ lúc rời cây (màn bị gỡ / đổi màn thì không bị đánh dấu)
		n.tree_exiting.connect(func() -> void:
			if is_instance_valid(n) and n.is_queued_for_deletion() and not is_queued_for_deletion():
				_mark_enemy(n), CONNECT_ONE_SHOT)


func _in_encounter(n: Node) -> bool:
	var p := n.get_parent()
	while p != null and p != self:
		if p is ArenaEncounter or p is EnemyWave or p is KillCountEncounter or p is BossArena:
			return true
		p = p.get_parent()
	return false


func _mark_enemy(n: Node) -> void:
	var sm := _save_manager()
	if sm != null and is_instance_valid(n) and n.is_inside_tree():
		sm.call("mark_cleared", n)


## Che đen toàn màn ngay lập tức, đợi vài khung đã vẽ ở chỗ mới rồi sáng dần (không lộ đầu map / camera lướt)
func _cover_until_drawn() -> void:
	var fade := ScreenFade.get_or_create(self)
	if not fade.is_node_ready():
		await fade.ready
	fade.cover()
	for i in 3:
		await get_tree().process_frame
	if is_inside_tree():
		await ScreenFade.fade_in(self, 0.45)

## Chơi lại map từ đầu: xóa điểm lưu checkpoint của map + trạng thái vật / câu đố của map (SaveManager "progress_world",
## khóa "đường dẫn map::đường dẫn node")
static func reset_map_progress(sm: Node, map_path: String) -> void:
	var paths: Array = [map_path]
	var boss := map_boss_scene(map_path)
	if boss != "":
		paths.append(boss)
	paths.append_array(map_part_scenes(map_path))
	var r: Variant = sm.call("get_value", "resume", "checkpoint", null)
	if r is Array and (r as Array).size() >= 1 and paths.has(str(r[0])):
		sm.call("set_value", "resume", "checkpoint", null)
	for sec_key in [["progress_world", "cleared_nodes"], ["progress_chests", "opened"]]:
		var list: Variant = sm.call("get_value", sec_key[0], sec_key[1], [])
		if not (list is Array):
			continue
		var kept: Array = []
		for k in list:
			if not _key_in(str(k), paths):
				kept.append(k)
		if kept.size() != (list as Array).size():
			sm.call("set_value", sec_key[0], sec_key[1], kept)
	var states: Variant = sm.call("get_value", "progress_world", "node_states", {})
	if states is Dictionary:
		var d: Dictionary = (states as Dictionary).duplicate()
		var changed := false
		for k in d.keys():
			if _key_in(str(k), paths):
				d.erase(k)
				changed = true
		if changed:
			sm.call("set_value", "progress_world", "node_states", d)


static func _key_in(key: String, paths: Array) -> bool:
	for pth in paths:
		if key.begins_with(str(pth) + "::"):
			return true
	return false


## Màn boss của map (GameManager.LEVELS[i].boss) – "" nếu không có
static func map_boss_scene(map_path: String) -> String:
	var ml := Engine.get_main_loop() as SceneTree
	var gm := ml.root.get_node_or_null("GameManager") if ml else null
	if gm == null:
		return ""
	for lv in gm.get("LEVELS"):
		if str(lv.get("scene", "")) == map_path:
			return str(lv.get("boss", ""))
	return ""


## Các scene khác thuộc map (GameManager.LEVELS[i].parts – hang Núi)
static func map_part_scenes(map_path: String) -> Array:
	var ml := Engine.get_main_loop() as SceneTree
	var gm := ml.root.get_node_or_null("GameManager") if ml else null
	if gm == null:
		return []
	for lv in gm.get("LEVELS"):
		if str(lv.get("scene", "")) == map_path:
			return (lv.get("parts", []) as Array).duplicate()
	return []


## Map chứa màn này (màn boss → map của nó)
func map_path() -> String:
	return restart_scene if restart_on_death and restart_scene != "" else scene_file_path


## Số nguyên liệu (mọi loại – `GameMaterials.snapshot()`) lúc bắt đầu lượt chơi map (SaveManager "run") – chết chơi
## lại từ đầu map thì trả về số này
static func _amber_key(map: String) -> String:
	return "amber_start::" + map


func _on_checkpoint_reached(checkpoint: Node3D) -> void:
	# checkpoint trong màn boss chỉ dùng tại chỗ – điểm lưu vẫn là checkpoint của map chứa nó
	if get_tree().current_scene == self and scene_file_path != "" and map_path() == scene_file_path:
		var sm := _save_manager()
		if sm:
			sm.call("set_value", "resume", "checkpoint", [scene_file_path, String(checkpoint.name)])
	respawn_position = Vector3(checkpoint.global_position.x, checkpoint.global_position.y + 0.5, checkpoint.global_position.z)
	if checkpoint.has_method("get_respawn_position"):
		respawn_position = checkpoint.get_respawn_position()

## Rơi vực / rơi nước: về checkpoint gần nhất, giữ nguyên máu
func _on_player_fell(body: Node3D, instant: bool = false) -> void:
	_respawn(body, instant, false)


## Hết máu: map → chơi lại từ đầu map; màn boss → về checkpoint gần nhất của map (xem đầu file)
func _on_player_died(body: Node3D) -> void:
	if death_handled_externally:
		return
	_respawn(body, false, true)


func _respawn(body: Node3D, instant: bool, died: bool) -> void:
	if is_respawning:
		return
	# Đang chơi thật (màn là current_scene): chết → hoạt ảnh gục ngã rồi về Menu; rơi → chuyển cảnh tối/sáng
	if is_inside_tree() and get_tree().current_scene == self:
		if died:
			_death_to_menu(body)
		else:
			_fall_with_fade(body)
		return
	if instant:
		if body is CharacterBody3D:
			body.velocity = Vector3.ZERO
		body.global_position = respawn_position
		if "_air_top_y" in body:
			body.set("_air_top_y", body.global_position.y)
		is_respawning = false
		get_tree().call_group("arena", "on_player_respawned")
		return
	is_respawning = true
	
	if body is CharacterBody3D:
		body.velocity = Vector3.ZERO
	body.set_physics_process(false)
	body.hide()
		
	await get_tree().create_timer(respawn_delay).timeout
	if not is_inside_tree():
		return
		
	if died and restart_on_death and get_tree().current_scene == self:
		var sm := _save_manager()
		if restart_scene == "":
			get_tree().call_group("hud", "flash_message", "Thất bại – chơi lại từ đầu map", 1.6)
			if sm:
				reset_map_progress(sm, scene_file_path)
				var a0: Variant = sm.call("get_value", "run", _amber_key(scene_file_path), null)
				if a0 is Dictionary:
					GameMaterials.restore(a0)
		else:
			get_tree().call_group("hud", "flash_message", "Thất bại – quay lại checkpoint gần nhất", 1.6)
		load("res://components/region_travel.gd").call("restart", self, restart_scene)
		return
	body.global_position = respawn_position
	var health := body.get_node_or_null("Health")
	if health and died:
		health.heal_full()
	body.show()
	body.set_physics_process(true)
	is_respawning = false
	# Đấu trường đang đánh dở thì tạm dừng + mở cổng (ArenaEncounter.on_player_respawned)
	get_tree().call_group("arena", "on_player_respawned")

## Hết máu (12/2026): Foxy gục ngã tại chỗ (state Dead) → đợi hết hoạt ảnh → màn tối + "Foxy đã gục ngã..." → Menu chính.
## Tiến trình: map chơi lại từ đầu như trước (`restart_on_death` + map); màn boss giữ checkpoint gần nhất của map.
func _death_to_menu(body: Node3D) -> void:
	is_respawning = true
	if body is CharacterBody3D:
		(body as CharacterBody3D).velocity = Vector3.ZERO
	# 12/2026: chậm lại một nhịp, mất màu + viền đỏ, camera tiến gần (FallDeathFx) – chạy song song hoạt ảnh gục
	FallDeathFx.death_begin(self, body)
	# chờ theo thời gian THẬT (game đang chậm 0,4×) – xong hoạt ảnh gục + giữ ~1 s rồi mới tối màn
	await get_tree().create_timer(death_anim_time, true, false, true).timeout
	if not is_inside_tree():
		return
	if restart_on_death and restart_scene == "":
		var sm := _save_manager()
		if sm:
			reset_map_progress(sm, scene_file_path)
			var a0: Variant = sm.call("get_value", "run", _amber_key(scene_file_path), null)
			if a0 is Dictionary:
				GameMaterials.restore(a0)
	await ScreenFade.fade_out(self, 1.0, "Foxy đã gục ngã...")
	FallDeathFx.death_end(self)
	await get_tree().create_timer(0.9).timeout
	var fade := ScreenFade.get_or_create(self)
	fade.reveal_after_scene_change(0.8)
	var gm := get_tree().root.get_node_or_null("GameManager")
	if gm and gm.has_method("go_to_title"):
		gm.call("go_to_title")
	else:
		get_tree().change_scene_to_file("res://ui/title/title_screen.tscn")


## Rơi vực / nước (12/2026): màn tối dần → đưa về checkpoint gần nhất (giữ máu) → sáng dần
func _fall_with_fade(body: Node3D) -> void:
	is_respawning = true
	# 12/2026: cho người chơi THẤY mình rơi – nước bắn tung + Foxy chìm / camera đứng lại nhìn Foxy rơi khuất,
	# rồi mờ dần kèm dòng chữ, quay lại chỗ an toàn có vòng sáng (FallDeathFx). Không trừ máu.
	var kind := str(body.get_meta(&"fall_kind", "void"))
	if body.has_meta(&"fall_kind"):
		body.remove_meta(&"fall_kind")
	if "cinematic_lock" in body:
		body.set("cinematic_lock", true)
	if kind == "water":
		body.set_physics_process(false)
		if body is CharacterBody3D:
			(body as CharacterBody3D).velocity = Vector3.ZERO
	var text := FallDeathFx.fall_begin(self, body, kind)
	await get_tree().create_timer(fall_watch_time).timeout
	if not is_inside_tree():
		return
	await ScreenFade.fade_out(self, fall_fade_out, text)
	if not is_inside_tree():
		return
	body.set_physics_process(false)
	if body is CharacterBody3D:
		(body as CharacterBody3D).velocity = Vector3.ZERO
	FallDeathFx.fall_reset(body)
	body.global_position = respawn_position
	if "_air_top_y" in body:
		body.set("_air_top_y", body.global_position.y)
	get_tree().call_group("arena", "on_player_respawned")
	await get_tree().create_timer(fall_text_hold).timeout
	body.set_physics_process(true)
	if "cinematic_lock" in body:
		body.set("cinematic_lock", false)
	is_respawning = false
	FallDeathFx.respawn_flash(body)
	await ScreenFade.fade_in(self, fall_fade_in)


func _on_goal_reached() -> void:
	print("Hoàn thành màn: ", name)
	var sm := _save_manager()
	if sm:
		sm.call("set_value", "resume", "checkpoint", null)
		# xong map: khiêu chiến lại sau này là chơi lại từ đầu
		if map_path() != "":
			reset_map_progress(sm, map_path())
			sm.call("set_value", "run", _amber_key(map_path()), null)
	get_tree().call_group("hud", "flash_message", complete_message, 6.0)
	level_completed.emit()



func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_instance_valid(player) or is_respawning:
		return
	_bounds_t -= delta
	if _bounds_t > 0.0:
		return
	_bounds_t = 0.25
	var p := player.global_position
	var out := p.y < bounds_min_y
	if play_bounds.has_area():
		out = out or not play_bounds.has_point(Vector2(p.x, p.z))
	if out:
		_on_player_fell(player)
