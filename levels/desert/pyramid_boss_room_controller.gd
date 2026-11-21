class_name PyramidBossRoomController
extends Node3D

## Điều khiển trình tự sự kiện Lăng Mộ Pharaoh:
## Foxy tiến gần ngôi mộ bên phải -> Khóa cổng vào -> Rung chuyển, bật mở nắp mộ
## -> Vệ Thần Sa Thạch trỗi dậy -> Hiện Boss HP Bar & chiến đấu -> Mở kho báu + cổng ra.

const S_GOLEM_BOSS := preload("res://entities/enemies/desert/sandstone_golem_boss.gd")

signal awakening_started
signal boss_fight_started
signal boss_defeated

@export var tomb_trigger_path: NodePath
@export var sarcophagus_base_path: NodePath
@export var sarcophagus_lid_path: NodePath
@export var tomb_glow_light_path: NodePath
@export var tomb_shockwave_path: NodePath
@export var boss_path: NodePath
@export var entrance_seal_path: NodePath
@export var victory_chest_path: NodePath
@export var return_portal_path: NodePath
@export var cinematic_time_scale: float = 1.0

var awakened: bool = false
var fight_active: bool = false
var defeated: bool = false

var _trigger: Area3D
var _base: Node3D
var _lid: Node3D
var _glow_light: OmniLight3D
var _shockwave: MeshInstance3D
var _boss: S_GOLEM_BOSS
var _entrance_seal: StaticBody3D
var _victory_chest: Node3D
var _return_portal: Node3D

var _boss_hud_layer: CanvasLayer
var _hp_fill: ColorRect
var _hp_text: Label
var _boss_title: Label
var _hp_bar_max_w: float = 480.0


func _ready() -> void:
	_trigger = get_node_or_null(tomb_trigger_path) as Area3D
	_base = get_node_or_null(sarcophagus_base_path) as Node3D
	_lid = get_node_or_null(sarcophagus_lid_path) as Node3D
	_glow_light = get_node_or_null(tomb_glow_light_path) as OmniLight3D
	_shockwave = get_node_or_null(tomb_shockwave_path) as MeshInstance3D
	_boss = get_node_or_null(boss_path) as S_GOLEM_BOSS
	_entrance_seal = get_node_or_null(entrance_seal_path) as StaticBody3D
	_victory_chest = get_node_or_null(victory_chest_path) as Node3D
	_return_portal = get_node_or_null(return_portal_path) as Node3D

	if _entrance_seal != null:
		_set_seal_locked(false)

	if _victory_chest != null:
		_victory_chest.visible = false
		_victory_chest.set_process(false)
		_set_static_body_enabled(_victory_chest, false)

	if _boss != null:
		var tomb_pos := _base.global_position if _base != null else Vector3(11.5, 0.55, 0.0)
		_boss.set_dormant_in_tomb(tomb_pos + Vector3(0.0, -0.35, 0.0))
		_boss.hp_changed.connect(_on_boss_hp_changed)
		_boss.phase_changed.connect(_on_boss_phase_changed)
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
		var focus_target := (_base.global_position if _base != null else Vector3(11.5, 1.0, 0.0)) + Vector3(-1.5, 1.8, 0.0)
		if ts >= 0.4 and player.has_method("focus_camera_on") and bool(player.get("camera_focus_enabled")):
			player.call("focus_camera_on", focus_target, 1.5 * ts)

	# Đóng cổng bên trái để giữ đấu trường
	_set_seal_locked(true)
	get_tree().call_group("hud", "flash_message", "Ngôi mộ cổ đại đang rung chuyển dữ dội!", 2.5)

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

	# Pha 3: Boss Vệ Thần Sa Thạch trỗi dậy từ trong quan tài bước xuống sân đấu
	get_tree().call_group("hud", "flash_message", "Vệ Thần Sa Thạch thức tỉnh!", 2.5)
	if _boss != null:
		var emerge_origin := _base.global_position if _base != null else Vector3(11.6, 0.55, 0.0)
		await _boss.awaken_visual_step(emerge_origin + Vector3(0.0, -0.35, 0.0), Vector3(6.2, 0.0, 0.0), ts)
	else:
		await _wait(0.8 * ts)

	if not is_inside_tree():
		return

	if _glow_light != null:
		create_tween().tween_property(_glow_light, "light_energy", 2.2, 0.5 * ts)

	# Pha 4: Mở khóa điều khiển (nếu đã lia xong hoặc fast-test) & Bắt đầu chiến đấu
	if player != null:
		if "camera_focus_enabled" in player:
			player.set("camera_focus_enabled", prev_cam_enabled)
		if "cinematic_lock" in player:
			player.set("cinematic_lock", false)
		if player.has_method("unlock_camera"):
			player.call("unlock_camera")

	fight_active = true
	if _boss_hud_layer != null:
		_boss_hud_layer.visible = true
	if _boss != null:
		_boss.begin_combat()
	boss_fight_started.emit()


