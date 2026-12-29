class_name DebugWarp
extends CanvasLayer

## CHỈ CÓ KHI CHẠY TỪ GODOT EDITOR (Level tạo khi `OS.has_feature("editor")`; game đã xuất không bao giờ có).
## F1: mở / đóng bảng dịch chuyển – bấm tên khu là Foxy tới thẳng checkpoint của khu đó (mọi map; map có node `DebugStart`
## thì theo danh sách tên khu ở đó). Kèm vài công tắc thử nghiệm: bất tử, đầy đom đóm, hồi máu.

var _panel: PanelContainer
var _list: VBoxContainer
var _god: CheckBox
var _was_mouse := Input.MOUSE_MODE_VISIBLE
var _paused_by_me := false


static func wanted(tree: SceneTree) -> bool:
	return OS.has_feature("editor") and (tree.get_script() == null or tree.has_meta(&"debug_warp"))


func _init() -> void:
	name = "DebugWarp"
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_panel = PanelContainer.new()
	_panel.position = Vector2(16, 90)
	_panel.visible = false
	add_child(_panel)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(300, 430)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_list)


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_F1:
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	if _panel.visible:
		_close()
		return
	_fill()
	_panel.visible = true
	_was_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_paused_by_me = not get_tree().paused
	if _paused_by_me:
		get_tree().paused = true


func _close() -> void:
	_panel.visible = false
	Input.mouse_mode = _was_mouse
	if _paused_by_me:
		get_tree().paused = false
	_paused_by_me = false


func _fill() -> void:
	var god := _god != null and is_instance_valid(_god) and _god.button_pressed
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var t := Label.new()
	t.text = "DỊCH CHUYỂN (F1 – chỉ có trong editor)"
	_list.add_child(t)
	for q: Array in targets(get_parent()):
		_button(str(q[0]), func() -> void:
			_close()
			go(get_parent(), q))
	_list.add_child(HSeparator.new())
	_god = CheckBox.new()
	_god.text = "Foxy bất tử"
	_god.button_pressed = god
	_god.focus_mode = Control.FOCUS_NONE
	_god.toggled.connect(func(on: bool) -> void:
		var h := _health()
		if h:
			h.set("immune", on))
	_list.add_child(_god)
	_button("Hồi đầy máu", func() -> void:
		var h := _health()
		if h:
			h.call("heal_full"))
	if get_tree().get_first_node_in_group("firefly_swarm"):
		_button("Đầy đom đóm", func() -> void: get_tree().get_first_node_in_group("firefly_swarm").call("obtain"))


func _button(text: String, f: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(f)
	_list.add_child(b)


func _health() -> Node:
	var p := get_tree().get_first_node_in_group("player")
	return p.get_node_or_null("Health") if p else null


## Danh sách nơi tới: của node DebugStart nếu map có, không thì mọi checkpoint của map
static func targets(lv: Node) -> Array:
	for c in lv.get_children():
		if c is DebugStart and not (c as DebugStart).points.is_empty():
			return (c as DebugStart).points
	var out := []
	for cp in lv.get_tree().get_nodes_in_group("checkpoint"):
		if lv.is_ancestor_of(cp):
			out.append([str(cp.name), str(cp.name)])
	return out


## Tới một mục của `DebugStart.points`: dịch chuyển, rồi gọi hàm kèm theo nếu mục đó có
static func go(lv: Node, point: Array) -> bool:
	if not warp_to(lv, point[1]):
		return false
	if point.size() >= 4:
		var n := lv.get_node_or_null(NodePath(str(point[2])))
		if n == null or not n.has_method(str(point[3])):
			push_warning("DebugWarp: '%s' không có hàm %s" % [point[2], point[3]])
			return false
		n.call(str(point[3]))
	return true


## Đưa Foxy tới checkpoint (tên) hoặc toạ độ. Trận đang đánh dở được trả về như lúc chưa vào.
static func warp_to(lv: Node, where: Variant, with_swarm := true) -> bool:
	var p := lv.get("player") as Node3D
	if p == null:
		return false
	var to := Vector3.ZERO
	if where is Vector3:
		to = where
	else:
		var cp := lv.find_child(str(where), true, false) as Node3D
		if cp == null:
			push_warning("DebugWarp: không có checkpoint '%s' trong map" % where)
			return false
		to = cp.call("get_respawn_position") if cp.has_method("get_respawn_position") else cp.global_position + Vector3.UP * 0.5
	var tree := lv.get_tree()
	tree.call_group("arena", "on_player_respawned")
	p.set("velocity", Vector3.ZERO)
	p.global_position = to
	p.reset_physics_interpolation()
	if "_air_top_y" in p:
		p.set("_air_top_y", to.y)
	lv.set("respawn_position", to)
	var sw := tree.get_first_node_in_group("firefly_swarm")
	if sw and with_swarm:
		sw.call("obtain")
	return true
