extends Foxy3DState

## Kỹ năng Ultimate (phím Q) của Foxy3D:
## 1. Tìm quái gần nhất trong vùng `UltimateRangeArea` làm tâm đòn đánh (`_center_pos`).
## 2. Phát video cutscene (`Cuscene_Sword.ogv`), toàn map bất động trong lúc chiếu;
##    Foxy nhảy vọt lên cao phía trên tâm đòn đánh, Camera khóa tạm vào tâm đòn đánh.
## 3. Cutscene kết thúc: tạo vùng sát thương hình cầu tại tâm; quái trong phạm vi bị giữ đứng yên
##    và nhận sát thương / hiệu ứng hurt liên tục.
##    Hai tàu hải tặc (`tz_pirate_ship.glb`) bán trong suốt xuất hiện từ 2 hướng đối diện ở 2 bên tâm,
##    bắn đạn từ 5 nòng đại bác bay vào tâm đòn đánh kèm hiệu ứng nổ liên tục trong 3 giây rồi chạy đi mất.
## 4. Foxy đứng trên chiếc tàu hải tặc thứ 3 lao thẳng từ trên cao xuống tâm đòn đánh,
##    gây thêm 1 lần bùng nổ sát thương lớn + cảnh nổ.
## 5. Tàu dừng trên mặt đất, Foxy nhảy xuống rời tàu, tàu tan biến, quái còn sống được trả lại
##    di chuyển và người chơi điều khiển lại Foxy.
## Cầm Quạt: chiếu `Cut_Scene_Fan.ogv` rồi biến thành Rồng Gió do người chơi điều khiển (`FanWindDragonUlt`).
## Cầm Súng: chiếu `Cut_Scene_Gun.ogv` (dừng map) rồi mới vào chiêu 4 phân thân + Siêu Kameha.
## Cầm Búa: chiếu `Cut_Scene_Hammer.ogv` rồi Foxy vào trạng thái Thần Lôi 5 s (`Foxy3D.start_thunder_awaken`).

enum Phase {
	CUTSCENE,
	SHIPS_ENTER,
	BOMBARD,
	SHIPS_EXIT,
	DIVE,
	DISMOUNT,
}

const CANNON_NODE_NAMES: Array[String] = [
	"polySurface1",
	"polySurface2",
	"polySurface3",
	"polySurface4",
	"polySurface5",
]

@export_group("Assets")
@export var cutscene_stream: VideoStream = preload("res://assets/cuscene/Cuscene_Sword.tres")
@export var fan_cutscene_stream: VideoStream = preload("res://assets/cuscene/Cut_Scene_Fan.tres")
@export var gun_cutscene_stream: VideoStream = preload("res://assets/cuscene/Cut_Scene_Gun.tres")
@export var hammer_cutscene_stream: VideoStream = preload("res://assets/cuscene/Cut_Scene_Hammer.tres")
const PIRATE_SHIP := preload("res://assets/models/private_ship/tz_pirate_ship.glb")
@export var pirate_ship_scene: PackedScene = PIRATE_SHIP

const EXPLOSION_FIREBALL_SHADER := preload("res://assets/shaders/explosion_fireball.gdshader")
const ULTIMATE_AOE_DOME_SHADER := preload("res://assets/shaders/ultimate_aoe_dome.gdshader")
const SWORD_STORM_CIRCLE_SHADER := preload("res://assets/shaders/sword_storm_circle.gdshader")
const FAN_WIND_DRAGON_SCRIPT := preload("res://entities/player_3d/fan_wind_dragon_ult.gd")
const KI_AURA_SHADER := preload("res://assets/shaders/ki_aura.gdshader")
const FOXY_CLONE_MODEL_SCENE: PackedScene = preload("res://assets/models/foxy/Foxy.glb")
## Mesh phân thân: 1 bề mặt 7,7k tam giác màu đỉnh (tools/build_light_meshes.gd) thay 9 bề mặt 51k tam giác × 4 phân thân
const FOXY_CLONE_MESH := preload("res://assets/models/foxy/foxy_clone_mesh.res")
const MeshMerge := preload("res://components/perf/mesh_merge.gd")
const CLONE_GUN_SCENE := preload("res://assets/models/weapon/gun/gun.tscn")
const FxBatch := preload("res://components/perf/fx_batch.gd")
static var _clone_gun: Mesh = null
static var _clone_mats: Array[StandardMaterial3D] = []


static func _is_mobile_node(ctx: Node) -> bool:
	if ctx == null or not ctx.is_inside_tree():
		return false
	var sm := ctx.get_tree().root.get_node_or_null(^"SettingsManager")
	return sm != null and bool(sm.call(&"is_mobile"))

@export_group("Range & Damage")
## Bán kính vùng sát thương hình cầu tại tâm đòn đánh (m)
@export var aoe_radius: float = 4.5
## Chu kỳ gây sát thương liên tục trong lúc 2 tàu bắn pháo (giây)
@export var tick_damage_interval: float = 0.25
## Sát thương mỗi nhịp bắn liên tục (x3)
@export var tick_damage: int = 30
## Sát thương bùng nổ cuối khi Foxy cưỡi tàu thứ 3 lao xuống tâm (x3)
@export var final_burst_damage: int = 90

@export_group("Timing & Motion")
## Độ cao Foxy nhảy lên phía trên tâm đòn đánh (m)
@export var sky_wait_height: float = 12.0
## Tỉ lệ model tz_pirate_ship.glb (gốc đơn vị cm → 0.01 = kích thước thật ~8.6 m)
@export var ship_scale: float = 0.01
## Độ trong suốt của 2 tàu bắn đại bác (nhìn xuyên qua)
@export_range(0.05, 1.0, 0.05) var ghost_ship_alpha: float = 0.42
## Khoảng cách mỗi tàu bắn pháo so với tâm đòn đánh theo trục Z (m)
@export var ship_side_distance: float = 5.2
## Nửa quãng đường tàu di chuyển từ lúc xuất hiện đến tâm và từ tâm chạy đi mất (m)
@export var ship_travel_half_distance: float = 10.0
## Thời gian 2 tàu chạy vào vị trí bắn (giây)
@export var ship_enter_duration: float = 0.45
## Thời gian 2 tàu bắn đạn liên tục (giây)
@export var bombard_duration: float = 3.0
## Thời gian 2 tàu chạy đi mất sau khi bắn xong (giây)
@export var ship_exit_duration: float = 0.55
## Chu kỳ bắn đạn đại bác từ các nòng pháo (giây)
@export var cannon_fire_interval: float = 0.12
## Thời gian viên đạn đại bác bay từ nòng pháo tới vùng tâm (giây)
@export var cannonball_flight_time: float = 0.24
## Thời gian tàu thứ 3 chở Foxy lao thẳng từ trên cao xuống tâm (giây)
@export var dive_duration: float = 0.5
## Thời gian Foxy nhảy khỏi tàu xuống đất và tàu tan biến (giây)
@export var dismount_duration: float = 0.45
## Nếu > 0 thì ghi đè thời lượng phát cutscene (dùng khi muốn rút ngắn cutscene để test)
@export var cutscene_duration_override: float = -1.0
## Chế độ Vô Tận: bỏ qua video cutscene 9,5 s (không dừng map), vào thẳng pha tàu hải tặc / 4 phân
## thân sau cú nhảy 0,35 s. Chỉ có tác dụng khi Foxy3D có combat_modifier (run Endless); Cốt truyện giữ nguyên.
@export var skip_cutscene_in_endless: bool = true
## Thời gian nhảy lên cao trước khi vào pha tàu khi bỏ cutscene.
const ENDLESS_SKIP_JUMP_TIME := 0.35
var cutscene_skipped: bool = false

@export_group("Gun Ultimate (4 Phân Thân & Siêu Kameha)")
@export var gun_ult_clone_radius: float = 4.2
@export var gun_ult_clone_scale: float = 0.56
@export var gun_ult_vantage_distance: float = 18.5
@export var gun_ult_clones_duration: float = 1.05
@export var gun_ult_retreat_duration: float = 0.35
@export var gun_ult_charge_duration: float = 1.60
@export var gun_ult_blast_duration: float = 2.50
@export var gun_ult_blast_ticks: int = 14
@export var gun_ult_time_scale: float = 0.55
@export var gun_ult_push_speed: float = 16.0

var _phase: Phase = Phase.CUTSCENE
var _phase_elapsed: float = 0.0
var _center_pos: Vector3 = Vector3.ZERO
var _start_pos: Vector3 = Vector3.ZERO
var _sky_pos: Vector3 = Vector3.ZERO
var _dismount_start_pos: Vector3 = Vector3.ZERO
var _dismount_land_pos: Vector3 = Vector3.ZERO

var _cutscene_layer: CanvasLayer = null
var _video_player: VideoStreamPlayer = null
var _cutscene_finished_flag: bool = false
var _cutscene_max_time: float = 9.5
var _paused_tree: bool = false
var _web_video_active: bool = false
var _web_video_cb: Variant = null
## Cutscene chiếu trước chiêu Súng / Búa: 0 = không, 1 = Súng, 2 = Búa
enum PreCutscene { NONE, GUN, HAMMER, FAN }
var _pre_kind: PreCutscene = PreCutscene.NONE
## Tuyệt kỹ Quạt: node Rồng Gió đang chạy
var _wind_dragon: Node3D = null

var _fx_root: Node3D = null
var _aoe_hit_area: HitArea3D = null
var _aoe_visual_sphere: MeshInstance3D = null
var _aoe_visual_ring: MeshInstance3D = null
var _aoe_dome_mat: ShaderMaterial = null
var _aoe_circle_mat: ShaderMaterial = null
var _aoe_rim_mat: StandardMaterial3D = null
var _aoe_light: OmniLight3D = null
var _dive_wake_node: Node3D = null

var _ship_north: Node3D = null
var _ship_south: Node3D = null
var _ship_dive: Node3D = null
## Hai tàu ma dựng sẵn lúc đang chiếu cảnh cắt (mỗi tàu một khung khác nhau) – dựng cả hai lúc cảnh cắt vừa tắt làm khựng
var _ready_ships: Array[Node3D] = []

var _cannon_timer: float = 0.0
var _damage_tick_timer: float = 0.0
var _ambient_explosion_timer: float = 0.0
var _cannon_shot_index: int = 0

## Danh sách các viên đạn đại bác đang bay: { node, from, to, elapsed, duration }
var _projectiles: Array[Dictionary] = []
## Danh sách các khối nổ tạm thời đang phóng to rồi biến mất: { node, mat, elapsed, duration, max_scale }
var _explosions: Array[Dictionary] = []
## Hiệu ứng bổ sung (muzzle flash, vòng shockwave torus, cột sáng, OmniLight3D): { node, mat, light, start_scale, end_scale, start_alpha, base_energy, elapsed, duration }
var _burst_extras: Array[Dictionary] = []
## Quái bị giữ đứng yên trong vùng Ultimate: instance_id -> { node, pos, physics_proc, proc, base_scale }
var _trapped_enemies: Dictionary = {}

