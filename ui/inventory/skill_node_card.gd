@tool
class_name SkillNodeCard
extends Button

## Thẻ kỹ năng dùng chung cho 5 ô trên cây (196 × 172) và ô ảnh lớn bên trang phải (260 × 260, `icon_only`).
## Cây node tác giả sẵn trong `skill_node_card.tscn`, gồm quầng sáng, khung viền, ảnh WebP 256×256,
## ổ khóa SVG (`icon-lock.svg`), huy hiệu dấu tích xanh đã học và lớp nháy mở khóa.
## THỤ ĐỘNG: không autoload, không input, không signal nghiệp vụ, không `func _draw`, không `load`.

const SQUARE_PX := 116.0
const AURA_ALPHA := 0.55
const AURA_ALPHA_BIG := 0.85
const AURA_LUMA := 0.7
const AURA_SIZE := 16
const AURA_SIZE_BIG := 26
const COLOR_SQ_DARK := Color(0.168627, 0.133333, 0.098039, 1.0)
const COLOR_SQ_LOCKED := Color(0.227451, 0.2, 0.168627, 1.0)
const COLOR_BORDER_LOCKED := Color(0.117647, 0.094118, 0.070588, 1.0)

@export var node_id: String = ""

@export var icon_only: bool = false:
	set(v):
		icon_only = v
		_apply_layout()
		_apply_visuals()

@export var skill_name: String = "Tam Liên Trảm":
	set(v):
		skill_name = v
		_apply_text()

@export var skill_kind: String = "Tấn công thường":
	set(v):
		skill_kind = v
		_apply_text()

@export var icon_texture: Texture2D:
	set(v):
		icon_texture = v
		_apply_visuals()

@export var glow_color: Color = Color(0.94902, 0.662745, 0.231373, 1.0):
	set(v):
		glow_color = v
		_apply_visuals()

@export var owned: bool = false:
	set(v):
		owned = v
		_apply_visuals()

@export var reachable: bool = false:
	set(v):
		reachable = v
		_apply_visuals()

@export var affordable: bool = false:
	set(v):
		affordable = v
		_apply_visuals()

@export var selected: bool = false:
	set(v):
		selected = v
		_apply_visuals()

@onready var _sq_root: Control = $SquareRoot
@onready var _aura_panel: Panel = $SquareRoot/AuraPanel
@onready var _sel_ring: Panel = $SquareRoot/SelectionRing
@onready var _icon_frame: Panel = $SquareRoot/IconFrame
@onready var _inner_glow: TextureRect = $SquareRoot/IconFrame/InnerGlow
@onready var _icon_rect: TextureRect = $SquareRoot/IconFrame/IconTexture
@onready var _flash_overlay: ColorRect = $SquareRoot/IconFrame/FlashOverlay
@onready var _locked_dim: Panel = $SquareRoot/IconFrame/LockedDim
@onready var _lock_icon: TextureRect = $SquareRoot/IconFrame/LockIcon
@onready var _learned_badge: Panel = $SquareRoot/IconFrame/LearnedBadge
@onready var _name_label: Label = $NameLabel
@onready var _kind_label: Label = $KindLabel

var _flash_tween: Tween


func _ready() -> void:
	_apply_layout()
	_apply_text()
	_apply_visuals()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_apply_layout()


func learnable() -> bool:
	return reachable and affordable and not owned


func bright() -> bool:
	return owned or learnable()


func set_state(p_owned: bool, p_reachable: bool, p_affordable: bool, p_selected: bool, p_glow: Color, p_icon: Texture2D, p_name := "", p_kind := "") -> void:
	owned = p_owned
	reachable = p_reachable
	affordable = p_affordable
	selected = p_selected
	glow_color = p_glow
	icon_texture = p_icon
	if p_name != "":
		skill_name = p_name
	if p_kind != "":
		skill_kind = p_kind


