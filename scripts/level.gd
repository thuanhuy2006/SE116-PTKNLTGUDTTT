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
##   Mỗi map nhớ checkpoint riêng (`SaveManager.save_checkpoint` / `checkpoint_of`) – sang map khác không mất.
## - Hết máu (`Health.died`): gục ngã → Menu chính; chơi tiếp map đó → đứng ở CHECKPOINT GẦN NHẤT, tiến trình giữ
##   nguyên (quái đã hạ, vật đã phá, câu đố, rương, nguyên liệu). `restart_scene` (màn boss) = map chứa nó: thua / thoát
##   giữa trận boss thì vào lại map ở checkpoint của map (màn boss không có checkpoint).
## - Đang chơi dở map (chưa về đích): thoát ra vào lại cũng như trên.
## - Về đích (hoàn thành map): xóa sạch trạng thái của map + màn boss → khiêu chiến lại map cũ là chơi lại TỪ ĐẦU
##   (câu đố, đấu trường, quái canh, Hổ phách rơi sẵn, rương đều mới). Giữ: map đã mở / đã xong, vũ khí, tổng Hổ phách.
@export var restart_on_death := false
@export_file("*.tscn") var restart_scene := ""
## Thông báo khi về đích (hoàn thành map)
@export var complete_message := "Hoàn thành khu Rừng! Hệ sinh thái đã hồi sinh."
const MESH_MERGE := preload("res://components/perf/mesh_merge.gd")
const SHADOW_PROXY := preload("res://components/perf/shadow_proxy.gd")
## Checkpoint group cũ (checkpoint trước boss) – giờ mọi checkpoint đều lưu; giữ hằng số cho code cũ tham chiếu
const FlashLight := preload("res://components/perf/flash_light.gd")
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
## Level không chạy luồng chết của Cốt truyện (về Menu). Mặc định false (Cốt truyện giữ nguyên).
@export var death_handled_externally := false
## Rơi vực / nước: màn tối dần (giây) → đưa về checkpoint → sáng dần
@export var fall_fade_out := 0.6
@export var fall_fade_in := 0.55
## Nhìn Foxy rơi / chìm bao lâu (giây) trước khi màn mờ đi
@export var fall_watch_time := 0.6
## Giữ màn tối có dòng chữ bao lâu (giây) trước khi sáng lại ở chỗ an toàn
@export var fall_text_hold := 0.7
## Vào màn (chơi thật): màn tải (LoadingScreen – "ĐANG TẢI... %") trong lúc vẽ trước shader của màn (ShaderWarmup –
## WebGL không lưu shader đã biên dịch nên bản web lần nào cũng phải biên dịch; không vẽ trước thì khung đầu đứng
## 5–23 s và khựng khi quái / hiệu ứng hiện ra lần đầu). Game tạm dừng tới khi xong. Autotest (--script) bỏ qua, trừ
## khi SceneTree có meta "warmup_test".
@export var warmup_shaders := true
## Tắt = màn này không ghi / không đọc tiến trình (checkpoint, quái đã hạ, vật đã phá) – vào lại luôn như mới. Dùng khi đang dựng, thử map
@export var save_progress := true
## Đèn điểm chỉ chiếu mặt đất, Foxy và Boss / quái (`FlashLight`), không chiếu lên hiệu ứng – bớt biến thể shader phải dịch.
## Phòng có đèn đặt sẵn (đuốc, dung nham) thì bật thêm `room_lit`.
@export var flash_lights_marked := false
## Cùng `flash_lights_marked`: mọi đồ đạc có sẵn trong phòng cũng nhận đèn như thường (Pharaoh, Hỏa Long)
@export var room_lit := false
## Cùng `room_lit`: vật chỉ nhận đèn chớp, bỏ qua đèn đặt sẵn (sàn nằm trên các đèn dung nham)
@export var flash_only: Array[NodePath] = []
## Cùng `room_lit`: đèn phủ cả sân đánh, lúc nào cũng bật (xem `FlashLight.STEADY_GROUP`)
@export var steady_lights: Array[NodePath] = []
## Gộp mesh mỗi NODE CON của các node này thành một (cột dựng từ nhiều khối – vẫn mờ riêng từng cột khi che camera)
@export var merge_each: Array[NodePath] = []
## Gộp mọi mesh dưới node này thành một (chi tiết trang trí không bao giờ che Foxy)
@export var merge_all: Array[NodePath] = []
## Bóng mặt trời của mọi vật đứng yên dưới các node này vẽ bằng một khối (`ShadowProxy`), trừ các nhánh `shadow_own`
@export var shadow_static: Array[NodePath] = []
## Nhánh vẫn tự đổ bóng: vật di chuyển, vật mờ đi khi che Foxy
@export var shadow_own: Array[NodePath] = []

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


