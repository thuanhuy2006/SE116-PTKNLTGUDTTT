extends RefCounted

## Luồng giao diện Endless dùng chung cho Đấu trường và các scene Boss (TICKET-04):
## mở modal trên CanvasLayer riêng của scene, Hồi sinh bằng Vàng, Kết thúc Run → Tổng kết → Chơi lại / Menu.

const WEAPON_SELECT := "res://ui/endless/endless_weapon_select.tscn"
const AUGMENT_SELECT := "res://ui/endless/endless_augment_select.tscn"
const SHOP_OVERLAY := "res://ui/endless/endless_shop_overlay.tscn"
const REVIVE_MODAL := "res://ui/endless/endless_revive_modal.tscn"
const SUMMARY_SCREEN := "res://ui/endless/endless_summary_screen.tscn"
const UI_LAYER_NAME := "EndlessUI"
## Hồi sinh: bất tử 3 s + xung đẩy lùi quái trong 5 m quanh Foxy.
const REVIVE_INVULN := 3.0
const REVIVE_PUSH_RADIUS := 5.0
const REVIVE_PUSH_SPEED := 13.0


static func manager() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("EndlessRunManager") if ml != null else null


## CanvasLayer chứa modal Endless của `host` (tạo khi chưa có). Chạy cả lúc cây dừng.
static func ui_layer(host: Node) -> CanvasLayer:
	var layer := host.get_node_or_null(UI_LAYER_NAME) as CanvasLayer
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = UI_LAYER_NAME
		layer.layer = 60
		layer.process_mode = Node.PROCESS_MODE_ALWAYS
		host.add_child(layer)
	return layer


## Lấy modal `path` trên layer của host (dùng lại nếu đã có, không thì tạo).
static func get_modal(host: Node, path: String) -> Control:
	var layer := ui_layer(host)
	var packed: PackedScene = load(path)
	var probe_name := path.get_file().get_basename().to_pascal_case()
	for c in layer.get_children():
		if c.scene_file_path == path:
			return c as Control
	var m: Control = packed.instantiate()
	m.name = probe_name
	layer.add_child(m)
	return m


static func find_open_modal(host: Node) -> Control:
	var layer := host.get_node_or_null(UI_LAYER_NAME)
	if layer == null:
		return null
	for c in layer.get_children():
		if bool(c.get("is_open")):
			return c as Control
	return null


## Foxy hết máu trong trận Endless: hộp Hồi sinh. `on_revived` gọi sau khi hồi sinh xong.
static func handle_player_death(host: Node, player: Node, on_revived: Callable = Callable()) -> Control:
	var erm := manager()
	if erm == null or not bool(erm.get("is_active")):
		return null
	erm.call("on_player_died")
	var modal := get_modal(host, REVIVE_MODAL)
	for c in modal.get_signal_connection_list(&"revive_chosen"):
		modal.disconnect(&"revive_chosen", c.callable)
	for c in modal.get_signal_connection_list(&"end_chosen"):
		modal.disconnect(&"end_chosen", c.callable)
	modal.connect(&"revive_chosen", func() -> void:
		if bool(erm.call("revive")):
			modal.call("close")
			revive_player(player)
			if on_revived.is_valid():
				on_revived.call()
		else:
			modal.call("refresh"))
	modal.connect(&"end_chosen", func() -> void:
		modal.call("close")
		finish_run(host))
	modal.call("open")
	return modal


## Hồi 50% Máu Tối Đa, bất tử 3 s, đẩy lùi quái quanh Foxy (máu Boss giữ nguyên).
static func revive_player(player: Node) -> void:
	if player == null or not is_instance_valid(player):
		return
	var health = player.get("health_node")
	if health != null:
		var mx := int(health.get("max_hp"))
		var target_hp := clampi(maxi(int(health.get("hp")), ceili(float(mx) * 0.5)), 1, mx)
		health.set("hp", target_hp)
		health.set("_invuln", REVIVE_INVULN)
		if health.has_signal("changed"):
			health.emit_signal("changed", target_hp, mx)
		if "health" in player:
			player.set("health", target_hp)
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO
	if not player.is_inside_tree():
		return
	var center: Vector3 = (player as Node3D).global_position
	for e in player.get_tree().get_nodes_in_group("enemy"):
		if not (e is Node3D) or not is_instance_valid(e):
			continue
		var d: Vector3 = (e as Node3D).global_position - center
		d.y = 0.0
		if d.length() > REVIVE_PUSH_RADIUS:
			continue
		var dir := d.normalized() if d.length_squared() > 0.001 else Vector3.FORWARD
		if player.has_method("apply_enemy_displacement"):
			player.call("apply_enemy_displacement", e, dir * REVIVE_PUSH_SPEED + Vector3.UP * 3.0, 0.6)
	if player.has_method("trigger_screen_shake"):
		player.call("trigger_screen_shake", 0.2, 0.3)
	load("res://entities/endless/endless_vfx_helper.gd").revive_shockwave(player, center, REVIVE_PUSH_RADIUS + 1.0)


## Kết thúc Run: ghi Kỷ lục, xóa bản lưu run, mở Tổng kết.
static func finish_run(host: Node) -> Control:
	var erm := manager()
	if erm == null:
		return null
	erm.call("end_run")
	var last_sum: Variant = erm.get("last_summary")
	if last_sum is Dictionary and bool((last_sum as Dictionary).get("new_record", false)):
		Sfx.play(&"chest_open", -2.0, 0.04, 1.05)
	else:
		Sfx.play(&"jingle_defeat", -1.0, 0.0, 0.9)
	var summary := get_modal(host, SUMMARY_SCREEN)
	if not summary.has_meta("endless_wired"):
		summary.set_meta("endless_wired", true)
		summary.connect(&"replay_chosen", func() -> void: _replay(summary))
		summary.connect(&"menu_chosen", func() -> void: _to_menu(summary))
	summary.call("open")
	return summary


static func _replay(summary: Control) -> void:
	summary.call("close")
	var erm := manager()
	erm.call("start_new_run")
	erm.call("enter_arena")


static func _to_menu(summary: Control) -> void:
	summary.call("close")
	var tree := summary.get_tree()
	tree.paused = false
	var gm := tree.root.get_node_or_null("GameManager")
	if gm != null:
		gm.call("go_to_title")
	else:
		tree.change_scene_to_file("res://ui/title/title_screen.tscn")