func flash() -> void:
	if _flash_overlay == null:
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_overlay.color = Color(1.0, 0.95, 0.78, 0.72)
	_flash_tween = create_tween()
	_flash_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_flash_tween.tween_property(_flash_overlay, "color:a", 0.0, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _apply_layout() -> void:
	if not is_node_ready() or _sq_root == null:
		return
	if icon_only:
		_sq_root.position = Vector2.ZERO
		_sq_root.size = size
		if _icon_rect != null:
			_icon_rect.offset_left = 12.0
			_icon_rect.offset_top = 12.0
			_icon_rect.offset_right = -12.0
			_icon_rect.offset_bottom = -12.0
		if _learned_badge != null:
			_learned_badge.offset_left = 8.0
			_learned_badge.offset_top = -46.0
			_learned_badge.offset_right = 46.0
			_learned_badge.offset_bottom = -8.0
			_learned_badge.pivot_offset = Vector2(0.0, 38.0)
			_learned_badge.scale = Vector2(1.0, 1.0)
			var cs := _learned_badge.get_node_or_null("CheckShort") as ColorRect
			var cl := _learned_badge.get_node_or_null("CheckLong") as ColorRect
			if cs != null:
				cs.position = Vector2(9.0, 19.0)
				cs.size = Vector2(10.0, 4.0)
			if cl != null:
				cl.position = Vector2(14.5, 24.5)
				cl.size = Vector2(18.0, 4.0)
	else:
		var sx := (size.x - SQUARE_PX) * 0.5
		_sq_root.position = Vector2(sx, 0.0)
		_sq_root.size = Vector2(SQUARE_PX, SQUARE_PX)
		if _icon_rect != null:
			_icon_rect.offset_left = 8.0
			_icon_rect.offset_top = 8.0
			_icon_rect.offset_right = -8.0
			_icon_rect.offset_bottom = -8.0
		if _learned_badge != null:
			_learned_badge.offset_left = 4.0
			_learned_badge.offset_top = -32.0
			_learned_badge.offset_right = 32.0
			_learned_badge.offset_bottom = -4.0
			var cs := _learned_badge.get_node_or_null("CheckShort") as ColorRect
			var cl := _learned_badge.get_node_or_null("CheckLong") as ColorRect
			if cs != null:
				cs.position = Vector2(7.0, 14.0)
				cs.size = Vector2(7.5, 3.0)
			if cl != null:
				cl.position = Vector2(11.0, 18.0)
				cl.size = Vector2(13.0, 3.0)
	if _name_label != null:
		_name_label.visible = not icon_only
	if _kind_label != null:
		_kind_label.visible = not icon_only


func _apply_text() -> void:
	if not is_node_ready():
		return
	if _name_label != null:
		_name_label.text = skill_name
		var f := _name_label.get_theme_font(&"font")
		var nfs := 18
		if f != null and skill_name != "":
			while nfs > 14 and f.get_string_size(skill_name, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > 186.0:
				nfs -= 1
		_name_label.add_theme_font_size_override(&"font_size", nfs)
	if _kind_label != null:
		_kind_label.text = skill_kind


func _apply_visuals() -> void:
	if not is_node_ready():
		return
	var lit := bright()
	var k := maxf(1.0, (_sq_root.size.x / SQUARE_PX) if _sq_root != null else 1.0)
	if _aura_panel != null:
		_aura_panel.visible = lit
		var aura_sb := _aura_panel.get_theme_stylebox(&"panel") as StyleBoxFlat
		if aura_sb != null:
			var a := (AURA_ALPHA_BIG if icon_only else AURA_ALPHA) * clampf(AURA_LUMA / maxf(glow_color.get_luminance(), 0.05), 0.6, 1.6)
			aura_sb.shadow_color = Color(glow_color.lightened(0.15), minf(a, 1.0))
			aura_sb.shadow_size = AURA_SIZE_BIG if icon_only else AURA_SIZE
			aura_sb.set_corner_radius_all(int(14.0 * k))
	if _sel_ring != null:
		_sel_ring.visible = selected and not icon_only
	if _icon_frame != null:
		var frame_sb := _icon_frame.get_theme_stylebox(&"panel") as StyleBoxFlat
		if frame_sb != null:
			frame_sb.bg_color = COLOR_SQ_DARK if lit else COLOR_SQ_LOCKED
			frame_sb.border_color = glow_color.lightened(0.25) if lit else COLOR_BORDER_LOCKED
			frame_sb.set_border_width_all(maxi(2, roundi(3.0 * k)) if lit else 2)
			frame_sb.set_corner_radius_all(int(12.0 * k))
	if _inner_glow != null:
		_inner_glow.visible = lit
		_inner_glow.self_modulate = Color(glow_color.r, glow_color.g, glow_color.b, 0.42)
	if _icon_rect != null:
		_icon_rect.texture = icon_texture
		_icon_rect.self_modulate = Color.WHITE if lit else Color(0.55, 0.52, 0.48, 0.62)
	if _locked_dim != null:
		_locked_dim.visible = not lit
	if _lock_icon != null:
		_lock_icon.visible = not lit
	if _learned_badge != null:
		_learned_badge.visible = owned
