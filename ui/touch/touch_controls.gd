@tool
class_name TouchControls
extends Control

## Lớp giao diện điều khiển cảm ứng (ui/touch/touch_controls.tscn): joystick ảo (`%Stick`) + các nút
## tròn `TouchButton` (cụm chiến đấu góc phải dưới, 4 vũ khí cột phải, túi đồ / cài đặt góc phải trên).
## Bố cục nằm trong scene (canvas tham chiếu 1152 × 648; các cụm neo theo góc màn hình).
##
## THỤ ĐỘNG (ADR 0004 / ADR 0006 / ADR 0008): không đọc chạm, không phát signal nghiệp vụ, không chứa
## nhánh id gameplay; chỉ giữ hình học, truy vấn vị trí nút (`button_at`, `to_controls_local`), tùy chỉnh
## bố cục và chuyển tiếp export xem trước xuống các node con. Mọi luồng nhập liệu do `TouchHost` sở hữu.

## Vùng nhận joystick: phần trái màn hình theo tỉ lệ bề ngang, từ tỉ lệ chiều cao này trở xuống.
@export_range(0.2, 0.6) var stick_zone_width: float = 0.42
@export_range(0.0, 0.8) var stick_zone_top: float = 0.28
## Núm chạm mép khi ngón cái cách tâm đế = bán kính đế × hệ số này.
@export_range(0.4, 1.5) var stick_reach: float = 0.85
## Đặt ngón cái trong vòng bán kính đế × hệ số này thì đế giữ nguyên chỗ; đặt xa hơn thì đế hiện tại chỗ ngón cái.
@export_range(0.0, 2.0) var stick_home_reach: float = 1.15
## Chế độ chỉnh bố cục: hiện đủ mọi nút để kéo thả trong màn tùy chỉnh.
@export var edit_mode: bool = false:
	set(v):
		edit_mode = v
		if is_node_ready() and v:
			for b in _buttons:
				if b != null:
					b.visible = true
## Đường dẫn nút đổi pha ngày/đêm do scene gán (tránh hardcode id hoặc tên class gameplay).
@export var phase_button_path: NodePath:
	set(v):
		phase_button_path = v
		if is_node_ready():
			_phase_btn = get_node_or_null(phase_button_path) as TouchButton
			_apply_phase()

@export_group("Stick")
@export var stick_rim: Color = Color(0.93, 0.74, 0.36, 1.0):
	set(v):
		stick_rim = v
		_apply_stick()
@export var stick_fill: Color = Color(0.08, 0.065, 0.08, 0.64):
	set(v):
		stick_fill = v
		_apply_stick()
@export var stick_knob_color: Color = Color(0.54, 0.38, 0.15, 0.96):
	set(v):
		stick_knob_color = v
		_apply_stick()
@export_range(0.2, 0.7) var stick_knob_ratio: float = 0.4:
	set(v):
		stick_knob_ratio = v
		_apply_stick()
@export var stick_preview_active: bool = false:
	set(v):
		stick_preview_active = v
		_apply_stick()
@export var stick_preview_knob: Vector2 = Vector2.ZERO:
	set(v):
		stick_preview_knob = v.limit_length(1.0)
		_apply_stick()

@export_group("Primary Button")
@export var primary_icon: Texture2D = null:
	set(v):
		primary_icon = v
		_apply_primary()
@export var primary_accent: Color = Color(0.96, 0.82, 0.5, 1.0):
	set(v):
		primary_accent = v
		_apply_primary()
@export var primary_core: Color = Color(0.95, 0.66, 0.23, 1.0):
	set(v):
		primary_core = v
		_apply_primary()
@export var primary_locked: bool = false:
	set(v):
		primary_locked = v
		_apply_primary()

@export_group("Skill Button")
@export var skill_icon: Texture2D = null:
	set(v):
		skill_icon = v
		_apply_skill()
@export var skill_accent: Color = Color(0.95, 0.66, 0.23, 1.0):
	set(v):
		skill_accent = v
		_apply_skill()
@export var skill_core: Color = Color(0.95, 0.66, 0.23, 1.0):
	set(v):
		skill_core = v
		_apply_skill()
@export var skill_locked: bool = false:
	set(v):
		skill_locked = v
		_apply_skill()
@export var skill_dimmed: bool = false:
	set(v):
		skill_dimmed = v
		_apply_skill()
@export var skill_glow: bool = false:
	set(v):
		skill_glow = v
		_apply_skill()

@export_group("Ultimate Button")
@export var ultimate_icon: Texture2D = null:
	set(v):
		ultimate_icon = v
		_apply_ultimate()
@export var ultimate_accent: Color = Color(1.0, 0.84, 0.42, 1.0):
	set(v):
		ultimate_accent = v
		_apply_ultimate()
@export var ultimate_core: Color = Color(0.95, 0.66, 0.23, 1.0):
	set(v):
		ultimate_core = v
		_apply_ultimate()
@export var ultimate_locked: bool = false:
	set(v):
		ultimate_locked = v
		_apply_ultimate()
@export var ultimate_dimmed: bool = false:
	set(v):
		ultimate_dimmed = v
		_apply_ultimate()
@export var ultimate_glow: bool = false:
	set(v):
		ultimate_glow = v
		_apply_ultimate()
