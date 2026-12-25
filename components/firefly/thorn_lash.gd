class_name ThornLash
extends Node3D

## Rễ trồi của bụi gai quấn đèn (LampThorns, bãi đánh P6) – bản nhẹ của đòn Rễ trồi của Elderroot, tập né trước boss.
## `strike(to)`: đất NỨT + bụi đất chạy một đường thẳng từ bụi gai về phía Foxy (`warn` giây, hướng khóa ngay từ đầu) → rễ gai đâm
## lên dọc đường đó (`run_speed`) rồi rụt xuống. Né: bước ngang khỏi vết nứt, hoặc nhảy đúng lúc. Mỗi lúc chỉ một đường.

const SPIKE := preload("res://assets/models/forest_night/moth_gate/root_spike.res")
const CRACK := preload("res://assets/shaders/root_crack.gdshader")
const STEP := 0.95
const MAX_LEN := 20.0
const HALF_W := 0.75

@export var warn := 0.95
@export var run_speed := 24.0
@export var damage := 10
@export var stay := 0.45
## Chân Foxy cao hơn mặt đất chừng này thì rễ không chạm
@export var clear_h := 1.0

var busy := false
var _spikes: Array[MeshInstance3D] = []
var _crack: MeshInstance3D
var _mat: ShaderMaterial
var _dust: CPUParticles3D
var _t := 0.0
var _dir := Vector3.FORWARD
var _len := 0.0
var _up := 0
var _hit := false


func _ready() -> void:
	top_level = true
	var vm := MothGate.color_material()
	for i in ceili(MAX_LEN / STEP):
		var s := MeshInstance3D.new()
		s.mesh = SPIKE
		s.set_surface_override_material(0, vm)
		s.visible = false
		s.add_to_group("xray_ignore")
		add_child(s)
		_spikes.append(s)
	_mat = ShaderMaterial.new()
	_mat.shader = CRACK
	_mat.render_priority = 3
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	_crack = MeshInstance3D.new()
	_crack.mesh = pm
	_crack.material_override = _mat
	_crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crack.visible = false
	add_child(_crack)
	_dust = CPUParticles3D.new()
	_dust.emitting = false
	_dust.amount = 26
	_dust.lifetime = 0.55
	_dust.local_coords = false
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_dust.emission_sphere_radius = 0.35
	_dust.direction = Vector3.UP
	_dust.spread = 38.0
	_dust.initial_velocity_min = 2.0
	_dust.initial_velocity_max = 4.2
	_dust.gravity = Vector3(0, -12, 0)
	_dust.scale_amount_min = 0.6
	_dust.scale_amount_max = 1.7
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.16
	bm.material = _soil()
	_dust.mesh = bm
	add_child(_dust)
	set_physics_process(false)


static func _soil() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.5, 0.38, 0.27)
	return m


static func warm_instanced_materials() -> Array[Material]:
	return [_soil()]


## Đánh một đường từ `from` (mép bụi gai) về phía `to`; vượt quá chỗ Foxy đứng một đoạn
func strike(from: Vector3, to: Vector3) -> void:
	if busy:
		return
	var d := to - from
	d.y = 0.0
	if d.length() < 0.5:
		d = Vector3.FORWARD
	_dir = d.normalized()
	_len = clampf(d.length() + 3.5, 6.0, MAX_LEN)
	busy = true
	_t = 0.0
	_up = 0
	_hit = false
	global_position = from
	global_rotation = Vector3(0, atan2(_dir.x, _dir.z), 0)
	_crack.visible = true
	_crack.scale = Vector3(1.9, 1, _len)
	_crack.position = Vector3(0, 0.07, _len * 0.5)
	_mat.set_shader_parameter("len", _len)
	_mat.set_shader_parameter("seed", randf() * 20.0)
	_mat.set_shader_parameter("fade", 1.0)
	_dust.emitting = true
	Sfx.play_3d(&"lever_gate", global_position, -5.0, 0.06, 1.5)
	set_physics_process(true)


func cancel() -> void:
	busy = false
	set_physics_process(false)
	_dust.emitting = false
	_crack.visible = false
	for s in _spikes:
		s.visible = false


func _physics_process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / (warn * 0.6), 0.0, 1.0)
	var head := _len * (1.0 - pow(1.0 - k, 1.6))
	_mat.set_shader_parameter("front", head)
	_mat.set_shader_parameter("heat", clampf((_t - warn * 0.55) / (warn * 0.45), 0.0, 1.0))
	_dust.position = Vector3(0, 0.1, head)
	if k >= 1.0:
		_dust.emitting = false
	var run := (_t - warn) * run_speed
	if run < 0.0:
		return
	var n := mini(ceili(_len / STEP), _spikes.size())
	while _up < n and _up * STEP <= run:
		_raise(_up)
		_up += 1
	_try_hit(minf(run, _len))
	var over := _t - warn - _len / run_speed
	if over > stay:
		_mat.set_shader_parameter("fade", clampf(1.0 - (over - stay) / 0.5, 0.0, 1.0))
	if over > stay + 0.75:
		cancel()


func _raise(i: int) -> void:
	var s := _spikes[i]
	s.visible = true
	s.position = Vector3(randf_range(-0.16, 0.16), -2.3, (i + 0.5) * STEP)
	s.rotation = Vector3(randf_range(0.0, 0.3), randf() * TAU, randf_range(-0.14, 0.14))
	s.scale = Vector3.ONE * randf_range(0.85, 1.12)
	var tw := create_tween()
	tw.tween_property(s, "position:y", 0.0, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(stay)
	tw.tween_property(s, "position:y", -2.4, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if i % 4 == 0:
		EnemyFx.burst(self, to_global(Vector3(0, 0.2, s.position.z)), Color(0.5, 0.38, 0.27), 7, 4.5)
		Sfx.play_3d(&"wood_break", s.global_position, -5.0, 0.1, 1.25)


## Chỉ trúng ở đoạn rễ VỪA đâm lên (đầu sóng rễ), không phải cả hàng rễ đang đứng
func _try_hit(run: float) -> void:
	if _hit:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var q := to_local(p.global_position)
	if absf(q.x) > HALF_W + 0.35 or q.y > clear_h or q.z < -0.3 or q.z > run + 0.3 or run - q.z > run_speed * 0.12:
		return
	_hit = true
	var side := global_basis.x * (1.0 if q.x >= 0.0 else -1.0)
	EnemyFx.hurt(null, p, damage, p.global_position - side, true)