## Số đòn sát thương liên tục và số lần nổ tổng kết đã thực hiện (phục vụ kiểm tra / debug)
var continuous_damage_ticks: int = 0
var final_burst_triggered: bool = false
var spawned_cannonballs_count: int = 0
var spawned_explosions_count: int = 0

enum GunUltPhase {
	CLONES_ATK,
	CLONES_RETREAT,
	REAL_CHARGE,
	REAL_BLAST,
}

var _is_gun_ultimate: bool = false
var _gun_ult_phase: GunUltPhase = GunUltPhase.CLONES_ATK
var _gun_target: Node3D = null
var _gun_clones: Array[Dictionary] = []
var _gun_ult_beam: Node3D = null
var _gun_ult_ticks_done: int = 0
var _gun_ult_saved_fov: float = -1.0
var _gun_ult_cam: Camera3D = null
var _gun_ult_total_damage_dealt: float = 0.0
var _gun_ult_aim_dir: Vector3 = Vector3.BACK
var _gun_ult_frozen_enemies: Dictionary = {}


func _enter() -> void:
	# Tung chiêu tiêu hết Nộ
	if foxy.ultimate_requires_charge:
		foxy.set_ultimate_charge(0.0)
	foxy.set_sword_active(false)
	continuous_damage_ticks = 0
	final_burst_triggered = false
	spawned_cannonballs_count = 0
	spawned_explosions_count = 0
	_projectiles.clear()
	_explosions.clear()
	_burst_extras.clear()
	_trapped_enemies.clear()

	_start_pos = foxy.global_position
	_pre_kind = PreCutscene.NONE
	if foxy.current_weapon == Foxy3D.WEAPON_GUN:
		_begin_pre_cutscene(PreCutscene.GUN, gun_cutscene_stream)
		return
	if foxy.current_weapon == Foxy3D.WEAPON_HAMMER:
		_begin_pre_cutscene(PreCutscene.HAMMER, hammer_cutscene_stream)
		return
	if foxy.current_weapon == Foxy3D.WEAPON_FAN:
		_begin_pre_cutscene(PreCutscene.FAN, fan_cutscene_stream)
		return
	_is_gun_ultimate = false
	_center_pos = foxy.select_ultimate_target_center()
	_sky_pos = _center_pos + Vector3(0.0, sky_wait_height, 0.0)

	var to_center := _center_pos - _start_pos
	to_center.y = 0.0
	if to_center.length_squared() > 0.001:
		foxy.face_direction(to_center, true)

	# Tắt trọng lực và di chuyển vật lý thường trong suốt Ultimate
	foxy.movement_enabled = false
	foxy.ignore_gravity = true
	foxy.velocity = Vector3.ZERO
	foxy.animator.play(&"jump", 0.05, 1.0, true)

	# Khóa tạm camera vào tâm đòn đánh
	foxy.lock_camera_to(_center_pos)

	# Bắt đầu pha 0: chiếu cutscene và đóng băng toàn map
	_phase = Phase.CUTSCENE
	_phase_elapsed = 0.0
	cutscene_skipped = skip_cutscene_in_endless and foxy.combat_modifier != null
	if cutscene_skipped:
		_cutscene_finished_flag = false
		_cutscene_max_time = ENDLESS_SKIP_JUMP_TIME
	else:
		_start_cutscene(cutscene_stream)


## Súng / Búa: đứng yên chiếu cutscene (dừng map) trước khi vào chiêu
func _begin_pre_cutscene(kind: PreCutscene, stream: VideoStream) -> void:
	_is_gun_ultimate = false
	_pre_kind = kind
	_phase_elapsed = 0.0
	foxy.movement_enabled = false
	foxy.velocity = Vector3(0.0, foxy.velocity.y, 0.0)
	foxy.animator.play(&"hold", 0.08, 1.0, true)
	cutscene_skipped = skip_cutscene_in_endless and foxy.combat_modifier != null
	if cutscene_skipped:
		_cutscene_finished_flag = true
		_cutscene_max_time = 0.0
	else:
		_start_cutscene(stream)


func _update_pre_cutscene(_delta: float) -> void:
	var max_wait := cutscene_duration_override if cutscene_duration_override > 0.0 and not cutscene_skipped else _cutscene_max_time
	if not _cutscene_finished_flag and _phase_elapsed < max_wait:
		return
	_cleanup_cutscene()
	var kind := _pre_kind
	_pre_kind = PreCutscene.NONE
	if kind == PreCutscene.GUN:
		_enter_gun_ultimate()
	elif kind == PreCutscene.FAN:
		_wind_dragon = FAN_WIND_DRAGON_SCRIPT.new()
		_wind_dragon.name = "FanWindDragonUlt"
		_wind_dragon.set("foxy", foxy)
		var host: Node = foxy.get_parent() if foxy.get_parent() != null else foxy
		host.add_child(_wind_dragon)
	else:
		# Búa: hết cutscene → Thần Lôi, trả quyền điều khiển ngay
		foxy.movement_enabled = true
		foxy.ignore_gravity = false
		foxy.start_thunder_awaken()
		change_state(next_grounded_state())


func _exit() -> void:
	_pre_kind = PreCutscene.NONE
	if _wind_dragon != null and is_instance_valid(_wind_dragon) and not bool(_wind_dragon.get("player_done")):
		_wind_dragon.call("abort")
	_wind_dragon = null
	if _is_gun_ultimate:
		_cleanup_gun_ultimate()
		_is_gun_ultimate = false
	_cleanup_cutscene()
	_release_trapped_enemies()
	if _fx_root != null and is_instance_valid(_fx_root):
		_fx_root.queue_free()
	_fx_root = null
	_ship_north = null
	_ship_south = null
	_ship_dive = null
	for s in _ready_ships:
		s.free()
	_ready_ships.clear()
	_aoe_hit_area = null
	_aoe_visual_sphere = null
	_aoe_visual_ring = null
	_aoe_dome_mat = null
	_aoe_circle_mat = null
	_aoe_rim_mat = null
	_aoe_light = null
	_dive_wake_node = null
	_projectiles.clear()
	_explosions.clear()
	_burst_extras.clear()
	foxy.last_ultimate_target = null

	foxy.unlock_camera()
	foxy.movement_enabled = true
	foxy.ignore_gravity = false
	foxy.velocity = Vector3.ZERO


func _update(delta: float) -> void:
	if _wind_dragon != null:
		if not is_instance_valid(_wind_dragon) or bool(_wind_dragon.get("player_done")):
			_wind_dragon = null
			change_state(next_grounded_state())
		return
	if _pre_kind != PreCutscene.NONE:
		_phase_elapsed += delta
		_update_pre_cutscene(delta)
		return
	if _is_gun_ultimate:
		_update_gun_ultimate(delta)
		return
	_phase_elapsed += delta
	_update_projectiles(delta)
	_update_explosions(delta)

	match _phase:
		Phase.CUTSCENE:
			_update_cutscene_phase(delta)
		Phase.SHIPS_ENTER:
			_update_ships_enter_phase(delta)
		Phase.BOMBARD:
			_update_bombard_phase(delta)
		Phase.SHIPS_EXIT:
			_update_ships_exit_phase(delta)
		Phase.DIVE:
			_update_dive_phase(delta)
		Phase.DISMOUNT:
			_update_dismount_phase(delta)


# --- Pha 0: Cutscene & Nhảy lên cao trên tâm đòn đánh ---

func _web_mp4_path(stream: VideoStream) -> String:
	if stream == null or stream.resource_path == "":
		return ""
	return stream.resource_path.get_basename() + "_web.mp4"


func _cutscene_volume() -> float:
	if foxy == null or not foxy.is_inside_tree():
		return 0.8
	var am := foxy.get_tree().root.get_node_or_null(^"AudioManager")
	return clampf(float(am.get("sfx_volume")), 0.0, 1.0) if am != null else 0.8


func _set_bgm_ducked(ducked: bool) -> void:
	if foxy == null or not foxy.is_inside_tree():
		return
	var am := foxy.get_tree().root.get_node_or_null(^"AudioManager")
	if am != null and am.has_method(&"set_bgm_ducked"):
		am.call(&"set_bgm_ducked", ducked)


func _web_cutscene_max_time() -> float:
	match _pre_kind:
		PreCutscene.FAN:
			return 7.0
		PreCutscene.GUN:
			return 3.5
		PreCutscene.HAMMER:
			return 6.0
		_:
			return 10.0


func _on_web_video_finished(_args: Array) -> void:
	_cutscene_finished_flag = true


## Video phủ kín màn hình → khỏi vẽ cảnh 3D phía sau (bản Web dùng thẻ <video> riêng nên có thể bật lại 3D trước
## `CUTSCENE_3D_LEAD` s để tàu ma kịp biên dịch shader mà không làm giật video)
const CUTSCENE_3D_LEAD := 0.5
var _hid_vp: Viewport = null


func _set_scene_3d(on: bool) -> void:
	if on:
		if _hid_vp != null and is_instance_valid(_hid_vp):
			_hid_vp.disable_3d = false
		_hid_vp = null
		return
	if _hid_vp != null or foxy == null or not foxy.is_inside_tree() or foxy.get_viewport().disable_3d:
		return
	_hid_vp = foxy.get_viewport()
	_hid_vp.disable_3d = true
	# rời màn giữa lúc chiếu (đổi màn, thua) → không để viewport gốc kẹt ở chế độ không vẽ 3D
	var cb := _set_scene_3d.bind(true)
	if not foxy.tree_exiting.is_connected(cb):
		foxy.tree_exiting.connect(cb, CONNECT_ONE_SHOT)


