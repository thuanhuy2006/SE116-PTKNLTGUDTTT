extends Node

## Hệ thống lời thoại (autoload "DialogueManager").
## Dữ liệu tách khỏi code – nhóm sửa lời trong JSON, không cần đụng script:
##   data/dialogue/speakers.json  – nhân vật: tên, màu, cao độ tiếng bíp, ký hiệu chân dung, là tinh linh hay không
##   data/dialogue/<map>.json     – "lines" (các đoạn thoại theo id) + "triggers" (khi nào phát)
## <map> = thư mục của màn đang chơi (levels/<map>/…) – màn boss dùng chung file của map.
## Chỉ chạy khi màn là current_scene (chơi thật); autotest (--script) tắt, trừ khi SceneTree có meta "dialogue_test".
##
## Mỗi đoạn ("lines"): {"mode": "play" | "toast", "once": true, "restore": 0.25, "pages": [["sylph", "…"], …]}
##   play  = khung dưới màn hình, dừng game, bấm để sang trang · toast = lời nhắc nhỏ, không chặn
##   restore = mức hồi phục tinh linh của chương (0..1) sau đoạn này – quả cầu tinh linh sáng dần theo
## Trigger: {"id": …, "on": "start" | "near" | "enemy" | "flash" | "hint", …}
##   start: vào màn · near: Foxy cách "node" (đường dẫn trong màn) hoặc "pos" [x, y, z] dưới "r" m
##   "scene": "forest_boss.tscn" (tùy chọn) – chỉ trong scene đó của map
##   enemy: lần đầu thấy quái có class "class" trong "r" m · flash / hint: dòng HUD cũ chứa "match" → thay bằng đoạn thoại
## Phím H: nghe lại đoạn gần nhất. Từ code: DialogueManager.start(id) / say(speaker, text, toast).

signal dialogue_started(id: String)
signal dialogue_finished(id: String)

const DATA_DIR := "res://data/dialogue/"
const TICK := 0.2
const START_DELAY := 1.4

var speakers: Dictionary = {}
var lines: Dictionary = {}
var triggers: Array = []
var map_key := ""

var _box: DialogueBox
var _scene: Node
var _fired: Dictionary = {}
var _queue: Array = []          # id chờ phát (khung chặn bị hoãn vì đang đánh / cutscene)
var _current := ""
var _last := ""
var _paused_by_us := false
var _spirit: SpiritPresence
var _toast_spirit_t := 0.0
var _t := 0.0
var _start_t := -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	speakers = _load_speakers()
	get_tree().scene_changed.connect(_on_scene_changed)
	_on_scene_changed.call_deferred()


# ---------------------------------------------------------------- dữ liệu

static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path)) != OK:
		push_warning("DialogueManager: lỗi JSON %s dòng %d: %s" % [path, j.get_error_line(), j.get_error_message()])
		return null
	return j.data


func _load_speakers() -> Dictionary:
	var out := {}
	var d: Variant = _read_json(DATA_DIR + "speakers.json")
	if d is Dictionary:
		for k in d:
			var s: Dictionary = d[k]
			var sp := s.duplicate()
			sp["color"] = Color.from_string(str(s.get("color", "#ffffff")), Color.WHITE)
			out[k] = sp
	return out


func speaker(id: String) -> Dictionary:
	return speakers.get(id, {"name": id, "color": Color.WHITE, "pitch": 1.0})


func _load_map(key: String) -> void:
	map_key = key
	lines = {}
	triggers = []
	var d: Variant = _read_json(DATA_DIR + key + ".json")
	if d is Dictionary:
		lines = d.get("lines", {})
		triggers = d.get("triggers", [])


# ---------------------------------------------------------------- vào màn

func _on_scene_changed(_s: Variant = null) -> void:
	_scene = get_tree().current_scene
	_fired = {}
	_queue.clear()
	_start_t = -1.0
	var key := ""
	if _scene is Level:
		var p := _scene.scene_file_path
		if p.begins_with("res://levels/"):
			key = p.trim_prefix("res://levels/").get_slice("/", 0)
	_load_map(key)
	if key != "":
		_start_t = START_DELAY


## Chơi mới: quên đoạn nghe gần nhất, hàng chờ và trigger đã chạy (cờ đã xem trong SaveManager do GameManager xóa)
func reset() -> void:
	_last = ""
	_queue.clear()
	_toast_queue.clear()
	_fired = {}


