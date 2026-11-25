class_name PyramidBossRoomController
extends Node3D

## Điều khiển trình tự sự kiện Lăng Mộ Pharaoh:
## Foxy tiến gần ngôi mộ bên phải -> Khóa cổng vào & Ngôi Mộ -> Rung chuyển, bật mở nắp mộ
## -> Pharaoh Khafra trỗi dậy (Giai đoạn 1: Vua Xác Ướp 100 HP -> Giai đoạn 2: Thần Mặt Trời 130 HP)
## -> Sinh bình hồi máu 5 HP định kỳ mỗi 15s -> Hạ Boss mở Rương Kho Báu & Cửa Ra.

const S_PHARAOH_BOSS := preload("res://entities/enemies/desert/pharaoh_mummy_boss.gd")
const S_HEALTH_PICKUP := preload("res://components/pickups/health_pickup.gd")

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
@export var return_portal_path: NodePath
@export var cinematic_time_scale: float = 1.0

@export_group("Cầu Hồi Máu Đấu Trường")
@export var heal_spawn_interval: float = 15.0
@export var heal_spawn_amount: int = 5
@export var max_active_heals: int = 3

const DOOR_LEFT_OPEN_Z := -4.35
const DOOR_LEFT_CLOSED_Z := -1.40
const DOOR_RIGHT_OPEN_Z := 4.35
const DOOR_RIGHT_CLOSED_Z := 1.40
const TOMB_SEAL_PUSH_THRESHOLD_X := 16.2
const TOMB_SEAL_SAFE_PLAYER_X := 14.8

const GEM_LIT_COLOR := Color(1.0, 0.84, 0.24, 1.0)
const GEM_DIM_COLOR := Color(0.28, 0.22, 0.16, 0.55)

var awakened: bool = false
var fight_active: bool = false
var defeated: bool = false
var doors_closed: bool = false
var tomb_seal_active: bool = false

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
var _return_portal: Node3D

var _boss_hud_layer: CanvasLayer
var _hp_fill: ColorRect
var _hp_text: Label
var _boss_title: Label
var _stage_gem_1: ColorRect
var _stage_gem_2: ColorRect
var _shield_prompt: Label
var _supernova_warning: Label
var _hp_bar_max_w: float = 480.0

var _heal_spawn_timer: float = 0.0
var _active_heals: Array[Node] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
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
	_return_portal = get_node_or_null(return_portal_path) as Node3D

	_set_doors_closed(false, false, 1.0)
	_set_tomb_seal_active(false, false, 1.0)

	if _victory_chest != null:
		_victory_chest.visible = false
		_victory_chest.set_process(false)
		_set_static_body_enabled(_victory_chest, false)

	if _boss != null:
		var tomb_pos := _base.global_position if _base != null else Vector3(24.8, 0.55, 0.0)
		_boss.cinematic_time_scale = cinematic_time_scale
		_boss.set_dormant_in_tomb(tomb_pos + Vector3(0.0, -0.35, 0.0))
		_boss.hp_changed.connect(_on_boss_hp_changed)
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

	_build_boss_hp_hud()

	var player := _find_player()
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
		var cand := Vector3(_rng.randf_range(-13.0, 13.0), 0.35, _rng.randf_range(-13.0, 13.0))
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
			player.call("face_direction", Vector3.RIGHT, false)
		if "camera_focus_enabled" in player:
			prev_cam_enabled = bool(player.get("camera_focus_enabled"))
			if ts < 0.4:
				player.set("camera_focus_enabled", false)
		var focus_target := (_base.global_position if _base != null else Vector3(24.8, 1.0, 0.0)) + Vector3(-1.5, 1.8, 0.0)
		if ts >= 0.4 and player.has_method("focus_camera_on") and bool(player.get("camera_focus_enabled")):
			player.call("focus_camera_on", focus_target, 1.5 * ts)

	# Đóng 2 cánh cửa bên trái & khóa vùng chuyển cảnh để giữ đấu trường
	_set_doors_closed(true, true, ts)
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
	get_tree().call_group("hud", "flash_message", "PHARAOH KHAFRA — VUA XÁC ƯỚP THỨC TỈNH!", 2.8)
	if _boss != null:
		var emerge_origin := _base.global_position if _base != null else Vector3(24.8, 0.55, 0.0)
		await _boss.awaken_visual_step(emerge_origin + Vector3(0.0, -0.35, 0.0), boss_emerge_target, ts)
	else:
		await _wait(0.8 * ts)

	if not is_inside_tree():
		return

	# Đẩy nhẹ Player ra ngoài vạch phong ấn (tránh kẹt trong khu mộ) và bật bức tường vô hình TombSealWall
	if player != null and player.global_position.x > TOMB_SEAL_PUSH_THRESHOLD_X and absf(player.global_position.z) <= 9.2:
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
	if _boss_hud_layer != null:
		_boss_hud_layer.visible = true
	_update_hud_stage_phase(1, 1)
	if _boss != null:
		_boss.begin_combat()
	boss_fight_started.emit()


