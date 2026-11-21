class_name PyramidBossPortal
extends LevelGoal

## Cổng dịch chuyển khi bước vào cửa hầm Đại Kim Tự Tháp hoặc cổng rời Lăng Mộ Pharaoh.
## Kế thừa LevelGoal để tương thích với group `level_goal` và phương thức `activate()`.

@export_file("*.tscn") var target_scene_path: String = "res://levels/desert/pyramid_boss_room.tscn"
@export var transition_message: String = "Bước vào Lăng Mộ Pharaoh..."
@export var fade_duration: float = 0.55
@export var auto_change_scene: bool = true
@export var invisible_trigger: bool = true

var _fade_started := false


func _ready() -> void:
	# Quét cả layer 1 (mặc định của Foxy3D) lẫn layer 2 ("player")
	set_collision_mask_value(1, true)
	set_collision_mask_value(2, true)
	super._ready()
	if invisible_trigger:
		visible = true
		monitorable = monitoring


func set_trigger_enabled(enabled: bool) -> void:
	set_deferred("monitoring", enabled)
	set_deferred("monitorable", enabled)
	if enabled:
		visible = true


func activate() -> void:
	visible = true
	set_trigger_enabled(true)


func _on_body_entered(body: Node3D) -> void:
	if not monitoring or _done or _fade_started:
		return
	if not body.is_in_group("player"):
		return
	_done = true
	_fade_started = true
	reached.emit()

	if "cinematic_lock" in body:
		body.set("cinematic_lock", true)
	get_tree().call_group("hud", "flash_message", transition_message, 2.0)

	if not auto_change_scene or target_scene_path.is_empty():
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