func is_active() -> bool:
	return map_key != "" and is_instance_valid(_scene) and _scene == get_tree().current_scene and _allowed_here()


## Autotest (chạy bằng --script: SceneTree có script riêng) không bị lời thoại dừng game – trừ test lời thoại
## tự bật bằng `set_meta("dialogue_test", true)` trên SceneTree.
func _allowed_here() -> bool:
	if get_tree().has_meta("no_dialogue"):   # chế độ đo hiệu năng (PerfBench) – không dừng game giữa lúc đo
		return false
	return get_tree().get_script() == null or get_tree().has_meta("dialogue_test")


# ---------------------------------------------------------------- dựng sẵn lúc màn tải

var _prep: Array[Node] = []

## `Level._warmup` gọi trước khi vẽ trước shader: dựng khung thoại + vẽ sẵn bộ chữ dưới màn tải, thêm tinh linh của map này (ẩn)
## vào màn để vật liệu của nó được vẽ trước. Không thì câu thoại đầu tiên khựng ~0,3 s trên điện thoại.
func prepare_begin(level: Node) -> void:
	if level != get_tree().current_scene:
		return
	if _scene != level:
		_on_scene_changed()
	if map_key == "" or lines.is_empty():
		return
	var box := _ensure_box()
	if not box.is_open() and not box.is_toast_visible():
		box.warm_begin()
	var ids := {}
	for id: String in lines:
		for pg: Variant in (lines[id] as Dictionary).get("pages", []):
			if pg is Array and bool(speaker(str(pg[0])).get("spirit", false)):
				ids[str(pg[0])] = true
	for sid: String in ids:
		var sp := speaker(sid)
		for k: float in [0.5, 1.0]:   # đang yếu (trong suốt) và đã hồi phục (đặc) là 2 bộ shader khác nhau
			var s := SpiritPresence.new()
			s.color = sp.get("color", Color.WHITE)
			s.strength = k
			s.model_script = str(sp.get("model", ""))
			s.visible = false
			level.add_child(s)
			s.set_process(false)
			s.warm(k)
			_prep.append(s)


func prepare_end() -> void:
	for n in _prep:
		if is_instance_valid(n):
			n.queue_free()
	_prep.clear()
	if is_instance_valid(_box):
		_box.warm_end()


# ---------------------------------------------------------------- phát

func seen(id: String) -> bool:
	var sm := get_node_or_null("/root/SaveManager")
	return sm != null and bool(sm.call("get_value", "dialogue", id, false))


func _mark_seen(id: String) -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm:
		sm.call("set_value", "dialogue", id, true)


## Phát đoạn `id` (theo "mode" trong JSON). `force` = phát cả khi đã xem (nghe lại).
func start(id: String, force := false) -> bool:
	if not lines.has(id):
		return false
	var e: Dictionary = lines[id]
	if not force and bool(e.get("once", true)) and seen(id):
		return false
	if str(e.get("mode", "play")) == "toast":
		_show_toast(id, e)
		return true
	if _busy():
		if not _queue.has(id):
			_queue.append(id)
		return true
	_play(id, e)
	return true


## Lời thoại tức thời không cần khai báo trong JSON
func say(speaker_id: String, text: String, as_toast := true) -> void:
	var e := {"mode": "toast" if as_toast else "play", "once": false, "pages": [[speaker_id, text]]}
	if as_toast:
		_show_toast("", e)
	else:
		_play("", e)


func _pages_of(e: Dictionary) -> Array:
	var out: Array = []
	for pg in e.get("pages", []):
		if pg is Array and pg.size() >= 2:
			out.append([speaker(str(pg[0])), str(pg[1])])
	return out


func _ensure_box() -> DialogueBox:
	if not is_instance_valid(_box):
		_box = DialogueBox.new()
		_box.name = "DialogueBox"
		get_tree().root.add_child(_box)
		_box.finished.connect(_on_box_finished)
	elif _box.get_index() != get_tree().root.get_child_count() - 1:
		get_tree().root.move_child(_box, -1)   # nhận phím trước túi đồ / màn chơi
	return _box


func _play(id: String, e: Dictionary) -> void:
	var pages := _pages_of(e)
	if pages.is_empty():
		return
	_current = id
	if id != "":
		_last = id
		_mark_seen(id)
	_apply_restore(e)
	var box := _ensure_box()
	box.hide_toast()
	get_tree().call_group("hud", "hide_notice")   # thông báo HUD đang hiện không nằm kẹt sau khung thoại
	_show_spirit(pages[0][0])
	if not get_tree().paused:
		get_tree().paused = true
		_paused_by_us = true
	box.open_pages(pages)
	dialogue_started.emit(id)