func _start_cutscene(stream: VideoStream) -> void:
	_cutscene_finished_flag = false
	_cutscene_max_time = 9.5
	_web_video_active = false
	_set_bgm_ducked(true)

	# Đóng băng toàn map trong lúc phát cutscene (chỉ Foxy và CanvasLayer cutscene chạy)
	foxy.process_mode = Node.PROCESS_MODE_ALWAYS
	if foxy.get_tree() != null:
		foxy.get_tree().paused = true
		_paused_tree = true

	_cutscene_layer = CanvasLayer.new()
	_cutscene_layer.name = "UltimateCutsceneLayer"
	_cutscene_layer.layer = 100
	_cutscene_layer.process_mode = Node.PROCESS_MODE_ALWAYS

	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cutscene_layer.add_child(bg)

	if foxy.get_tree() != null and foxy.get_tree().root != null:
		foxy.get_tree().root.add_child(_cutscene_layer)
	else:
		foxy.add_child(_cutscene_layer)

	if OS.has_feature("web") and DisplayServer.get_name() != "headless":
		var mp4_path := _web_mp4_path(stream)
		if mp4_path != "" and FileAccess.file_exists(mp4_path):
			var player_js := JavaScriptBridge.get_interface("__foxyVideo")
			if player_js != null:
				_cutscene_max_time = _web_cutscene_max_time()
				if _cutscene_max_time > CUTSCENE_3D_LEAD + 0.5:
					_set_scene_3d(false)
					var layer := _cutscene_layer
					foxy.get_tree().create_timer(maxf(_cutscene_max_time - 0.5 - CUTSCENE_3D_LEAD, 0.0), true).timeout.connect(
						func() -> void:
							if layer == _cutscene_layer:
								_set_scene_3d(true))
				var b64 := ""
				if not bool(player_js.has(mp4_path)):
					b64 = Marshalls.raw_to_base64(FileAccess.get_file_as_bytes(mp4_path))
				_web_video_cb = JavaScriptBridge.create_callback(_on_web_video_finished)
				player_js.play(mp4_path, b64, _cutscene_volume(), _web_video_cb)
				_web_video_active = true
				return

	var aspect := AspectRatioContainer.new()
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	aspect.ratio = 16.0 / 9.0
	aspect.stretch_mode = AspectRatioContainer.STRETCH_FIT
	_cutscene_layer.add_child(aspect)

	_video_player = VideoStreamPlayer.new()
	_video_player.name = "VideoStreamPlayer"
	_video_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_video_player.bus = &"SFX"
	_video_player.expand = true
	_video_player.buffering_msec = 500
	_video_player.stream = stream
	_video_player.finished.connect(_on_video_finished)
	aspect.add_child(_video_player)

	if stream != null and FileAccess.file_exists(stream.file):   # bản web không gói .ogv (dùng _web.mp4)
		_video_player.play()
		var stream_len := _video_player.get_stream_length()
		if stream_len > 0.1:
			_cutscene_max_time = stream_len + 0.5
		if DisplayServer.get_name() == "headless" and cutscene_duration_override < 0.0:
			# Trong chế độ headless không có audio output nên VideoStreamTheora có thể không tự phát hết 9s
			_cutscene_max_time = minf(_cutscene_max_time, 0.4)
		if _cutscene_max_time > 1.0:
			_set_scene_3d(false)
	else:
		_cutscene_finished_flag = true


func _on_video_finished() -> void:
	_cutscene_finished_flag = true


func _cleanup_cutscene() -> void:
	if _web_video_active:
		var player_js := JavaScriptBridge.get_interface("__foxyVideo")
		if player_js != null:
			player_js.stop()
		_web_video_active = false
	_web_video_cb = null
	_set_bgm_ducked(false)
	_set_scene_3d(true)
	if _cutscene_layer != null and is_instance_valid(_cutscene_layer):
		_cutscene_layer.queue_free()
	_cutscene_layer = null
	_video_player = null
	if _paused_tree and foxy != null and foxy.get_tree() != null:
		foxy.get_tree().paused = false
	_paused_tree = false
	if foxy != null:
		foxy.process_mode = Node.PROCESS_MODE_INHERIT


func _update_cutscene_phase(_delta: float) -> void:
	# Trong lúc chiếu cutscene, Foxy nhảy vọt lên cao ngay phía trên tâm đòn đánh
	var jump_t := clampf(_phase_elapsed / 0.35, 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - jump_t, 3.0)
	foxy.global_position = _start_pos.lerp(_sky_pos, eased)

	if _web_video_active and _ready_ships.size() < 2 and _phase_elapsed > 0.8 * float(_ready_ships.size() + 1):
		_ready_ships.append(_create_pirate_ship_node(true, ghost_ship_alpha, true))

	var max_wait := cutscene_duration_override if cutscene_duration_override > 0.0 and not cutscene_skipped else _cutscene_max_time
	if _cutscene_finished_flag or _phase_elapsed >= max_wait:
		foxy.global_position = _sky_pos
		_cleanup_cutscene()
		_begin_ships_enter_phase()


# --- Pha 1: 2 tàu hải tặc mờ xuất hiện 2 bên tâm đòn đánh ---

func _begin_ships_enter_phase() -> void:
	_phase = Phase.SHIPS_ENTER
	_phase_elapsed = 0.0

	_fx_root = Node3D.new()
	_fx_root.name = "UltimateArenaFX"
	_fx_root.add_to_group(&"xray_ignore")
	var parent_node := foxy.get_parent() if foxy.get_parent() != null else foxy
	parent_node.add_child(_fx_root)
	_fx_root.global_position = _center_pos

	_setup_spherical_aoe()
	_capture_and_pin_enemies_in_aoe()

	# Tàu 1 (phía Bắc tâm đòn đánh, -Z): chạy từ Trái (-X) sang Phải (+X), mạn đại bác quay về +Z (vào tâm)
	_ship_north = _take_ghost_ship()
	_ship_north.name = "GhostShipNorth"
	_fx_root.add_child(_ship_north)
	_ship_north.rotation = Vector3(0.0, PI * 0.5, 0.0)
	_ship_north.global_position = _center_pos + Vector3(-ship_travel_half_distance, 0.0, -ship_side_distance)

	# Tàu 2 (phía Nam tâm đòn đánh, +Z): chạy từ Phải (+X) sang Trái (-X), mạn đại bác quay về -Z (vào tâm)
	_ship_south = _take_ghost_ship()
	_ship_south.name = "GhostShipSouth"
	_fx_root.add_child(_ship_south)
	_ship_south.rotation = Vector3(0.0, -PI * 0.5, 0.0)
	_ship_south.global_position = _center_pos + Vector3(ship_travel_half_distance, 0.0, ship_side_distance)


func _update_ships_enter_phase(_delta: float) -> void:
	_capture_and_pin_enemies_in_aoe()
	var t := clampf(_phase_elapsed / maxf(ship_enter_duration, 0.01), 0.0, 1.0)
	var eased := 1.0 - pow(1.0 - t, 2.5)
	if _ship_north != null:
		var x_n := lerpf(-ship_travel_half_distance, 0.0, eased)
		_ship_north.global_position = _center_pos + Vector3(x_n, 0.0, -ship_side_distance)
	if _ship_south != null:
		var x_s := lerpf(ship_travel_half_distance, 0.0, eased)
		_ship_south.global_position = _center_pos + Vector3(x_s, 0.0, ship_side_distance)

	if t >= 1.0:
		_phase = Phase.BOMBARD
		_phase_elapsed = 0.0
		_cannon_timer = 0.0
		_damage_tick_timer = 0.0
		_ambient_explosion_timer = 0.0
		# Mở nhịp sát thương đầu tiên ngay khi 2 tàu vào vị trí
		_deal_aoe_damage(tick_damage, false)


# --- Pha 2: 2 tàu bắn đạn đại bác liên tục 3 giây & gây sát thương liên tục trong hình cầu ---

func _update_bombard_phase(delta: float) -> void:
	_capture_and_pin_enemies_in_aoe()
	_keep_ship_cannons_open(_ship_north)
	_keep_ship_cannons_open(_ship_south)

	# Bắn đạn liên tục từ các nòng đại bác trên 2 tàu vào tâm đòn đánh
	_cannon_timer += delta
	while _cannon_timer >= cannon_fire_interval:
		_cannon_timer -= cannon_fire_interval
		_fire_cannon_volley()

	# Cảnh nổ liên tục trong phạm vi hình cầu của Ultimate
	_ambient_explosion_timer += delta
	while _ambient_explosion_timer >= 0.14:
		_ambient_explosion_timer -= 0.14
		var offset := Vector3(
			randf_range(-aoe_radius * 0.65, aoe_radius * 0.65),
			randf_range(0.2, 1.8),
			randf_range(-aoe_radius * 0.65, aoe_radius * 0.65)
		)
		_spawn_explosion_block(_center_pos + offset, randf_range(1.1, 2.0), 0.28)

	# Gây sát thương liên tục cho quái trong phạm vi hình cầu
	_damage_tick_timer += delta
	while _damage_tick_timer >= tick_damage_interval:
		_damage_tick_timer -= tick_damage_interval
		_deal_aoe_damage(tick_damage, false)

	if _phase_elapsed >= bombard_duration:
		_phase = Phase.SHIPS_EXIT
		_phase_elapsed = 0.0


# --- Pha 3: Sau 3 giây, 2 tàu bắn đại bác chạy đi mất ---

func _update_ships_exit_phase(_delta: float) -> void:
	_capture_and_pin_enemies_in_aoe()
	var t := clampf(_phase_elapsed / maxf(ship_exit_duration, 0.01), 0.0, 1.0)
	var eased := t * t
	var alpha := lerpf(ghost_ship_alpha, 0.0, t)

	if _ship_north != null:
		var x_n := lerpf(0.0, ship_travel_half_distance, eased)
		_ship_north.global_position = _center_pos + Vector3(x_n, 0.0, -ship_side_distance)
		_set_ship_alpha(_ship_north, alpha)
	if _ship_south != null:
		var x_s := lerpf(0.0, -ship_travel_half_distance, eased)
		_ship_south.global_position = _center_pos + Vector3(x_s, 0.0, ship_side_distance)
		_set_ship_alpha(_ship_south, alpha)

	if t >= 1.0:
		if _ship_north != null and is_instance_valid(_ship_north):
			_ship_north.queue_free()
		if _ship_south != null and is_instance_valid(_ship_south):
			_ship_south.queue_free()
		_ship_north = null
		_ship_south = null
		_begin_dive_phase()


# --- Pha 4: Foxy đứng trên chiếc tàu thứ 3 lao thẳng xuống tâm đòn đánh ---

func _begin_dive_phase() -> void:
	_phase = Phase.DIVE
	_phase_elapsed = 0.0

	_ship_dive = _create_pirate_ship_node(false, 1.0, false)
	_ship_dive.name = "DiveShip"
	_fx_root.add_child(_ship_dive)
	_ship_dive.global_position = _sky_pos
	# Chúc mũi tàu xuống khi đang lao từ trên cao vào tâm đòn đánh
	_ship_dive.rotation = Vector3(deg_to_rad(28.0), 0.0, 0.0)
	_attach_dive_ship_wake(_ship_dive)

	foxy.animator.play(&"attack_3", 0.05, 1.5, true)
	foxy.global_position = _ship_dive.global_position + _get_ship_deck_offset()