func _on_boss_hp_changed(cur_hp: float, max_hp_v: float) -> void:
	if _hp_fill == null or _hp_text == null:
		return
	var ratio := clampf(cur_hp / maxf(max_hp_v, 1.0), 0.0, 1.0)
	_hp_fill.size.x = _hp_bar_max_w * ratio
	_hp_text.text = "%d / %d" % [ceili(maxf(cur_hp, 0.0)), ceili(max_hp_v)]


func _on_boss_stage_changed(stage: int, _max_hp_v: float) -> void:
	_update_hud_stage_phase(stage, 1)
	_apply_room_lighting(stage >= 2)


func _on_boss_phase_changed(stage: int, phase: int) -> void:
	_update_hud_stage_phase(stage, phase)


func _on_boss_shield_state_changed(active: bool, prompt_text: String, _progress: int, _required: int) -> void:
	if _shield_prompt == null:
		return
	_shield_prompt.visible = active
	_shield_prompt.text = prompt_text if active else ""


func _on_boss_supernova_state_changed(active: bool, remaining_sec: float, is_blasting: bool) -> void:
	if _supernova_warning == null:
		return
	_supernova_warning.visible = active
	if not active:
		_supernova_warning.text = ""
	elif is_blasting:
		_supernova_warning.text = "BỨC XẠ MẶT TRỜI 360° ĐANG BÙNG NỔ — GIỮ VỊ TRÍ SAU TRỤ!"
		_supernova_warning.add_theme_color_override("font_color", Color(1.0, 0.28, 0.16))
	else:
		_supernova_warning.text = "QUANG PHÁO MẶT TRỜI 360°! Chạy nấp sau 1 trong 4 Trụ góc (Tây Bắc / Tây Nam / Đông Bắc / Đông Nam)! (%.1fs)" % maxf(remaining_sec, 0.0)
		_supernova_warning.add_theme_color_override("font_color", Color(1.0, 0.86, 0.22))


func _update_hud_stage_phase(stage: int, phase: int) -> void:
	if _stage_gem_1 != null:
		_stage_gem_1.color = GEM_LIT_COLOR if stage == 1 else GEM_DIM_COLOR
	if _stage_gem_2 != null:
		_stage_gem_2.color = GEM_LIT_COLOR
	if _hp_fill == null or _boss_title == null:
		return
	if stage == 1:
		if phase <= 1:
			_boss_title.text = "PHARAOH KHAFRA — VUA XÁC ƯỚP HỒI SINH"
			_boss_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38))
			_hp_fill.color = Color(0.88, 0.56, 0.16)
		else:
			_boss_title.text = "PHARAOH KHAFRA — LỜI NGUYỀN LĂNG MỘ"
			_boss_title.add_theme_color_override("font_color", Color(1.0, 0.62, 0.28))
			_hp_fill.color = Color(0.95, 0.34, 0.14)
	else:
		if phase <= 1:
			_boss_title.text = "KHAFRA — THẦN MẶT TRỜI BẤT TỬ"
			_boss_title.add_theme_color_override("font_color", Color(1.0, 0.94, 0.45))
			_hp_fill.color = Color(1.0, 0.78, 0.14)
		else:
			_boss_title.text = "KHAFRA — CUỒNG NỘ THẦN MẶT TRỜI"
			_boss_title.add_theme_color_override("font_color", Color(1.0, 0.46, 0.32))
			_hp_fill.color = Color(1.0, 0.22, 0.18)


func _apply_room_lighting(stage2_solar: bool) -> void:
	if not is_inside_tree():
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
		tw.tween_property(we.environment, "ambient_light_energy", 0.72 if stage2_solar else 0.52, 0.8 * ts)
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
	if _boss_hud_layer != null:
		_boss_hud_layer.visible = false
	if _shield_prompt != null:
		_shield_prompt.visible = false
	if _supernova_warning != null:
		_supernova_warning.visible = false
	_apply_room_lighting(false)

	var ts := maxf(cinematic_time_scale, 0.02)
	_set_doors_closed(false, true, ts)
	_set_tomb_seal_active(false, true, ts)

	if _victory_chest != null:
		_victory_chest.visible = true
		_victory_chest.set_process(true)
		_set_static_body_enabled(_victory_chest, true)
		_victory_chest.scale = Vector3.ONE * 0.1
		create_tween().tween_property(_victory_chest, "scale", Vector3.ONE, 0.45 * ts).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if _return_portal != null and _return_portal.has_method("activate"):
		_return_portal.call("activate")
	# Hạ boss = xong map Sa mạc: cổng ra Lăng Mộ giờ là ĐÍCH (về Bản đồ thế giới) thay vì quay lại Kim Tự Tháp
	if _return_portal != null and _return_portal.has_signal("reached"):
		_return_portal.set("auto_change_scene", false)
		_return_portal.set("transition_message", "Rời Lăng Mộ – Sa mạc đã được giải phóng!")
		if not _return_portal.is_connected("reached", _on_exit_after_victory):
			_return_portal.connect("reached", _on_exit_after_victory, CONNECT_ONE_SHOT)

	boss_defeated.emit()
	get_tree().call_group("hud", "flash_message", "Đã đánh bại Pharaoh Khafra! Rương Pharaoh & Cửa Ra Lăng Mộ đã mở!", 5.0)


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


