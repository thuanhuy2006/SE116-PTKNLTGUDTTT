class_name PyramidBossRoomController
extends Node3D

## Điều khiển trình tự sự kiện Lăng Mộ Pharaoh:
## Foxy tiến gần ngôi mộ bên phải -> Khóa cổng vào & Ngôi Mộ -> Rung chuyển, bật mở nắp mộ
## -> Pharaoh Khafra trỗi dậy (Giai đoạn 1: Vua Xác Ướp 100 HP -> Giai đoạn 2: Thần Mặt Trời 130 HP)
## -> Sinh bình hồi máu 5 HP định kỳ mỗi 15s -> Hạ Boss mở Rương Kho Báu & Cửa Ra.
## HUD (ADR 0003 + ADR 0005): export `hud` trỏ vào `HUD/GameHud`, nối `PharaohMummyBoss` qua
## `HudContract`, đẩy trực tiếp tên boss, dấu giai đoạn, khiên và gợi ý lên `BossStatusBar` /
## `Hint`, đồng thời vào nhóm `"challenge"` để `HudHost` giữ đếm ngược Quang Pháo ở `%Counter`.

const S_PHARAOH_BOSS := preload("res://entities/enemies/desert/pharaoh_mummy_boss.gd")
const S_HEALTH_PICKUP := preload("res://components/pickups/health_pickup.gd")
const S_VAULT_CHEST_REWARD := preload("res://components/puzzle/boss_vault_chest_reward.gd")

signal awakening_started
signal boss_fight_started
signal boss_defeated

@export var tomb_trigger_path: NodePath
@export var sarcophagus_base_path: NodePath
@export var sarcophagus_lid_path: NodePath
@export var tomb_glow_light_path: NodePath
@export var tomb_shockwave_path: NodePath
@export var boss_path: NodePath
@export var entrance_door_left_path: NodePath
@export var entrance_door_right_path: NodePath
@export var tomb_seal_wall_path: NodePath
@export var boss_emerge_target: Vector3 = Vector3(17.8, 0.0, 0.0)
@export var victory_chest_path: NodePath
@export var north_door_left_path: NodePath
@export var north_door_right_path: NodePath
@export var north_vault_chest_path: NodePath
@export var return_portal_path: NodePath
@export var hud: NodePath
@export var cinematic_time_scale: float = 1.0
## Trận diễn ra trong Đấu trường Vô Tận: không có cửa, vạch phong ấn hay lời dẫn của phòng lăng mộ.
@export var in_arena: bool = false

@export_group("Cầu Hồi Máu Đấu Trường")
@export var heal_spawn_interval: float = 15.0
@export var heal_spawn_amount: int = 5
@export var max_active_heals: int = 3
## Cầu hồi máu rơi trong khoảng này quanh gốc (nửa cạnh, m)
@export var heal_half_size: float = 13.0

const DOOR_LEFT_OPEN_Z := -4.35
const DOOR_LEFT_CLOSED_Z := -1.40
const DOOR_RIGHT_OPEN_Z := 4.35
const DOOR_RIGHT_CLOSED_Z := 1.40
const NORTH_DOOR_LEFT_CLOSED_X := -1.40
const NORTH_DOOR_LEFT_OPEN_X := -4.35
const NORTH_DOOR_RIGHT_CLOSED_X := 1.40
const NORTH_DOOR_RIGHT_OPEN_X := 4.35
const TOMB_SEAL_PUSH_THRESHOLD_X := 16.2
const TOMB_SEAL_SAFE_PLAYER_X := 14.8
const TOTAL_BOSS_STAGES := 2

var awakened: bool = false
var fight_active: bool = false
var defeated: bool = false
var doors_closed: bool = false
var tomb_seal_active: bool = false
var north_vault_open: bool = false

