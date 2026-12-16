class_name PyramidBossPortal
extends LevelGoal

## Cổng dịch chuyển hai chiều giữa Đại Kim Tự Tháp (`desert_region_v3.tscn`) và Lăng Mộ Pharaoh (`pyramid_boss_room.tscn`).
## Cổng Đại Lò Rèn (map Núi → `mountain_boss.tscn`) cũng dùng script này, một chiều (`one_way`).
## Không tham gia group `level_goal` để tránh kích hoạt `Level._on_goal_reached()` -> `GameManager` mở menu chọn màn.

@export_file("*.tscn") var target_scene_path: String = "res://levels/desert/pyramid_boss_room.tscn"
@export var target_portal: String = ""
@export var transition_message: String = "Bước vào Lăng Mộ Pharaoh..."
@export var fade_duration: float = 0.25
@export var auto_change_scene: bool = true
@export var invisible_trigger: bool = true
## Một chiều: màn đang rời được giải phóng (màn tới không có cổng về)
@export var one_way: bool = false

var _fade_started := false
var _arrival_cooldown: float = 0.0


func _ready() -> void:
	# Quét cả layer 1 (mặc định của Foxy3D) lẫn layer 2 ("player")
	set_collision_mask_value(1, true)
	set_collision_mask_value(2, true)
	super._ready()
	# Loại khỏi group "level_goal" ngay trong _ready() (trước khi Level._ready() quét group)
	# để chạm cổng dịch chuyển KHÔNG bị tính là kết thúc màn và KHÔNG bật menu chọn màn!
	remove_from_group("level_goal")
	if invisible_trigger:
		visible = true
		monitorable = monitoring


func _process(delta: float) -> void:
	if _arrival_cooldown > 0.0:
		_arrival_cooldown = maxf(_arrival_cooldown - delta, 0.0)


func set_trigger_enabled(enabled: bool) -> void:
	set_deferred("monitoring", enabled)
	set_deferred("monitorable", enabled)
	if enabled:
		visible = true


func activate() -> void:
	visible = true
	_done = false
	_fade_started = false
	set_trigger_enabled(true)


## Vị trí & hướng mặt của Foxy khi dịch chuyển tới cổng này qua RegionTravel.
## Lưu ý: RegionTravel gọi `pl.face_direction(at.basis.z, true)`, và `Basis.looking_at(v).z == -v`.
func arrive_transform() -> Transform3D:
	if name == "ReturnPortal" or target_scene_path.ends_with("desert_region_v3.tscn") or target_scene_path.ends_with("/desert.tscn"):
		# Đích là phòng Boss: đứng tại SpawnPoint (-14.5, 0.25, 0.0), mặt hướng Đông (+X) về phía Ngôi Mộ
		return Transform3D(Basis.looking_at(Vector3.LEFT), Vector3(-14.5, 0.25, 0.0))
	# Đích là cửa Kim Tự Tháp ngoài Sa Mạc: đứng ngay tiền sảnh trước cửa (110.0, 7.25, -4.0), mặt hướng Tây (-X)
	return Transform3D(Basis.looking_at(Vector3.RIGHT), Vector3(110.0, 7.25, -4.0))


func on_arrived() -> void:
	_done = false
	_fade_started = false
	_arrival_cooldown = 0.65
	var cs := get_tree().current_scene if is_inside_tree() else null
	if cs != null:
		var at := arrive_transform()
		if "respawn_position" in cs:
			cs.set("respawn_position", at.origin)
		# Nếu từ phòng Boss bước ra Sa Mạc (kể cả khi F6 chạy thẳng từ phòng Boss), đảm bảo Cửa Đá Đôi Kim Tự Tháp phía sau đang mở
		var sealed_door := cs.get_node_or_null("Gameplay/Quizzes/PyramidSealedDoor")
		if sealed_door != null and not bool(sealed_door.get("is_open")):
			if sealed_door.has_method("set_lock_lit"):
				sealed_door.call("set_lock_lit", 1, true, false)
				sealed_door.call("set_lock_lit", 2, true, false)
			if sealed_door.has_method("open"):
				sealed_door.call("open", true)
		var ctrl := cs.get_node_or_null("Gameplay/Quizzes/PyramidGateController")
		if ctrl != null:
			ctrl.set("quiz1_solved", true)
			ctrl.set("quiz2_solved", true)
			ctrl.set("gate_unlocked", true)
			ctrl.set("is_on", true)
	for p in get_tree().get_nodes_in_group("player"):
		if "cinematic_lock" in p:
			p.set("cinematic_lock", false)


func _on_body_entered(body: Node3D) -> void:
	if not monitoring or _done or _fade_started or _arrival_cooldown > 0.0:
		return
	if not body.is_in_group("player"):
		return
	_done = true
	_fade_started = true
	Sfx.play(&"day_night_switch", -0.5, 0.04, 0.95)
	reached.emit()

	get_tree().call_group("hud", "flash_message", transition_message, 2.0)

	if not auto_change_scene or target_scene_path.is_empty():
		return

	var cs := get_tree().current_scene
	if cs != null and (cs == self or cs.is_ancestor_of(self)):
		var dest_portal := target_portal
		if dest_portal.is_empty():
			dest_portal = "ReturnPortal" if target_scene_path.ends_with("pyramid_boss_room.tscn") else "NextMapPortalGoal"
		_done = false
		_fade_started = false
		if "cinematic_lock" in body:
			body.set("cinematic_lock", false)
		RegionTravel.go(self, target_scene_path, dest_portal, one_way)
		return

	_play_fade_and_switch()


func _play_fade_and_switch() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	get_tree().root.add_child(layer)

	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.color = Color(0.02, 0.015, 0.01, 0.0)
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(rect)

	var lbl := Label.new()
	lbl.text = transition_message
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.modulate.a = 0.0
	lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lbl.grow_vertical = Control.GROW_DIRECTION_BOTH
	layer.add_child(lbl)

	var dur := maxf(fade_duration, 0.05)
	var tw := create_tween().set_parallel()
	tw.tween_property(rect, "color:a", 1.0, dur)
	tw.tween_property(lbl, "modulate:a", 1.0, dur * 0.8)
	await tw.finished

	if not is_inside_tree():
		if is_instance_valid(layer):
			layer.queue_free()
		return

	var tree := get_tree()
	var err := tree.change_scene_to_file(target_scene_path)
	if is_instance_valid(layer):
		layer.queue_free()
	if err != OK:
		push_error("Không chuyển được sang scene %s: %s" % [target_scene_path, error_string(err)])
