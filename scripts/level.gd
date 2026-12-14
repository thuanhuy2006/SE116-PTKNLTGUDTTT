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
const MESH_MERGE := preload("res://components/perf/mesh_merge.gd")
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
@export var death_anim_time := 2.4
## Chế độ Vô Tận: EndlessBossBridge đặt true và tự xử lý Foxy hết máu (Hồi sinh bằng Vàng / Tổng kết Run) –
## Level không chạy luồng chết của Cốt truyện (về Menu / chơi lại map). Mặc định false (Cốt truyện giữ nguyên).
@export var death_handled_externally := false
## Rơi vực / nước: màn tối dần (giây) → đưa về checkpoint → sáng dần
@export var fall_fade_out := 0.45
@export var fall_fade_in := 0.55
## Vào màn (chơi thật): màn tải (LoadingScreen – "ĐANG TẢI... %") trong lúc vẽ trước shader của màn (ShaderWarmup –
## WebGL không lưu shader đã biên dịch nên bản web lần nào cũng phải biên dịch; không vẽ trước thì khung đầu đứng
## 5–23 s và khựng khi quái / hiệu ứng hiện ra lần đầu). Game tạm dừng tới khi xong. Autotest (--script) bỏ qua, trừ
## khi SceneTree có meta "warmup_test".
@export var warmup_shaders := true

## Mô hình .glb tĩnh gồm nhiều mảnh (mỗi mảnh 1 lần vẽ): gộp mỗi vật thành 1 mesh / vật liệu lúc vào màn. Đo ở Ngã Tư map
## Sa mạc: 2 khối đá đẩy + bệ reset + 2 ổ khối = ~450 lần vẽ (cả khung hình nên ~150). Chỉ thêm model mà KHÔNG có code
## nào tìm / đổi từng mảnh của nó sau lúc vào màn (đổi vật liệu thì phải xong trong `_ready` – vật liệu được giữ nguyên).
const MERGE_MODELS := [
	"res://assets/models/puzzles/desert/desert_step_block_1cell.glb",
	"res://assets/models/puzzles/desert/desert_step_block_2cell.glb",
	"res://assets/models/puzzles/desert/desert_socket_plate_1cell.glb",
	"res://assets/models/puzzles/desert/desert_socket_plate_2cell.glb",
	"res://assets/models/puzzles/desert/desert_reset_pedestal.glb",
	"res://assets/models/desert/desert_tent_small.glb",
	"res://assets/models/desert/desert_tent_large.glb",
	"res://assets/models/desert/desert_campfire.glb",
]


func _merge_static_models(root: Node) -> void:
	for n in root.find_children("*", "Node3D", true, false):
		if n.scene_file_path in MERGE_MODELS:
			MESH_MERGE.merge(n as Node3D, 2, "Merged", true)


func _ready() -> void:
	LoadingScreen.mark("_ready các node con")
	respawn_position = spawn_point.global_position if spawn_point else Vector3.ZERO
	if player:
		player.add_to_group("player")
		player.global_position = respawn_position
		_reset_interp(player)
		var health := player.get_node_or_null("Health")
		if health:
			health.died.connect(func(): _on_player_died(player))
	for cp in get_tree().get_nodes_in_group("checkpoint"):
		cp.reached.connect(_on_checkpoint_reached)
	for kz in get_tree().get_nodes_in_group("kill_zone"):
		kz.player_fell.connect(_on_player_fell.bind(bool(kz.get("instant_respawn"))))
	for goal in get_tree().get_nodes_in_group("level_goal"):
		goal.reached.connect(_on_goal_reached)
	# Bậc thang (mỗi bậc 2 khối): mỗi cầu thang gộp còn 2 lần vẽ
	var stairs := get_node_or_null("Stairs")
	if stairs != null and not Engine.is_editor_hint():
		for st in stairs.get_children():
			if st is Node3D:
				MESH_MERGE.merge(st)
	LoadingScreen.mark("gộp bậc thang")
	if not Engine.is_editor_hint():
		_merge_static_models(self)
	LoadingScreen.mark("gộp model")
	# Điện thoại: gộp hình cây thành MultiMesh theo khung hình (components/perf/tree_batcher.gd) – trước DistanceCuller
	# (cây đã gộp tự cull theo ô, đỡ quét thừa 2.610 cây) và trước khi vẽ trước shader
	if not Engine.is_editor_hint():
		load("res://components/perf/tree_batcher.gd").call("batch_level", self)
	LoadingScreen.mark("gộp cây")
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
	_apply_resume.call_deferred()
	LoadingScreen.mark("Level._ready")
	if warmup_shaders and not Engine.is_editor_hint():
		_warmup.call_deferred()