func _update_dive_phase(_delta: float) -> void:
	_capture_and_pin_enemies_in_aoe()
	var t := clampf(_phase_elapsed / maxf(dive_duration, 0.01), 0.0, 1.0)
	var eased := t * t

	if _ship_dive != null:
		_ship_dive.global_position = _sky_pos.lerp(_center_pos, eased)
		# Khi chạm đất tại tâm đòn đánh thì tàu cân bằng dừng trên mặt đất
		var pitch := lerpf(deg_to_rad(28.0), 0.0, eased)
		_ship_dive.rotation = Vector3(pitch, 0.0, 0.0)
		foxy.global_position = _ship_dive.global_position + _get_ship_deck_offset()

	if t >= 1.0:
		if _ship_dive != null:
			_ship_dive.global_position = _center_pos
			_ship_dive.rotation = Vector3.ZERO
		# Bùng nổ sát thương cuối cùng và chiếu cảnh nổ lớn tại tâm đòn đánh
		final_burst_triggered = true
		_deal_aoe_damage(final_burst_damage, true)
		_spawn_big_explosion_burst(_center_pos)
		_begin_dismount_phase()


# --- Pha 5: Tàu dừng trên mặt đất, Foxy nhảy xuống rời tàu, tàu tan biến, trả điều khiển ---

func _begin_dismount_phase() -> void:
	_phase = Phase.DISMOUNT
	_phase_elapsed = 0.0
	_dismount_start_pos = foxy.global_position
	var land_offset := Vector3(0.0, 0.0, 2.2)
	_dismount_land_pos = foxy.project_to_ground(_center_pos + land_offset)
	foxy.face_direction(Vector3.MODEL_FRONT, true)
	foxy.animator.play(&"jump", 0.05, 1.2, true)


func _update_dismount_phase(_delta: float) -> void:
	var t := clampf(_phase_elapsed / maxf(dismount_duration, 0.01), 0.0, 1.0)
	# Quỹ đạo parabol nhảy từ boong tàu xuống mặt đất
	var horiz := _dismount_start_pos.lerp(_dismount_land_pos, t)
	var arc_y := sin(t * PI) * 1.4
	foxy.global_position = Vector3(horiz.x, lerpf(_dismount_start_pos.y, _dismount_land_pos.y, t) + arc_y, horiz.z)

	# Tàu thứ 3 và vùng hiển thị AoE tan biến dần
	var fade := 1.0 - t
	if _ship_dive != null:
		_set_ship_alpha(_ship_dive, fade)
	if _dive_wake_node != null and is_instance_valid(_dive_wake_node):
		_dive_wake_node.queue_free()
		_dive_wake_node = null
	if _aoe_dome_mat != null:
		_aoe_dome_mat.set_shader_parameter("fade_alpha", 0.78 * fade)
	if _aoe_circle_mat != null:
		_aoe_circle_mat.set_shader_parameter("fade_alpha", 0.95 * fade)
	if _aoe_rim_mat != null:
		_aoe_rim_mat.albedo_color.a = 0.72 * fade
		_aoe_rim_mat.emission_energy_multiplier = 2.6 * fade
	if _aoe_light != null and is_instance_valid(_aoe_light):
		_aoe_light.light_energy = 2.4 * fade

	if t >= 1.0:
		foxy.global_position = _dismount_land_pos
		foxy.reset_physics_interpolation()
		_release_trapped_enemies()
		change_state(next_grounded_state())


# --- Khởi tạo & Điều khiển Tàu Hải Tặc (tz_pirate_ship.glb) ---

func _take_ghost_ship() -> Node3D:
	return _ready_ships.pop_back() if not _ready_ships.is_empty() else _create_pirate_ship_node(true, ghost_ship_alpha, true)


func _create_pirate_ship_node(is_ghost: bool, alpha: float, flip_x: bool) -> Node3D:
	var wrapper := Node3D.new()
	if pirate_ship_scene == null:
		return wrapper

	var model := pirate_ship_scene.instantiate() as Node3D
	model.name = "ShipModel"
	wrapper.add_child(model)

	var sx := (-1.0 if flip_x else 1.0) * ship_scale
	model.scale = Vector3(sx, ship_scale, ship_scale)
	# Căn đáy thân tàu về y = 0 và tâm dải 5 đại bác về z = 0 trong hệ tọa độ của wrapper
	model.position = Vector3(-12.4 * sx, 227.0 * ship_scale, 180.0 * ship_scale)

	var materials: Array[StandardMaterial3D] = []
	_prepare_ship_meshes(model, is_ghost, alpha, materials)
	wrapper.set_meta("ship_materials", materials)

	var cannons: Array[Node3D] = []
	for cname: String in CANNON_NODE_NAMES:
		var cnode := model.find_child(cname, true, false) as Node3D
		if cnode != null:
			cannons.append(cnode)
	wrapper.set_meta("cannons", cannons)

	var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null and ap.has_animation("Take 001"):
		ap.get_animation("Take 001").loop_mode = Animation.LOOP_LINEAR
		ap.play("Take 001")
		wrapper.set_meta("anim_player", ap)

	return wrapper


static func _ship_material(base: Material) -> StandardMaterial3D:
	var copy := base.duplicate() as StandardMaterial3D if base is StandardMaterial3D else StandardMaterial3D.new()
	copy.cull_mode = BaseMaterial3D.CULL_DISABLED
	copy.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return copy


## Vẽ trước shader lúc vào màn (ShaderWarmup): bản trong suốt của vật liệu tàu chỉ có lúc tung chiêu
static func warm_materials() -> Array[Material]:
	var out: Array[Material] = []
	var ship := PIRATE_SHIP.instantiate()
	for mi: MeshInstance3D in ship.find_children("*", "MeshInstance3D", true, false):
		for si in (mi.mesh.get_surface_count() if mi.mesh != null else 0):
			out.append(_ship_material(mi.get_active_material(si)))
	ship.free()
	return out


func _prepare_ship_meshes(node: Node, is_ghost: bool, alpha: float, out_mats: Array[StandardMaterial3D]) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		# Mở rộng custom_aabb vì Object_7 / Object_8 được skin với tỉ lệ 100x trong Skeleton3D
		mi.custom_aabb = AABB(Vector3(-250.0, -300.0, -600.0), Vector3(500.0, 800.0, 1000.0))
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var base_mat := mi.get_active_material(si)
				var copy := _ship_material(base_mat)
				if is_ghost:
					copy.albedo_color = Color(0.82, 0.95, 1.0, alpha)
				else:
					copy.albedo_color = Color(1.0, 1.0, 1.0, alpha)
				mi.set_surface_override_material(si, copy)
				out_mats.append(copy)
	for child in node.get_children():
		_prepare_ship_meshes(child, is_ghost, alpha, out_mats)


func _set_ship_alpha(ship: Node3D, alpha: float) -> void:
	if ship == null or not ship.has_meta("ship_materials"):
		return
	var mats: Array = ship.get_meta("ship_materials")
	for m in mats:
		if m is StandardMaterial3D:
			(m as StandardMaterial3D).albedo_color.a = clampf(alpha, 0.0, 1.0)


func _keep_ship_cannons_open(ship: Node3D) -> void:
	if ship == null or not ship.has_meta("anim_player"):
		return
	var ap := ship.get_meta("anim_player") as AnimationPlayer
	if ap != null and ap.is_playing():
		# Trong khoảng 1.7s..3.5s của Take 001, 5 nắp pháo mở hoàn toàn và 5 nòng đại bác thò ra ngoài
		if ap.current_animation_position > 3.5 or ap.current_animation_position < 0.8:
			ap.seek(1.7, true)


func _get_ship_deck_offset() -> Vector3:
	return Vector3(0.0, 1.85 * (ship_scale / 0.01), 0.9 * (ship_scale / 0.01))


# --- Bắn đạn đại bác & Hiệu ứng nổ ---

func _fire_cannon_volley() -> void:
	Sfx.play_3d(&"ult_cannon_fire", _center_pos, -1.5, 0.08)
	for ship in [_ship_north, _ship_south]:
		if ship == null or not is_instance_valid(ship):
			continue
		var muzzle_pos := _get_cannon_muzzle_position(ship, _cannon_shot_index)
		_cannon_shot_index += 1
		_spawn_cannon_muzzle_flash(muzzle_pos)
		var jitter := Vector3(
			randf_range(-aoe_radius * 0.45, aoe_radius * 0.45),
			randf_range(0.15, 0.6),
			randf_range(-aoe_radius * 0.45, aoe_radius * 0.45)
		)
		_spawn_cannonball(muzzle_pos, _center_pos + jitter)


func _get_cannon_muzzle_position(ship: Node3D, idx: int) -> Vector3:
	if ship.has_meta("cannons"):
		var cannons: Array = ship.get_meta("cannons")
		if not cannons.is_empty():
			var cnode := cannons[idx % cannons.size()] as Node3D
			if cnode != null and is_instance_valid(cnode):
				return cnode.global_position
	return ship.global_position + Vector3(0.0, 1.0, 0.0)


func _attach_dive_ship_wake(ship: Node3D) -> void:
	if ship == null or not is_instance_valid(ship):
		return
	var wake := Node3D.new()
	wake.name = "DiveShockWake"
	ship.add_child(wake)
	wake.position = Vector3(0.0, 0.4, 2.2)

	var cone := MeshInstance3D.new()
	var cmesh := CylinderMesh.new()
	cmesh.top_radius = 2.9
	cmesh.bottom_radius = 0.45
	cmesh.height = 4.6
	cmesh.radial_segments = 24
	cmesh.cap_top = false
	cmesh.cap_bottom = false
	cone.mesh = cmesh
	cone.rotation_degrees = Vector3(-72.0, 0.0, 0.0)
	cone.material_override = _make_additive_mat(Color(1.0, 0.62, 0.16, 0.34), 2.8)
	wake.add_child(cone)

	var ring := MeshInstance3D.new()
	var tmesh := TorusMesh.new()
	tmesh.outer_radius = 2.45
	tmesh.inner_radius = 2.15
	tmesh.rings = 28
	tmesh.ring_segments = 8
	ring.mesh = tmesh
	ring.rotation_degrees = Vector3(18.0, 0.0, 0.0)
	ring.material_override = _make_additive_mat(Color(1.0, 0.85, 0.38, 0.55), 3.2)
	wake.add_child(ring)

	_dive_wake_node = wake