var _trigger: Area3D
var _base: Node3D
var _lid: Node3D
var _glow_light: OmniLight3D
var _shockwave: MeshInstance3D
var _boss: S_PHARAOH_BOSS
var _door_left: StaticBody3D
var _door_right: StaticBody3D
var _tomb_seal_wall: StaticBody3D
var _victory_chest: Node3D
var _north_door_left: StaticBody3D
var _north_door_right: StaticBody3D
var _north_vault_chest: S_VAULT_CHEST_REWARD
var _return_portal: Node3D

## Cờ cho HudHost._poll_counter() (nhóm "challenge") hiển thị đếm ngược Quang Pháo ở %Counter.
var running: bool = false
var _hud: GameHud
var _hud_bound: bool = false
var _active_shield_hint: String = ""
var _supernova_status_text: String = ""

## Phần thưởng sau khi hạ Pharaoh: mở Phòng Kho Báu Phía Bắc chứa Rương Lớn; tương tác mở rương → nhận Súng
## (+ nguyên liệu) → kết thúc map Sa mạc.
var reward: Node3D
var guide_arrow: GuideArrow
var _lid_rest_pos := Vector3.ZERO
var _lid_rest_rot := Vector3.ZERO

var _heal_spawn_timer: float = 0.0
var _active_heals: Array[Node] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	add_to_group("challenge")
	_trigger = get_node_or_null(tomb_trigger_path) as Area3D
	_base = get_node_or_null(sarcophagus_base_path) as Node3D
	_lid = get_node_or_null(sarcophagus_lid_path) as Node3D
	_glow_light = get_node_or_null(tomb_glow_light_path) as OmniLight3D
	_shockwave = get_node_or_null(tomb_shockwave_path) as MeshInstance3D
	_boss = get_node_or_null(boss_path) as S_PHARAOH_BOSS
	_door_left = get_node_or_null(entrance_door_left_path) as StaticBody3D
	_door_right = get_node_or_null(entrance_door_right_path) as StaticBody3D
	_tomb_seal_wall = get_node_or_null(tomb_seal_wall_path) as StaticBody3D
	_victory_chest = get_node_or_null(victory_chest_path) as Node3D
	_north_door_left = get_node_or_null(north_door_left_path) as StaticBody3D
	_north_door_right = get_node_or_null(north_door_right_path) as StaticBody3D
	_north_vault_chest = get_node_or_null(north_vault_chest_path) as S_VAULT_CHEST_REWARD
	_return_portal = get_node_or_null(return_portal_path) as Node3D
	_hud = get_node_or_null(hud) as GameHud
	if _lid != null:
		_lid_rest_pos = _lid.position
		_lid_rest_rot = _lid.rotation

	_set_doors_closed(false, false, 1.0)
	_set_tomb_seal_active(false, false, 1.0)
	_set_north_doors_open(false, false, 1.0)

	if _victory_chest != null:
		_victory_chest.visible = false
		_victory_chest.set_process(false)
		_set_static_body_enabled(_victory_chest, false)

	if _boss != null:
		var tomb_pos := _base.global_position if _base != null else Vector3(24.8, 0.55, 0.0)
		_boss.cinematic_time_scale = cinematic_time_scale
		_boss.set_dormant_in_tomb(tomb_pos + Vector3(0.0, -0.35, 0.0))
		_boss.stage_changed.connect(_on_boss_stage_changed)
		_boss.phase_changed.connect(_on_boss_phase_changed)
		_boss.shield_state_changed.connect(_on_boss_shield_state_changed)
		_boss.supernova_state_changed.connect(_on_boss_supernova_state_changed)
		_boss.died.connect(_on_boss_died)

	if _trigger != null:
		_trigger.set_collision_mask_value(1, true)
		_trigger.set_collision_mask_value(2, true)
		if not _trigger.body_entered.is_connected(_on_trigger_body_entered):
			_trigger.body_entered.connect(_on_trigger_body_entered)

	_bind_hud()

	var player := _find_player()
	if in_arena:
		return
	if player != null and player.has_method("face_direction"):
		player.call_deferred("face_direction", Vector3.RIGHT, true)
	get_tree().call_group("hud", "flash_message", "Tiến lại gần Ngôi Mộ Pharaoh ở phía Đông...", 3.5)


