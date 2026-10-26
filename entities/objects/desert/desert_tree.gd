@tool
class_name DesertTree
extends StaticBody3D

## Cây sa mạc dùng chung (tương đương `ForestTree` của màn Rừng):
## Kéo `desert_tree.tscn` vào màn rồi chọn `size` và `variant` trong Inspector.
## - Va chạm: hộp 2 × 16 × 2 m (đúng 1 ô bản đồ) để làm ranh giới map kín đường.
## - Cỡ `BUSH` (~1.2 m) dùng cụm xương rồng tròn & bụi gai thấp, đặt ở mép nam lối đi
##   để không che Foxy dưới góc camera 45°.
## - Các cỡ `SMALL`..`TALL` hiển thị cây cọ ốc đảo 3D, xương rồng Saguaro 3D, hoặc cây khô
##   với độ lệch và góc xoay tính cố định từ tọa độ thế giới.

enum Size { BUSH, SMALL, MEDIUM, NORMAL, TALL }
enum Kind { AUTO, PALM, SAGUARO, DEAD_TREE }

const HEIGHTS := {
	Size.BUSH: 1.2,
	Size.SMALL: 3.0,
	Size.MEDIUM: 4.2,
	Size.NORMAL: 5.4,
	Size.TALL: 6.5,
}
const BASE_HEIGHT := 5.0
const MAX_OFFSET := 0.32

@export var size: Size = Size.NORMAL:
	set(v):
		size = v
		if is_node_ready():
			_apply()

@export var kind: Kind = Kind.AUTO:
	set(v):
		kind = v
		if is_node_ready():
			_apply()


func _ready() -> void:
	_apply()


func _enter_tree() -> void:
	if Engine.is_editor_hint():
		set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint() and is_node_ready():
		_apply()


func _apply() -> void:
	var pos := global_position if is_inside_tree() else position
	var bush := get_node_or_null("Bush") as Node3D
	var palm := get_node_or_null("Palm") as Node3D
	var saguaro := get_node_or_null("Saguaro") as Node3D
	var dead := get_node_or_null("DeadTree") as Node3D

	var is_bush := size == Size.BUSH
	if bush:
		bush.visible = is_bush
		bush.transform = Transform3D(Basis(Vector3.UP, _rand(pos, 73.1561) * TAU), Vector3.ZERO)

	if is_bush:
		if palm:
			palm.visible = false
		if saguaro:
			saguaro.visible = false
		if dead:
			dead.visible = false
		return

	var chosen := kind
	if chosen == Kind.AUTO:
		var r := _rand(pos, 51.713)
		if r < 0.48:
			chosen = Kind.SAGUARO
		elif r < 0.82:
			chosen = Kind.PALM
		else:
			chosen = Kind.DEAD_TREE

	var vt := visual_transform(pos, size)
	if palm:
		palm.visible = (chosen == Kind.PALM)
		palm.transform = vt
	if saguaro:
		saguaro.visible = (chosen == Kind.SAGUARO)
		saguaro.transform = vt
	if dead:
		dead.visible = (chosen == Kind.DEAD_TREE)
		dead.transform = vt


static func scale_of(s: int) -> float:
	return float(HEIGHTS.get(s, 5.0)) / BASE_HEIGHT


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
