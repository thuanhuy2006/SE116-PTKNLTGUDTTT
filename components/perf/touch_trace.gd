extends Node

## Máy ghi điều khiển cảm ứng để tìm lỗi "bấm không ăn" trên máy thật. Bật bằng `?trace=1` trên URL bản web (GameManager
## thêm vào /root). Ghi từng mốc: ngón chạm / nhấc (toạ độ canvas), nút nào nhận, bước vật lý thấy `attack` vừa bấm,
## Foxy đổi trạng thái, mỗi nhát chém bắt đầu, máu Foxy / tổng máu quái quanh 25 m đổi. Đọc: `window.__trace` (mảng chuỗi).

const KEEP := 1500

var _lines: Array[String] = []
var _controls: Node
var _host: Node
var _last_state := ""
var _last_swing := -1
var _last_hp := -1
var _last_foes := -1


static func wanted() -> bool:
	if not OS.has_feature("web"):
		return false
	var v: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('trace') || ''", true)
	return str(v) == "1"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	JavaScriptBridge.eval("window.__trace=[]", true)


func _log(s: String) -> void:
	var line := "%d p%d %s" % [Time.get_ticks_msec(), Engine.get_physics_frames(), s]
	JavaScriptBridge.eval("window.__trace.push(%s);if(window.__trace.length>%d)window.__trace.shift()" % [JSON.stringify(line), KEEP], true)


func _input(event: InputEvent) -> void:
	var t := event as InputEventScreenTouch
	if t != null:
		_log("%s ngón%d (%.0f,%.0f)" % ["CHẠM" if t.pressed else "nhấc", t.index, t.position.x, t.position.y])


func _process(_delta: float) -> void:
	if _host == null or not is_instance_valid(_host):
		_host = get_tree().get_first_node_in_group(&"touch_host") if Engine.get_process_frames() % 15 == 0 else null
		if _host != null and _host.has_signal(&"button_changed"):
			_host.connect(&"button_changed", func(id: StringName, down: bool) -> void:
				_log("NÚT %s %s" % [id, "xuống" if down else "lên"]))
	if _controls == null or not is_instance_valid(_controls):
		_controls = get_tree().root.find_child("TouchControls", true, false) if Engine.get_process_frames() % 15 == 0 else null
		if _controls != null:
			_controls.connect(&"visibility_changed", func() -> void: _log("bộ nút hiện=%s" % _controls.visible))


func _physics_process(_delta: float) -> void:
	var sc := get_tree().current_scene
	var p: Node3D = sc.get("player") as Node3D if sc != null and "player" in sc else null
	if p == null or not is_instance_valid(p) or not p.is_inside_tree():
		return
	if Input.is_action_just_pressed("attack"):
		_log("bước vật lý thấy attack")
	var fsm: Object = p.get("fsm")
	var cur: Object = fsm.get("current_state") if fsm != null else null
	var st := str(cur.get("name")) if cur != null else ""
	if st != _last_state:
		_last_state = st
		_log("→ %s" % st)
	var swing := int(p.get("_passive_swing_seq"))
	if swing != _last_swing:
		_last_swing = swing
		_log("NHÁT #%d (%s)" % [swing, p.get("current_weapon")])
	var h := p.get_node_or_null("Health")
	var hp := int(h.get("hp")) if h != null and "hp" in h else -1
	var foes := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Node3D and (e as Node3D).global_position.distance_to(p.global_position) < 25.0 and "hp" in e:
			foes += maxi(0, int(e.get("hp")))
	if hp != _last_hp or foes != _last_foes:
		_last_hp = hp
		_last_foes = foes
		_log("máu Foxy %d · máu quái %d" % [hp, foes])
