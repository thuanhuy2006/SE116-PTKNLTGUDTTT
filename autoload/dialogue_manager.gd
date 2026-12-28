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
##   "keep": true (với flash / hint) – phát đoạn thoại nhưng vẫn giữ dòng HUD cũ
## Tên nút trong câu thoại: viết {attack}, {jump}, {dash}, {skill}, {ult}, {fan}… (bảng KEY_NAMES) – máy tính hiện phím,
## bản điện thoại hiện tên nút cảm ứng.
## "touch": [[speaker, "…"], …] (tùy chọn) – lời riêng cho bản điện thoại, không có thì dùng chung "pages".
## Bước hướng dẫn nút bấm: {"mode": "guide", "press": "move|jump|attack|dash|skill|ult|book", "pages": …} – game dừng, màn tối (kèm "target": "<group>" thì khoanh sáng thứ đó),
##   Sylph hiện cạnh Foxy + bong bóng trên đầu Sylph (+ sáng nút cần bấm trên điện thoại), bấm đúng thì chơi tiếp (ui/tutorial/tutorial_overlay.gd).
##   Người nói "guide" = tinh linh của map (GUIDE_SPEAKER). Trigger thêm: "after" (đoạn "match" vừa xong) · "ready" (chiêu "skill"
##   vừa học ở Cây kỹ năng và tung được ngay) · "state": "windup" (với enemy – quái đang báo đòn) · "needs": id phải xem trước.
##   Đoạn dùng ở mọi map nằm trong data/dialogue/common.json. Người chơi cũ (đã qua bìa rừng trước khi có hướng dẫn) không bị nhắc.
## Cắt cảnh đang dừng game (3 Ấn Đầm lầy / Núi) → lời thoại chờ cắt cảnh xong mới phát.
## Phím H: nghe lại đoạn gần nhất. Từ code: DialogueManager.start(id) / say(speaker, text, toast).

signal dialogue_started(id: String)
signal dialogue_finished(id: String)

const DATA_DIR := "res://data/dialogue/"
const TICK := 0.2
const START_DELAY := 1.4
## Độ rõ tối thiểu của tinh linh lúc hướng dẫn nút bấm
const GUIDE_STRENGTH := 0.65

## {mã} trong câu thoại → [tên phím trên máy tính, tên nút trên điện thoại]
const KEY_NAMES := {
	"move": ["W A S D", "cần xoay bên trái"],
	"attack": ["chuột trái", "nút Đánh thường"],
	"hold": ["giữ chuột trái", "giữ nút Đánh thường"],
	"jump": ["Space", "nút Nhảy"],
	"dash": ["Shift hoặc chuột phải", "nút Lướt"],
	"skill": ["phím E", "nút Kỹ năng"],
	"ult": ["phím R", "nút Tuyệt kĩ"],
	"time": ["phím Q", "nút Ngày đêm"],
	"sword": ["phím 1", "nút Kiếm"],
	"fan": ["phím 2", "nút Quạt"],
	"gun": ["phím 3", "nút Súng"],
	"hammer": ["phím 4", "nút Búa"],
	"bag": ["phím B", "nút Túi đồ"],
	"book": ["phím K", "nút Túi đồ"],
}
## {mã} nào lấy tên phím theo Input Map (người chơi đổi phím thì câu thoại đổi theo): mã → bước trong TutorialOverlay.STEPS
const KEY_STEPS := {"move": "move", "attack": "attack", "jump": "jump", "dash": "dash", "skill": "skill", "ult": "ult"}
## Dòng chữ cũ viết thẳng tên phím (thông báo HUD, bia đá) → tên nút trên điện thoại
const TOUCH_WORDS := [
	["Bấm K để mở Cây kỹ năng", "Mở Túi đồ › Kỹ năng để xem"], ["[Chuột trái] Chọn vật phẩm   •   [B] Đóng túi", "Chạm để chọn vật phẩm"],
	["[Chuột trái] Chọn kỹ năng   •   [K] Đóng", "Chạm để chọn kỹ năng"],
	["[Shift] hoặc chuột phải", "nút Lướt"], ["[Cách]", "nút Nhảy"], ["giữ chuột tụ lực", "giữ nút Đánh thường tụ lực"],
	["Giữ chuột bắn", "Giữ nút Đánh để bắn"], ["Giữ chuột", "Giữ nút Đánh"], ["Chuột trái", "Nút Đánh thường"],
	["chuột trái", "nút Đánh thường"], ["chuột phải", "nút Lướt"], ["(Space", "(nút Nhảy"], ["Nhấn [4] cầm", "Chạm nút"],
	["Nhấn 4 cầm", "Chạm nút"], ["(phím 2)", "(nút trên màn hình)"], ["bấm Q", "chạm nút Ngày đêm"],
	[" hoặc nhấn T để", " để"], ["mở trong Cây kỹ năng (K)", "mở Túi đồ › Kỹ năng"],
]
const GUIDE_SPEAKER := {"forest": "sylph", "desert": "destina", "swamp": "gnome", "mountain": "kiko"}

