@tool
class_name RiverWater
extends Node3D

## Đoạn sông trang trí dùng để nối giữa các thác nước (không có va chạm).
## Gốc (origin) nằm ở TÂM MÉP ĐẦU NGUỒN; nước chảy theo +Z một đoạn `length`.
##   - Đặt gốc tại chân thác phía trên: (0, -height, bend_radius) so với Waterfall.
##   - Đầu cuối (z = length) đặt tại đầu đoạn phẳng của thác phía dưới: (0, 0, -lip_length) so với thác đó.
## Có thể scale node thoải mái: shader tính theo mét thật nên hoạ tiết không bị kéo giãn.

## Bề rộng dòng sông (m) - nên bằng `width` của thác nối với nó
@export_range(0.5, 40.0, 0.1, "or_greater") var width := 3.0:
	set(value):
		width = value
		_update()

## Chiều dài đoạn sông theo hướng chảy (m)
@export_range(0.5, 200.0, 0.1, "or_greater") var length := 8.0:
	set(value):
		length = value
		_update()

## Tốc độ dòng chảy
@export_range(0.0, 10.0, 0.1) var flow_speed := 1.5:
	set(value):
		flow_speed = value
		_update()

## Độ dài vùng bọt trắng ở đầu nguồn (chỗ thác đổ xuống). 0 = tắt
@export_range(0.0, 5.0, 0.05) var start_foam := 1.2:
	set(value):
		start_foam = value
		_update()

## Độ dài vùng bọt ở cuối đoạn (trước khi đổ xuống thác tiếp theo). 0 = tắt
@export_range(0.0, 5.0, 0.05) var end_foam := 0.0:
	set(value):
		end_foam = value
		_update()

@onready var _water: MeshInstance3D = $Water


func _ready() -> void:
	set_notify_transform(true)
	_update()


func _notification(what: int) -> void:
	# Scaling the node changes how many vertices are needed for smooth ripples.
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_update()


func _update() -> void:
	if not is_node_ready():
		return

	var sc := global_transform.basis.get_scale().abs()
	var mesh := _water.mesh as PlaneMesh
	if mesh:
		mesh.size = Vector2(width, length)
		mesh.center_offset = Vector3(0.0, 0.0, length * 0.5)
		# ~3 vertices per WORLD metre, so the ripples stay smooth however the node is scaled.
		mesh.subdivide_width = clampi(int(width * sc.x * 3.0), 1, 128)
		mesh.subdivide_depth = clampi(int(length * sc.z * 3.0), 1, 512)
		var mat := mesh.material as ShaderMaterial
		if mat:
			mat.set_shader_parameter(&"size", Vector2(width, length))
			mat.set_shader_parameter(&"flow_speed", flow_speed)
			mat.set_shader_parameter(&"start_foam", start_foam)
			mat.set_shader_parameter(&"end_foam", end_foam)
