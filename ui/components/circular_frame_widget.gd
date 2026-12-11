@tool
class_name CircularFrameWidget
extends Control

## Khung tròn tái sử dụng (avatar, chỉ báo ngày-đêm): lớp cắt lỗ mở hình tròn (ApertureClip
## bật CLIP_CHILDREN_ONLY) chứa đĩa màu dự phòng, ảnh tĩnh, đĩa xoay hai trạng thái và caption
## dự phòng; lớp khung trang trí (Frame) vẽ đè lên trên cùng.
## THỤ ĐỘNG: chỉ nhận dữ liệu qua export và hai hàm đặt đĩa xoay chung; không nhóm, không
## gameplay, không phát signal.
## Kích thước do chủ sở hữu đặt qua `diameter` (canvas units); các chỉ số bên trong (lỗ mở,
## bán kính bo tròn, tâm xoay, cỡ chữ caption) tự suy ra từ diameter — không đọc viewport.
## Đặc tả nguồn: ADR 0001 + ADR 0004 + ADR 0007.

## Thời lượng xoay nửa vòng giữa hai mặt của đĩa xoay (giây).
const DIAL_TURN_DURATION := 0.35
## Mặt nạ tròn bằng shader trên ảnh tĩnh (thay CLIP_CHILDREN_ONLY) – xem `shader_mask`
const CIRCLE_MASK_SHADER := preload("res://ui/components/circle_mask.gdshader")
## Khoảng lệch trục xoay dưới tâm lỗ mở theo tỷ lệ đường kính (96 / 256 = 0.375).
const DIAL_ORBIT_RATIO := 0.375

@export var diameter: float = 96.0:
	set(v):
		diameter = v
		_refresh()

## Ảnh khung trang trí vẽ đè trên cùng; null → nội dung chiếm trọn 1.0 × diameter.
@export var frame_texture: Texture2D = null:
	set(v):
		frame_texture = v
		_refresh()

## Tỷ lệ lỗ mở trong suốt của ảnh khung so với đường kính (vd 0.640625 hoặc 0.6875).
@export var aperture_ratio: float = 1.0:
	set(v):
		aperture_ratio = v
		_refresh()

## Phần tràn nhẹ dưới mép trong của khung để không hở khe giữa nội dung và viền khung.
@export var overbleed_ratio: float = 0.01:
	set(v):
		overbleed_ratio = v
		_refresh()

## Ảnh tĩnh tùy chọn; != null → Art hiện và ẩn đĩa dự phòng + caption; == null → dùng màu dự phòng.
@export var texture: Texture2D = null:
	set(v):
		texture = v
		_refresh()

## Màu đĩa dự phòng khi không có ảnh nội dung hoạt động.
@export var fallback_color: Color = Color.WHITE:
	set(v):
		fallback_color = v
		_refresh()

## Caption dự phòng (vd "Foxy"); rỗng hoặc đang có ảnh nội dung → ẩn.
@export var caption: String = "":
	set(v):
		caption = v
		_refresh()

@onready var _aperture_clip: Panel = $ApertureClip
@onready var _circle: Panel = $ApertureClip/Circle
@onready var _art: TextureRect = $ApertureClip/Art
@onready var _dial_pivot: Control = $ApertureClip/DialPivot
@onready var _dial_primary: TextureRect = $ApertureClip/DialPivot/DialPrimary
@onready var _dial_secondary: TextureRect = $ApertureClip/DialPivot/DialSecondary
@onready var _caption_label: Label = $ApertureClip/Caption
@onready var _frame: TextureRect = $Frame

## Cặp ảnh cho chế độ đĩa xoay hai mặt; cả hai null → dùng chế độ ảnh đơn / đĩa dự phòng.
var _dial_primary_texture: Texture2D = null
var _dial_secondary_texture: Texture2D = null
## Mặt đang chọn trên đĩa xoay: 0 = mặt chính (0 deg), 1 = mặt phụ (-180 deg).
var _dial_index := 0
## Tween xoay đang chạy (hủy gọn khi đổi chiều hoặc mất ảnh).
var _dial_tween: Tween = null
var _mask_mat: ShaderMaterial = null