var speakers: Dictionary = {}
var lines: Dictionary = {}
var triggers: Array = []
var map_key := ""

var _box: DialogueBox
var _guide: TutorialOverlay
var _veteran := false            # save có từ trước khi có hướng dẫn nút bấm, đã qua bìa rừng
var _scene: Node
var _fired: Dictionary = {}
var _queue: Array = []          # id chờ phát (khung chặn bị hoãn vì đang đánh / cutscene)
var _current := ""
var _last := ""
var _paused_by_us := false
var _spirit: SpiritPresence
var _spirit_of: Dictionary = {}   # nhân vật của `_spirit`
var _toast_spirit_t := 0.0
var _t := 0.0
var _start_t := -1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	speakers = _load_speakers()
	add_to_group(&"weapon_skill_unlocked")
	dialogue_finished.connect(_on_dialogue_finished)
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
	var c: Variant = _read_json(DATA_DIR + "common.json") if key != "" else null
	if c is Dictionary:
		lines.merge(c.get("lines", {}))
		triggers = triggers + c.get("triggers", [])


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
	# map đêm (NightLock) mỗi lần mở là chơi lại từ đầu, hướng dẫn phát lại – không tính là người chơi cũ
	_veteran = seen("forest.vines") and not seen("forest.guide_move") and (_scene == null or not _scene.has_node("NightLock"))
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
	var erm := get_node_or_null("/root/EndlessRunManager")
	if erm != null and bool(erm.get("is_active")):   # Vô Tận đánh Boss trong màn cốt truyện – không lời thoại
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
	_ensure_guide().warm(true)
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
	if is_instance_valid(_guide):
		_guide.warm(false)


# ---------------------------------------------------------------- phát

func seen(id: String) -> bool:
	var sm := get_node_or_null("/root/SaveManager")
	return sm != null and bool(sm.call("get_value", "dialogue", id, false))


func _mark_seen(id: String) -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm:
		sm.call("set_value", "dialogue", id, true)


## Phát đoạn `id` (theo "mode" trong JSON). `force` = phát cả khi đã xem (nghe lại).
## `over_focus`: phát ngay cả khi camera đang lia / Foxy bị khóa điều khiển (người gọi tự lo cảnh – bác thợ rèn gọi Foxy)
func start(id: String, force := false, over_focus := false) -> bool:
	if not lines.has(id):
		return false
	var e: Dictionary = lines[id]
	if not force and bool(e.get("once", true)) and seen(id):
		return false
	var mode := str(e.get("mode", "play"))
	if mode == "guide" and _veteran and id.begins_with("forest."):
		return false
	if mode == "toast":
		_show_toast(id, e)
		return true
	if _busy(over_focus):
		if not _queue.has(id):
			_queue.append(id)
		return true
	_open(id, e)
	return true


func _open(id: String, e: Dictionary) -> void:
	if str(e.get("mode", "play")) == "guide":
		_start_guide(id, e)
	else:
		_play(id, e)


# ---------------------------------------------------------------- bước hướng dẫn nút bấm

func _ensure_guide() -> TutorialOverlay:
	if not is_instance_valid(_guide):
		_guide = TutorialOverlay.new()
		_guide.name = "TutorialOverlay"
		get_tree().root.add_child(_guide)
		_guide.completed.connect(_on_guide_done)
	elif _guide.get_index() != get_tree().root.get_child_count() - 1:
		get_tree().root.move_child(_guide, -1)   # nhận phím trước mọi thứ khác
	return _guide


func _start_guide(id: String, e: Dictionary) -> void:
	var pages := _pages_of(e)
	var step := str(e.get("press", ""))
	if pages.is_empty() or not TutorialOverlay.STEPS.has(step):
		return
	_current = id
	_mark_seen(id)
	_ensure_box().hide_toast()
	get_tree().call_group("hud", "hide_notice")
	_show_spirit(pages[0][0])
	if is_instance_valid(_spirit):
		_spirit.strength = maxf(_spirit.strength, GUIDE_STRENGTH)   # đang chỉ việc thì phải nhìn rõ, dù chương này còn mờ
	get_tree().paused = true
	_paused_by_us = true
	_ensure_guide().open(step, pages[0][0], str(pages[0][1]), _spirit if is_instance_valid(_spirit) else null, _guide_target(str(e.get("target", ""))))
	dialogue_started.emit(id)


