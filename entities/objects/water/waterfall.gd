@tool
class_name Waterfall
extends Node3D

## Thác nước trang trí (không có va chạm).
## Gốc (origin) nằm ở MÉP THÁC (giữa bề rộng). Cấu tạo theo hướng chảy (+Z rồi -Y):
##   1. Đoạn nước phẳng dài `lip_length` chảy tới mép: từ z = -lip_length đến z = 0 (y = 0)
##   2. Đoạn uốn cong qua mép, bán kính `bend_radius`
##   3. Đoạn rơi thẳng xuống tới y = -height, kèm sóng lan ra ở chân thác
## Cách nối với RiverWater (sông chảy theo +Z):
##   - Sông phía trên: đầu cuối (z = length) của nó đặt tại (0, 0, -lip_length) so với thác
##     (chồng lên đoạn phẳng một chút cũng không sao, đoạn phẳng được nâng nhẹ để không bị nhấp nháy).
##   - Sông phía dưới: đặt gốc của nó tại (0, -height, bend_radius) so với thác.
## Có thể scale node thoải mái: shader tính theo mét thật nên hoạ tiết không bị kéo giãn.

## Bề rộng thác (m)
@export_range(0.5, 40.0, 0.1, "or_greater") var width := 3.0:
	set(value):
		width = value
		_update()

## Chiều cao thác, tính từ mặt nước phía trên xuống mặt nước phía dưới (m)
@export_range(0.5, 60.0, 0.1, "or_greater") var height := 6.0:
	set(value):
		height = value
		_update()

## Chiều dài đoạn nước phẳng chảy tới mép thác (m)
@export_range(0.0, 10.0, 0.05, "or_greater") var lip_length := 1.0:
	set(value):
		lip_length = value
		_update()

## Bán kính đoạn uốn qua mép thác (m) - càng lớn nước càng vươn xa ra trước khi rơi
@export_range(0.05, 3.0, 0.01) var bend_radius := 0.4:
	set(value):
		bend_radius = value
		_update()

## Tốc độ nước trên đoạn phẳng (m/s) - nên bằng flow_speed của sông phía trên
@export_range(0.1, 10.0, 0.1) var flow_speed := 1.5:
	set(value):
		flow_speed = value
		_update()

## Gia tốc rơi (đã cách điệu). Lớn hơn = nước rơi nhanh hơn, vệt nước dài hơn
@export_range(0.5, 20.0, 0.1) var gravity := 3.5:
	set(value):
		gravity = value
		_update()

@export_group("Chân thác")
## Sóng lan ra xa bao nhiêu mét tính từ chân thác
@export_range(0.0, 10.0, 0.1, "or_greater") var pool_spread := 2.0:
	set(value):
		pool_spread = value
		_update()

## Vẽ thêm một vũng nước nhỏ ở chân thác (dùng khi KHÔNG có sông/biển bên dưới)
@export var pool_fill := false:
	set(value):
		pool_fill = value
		_update()

## Bật/tắt hạt nước bắn, hơi nước và giọt nước ở mép thác
@export var splash_enabled := true:
	set(value):
		splash_enabled = value
		_update()

## Tuỳ chọn ghi đè ShaderMaterial của dải thác để đồng bộ màu nước riêng từng map (null = giữ mặc định scene)
@export var water_material_override: ShaderMaterial = null:
	set(value):
		water_material_override = value
		_update()

## Tuỳ chọn ghi đè ShaderMaterial của vùng sóng chân thác (Pool)
@export var pool_material_override: ShaderMaterial = null:
	set(value):
		pool_material_override = value
		_update()

const POOL_BACK := 0.4
const POOL_LIFT := 0.08

@onready var _water: MeshInstance3D = $Water
@onready var _pool: MeshInstance3D = $Pool
@onready var _splash: CPUParticles3D = $Splash
@onready var _mist: CPUParticles3D = $Mist
@onready var _lip_spray: CPUParticles3D = $LipSpray
var _applied_mat_src: ShaderMaterial = null
var _applied_pool_mat_src: ShaderMaterial = null


func _ready() -> void:
	set_notify_transform(true)
	_update()


