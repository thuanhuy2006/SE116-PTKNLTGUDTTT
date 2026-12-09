class_name CaveMouth
extends Node3D

## Lòng cửa hang ngoài trời map Núi (con của `MountainCavePortal`): tấm `cave_mouth_interior.gdshader` dựng trong
## lòng vòm cho thấy đường hầm sâu dốc xuống theo kiểu hang, vệt sáng nhẹ trên đất trước cửa, đèn màu hang và hạt
## bay ra (bụi / tia tinh thể / tàn lửa / hơi nước). Gốc node = chân giữa lòng vòm, +Z quay ra ngoài.

enum Style { MINE, CRYSTAL, MAGMA, WATER }

const SHADER := preload("res://assets/shaders/cave_mouth_interior.gdshader")
const ROCK_TEX := preload("res://assets/textures/mountain/base_rock_albedo.png")
const FLOOR_TEX := preload("res://assets/textures/mountain/trail_ground_albedo.png")

@export var style: Style = Style.MINE
@export var glow_color := Color(1.0, 0.75, 0.45)
## Kích thước tấm (rộng hơn lòng vòm 4,7 m một chút – mép tấm khuất sau 2 trụ)
@export var card_size := Vector2(4.9, 4.9)

var _mat: ShaderMaterial
var _light: OmniLight3D
var _spill_mat: ShaderMaterial
var _motes: CPUParticles3D
var _base_energy := 0.9
var _power := 1.0


func _ready() -> void:
	_build()


func _build() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("rock_tex", ROCK_TEX)
	_mat.set_shader_parameter("floor_tex", FLOOR_TEX)
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.width = 256
	nt.height = 256
	var fn := FastNoiseLite.new()
	fn.frequency = 0.03
	fn.fractal_octaves = 3
	nt.noise = fn
	_mat.set_shader_parameter("noise_tex", nt)
	_mat.set_shader_parameter("theme", int(style))
	_mat.set_shader_parameter("glow", glow_color)
	_mat.set_shader_parameter("card", card_size)
	var card := MeshInstance3D.new()
	card.name = "Interior"
	var qm := QuadMesh.new()
	qm.size = card_size
	card.mesh = qm
	card.material_override = _mat
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.position = Vector3(0.0, card_size.y * 0.5 - 0.12, 0.0)
	card.add_to_group("xray_ignore")
	card.add_to_group("no_highlight")
	add_child(card)

	# vệt sáng mờ trên đất trước cửa (nhạt hơn bản cũ nhiều – chỉ gợi ánh đèn trong hang hắt ra)
	_spill_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = RegionPortal.TUNNEL_GLOW_SHADER
	_spill_mat.shader = sh
	_spill_mat.set_shader_parameter("ground", true)
	_spill_mat.set_shader_parameter("col", glow_color * 0.32)
	var spill := MeshInstance3D.new()
	spill.name = "Spill"
	var pm := PlaneMesh.new()
	pm.size = Vector2(card_size.x * 1.25, 4.2)
	spill.mesh = pm
	spill.material_override = _spill_mat
	spill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spill.position = Vector3(0.0, 0.07, 2.0)
	spill.add_to_group("xray_ignore")
	spill.add_to_group("no_highlight")
	add_child(spill)

	_light = OmniLight3D.new()
	_light.name = "MouthLight"
	_light.light_color = glow_color
	_light.omni_range = 6.5
	_light.light_energy = _base_energy
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 1.6, 0.9)
	add_child(_light)

	_motes = _make_motes()
	add_child(_motes)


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
	if _mat:
		_mat.set_shader_parameter("power", _power)
	if _spill_mat:
		_spill_mat.set_shader_parameter("power", _power)
	if _motes:
		_motes.emitting = on