func _process(delta: float) -> void:
	if not fight_active or defeated:
		return
	for i in range(_active_heals.size() - 1, -1, -1):
		if not is_instance_valid(_active_heals[i]):
			_active_heals.remove_at(i)
	_heal_spawn_timer += delta
	if _heal_spawn_timer >= maxf(heal_spawn_interval, 0.05):
		_heal_spawn_timer = 0.0
		if _active_heals.size() < maxi(max_active_heals, 1):
			_spawn_arena_heal_orb()


func _spawn_arena_heal_orb() -> Node3D:
	var host: Node = get_parent() if get_parent() != null else self
	var chosen := Vector3.ZERO
	for _attempt in range(18):
		var cand := Vector3(_rng.randf_range(-heal_half_size, heal_half_size), 0.35, _rng.randf_range(-heal_half_size, heal_half_size))
		var ok := true
		for cp in get_tree().get_nodes_in_group(&"solar_cover_pillar"):
			if cp is Node3D and Vector2((cp as Node3D).global_position.x - cand.x, (cp as Node3D).global_position.z - cand.z).length() < 3.2:
				ok = false
				break
		if ok:
			for ex in _active_heals:
				if ex is Node3D and (ex as Node3D).global_position.distance_to(cand) < 3.5:
					ok = false
					break
		if ok:
			chosen = cand
			break

	var pickup := Area3D.new()
	pickup.name = "ArenaHealOrb_%d" % _rng.randi_range(100, 9999)
	pickup.set_script(S_HEALTH_PICKUP)
	pickup.set("flat_heal_amount", heal_spawn_amount)
	pickup.set("lifetime", 30.0)
	pickup.position = chosen
	host.add_child(pickup)
	_active_heals.append(pickup)
	get_tree().call_group("hud", "flash_message", "Cầu Hồi Máu (+%d HP) đã xuất hiện trên sân đấu!" % heal_spawn_amount, 1.8)
	return pickup


func _clear_active_heals() -> void:
	for h in _active_heals:
		if is_instance_valid(h):
			h.queue_free()
	_active_heals.clear()


func _on_trigger_body_entered(body: Node3D) -> void:
	if awakened or not body.is_in_group("player"):
		return
	trigger_awakening()


func trigger_awakening() -> void:
	if awakened:
		return
	awakened = true
	awakening_started.emit()
	_run_awakening_sequence()


