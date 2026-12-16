class_name TouchControls
extends Control

## Lớp điều khiển cảm ứng cho bản điện thoại (ui/touch/touch_controls.tscn): joystick ảo bên trái (`%Stick`) + các
## nút tròn `TouchButton` (cụm chiến đấu góc phải dưới, 4 vũ khí cột phải, túi đồ / cài đặt góc phải trên).
## Bố cục nằm trong scene (canvas tham chiếu 1152 × 648; các cụm neo theo góc màn hình).
##
## Chỉ đọc chạm và phát tín hiệu trung tính – không biết nút nào làm gì trong game. TouchHost (ui/touch/touch_host.gd)
## nối tín hiệu sang action / Foxy3D. Nhiều ngón cùng lúc: mỗi `index` chạm gắn với một nút hoặc joystick tới khi
## nhấc ngón. Chạm trúng nút / vùng joystick thì nuốt sự kiện (không lọt xuống game / HUD).
## Ẩn đi (visible = false) hoặc app mất focus → nhả hết (phát lại `button_changed(id, false)` / stick về 0).

signal stick_changed(v: Vector2)
signal button_changed(id: StringName, down: bool)
## Kéo ngón đang giữ nút Đánh thường (ngắm Súng). `dir`: hướng trên màn hình tính từ chỗ đặt ngón (dài 1), ZERO = chưa kéo
## ra khỏi vùng chết; `relative`: quãng ngón vừa dời (màn ngắm bằng tâm màn hình dùng để xoay camera)
signal attack_dragged(dir: Vector2, relative: Vector2)
## Vuốt bắt đầu ở chỗ trống nửa phải màn hình (không trúng nút) – xoay camera (trận Rồng); sự kiện không bị nuốt
signal look_dragged(relative: Vector2)

## Vùng nhận joystick: phần trái màn hình theo tỉ lệ bề ngang, từ tỉ lệ chiều cao này trở xuống
@export_range(0.2, 0.6) var stick_zone_width: float = 0.42
@export_range(0.0, 0.8) var stick_zone_top: float = 0.28
## Núm chạm mép khi ngón cái cách tâm đế = bán kính đế × hệ số này
@export_range(0.4, 1.5) var stick_reach: float = 0.85
## Đặt ngón cái trong vòng bán kính đế × hệ số này thì đế giữ nguyên chỗ; đặt xa hơn thì đế hiện tại chỗ ngón cái.
## Đã đặt rồi thì đế đứng yên tới khi nhấc ngón – kéo xa tới đâu cũng chỉ núm chạm mép.
@export_range(0.0, 2.0) var stick_home_reach: float = 1.15
## Kéo nút Đánh thường xa hơn bán kính nút × hệ số này mới tính là ngắm; kéo về gần hơn 60% quãng đó thì thôi ngắm
@export_range(0.1, 1.0) var aim_dead_zone: float = 0.3
## Thử trên máy tính: chuột trái = ngón chạm số 0
@export var mouse_as_touch: bool = false
## Chế độ chỉnh bố cục: không đọc chạm gameplay, hiện cả nút Ngày / Đêm
@export var edit_mode: bool = false

## Bước hướng dẫn đang mở: chỉ nhận nút có id này (cần xoay luôn nhận). "" = bình thường, "-" = chưa nhận nút nào
var only: StringName = &"":
	set(v):
		if only != v:
			only = v
			if v != &"":
				_release_buttons()

@onready var stick: TouchStick = %Stick

var _buttons: Array[TouchButton] = []
var _touch := {}                # index chạm -> TouchButton hoặc stick
var _stick_index := -1
var _aim_index := -1            # ngón đang giữ nút Đánh thường
var _aim_origin := Vector2.ZERO
var _aim_dir := Vector2.ZERO
var _look_index := -1
var _mouse_down := false
var _defaults := {}             # id -> {"offsets": Vector4, "size": Vector2}
var _layout := {}               # id String -> {"x": float, "y": float, "scale": float}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in find_children("*", "TouchButton", true, false):
		_buttons.append(n as TouchButton)
	_capture_defaults()
	if edit_mode:
		var dn := button(&"time_switch")
		if dn != null:
			dn.visible = true


## Nút theo id (null nếu không có)
func button(id: StringName) -> TouchButton:
	for b in _buttons:
		if b.id == id:
			return b
	return null


func buttons() -> Array[TouchButton]:
	return _buttons


## Số ngón đang giữ nút / joystick
func active_touches() -> int:
	return _touch.size()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		release_all()
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		release_all()
	elif what == NOTIFICATION_RESIZED and not _layout.is_empty():
		_reapply_layout.call_deferred()


func release_all() -> void:
	for idx in _touch.keys():
		_release(idx)
	_mouse_down = false
	_look_index = -1


## Nhả các nút đang giữ, giữ nguyên cần xoay
func _release_buttons() -> void:
	for idx in _touch.keys():
		if _touch[idx] is TouchButton:
			_release(idx)


