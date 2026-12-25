class_name EndlessModalBase
extends Control

## Lớp nền cho các modal của Chế độ Vô Tận (Chọn Vũ khí, Chọn Lõi, Cửa hàng, Hồi sinh, Tổng kết) – TICKET-04.
## - Scene tác giả khung cố định: Dim, Center/Panel/Layout/{Title, Content}; nội dung động (thẻ vũ khí, Lõi,
##   ô Shop, ô Kho đồ…) dựng lúc chạy từ primary / secondary_action_button.tscn (giống ngoại lệ lưới của
##   Bản đồ thế giới – ADR 0006) vì số ô phụ thuộc trạng thái run.
## - open(): nhớ `get_tree().paused` + `Input.mouse_mode`, dừng game (nếu `pause_game`), hiện chuột.
##   close(): trả NGUYÊN trạng thái đã nhớ → không bao giờ kẹt pause / chuột khi đóng modal.
## - process_mode ALWAYS để vẫn bấm được khi cây đang dừng.

signal closed

const PRIMARY_BUTTON := preload("res://ui/components/primary_action_button.tscn")
const SECONDARY_BUTTON := preload("res://ui/components/secondary_action_button.tscn")
const TEXT_COLOR := Color(0.98, 0.95, 0.88)
const ACCENT_COLOR := Color(0.91, 0.75, 0.48)
const RARITY_COLORS: Array[Color] = [Color(0.92, 0.92, 0.92), Color(0.45, 0.72, 1.0), Color(0.78, 0.5, 1.0), Color(1.0, 0.8, 0.25)]
const RARITY_NAMES: Array[String] = ["Thường", "Hiếm", "Sử Thi", "Huyền Thoại"]
const WEAPON_NAMES := {&"Sword": "Kiếm", &"Fan": "Quạt", &"Gun": "Súng", &"Hammer": "Búa"}

@export var pause_game: bool = true

@onready var title_label: Label = %Title
@onready var content: VBoxContainer = %Content

var is_open: bool = false
var _prev_paused: bool = false
var _prev_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()


func open() -> void:
	if is_open:
		refresh()
		return
	is_open = true
	_prev_paused = get_tree().paused
	_prev_mouse = Input.mouse_mode
	if pause_game:
		get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	refresh()
	_focus_first.call_deferred()


func close() -> void:
	if not is_open:
		return
	is_open = false
	hide()
	if is_inside_tree():
		get_tree().paused = _prev_paused
	Input.mouse_mode = _prev_mouse
	closed.emit()


## Modal bị gỡ khỏi cây khi đang mở (đổi scene / giải phóng Đấu trường): vẫn trả lại pause / chuột.
func _exit_tree() -> void:
	if is_open:
		is_open = false
		get_tree().paused = _prev_paused
		Input.mouse_mode = _prev_mouse


## Dựng lại nội dung theo trạng thái run (lớp con ghi đè).
func refresh() -> void:
	pass


func _focus_first() -> void:
	for b in find_children("*", "BaseButton", true, false):
		var btn := b as BaseButton
		if btn.is_visible_in_tree() and not btn.disabled:
			btn.grab_focus()
			return


# --- Tiện ích dựng nội dung ---------------------------------------------------------

## Gỡ mọi con của `node` (gỡ khỏi cây ngay, giải phóng sau – an toàn khi đang trong callback của nút).
func clear_children(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


func make_button(text: String, primary: bool = false, min_size: Vector2 = Vector2(220, 46), font_size: int = 20) -> Button:
	var b: Button = (PRIMARY_BUTTON if primary else SECONDARY_BUTTON).instantiate()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override(&"font_size", font_size)
	return b


func make_label(text: String, font_size: int = 20, color: Color = TEXT_COLOR, center: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override(&"outline_size", 4)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func make_row(separation: int = 12) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override(&"separation", separation)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	return r


static func weapon_name(w: Variant) -> String:
	return String(WEAPON_NAMES.get(StringName(String(w)), String(w)))


func erm() -> Node:
	return get_tree().root.get_node_or_null("EndlessRunManager") if is_inside_tree() else null
