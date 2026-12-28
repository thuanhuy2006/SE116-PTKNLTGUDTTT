extends CanvasLayer

## SỐ SÁT THƯƠNG / HỒI MÁU / CHỮ NỔI vẽ trên màn hình (12/2026) – thay cho Label3D cũ (camera xa nên chữ 3D bị bé, màu
## chìm trên nền sáng). Mỗi con số bám theo điểm thế giới (`unproject_position`), bật to rồi thu lại, bay lên, mờ dần.
## Cỡ chữ cố định theo pixel (không phụ thuộc khoảng cách camera), viền tối dày + bóng đổ.
## Gộp số: cùng `merge_key` (ForestEnemy: id quái × loại số) trong `MERGE_WINDOW` s thì cộng dồn vào con số đang hiện
## (Súng / lốc Quạt đánh liên tục → một số lớn dần thay vì hàng chục số nhỏ).
## Dùng: `DamageNumbers.of(get_tree()).pop(world_pos, value, "", color, size, key)` / `.text(world_pos, "LỘ DIỆN!", color, size)`.

## Kiểu số (12/2026): chữ đậm hơi nghiêng viền mực; `suffix` "!" = đòn mạnh (không hiện dấu) (chí mạng, điểm yếu, thưởng cơ chế) → to hơn, tia lửa
## sau số, nảy mạnh; `icon` = hình nhỏ trước số (khiên: bị chặn / vào khiên) thay cho chữ.

const HudText := preload("res://ui/hud/hud_text.gd")
const BURST := preload("res://assets/ui/hud/burst.png")
const BIG_SCALE := 1.25
const MERGE_WINDOW := 0.45
const LIFE := 0.95
const NODE_NAME := "DamageNumbers"
const MAX_POOL := 24

## Đòn đang tính là chí mạng (EndlessCombatModifier đặt quanh lúc quái nhận sát thương) → ForestEnemy hiện số kiểu đòn mạnh
static var crit := false

var _entries: Array = []     # {label, world, value, prefix, suffix, key, age, size}
var _by_key := {}
var _pool: Array[Label] = []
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
	visible = false
	set_process(false)


## Số (sát thương / hồi máu). `prefix` ví dụ "+", `suffix` ví dụ " CHẶN". `key` 0 = không gộp.
func pop(world: Vector3, value: float, prefix: String, col: Color, size: int, key: int = 0, suffix := "", icon: Texture2D = null) -> void:
	if key != 0 and _by_key.has(key):
		var e: Dictionary = _by_key[key]
		if is_instance_valid(e.label) and float(e.age) < MERGE_WINDOW + 0.25:
			e.value = float(e.value) + value
			e.world = world
			e.age = 0.0
			var lbl := e.label as Label
			lbl.text = "%s%d%s" % [e.prefix, roundi(e.value), e.suffix]
			lbl.size = lbl.get_minimum_size()
			lbl.pivot_offset = lbl.size * 0.5
			lbl.scale = Vector2.ONE * 1.25
			_fit(lbl)
			return
	var big := suffix == "!"
	if big:
		suffix = ""
	var l := _acquire_label("%s%d%s" % [prefix, roundi(value), suffix], col, size, big, icon)
	var entry := {"label": l, "world": world, "value": value, "prefix": prefix, "suffix": suffix, "key": key,
		"age": 0.0, "jx": randf_range(-18.0, 18.0)}
	_entries.append(entry)
	if key != 0:
		_by_key[key] = entry
	visible = true
	set_process(true)


## Chữ nổi (LỘ DIỆN!, VỠ KHIÊN!, PHẢN!…)
## `big`: dấu hiệu quan trọng (CHOÁNG!) – to, tia lóe phía sau, giữ dấu "!"
func text(world: Vector3, msg: String, col: Color, size := 20, big := false) -> void:
	var l := _acquire_label(msg if big else msg.trim_suffix("!"), col, size + 2, big)
	_entries.append({"label": l, "world": world, "value": 0.0, "prefix": "", "suffix": "", "key": 0, "age": 0.0, "jx": 0.0})
	visible = true
	set_process(true)


func _acquire_label(t: String, col: Color, size: int, big := false, icon: Texture2D = null) -> Label:
	var l: Label = null
	while not _pool.is_empty():
		var cand: Label = _pool.pop_back()
		if is_instance_valid(cand):
			l = cand
			break
	if l == null:
		l = Label.new()
		var ls := LabelSettings.new()
		ls.font = HudText.slant()
		ls.outline_color = HudText.INK
		ls.shadow_size = 3
		ls.shadow_color = Color(0, 0, 0, 0.4)
		ls.shadow_offset = Vector2(1, 3)
		l.label_settings = ls
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		var b := TextureRect.new()
		b.name = "Burst"
		b.texture = BURST
		b.show_behind_parent = true
		var ic := TextureRect.new()
		ic.name = "Icon"
		for r: TextureRect in [b, ic]:
			r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.add_child(r)
	var cfg := l.label_settings
	cfg.font_size = roundi(size * BIG_SCALE) if big else size
	cfg.font_color = col
	cfg.outline_size = maxi(7, roundi(cfg.font_size * 0.36))
	l.text = t
	l.size = l.get_minimum_size()
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2.ONE * (1.9 if big else 1.35)
	(l.get_node("Burst") as TextureRect).visible = big
	(l.get_node("Icon") as TextureRect).texture = icon
	(l.get_node("Icon") as TextureRect).visible = icon != null
	_fit(l)
	l.modulate.a = 1.0
	l.visible = false
	return l


## Tia sau số và hình trước số theo cỡ chữ hiện tại
func _fit(l: Label) -> void:
	var fs := float(l.label_settings.font_size)
	var b := l.get_node("Burst") as TextureRect
	b.size = Vector2(maxf(l.size.x * 1.35, fs * 2.3), fs * 2.0)
	b.position = (l.size - b.size) * 0.5
	var ic := l.get_node("Icon") as TextureRect
	ic.size = Vector2.ONE * fs
	ic.position = Vector2(-fs - 1.0, (l.size.y - fs) * 0.5)


func _release_label(l: Label) -> void:
	if not is_instance_valid(l):
		return
	l.visible = false
	if _pool.size() < MAX_POOL:
		_pool.append(l)
	else:
		l.queue_free()


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	for i in range(_entries.size() - 1, -1, -1):
		var e: Dictionary = _entries[i]
		var l: Label = e.label
		e.age = float(e.age) + delta
		if not is_instance_valid(l) or float(e.age) >= LIFE:
			_release_label(l)
			_entries.remove_at(i)
			if int(e.key) != 0 and is_same(_by_key.get(int(e.key)), e):
				_by_key.erase(int(e.key))
			continue
		if cam == null or cam.is_position_behind(e.world):
			l.visible = false
			continue
		var t := float(e.age)
		var sp := cam.unproject_position(e.world)
		var rise := 48.0 * (1.0 - pow(1.0 - minf(t / LIFE, 1.0), 2.0))
		l.position = sp - l.size * 0.5 + Vector2(float(e.jx), -rise)
		l.scale = l.scale.lerp(Vector2.ONE, minf(delta * 14.0, 1.0))
		l.modulate.a = 1.0 if t < LIFE - 0.3 else clampf((LIFE - t) / 0.3, 0.0, 1.0)
		l.visible = true
	if _entries.is_empty():
		visible = false
		set_process(false)
