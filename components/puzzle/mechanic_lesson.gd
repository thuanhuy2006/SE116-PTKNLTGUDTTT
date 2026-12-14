class_name MechanicLesson
extends Node3D

## Bài dạy cơ chế lần đầu gặp (12/2026 – map Sa mạc: thổi lửa / ray đẩy bóng / trụ xoay ray).
## Gốc node = chỗ Foxy nên đứng, −Z = hướng vung vũ khí. Mỗi `lesson_key` chỉ dạy MỘT lần cho cả lượt chơi:
## - Foxy vào `radius` lần đầu khi khóa chưa học → câu dạy (`lesson_line`) + mũi tên sáng trên đất.
## - Giá trị `watch_prop` của node `watch` đổi khác lúc bắt đầu (= cú làm đúng đầu tiên) → mũi tên tắt, khóa ghi vào
##   SaveManager mục "lessons" (Chơi mới xóa). Câu đố sau cùng khóa không dạy nữa – kể cả khi người chơi bỏ qua câu
##   đố này thì câu đố kế tiếp mới là nơi dạy (khóa chỉ ghi khi đã làm đúng).
## - Cứu kẹt (mọi câu đố, có hay không có bài dạy): Foxy ở trong `radius` tổng `rescue_after` giây mà không có tiến
##   triển (giá trị `watch_prop` không đổi) và câu đố chưa giải → `rescue_line` đúng một lần.
## Câu thoại là id trong `data/dialogue/<map>.json` (DialogueManager); không có DialogueManager (autotest) → dòng HUD.

signal lesson_shown(key: StringName)
signal lesson_done(key: StringName)
signal rescue_shown

const SAVE_SECTION := "lessons"

## "fire" / "rail" / "rail_switch"; trống = chỉ cứu kẹt
@export var lesson_key: StringName
@export var radius := 9.0
## Câu đố (có `is_on` = đã giải): giải rồi thì thôi dạy / cứu kẹt
@export var puzzle: NodePath
## Node + thuộc tính đổi giá trị khi người chơi làm đúng một bước (đài kế bén lửa, cầu lăn sang ô khác, trụ đổi màu)
@export var watch: NodePath
@export var watch_prop: StringName = &"is_on"
@export var lesson_line := ""
@export var rescue_line := ""
@export var rescue_after := 90.0
## Dòng dự phòng khi không có lời thoại (autotest / map chưa có json)
@export var lesson_text := ""
@export var rescue_text := ""

var active := false
var done := false
var rescued := false
var stuck_time := 0.0

var _start_val: Variant = null
var _last_val: Variant = null
var _arrow: Node3D
var _t := 0.0


static func learned(key: StringName) -> bool:
	var sm: Node = Engine.get_main_loop().root.get_node_or_null(^"/root/SaveManager") if Engine.get_main_loop() is SceneTree else null
	return sm != null and bool(sm.call(&"get_value", SAVE_SECTION, String(key), false))


static func set_learned(key: StringName) -> void:
	var sm: Node = Engine.get_main_loop().root.get_node_or_null(^"/root/SaveManager") if Engine.get_main_loop() is SceneTree else null
	if sm != null:
		sm.call(&"set_value", SAVE_SECTION, String(key), true)


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_arrow = _make_arrow()
	_arrow.visible = false
	add_child(_arrow)
	_last_val = _watch_value()


