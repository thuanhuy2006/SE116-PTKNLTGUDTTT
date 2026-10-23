class_name InversionLantern
extends Node3D

## Đèn đảo nghịch (đặt làm con của Player). Bấm "lantern" (F) để thắp / tắt.
## Khi thắp: trong bán kính `radius` quanh Foxy, giờ bị ĐẢO so với giờ toàn màn
## (đêm → vùng quanh Foxy thành ngày, ngày → thành đêm). Đèn tốn dầu, tắt thì tự nạp lại.
##
## Cách hoạt động: DayNight.is_night_at(pos) hỏi mọi node trong group "time_lantern" qua inverts(pos).
## Đèn định kỳ gọi refresh_local_time() cho các DayNightObject ở gần (group "day_night_object")
## để chúng tự cập nhật. Vật thể được xét theo GỐC node → vật dài nên chia thành nhiều mảnh ~2 m.

signal lit_changed(lit: bool)

## Bán kính vùng đảo (m, tính theo mặt phẳng XZ)
@export var radius := 3.5
## Chênh cao tối đa (m) vẫn tính là trong vùng
@export var max_height_diff := 6.0
## Thời gian thắp tối đa khi đầy dầu (giây)
@export var max_fuel := 8.0
## Tốc độ nạp lại dầu khi tắt (giây dầu / giây)
@export var recharge_rate := 1.5
## Phải nạp lại ít nhất bấy nhiêu dầu mới thắp được (sau khi cạn)
@export var min_fuel_to_light := 1.0
## Thời gian vùng nở ra / thu lại (giây)
@export var grow_time := 0.18
## Chu kỳ cập nhật vật thể xung quanh khi đang thắp (giây)
@export var refresh_interval := 0.05
## Hiện thanh dầu ở cuối màn hình
@export var show_hud := true

var lit := false
var fuel := 0.0
var current_radius := 0.0

var _refresh_left := 0.0
var _radius_tween: Tween
var _zone: Node3D           # vùng (không xoay theo player)
var _ring: MeshInstance3D
var _dome: MeshInstance3D
var _light: OmniLight3D
var _prop: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _dome_mat: StandardMaterial3D
var _prop_mat: StandardMaterial3D
var _bar: ProgressBar
var _bar_label: Label
var _t := 0.0

const DAY_COLOR := Color(1.0, 0.82, 0.4)
const NIGHT_COLOR := Color(0.35, 0.4, 0.95)


func _ready() -> void:
	fuel = max_fuel
	add_to_group("time_lantern")
	_build_visuals()
	if show_hud:
		_build_hud()
	DayNight.time_changed.connect(func(_n): _update_colors())
	_set_radius(0.0)
	_update_colors()


func _unhandled_input(event: InputEvent) -> void:
	if InputMap.has_action("lantern") and event.is_action_pressed("lantern"):
		toggle()


func toggle() -> void:
	set_lit(not lit)


func set_lit(on: bool) -> void:
	if on == lit:
		return
	if on and fuel < min_fuel_to_light:
		_flash_empty()
		return
	lit = on
	_update_colors()
	if _radius_tween:
		_radius_tween.kill()
	_radius_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_radius_tween.tween_method(_set_radius, current_radius, radius if on else 0.0, grow_time)
	if not on:
		_radius_tween.tween_callback(_refresh_all)
	_refresh_all()
	lit_changed.emit(lit)


## Vị trí `pos` có nằm trong vùng đảo không (DayNight.is_night_at gọi hàm này)
func inverts(pos: Vector3) -> bool:
	if current_radius <= 0.01 or not is_inside_tree():
		return false
	var c := global_position
	if absf(pos.y - c.y) > max_height_diff:
		return false
	return Vector2(pos.x - c.x, pos.z - c.z).length() < current_radius


func _process(delta: float) -> void:
	_t += delta
	if lit:
		fuel = maxf(fuel - delta, 0.0)
		if fuel <= 0.0:
			set_lit(false)
	else:
		fuel = minf(fuel + delta * recharge_rate, max_fuel)
	# Vùng nằm phẳng dưới chân, không xoay theo player
	_zone.global_transform = Transform3D(Basis.IDENTITY, global_position)
	_prop.position.y = 1.15 + sin(_t * 3.0) * 0.06
	if _bar:
		_bar.value = fuel / max_fuel * 100.0
		_bar.modulate = Color(1, 1, 1, 1.0 if lit or fuel < max_fuel else 0.45)
	if current_radius > 0.01 or lit:
		_refresh_left -= delta
		if _refresh_left <= 0.0:
			_refresh_left = refresh_interval
			_refresh_near()