func _make_additive_mat(color: Color, emission_energy: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_color = color
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = Color(color.r, color.g, color.b, 1.0)
		mat.emission_energy_multiplier = emission_energy
	return mat


func _spawn_burst_extra(mesh_node: Node3D, mat: Material, light: OmniLight3D, start_scale: Vector3, end_scale: Vector3, duration: float, base_energy: float = 0.0, start_alpha_override: float = 1.0) -> void:
	var sm := mat as StandardMaterial3D
	var start_alpha := sm.albedo_color.a if sm != null else start_alpha_override
	_burst_extras.append({
		"node": mesh_node,
		"mat": mat,
		"light": light,
		"start_scale": start_scale,
		"end_scale": end_scale,
		"start_alpha": start_alpha,
		"base_energy": base_energy,
		"elapsed": 0.0,
		"duration": maxf(duration, 0.04),
	})


static var _balls := {}
static var _shell_mats: Array[StandardMaterial3D] = []
static var _shell_tail: CylinderMesh = null


## Hình cầu dùng chung cho đạn / chớp nòng / khối nổ (tạo hình mới cho từng viên thì mỗi viên thêm mấy bộ đệm GPU)
static func _ball_mesh(radius: float, segs: int, rings: int) -> SphereMesh:
	var key := Vector3(radius, segs, rings)
	if not _balls.has(key):
		var m := SphereMesh.new()
		m.radius = radius
		m.height = radius * 2.0
		m.radial_segments = segs
		m.rings = rings
		_balls[key] = m
	return _balls[key]


func _spawn_cannon_muzzle_flash(muzzle_pos: Vector3) -> void:
	if _fx_root == null or not is_instance_valid(_fx_root):
		return
	var flash := MeshInstance3D.new()
	flash.mesh = _ball_mesh(0.42, 12, 6)
	var fmat := _make_additive_mat(Color(1.0, 0.76, 0.28, 0.92), 4.0)
	flash.material_override = fmat
	_fx_root.add_child(flash)
	flash.global_position = muzzle_pos
	_spawn_burst_extra(flash, fmat, null, Vector3.ONE * 0.45, Vector3.ONE * 1.9, 0.16)


func _spawn_cannonball(from_pos: Vector3, to_pos: Vector3) -> void:
	if _fx_root == null or not is_instance_valid(_fx_root):
		return
	var proj := Node3D.new()
	proj.name = "MoltenCannonball"

	var core := MeshInstance3D.new()
	core.mesh = _ball_mesh(0.24, 14, 8)
	if _shell_mats.is_empty():   # mọi viên đạn chung 3 vật liệu + 1 hình đuôi
		var core_mat := StandardMaterial3D.new()
		core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		core_mat.albedo_color = Color(1.0, 0.92, 0.55, 1.0)
		core_mat.emission_enabled = true
		core_mat.emission = Color(1.0, 0.55, 0.14, 1.0)
		core_mat.emission_energy_multiplier = 4.6
		_shell_mats = [core_mat, _make_additive_mat(Color(1.0, 0.45, 0.08, 0.52), 2.4), _make_additive_mat(Color(1.0, 0.52, 0.12, 0.58), 2.6)]
		_shell_tail = CylinderMesh.new()
		_shell_tail.top_radius = 0.02
		_shell_tail.bottom_radius = 0.26
		_shell_tail.height = 1.75
		_shell_tail.radial_segments = 10
	core.material_override = _shell_mats[0]
	proj.add_child(core)

	var corona := MeshInstance3D.new()
	corona.mesh = _ball_mesh(0.40, 12, 6)
	corona.material_override = _shell_mats[1]
	proj.add_child(corona)

	var tail := MeshInstance3D.new()
	tail.mesh = _shell_tail
	tail.position = Vector3(0.0, 0.0, 0.9)
	tail.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	tail.material_override = _shell_mats[2]
	proj.add_child(tail)

	_fx_root.add_child(proj)
	proj.global_position = from_pos
	spawned_cannonballs_count += 1

	_projectiles.append({
		"node": proj,
		"from": from_pos,
		"to": to_pos,
		"prev_pos": from_pos,
		"elapsed": 0.0,
		"duration": maxf(cannonball_flight_time, 0.05),
	})


func _update_projectiles(delta: float) -> void:
	var i := _projectiles.size() - 1
	while i >= 0:
		var p: Dictionary = _projectiles[i]
		var node := p["node"] as Node3D
		if node == null or not is_instance_valid(node):
			_projectiles.remove_at(i)
			i -= 1
			continue
		var elapsed: float = float(p["elapsed"]) + delta
		var duration: float = float(p["duration"])
		p["elapsed"] = elapsed
		var t := clampf(elapsed / duration, 0.0, 1.0)
		var from_pos: Vector3 = p["from"]
		var to_pos: Vector3 = p["to"]
		var pos := from_pos.lerp(to_pos, t)
		pos.y += sin(t * PI) * 0.65
		var prev_pos: Vector3 = p.get("prev_pos", pos)
		var dir := pos - prev_pos
		p["prev_pos"] = pos
		node.global_position = pos
		if dir.length_squared() > 0.0001:
			var forward := dir.normalized()
			var up_vec := Vector3.RIGHT if absf(forward.dot(Vector3.UP)) > 0.95 else Vector3.UP
			node.look_at(pos + forward, up_vec)

		if t >= 1.0:
			# Bay vào tâm đòn đánh → phát nổ rồi biến mất
			_spawn_explosion_block(to_pos, randf_range(1.45, 2.25), 0.30)
			node.queue_free()
			_projectiles.remove_at(i)
		i -= 1


func _spawn_explosion_block(world_pos: Vector3, max_scale: float = 1.8, duration: float = 0.3) -> void:
	if _fx_root == null or not is_instance_valid(_fx_root):
		return
	var fireball := MeshInstance3D.new()
	fireball.mesh = _ball_mesh(0.48, 16, 10)

	var mat := ShaderMaterial.new()
	mat.shader = EXPLOSION_FIREBALL_SHADER
	mat.set_shader_parameter("inner_color", Color(1.0, 0.96, 0.72, 1.0))
	mat.set_shader_parameter("mid_color", Color(1.0, randf_range(0.36, 0.56), 0.08, 1.0))
	mat.set_shader_parameter("rim_color", Color(0.86, 0.14, 0.04, 1.0))
	mat.set_shader_parameter("noise_seed", randf_range(0.0, 40.0))
	mat.set_shader_parameter("progress", 0.0)
	fireball.material_override = mat

	_fx_root.add_child(fireball)
	fireball.global_position = world_pos
	fireball.rotation = Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35))
	fireball.scale = Vector3.ONE * 0.22
	spawned_explosions_count += 1

	_explosions.append({
		"node": fireball,
		"mat": mat,
		"elapsed": 0.0,
		"duration": maxf(duration, 0.05),
		"max_scale": max_scale,
	})


func _spawn_big_explosion_burst(center: Vector3) -> void:
	Sfx.play_3d(&"ult_big_explosion", center, 1.5, 0.03)
	_spawn_explosion_block(center + Vector3(0.0, 1.1, 0.0), 5.4, 0.56)
	var ring_count := 8 if _is_mobile_node(foxy) else 16
	for i in ring_count:
		var angle := (TAU * float(i)) / float(ring_count)
		var dist := randf_range(0.8, aoe_radius * 0.9)
		var pos := center + Vector3(cos(angle) * dist, randf_range(0.35, 2.5), sin(angle) * dist)
		_spawn_explosion_block(pos, randf_range(2.0, 3.6), randf_range(0.34, 0.52))

	if _fx_root == null or not is_instance_valid(_fx_root):
		return

	# Vòng sóng xung kích kép lan rộng mặt đất
	for ring_idx in 2:
		var shock := MeshInstance3D.new()
		var tmesh := TorusMesh.new()
		tmesh.outer_radius = 1.65
		tmesh.inner_radius = 1.28 if ring_idx == 0 else 1.44
		tmesh.rings = 32
		tmesh.ring_segments = 10
		shock.mesh = tmesh
		var smat := _make_additive_mat(
			Color(1.0, 0.84 if ring_idx == 0 else 0.45, 0.35 if ring_idx == 0 else 0.1, 0.95),
			3.8
		)
		shock.material_override = smat
		_fx_root.add_child(shock)
		shock.global_position = center + Vector3(0.0, 0.25 + float(ring_idx) * 0.22, 0.0)
		var end_r := (aoe_radius * (1.35 if ring_idx == 0 else 1.65)) / 1.65
		_spawn_burst_extra(
			shock, smat, null,
			Vector3(0.35, 0.6, 0.35),
			Vector3(end_r, 0.22, end_r),
			0.48 if ring_idx == 0 else 0.62
		)

	# Cột lửa xoáy bùng nổ dựng đứng giữa tâm (mờ dần tự nhiên ở đỉnh và đáy nhờ ki_aura.gdshader)
	var pillar := MeshInstance3D.new()
	var cmesh := CylinderMesh.new()
	cmesh.top_radius = 1.95
	cmesh.bottom_radius = 1.55
	cmesh.height = 8.4
	cmesh.radial_segments = 24
	cmesh.rings = 6
	cmesh.cap_top = false
	cmesh.cap_bottom = false
	pillar.mesh = cmesh
	var pmat := ShaderMaterial.new()
	pmat.shader = KI_AURA_SHADER
	pmat.set_shader_parameter("ki_outer_color", Color(1.0, 0.30, 0.04, 1.0))
	pmat.set_shader_parameter("ki_core_color", Color(1.0, 0.86, 0.36, 1.0))
	pmat.set_shader_parameter("alpha_strength", 0.92)
	pmat.set_shader_parameter("emission_boost", 1.55)
	pmat.set_shader_parameter("rise_speed", 4.2)
	pmat.set_shader_parameter("flame_sharpness", 2.0)
	pmat.set_shader_parameter("fresnel_power", 1.1)
	pmat.set_shader_parameter("tier_power", 2.0)
	pillar.material_override = pmat
	_fx_root.add_child(pillar)
	pillar.global_position = center + Vector3(0.0, 3.6, 0.0)
	_spawn_burst_extra(pillar, pmat, null, Vector3(0.55, 0.65, 0.55), Vector3(1.35, 1.15, 1.35), 0.52, 0.0, 0.92)

	if not FxBatch.lights_off(foxy):
		# Ánh sáng rọi mạnh khoảnh khắc tàu đâm xuống
		var burst_light := OmniLight3D.new()
		burst_light.light_color = Color(1.0, 0.58, 0.18, 1.0)
		burst_light.light_energy = 4.0
		burst_light.omni_range = aoe_radius * 2.6
		_fx_root.add_child(burst_light)
		burst_light.global_position = center + Vector3(0.0, 2.2, 0.0)
		_spawn_burst_extra(burst_light, null, burst_light, Vector3.ONE, Vector3.ONE, 0.55, 4.0)