func _enter_tree() -> void:
	if flash_lights_marked and not Engine.is_editor_hint():
		FlashLight.join(self)


func _exit_tree() -> void:
	if flash_lights_marked and not Engine.is_editor_hint():
		FlashLight.leave(self)


func _merge_room() -> void:
	for path in merge_each:
		var n := get_node_or_null(path)
		if n != null:
			for c in n.get_children():
				if c is Node3D:
					MESH_MERGE.merge(c)
	for path in merge_all:
		var n := get_node_or_null(path) as Node3D
		if n != null:
			MESH_MERGE.merge(n)


func _mark_flash_receivers() -> void:
	if room_lit:
		for c in get_children():
			if c != player:
				FlashLight.mark_under(c)
		if player:
			FlashLight.mark_under(player, true)
		for path in flash_only:
			var n := get_node_or_null(path)
			if n != null:
				FlashLight.mark_under(n, false, FlashLight.LAYER)
		for path in steady_lights:
			var n := get_node_or_null(path)
			if n != null:
				n.add_to_group(FlashLight.STEADY_GROUP)
		return
	for n: Node in find_children("*", "", true, false):
		if n is ForestTerrain:
			FlashLight.mark_under(n)
		elif n is CharacterBody3D:
			FlashLight.mark_under(n, true)


func _ready() -> void:
	if not Engine.is_editor_hint():
		_merge_room()
	if flash_lights_marked and not Engine.is_editor_hint():
		_mark_flash_receivers()
	# Vật khôi phục trạng thái đã giải (cổng / cầu / bụi gai) không được lia camera lúc vừa vào màn
	if not Engine.is_editor_hint():
		CameraFocus.block()
	_loading_mark("_ready các node con")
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
	_loading_mark("gộp bậc thang")
	if not Engine.is_editor_hint():
		_merge_static_models(self)
	_loading_mark("gộp model")
	# Điện thoại: gộp hình cây thành MultiMesh theo khung hình (components/perf/tree_batcher.gd) – trước DistanceCuller
	# (cây đã gộp tự cull theo ô, đỡ quét thừa 2.610 cây) và trước khi vẽ trước shader
	if not Engine.is_editor_hint():
		load("res://components/perf/tree_batcher.gd").call("batch_level", self)
	_loading_mark("gộp cây")
	# Ẩn vật / tắt đèn / dừng hạt ở xa (chỉ lúc chơi – xem components/distance_culler.gd)
	if distance_culling and not Engine.is_editor_hint():
		var dc: Node = preload("res://components/distance_culler.gd").new()
		dc.name = "DistanceCuller"
		add_child(dc)
	# Mức đồ họa người chơi chọn (bóng mặt trời / glow) – autoload SettingsManager
	var settings := get_tree().root.get_node_or_null("SettingsManager")
	if settings and not Engine.is_editor_hint():
		settings.call("apply_graphics_to", self)
	if not Engine.is_editor_hint() and not shadow_static.is_empty():
		SHADOW_PROXY.build(self, shadow_static, shadow_own)   # sau khi mức đồ họa quyết định có bóng mặt trời hay không
	var notes := get_node_or_null("EditorNotes")
	if notes:
		notes.visible = show_notes_in_game
	if not Engine.is_editor_hint():
		_persist_enemies()
	# Bảng dịch chuyển F1 – chỉ khi chạy từ Godot editor, game đã xuất không có
	if not Engine.is_editor_hint() and OS.has_feature("editor"):
		var dw: GDScript = load("res://components/debug/debug_warp.gd")
		if dw and dw.call("wanted", get_tree()):
			add_child(dw.new())
	# 12/2026: vào lại từ checkpoint đã lưu → đặt Foxy + camera ngay tại checkpoint trong _ready (không chờ khung sau).
	if not Engine.is_editor_hint() and is_inside_tree() and get_tree().current_scene == self:
		_apply_resume()
	else:
		_apply_resume.call_deferred()
	_loading_mark("Level._ready")
	if warmup_shaders and not Engine.is_editor_hint():
		_warmup.call_deferred()
	if not Engine.is_editor_hint():
		_start_checkpoint.call_deferred()