func _process(delta: float) -> void:
	if _arrow != null and _arrow.visible:
		_t += delta
		var k := 0.55 + 0.45 * sin(_t * 4.0)
		_arrow.scale = Vector3.ONE * (0.92 + 0.08 * k)
		var m := (_arrow.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
		m.albedo_color.a = 0.45 + 0.4 * k
	if _solved():
		# đang dạy mà người chơi giải luôn (vd. lửa bén đài đích – giá trị theo dõi chính là `is_on`) → coi như đã học
		if active and lesson_key != &"":
			set_learned(lesson_key)
		_finish_lesson(active)
		return
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	var inside := p != null and _flat_dist(p.global_position) <= radius and absf(p.global_position.y - global_position.y) < 6.0
	if not watch.is_empty():
		var wn := _watch_node()
		if wn == null and inside and not puzzle.is_empty():
			var puz := get_node_or_null(puzzle)
			if puz != null and puz.has_method(&"ensure_loaded"):
				puz.call(&"ensure_loaded")
				wn = _watch_node()
		if wn == null:
			return
	var v: Variant = _watch_value()
	var progressed: bool = _last_val != null and v != _last_val
	_last_val = v
	if progressed:
		stuck_time = 0.0
	# Bài dạy
	if lesson_key != &"" and not done:
		if not active and inside and not learned(lesson_key):
			active = true
			_start_val = v
			_arrow.visible = true
			_say(lesson_line, lesson_text)
			lesson_shown.emit(lesson_key)
		elif active and v != _start_val:
			set_learned(lesson_key)
			_finish_lesson(true)
	# Cứu kẹt
	if inside and not rescued and (rescue_line != "" or rescue_text != ""):
		stuck_time += delta
		if stuck_time >= rescue_after:
			rescued = true
			_say(rescue_line, rescue_text)
			rescue_shown.emit()


func _finish_lesson(emit: bool) -> void:
	if _arrow != null:
		_arrow.visible = false
	if active and not done:
		done = true
		if emit:
			lesson_done.emit(lesson_key)
	active = false


func _solved() -> bool:
	if puzzle.is_empty():
		return false
	var n := get_node_or_null(puzzle)
	return n != null and bool(n.get(&"is_on"))


func _watch_node() -> Node:
	if watch.is_empty():
		return null
	var n := get_node_or_null(watch)
	if n != null or puzzle.is_empty():
		return n
	var puz := get_node_or_null(puzzle)
	if puz != null and puz.has_method(&"get_inner_node"):
		var marker := "/" + String(puz.name) + "/"
		var w_str := String(watch)
		var pos := w_str.find(marker)
		var rel := w_str.substr(pos + marker.length()) if pos >= 0 else w_str.get_file()
		if rel != "":
			return puz.call(&"get_inner_node", NodePath(rel)) as Node
	return null


func _watch_value() -> Variant:
	var n := _watch_node()
	return n.get(watch_prop) if n != null else null


func _flat_dist(pos: Vector3) -> float:
	return Vector2(pos.x - global_position.x, pos.z - global_position.z).length()


func _say(line_id: String, fallback: String) -> void:
	var dm := get_node_or_null(^"/root/DialogueManager")
	if dm != null and bool(dm.call(&"is_active")) and line_id != "" and bool(dm.call(&"start", line_id, true)):
		return
	if fallback != "":
		get_tree().call_group(&"hud", &"flash_message", fallback, 3.5)


## Mũi tên vàng sáng nằm trên đất: vòng tròn ở chỗ đứng + mũi tên chỉ về −Z
func _make_arrow() -> Node3D:
	var root := Node3D.new()
	root.name = "LessonArrow"
	root.add_to_group(&"no_highlight")
	root.add_to_group(&"xray_ignore")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := 0.06
	# Vòng chỗ đứng (bán kính 0,55 – 0,75)
	var seg := 28
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var p0 := Vector3(cos(a0), 0, sin(a0))
		var p1 := Vector3(cos(a1), 0, sin(a1))
		_quad(st, p0 * 0.55 + Vector3(0, y, 0), p0 * 0.75 + Vector3(0, y, 0), p1 * 0.75 + Vector3(0, y, 0), p1 * 0.55 + Vector3(0, y, 0))
	# Thân mũi tên từ mép vòng tới 2,1 m, đầu mũi tên tới 2,9 m
	_quad(st, Vector3(-0.16, y, -0.95), Vector3(0.16, y, -0.95), Vector3(0.16, y, -2.1), Vector3(-0.16, y, -2.1))
	st.add_vertex(Vector3(-0.5, y, -2.1))
	st.add_vertex(Vector3(0.5, y, -2.1))
	st.add_vertex(Vector3(0.0, y, -2.9))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1.0, 0.86, 0.3, 0.8)
	m.no_depth_test = false
	mi.material_override = m
	root.add_child(mi)
	return root


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)
