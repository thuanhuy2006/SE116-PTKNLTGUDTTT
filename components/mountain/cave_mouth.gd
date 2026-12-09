class_name CaveMouth
extends Node3D

## Màn sáng lấp lòng cửa hang ngoài trời map Núi (con của `MountainCavePortal`). Sau cửa chỉ là đất – bước vào là
## dịch chuyển sang scene hang – nên màn sáng che kín lòng vòm: lõi sáng thấp giữa cửa, vòng tối dần ra mép, tia
## sáng tỏa, sương sáng trôi (`cave_mouth_glow.gdshader`); vài tia sáng hắt từ miệng cửa xuống đất
## (`cave_mouth_ray.gdshader`), vệt sáng trên đất, đèn màu hang và hạt bay ra theo kiểu hang.
## Gốc node = chân giữa lòng vòm, +Z quay ra ngoài.

enum Style { MINE, CRYSTAL, MAGMA, WATER }

const GLOW_SHADER := preload("res://assets/shaders/cave_mouth_glow.gdshader")
const RAY_SHADER := preload("res://assets/shaders/cave_mouth_ray.gdshader")
## [lệch x, góc xòe ngang (độ), dài, rộng, độ sáng]
const RAYS := [
	[-1.4, -18.0, 4.8, 1.0, 0.4],
	[-0.4, -5.0, 5.6, 0.8, 0.32],
	[0.5, 6.0, 5.2, 1.1, 0.42],
	[1.4, 19.0, 4.6, 0.9, 0.34],
]

@export var style: Style = Style.MINE
@export var glow_color := Color(1.0, 0.75, 0.45)
## Kích thước màn sáng (rộng hơn lòng vòm 4,7 m một chút – mép mờ khuất sau 2 trụ)
@export var card_size := Vector2(5.0, 4.9)

var _mats: Array[ShaderMaterial] = []
var _light: OmniLight3D
var _motes: CPUParticles3D
var _base_energy := 1.4
var _power := 1.0


func _ready() -> void:
	_build()


func _build() -> void:
	var g := glow_color
	var curtain_mat := ShaderMaterial.new()
	curtain_mat.shader = GLOW_SHADER
	curtain_mat.set_shader_parameter("glow", g)
	curtain_mat.set_shader_parameter("core", g.lerp(Color(1, 1, 1), 0.78))
	curtain_mat.set_shader_parameter("rim", Color(g.r * 0.13, g.g * 0.13, g.b * 0.13))
	curtain_mat.set_shader_parameter("ray_count", 7.0 if style == Style.MAGMA else 9.0)
	_mats.append(curtain_mat)
	var card := MeshInstance3D.new()
	card.name = "Curtain"
	var qm := QuadMesh.new()
	qm.size = card_size
	card.mesh = qm
	card.material_override = curtain_mat
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.position = Vector3(0.0, card_size.y * 0.5 - 0.1, 0.0)
	_mark(card)
	add_child(card)

	# tia sáng hắt từ miệng cửa chéo xuống đất phía trước
	for i in RAYS.size():
		var rd: Array = RAYS[i]
		var yaw := deg_to_rad(float(rd[1]))
		var d := Vector3(sin(yaw), -0.62, cos(yaw)).normalized()
		var length := float(rd[2])
		var ray_mat := ShaderMaterial.new()
		ray_mat.shader = RAY_SHADER
		ray_mat.set_shader_parameter("glow", g.lerp(Color(1, 1, 1), 0.35))
		ray_mat.set_shader_parameter("strength", float(rd[4]))
		ray_mat.set_shader_parameter("phase", float(i) * 2.1)
		_mats.append(ray_mat)
		var ray := MeshInstance3D.new()
		ray.name = "Ray_%d" % i
		var rq := QuadMesh.new()
		rq.size = Vector2(float(rd[3]), length)
		ray.mesh = rq
		ray.material_override = ray_mat
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# trục +Y của tấm hướng về miệng cửa (UV.y = 0 ở đầu trên = miệng cửa)
		var y_axis := -d
		var x_axis := (Vector3.RIGHT - y_axis * Vector3.RIGHT.dot(y_axis)).normalized()
		var z_axis := x_axis.cross(y_axis)
		var start := Vector3(float(rd[0]), 3.3, 0.15)
		ray.transform = Transform3D(Basis(x_axis, y_axis, z_axis), start + d * length * 0.5)
		_mark(ray)
		add_child(ray)

	# vệt sáng trên đất trước cửa
	var spill_mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = RegionPortal.TUNNEL_GLOW_SHADER
	spill_mat.shader = sh
	spill_mat.set_shader_parameter("ground", true)
	spill_mat.set_shader_parameter("col", g * 0.45)
	_mats.append(spill_mat)
	var spill := MeshInstance3D.new()
	spill.name = "Spill"
	var pm := PlaneMesh.new()
	pm.size = Vector2(card_size.x * 1.35, 5.0)
	spill.mesh = pm
	spill.material_override = spill_mat
	spill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spill.position = Vector3(0.0, 0.07, 2.5)
	_mark(spill)
	add_child(spill)

	_light = OmniLight3D.new()
	_light.name = "MouthLight"
	_light.light_color = g
	_light.omni_range = 7.0
	_light.light_energy = _base_energy
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 1.6, 1.0)
	add_child(_light)

	_motes = _make_motes()
	add_child(_motes)