func _input(event: InputEvent) -> void:
	if edit_mode or not is_visible_in_tree():
		return
	if mouse_as_touch and (event is InputEventMouseButton or event is InputEventMouseMotion):
		event = _mouse_to_touch(event)
		if event == null:
			return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _press(t.index, t.position):
				get_viewport().set_input_as_handled()
		elif t.index == _look_index:
			_look_index = -1
		elif _touch.has(t.index):
			_release(t.index)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _look_index:
			look_dragged.emit(d.relative)
		elif d.index == _stick_index:
			_move_stick(_to_local(d.position))
			get_viewport().set_input_as_handled()
		elif d.index == _aim_index:
			_move_aim(_to_local(d.position), d.relative)
			get_viewport().set_input_as_handled()
		elif _touch.has(d.index):
			get_viewport().set_input_as_handled()


func _mouse_to_touch(event: InputEvent) -> InputEvent:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		var t := InputEventScreenTouch.new()
		t.index = 0
		t.pressed = mb.pressed
		t.position = mb.position
		_mouse_down = mb.pressed
		return t
	var mm := event as InputEventMouseMotion
	if mm != null and _mouse_down:
		var d := InputEventScreenDrag.new()
		d.index = 0
		d.position = mm.position
		d.relative = mm.relative
		return d
	return null