func _update_explosions(delta: float) -> void:
	var i := _explosions.size() - 1
	while i >= 0:
		var e: Dictionary = _explosions[i]
		var node := e["node"] as Node3D
		if node == null or not is_instance_valid(node):
			_explosions.remove_at(i)
			i -= 1
			continue
		var elapsed: float = float(e["elapsed"]) + delta
		var duration: float = float(e["duration"])
		e["elapsed"] = elapsed
		var t := clampf(elapsed / duration, 0.0, 1.0)
		var max_s: float = float(e["max_scale"])
		var eased := 1.0 - pow(1.0 - t, 3.0)
		node.scale = Vector3.ONE * lerpf(0.22, max_s, eased)
		var mat := e["mat"] as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("progress", t)
		if t >= 1.0:
			node.queue_free()
			_explosions.remove_at(i)
		i -= 1

	var j := _burst_extras.size() - 1
	while j >= 0:
		var b: Dictionary = _burst_extras[j]
		var bnode := b["node"] as Node3D
		if bnode == null or not is_instance_valid(bnode):
			_burst_extras.remove_at(j)
			j -= 1
			continue
		var elapsed: float = float(b["elapsed"]) + delta
		var duration: float = float(b["duration"])
		b["elapsed"] = elapsed
		var t := clampf(elapsed / duration, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - t, 2.5)
		var s0: Vector3 = b["start_scale"]
		var s1: Vector3 = b["end_scale"]
		bnode.scale = s0.lerp(s1, eased)
		var mat := b["mat"] as StandardMaterial3D
		if mat != null:
			var a0: float = float(b["start_alpha"])
			mat.albedo_color.a = a0 * (1.0 - t * t)
		elif b["mat"] is ShaderMaterial:
			var smat := b["mat"] as ShaderMaterial
			smat.set_shader_parameter("alpha_strength", float(b["start_alpha"]) * (1.0 - t * t))
		var light := b["light"] as OmniLight3D
		if light != null and is_instance_valid(light):
			light.light_energy = float(b["base_energy"]) * (1.0 - t)
		if t >= 1.0:
			bnode.queue_free()
			_burst_extras.remove_at(j)
		j -= 1


# --- Vùng sát thương hình cầu (Spherical AoE) & Khống chế quái trong phạm vi ---

func _setup_spherical_aoe() -> void:
	_aoe_hit_area = HitArea3D.new()
	_aoe_hit_area.name = "UltimateSphericalHitArea"
	_aoe_hit_area.collision_layer = 0
	_aoe_hit_area.collision_mask = 16
	_aoe_hit_area.damage = tick_damage
	_fx_root.add_child(_aoe_hit_area)

	var shape_node := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = aoe_radius
	shape_node.shape = sphere
	_aoe_hit_area.add_child(shape_node)

	# Màn chắn năng lượng Fresnel hình cầu bao phủ vùng sát thương Ultimate
	_aoe_visual_sphere = MeshInstance3D.new()
	var vis_sphere := SphereMesh.new()
	vis_sphere.radius = aoe_radius
	vis_sphere.height = aoe_radius * 2.0
	vis_sphere.radial_segments = 28
	vis_sphere.rings = 16
	_aoe_visual_sphere.mesh = vis_sphere
	_aoe_dome_mat = ShaderMaterial.new()
	_aoe_dome_mat.shader = ULTIMATE_AOE_DOME_SHADER
	_aoe_dome_mat.set_shader_parameter("rim_color", Color(1.0, 0.46, 0.12, 1.0))
	_aoe_dome_mat.set_shader_parameter("band_color", Color(1.0, 0.8, 0.28, 1.0))
	_aoe_dome_mat.set_shader_parameter("fade_alpha", 0.78)
	_aoe_visual_sphere.material_override = _aoe_dome_mat
	_fx_root.add_child(_aoe_visual_sphere)

	# Vòng ấn chú ma thuật xoay tròn trên mặt đất đánh dấu tâm đòn đánh
	_aoe_visual_ring = MeshInstance3D.new()
	var circle_plane := PlaneMesh.new()
	circle_plane.size = Vector2(aoe_radius * 2.35, aoe_radius * 2.35)
	_aoe_visual_ring.mesh = circle_plane
	_aoe_visual_ring.position = Vector3(0.0, 0.05, 0.0)
	_aoe_circle_mat = ShaderMaterial.new()
	_aoe_circle_mat.shader = SWORD_STORM_CIRCLE_SHADER
	_aoe_circle_mat.set_shader_parameter("primary_color", Color(1.0, 0.36, 0.08, 1.0))
	_aoe_circle_mat.set_shader_parameter("core_color", Color(1.0, 0.88, 0.44, 1.0))
	_aoe_circle_mat.set_shader_parameter("spin_speed", 1.35)
	_aoe_circle_mat.set_shader_parameter("fade_alpha", 0.92)
	_aoe_circle_mat.set_shader_parameter("intensity", 1.25)
	_aoe_visual_ring.material_override = _aoe_circle_mat
	_fx_root.add_child(_aoe_visual_ring)

	# Viền vòng lửa sáng rực bao quanh chu vi mặt đất
	var rim := MeshInstance3D.new()
	var rim_mesh := TorusMesh.new()
	rim_mesh.outer_radius = aoe_radius
	rim_mesh.inner_radius = maxf(aoe_radius - 0.18, 0.25)
	rim_mesh.rings = 32
	rim_mesh.ring_segments = 8
	rim.mesh = rim_mesh
	rim.position = Vector3(0.0, 0.08, 0.0)
	rim.scale = Vector3(1.0, 0.25, 1.0)
	_aoe_rim_mat = _make_additive_mat(Color(1.0, 0.48, 0.14, 0.72), 2.6)
	rim.material_override = _aoe_rim_mat
	_fx_root.add_child(rim)

	if not FxBatch.lights_off(foxy):
		_aoe_light = OmniLight3D.new()
		_aoe_light.light_color = Color(1.0, 0.54, 0.18, 1.0)
		_aoe_light.light_energy = 2.4
		_aoe_light.omni_range = aoe_radius * 2.4
		_aoe_light.position = Vector3(0.0, 1.4, 0.0)
		_fx_root.add_child(_aoe_light)


func _capture_and_pin_enemies_in_aoe() -> void:
	var enemies := foxy.find_enemies_in_sphere(_center_pos, aoe_radius)
	for enemy: Node3D in enemies:
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		var immune := foxy.has_method("is_enemy_knockback_immune") and bool(foxy.call("is_enemy_knockback_immune", enemy))
		var id := enemy.get_instance_id()
		if not _trapped_enemies.has(id):
			_trapped_enemies[id] = {
				"pos": enemy.global_position,
				"physics_proc": enemy.is_physics_processing(),
				"proc": enemy.is_processing(),
				"immune": immune,
			}
			if not immune:
				enemy.set_physics_process(false)
				enemy.set_process(false)

	# Giữ mọi quái thường đã bị hút/dính trong vùng đứng yên tại chỗ cho tới khi tổng kết xong sát thương
	for id: int in _trapped_enemies.keys():
		if not is_instance_id_valid(id):
			continue
		var raw_obj := instance_from_id(id)
		if raw_obj == null or not is_instance_valid(raw_obj):
			continue
		var enemy := raw_obj as Node3D
		if enemy == null or enemy.is_queued_for_deletion():
			continue
		var info: Dictionary = _trapped_enemies[id]
		if bool(info.get("immune", false)):
			continue
		enemy.global_position = info["pos"]
		if enemy is CharacterBody3D:
			(enemy as CharacterBody3D).velocity = Vector3.ZERO


func _deal_aoe_damage(amount: int, is_final_burst: bool) -> void:
	if not is_final_burst:
		continuous_damage_ticks += 1
	_capture_and_pin_enemies_in_aoe()

	for id: int in _trapped_enemies.keys():
		if not is_instance_id_valid(id):
			continue
		var raw_obj := instance_from_id(id)
		if raw_obj == null or not is_instance_valid(raw_obj):
			continue
		var enemy := raw_obj as Node3D
		if enemy == null or enemy.is_queued_for_deletion():
			continue
		var info: Dictionary = _trapped_enemies[id]
		var pinned_pos: Vector3 = info["pos"]

		# 1. Gây sát thương qua HurtArea3D (nếu có) như HitArea3D chuẩn
		var hurt_area := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
		if hurt_area != null:
			var dir := (enemy.global_position - _center_pos)
			dir.y = 0.0
			hurt_area.take_damage(dir.normalized() if dir.length_squared() > 0.001 else Vector3.MODEL_FRONT, float(amount))

		# 2. Gọi on_tail_hit cho quái thuộc hệ rừng (TrainingDummy, ChaserEnemy, EchoBat...)
		if is_instance_id_valid(id) and not enemy.is_queued_for_deletion():
			if enemy.is_in_group("tail_hittable") and enemy.has_method("on_tail_hit"):
				enemy.on_tail_hit(_center_pos, false)

		# 3. Gọi take_damage trực tiếp nếu quái kế thừa BaseCharacter
		if is_instance_id_valid(id) and not enemy.is_queued_for_deletion():
			if enemy.has_method("take_damage") and hurt_area == null:
				enemy.take_damage(amount)

		# Giữ nguyên vị trí đứng yên trong suốt thời gian bị dính Ultimate (nếu chưa bị xóa và không miễn nhiễm đẩy lùi)
		if is_instance_id_valid(id) and not enemy.is_queued_for_deletion():
			if not bool(info.get("immune", false)):
				enemy.global_position = pinned_pos
				if enemy is CharacterBody3D:
					(enemy as CharacterBody3D).velocity = Vector3.ZERO
			foxy.attack_landed.emit(enemy)


func _release_trapped_enemies() -> void:
	for id: int in _trapped_enemies.keys():
		if not is_instance_id_valid(id):
			continue
		var raw_obj := instance_from_id(id)
		if raw_obj == null or not is_instance_valid(raw_obj):
			continue
		var enemy := raw_obj as Node3D
		if enemy == null or enemy.is_queued_for_deletion():
			continue
		var info: Dictionary = _trapped_enemies[id]
		var still_alive := true
		if enemy.has_method("is_dead") and enemy.is_dead():
			still_alive = false
		elif "_dead" in enemy and bool(enemy.get("_dead")):
			still_alive = false
		elif "health" in enemy and int(enemy.get("health")) <= 0:
			still_alive = false
		elif "hp" in enemy and float(enemy.get("hp")) <= 0.0:
			still_alive = false

		if enemy.has_method("on_ultimate_released"):
			enemy.on_ultimate_released()
		if is_instance_id_valid(id) and still_alive and not enemy.is_queued_for_deletion():
			enemy.set_physics_process(bool(info["physics_proc"]))
			enemy.set_process(bool(info["proc"]))
	_trapped_enemies.clear()


# --- Gun Ultimate: 4 Phân Thân Combo -> Rút Lui -> Camera Zoom Foxy Thật Bắn Siêu Kameha ---