func _on_box_finished() -> void:
	if _paused_by_us:
		get_tree().paused = false
		_paused_by_us = false
	_hide_spirit()
	var id := _current
	_current = ""
	dialogue_finished.emit(id)


## Lời nhắc đang hiện được giữ tối thiểu chừng này (ms) trước khi lời nhắc mới thay vào – mới tới thì xếp hàng
const TOAST_MIN_MS := 1800
var _toast_queue: Array = []      # [[id, e], …]
var _toast_at := -100.0
var _toast_clock := 0.0          # giây theo thời gian game (đếm trong _process) – không dùng đồng hồ thật để chạy đúng khi --fixed-fps


func _show_toast(id: String, e: Dictionary) -> void:
	var pages := _pages_of(e)
	if pages.is_empty():
		return
	var box := _ensure_box()
	# khung thoại đang mở hoặc lời nhắc trước vừa hiện → xếp hàng, không đè
	if box.is_open() or (box.is_toast_visible() and (_toast_clock - _toast_at) * 1000.0 < TOAST_MIN_MS):
		for q in _toast_queue:
			if q[0] == id and id != "":
				return
		if _toast_queue.size() < 4:
			_toast_queue.append([id, e])
		return
	_toast_at = _toast_clock
	if id != "":
		_last = id
		_mark_seen(id)
	_apply_restore(e)
	var text := ""
	for pg in pages:
		text += ("" if text == "" else " ") + str(pg[1])
	_show_spirit(pages[0][0])
	# bong bóng nổi trên quả cầu tinh linh (tinh linh nói) hoặc trên đầu Foxy (nhân vật khác)
	var anchor: Node3D = _spirit if is_instance_valid(_spirit) else null
	if anchor == null:
		var pl := get_tree().get_first_node_in_group(&"player") as Node3D
		if pl:
			anchor = pl.get_node_or_null("HeadAnchor") as Node3D
			if anchor == null:
				anchor = pl
	box.show_toast(pages[0][0], text, float(e.get("seconds", 4.5)), anchor)
	_toast_spirit_t = float(e.get("seconds", 4.5)) + text.length() / 60.0


func replay_last() -> void:
	if _last == "" or not lines.has(_last):
		return
	var e: Dictionary = (lines[_last] as Dictionary).duplicate()
	e["mode"] = "play"
	_play(_last, e)


func _apply_restore(e: Dictionary) -> void:
	if not e.has("restore"):
		return
	var sp := _spirit_id_of(e)
	if sp == "":
		return
	var sm := get_node_or_null("/root/SaveManager")
	if sm:
		var cur := float(sm.call("get_value", "story", sp + "_restore", 0.0))
		sm.call("set_value", "story", sp + "_restore", maxf(cur, float(e["restore"])))


func _spirit_id_of(e: Dictionary) -> String:
	for pg in e.get("pages", []):
		if pg is Array and bool(speaker(str(pg[0])).get("spirit", false)):
			return str(pg[0])
	return ""


func restore_of(spirit_id: String) -> float:
	var sm := get_node_or_null("/root/SaveManager")
	return float(sm.call("get_value", "story", spirit_id + "_restore", 0.0)) if sm else 0.0


# ---------------------------------------------------------------- quả cầu tinh linh

func _show_spirit(sp: Dictionary) -> void:
	if not bool(sp.get("spirit", false)) or not is_active():
		return
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p == null:
		return
	var sid := ""
	for k in speakers:
		if speakers[k] == sp:
			sid = k
	if is_instance_valid(_spirit):
		_spirit.leave()
	_spirit = SpiritPresence.new()
	_spirit.color = sp.get("color", Color.WHITE)
	_spirit.strength = restore_of(sid)
	_spirit.model_script = str(sp.get("model", ""))
	_scene.add_child(_spirit)
	_spirit.follow(p)


func _hide_spirit() -> void:
	if is_instance_valid(_spirit):
		_spirit.leave()
	_spirit = null


# ---------------------------------------------------------------- thay dòng HUD cũ