func _refresh_near() -> void:
	var c := global_position
	var r := radius + 4.0
	for o in get_tree().get_nodes_in_group("day_night_object"):
		var n := o as Node3D
		if n == null or not n.has_method("refresh_local_time"):
			continue
		var p := n.global_position
		if Vector2(p.x - c.x, p.z - c.z).length() < r:
			n.refresh_local_time()


func _refresh_all() -> void:
	for o in get_tree().get_nodes_in_group("day_night_object"):
		if o.has_method("refresh_local_time"):
			o.refresh_local_time()


func _set_radius(r: float) -> void:
	current_radius = r
	var s := maxf(r, 0.001)
	_ring.scale = Vector3(s, 1, s)
	_dome.scale = Vector3(s, s * 0.55, s)
	_ring.visible = r > 0.02
	_dome.visible = r > 0.02
	_light.visible = r > 0.02 and DayNight.is_night
	_light.omni_range = r * 1.8
	_light.light_energy = 2.2 * clampf(r / maxf(radius, 0.01), 0.0, 1.0)


## Màu đổi theo kiểu vùng: đêm toàn màn → vùng NGÀY (vàng ấm), ngày → vùng ĐÊM (xanh tím)
func _update_colors() -> void:
	var makes_day := DayNight.is_night
	var col := DAY_COLOR if makes_day else NIGHT_COLOR
	_ring_mat.albedo_color = Color(col, 0.9)
	_ring_mat.emission = col
	if makes_day:
		_dome_mat.albedo_color = Color(1.0, 0.9, 0.55, 0.10)
	else:
		_dome_mat.albedo_color = Color(0.05, 0.07, 0.25, 0.3)
	_light.visible = current_radius > 0.02 and makes_day
	_prop_mat.emission = col if lit else col.darkened(0.6)
	_prop_mat.emission_energy_multiplier = 2.5 if lit else 0.4
	if _bar_label:
		_bar_label.text = "Đèn (F) — " + ("vùng NGÀY" if makes_day else "vùng ĐÊM")


func _flash_empty() -> void:
	if _bar == null:
		return
	var t := create_tween()
	for i in 3:
		t.tween_property(_bar, "self_modulate", Color(1, 0.3, 0.3), 0.06)
		t.tween_property(_bar, "self_modulate", Color.WHITE, 0.06)


# ---------- dựng hình ----------

func _build_visuals() -> void:
	_zone = Node3D.new()
	_zone.name = "Zone"
	_zone.top_level = true
	add_child(_zone)

	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.emission_enabled = true
	_ring_mat.render_priority = 22
	var tm := TorusMesh.new()
	tm.inner_radius = 0.95
	tm.outer_radius = 1.0
	tm.rings = 48
	tm.ring_segments = 4
	_ring = MeshInstance3D.new()
	_ring.name = "Ring"
	_ring.mesh = tm
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position.y = 0.06
	_zone.add_child(_ring)

	_dome_mat = StandardMaterial3D.new()
	_dome_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dome_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dome_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_dome_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_dome_mat.render_priority = 22
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.is_hemisphere = true
	sm.radial_segments = 32
	sm.rings = 12
	_dome = MeshInstance3D.new()
	_dome.name = "Dome"
	_dome.mesh = sm
	_dome.material_override = _dome_mat
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_zone.add_child(_dome)

	_light = OmniLight3D.new()
	_light.name = "DayLight"
	_light.light_color = Color(1.0, 0.9, 0.7)
	_light.shadow_enabled = false
	_light.position.y = 2.0
	_light.omni_attenuation = 0.6
	_zone.add_child(_light)

	# Chiếc đèn nhỏ lơ lửng cạnh Foxy
	_prop_mat = StandardMaterial3D.new()
	_prop_mat.albedo_color = Color(1.0, 0.95, 0.8)
	_prop_mat.emission_enabled = true
	var pm := SphereMesh.new()
	pm.radius = 0.14
	pm.height = 0.28
	pm.radial_segments = 8
	pm.rings = 4
	_prop = MeshInstance3D.new()
	_prop.name = "LanternProp"
	_prop.mesh = pm
	_prop.material_override = _prop_mat
	_prop.position = Vector3(0.45, 1.15, 0.1)
	add_child(_prop)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "LanternHud"
	add_child(layer)
	var box := VBoxContainer.new()
	box.anchor_left = 0.5
	box.anchor_right = 0.5
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -130
	box.offset_right = 130
	box.offset_top = -64
	box.offset_bottom = -16
	layer.add_child(box)
	_bar_label = Label.new()
	_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar_label.add_theme_font_size_override("font_size", 16)
	box.add_child(_bar_label)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(260, 14)
	_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.8, 0.35)
	_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(_bar)