func _enter_gun_ultimate() -> void:
	_is_gun_ultimate = true
	_gun_ult_phase = GunUltPhase.CLONES_ATK
	_phase_elapsed = 0.0
	_gun_ult_ticks_done = 0
	_gun_ult_total_damage_dealt = 0.0
	_gun_clones.clear()
	_gun_ult_beam = null

	_gun_target = foxy.find_highest_hp_ultimate_target()
	foxy.last_ultimate_target = _gun_target
	if _gun_target != null and is_instance_valid(_gun_target):
		_center_pos = foxy.project_to_ground(_gun_target.global_position)
	else:
		_center_pos = foxy.project_to_ground(_start_pos + foxy.forward() * foxy.ultimate_fallback_distance)

	# Đưa Foxy thật lùi ra xa mục tiêu để đứng tụ lực sẵn (như Hold E)
	var away := _start_pos - _center_pos
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = -foxy.forward()
	if away.length_squared() < 0.01:
		away = Vector3.BACK
	away = away.normalized()
	var vantage := _find_in_bounds_gun_vantage(_center_pos, away, gun_ult_vantage_distance)
	foxy.global_position = vantage
	foxy.reset_physics_interpolation()
	var to_tgt := _center_pos - foxy.global_position
	to_tgt.y = 0.0
	if to_tgt.length_squared() > 0.001:
		foxy.face_direction(to_tgt.normalized(), true)

	foxy.movement_enabled = false
	foxy.ignore_gravity = true
	foxy.velocity = Vector3.ZERO
	foxy.animator.play(&"hold", 0.05, 1.0, true)
	foxy.set_gun_barrel_glow(true, 0.35, 0.016)
	foxy.set_gun_kameha_lighting(true, 0.65, false)

	_gun_ult_cam = foxy.get_viewport().get_camera_3d() if foxy.get_viewport() != null else null
	if _gun_ult_cam != null and is_instance_valid(_gun_ult_cam):
		_gun_ult_saved_fov = _gun_ult_cam.fov
	else:
		_gun_ult_saved_fov = -1.0

	# Khóa camera tạm vào vùng mục tiêu trong lúc 4 phân thân combo (quái vẫn tự do di chuyển)
	foxy.lock_camera_to(_center_pos)
	_spawn_gun_ult_clones()


## Súng của phân thân: gộp 1 lần lúc vào màn rồi dùng chung. Gộp lúc tung chiêu là khựng nặng trên web – đọc mesh đã nạp
## (`surface_get_arrays`) bắt CPU chờ GPU, 4 khẩu × 8 khối từng tốn tới ~0,8 s trên điện thoại.
static func _clone_gun_mesh() -> Mesh:
	if _clone_gun == null:
		var g := CLONE_GUN_SCENE.instantiate() as Node3D
		var mi := MeshMerge.merge(g, 2, "Merged", true)
		if mi != null:
			for k in mi.mesh.get_surface_count():
				(mi.mesh as ArrayMesh).surface_set_material(k, mi.get_surface_override_material(k))
			_clone_gun = mi.mesh
		g.free()
	return _clone_gun


func _ready() -> void:
	_clone_gun_mesh()


static func _shared_clone_mat(is_cyan: bool) -> StandardMaterial3D:
	if _clone_mats.is_empty():
		for tint in [Color(0.28, 0.85, 1.0, 0.75), Color(1.0, 0.62, 0.18, 0.75)]:
			var m := StandardMaterial3D.new()
			# màu gốc (màu đỉnh) + sắc phát sáng trong 1 lần vẽ – trước là lớp phủ cộng sáng vẽ thêm lần nữa
			m.vertex_color_use_as_albedo = true
			m.roughness = 0.9
			m.emission_enabled = true
			m.emission = Color(tint.r, tint.g, tint.b)
			m.emission_energy_multiplier = tint.a
			_clone_mats.append(m)
	var mat := _clone_mats[0 if is_cyan else 1]
	mat.emission_energy_multiplier = 0.75
	return mat


func _spawn_gun_ult_clones() -> void:
	var host: Node = foxy.get_parent() if foxy.get_parent() != null else foxy
	var src_gun := foxy.weapon_holder.get_node_or_null("Gun") as Node3D if foxy.weapon_holder != null else null
	var angles := [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]
	var cyan_mat := _shared_clone_mat(true)
	var orange_mat := _shared_clone_mat(false)
	for i in range(4):
		var ang: float = angles[i]
		var out_dir := Vector3(cos(ang), 0.0, sin(ang)).normalized()
		var spawn_pos := foxy.project_to_ground(_center_pos + out_dir * gun_ult_clone_radius)

		var clone := Node3D.new()
		clone.name = "FoxyGunUltClone_%d" % i
		host.add_child(clone)
		clone.global_position = spawn_pos
		clone.scale = Vector3.ONE * gun_ult_clone_scale

		var model := FOXY_CLONE_MODEL_SCENE.instantiate()
		model.name = "Model"
		clone.add_child(model)

		var mat_ov := cyan_mat if i == 0 else orange_mat
		for child in model.find_children("*", "MeshInstance3D", true, false):
			var mi := child as MeshInstance3D
			if mi != null:
				mi.mesh = FOXY_CLONE_MESH
				mi.material_override = mat_ov
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		if src_gun != null:
			var sk := model.find_child("Skeleton3D", true, false) as Skeleton3D
			if sk != null:
				var wh_idx := sk.find_bone("WeaponHolder")
				if wh_idx != -1:
					var att := BoneAttachment3D.new()
					att.bone_name = "WeaponHolder"
					sk.add_child(att)
					var gun_copy := MeshInstance3D.new()
					gun_copy.mesh = _clone_gun_mesh()
					gun_copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					gun_copy.transform = src_gun.transform
					att.add_child(gun_copy)

		var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null and ap.has_animation(&"Attack_gun1"):
			ap.speed_scale = 2.8
			ap.play(&"Attack_gun1")

		var aim := _get_gun_ult_target_pos() - clone.global_position
		aim.y = 0.0
		if aim.length_squared() > 0.001:
			clone.rotation.y = atan2(aim.x, aim.z)

		_gun_clones.append({
			"node": clone,
			"ap": ap,
			"out_dir": out_dir,
			"combo_step": 0,
			"shot_timer": 0.06,
			"mat": mat_ov,
		})


func _get_gun_ult_target_pos() -> Vector3:
	if _gun_target != null and is_instance_valid(_gun_target):
		var cur_hp := foxy._get_enemy_current_hp(_gun_target)
		if cur_hp > 0.0:
			return _gun_target.global_position
	return _center_pos


func _update_gun_ultimate(delta: float) -> void:
	var real_delta := delta / maxf(Engine.time_scale, 0.05)
	_phase_elapsed += real_delta

	match _gun_ult_phase:
		GunUltPhase.CLONES_ATK:
			var tgt_pos := _get_gun_ult_target_pos()
			_center_pos = Vector3(tgt_pos.x, _center_pos.y, tgt_pos.z)
			foxy.lock_camera_to(_center_pos)

			var c_prog := clampf(_phase_elapsed / maxf(gun_ult_clones_duration, 0.05), 0.0, 1.0)
			foxy.set_gun_barrel_glow(true, lerpf(0.35, 0.85, c_prog), real_delta)
			foxy.set_gun_kameha_lighting(true, lerpf(0.55, 0.85, c_prog), false)
			var to_tgt := tgt_pos - foxy.global_position
			to_tgt.y = 0.0
			if to_tgt.length_squared() > 0.001:
				foxy.face_direction(to_tgt.normalized(), true)

			var target_step := 0 if c_prog < 0.33 else (1 if c_prog < 0.66 else 2)
			var anims := [&"Attack_gun1", &"Attack_gun2", &"Attack_gun3"]
			for entry in _gun_clones:
				var clone := entry["node"] as Node3D
				if clone == null or not is_instance_valid(clone):
					continue
				var aim := tgt_pos - clone.global_position
				aim.y = 0.0
				if aim.length_squared() > 0.001:
					clone.rotation.y = atan2(aim.x, aim.z)
				var ap := entry["ap"] as AnimationPlayer
				if int(entry["combo_step"]) != target_step:
					entry["combo_step"] = target_step
					if ap != null and ap.has_animation(anims[target_step]):
						ap.speed_scale = 2.8
						ap.play(anims[target_step])
				entry["shot_timer"] = float(entry["shot_timer"]) - real_delta
				if float(entry["shot_timer"]) <= 0.0:
					entry["shot_timer"] = 0.16
					var shot_dir := aim.normalized() if aim.length_squared() > 0.001 else Vector3.BACK
					var b := foxy.spawn_gun_bullet(shot_dir, 46.0, 0.175, 0.5)
					if b != null:
						b.global_position = clone.global_position + Vector3(0.0, 0.9, 0.0) + shot_dir * 0.55

			if _phase_elapsed >= gun_ult_clones_duration:
				_gun_ult_phase = GunUltPhase.CLONES_RETREAT
				_phase_elapsed = 0.0

		GunUltPhase.CLONES_RETREAT:
			var r_prog := clampf(_phase_elapsed / maxf(gun_ult_retreat_duration, 0.05), 0.0, 1.0)
			for entry in _gun_clones:
				var clone := entry["node"] as Node3D
				if clone == null or not is_instance_valid(clone):
					continue
				var out_dir: Vector3 = entry["out_dir"]
				clone.global_position += out_dir * (14.0 * real_delta)
				clone.rotation.y = atan2(out_dir.x, out_dir.z)
				var mat := entry["mat"] as StandardMaterial3D
				if mat != null:
					mat.emission_energy_multiplier = clampf(1.0 - r_prog, 0.0, 1.0) * 0.75

			# Camera lia & zoom to lại chỗ Foxy thật đang tụ lực ở ngoài vùng camera
			foxy.lock_camera_to(_center_pos.lerp(foxy.global_position + Vector3(0.0, 0.35, 0.0), r_prog))
			if _gun_ult_cam != null and is_instance_valid(_gun_ult_cam) and _gun_ult_saved_fov > 0.0:
				_gun_ult_cam.fov = lerpf(_gun_ult_saved_fov, _gun_ult_saved_fov * 0.56, r_prog)
			foxy.set_gun_barrel_glow(true, lerpf(0.85, 1.0, r_prog), real_delta)

			if _phase_elapsed >= gun_ult_retreat_duration:
				_free_gun_ult_clones()
				_gun_ult_phase = GunUltPhase.REAL_CHARGE
				_phase_elapsed = 0.0
				_freeze_gun_ult_enemies()

		GunUltPhase.REAL_CHARGE:
			var ch_prog := clampf(_phase_elapsed / maxf(gun_ult_charge_duration, 0.05), 0.0, 1.0)
			foxy.lock_camera_to(foxy.global_position + Vector3(0.0, 0.35, 0.0))
			if _gun_ult_cam != null and is_instance_valid(_gun_ult_cam) and _gun_ult_saved_fov > 0.0:
				_gun_ult_cam.fov = lerpf(_gun_ult_saved_fov * 0.56, _gun_ult_saved_fov * 0.50, ch_prog)
			foxy.set_gun_barrel_glow(true, 1.0 + 0.25 * sin(ch_prog * PI * 6.0), real_delta)
			foxy.set_gun_kameha_lighting(true, 1.0, false)
			if _phase_elapsed >= gun_ult_charge_duration:
				_unfreeze_gun_ult_enemies()
				_fire_gun_ult_blast()

		GunUltPhase.REAL_BLAST:
			var b_prog := clampf(_phase_elapsed / maxf(gun_ult_blast_duration, 0.05), 0.0, 1.0)
			var light_fade := clampf((1.0 - b_prog) / 0.25, 0.0, 1.0)
			foxy.set_gun_kameha_lighting(true, light_fade, true)

			# Khi bắn đòn tụ: zoom camera qua chỗ target để thấy rõ hiệu ứng trúng đòn & đẩy lùi
			var pan_t := clampf(b_prog * 4.0, 0.0, 1.0)
			var tgt_pos := _get_gun_ult_target_pos()
			foxy.lock_camera_to(foxy.global_position.lerp(tgt_pos, pan_t))
			if _gun_ult_cam != null and is_instance_valid(_gun_ult_cam) and _gun_ult_saved_fov > 0.0:
				_gun_ult_cam.fov = lerpf(_gun_ult_saved_fov * 0.50, _gun_ult_saved_fov * 0.78, pan_t)

			var expected_ticks := mini(gun_ult_blast_ticks, int(floor(b_prog * float(gun_ult_blast_ticks))) + 1)
			while _gun_ult_ticks_done < expected_ticks:
				_gun_ult_ticks_done += 1
				_apply_gun_ult_blast_tick()

			if _phase_elapsed >= gun_ult_blast_duration:
				Engine.time_scale = 1.0
				_cleanup_gun_ultimate()
				_is_gun_ultimate = false
				change_state(next_grounded_state())