## Cắt tròn ảnh tĩnh bằng shader mặt nạ thay cho CLIP_CHILDREN_ONLY (chủ sở hữu bật khi ở bố cục cảm ứng / điện thoại):
## clip_children buộc renderer Compatibility vẽ qua bộ đệm phụ mỗi khung – ~4 ms / khung trên điện thoại thử (12/2026).
## Không áp cho đĩa xoay (ảnh xoay quanh tâm khác – vẫn cần clip).
@export var shader_mask := false:
	set(v):
		if v == shader_mask:
			return
		shader_mask = v
		_refresh()


func _ready() -> void:
	_refresh()
	_snap_dial_to(_dial_index)


## Nạp cặp ảnh cho chế độ đĩa xoay hai mặt; truyền (null, null) để tắt chế độ đĩa xoay.
func set_dial_textures(primary: Texture2D, secondary: Texture2D) -> void:
	if _dial_primary_texture == primary and _dial_secondary_texture == secondary:
		return
	_dial_primary_texture = primary
	_dial_secondary_texture = secondary
	if not is_node_ready():
		return
	_apply_content()
	if not _has_both_dial_textures() or _dial_tween == null or not _dial_tween.is_running():
		_snap_dial_to(_dial_index)


## Chọn mặt hiển thị (0 hoặc 1); animate = true chỉ xoay ngược chiều kim đồng hồ khi cả hai
## ảnh đĩa đều khác null, mặt thực sự đổi và node đang nằm trong cây.
func set_dial_index(index: int, animate: bool = false) -> void:
	var clamped := 0 if index <= 0 else 1
	var changed := clamped != _dial_index
	_dial_index = clamped
	if not is_node_ready():
		return
	_apply_content()
	if _has_both_dial_textures():
		if animate and changed and is_inside_tree():
			_animate_dial_to(_dial_index)
		elif not animate:
			_snap_dial_to(_dial_index)
	else:
		_snap_dial_to(_dial_index)


func _refresh() -> void:
	if not is_node_ready():
		return # export setter có thể chạy trước _ready (giống GaugeWidget)
	custom_minimum_size = Vector2.ONE * diameter
	var inner_d := _inner_diameter()
	var inset := (diameter - inner_d) * 0.5
	var half_inner := inner_d * 0.5
	var orbit := DIAL_ORBIT_RATIO * diameter

	var cheap := shader_mask and not _is_dial_mode()
	_aperture_clip.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED if cheap else CanvasItem.CLIP_CHILDREN_ONLY
	if cheap and _mask_mat == null:
		_mask_mat = ShaderMaterial.new()
		_mask_mat.shader = CIRCLE_MASK_SHADER
	_art.material = _mask_mat if cheap else null
	_aperture_clip.position = Vector2(inset, inset)
	_aperture_clip.size = Vector2.ONE * inner_d

	_circle.position = Vector2.ZERO
	_circle.size = Vector2.ONE * inner_d
	_art.position = Vector2.ZERO
	_art.size = Vector2.ONE * inner_d
	_caption_label.position = Vector2.ZERO
	_caption_label.size = Vector2.ONE * inner_d

	_dial_pivot.position = Vector2(half_inner, half_inner + orbit)
	_dial_pivot.size = Vector2.ZERO
	_dial_pivot.pivot_offset = Vector2.ZERO
	_dial_primary.size = Vector2.ONE * inner_d
	_dial_primary.pivot_offset = Vector2.ONE * half_inner
	_dial_primary.position = Vector2(-half_inner, -orbit - half_inner)
	_dial_primary.rotation_degrees = 0.0
	_dial_secondary.size = Vector2.ONE * inner_d
	_dial_secondary.pivot_offset = Vector2.ONE * half_inner
	_dial_secondary.position = Vector2(-half_inner, orbit - half_inner)
	_dial_secondary.rotation_degrees = 180.0

	_frame.position = Vector2.ZERO
	_frame.size = Vector2.ONE * diameter
	_frame.texture = frame_texture
	_frame.visible = frame_texture != null

	_apply_aperture_and_circle_styles(inner_d)
	_apply_content()
	_caption_label.add_theme_font_size_override("font_size", maxi(1, roundi(diameter * 0.12)))