## Vẽ trước shader khi màn vừa thành current_scene (vào từ menu, chết chơi lại, Cổng Rễ nạp màn mới). Màn giữ trong
## bộ nhớ rồi gắn lại (RegionTravel) không chạy lại _ready nên không vẽ lại.
func _warmup() -> void:
	if not is_inside_tree() or get_tree().current_scene != self:
		return
	var tree := get_tree()
	if tree.get_script() != null and not tree.has_meta("warmup_test"):
		return
	if tree.has_meta(&"no_warmup"):   # công cụ đo (`PerfBench` `nowarm=1`): bỏ vẽ trước – đo phần còn lại của thời gian vào màn
		return
	# vào từ menu / qua cổng thì màn tải đang mở sẵn – giữ tiếp; chết chơi lại / F6 thì hiện ngay (chưa thấy màn chơi)
	var ls := LoadingScreen.open(self, 0.0)
	var base := ls.progress()
	var was_paused := tree.paused
	tree.paused = true
	var group := scene_file_path
	var gm := tree.root.get_node_or_null("GameManager")
	if gm and gm.has_method("_index_of_scene"):
		var i: int = gm.call("_index_of_scene", scene_file_path)
		if i >= 0:
			group = "map%d" % i
	LoadingScreen.mark("bắt đầu vẽ trước")
	# điện thoại: màn tải chỉ chờ phần cần ngay; lưới vật che, SFX, shader ngoài khung hình làm dần trong lúc chơi
	var settings := tree.root.get_node_or_null("SettingsManager")
	var split: bool = settings != null and bool(settings.call("is_mobile")) and not tree.has_meta(&"warmup_full")
	get_tree().call_group(&"camera_occlusion_controller", &"prepare", split)
	LoadingScreen.mark("lưới vật che")
	var am := tree.root.get_node_or_null("AudioManager")
	if am and am.has_method("prepare_sfx"):
		am.call("prepare_sfx", split)
		am.call("prepare_bgm", scene_file_path, split)
	LoadingScreen.mark("âm thanh")
	var dm := tree.root.get_node_or_null("DialogueManager")
	if dm:
		dm.call("prepare_begin", self)
	LoadingScreen.mark("lời thoại")
	await ShaderWarmup.warm(self, func(t: float) -> void:
		ls.report(base + (1.0 - base) * t), group, split)
	LoadingScreen.mark("shader")
	if is_instance_valid(dm):
		dm.call("prepare_end")
	tree.paused = was_paused
	ls.release()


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
		_reset_interp(player)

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
		_reset_interp(body)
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
	_reset_interp(body)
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
	await get_tree().create_timer(death_anim_time).timeout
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
	if body is CharacterBody3D:
		(body as CharacterBody3D).velocity = Vector3.ZERO
	await ScreenFade.fade_out(self, fall_fade_out)
	if not is_inside_tree():
		return
	body.set_physics_process(false)
	if body is CharacterBody3D:
		(body as CharacterBody3D).velocity = Vector3.ZERO
	body.global_position = respawn_position
	_reset_interp(body)
	if "_air_top_y" in body:
		body.set("_air_top_y", body.global_position.y)
	get_tree().call_group("arena", "on_player_respawned")
	await get_tree().create_timer(0.15).timeout
	body.set_physics_process(true)
	is_respawning = false
	await ScreenFade.fade_in(self, fall_fade_in)


static func _reset_interp(body: Node3D) -> void:
	if body == null:
		return
	body.reset_physics_interpolation()
	var piv := body.get("camera_pivot") as Node3D
	if piv != null:
		piv.reset_physics_interpolation()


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