func _mark(n: Node) -> void:
	n.add_to_group("xray_ignore")
	n.add_to_group("no_highlight")


func _make_motes() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Motes"
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(card_size.x * 0.38, card_size.y * 0.3, 0.4)
	p.position = Vector3(0.0, card_size.y * 0.4, -0.2)
	p.gravity = Vector3.ZERO
	p.direction = Vector3(0.0, 0.15, 1.0)
	p.spread = 28.0
	var c := glow_color
	var size := 0.05
	match style:
		Style.MINE:
			# bụi lơ lửng trôi chậm ra cửa
			p.amount = 22
			p.lifetime = 4.0
			p.initial_velocity_min = 0.15
			p.initial_velocity_max = 0.4
			c = glow_color.lerp(Color(0.85, 0.8, 0.7), 0.5)
			size = 0.035
		Style.CRYSTAL:
			# tia sáng tinh thể lấp lánh
			p.amount = 18
			p.lifetime = 3.0
			p.initial_velocity_min = 0.2
			p.initial_velocity_max = 0.5
			p.direction = Vector3(0.0, 0.6, 1.0)
			size = 0.045
		Style.MAGMA:
			# tàn lửa bốc lên
			p.amount = 26
			p.lifetime = 2.4
			p.initial_velocity_min = 0.6
			p.initial_velocity_max = 1.3
			p.direction = Vector3(0.0, 1.0, 0.6)
			p.spread = 22.0
			c = Color(1.0, 0.5, 0.15)
			size = 0.05
			p.position.y = card_size.y * 0.15
		Style.WATER:
			# hơi nước mờ trôi ra là là
			p.amount = 14
			p.lifetime = 4.5
			p.initial_velocity_min = 0.15
			p.initial_velocity_max = 0.35
			p.direction = Vector3(0.0, -0.05, 1.0)
			c = Color(0.75, 0.95, 1.0)
			size = 0.04
			p.position.y = card_size.y * 0.15
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.2, 1.0))
	curve.add_point(Vector2(0.8, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = curve
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	sm.radial_segments = 4
	sm.rings = 2
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = c
	sm.material = mm
	p.mesh = sm
	p.add_to_group("xray_ignore")
	return p


func _process(_delta: float) -> void:
	if _light == null:
		return
	var t := Time.get_ticks_msec() * 0.001
	var flick := 1.0
	match style:
		Style.MINE, Style.MAGMA:
			flick = 0.9 + 0.06 * sin(t * 7.3) + 0.04 * sin(t * 13.1)
		_:
			flick = 0.92 + 0.08 * sin(t * 1.4)
	_light.light_energy = _base_energy * flick * _power


func set_power(on: bool) -> void:
	_power = 1.0 if on else 0.2
	for m in _mats:
		m.set_shader_parameter("power", _power)
	if _motes:
		_motes.emitting = on
