class_name FlameAimPreview
extends Node3D

## Vùng ngắm màu vàng/cam chiếu trên mặt đất khi Foxy đứng gần đài lửa đang cháy.
## Dùng `top_level = true` để không nhận phép xoay/phóng của node cha; dựng bằng `ImmediateMesh` để cập nhật mượt mỗi frame.

const SHADER := preload("res://assets/shaders/flame_aim_preview.gdshader")
const GROUND_OFFSET_Y := 0.10
const INNER_RADIUS := 0.88

var _mesh := ImmediateMesh.new()
var _mi := MeshInstance3D.new()
var _mat := ShaderMaterial.new()


func _init() -> void:
	top_level = true
	name = "FlameAimPreview"
	_mat.shader = SHADER
	_mi.name = "PreviewMesh"
	_mi.mesh = _mesh
	_mi.material_override = _mat
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.extra_cull_margin = 16.0
	_mi.visible = false
	add_child(_mi)


func hide_preview() -> void:
	if _mi.visible:
		_mi.visible = false
		_mesh.clear_surfaces()


func is_preview_visible() -> bool:
	return _mi.visible


## Vùng ngắm hình cánh quạt (dùng cho lò phun lửa Quạt).
func set_cone(origin_ground: Vector3, dir: Vector3, reach: PackedFloat32Array, half_angle: float, full: float, alpha: float) -> void:
	if alpha <= 0.01 or reach.size() < 2:
		hide_preview()
		return
	global_transform = Transform3D(Basis(), origin_ground + Vector3(0.0, GROUND_OFFSET_Y, 0.0))
	_mat.set_shader_parameter("alpha_scale", alpha)
	_mat.set_shader_parameter("is_line", 0.0)
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)

	var count := reach.size()
	for i in count - 1:
		var u0 := float(i) / float(count - 1)
		var u1 := float(i + 1) / float(count - 1)
		var a0 := lerpf(-half_angle, half_angle, u0)
		var a1 := lerpf(-half_angle, half_angle, u1)
		var d0 := dir.rotated(Vector3.UP, a0)
		var d1 := dir.rotated(Vector3.UP, a1)
		var r0 := maxf(reach[i], INNER_RADIUS + 0.08)
		var r1 := maxf(reach[i + 1], INNER_RADIUS + 0.08)
		var b0 := 1.0 if reach[i] < full - 0.05 else 0.0
		var b1 := 1.0 if reach[i + 1] < full - 0.05 else 0.0
		var p_in0 := d0 * INNER_RADIUS
		var p_in1 := d1 * INNER_RADIUS
		var p_out0 := d0 * r0
		var p_out1 := d1 * r1
		_emit_quad(
			p_in0, p_in1, p_out1, p_out0,
			Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0),
			Color(0.0, b0, 0.0, 1.0), Color(0.0, b1, 0.0, 1.0), Color(0.0, b1, 0.0, 1.0), Color(0.0, b0, 0.0, 1.0)
		)

	_mesh.surface_end()
	_mi.visible = true


## Vùng ngắm dạng đường thẳng + vòng điểm chạm (dùng cho trụ bắn cầu lửa).
func set_line(origin_ground: Vector3, dir: Vector3, reach_dist: float, half_width: float, full: float, alpha: float, hit_target: bool) -> void:
	if alpha <= 0.01:
		hide_preview()
		return
	global_transform = Transform3D(Basis(), origin_ground + Vector3(0.0, GROUND_OFFSET_Y, 0.0))
	_mat.set_shader_parameter("alpha_scale", alpha)
	_mat.set_shader_parameter("is_line", 1.0)
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)

	var side := Vector3(-dir.z, 0.0, dir.x).normalized() * half_width
	var start_d := INNER_RADIUS
	var end_d := maxf(reach_dist, start_d + 0.15)
	var blocked := 1.0 if (hit_target or reach_dist < full - 0.05) else 0.0
	var c_body := Color(0.0, blocked, 0.0, 1.0)

	_emit_quad(
		dir * start_d - side, dir * start_d + side, dir * end_d + side, dir * end_d - side,
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
		c_body, c_body, c_body, c_body
	)

	# Vòng tròn báo điểm chạm / nổ ở cuối tia ngắm
	var center := dir * end_d + Vector3(0.0, 0.02, 0.0)
	var r_outer := 0.92 if hit_target else 0.56
	var r_inner := maxf(r_outer - 0.14, 0.18)
	var c_ring := Color(1.0, blocked, 0.0, 1.0)
	const SEGS := 16
	for i in SEGS:
		var th0 := TAU * float(i) / float(SEGS)
		var th1 := TAU * float(i + 1) / float(SEGS)
		var u0 := Vector3(cos(th0), 0.0, sin(th0))
		var u1 := Vector3(cos(th1), 0.0, sin(th1))
		_emit_quad(
			center + u0 * r_inner, center + u1 * r_inner, center + u1 * r_outer, center + u0 * r_outer,
			Vector2(0.5, 0.0), Vector2(0.5, 0.0), Vector2(0.5, 1.0), Vector2(0.5, 1.0),
			c_ring, c_ring, c_ring, c_ring
		)

	_mesh.surface_end()
	_mi.visible = true


func _emit_quad(
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	uva: Vector2, uvb: Vector2, uvc: Vector2, uvd: Vector2,
	ca: Color, cb: Color, cc: Color, cd: Color
) -> void:
	_mesh.surface_set_color(ca)
	_mesh.surface_set_uv(uva)
	_mesh.surface_add_vertex(a)
	_mesh.surface_set_color(cb)
	_mesh.surface_set_uv(uvb)
	_mesh.surface_add_vertex(b)
	_mesh.surface_set_color(cc)
	_mesh.surface_set_uv(uvc)
	_mesh.surface_add_vertex(c)

	_mesh.surface_set_color(ca)
	_mesh.surface_set_uv(uva)
	_mesh.surface_add_vertex(a)
	_mesh.surface_set_color(cc)
	_mesh.surface_set_uv(uvc)
	_mesh.surface_add_vertex(c)
	_mesh.surface_set_color(cd)
	_mesh.surface_set_uv(uvd)
	_mesh.surface_add_vertex(d)
