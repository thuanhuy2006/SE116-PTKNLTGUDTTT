@tool
class_name ForestTree
extends StaticBody3D

## Cây rừng dùng chung: kéo scene `forest_tree.tscn` vào màn rồi chọn `size` trong Inspector.
## - Hình: model cây của nhóm (`assets/models/jungle/tree/tree.tscn`, node con "Visual"), thu nhỏ theo cỡ.
##   Sửa màu / chất liệu trong tree.tscn thì cả rừng đổi theo.
##   Cỡ BUSH dùng mesh bụi của nhóm (`assets/models/jungle/bush/tree.tres`, node con "Bush", ~2 × 1,3 m) thay cho cây.
## - Va chạm: hộp 2 × 16 × 2 m (đúng 1 ô bản đồ, cao để không nhảy qua được), KHÔNG đổi theo cỡ cây,
##   nên đặt cây sát nhau theo lưới 2 m là kín đường. Đặt node gốc ở TÂM ô, không xoay, không scale.
## - Độ lệch nhẹ và góc xoay của hình tính từ vị trí cây (cố định, mỗi lần mở scene đều giống nhau).
## Camera chéo 45° nhìn từ phía nam: cây ở mép nam lối đi nên dùng cỡ nhỏ / bụi để không che Foxy.

enum Size { BUSH, SMALL, MEDIUM, NORMAL, TALL }

## Chiều cao hình cây (m) theo cỡ
const HEIGHTS := {Size.BUSH: 1.3, Size.SMALL: 3.5, Size.MEDIUM: 4.6, Size.NORMAL: 5.8, Size.TALL: 6.7}
## Chiều cao của model gốc (Tree.glb: thân 9,6 m, tán tới ~23,7 m)
const MODEL_HEIGHT := 23.7
const MAX_OFFSET := 0.35
## Rừng dùng tán lá rút gọn (1/3 số lá, tạo bằng tools/build_tree_lite.gd) để nhẹ máy.
## Đặt false để dùng nguyên tán lá của model gốc (nặng gấp ~2,5 lần).
const USE_LITE_CANOPY := true
const LITE_CANOPY := preload("res://assets/models/jungle/tree/tree_canopy_lite.tres")
## Bù kích thước lá khi dùng tán rút gọn (ít lá hơn nên mỗi lá to hơn một chút)
const LITE_LEAF_SCALE := 1.3

## Vật liệu lá theo cỡ (shader tán lá phóng to lá theo tỉ lệ của cây hai lần, nên phải bù leaves_scale)
static var _leaf_mats := {}

@export var size: Size = Size.NORMAL:
	set(v):
		size = v
		if is_node_ready():
			_apply()
## Kiểu cây khác (assets/models/jungle/tree_variants/*.tscn – cùng cấu trúc tree.tscn: "Cylinder" thân + "Icosphere"
## tán, cùng đơn vị model). Để trống = cây gốc. Hình kiểu khác được tạo lúc chạy (node "Variant", không lưu vào scene),
## va chạm và cỡ giữ nguyên.
@export var variant: PackedScene:
	set(v):
		variant = v
		if is_node_ready():
			_apply()


## Đổ bóng (tắt cho cây ở xa lối đi – builder đặt; tán lá đổ bóng rất nặng)
@export var cast_shadows := true:
	set(v):
		cast_shadows = v
		if is_node_ready():
			_apply_shadows()
## Chỉ giữ collider chặn biên 2×16×2m, ẩn hình cây (dùng để bỏ cây nhỏ hoặc tỉa thưa mà không hở tường)
@export var collider_only := false:
	set(v):
		collider_only = v
		if is_node_ready():
			_apply()


func _ready() -> void:
	_apply()
	if not cast_shadows:
		_apply_shadows()


func _apply_shadows() -> void:
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for g in find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = mode


func _notification(what: int) -> void:
	# Kéo cây trong editor thì cập nhật lại độ lệch / góc xoay của hình
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint() and is_node_ready():
		_apply()


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		set_notify_transform(true)


func _apply() -> void:
	var v := get_node_or_null("Visual") as Node3D
	if v == null:
		return
	var alt := get_node_or_null("Variant") as Node3D
	if collider_only:
		v.visible = false
		if alt:
			alt.free()
		var bush_only := get_node_or_null("Bush") as Node3D
		if bush_only:
			bush_only.visible = false
		return
	if variant:
		if alt == null or alt.get_meta("src", "") != variant.resource_path:
			if alt:
				alt.free()
			alt = variant.instantiate() as Node3D
			alt.name = "Variant"
			alt.set_meta("src", variant.resource_path)
			add_child(alt)   # không gán owner → không lưu vào scene
		v.visible = false
		v = alt
	elif alt:
		alt.free()
	var pos := global_position if is_inside_tree() else position
	var is_bush := size == Size.BUSH
	var bush := get_node_or_null("Bush") as Node3D
	if bush:
		bush.visible = is_bush
		bush.transform = Transform3D(Basis(Vector3.UP, _rand(pos, 73.1561) * TAU), Vector3.ZERO)
	v.visible = not is_bush
	if is_bush:
		if variant:
			get_node("Visual").visible = false
		return
	v.transform = visual_transform(pos, size)
	var leaves := v.get_node_or_null("Icosphere") as MeshInstance3D
	if leaves == null:
		return
	# Vật liệu lá gốc (trong tree.tscn) – nhớ lại lần đầu vì sau đó ta thay bằng bản theo cỡ
	if not leaves.has_meta("orig_mat"):
		leaves.set_meta("orig_mat", leaves.get_surface_override_material(0))
	var base := leaves.get_meta("orig_mat") as ShaderMaterial
	if base == null:
		return
	if USE_LITE_CANOPY and variant == null:
		leaves.mesh = LITE_CANOPY
	var key := "%d|%d" % [size, base.get_instance_id()]
	var m: ShaderMaterial = _leaf_mats.get(key)
	if m == null:
		m = base.duplicate() as ShaderMaterial
		var ls = base.get_shader_parameter("leaves_scale")
		m.set_shader_parameter("leaves_scale", leaf_scale_factor() * (float(ls) if ls != null else 1.0) / scale_of(size))
		_leaf_mats[key] = m
	leaves.set_surface_override_material(0, m)


static func leaf_scale_factor() -> float:
	return LITE_LEAF_SCALE if USE_LITE_CANOPY else 1.0


static func scale_of(s: int) -> float:
	return HEIGHTS[s] / MODEL_HEIGHT


## Transform cục bộ của hình (dùng chung với công cụ tính cỡ cây chống che khuất)
static func visual_transform(world_pos: Vector3, s: int) -> Transform3D:
	var r1 := _rand(world_pos, 12.9898)
	var r2 := _rand(world_pos, 39.3468)
	var r3 := _rand(world_pos, 73.1561)
	var off := Vector3((r1 * 2.0 - 1.0) * MAX_OFFSET, 0.0, (r2 * 2.0 - 1.0) * MAX_OFFSET)
	var k := scale_of(s)
	return Transform3D(Basis(Vector3.UP, r3 * TAU).scaled(Vector3(k, k, k)), off)


static func _rand(p: Vector3, salt: float) -> float:
	var v := sin(p.x * salt + p.z * 78.233 + salt) * 43758.5453
	return v - floorf(v)