func _inner_diameter() -> float:
	if frame_texture == null:
		return diameter
	return diameter * clampf(aperture_ratio + overbleed_ratio, 0.0, 1.0)


func _is_dial_mode() -> bool:
	return _dial_primary_texture != null or _dial_secondary_texture != null


func _has_both_dial_textures() -> bool:
	return _dial_primary_texture != null and _dial_secondary_texture != null


func _active_dial_texture() -> Texture2D:
	return _dial_primary_texture if _dial_index == 0 else _dial_secondary_texture


func _target_dial_angle(index: int) -> float:
	return 0.0 if index == 0 else -180.0


func _make_round_style(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_right = radius
	style.corner_radius_bottom_left = radius
	return style


func _apply_aperture_and_circle_styles(inner_d: float) -> void:
	var radius := roundi(inner_d / 2.0)
	# Mặt nạ cắt tròn trắng đặc: CLIP_CHILDREN_ONLY ẩn bản thân Panel và chỉ giữ phần con nằm bên trong.
	# Không clip (shader_mask) thì Panel không được vẽ đĩa trắng → nền rỗng.
	if _aperture_clip.clip_children == CanvasItem.CLIP_CHILDREN_DISABLED:
		_aperture_clip.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	else:
		_aperture_clip.add_theme_stylebox_override("panel", _make_round_style(Color.WHITE, radius))
	_circle.add_theme_stylebox_override("panel", _make_round_style(fallback_color, radius))


func _apply_content() -> void:
	var has_active_texture := false
	if _is_dial_mode():
		var active_tex := _active_dial_texture()
		has_active_texture = active_tex != null
		_art.texture = null
		_art.visible = false
		_dial_primary.texture = _dial_primary_texture
		_dial_secondary.texture = _dial_secondary_texture
		if _has_both_dial_textures():
			_dial_primary.visible = true
			_dial_secondary.visible = true
			_dial_pivot.visible = true
		else:
			_kill_dial_tween()
			_dial_pivot.rotation_degrees = _target_dial_angle(_dial_index)
			_dial_primary.visible = _dial_index == 0 and _dial_primary_texture != null
			_dial_secondary.visible = _dial_index == 1 and _dial_secondary_texture != null
			_dial_pivot.visible = has_active_texture
	else:
		_kill_dial_tween()
		_dial_pivot.visible = false
		_dial_primary.texture = null
		_dial_secondary.texture = null
		has_active_texture = texture != null
		_art.texture = texture
		_art.visible = has_active_texture

	# Đĩa màu dự phòng chỉ hiện khi không có ảnh nội dung hoạt động (ADR 0007).
	_circle.visible = not has_active_texture
	_caption_label.text = caption
	_caption_label.visible = not has_active_texture and caption != ""


func _kill_dial_tween() -> void:
	if _dial_tween != null and is_instance_valid(_dial_tween):
		_dial_tween.kill()
	_dial_tween = null


func _snap_dial_to(index: int) -> void:
	_kill_dial_tween()
	_dial_pivot.rotation_degrees = _target_dial_angle(index)


func _animate_dial_to(index: int) -> void:
	_kill_dial_tween()
	# Chuẩn hóa góc hiện tại về (-360, 0] rồi luôn quét ngược chiều kim đồng hồ tới góc đích.
	var cur := fmod(_dial_pivot.rotation_degrees, 360.0)
	if cur > 0.0:
		cur -= 360.0
	_dial_pivot.rotation_degrees = cur

	var final_deg := _target_dial_angle(index)
	var target_deg := final_deg
	if index == 0:
		target_deg = -360.0 if cur < -0.001 else 0.0
	else:
		target_deg = -180.0 if cur > -180.001 else -540.0

	if absf(target_deg - cur) <= 0.001:
		_dial_pivot.rotation_degrees = final_deg
		return

	_dial_tween = create_tween()
	_dial_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_dial_tween.tween_property(_dial_pivot, "rotation_degrees", target_deg, DIAL_TURN_DURATION)
	_dial_tween.tween_callback(func() -> void:
		_dial_pivot.rotation_degrees = final_deg
		_dial_tween = null
	)