func _run_awakening_sequence() -> void:
	if not in_arena:   # Vô Tận: EndlessBossSet.rise() thổi tù và
		Sfx.play(&"wave_horn", 0.0, 0.02, 0.8)
	var ts := maxf(cinematic_time_scale, 0.02)
	if _boss != null:
		_boss.cinematic_time_scale = ts
	var player := _find_player()
	var prev_cam_enabled := true

	if player != null:
		if "cinematic_lock" in player:
			player.set("cinematic_lock", true)
		if player is CharacterBody3D:
			(player as CharacterBody3D).velocity = Vector3.ZERO
		if player.has_method("face_direction"):
			var to_tomb := (_base.global_position if _base != null else Vector3(24.8, 0.0, 0.0)) - player.global_position
			player.call("face_direction", Vector3(to_tomb.x, 0.0, to_tomb.z).normalized() if in_arena else Vector3.RIGHT, false)
		if "camera_focus_enabled" in player:
			prev_cam_enabled = bool(player.get("camera_focus_enabled"))
			if ts < 0.4:
				player.set("camera_focus_enabled", false)
		var focus_target := (_base.global_position if _base != null else Vector3(24.8, 1.0, 0.0)) + (Vector3(0.0, 1.8, -2.6) if in_arena else Vector3(-1.5, 1.8, 0.0))
		if ts >= 0.4 and player.has_method("focus_camera_on") and bool(player.get("camera_focus_enabled")):
			player.call("focus_camera_on", focus_target, 1.5 * ts)

	# Đóng 2 cánh cửa bên trái & khóa vùng chuyển cảnh để giữ đấu trường
	_set_doors_closed(true, true, ts)
	if not in_arena:
		get_tree().call_group("hud", "flash_message", "Cửa lăng mộ đã đóng! Ngôi mộ Pharaoh đang rung chuyển dữ dội!", 2.5)

	# Pha 1: Quan tài rung lắc & ánh sáng cổ ngữ bùng lên
	var base_origin := _base.position if _base != null else Vector3.ZERO
	var lid_origin := _lid.position if _lid != null else Vector3.ZERO
	var shake_tw := create_tween()
	for i in range(8):
		var sx := (0.14 if i % 2 == 0 else -0.14) * (1.0 - float(i) * 0.05)
		var sz := (0.10 if i % 3 == 0 else -0.10)
		if _lid != null:
			shake_tw.tween_property(_lid, "position", lid_origin + Vector3(sx, 0.04, sz), 0.08 * ts)
		if _base != null:
			shake_tw.parallel().tween_property(_base, "position", base_origin + Vector3(-sx * 0.5, 0.0, -sz * 0.5), 0.08 * ts)
	if _lid != null:
		shake_tw.tween_property(_lid, "position", lid_origin, 0.05 * ts)
	if _base != null:
		shake_tw.parallel().tween_property(_base, "position", base_origin, 0.05 * ts)

	if _glow_light != null:
		var glow_tw := create_tween().set_parallel()
		glow_tw.tween_property(_glow_light, "light_energy", 9.5, 0.65 * ts)
		glow_tw.tween_property(_glow_light, "light_color", Color(1.0, 0.52, 0.14), 0.65 * ts)

	await _wait(0.70 * ts)
	if not is_inside_tree():
		return

	# Pha 2: Nắp quan tài nhấc lên & trượt văng sang cạnh bệ mộ kèm sóng năng lượng
	if _shockwave != null:
		_shockwave.visible = true
		_shockwave.scale = Vector3(0.5, 0.2, 0.5)
		var smat := _shockwave.get_surface_override_material(0) as StandardMaterial3D
		if smat == null:
			smat = _shockwave.material_override as StandardMaterial3D
		if smat != null:
			smat.albedo_color.a = 0.9
		var sw_tw := create_tween().set_parallel()
		sw_tw.tween_property(_shockwave, "scale", Vector3(7.5, 0.25, 7.5), 0.65 * ts).set_ease(Tween.EASE_OUT)
		if smat != null:
			sw_tw.tween_property(smat, "albedo_color:a", 0.0, 0.65 * ts)
		sw_tw.chain().tween_callback(func() -> void:
			if is_instance_valid(_shockwave):
				_shockwave.visible = false
		)

	if _lid != null:
		var lid_tw := create_tween()
		lid_tw.tween_property(_lid, "position", lid_origin + Vector3(-0.3, 0.85, 0.0), 0.24 * ts).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		lid_tw.tween_property(_lid, "position", lid_origin + Vector3(1.2, -0.95, -2.5), 0.42 * ts).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		lid_tw.parallel().tween_property(_lid, "rotation", Vector3(0.32, 0.35, -0.38), 0.42 * ts)
		await lid_tw.finished
	else:
		await _wait(0.65 * ts)

	if not is_inside_tree():
		return

	# Pha 3: Pharaoh Khafra trỗi dậy từ trong quan tài bước xuống sân đấu
	if not in_arena:
		get_tree().call_group("hud", "flash_message", "PHARAOH KHAFRA — VUA XÁC ƯỚP THỨC TỈNH!", 2.8)
	if _boss != null:
		var emerge_origin := _base.global_position if _base != null else Vector3(24.8, 0.55, 0.0)
		await _boss.awaken_visual_step(emerge_origin + Vector3(0.0, -0.35, 0.0), boss_emerge_target, ts)
	else:
		await _wait(0.8 * ts)

	if not is_inside_tree():
		return

	# Đẩy nhẹ Player ra ngoài vạch phong ấn (tránh kẹt trong khu mộ) và bật bức tường vô hình TombSealWall
	if not in_arena and player != null and player.global_position.x > TOMB_SEAL_PUSH_THRESHOLD_X and absf(player.global_position.z) <= 9.2:
		player.global_position = Vector3(TOMB_SEAL_SAFE_PLAYER_X, 0.05, clampf(player.global_position.z, -8.5, 8.5))
	_set_tomb_seal_active(true, false, ts)

	if _glow_light != null:
		create_tween().tween_property(_glow_light, "light_energy", 2.2, 0.5 * ts)

	await _wait(0.20 * ts)
	if not is_inside_tree():
		return

	# Pha 4: Mở khóa điều khiển & Bắt đầu chiến đấu
	if player != null:
		if "camera_focus_enabled" in player:
			player.set("camera_focus_enabled", prev_cam_enabled)
		if "cinematic_lock" in player:
			player.set("cinematic_lock", false)
		if player.has_method("unlock_camera"):
			player.call("unlock_camera")

	fight_active = true
	_heal_spawn_timer = 0.0
	_bind_hud()
	if _hud != null:
		_hud.set_boss_shield(false)
	_update_hud_stage_phase(1, 1)
	if _boss != null:
		_boss.begin_combat()
	boss_fight_started.emit()


