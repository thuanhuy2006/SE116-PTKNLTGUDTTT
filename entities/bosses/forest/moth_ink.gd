class_name MothInk
extends Node3D

## Vệt BÓNG TỐI chảy từ chỗ này sang chỗ kia (trận Bướm đêm): khói đen tím + một đốm sáng tím dẫn đầu. Dùng để thấy bóng và bướm là MỘT:
## bóng tan → vệt đen bay về bướm; bướm bỏ bóng lại → vệt đen chảy từ cánh nó ra. `MothOrb` dùng chung khói làm đuôi.

var target: Node3D          # đích di động (null = điểm cố định `to`)
var to := Vector3.ZERO
var time := 0.55
var lift := 1.6             # độ vồng của đường bay
var on_arrive := Callable()
var _from := Vector3.ZERO
var _t := 0.0
var _smoke: CPUParticles3D
var _core: MeshInstance3D


static func flow(parent: Node, from: Vector3, dest: Vector3, dest_node: Node3D, sec: float, arrive := Callable()) -> MothInk:
	var k := MothInk.new()
	k.name = "MothInk"
	k.target = dest_node
	k.to = dest
	k.time = sec
	k.on_arrive = arrive
	k._from = from
	parent.add_child(k)
	k.global_position = from
	return k


func _ready() -> void:
	add_to_group("moth_ink")
	add_to_group("xray_ignore")
	_smoke = make_smoke(34, 0.5)
	add_child(_smoke)
	_smoke.emitting = true
	_core = make_glow(1.5)
	add_child(_core)


func _physics_process(delta: float) -> void:
	if _t >= 1.0:
		return
	_t = minf(1.0, _t + delta / maxf(time, 0.05))
	var dest := to
	if target != null and is_instance_valid(target):
		dest = target.global_position + to
	var e := _t * _t * (3.0 - 2.0 * _t)
	global_position = _from.lerp(dest, e) + Vector3.UP * lift * sin(PI * e)
	if _t >= 1.0:
		_smoke.emitting = false
		_core.visible = false
		if on_arrive.is_valid():
			on_arrive.call()
		get_tree().create_timer(0.7, false).timeout.connect(queue_free)


## Khói đen tím để lại dọc đường (tọa độ thế giới)
static func make_smoke(n: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.22
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3(0, 0.5, 0)
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.6
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var c := Curve.new()
	c.add_point(Vector2(0, 0.9))
	c.add_point(Vector2(0.4, 1.0))
	c.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = c
	var q := QuadMesh.new()
	q.size = Vector2(0.95, 0.95)
	q.material = smoke_material()
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_to_group("no_highlight")
	return p


static var _smoke_mat: StandardMaterial3D
static func smoke_material() -> StandardMaterial3D:
	if _smoke_mat == null:
		_smoke_mat = StandardMaterial3D.new()
		_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_smoke_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_smoke_mat.albedo_texture = FireflySwarm._soft_tex()
		_smoke_mat.albedo_color = Color(0.13, 0.03, 0.24, 0.85)
		_smoke_mat.render_priority = 19
	return _smoke_mat


static var _glow_mat: StandardMaterial3D
static func glow_material() -> StandardMaterial3D:
	if _glow_mat == null:
		_glow_mat = StandardMaterial3D.new()
		_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_glow_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_glow_mat.billboard_keep_scale = true
		_glow_mat.no_depth_test = true
		_glow_mat.albedo_texture = FireflySwarm._soft_tex()
		_glow_mat.albedo_color = Color(0.68, 0.28, 1.0, 1.0)
		_glow_mat.render_priority = 20
	return _glow_mat


static func make_glow(size: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = glow_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for g in ["no_highlight", "no_hit_flash", "xray_ignore"]:
		mi.add_to_group(g)
	return mi


static func warm_materials() -> Array[Material]:
	return [glow_material()]


static func warm_instanced_materials() -> Array[Material]:
	return [smoke_material()]