@export_range(-1.0, 1.0, 0.01) var ultimate_progress: float = -1.0:
	set(v):
		ultimate_progress = v
		_apply_ultimate()

@export_group("Day and Night")
@export var phase_visible: bool = true:
	set(v):
		phase_visible = v
		_apply_phase()
@export var phase_icon: Texture2D = null:
	set(v):
		phase_icon = v
		_apply_phase()
@export var phase_label: String = "Ngày đêm":
	set(v):
		phase_label = v
		_apply_phase()
@export var phase_accent: Color = Color(0.86, 0.69, 0.36, 1.0):
	set(v):
		phase_accent = v
		_apply_phase()
@export var phase_core: Color = Color(0.28, 0.22, 0.26, 1.0):
	set(v):
		phase_core = v
		_apply_phase()
@export var phase_fill: Color = Color(0.08, 0.065, 0.08, 0.76):
	set(v):
		phase_fill = v
		_apply_phase()

@export_group("Weapons")
@export var active_weapon_index: int = 0:
	set(v):
		active_weapon_index = v
		_apply_active_weapon()
@export_group("")

@onready var stick: TouchStick = %Stick
@onready var _primary_btn: TouchButton = $Combat/Attack
@onready var _skill_btn: TouchButton = $Combat/Skill
@onready var _ultimate_btn: TouchButton = $Combat/Ultimate
@onready var _weapons_root: Control = $Weapons

var _phase_btn: TouchButton
var _buttons: Array[TouchButton] = []
var _defaults := {}             # id -> {"offsets": Vector4, "size": Vector2}
var _layout := {}               # id String -> {"x": float, "y": float, "scale": float}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase_btn = get_node_or_null(phase_button_path) as TouchButton
	_buttons.clear()
	for n in find_children("*", "TouchButton", true, false):
		_buttons.append(n as TouchButton)
	_capture_defaults()
	_apply_stick()
	_apply_primary()
	_apply_skill()
	_apply_ultimate()
	_apply_phase()
	_apply_active_weapon()
	if edit_mode:
		for b in _buttons:
			if b != null:
				b.visible = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and not _layout.is_empty():
		_reapply_layout.call_deferred()


## Đổi tọa độ viewport sang tọa độ cục bộ của lớp TouchControls.
func to_controls_local(viewport_pos: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * viewport_pos


## Nút theo id (null nếu không có).
func button(id: StringName) -> TouchButton:
	for b in _buttons:
		if b.id == id:
			return b
	return null


func buttons() -> Array[TouchButton]:
	return _buttons


## Nút gần nhất trúng điểm chạm (tọa độ viewport); bỏ qua nút đang ẩn.
func button_at(viewport_pos: Vector2) -> TouchButton:
	var best: TouchButton = null
	var best_d := INF
	for b in _buttons:
		if not b.is_visible_in_tree():
			continue
		var lp := b.get_global_transform_with_canvas().affine_inverse() * viewport_pos
		if b.hit(lp):
			var dd := lp.distance_to(b.center())
			if dd < best_d:
				best_d = dd
				best = b
	return best


# --- Chuyển tiếp export xem trước (ADR 0008) ---------------------------------

func _apply_stick() -> void:
	if not is_node_ready() or stick == null:
		return
	stick.rim = stick_rim
	stick.fill = stick_fill
	stick.knob_color = stick_knob_color
	stick.knob_ratio = stick_knob_ratio
	stick.preview_active = stick_preview_active
	stick.preview_knob = stick_preview_knob


func _apply_primary() -> void:
	if not is_node_ready() or _primary_btn == null:
		return
	_primary_btn.icon = primary_icon
	_primary_btn.accent = primary_accent
	_primary_btn.core = primary_core
	_primary_btn.locked = primary_locked


func _apply_skill() -> void:
	if not is_node_ready() or _skill_btn == null:
		return
	_skill_btn.icon = skill_icon
	_skill_btn.accent = skill_accent
	_skill_btn.core = skill_core
	_skill_btn.locked = skill_locked
	_skill_btn.dimmed = skill_dimmed
	_skill_btn.glow = skill_glow


func _apply_ultimate() -> void:
	if not is_node_ready() or _ultimate_btn == null:
		return
	_ultimate_btn.icon = ultimate_icon
	_ultimate_btn.accent = ultimate_accent
	_ultimate_btn.core = ultimate_core
	_ultimate_btn.locked = ultimate_locked
	_ultimate_btn.dimmed = ultimate_dimmed
	_ultimate_btn.glow = ultimate_glow
	_ultimate_btn.progress = ultimate_progress


func _apply_phase() -> void:
	if not is_node_ready() or _phase_btn == null:
		return
	_phase_btn.visible = phase_visible
	_phase_btn.icon = phase_icon
	_phase_btn.label_text = phase_label
	_phase_btn.accent = phase_accent
	_phase_btn.core = phase_core
	_phase_btn.fill = phase_fill


func _apply_active_weapon() -> void:
	if not is_node_ready() or _weapons_root == null:
		return
	for i in _weapons_root.get_child_count():
		var btn := _weapons_root.get_child(i) as TouchButton
		if btn != null:
			btn.active = (i == active_weapon_index)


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