## Nối tín hiệu máu và trạng thái hoạt động của Boss tới GameHud theo HudContract.
func _bind_hud() -> void:
	if _hud_bound or _hud == null or _boss == null:
		return
	_hud_bound = true
	HudContract.bind(_hud, _boss)
	_hud.set_boss_shield(false)


func _on_boss_stage_changed(stage: int, _max_hp_v: float) -> void:
	_update_hud_stage_phase(stage, 1)
	_apply_room_lighting(stage >= 2)


func _on_boss_phase_changed(stage: int, phase: int) -> void:
	_update_hud_stage_phase(stage, phase)


func _on_boss_shield_state_changed(active: bool, prompt_text: String, _progress: int, _required: int) -> void:
	if _hud != null:
		_hud.set_boss_shield(active)
	if active and prompt_text != "":
		_set_shield_hint(prompt_text)
	else:
		_clear_shield_hint()


func _set_shield_hint(text: String) -> void:
	if _active_shield_hint == text:
		return
	_active_shield_hint = text
	if _hud != null:
		_hud.show_hint(text)


func _clear_shield_hint() -> void:
	if _active_shield_hint == "":
		return
	var prev := _active_shield_hint
	_active_shield_hint = ""
	if _hud != null:
		_hud.hide_hint(prev)


## Chuỗi trạng thái cho HudHost._poll_counter() khi Quang Pháo 360° đang chạy.
func status_text() -> String:
	return _supernova_status_text


func _on_boss_supernova_state_changed(active: bool, remaining_sec: float, is_blasting: bool) -> void:
	if not active:
		_clear_supernova_warning()
		return
	if is_blasting:
		_supernova_status_text = "BỨC XẠ MẶT TRỜI 360° — GIỮ VỊ TRÍ SAU TRỤ!"
	else:
		_supernova_status_text = "QUANG PHÁO 360° — Nấp sau 4 Trụ góc! (%.1fs)" % maxf(remaining_sec, 0.0)
	running = true
	if _hud != null:
		_hud.set_counter(_supernova_status_text)


func _clear_supernova_warning() -> void:
	running = false
	_supernova_status_text = ""
	if _hud != null:
		_hud.set_counter("")


func _update_hud_stage_phase(stage: int, phase: int) -> void:
	if _hud == null:
		return
	_hud.set_boss_stages(clampi(stage, 1, TOTAL_BOSS_STAGES), TOTAL_BOSS_STAGES)
	var title := ""
	if stage == 1:
		title = "PHARAOH KHAFRA — VUA XÁC ƯỚP HỒI SINH" if phase <= 1 else "PHARAOH KHAFRA — LỜI NGUYỀN LĂNG MỘ"
	else:
		title = "KHAFRA — THẦN MẶT TRỜI BẤT TỬ" if phase <= 1 else "KHAFRA — CUỒNG NỘ THẦN MẶT TRỜI"
	_hud.set_boss_title(title)