func _on_boss_hp_changed(cur_hp: float, max_hp_v: float) -> void:
	if _hp_fill == null or _hp_text == null:
		return
	var ratio := clampf(cur_hp / maxf(max_hp_v, 1.0), 0.0, 1.0)
	_hp_fill.size.x = _hp_bar_max_w * ratio
	_hp_text.text = "%d / %d" % [ceili(maxf(cur_hp, 0.0)), ceili(max_hp_v)]


func _on_boss_phase_changed(phase: int) -> void:
	if phase >= 2 and _hp_fill != null and _boss_title != null:
		_hp_fill.color = Color(0.95, 0.24, 0.14)
		_boss_title.text = "VỆ THẦN SA THẠCH — CUỒNG NỘ"


func _on_boss_died(_enemy: ForestEnemy) -> void:
	if defeated:
		return
	defeated = true
	fight_active = false
	if _boss_hud_layer != null:
		_boss_hud_layer.visible = false
	_set_seal_locked(false)

	if _victory_chest != null:
		_victory_chest.visible = true
		_victory_chest.set_process(true)
		_set_static_body_enabled(_victory_chest, true)
		_victory_chest.scale = Vector3.ONE * 0.1
		create_tween().tween_property(_victory_chest, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if _return_portal != null and _return_portal.has_method("activate"):
		_return_portal.call("activate")

	boss_defeated.emit()
	get_tree().call_group("hud", "flash_message", "Đã đánh bại Vệ Thần Sa Thạch! Rương Pharaoh & Cổng Trở Về đã mở!", 5.0)


func _set_seal_locked(locked: bool) -> void:
	if _entrance_seal == null:
		return
	_entrance_seal.visible = locked
	_set_static_body_enabled(_entrance_seal, locked)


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
	_boss_title.text = "VỆ THẦN SA THẠCH — NGƯỜI GÁC MỘ PHARAOH"
	_boss_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_title.anchor_left = 0.5
	_boss_title.anchor_right = 0.5
	_boss_title.offset_left = -280
	_boss_title.offset_right = 280
	_boss_title.offset_top = 42
	_boss_title.add_theme_font_size_override("font_size", 18)
	_boss_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38))
	_boss_title.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_boss_title.add_theme_constant_override("outline_size", 5)
	_boss_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_boss_title)

	var bg := ColorRect.new()
	bg.color = Color(0.10, 0.06, 0.04, 0.85)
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
	_hp_fill.color = Color(0.92, 0.58, 0.14)
	_hp_fill.position = Vector2(4, 4)
	_hp_fill.size = Vector2(_hp_bar_max_w, 16)
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(_hp_fill)

	_hp_text = Label.new()
	_hp_text.text = "80 / 80"
	_hp_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_text.add_theme_font_size_override("font_size", 13)
	_hp_text.add_theme_color_override("font_color", Color.WHITE)
	_hp_text.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_hp_text.add_theme_constant_override("outline_size", 4)
	_hp_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(_hp_text)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(maxf(seconds, 0.02)).timeout


func _find_player() -> Node3D:
	var ps := get_tree().get_nodes_in_group("player")
	return ps[0] as Node3D if ps.size() > 0 else null
