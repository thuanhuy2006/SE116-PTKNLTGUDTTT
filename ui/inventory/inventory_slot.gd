@tool
class_name InventorySlot
extends Button

## Ô nguyên liệu phẳng trong lưới 4×4 của Inventory UI (138 × 138 px; 4 × 138 + 3 × 16 = 600 px).
## Cây node được tác giả hoàn toàn trong `inventory_slot.tscn`: nền phẳng, viền dập chìm,
## biểu tượng WebP, 8 mảnh góc vuông chọn ô và nhãn số lượng tránh va chạm góc.
## THỤ ĐỘNG: không autoload, không input, không signal nghiệp vụ, không `func _draw`, không `load`.

@export var material_icons: Dictionary = {}

@export var normal_style: StyleBoxFlat:
	set(v):
		normal_style = v
		_apply_styles()

@export var hover_style: StyleBoxFlat:
	set(v):
		hover_style = v
		_apply_styles()

@export var active_style: StyleBoxFlat:
	set(v):
		active_style = v
		_apply_styles()

@export var icon_texture: Texture2D:
	set(v):
		icon_texture = v
		_apply_preview()

@export var quantity_text: String = "":
	set(v):
		quantity_text = v
		_apply_preview()

@export var selected: bool = false:
	set(v):
		selected = v
		_apply_styles()
		_apply_selection()

var item_data: Dictionary = {}

@onready var _icon: TextureRect = $Icon
@onready var _brackets: Control = $SelectionBrackets
@onready var _qty_badge: PanelContainer = $QuantityBadge
@onready var _qty_label: Label = $QuantityBadge/QuantityLabel


func _ready() -> void:
	_apply_styles()
	_apply_selection()
	_apply_preview()


func _apply_styles() -> void:
	if not is_node_ready():
		return
	var base := active_style if selected else normal_style
	var hov := active_style if selected else hover_style
	if base != null:
		add_theme_stylebox_override(&"normal", base)
	if hov != null:
		add_theme_stylebox_override(&"hover", hov)
	if active_style != null:
		add_theme_stylebox_override(&"pressed", active_style)
	if normal_style != null:
		add_theme_stylebox_override(&"disabled", normal_style)


func _apply_selection() -> void:
	if _brackets != null:
		_brackets.visible = selected


func _apply_preview() -> void:
	if not is_node_ready():
		return
	var show_qty := quantity_text != ""
	if _icon != null:
		_icon.texture = icon_texture
		_icon.visible = icon_texture != null
	if _qty_label != null:
		_qty_label.text = quantity_text
		_qty_label.visible = show_qty
	if _qty_badge != null:
		_qty_badge.visible = show_qty


func set_item(data: Dictionary) -> void:
	item_data = data.duplicate()
	var count := int(item_data.get("count", 0))
	if not item_data.is_empty() and count > 0:
		var item_id := String(item_data.get("id", ""))
		var icon_type := String(item_data.get("icon_type", item_id))
		var tex: Texture2D = material_icons.get(item_id) as Texture2D
		if tex == null:
			tex = material_icons.get(icon_type) as Texture2D
		if tex == null and item_data.get("icon") is Texture2D:
			tex = item_data.get("icon") as Texture2D
		icon_texture = tex
		quantity_text = str(count)
	else:
		icon_texture = null
		quantity_text = ""


func set_selected(active: bool) -> void:
	selected = active


func is_selected() -> bool:
	return selected


func has_item() -> bool:
	return not item_data.is_empty() and int(item_data.get("count", 0)) > 0


func get_quantity_text() -> String:
	return _qty_label.text if (_qty_label != null and _qty_label.visible) else ""