## Vào màn từ đầu (không tiếp tục từ điểm lưu): checkpoint cạnh chỗ xuất phát tự kích hoạt, có hiệu ứng, ngay khi màn tải vừa đóng.
## Màn không có checkpoint gần đó (Đầm lầy – bắt đầu trên bè; hang Núi) thì thôi.
const START_CHECKPOINT_RANGE := 8.0
## Vừa sang màn này qua một lối đi dài (nửa sau Rừng đêm): lưu sẵn checkpoint này, KHÔNG thắp – thoát ngay lúc đó thì vào lại vẫn ở màn này,
## còn Foxy đi tới nơi thì checkpoint vẫn bừng sáng như thường
@export var arrival_checkpoint: NodePath

func _start_checkpoint() -> void:
	if not is_inside_tree() or get_tree().current_scene != self or player == null:
		return
	var best: Checkpoint
	for c in get_tree().get_nodes_in_group("checkpoint"):
		var cp := c as Checkpoint
		if cp == null or not is_ancestor_of(cp):
			continue
		if cp.is_current():
			return   # tiếp tục từ điểm lưu
		if cp.global_position.distance_to(player.global_position) < START_CHECKPOINT_RANGE and (best == null
				or cp.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position)):
			best = cp
	if best == null:
		var ac := get_node_or_null(arrival_checkpoint)
		var sm := _save_manager()
		if ac and sm:
			var r: Array = sm.call("checkpoint_of", scene_file_path)
			if r.size() < 2 or str(r[0]) != scene_file_path:      # điểm lưu cũ còn ở nửa kia của map
				sm.call("save_checkpoint", scene_file_path, String(ac.name))
		return
	var gm := get_tree().root.get_node_or_null("GameManager")
	while gm != null and gm.call("is_loading_open"):
		await get_tree().process_frame
		if not is_inside_tree():
			return
	await get_tree().create_timer(0.35, false).timeout
	if not is_instance_valid(best) or not is_instance_valid(player) or not best.is_inside_tree() or best.is_current():
		return
	# Foxy đã được đưa đi chỗ khác trong lúc chờ (DebugStart) → đừng kéo điểm hồi sinh về chỗ xuất phát
	if best.global_position.distance_to(player.global_position) < START_CHECKPOINT_RANGE:
		best.activate(player)


func _loading_mark(label: String) -> void:
	var gm := get_tree().root.get_node_or_null("GameManager") if is_inside_tree() else null
	if gm != null and gm.has_method("loading_mark"):
		gm.call("loading_mark", label)


