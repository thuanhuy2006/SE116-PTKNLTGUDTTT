@tool
class_name DamageNumbers
extends Control

## Số sát thương / hồi máu / chữ nổi thụ động (dựng sẵn 24 slot trong damage_numbers.tscn):
## không tự nạp vào /root, không đọc camera, không đọc viewport, không sinh node động, không nạp tài nguyên bằng script.
## HudHost chuyển tọa độ 3D sang màn hình qua camera và đẩy xuống bằng pop_screen / text_screen
## / set_entry_screen_pos; kích thước viewport do GameHud/HudHost đẩy qua apply_viewport_size.

const BIG_SCALE := 1.25
const MERGE_WINDOW := 0.45
const LIFE := 0.95

## Cờ tạm xác định đòn chí mạng (EndlessCombatModifier đặt quanh lúc gây sát thương).
static var crit := false

@export var rise_height_ratio: float = 0.074074
@export var reference_height: float = 648.0

var _viewport_size := Vector2(1152.0, 648.0)
var _entries: Array = []
var _by_key := {}
var _pool: Array[Label] = []
var _next_entry_id := 1


func _ready() -> void:
	_pool.clear()
	for ch in get_children():
		if ch is Label:
			var lbl := ch as Label
			if lbl.label_settings != null:
				lbl.label_settings = lbl.label_settings.duplicate() as LabelSettings
			lbl.visible = false
			_pool.append(lbl)
	if Engine.is_editor_hint():
		set_process(false)
	else:
		visible = false
		set_process(false)


## Nhận kích thước viewport từ chủ sở hữu (tuân thủ ADR 0009).
func apply_viewport_size(vp: Vector2) -> void:
	if vp.x <= 0.0 or vp.y <= 0.0:
		return
	_viewport_size = vp
	if is_equal_approx(anchor_left, anchor_right) and is_equal_approx(anchor_top, anchor_bottom):
		size = vp


## Hiện (hoặc cộng dồn theo key) một con số tại tọa độ màn hình; trả về entry_id để host cập nhật vị trí.
func pop_screen(
	screen_pos: Vector2,
	in_front: bool,
	value: float,
	prefix: String,
	col: Color,
	base_size: int,
	key: int = 0,
	suffix := "",
	icon: Texture2D = null
) -> int:
	if key != 0 and _by_key.has(key):
		var existing: Dictionary = _by_key[key]
		if float(existing["age"]) < MERGE_WINDOW + 0.25:
			existing["value"] = float(existing["value"]) + value
			existing["screen_pos"] = screen_pos
			existing["in_front"] = in_front
			existing["age"] = 0.0
			var lbl := existing["label"] as Label
			lbl.text = "%s%d%s" % [existing["prefix"], roundi(float(existing["value"])), existing["suffix"]]
			lbl.size = lbl.get_minimum_size()
			lbl.pivot_offset = lbl.size * 0.5
			lbl.scale = Vector2.ONE * 1.25
			_fit(lbl)
			return int(existing["id"])
	var big := suffix == "!"
	if big:
		suffix = ""
	var scaled_size := maxi(8, roundi(float(base_size) * (_viewport_size.y / maxf(reference_height, 1.0))))
	var lbl_new := _acquire_label("%s%d%s" % [prefix, roundi(value), suffix], col, scaled_size, big, icon)
	if lbl_new == null:
		return -1
	var entry_id := _next_entry_id
	_next_entry_id += 1
	var entry := {
		"id": entry_id,
		"label": lbl_new,
		"screen_pos": screen_pos,
		"in_front": in_front,
		"value": value,
		"prefix": prefix,
		"suffix": suffix,
		"key": key,
		"age": 0.0,
		"jx": randf_range(-18.0, 18.0) * (_viewport_size.y / maxf(reference_height, 1.0)),
	}
	_entries.append(entry)
	if key != 0:
		_by_key[key] = entry
	visible = true
	set_process(true)
	return entry_id