## hud_host gọi trước khi hiện flash_message / show_hint: true = đã thay bằng lời thoại (đừng hiện dòng cũ)
func intercept(kind: String, text: String) -> bool:
	if not is_active() or text == "":
		return false
	for tr in triggers:
		if str(tr.get("on", "")) != kind or not _scene_ok(tr):
			continue
		var m := str(tr.get("match", ""))
		if m == "" or not text.contains(m):
			continue
		var id := str(tr.get("id", ""))
		if start(id):
			return true
		return bool(tr.get("always_hide", false))
	return false


# ---------------------------------------------------------------- vòng lặp

func _busy() -> bool:
	if is_instance_valid(_box) and _box.is_open():
		return true
	if not is_active():
		return false
	for a in get_tree().get_nodes_in_group(&"arena"):
		if a.has_method("player_engaged"):
			if a.call("player_engaged"):     # bãi mở bỏ dở ở xa không hoãn lời thoại
				return true
		elif a.get("running") == true or a.get("fighting") == true:
			return true
	var p := get_tree().get_first_node_in_group(&"player")
	return p != null and p.get("cinematic_lock") == true


func _process(delta: float) -> void:
	_toast_clock += delta
	# Cổng Rễ (RegionTravel) đổi màn bằng cách gán thẳng `current_scene` – SceneTree KHÔNG phát `scene_changed`
	# → tự phát hiện, không thì vào màn boss từ map rừng lời thoại tắt hết (is_active() false: _scene vẫn là map cũ)
	var cs := get_tree().current_scene
	if cs != null and cs != _scene:
		_on_scene_changed()
	if not _toast_queue.is_empty() and is_instance_valid(_box) and not _box.is_open() \
			and (not _box.is_toast_visible() or (_toast_clock - _toast_at) * 1000.0 >= TOAST_MIN_MS):
		var q: Array = _toast_queue.pop_front()
		_show_toast(str(q[0]), q[1])
	if _toast_spirit_t > 0.0:
		_toast_spirit_t -= delta
		if _toast_spirit_t <= 0.0 and _current == "":
			_hide_spirit()
	if not is_active() or get_tree().paused:
		return
	if _start_t > 0.0:
		_start_t -= delta
		if _start_t <= 0.0:
			for tr in triggers:
				if str(tr.get("on", "")) == "start" and _scene_ok(tr):
					start(str(tr.get("id", "")))
	_t -= delta
	if _t > 0.0:
		return
	_t = TICK
	if not _queue.is_empty() and not _busy():
		var id: String = _queue.pop_front()
		if lines.has(id):
			_play(id, lines[id])
		return
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p == null:
		return
	for i in triggers.size():
		var tr: Dictionary = triggers[i]
		var on := str(tr.get("on", ""))
		if on != "near" and on != "enemy":
			continue
		if not _scene_ok(tr):
			continue
		if _fired.has(i):
			continue
		var id := str(tr.get("id", ""))
		if bool((lines.get(id, {}) as Dictionary).get("once", true)) and seen(id):
			_fired[i] = true
			continue
		var r := float(tr.get("r", 6.0))
		if on == "near" and _near(p.global_position, tr, r):
			_fired[i] = true
			start(id)
		elif on == "enemy" and _enemy_near(p.global_position, str(tr.get("class", "")), r):
			_fired[i] = true
			start(id)


## Trigger có "scene" (tên file, vd "forest_boss.tscn") chỉ chạy trong scene đó
func _scene_ok(tr: Dictionary) -> bool:
	return not tr.has("scene") or _scene.scene_file_path.get_file() == str(tr["scene"])


func _near(pp: Vector3, tr: Dictionary, r: float) -> bool:
	var at: Vector3
	if tr.has("node"):
		var n := _scene.get_node_or_null(NodePath(str(tr["node"]))) as Node3D
		if n == null:
			return false
		at = n.global_position
	elif tr.has("pos"):
		var a: Array = tr["pos"]
		at = Vector3(float(a[0]), float(a[1]), float(a[2]))
	else:
		return false
	var d := at - pp
	return Vector2(d.x, d.z).length() <= r and absf(d.y) <= 8.0


func _enemy_near(pp: Vector3, cls: String, r: float) -> bool:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node3D
		if n == null or not n.is_visible_in_tree():
			continue
		var s: Script = n.get_script()
		var ok := false
		while s != null:
			if s.get_global_name() == cls:
				ok = true
				break
			s = s.get_base_script()
		if ok and n.global_position.distance_to(pp) <= r:
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not is_active():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if code == KEY_H and _current == "" and not get_tree().paused:
			get_viewport().set_input_as_handled()
			replay_last()