func _to_local(p: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * p


func _press(index: int, pos: Vector2) -> bool:
	if _touch.has(index):   # trình duyệt nuốt mất tín hiệu nhấc ngón → nhả nút cũ, không thì ngón này chết luôn
		_release(index)
	var b := _button_at(pos)
	if b != null and only != &"" and b.id != only:
		return true
	if b != null:
		_touch[index] = b
		b.set_down(true)
		if b.id == &"attack":
			_aim_index = index
			_aim_origin = _to_local(pos)
			_aim_dir = Vector2.ZERO
		button_changed.emit(b.id, true)
		return true
	var p := _to_local(pos)
	var on_stick := stick != null and p.distance_to(stick.base_center()) <= stick.radius() * stick_home_reach
	var in_zone := p.x <= size.x * stick_zone_width and p.y >= size.y * stick_zone_top
	if stick != null and _stick_index < 0 and (on_stick or in_zone):
		_stick_index = index
		_touch[index] = stick
		var r := stick.radius()
		if p.distance_to(stick.base_center()) > r * stick_home_reach:
			var m := r * 0.15
			stick.set_base_center(Vector2(clampf(p.x, r + m, size.x - r - m), clampf(p.y, r + m, size.y - r - m)))
		stick.set_active(true)
		_move_stick(p)
		return true
	if _look_index < 0 and p.x > size.x * 0.5:
		_look_index = index
	return false


## Nút gần nhất trúng điểm chạm (tọa độ viewport); bỏ qua nút đang ẩn
func _button_at(pos: Vector2) -> TouchButton:
	var best: TouchButton = null
	var best_d := INF
	for b in _buttons:
		if not b.is_visible_in_tree():
			continue
		var lp := b.get_global_transform_with_canvas().affine_inverse() * pos
		if b.hit(lp):
			var dd := lp.distance_to(b.center())
			if dd < best_d:
				best_d = dd
				best = b
	return best


func _move_stick(p: Vector2) -> void:
	var r := stick.radius()
	var c := stick.base_center()
	var v := ((p - c) / maxf(1.0, r * stick_reach)).limit_length(1.0)
	stick.set_knob(v)
	stick_changed.emit(v)


func _move_aim(p: Vector2, relative: Vector2) -> void:
	var b := button(&"attack")
	var off := p - _aim_origin
	var dead := b.radius() * aim_dead_zone * (0.6 if _aim_dir != Vector2.ZERO else 1.0)
	_aim_dir = off.normalized() if off.length() > dead else Vector2.ZERO
	attack_dragged.emit(_aim_dir, relative)


func _release(index: int) -> void:
	if index == _aim_index:
		_aim_index = -1
	var o: Variant = _touch.get(index)
	_touch.erase(index)
	if index == _stick_index:
		_stick_index = -1
		stick.reset_base()
		stick_changed.emit(Vector2.ZERO)
	elif o is TouchButton:
		(o as TouchButton).set_down(false)
		button_changed.emit((o as TouchButton).id, false)


# --- Tùy chỉnh bố cục (vị trí & kích cỡ) -------------------------------------

func control_by_id(id: StringName) -> Control:
	if id == &"stick":
		return stick
	return button(id)


func editable_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	if stick != null:
		out.append(&"stick")
	for b in _buttons:
		if b != null and b.id != &"":
			out.append(b.id)
	return out


func set_edit_mode(on: bool) -> void:
	edit_mode = on
	if on:
		release_all()
		var dn := button(&"time_switch")
		if dn != null:
			dn.visible = true


func apply_layout(layout: Dictionary) -> void:
	_layout = layout.duplicate(true)
	_reapply_layout()


func set_control_center_and_scale(id: StringName, center_local: Vector2, scale_val: float) -> Dictionary:
	var entry := _place_control(id, center_local, scale_val)
	if not entry.is_empty():
		_layout[String(id)] = entry
	return entry


func control_rect_local(id: StringName) -> Rect2:
	var ctrl := control_by_id(id)
	if ctrl == null:
		return Rect2()
	return Rect2(_parent_origin(ctrl) + ctrl.position, ctrl.size)


func control_center_local(id: StringName) -> Vector2:
	return control_rect_local(id).get_center()


func control_scale(id: StringName) -> float:
	var ctrl := control_by_id(id)
	var def: Variant = _defaults.get(id)
	if ctrl == null or not (def is Dictionary):
		return 1.0
	var base_sz := (def as Dictionary).get("size", Vector2.ZERO) as Vector2
	if base_sz.x <= 1.0:
		return 1.0
	return clampf(ctrl.size.x / base_sz.x, 0.6, 1.5)


func hit_editable(local_pos: Vector2) -> StringName:
	var best_id: StringName = &""
	var best_d := INF
	for b in _buttons:
		if b == null or not b.visible:
			continue
		var r := control_rect_local(b.id)
		var c := r.get_center()
		var rad := maxf(minf(r.size.x, r.size.y) * 0.5 * 1.15, 24.0)
		var d := local_pos.distance_to(c)
		if d <= rad and d < best_d:
			best_d = d
			best_id = b.id
	if best_id != &"":
		return best_id
	if stick != null and stick.visible:
		var sr := control_rect_local(&"stick")
		var rad := maxf(minf(sr.size.x, sr.size.y) * 0.5 * 1.08, 30.0)
		if local_pos.distance_to(sr.get_center()) <= rad:
			return &"stick"
	return &""


func _capture_defaults() -> void:
	_defaults.clear()
	for id: StringName in editable_ids():
		var ctrl := control_by_id(id)
		if ctrl == null:
			continue
		_defaults[id] = {
			"offsets": Vector4(ctrl.offset_left, ctrl.offset_top, ctrl.offset_right, ctrl.offset_bottom),
			"size": Vector2(ctrl.offset_right - ctrl.offset_left, ctrl.offset_bottom - ctrl.offset_top),
		}


func _reapply_layout() -> void:
	for id: StringName in _defaults.keys():
		var ctrl := control_by_id(id)
		if ctrl == null:
			continue
		var off: Vector4 = (_defaults[id] as Dictionary)["offsets"]
		ctrl.offset_left = off.x
		ctrl.offset_top = off.y
		ctrl.offset_right = off.z
		ctrl.offset_bottom = off.w
		if ctrl is TouchStick:
			(ctrl as TouchStick).set_home_from_current()
		elif ctrl is TouchButton:
			ctrl.queue_redraw()
	if _layout.is_empty() or size.x <= 1.0 or size.y <= 1.0:
		return
	for id: StringName in editable_ids():
		var key := String(id)
		if not _layout.has(key) or not (_layout[key] is Dictionary):
			continue
		var entry := _layout[key] as Dictionary
		var sc := clampf(float(entry.get("scale", 1.0)), 0.6, 1.5)
		var center := Vector2(
			clampf(float(entry.get("x", 0.5)), 0.0, 1.0) * size.x,
			clampf(float(entry.get("y", 0.5)), 0.0, 1.0) * size.y
		)
		_place_control(id, center, sc)


func _place_control(id: StringName, center_local: Vector2, scale_val: float) -> Dictionary:
	var ctrl := control_by_id(id)
	var def: Variant = _defaults.get(id)
	if ctrl == null or not (def is Dictionary):
		return {}
	var sc := clampf(scale_val, 0.6, 1.5)
	var base_sz := (def as Dictionary)["size"] as Vector2
	var sz := base_sz * sc
	var half := sz * 0.5
	var max_pos := Vector2(maxf(half.x, size.x - half.x), maxf(half.y, size.y - half.y))
	var clamped := Vector2(clampf(center_local.x, half.x, max_pos.x), clampf(center_local.y, half.y, max_pos.y))
	ctrl.size = sz
	ctrl.position = (clamped - half) - _parent_origin(ctrl)
	if ctrl is TouchStick:
		(ctrl as TouchStick).set_home_from_current()
	elif ctrl is TouchButton:
		ctrl.queue_redraw()
	return {
		"x": clamped.x / maxf(size.x, 1.0),
		"y": clamped.y / maxf(size.y, 1.0),
		"scale": sc,
	}


func _parent_origin(ctrl: Control) -> Vector2:
	var p := ctrl.get_parent() as Control
	if p != null and p != self:
		return p.position
	return Vector2.ZERO