func _is_loading_open() -> bool:
	var gm := get_tree().root.get_node_or_null("GameManager") if is_inside_tree() else null
	return gm != null and bool(gm.call("is_loading_open"))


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
	var gm := tree.root.get_node_or_null("GameManager")
	if gm != null:
		gm.call("open_loading", 0.0, scene_file_path)
	var base: float = float(gm.call("loading_progress")) if gm != null else 0.0
	var was_paused := tree.paused
	tree.paused = true
	var group := scene_file_path
	if gm and gm.has_method("_index_of_scene"):
		var i: int = gm.call("_index_of_scene", scene_file_path)
		if i >= 0:
			group = "map%d" % i
	_loading_mark("bắt đầu vẽ trước")
	# điện thoại: màn tải chỉ chờ phần cần ngay; lưới vật che, SFX, shader ngoài khung hình làm dần trong lúc chơi
	var settings := tree.root.get_node_or_null("SettingsManager")
	var split: bool = settings != null and bool(settings.call("is_mobile")) and not tree.has_meta(&"warmup_full")
	get_tree().call_group(&"camera_occlusion_controller", &"prepare", split)
	_loading_mark("lưới vật che")
	var am := tree.root.get_node_or_null("AudioManager")
	if am and am.has_method("prepare_sfx"):
		am.call("prepare_sfx", split)
		# màn boss tải nhanh mà vào trận ngay → giải nén nhạc luôn trong màn tải (để sau thì khựng ~1 s giữa cảnh mở màn)
		am.call("prepare_bgm", scene_file_path, split and restart_scene == "")
	_loading_mark("âm thanh")
	var dm := tree.root.get_node_or_null("DialogueManager")
	if dm:
		dm.call("prepare_begin", self)
	_loading_mark("lời thoại")
	# Màn boss (nhỏ, có cảnh lia camera ngay đầu trận): điện thoại cũng vẽ trước mọi vật trong phòng – ngôi mộ Pharaoh,
	# Rồng từng khựng ~1 s lúc vừa vào khung hình
	var whole: Array[Node] = []
	if restart_scene != "":
		whole.append(self)
	await ShaderWarmup.warm(self, func(t: float) -> void:
		if gm != null:
			gm.call("report_loading", base + (1.0 - base) * t), group, split, whole)
	_loading_mark("shader")
	if is_instance_valid(dm):
		dm.call("prepare_end")
	tree.paused = was_paused
	if gm != null:
		gm.call("release_loading")


static func _save_manager() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("SaveManager") if ml else null


## Vào màn từ menu mà map này còn checkpoint đã lưu → bắt đầu ở đó
func _apply_resume() -> void:
	if not is_inside_tree() or get_tree().current_scene != self or scene_file_path == "":
		return
	if has_meta(&"via_portal"):      # bước vào từ màn bên cạnh (RegionTravel) – đã đứng đúng chỗ ở cổng
		return
	var sm := _save_manager()
	if sm == null or not save_progress:
		return
	var r: Array = sm.call("checkpoint_of", scene_file_path)
	if r.size() < 2 or str(r[0]) != scene_file_path:
		return
	CameraFocus.block()
	var tree := get_tree()
	var will_warm := warmup_shaders and tree.get_script() == null and not tree.has_meta(&"no_warmup")
	if not _is_loading_open() and not will_warm:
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
		_reset_interp(player)


## 12/2026: quái ĐẶT SẴN trong màn bị hạ thì nhớ lại (SaveManager "progress_world", như cổng / câu đố đã giải) → thoát
## game / hết máu / thua trận boss rồi vào lại từ checkpoint, quái đã hạ không xuất hiện lại – kể cả quái của đấu trường /
## đợt quái đang đánh dở (trận tiếp tục với số quái còn lại). Xóa khi hoàn thành map (`reset_map_progress`).
## KHÔNG nhớ: quái sinh ra lúc chơi (thỏ sói tru gọi, ấu trùng, lính boss, quái phục kích – không có `owner`), quái trong
## trận boss / trận đếm số (bè Đầm lầy), boss.
func _persist_enemies() -> void:
	var sm := _save_manager()
	if sm == null or scene_file_path == "":
		return
	for e in get_tree().get_nodes_in_group("level_enemy"):
		var n := e as Node
		if n == null or n.owner == null or n.is_in_group("boss") or not is_ancestor_of(n) or _in_encounter(n):
			continue
		if bool(sm.call("is_cleared", n)):
			n.remove_from_group("enemy")
			n.remove_from_group("level_enemy")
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
		if p is KillCountEncounter or p is BossArena:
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
	sm.call("clear_checkpoint", map_path)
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