## "target": tên group – thứ câu nhắc đang nói tới, được chừa sáng + khoanh vòng (con gần Foxy nhất)
func _guide_target(group: String) -> Node3D:
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	var best: Node3D = null
	if group != "" and p != null:
		for n in get_tree().get_nodes_in_group(group):
			var d := n as Node3D
			if d and (best == null or d.global_position.distance_squared_to(p.global_position) < best.global_position.distance_squared_to(p.global_position)):
				best = d
	return best


func _on_guide_done() -> void:
	_on_box_finished()


func is_guiding() -> bool:
	return is_instance_valid(_guide) and _guide.is_open()


func _on_dialogue_finished(id: String) -> void:
	if id == "":
		return
	for tr in triggers:
		if str(tr.get("on", "")) == "after" and str(tr.get("match", "")) == id and _scene_ok(tr):
			start.call_deferred(str(tr.get("id", "")))


## WeaponSkills.unlock vừa mở ô `id` (group "weapon_skill_unlocked") → chờ lúc tung được thì hướng dẫn bấm (trigger "ready").
## Lưu lại: thoát game trước khi kịp dùng thì lần sau vẫn được nhắc.
func _on_weapon_skill_unlocked(_weapon: StringName, skill_id: String) -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm:
		sm.call("set_value", "dialogue", "ready_" + skill_id, true)


## Trigger "ready": vừa học chiêu, đang cầm vũ khí có chiêu đó, đủ nội tại / đầy Nộ, đang đi đứng bình thường
func _skill_ready(p: Node, skill_id: String) -> bool:
	if not seen("ready_" + skill_id) or not p.has_method("skill_ok") or p.get("cinematic_lock") == true:
		return false
	if p.has_method("is_dead") and bool(p.call("is_dead")):
		return false
	if not bool(p.call("skill_ok", skill_id, p.get("current_weapon"), false)):
		return false
	if skill_id == "ult":
		return bool(p.call("is_ultimate_ready"))
	return bool(p.call("can_afford_e_passive"))


## Lời thoại tức thời không cần khai báo trong JSON
func say(speaker_id: String, text: String, as_toast := true) -> void:
	var e := {"mode": "toast" if as_toast else "play", "once": false, "pages": [[speaker_id, text]]}
	if as_toast:
		_show_toast("", e)
	else:
		_play("", e)


func _pages_of(e: Dictionary) -> Array:
	var out: Array = []
	var src: Array = e.get("touch", []) if e.has("touch") and touch_ui() else e.get("pages", [])
	for pg in src:
		if pg is Array and pg.size() >= 2:
			var who := str(pg[0])
			if who == "guide":
				who = str(GUIDE_SPEAKER.get(map_key, "sylph"))
			out.append([speaker(who), key_text(str(pg[1]))])
	return out


## Đang dùng nút cảm ứng (bản điện thoại)
static func touch_ui() -> bool:
	# load lúc chạy (không preload): script đó dùng autoload, test --script biên dịch sớm sẽ hỏng
	return bool(load("res://ui/touch/touch_host.gd").call("wanted"))


## Dòng chữ viết sẵn tên phím (thông báo HUD, bia đá, mô tả chiêu) → tên nút khi đang dùng cảm ứng
static func touch_text(text: String) -> String:
	if not touch_ui():
		return text
	for w: Array in TOUCH_WORDS:
		text = text.replace(w[0], w[1])
	return text


## Tên phím của một {mã} trên máy tính, theo Input Map hiện tại
static func _pc_key(code: String) -> String:
	if not KEY_STEPS.has(code):
		return KEY_NAMES[code][0]
	var names: Array[String] = []
	for cap in TutorialOverlay.key_caps(KEY_STEPS[code]):
		names.append({"mouse1": "chuột trái", "mouse2": "chuột phải"}.get(cap, cap))
	if names.is_empty():
		return KEY_NAMES[code][0]
	if code == "move":
		return " ".join(names)
	return ("phím " if names[0].length() == 1 else "") + " hoặc ".join(names)


## Thay {mã} bằng tên phím / nút cảm ứng in đậm
static func key_text(text: String) -> String:
	if not text.contains("{"):
		return text
	var touch := touch_ui()
	for k: String in KEY_NAMES:
		if text.contains("{%s}" % k):
			text = text.replace("{%s}" % k, "[b]%s[/b]" % (KEY_NAMES[k][1] if touch else _pc_key(k)))
	return text