func _apply_room_lighting(stage2_solar: bool) -> void:
	if in_arena or not is_inside_tree():
		return
	var host := get_parent()
	if host == null:
		return
	var ts := maxf(cinematic_time_scale, 0.05)
	var sun := host.get_node_or_null("Environment/TombSunLight") as DirectionalLight3D
	var we := host.get_node_or_null("Environment/WorldEnvironment") as WorldEnvironment
	var center_light := host.get_node_or_null("Decor/Light_Center") as OmniLight3D

	var tw := create_tween().set_parallel()
	if sun != null:
		tw.tween_property(sun, "light_energy", 0.85 if stage2_solar else 0.50, 0.8 * ts)
		tw.tween_property(sun, "light_color", Color(1.0, 0.84, 0.46) if stage2_solar else Color(0.84, 0.65, 0.44), 0.8 * ts)
	if we != null and we.environment != null:
		tw.tween_property(we.environment, "ambient_light_energy", 0.91 if stage2_solar else 0.95, 0.8 * ts)
		tw.tween_property(we.environment, "ambient_light_color", Color(0.56, 0.44, 0.22) if stage2_solar else Color(0.38, 0.28, 0.18), 0.8 * ts)
	if center_light != null:
		tw.tween_property(center_light, "light_energy", 6.0 if stage2_solar else 3.8, 0.8 * ts)
		tw.tween_property(center_light, "light_color", Color(1.0, 0.82, 0.34) if stage2_solar else Color(0.96, 0.62, 0.28), 0.8 * ts)


func _on_boss_died(_enemy: ForestEnemy) -> void:
	if defeated:
		return
	defeated = true
	fight_active = false
	_clear_active_heals()
	_clear_shield_hint()
	_clear_supernova_warning()
	if _hud != null:
		_hud.set_boss_shield(false)
		_hud.set_boss_title("")
		_hud.set_boss_stages(0, 0)
		_hud.set_boss_active(false)
	_apply_room_lighting(false)
	# Endless: không mở kho báu / cửa ra Cốt truyện (không rơi Súng, không hoàn thành map) – EndlessBossBridge lo phần thưởng
	if load("res://data/endless/endless_hooks.gd").is_active():
		boss_defeated.emit()
		return

	get_tree().create_timer(1.2).timeout.connect(Sfx.play.bind(&"jingle_victory", 0.0, 0.0))
	var ts := maxf(cinematic_time_scale, 0.02)
	_set_doors_closed(false, true, ts)
	_set_tomb_seal_active(false, true, ts)
	_set_north_doors_open(true, true, ts)

	# Cửa ra không kết thúc map nữa – kết thúc bằng Rương Lớn trong Phòng Kho Báu Phía Bắc
	if _return_portal != null:
		if _return_portal.has_method("set_trigger_enabled"):
			_return_portal.call("set_trigger_enabled", false)
		else:
			_return_portal.set_deferred("monitoring", false)
	_setup_north_vault_reward(ts)

	boss_defeated.emit()
	get_tree().call_group("hud", "flash_message", "Đã đánh bại Pharaoh Khafra! Phòng kho báu phía Bắc đã mở — hãy vào mở Rương Lớn để nhận phần thưởng.", 5.0)