func _notification(what: int) -> void:
	# Scaling the node changes how many vertices / particles are needed.
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		_update()


func _update() -> void:
	if not is_node_ready():
		return

	var sc := global_transform.basis.get_scale().abs()
	var r := clampf(bend_radius, 0.05, height)
	var arc := PI * 0.5 * r
	var total := lip_length + arc + maxf(height - r, 0.0)

	# --- falling sheet -------------------------------------------------------------------------
	var mesh := _water.mesh as QuadMesh
	if mesh:
		if water_material_override != null and _applied_mat_src != water_material_override:
			mesh.material = water_material_override.duplicate()
			_applied_mat_src = water_material_override
		mesh.size = Vector2(width, total)
		# Dense enough for a smooth bend: ~6 rows per world metre, never fewer than 16 overall.
		mesh.subdivide_depth = clampi(int(total * maxf(sc.y, sc.z) * 6.0), 16, 512)
		var mat := mesh.material as ShaderMaterial
		if mat:
			mat.set_shader_parameter(&"width", width)
			mat.set_shader_parameter(&"height", height)
			mat.set_shader_parameter(&"lip_length", lip_length)
			mat.set_shader_parameter(&"bend_radius", r)
			mat.set_shader_parameter(&"flow_speed", flow_speed)
			mat.set_shader_parameter(&"gravity", gravity)
	# The vertex shader bends the strip, so the mesh's own AABB is wrong: give the real one.
	_water.custom_aabb = AABB(
		Vector3(-width * 0.5 - 0.1, -height - 0.1, -lip_length - 0.1),
		Vector3(width + 0.2, height + 0.3, lip_length + r + 0.3))

	# --- waves at the base ---------------------------------------------------------------------
	_pool.visible = pool_spread > 0.0
	_pool.position = Vector3(0.0, -height + POOL_LIFT, r)
	var pool_mesh := _pool.mesh as PlaneMesh
	if pool_mesh and pool_spread > 0.0:
		if pool_material_override != null and _applied_pool_mat_src != pool_material_override:
			pool_mesh.material = pool_material_override.duplicate()
			_applied_pool_mat_src = pool_material_override
		pool_mesh.size = Vector2(width + pool_spread * 2.0, pool_spread + POOL_BACK)
		pool_mesh.center_offset = Vector3(0.0, 0.0, (pool_spread - POOL_BACK) * 0.5)
		pool_mesh.subdivide_width = clampi(int(pool_mesh.size.x * sc.x * 4.0), 4, 256)
		pool_mesh.subdivide_depth = clampi(int(pool_mesh.size.y * sc.z * 4.0), 4, 256)
		var pool_mat := pool_mesh.material as ShaderMaterial
		if pool_mat:
			pool_mat.set_shader_parameter(&"sheet_width", width)
			pool_mat.set_shader_parameter(&"spread", pool_spread)
			pool_mat.set_shader_parameter(&"back", POOL_BACK)
			pool_mat.set_shader_parameter(&"pool_fill", pool_fill)

	# --- particles (positions / boxes are local, so node scale is applied automatically) -------
	var base := Vector3(0.0, -height, r)
	var extents := Vector3(width * 0.45, 0.05, 0.15)
	for p: CPUParticles3D in [_splash, _mist]:
		p.position = base
		p.emission_box_extents = extents
	_lip_spray.position = Vector3(0.0, -r * 0.3, r * 0.9)
	_lip_spray.emission_box_extents = Vector3(width * 0.45, 0.02, 0.02)

	var world_width := width * sc.x
	_set_amount(_splash, maxi(12, int(world_width * 14.0)))
	_set_amount(_mist, maxi(6, int(world_width * 5.0)))
	_set_amount(_lip_spray, maxi(4, int(world_width * 3.0)))
	for p: CPUParticles3D in [_splash, _mist, _lip_spray]:
		p.visible = splash_enabled
		p.emitting = splash_enabled


func _set_amount(p: CPUParticles3D, amount: int) -> void:
	# Changing `amount` restarts the emitter, so only touch it when it really changes.
	if p.amount != amount:
		p.amount = amount
