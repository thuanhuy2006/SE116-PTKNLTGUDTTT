class_name FireflyNest
extends Node3D

## Tổ đom đóm (map Rừng đêm): gốc cây rỗng có cột đom đóm xoáy bay lên và cột sáng mờ – nhìn từ xa trong sương vẫn thấy.
## Bước vào trong `refill_radius`: đàn đom đóm đầy lại cả số con lẫn năng lượng. Không hồi chiêu.
## Quanh tổ luôn sáng (`clear_radius`, xua sương, nạp năng lượng như đèn).

const STUMP := "res://assets/models/jungle/stump/stump_large.tscn"

@export var refill_radius := 2.6
@export var clear_radius := 4.0

var _dots: Array[MeshInstance3D] = []
var _seed: Array[Vector3] = []
var _t := 0.0
var _player: Node3D
var _light: OmniLight3D
var _beam_mat: StandardMaterial3D
var _pulse := 0.0


func _ready() -> void:
	add_to_group("fog_clearer")
	add_to_group("firefly_light")
	if ResourceLoader.exists(STUMP):
		var s: Node3D = (load(STUMP) as PackedScene).instantiate()
		s.scale = Vector3.ONE * 1.15
		add_child(s)
	# cột sáng mờ
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.albedo_color = Color(1.0, 0.85, 0.4, 0.16)
	_beam_mat.albedo_texture = _beam_tex()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 0.5
	cm.height = 7.0
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 16
	var beam := MeshInstance3D.new()
	beam.mesh = cm
	beam.material_override = _beam_mat
	beam.position.y = 4.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	# cột đom đóm xoáy
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(1.0, 0.9, 0.45)
	mat.albedo_texture = FireflySwarm._dot_tex()
	var q := QuadMesh.new()
	q.size = Vector2(0.28, 0.28)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name)
	for i in 22:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_dots.append(mi)
		_seed.append(Vector3(rng.randf() * TAU, rng.randf(), rng.randf_range(0.6, 1.2)))
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.82, 0.45)
	_light.omni_range = clear_radius * 1.3
	_light.light_energy = 1.3
	_light.position.y = 1.6
	add_child(_light)


func lights_point(p: Vector3) -> bool:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() <= clear_radius


func fog_clear_points() -> Array[Vector4]:
	return [Vector4(global_position.x, global_position.z, clear_radius, 1.0)]


func _process(delta: float) -> void:
	_t += delta
	_pulse = maxf(0.0, _pulse - delta)
	for i in _dots.size():
		var s := _seed[i]
		var h := fposmod(s.y + _t * 0.12 * s.z, 1.0)
		var a := s.x + _t * 1.6 * s.z
		var r := lerpf(0.35, 1.0, h) + 0.25 * _pulse
		_dots[i].position = Vector3(cos(a) * r, 0.5 + h * 5.5, sin(a) * r)
		_dots[i].scale = Vector3.ONE * (1.0 - h * 0.6)
	_light.light_energy = 1.3 + 0.2 * sin(_t * 2.3) + _pulse * 2.0
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		return
	if _player.global_position.distance_to(global_position) <= refill_radius:
		var swarm := get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm
		if swarm:
			if not swarm.is_full():
				_pulse = 1.0
				get_tree().call_group("firefly_guide", "on_step")
			swarm.refill_full()


static func _beam_tex() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0, 1)
	t.fill_to = Vector2(0, 0)
	t.width = 4
	t.height = 64
	return t