## Mở khóa Rương Lớn ở Phòng Kho Báu Phía Bắc + dựng mũi tên dẫn đường & lia camera tới cửa vừa mở
func _setup_north_vault_reward(ts: float = 1.0) -> void:
	if _north_vault_chest != null:
		var amount := 40
		if _victory_chest != null and _victory_chest.get("amber") != null:
			amount = int(_victory_chest.get("amber"))
		_north_vault_chest.material_amount = amount
		_north_vault_chest.unlock()
		reward = _north_vault_chest
		if not _north_vault_chest.taken.is_connected(_on_reward_taken):
			_north_vault_chest.taken.connect(_on_reward_taken, CONNECT_ONE_SHOT)
		guide_arrow = GuideArrow.new()
		guide_arrow.name = "NorthVaultGuideArrow"
		guide_arrow.target = _north_vault_chest.global_position + Vector3.UP * 1.4
		add_child(guide_arrow)
		_north_vault_chest.opened.connect(func() -> void:
			if is_instance_valid(guide_arrow):
				guide_arrow.dismiss(), CONNECT_ONE_SHOT)
	if ts >= 0.4:
		var player := _find_player()
		if player != null and bool(player.get("camera_focus_enabled")) and player.has_method("focus_camera_on"):
			player.call("focus_camera_on", Vector3(5.0, 2.4, -20.4), 1.4 * ts)


func _on_reward_taken() -> void:
	get_tree().call_group("hud", "flash_message", "Sa mạc đã được giải phóng!", 3.0)
	await get_tree().create_timer(2.2).timeout
	_on_exit_after_victory()


## Qua cổng ra sau khi hạ Pharaoh → Level về đích (hoàn thành map Sa mạc, GameManager mở map kế)
func _on_exit_after_victory() -> void:
	var n: Node = self
	while n != null and not (n is Level):
		n = n.get_parent()
	if n != null:
		(n as Level)._on_goal_reached()


func _set_doors_closed(closed: bool, animate: bool = false, ts: float = 1.0) -> void:
	doors_closed = closed
	var left_z := DOOR_LEFT_CLOSED_Z if closed else DOOR_LEFT_OPEN_Z
	var right_z := DOOR_RIGHT_CLOSED_Z if closed else DOOR_RIGHT_OPEN_Z
	if animate and _door_left != null and is_inside_tree():
		Sfx.play_3d(&"stone_door", _door_left.global_position, -2.0, 0.03)

	if _return_portal != null:
		if _return_portal.has_method("set_trigger_enabled"):
			_return_portal.call("set_trigger_enabled", not closed)
		else:
			_return_portal.set_deferred("monitoring", not closed)

	for pair in [[_door_left, left_z], [_door_right, right_z]]:
		var door := pair[0] as StaticBody3D
		if door == null:
			continue
		var target_pos := Vector3(door.position.x, door.position.y, float(pair[1]))
		if animate and is_inside_tree():
			var dur := maxf((0.42 if closed else 0.55) * ts, 0.03)
			var tw := create_tween()
			tw.tween_property(door, "position:z", target_pos.z, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN if closed else Tween.EASE_OUT)
		else:
			door.position = target_pos


func _set_tomb_seal_active(active: bool, _animate: bool = false, _ts: float = 1.0) -> void:
	tomb_seal_active = active
	if _tomb_seal_wall == null:
		return
	_set_static_body_enabled(_tomb_seal_wall, active)
	_tomb_seal_wall.visible = false


func _set_north_doors_open(opened_flag: bool, animate: bool = false, ts: float = 1.0) -> void:
	north_vault_open = opened_flag
	var left_x := NORTH_DOOR_LEFT_OPEN_X if opened_flag else NORTH_DOOR_LEFT_CLOSED_X
	var right_x := NORTH_DOOR_RIGHT_OPEN_X if opened_flag else NORTH_DOOR_RIGHT_CLOSED_X
	for pair in [[_north_door_left, left_x], [_north_door_right, right_x]]:
		var door := pair[0] as StaticBody3D
		if door == null:
			continue
		var target_x := float(pair[1])
		if animate and is_inside_tree():
			var dur := maxf(0.65 * ts, 0.03)
			var tw := create_tween()
			tw.tween_property(door, "position:x", target_x, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if opened_flag else Tween.EASE_IN)
		else:
			door.position.x = target_x


func _set_static_body_enabled(node: Node, enabled: bool) -> void:
	for c in node.find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).set_deferred("disabled", not enabled)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(maxf(seconds, 0.02)).timeout


func _find_player() -> Node3D:
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if ps.size() > 0 else null