func _set_static_body_enabled(node: Node, enabled: bool) -> void:
	for c in node.find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).set_deferred("disabled", not enabled)


func _build_boss_hp_hud() -> void:
	_boss_hud_layer = CanvasLayer.new()
	_boss_hud_layer.name = "BossHealthHUD"
	_boss_hud_layer.layer = 15
	_boss_hud_layer.visible = false
	add_child(_boss_hud_layer)

	var panel := Control.new()
	panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_hud_layer.add_child(panel)

	_boss_title = Label.new()
	_boss_title.text = "PHARAOH KHAFRA — VUA XÁC ƯỚP HỒI SINH"
	_boss_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_title.anchor_left = 0.5
	_boss_title.anchor_right = 0.5
	_boss_title.offset_left = -290
	_boss_title.offset_right = 290
	_boss_title.offset_top = 40
	_boss_title.add_theme_font_size_override("font_size", 18)
	_boss_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38))
	_boss_title.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_boss_title.add_theme_constant_override("outline_size", 5)
	_boss_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_boss_title)

	# 2 Ngọc Giai Đoạn (Stage Gems) ở bên trái thanh máu Boss
	_stage_gem_1 = _make_stage_gem(panel, "StageGem1", -274)
	_stage_gem_2 = _make_stage_gem(panel, "StageGem2", -258)

	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.06, 0.04, 0.88)
	bg.anchor_left = 0.5
	bg.anchor_right = 0.5
	bg.offset_left = -244
	bg.offset_right = 244
	bg.offset_top = 68
	bg.offset_bottom = 92
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(bg)

	_hp_fill = ColorRect.new()
	_hp_fill.name = "BossHpFill"
	_hp_fill.color = Color(0.88, 0.56, 0.16)
	_hp_fill.position = Vector2(4, 4)
	_hp_fill.size = Vector2(_hp_bar_max_w, 16)
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(_hp_fill)

	_hp_text = Label.new()
	_hp_text.text = ""
	_hp_text.visible = false
	_hp_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_text.add_theme_font_size_override("font_size", 13)
	_hp_text.add_theme_color_override("font_color", Color.WHITE)
	_hp_text.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_hp_text.add_theme_constant_override("outline_size", 4)
	_hp_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(_hp_text)

	_shield_prompt = Label.new()
	_shield_prompt.name = "ShieldPromptLabel"
	_shield_prompt.visible = false
	_shield_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shield_prompt.anchor_left = 0.5
	_shield_prompt.anchor_right = 0.5
	_shield_prompt.offset_left = -320
	_shield_prompt.offset_right = 320
	_shield_prompt.offset_top = 98
	_shield_prompt.add_theme_font_size_override("font_size", 15)
	_shield_prompt.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0))
	_shield_prompt.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_shield_prompt.add_theme_constant_override("outline_size", 5)
	_shield_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_shield_prompt)

	_supernova_warning = Label.new()
	_supernova_warning.name = "SupernovaWarningLabel"
	_supernova_warning.visible = false
	_supernova_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_supernova_warning.anchor_left = 0.5
	_supernova_warning.anchor_right = 0.5
	_supernova_warning.offset_left = -460
	_supernova_warning.offset_right = 460
	_supernova_warning.offset_top = 122
	_supernova_warning.add_theme_font_size_override("font_size", 16)
	_supernova_warning.add_theme_color_override("font_color", Color(1.0, 0.86, 0.22))
	_supernova_warning.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.96))
	_supernova_warning.add_theme_constant_override("outline_size", 6)
	_supernova_warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_supernova_warning)


func _make_stage_gem(parent: Control, gem_name: String, offset_x: float) -> ColorRect:
	var g := ColorRect.new()
	g.name = gem_name
	g.color = GEM_LIT_COLOR
	g.anchor_left = 0.5
	g.anchor_right = 0.5
	g.offset_left = offset_x
	g.offset_right = offset_x + 12.0
	g.offset_top = 74
	g.offset_bottom = 86
	g.pivot_offset = Vector2(6.0, 6.0)
	g.rotation = PI * 0.25
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(g)
	return g


func _wait(seconds: float) -> void:
	await get_tree().create_timer(maxf(seconds, 0.02)).timeout


func _find_player() -> Node3D:
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if ps.size() > 0 else null