func _fire_gun_ult_blast() -> void:
	_gun_ult_phase = GunUltPhase.REAL_BLAST
	_phase_elapsed = 0.0
	_gun_ult_ticks_done = 0

	var tgt_pos := _get_gun_ult_target_pos()
	var aim_dir := tgt_pos - foxy.global_position
	aim_dir.y = 0.0
	if aim_dir.length_squared() < 0.001:
		aim_dir = foxy.forward()
	else:
		aim_dir = aim_dir.normalized()
	_gun_ult_aim_dir = aim_dir
	foxy.face_direction(aim_dir, true)
	foxy.lock_camera_to(foxy.global_position + aim_dir * 3.0)

	foxy.set_gun_barrel_glow(false)
	foxy.animator.play(&"knockup", 0.04, 1.35, true)
	_gun_ult_beam = foxy.spawn_gun_kameha_beam(aim_dir, 42.0, 3.2, 0.0, gun_ult_blast_duration)
	Engine.time_scale = clampf(gun_ult_time_scale, 0.15, 1.0)


func _collect_beam_sweep_enemies(beam_start: Vector3, beam_dir: Vector3, beam_len: float, radius: float) -> Array[Node3D]:
	var hit_list: Array[Node3D] = []
	if _gun_target != null and is_instance_valid(_gun_target):
		hit_list.append(_gun_target)
	if foxy.get_tree() == null:
		return hit_list
	var dir_2d := Vector2(beam_dir.x, beam_dir.z).normalized()
	var start_2d := Vector2(beam_start.x, beam_start.z)
	for n in foxy.get_tree().get_nodes_in_group("enemy"):
		var e := n as Node3D
		if e == null or not is_instance_valid(e) or hit_list.has(e):
			continue
		var p_2d := Vector2(e.global_position.x, e.global_position.z)
		var rel := p_2d - start_2d
		var proj := clampf(rel.dot(dir_2d), -1.5, beam_len)
		var closest := start_2d + dir_2d * proj
		if p_2d.distance_to(closest) <= radius and absf(e.global_position.y - beam_start.y) <= 4.0:
			hit_list.append(e)
	return hit_list


func _apply_gun_ult_blast_tick() -> void:
	continuous_damage_ticks += 1
	var total_dmg := float(foxy.gun_damage) * 48.6
	var tick_dmg := total_dmg / float(maxi(gun_ult_blast_ticks, 1))
	_gun_ult_total_damage_dealt += tick_dmg

	foxy.trigger_screen_shake(0.32, 0.18, 48.0)

	var hit_list := _collect_beam_sweep_enemies(foxy.global_position, _gun_ult_aim_dir, 42.0, 3.8)
	for enemy in hit_list:
		var hurt_area := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
		if hurt_area != null:
			hurt_area.take_damage(_gun_ult_aim_dir, tick_dmg)
		elif enemy.has_method("take_damage"):
			enemy.call("take_damage", tick_dmg)
		# Đẩy lùi mọi quái trên đường bắn khá nhiều + giật liên tục lúc trúng
		if is_instance_valid(enemy):
			foxy.apply_enemy_displacement(enemy, _gun_ult_aim_dir * gun_ult_push_speed, 0.24)
			if not foxy.is_enemy_knockback_immune(enemy):
				enemy.global_position += Vector3(_rng_gun_jitter(), 0.0, _rng_gun_jitter())
			if enemy.has_method("flash"):
				enemy.call("flash", Color(0.55, 0.95, 1.0), 0.10)
		foxy.attack_landed.emit(enemy)

	# Quét kích hoạt các vật thể có thể đánh trúng trên đường đi (công tắc, bia...)
	if _gun_ult_ticks_done == 1 and foxy.get_tree() != null:
		var start_2d := Vector2(foxy.global_position.x, foxy.global_position.z)
		var dir_2d := Vector2(_gun_ult_aim_dir.x, _gun_ult_aim_dir.z).normalized()
		for n in foxy.get_tree().get_nodes_in_group("tail_hittable"):
			var obj_n := n as Node3D
			if obj_n == null or not is_instance_valid(obj_n) or hit_list.has(obj_n):
				continue
			var p_2d := Vector2(obj_n.global_position.x, obj_n.global_position.z)
			var proj := clampf((p_2d - start_2d).dot(dir_2d), 0.0, 42.0)
			if p_2d.distance_to(start_2d + dir_2d * proj) <= 3.8 and obj_n.has_method("on_tail_hit"):
				obj_n.call("on_tail_hit", foxy.global_position, true)


func _freeze_gun_ult_enemies() -> void:
	_gun_ult_frozen_enemies.clear()
	if foxy.get_tree() == null:
		return
	for n in foxy.get_tree().get_nodes_in_group("enemy"):
		var e := n as Node3D
		if e == null or not is_instance_valid(e):
			continue
		var iid := e.get_instance_id()
		_gun_ult_frozen_enemies[iid] = {
			"physics": e.is_physics_processing(),
			"process": e.is_processing(),
		}
		e.set_physics_process(false)
		e.set_process(false)
		if e is CharacterBody3D:
			(e as CharacterBody3D).velocity = Vector3.ZERO


func _unfreeze_gun_ult_enemies() -> void:
	for iid: int in _gun_ult_frozen_enemies.keys():
		if not is_instance_id_valid(iid):
			continue
		var e := instance_from_id(iid) as Node
		if e == null or not is_instance_valid(e) or e.is_queued_for_deletion():
			continue
		var info: Dictionary = _gun_ult_frozen_enemies[iid]
		e.set_physics_process(bool(info.get("physics", true)))
		e.set_process(bool(info.get("process", true)))
	_gun_ult_frozen_enemies.clear()


func _find_in_bounds_gun_vantage(center: Vector3, preferred_away: Vector3, desired_dist: float) -> Vector3:
	if not foxy.is_inside_tree() or foxy.get_world_3d() == null:
		return foxy.project_to_ground(center + preferred_away * desired_dist)
	var space := foxy.get_world_3d().direct_space_state
	var angles := [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.5, -2.5, PI]
	var best_pos := _start_pos
	var best_dist := -1.0
	for ang: float in angles:
		var dir := preferred_away.rotated(Vector3.UP, ang).normalized()
		var test_dist := desired_dist
		# Dò tường chắn ngang (layer 1) để không nhảy ra ngoài ranh giới map
		var hq := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 1.0, center + dir * desired_dist + Vector3.UP * 1.0, 1)
		hq.exclude = [foxy.get_rid()]
		var h_hit := space.intersect_ray(hq)
		if not h_hit.is_empty():
			var hit_p: Vector3 = h_hit["position"]
			var wall_d := Vector2(hit_p.x - center.x, hit_p.z - center.z).length()
			test_dist = maxf(wall_d - 1.35, 0.0)
		if test_dist < 3.5:
			continue
		var cand := center + dir * test_dist
		# Dò mặt sàn bên dưới (layer 1) để chắc chắn vị trí nằm trên sàn hợp lệ của map
		var vq := PhysicsRayQueryParameters3D.create(cand + Vector3.UP * 3.0, cand + Vector3.UP * -6.0, 1)
		vq.exclude = [foxy.get_rid()]
		var v_hit := space.intersect_ray(vq)
		if v_hit.is_empty():
			continue
		var floor_p: Vector3 = v_hit["position"]
		if absf(floor_p.y - center.y) > 2.5:
			continue
		if test_dist >= desired_dist * 0.78:
			return Vector3(cand.x, floor_p.y, cand.z)
		if test_dist > best_dist:
			best_dist = test_dist
			best_pos = Vector3(cand.x, floor_p.y, cand.z)
	return best_pos


func _rng_gun_jitter() -> float:
	return randf_range(-0.18, 0.18)


func _free_gun_ult_clones() -> void:
	for entry in _gun_clones:
		var clone := entry.get("node") as Node3D
		if clone != null and is_instance_valid(clone):
			clone.queue_free()
	_gun_clones.clear()


func _cleanup_gun_ultimate() -> void:
	Engine.time_scale = 1.0
	_unfreeze_gun_ult_enemies()
	_free_gun_ult_clones()
	if _gun_ult_beam != null and is_instance_valid(_gun_ult_beam):
		_gun_ult_beam.queue_free()
	_gun_ult_beam = null
	if _gun_ult_cam != null and is_instance_valid(_gun_ult_cam) and _gun_ult_saved_fov > 0.0:
		_gun_ult_cam.fov = _gun_ult_saved_fov
	_gun_ult_saved_fov = -1.0
	_gun_ult_cam = null
	foxy.set_gun_barrel_glow(false)
	foxy.set_gun_kameha_lighting(false)
	foxy.unlock_camera()
	foxy.movement_enabled = true
	foxy.ignore_gravity = false
	foxy.velocity = Vector3.ZERO
	foxy.last_ultimate_target = null
