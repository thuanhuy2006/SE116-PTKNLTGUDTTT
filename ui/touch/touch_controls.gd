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
## Thử trên máy tính: chuột trái = ngón chạm số 0
@export var mouse_as_touch: bool = false

@onready var stick: TouchStick = %Stick

var _buttons: Array[TouchButton] = []
var _touch := {}                # index chạm -> TouchButton hoặc stick
var _stick_index := -1
var _look_index := -1
var _mouse_down := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for n in find_children("*", "TouchButton", true, false):
		_buttons.append(n as TouchButton)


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


func release_all() -> void:
	for idx in _touch.keys():
		_release(idx)
	_mouse_down = false
	_look_index = -1


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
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
	if b != null:
		_touch[index] = b
		b.set_down(true)
		button_changed.emit(b.id, true)
		return true
	var p := _to_local(pos)
	if stick != null and _stick_index < 0 and p.x <= size.x * stick_zone_width and p.y >= size.y * stick_zone_top:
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


func _release(index: int) -> void:
	var o: Variant = _touch.get(index)
	_touch.erase(index)
	if index == _stick_index:
		_stick_index = -1
		stick.reset_base()
		stick_changed.emit(Vector2.ZERO)
	elif o is TouchButton:
		(o as TouchButton).set_down(false)
		button_changed.emit((o as TouchButton).id, false)
