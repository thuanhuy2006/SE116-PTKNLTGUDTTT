extends SceneTree

## Kiểm tra MechanicLesson (bài dạy cơ chế lần đầu gặp, 12/2026).
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/mechanic_lesson_autotest.gd

const LESSON := "res://components/puzzle/mechanic_lesson.gd"
const PROP_SRC := "extends Node3D\nvar is_on := false\nvar value := 0\n"
const HUD_SRC := "extends Node\nvar lines: Array = []\nfunc _ready() -> void:\n\tadd_to_group(\"hud\")\nfunc flash_message(t = \"\", _d = 0.0) -> void:\n\tlines.append(t)\n"

var passes := 0
var failures: Array[String] = []
var _player: CharacterBody3D
var _hud: Node


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("  PASS  ", label)
	else:
		failures.append(label)
		print("  FAIL  ", label)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var sm := root.get_node_or_null(^"/root/SaveManager")
	if sm != null:
		sm.call(&"clear_section", "lessons")
	_player = CharacterBody3D.new()
	_player.add_to_group(&"player")
	_player.position = Vector3(0, 0, 200)
	root.add_child(_player)
	_hud = _node(HUD_SRC)
	root.add_child(_hud)
	await _t_once_and_skip()
	await _t_rescue()
	await _t_solved()
	await _t_solve_in_one_go()
	print("=== %d PASS / %d FAIL ===" % [passes, failures.size()])
	for f in failures:
		print("  FAILED: ", f)
	quit(1 if not failures.is_empty() else 0)


func _node(src: String) -> Node:
	var n := Node3D.new()
	var sc := GDScript.new()
	sc.source_code = src
	sc.reload()
	n.set_script(sc)
	return n


func _lesson(key: StringName, pos: Vector3, watched: Node, puzzle: Node = null, rescue := "") -> Node3D:
	var l := (load(LESSON) as GDScript).new() as Node3D
	l.set("lesson_key", key)
	l.set("lesson_text", "dạy " + String(key))
	l.set("rescue_text", rescue)
	l.set("rescue_after", 2.0)
	l.position = pos
	root.add_child(l)
	l.set("watch", l.get_path_to(watched))
	l.set("watch_prop", &"value")
	if puzzle != null:
		l.set("puzzle", l.get_path_to(puzzle))
	return l


func _arrow_on(l: Node) -> bool:
	var a := l.get_node_or_null("LessonArrow") as Node3D
	return a != null and a.visible


func _t_once_and_skip() -> void:
	print("-- dạy 1 lần, bỏ qua câu phụ thì dạy ở câu sau")
	var wa := _node(PROP_SRC)
	var wb := _node(PROP_SRC)
	var wc := _node(PROP_SRC)
	for w in [wa, wb, wc]:
		root.add_child(w)
	var a := _lesson(&"rail", Vector3(0, 0, 0), wa)     # câu phụ – người chơi chỉ đi ngang
	var b := _lesson(&"rail", Vector3(50, 0, 0), wb)    # câu chính kế tiếp
	var c := _lesson(&"rail", Vector3(100, 0, 0), wc)   # câu thứ ba
	await frames(3)
	check(not _arrow_on(a) and not bool(a.get("active")), "chưa tới gần: chưa dạy")
	_player.global_position = Vector3(1, 0, 1)
	await frames(3)
	check(bool(a.get("active")) and _arrow_on(a), "tới câu phụ: dạy + mũi tên")
	check((_hud.get("lines") as Array).has("dạy rail"), "câu dạy hiện (dòng HUD dự phòng)")
	_player.global_position = Vector3(50, 0, 1)          # bỏ đi, chưa làm đúng
	await frames(3)
	check(not MechanicLesson.learned(&"rail"), "bỏ qua câu phụ: khóa chưa ghi")
	check(bool(b.get("active")) and _arrow_on(b), "câu chính kế tiếp vẫn dạy")
	wb.set("value", 1)                                   # cú đẩy đúng đầu tiên
	await frames(3)
	check(not _arrow_on(b) and bool(b.get("done")), "cú đúng đầu tiên: mũi tên tắt")
	check(MechanicLesson.learned(&"rail"), "khóa rail đã ghi SaveManager")
	_player.global_position = Vector3(100, 0, 1)
	await frames(3)
	check(not bool(c.get("active")) and not _arrow_on(c), "câu thứ ba: không dạy nữa")
	for n in [a, b, c, wa, wb, wc]:
		n.queue_free()
	await frames(2)


func _t_rescue() -> void:
	print("-- cứu kẹt")
	var w := _node(PROP_SRC)
	root.add_child(w)
	var l := _lesson(&"", Vector3(200, 0, 0), w, null, "cứu kẹt!")
	_hud.set("lines", [])
	_player.global_position = Vector3(201, 0, 0)
	await frames(60)                                     # ~1 s
	w.set("value", 2)                                    # có tiến triển → đếm lại
	await frames(80)
	check(not bool(l.get("rescued")), "có tiến triển thì đếm lại từ đầu")
	await frames(80)
	check(bool(l.get("rescued")) and (_hud.get("lines") as Array).count("cứu kẹt!") == 1, "đứng yên đủ lâu: 1 câu cứu kẹt")
	await frames(200)
	check((_hud.get("lines") as Array).count("cứu kẹt!") == 1, "cứu kẹt không lặp lại")
	l.queue_free()
	w.queue_free()
	await frames(2)


func _t_solved() -> void:
	print("-- câu đố đã giải")
	var sm := root.get_node_or_null(^"/root/SaveManager")
	if sm != null:
		sm.call(&"clear_section", "lessons")
	var w := _node(PROP_SRC)
	var pz := _node(PROP_SRC)
	root.add_child(w)
	root.add_child(pz)
	pz.set("is_on", true)
	var l := _lesson(&"fire", Vector3(300, 0, 0), w, pz, "cứu")
	_player.global_position = Vector3(300, 0, 1)
	await frames(200)
	check(not bool(l.get("active")) and not _arrow_on(l) and not bool(l.get("rescued")), "đã giải: không dạy, không cứu kẹt")
	l.queue_free()
	await frames(2)
	if sm != null:
		sm.call(&"clear_section", "lessons")


## Đang dạy mà người chơi giải luôn (giá trị theo dõi = `is_on` của câu đố, vd. lửa bén đài đích) → khóa vẫn được ghi,
## lần gặp sau không dạy lại.
func _t_solve_in_one_go() -> void:
	print("-- giải luôn trong lúc đang dạy")
	var sm := root.get_node_or_null(^"/root/SaveManager")
	if sm != null:
		sm.call(&"clear_section", "lessons")
	var pz := _node(PROP_SRC)
	root.add_child(pz)
	var l := _lesson(&"fire", Vector3(400, 0, 0), pz, pz)
	l.set("watch_prop", &"is_on")
	_player.global_position = Vector3(400, 0, 1)
	await frames(10)
	check(bool(l.get("active")), "giải luôn: bài dạy đã bật")
	pz.set("is_on", true)
	await frames(5)
	check(MechanicLesson.learned(&"fire") and bool(l.get("done")) and not _arrow_on(l), "giải luôn: khóa fire đã ghi, mũi tên tắt")
	var l2 := _lesson(&"fire", Vector3(420, 0, 0), _node(PROP_SRC))
	_player.global_position = Vector3(420, 0, 1)
	await frames(10)
	check(not bool(l2.get("active")), "giải luôn: câu sau không dạy lại")
	l.queue_free()
	l2.queue_free()