func _on_checkpoint_reached(checkpoint: Node3D) -> void:
	# checkpoint trong màn boss chỉ dùng tại chỗ – điểm lưu vẫn là checkpoint của map chứa nó
	if get_tree().current_scene == self and scene_file_path != "" and map_path() == scene_file_path:
		var sm := _save_manager()
		if sm and save_progress:
			sm.call("save_checkpoint", scene_file_path, String(checkpoint.name))
	respawn_position = Vector3(checkpoint.global_position.x, checkpoint.global_position.y + 0.5, checkpoint.global_position.z)
	if checkpoint.has_method("get_respawn_position"):
		respawn_position = checkpoint.get_respawn_position()

## Rơi vực / rơi nước: về checkpoint gần nhất, giữ nguyên máu
func _on_player_fell(body: Node3D, instant: bool = false) -> void:
	_respawn(body, instant, false)


## Hết máu → Menu chính; chơi tiếp thì về checkpoint gần nhất của map, giữ tiến trình (xem đầu file)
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
## Tiến trình của map giữ nguyên – chơi tiếp thì về checkpoint gần nhất.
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
	if restart_on_death and restart_scene != "":
		# thua trận boss: lần vào map kế tiếp phải tiếp tục ở checkpoint đã lưu – kể cả chạy thẳng scene map bằng F6
		# (SwampDebugStart mặc định bỏ điểm lưu khi chạy F6)
		var sm := _save_manager()
		if sm:
			sm.call("set_value", "resume", "after_boss_death", restart_scene)
	Sfx.play(&"jingle_defeat", -1.0, 0.0)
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


## Vùng nguy hiểm không phải KillZone (LavaHazardZone của map Núi + hang: nước, khe sương, dung nham) gọi vào đây để
## dùng chung hoạt ảnh rơi với 3 map kia. `kind`: "water" | "void" | "lava"; `dest` (Vector3) = chỗ quay về riêng của
## vùng đó (null → checkpoint gần nhất như KillZone). Trả về false nếu không xử lý được (màn không phải current_scene,
## đang hồi sinh / gục ngã) – bên gọi tự dịch chuyển như cũ.
func fall_to(body: Node3D, kind: String, dest: Variant = null) -> bool:
	if is_respawning:
		return true
	if not is_inside_tree() or get_tree().current_scene != self:
		return false
	body.set_meta(&"fall_kind", kind)
	_fall_with_fade(body, dest)
	return true


## Rơi vực / nước (12/2026): màn tối dần → đưa về checkpoint gần nhất (giữ máu) → sáng dần
func _fall_with_fade(body: Node3D, dest: Variant = null) -> void:
	is_respawning = true
	# 12/2026: cho người chơi THẤY mình rơi – nước bắn tung + Foxy chìm / camera đứng lại nhìn Foxy rơi khuất,
	# rồi mờ dần kèm dòng chữ, quay lại chỗ an toàn có vòng sáng (FallDeathFx). Không trừ máu.
	var kind := str(body.get_meta(&"fall_kind", "void"))
	if body.has_meta(&"fall_kind"):
		body.remove_meta(&"fall_kind")
	if "cinematic_lock" in body:
		body.set("cinematic_lock", true)
	if kind == "water" or kind == "lava" or kind == "sand" or kind == "storm":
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
	body.global_position = dest if dest is Vector3 else respawn_position
	_reset_interp(body)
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


static func _reset_interp(body: Node3D) -> void:
	if body == null:
		return
	body.reset_physics_interpolation()
	var piv := body.get("camera_pivot") as Node3D
	if piv != null:
		piv.reset_physics_interpolation()


## Xong map mà không có LevelGoal trong màn (trận Rồng: hết lời thoại kết thì gọi)
func finish() -> void:
	_on_goal_reached()


func _on_goal_reached() -> void:
	print("Hoàn thành màn: ", name)
	var sm := _save_manager()
	if sm:
		# xong map: khiêu chiến lại sau này là chơi lại từ đầu
		if map_path() != "":
			reset_map_progress(sm, map_path())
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