## Hiện một dòng chữ nổi tại tọa độ màn hình; trả về entry_id để host cập nhật vị trí.
## `big`: dấu hiệu quan trọng (CHOÁNG!) – to, tia lóe phía sau, giữ dấu "!".
func text_screen(screen_pos: Vector2, in_front: bool, msg: String, col: Color, base_size := 20, big := false) -> int:
	var scaled_size := maxi(8, roundi(float(base_size + 2) * (_viewport_size.y / maxf(reference_height, 1.0))))
	var lbl := _acquire_label(msg if big else msg.trim_suffix("!"), col, scaled_size, big)
	if lbl == null:
		return -1
	var entry_id := _next_entry_id
	_next_entry_id += 1
	_entries.append({
		"id": entry_id,
		"label": lbl,
		"screen_pos": screen_pos,
		"in_front": in_front,
		"value": 0.0,
		"prefix": "",
		"suffix": "",
		"key": 0,
		"age": 0.0,
		"jx": 0.0,
	})
	visible = true
	set_process(true)
	return entry_id


## Cập nhật tọa độ màn hình mới cho một entry đang sống.
func set_entry_screen_pos(entry_id: int, screen_pos: Vector2, in_front: bool) -> void:
	for e: Dictionary in _entries:
		if int(e["id"]) == entry_id:
			e["screen_pos"] = screen_pos
			e["in_front"] = in_front
			return


## Danh sách mã entry đang hiển thị để host đồng bộ vị trí chiếu từ không gian 3D.
func active_entry_ids() -> Array[int]:
	var ids: Array[int] = []
	for e: Dictionary in _entries:
		ids.append(int(e["id"]))
	return ids


func has_active_entries() -> bool:
	return not _entries.is_empty()


## Xóa toàn bộ số đang hiện và trả slot về pool.
func clear_entries() -> void:
	for e: Dictionary in _entries:
		_release_label(e["label"] as Label)
	_entries.clear()
	_by_key.clear()
	visible = false
	set_process(false)


func _acquire_label(t: String, col: Color, font_px: int, big := false, icon: Texture2D = null) -> Label:
	var l: Label = null
	if not _pool.is_empty():
		l = _pool.pop_back()
	elif not _entries.is_empty():
		var oldest: Dictionary = _entries.pop_front()
		if int(oldest["key"]) != 0 and is_same(_by_key.get(int(oldest["key"])), oldest):
			_by_key.erase(int(oldest["key"]))
		l = oldest["label"] as Label
	if l == null:
		return null
	var cfg := l.label_settings
	cfg.font_size = roundi(float(font_px) * BIG_SCALE) if big else font_px
	cfg.font_color = col
	cfg.outline_size = maxi(5, roundi(float(cfg.font_size) * 0.36))
	l.text = t
	l.size = l.get_minimum_size()
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2.ONE * (1.9 if big else 1.35)
	var burst := l.get_node("Burst") as TextureRect
	var ic := l.get_node("Icon") as TextureRect
	burst.visible = big
	ic.texture = icon
	ic.visible = icon != null
	_fit(l)
	l.modulate.a = 1.0
	l.visible = false
	return l


func _fit(l: Label) -> void:
	var fs := float(l.label_settings.font_size)
	var b := l.get_node("Burst") as TextureRect
	b.size = Vector2(maxf(l.size.x * 1.35, fs * 2.3), fs * 2.0)
	b.position = (l.size - b.size) * 0.5
	var ic := l.get_node("Icon") as TextureRect
	ic.size = Vector2.ONE * fs
	ic.position = Vector2(-fs - 1.0, (l.size.y - fs) * 0.5)


func _release_label(l: Label) -> void:
	if l == null:
		return
	l.visible = false
	if not _pool.has(l):
		_pool.append(l)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var rise_max := rise_height_ratio * _viewport_size.y
	for i in range(_entries.size() - 1, -1, -1):
		var e: Dictionary = _entries[i]
		var l: Label = e["label"] as Label
		e["age"] = float(e["age"]) + delta
		if float(e["age"]) >= LIFE:
			_release_label(l)
			_entries.remove_at(i)
			if int(e["key"]) != 0 and is_same(_by_key.get(int(e["key"])), e):
				_by_key.erase(int(e["key"]))
			continue
		if not bool(e["in_front"]):
			l.visible = false
			continue
		var t := float(e["age"])
		var sp: Vector2 = e["screen_pos"]
		var rise := rise_max * (1.0 - pow(1.0 - minf(t / LIFE, 1.0), 2.0))
		l.position = sp - l.size * 0.5 + Vector2(float(e["jx"]), -rise)
		l.scale = l.scale.lerp(Vector2.ONE, minf(delta * 14.0, 1.0))
		l.modulate.a = 1.0 if t < LIFE - 0.3 else clampf((LIFE - t) / 0.3, 0.0, 1.0)
		l.visible = true
	if _entries.is_empty():
		visible = false
		set_process(false)