func _ensure_box() -> DialogueBox:
	if not is_instance_valid(_box):
		_box = DialogueBox.new()
		_box.name = "DialogueBox"
		get_tree().root.add_child(_box)
		_box.finished.connect(_on_box_finished)
		_box.page_shown.connect(_on_page_shown)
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


## Trang kế do tinh linh khác nói → đổi tinh linh hiện cạnh Foxy (người thường nói thì giữ nguyên)
func _on_page_shown(sp: Dictionary) -> void:
	if bool(sp.get("spirit", false)) and sp != _spirit_of:
		_show_spirit(sp)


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
	if box.is_open() or _paused_by_other() or (box.is_toast_visible() and (_toast_clock - _toast_at) * 1000.0 < TOAST_MIN_MS):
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
	_spirit_of = sp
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
	_spirit_of = {}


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
		# "now": chỉ có nghĩa đúng lúc này – đang bận thì bỏ, lần sau nhắc (không xếp hàng rồi bật ra khi chuyện đã qua)
		if bool(tr.get("now", false)) and _busy():
			return bool(tr.get("always_hide", false))
		if start(id):
			return not bool(tr.get("keep", false))
		return bool(tr.get("always_hide", false))
	return false


# ---------------------------------------------------------------- vòng lặp

## Game đang dừng vì thứ khác (cắt cảnh Ấn, menu) – không phải khung thoại
func _paused_by_other() -> bool:
	return get_tree().paused and not _paused_by_us


func _busy(ignore_lock := false) -> bool:
	if (is_instance_valid(_box) and _box.is_open()) or is_guiding():
		return true
	if _paused_by_other():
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
	return not ignore_lock and p != null and p.get("cinematic_lock") == true


func _process(delta: float) -> void:
	_toast_clock += delta
	# Cổng Rễ (RegionTravel) đổi màn bằng cách gán thẳng `current_scene` – SceneTree KHÔNG phát `scene_changed`
	# → tự phát hiện, không thì vào màn boss từ map rừng lời thoại tắt hết (is_active() false: _scene vẫn là map cũ)
	var cs := get_tree().current_scene
	if cs != null and cs != _scene:
		_on_scene_changed()
	if not _toast_queue.is_empty() and is_instance_valid(_box) and not _box.is_open() and not _paused_by_other() \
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
	if not _queue.is_empty() and not _busy() and _guide_ok(str(_queue[0])):
		var id: String = _queue.pop_front()
		if lines.has(id):
			_open(id, lines[id])
		return
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p == null:
		return
	for i in triggers.size():
		var tr: Dictionary = triggers[i]
		var on := str(tr.get("on", ""))
		if on != "near" and on != "enemy" and on != "ready":
			continue
		if not _scene_ok(tr):
			continue
		if _fired.has(i):
			continue
		var id := str(tr.get("id", ""))
		if bool((lines.get(id, {}) as Dictionary).get("once", true)) and seen(id):
			_fired[i] = true
			continue
		if not _guide_ok(id):
			continue
		if tr.has("needs") and not seen(str(tr["needs"])):
			continue
		var r := float(tr.get("r", 6.0))
		if on == "ready":
			if _skill_ready(p, str(tr.get("skill", ""))):   # cả lúc đang đánh trong đấu trường – chỗ Nộ hay đầy nhất
				_fired[i] = true
				_open(id, lines[id])
				return
			continue
		if on == "near" and _near(p.global_position, tr, r):
			_fired[i] = true
			start(id)
		elif on == "enemy" and _enemy_near(p.global_position, str(tr.get("class", "")), r, str(tr.get("state", ""))):
			if tr.has("state") and _busy():   # đúng lúc mới có nghĩa – bận thì chờ lần báo đòn sau
				continue
			_fired[i] = true
			start(id)


## Bước hướng dẫn chỉ mở lúc Foxy đứng trên đất – đang ở trên không thì nút vừa bấm (chém, nhảy) không ra gì
func _guide_ok(id: String) -> bool:
	if str((lines.get(id, {}) as Dictionary).get("mode", "")) != "guide":
		return true
	var p := get_tree().get_first_node_in_group(&"player") as CharacterBody3D
	return p == null or p.is_on_floor()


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


func _enemy_near(pp: Vector3, cls: String, r: float, state := "") -> bool:
	for e in get_tree().get_nodes_in_group(&"enemy"):
		var n := e as Node3D
		if n == null or not n.is_visible_in_tree():
			continue
		if state == "windup" and not (n.has_method("is_winding_up") and bool(n.call("is_winding_up"))):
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
