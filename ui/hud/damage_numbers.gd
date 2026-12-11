extends CanvasLayer

## SỐ SÁT THƯƠNG / HỒI MÁU / CHỮ NỔI vẽ trên màn hình (12/2026) – thay cho Label3D cũ (camera xa nên chữ 3D bị bé, màu
## chìm trên nền sáng). Mỗi con số bám theo điểm thế giới (`unproject_position`), bật to rồi thu lại, bay lên, mờ dần.
## Cỡ chữ cố định theo pixel (không phụ thuộc khoảng cách camera), viền tối dày + bóng đổ.
## Gộp số: cùng `merge_key` (ForestEnemy: id quái × loại số) trong `MERGE_WINDOW` s thì cộng dồn vào con số đang hiện
## (Súng / lốc Quạt đánh liên tục → một số lớn dần thay vì hàng chục số nhỏ).
## Dùng: `DamageNumbers.of(get_tree()).pop(world_pos, value, "", color, size, key)` / `.text(world_pos, "LỘ DIỆN!", color, size)`.

const MERGE_WINDOW := 0.45
const LIFE := 0.95
const NODE_NAME := "DamageNumbers"

var _entries: Array = []     # {label, world, value, prefix, suffix, key, age, size}
var _by_key := {}
static var _cur: Node = null   # lớp đang dùng – vào cây ở cuối khung (call_deferred) nên nhiều đòn trong khung đầu không tạo thừa lớp


## Lấy (tạo nếu chưa có) lớp số dưới /root
static func of(tree: SceneTree) -> Node:
	if tree == null:
		return null
	var n: Node = _cur if is_instance_valid(_cur) and not _cur.is_queued_for_deletion() else tree.root.get_node_or_null(NODE_NAME)
	if n == null:
		n = load("res://ui/hud/damage_numbers.gd").new()
		n.name = NODE_NAME
		tree.root.add_child.call_deferred(n)
		_cur = n
	return n


func _init() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS


## Số (sát thương / hồi máu). `prefix` ví dụ "+", `suffix` ví dụ " CHẶN". `key` 0 = không gộp.
func pop(world: Vector3, value: float, prefix: String, col: Color, size: int, key: int = 0, suffix := "") -> void:
	if key != 0 and _by_key.has(key):
		var e: Dictionary = _by_key[key]
		if is_instance_valid(e.label) and float(e.age) < MERGE_WINDOW + 0.25:
			e.value = float(e.value) + value
			e.world = world
			e.age = 0.0
			e.label.text = "%s%d%s" % [e.prefix, roundi(e.value), e.suffix]
			e.label.scale = Vector2.ONE * 1.25
			return
	var l := _make_label("%s%d%s" % [prefix, roundi(value), suffix], col, size)
	var entry := {"label": l, "world": world, "value": value, "prefix": prefix, "suffix": suffix, "key": key,
		"age": 0.0, "jx": randf_range(-18.0, 18.0)}
	_entries.append(entry)
	if key != 0:
		_by_key[key] = entry


## Chữ nổi (LỘ DIỆN!, VỠ KHIÊN!, PHẢN!…)
func text(world: Vector3, msg: String, col: Color, size := 20) -> void:
	var l := _make_label(msg, col, size)
	_entries.append({"label": l, "world": world, "value": 0.0, "prefix": "", "suffix": "", "key": 0, "age": 0.0, "jx": 0.0})


func _make_label(t: String, col: Color, size: int) -> Label:
	var l := Label.new()
	l.text = t
	var ls := LabelSettings.new()
	ls.font_size = size
	ls.font_color = col
	ls.outline_size = maxi(4, size / 4)
	ls.outline_color = Color(0.06, 0.03, 0.02, 0.95)
	ls.shadow_size = 2
	ls.shadow_color = Color(0, 0, 0, 0.45)
	ls.shadow_offset = Vector2(1, 2)
	l.label_settings = ls
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.scale = Vector2.ONE * 1.3
	l.visible = false
	add_child(l)
	return l


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	for e in _entries.duplicate():
		var l: Label = e.label
		e.age = float(e.age) + delta
		if not is_instance_valid(l) or float(e.age) >= LIFE:
			if is_instance_valid(l):
				l.queue_free()
			_entries.erase(e)
			if int(e.key) != 0 and is_same(_by_key.get(int(e.key)), e):
				_by_key.erase(int(e.key))
			continue
		if cam == null or cam.is_position_behind(e.world):
			l.visible = false
			continue
		var t := float(e.age)
		var sp := cam.unproject_position(e.world)
		var rise := 48.0 * (1.0 - pow(1.0 - minf(t / LIFE, 1.0), 2.0))
		l.size = l.get_minimum_size()
		l.pivot_offset = l.size * 0.5
		l.position = sp - l.size * 0.5 + Vector2(float(e.jx), -rise)
		l.scale = l.scale.lerp(Vector2.ONE, minf(delta * 14.0, 1.0))
		l.modulate.a = 1.0 if t < LIFE - 0.3 else clampf((LIFE - t) / 0.3, 0.0, 1.0)
		l.visible = true
