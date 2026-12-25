class_name BurnStatus
extends Node

## Trạng thái CHÁY của Foxy (kiểu Minecraft) – node con tên "BurnStatus" gắn vào Foxy lần đầu bị đốt.
## `ignite()` gọi mỗi khung khi Foxy đứng trong dung nham / lửa: cháy mạnh `tick_damage` mỗi `tick_time` s;
## rời nguồn lửa thì còn cháy âm ỉ `afterburn` s (`afterburn_damage` mỗi nhịp). Lửa bám trên người Foxy (hạt + đèn).
## Sát thương cháy trừ thẳng vào `Health.hp` (không đẩy lùi, không bị khoảng bất tử chặn); nhịp cuối làm hết máu thì
## đi qua `Health.damage` để Foxy chết như bình thường. Chỉ nhịp ĐẦU của mỗi lần bắt lửa làm Foxy khựng (state Hurt) –
## các nhịp sau đặt `Foxy3D.suppress_hurt_state` để không bị khựng liên tục.
## `scorch()` (lửa Rồng Đỏ): chỉ mất máu khi ĐANG đứng trong lửa, ra ngoài là hết (không cháy âm ỉ), không bao giờ làm khựng –
## đang vung Búa dựng đá thì vẫn dựng xong.

var tick_damage := 6
var tick_time := 0.5
var afterburn_damage := 3
var _in_fire := 0.0          # > 0: đang đứng trong nguồn lửa (tự giảm – nguồn phải gọi ignite mỗi khung)
var _after := 0.0
var _tick := 0.0
var _first := false
var _fx: CPUParticles3D
var _light: OmniLight3D


static func ignite(body: Node, dmg: int, every: float, after: float, after_dmg: int) -> void:
	if body == null or not is_instance_valid(body):
		return
	var b := body.get_node_or_null("BurnStatus") as BurnStatus
	if b == null:
		b = BurnStatus.new()
		b.name = "BurnStatus"
		body.add_child(b)
	b.tick_damage = dmg
	b.tick_time = every
	b.afterburn_damage = after_dmg
	if b._in_fire <= 0.0 and b._after <= 0.0:
		b._tick = 0.0   # vừa bước vào: trừ máu ngay nhịp đầu
		b._first = true
		Sfx.play(&"fan_wind_wave", -3.0, 0.08, 0.85)
	b._in_fire = 0.12
	b._after = maxf(b._after, after)


## Đứng trong luồng lửa: `dmg` mỗi `every` s, không cháy tiếp khi rời, không ngắt chiêu. Gọi mỗi khung khi còn trong lửa.
static func scorch(body: Node, dmg: int, every: float) -> void:
	if body == null or not is_instance_valid(body):
		return
	var b := body.get_node_or_null("BurnStatus") as BurnStatus
	if b == null:
		b = BurnStatus.new()
		b.name = "BurnStatus"
		body.add_child(b)
	if not b.is_burning():
		Sfx.play(&"fan_wind_wave", -3.0, 0.08, 0.85)
		b._first = false
	b.tick_damage = dmg
	b.tick_time = every
	b._in_fire = maxf(b._in_fire, 0.06)


static func extinguish(body: Node) -> void:
	var b: BurnStatus = body.get_node_or_null("BurnStatus") as BurnStatus if body else null
	if b:
		b._in_fire = 0.0
		b._after = 0.0
		b._set_fx(false)


func is_burning() -> bool:
	return _in_fire > 0.0 or _after > 0.0


func _ready() -> void:
	_fx = CPUParticles3D.new()
	_fx.amount = 24
	_fx.lifetime = 0.55
	_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_fx.emission_sphere_radius = 0.35
	_fx.direction = Vector3.UP
	_fx.spread = 18.0
	_fx.gravity = Vector3(0, 3.5, 0)
	_fx.initial_velocity_min = 0.6
	_fx.initial_velocity_max = 1.6
	_fx.scale_amount_min = 0.6
	_fx.scale_amount_max = 1.2
	var m := SphereMesh.new()
	m.radial_segments = 6   # cầu mặc định của Godot 4.224 tam giác – nhân số hạt thì rất nặng
	m.rings = 3
	m.radius = 0.12
	m.height = 0.24
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.55, 0.1)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.4, 0.05)
	mat.emission_energy_multiplier = 3.0
	m.material = mat
	_fx.mesh = m
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 0.9, 0.4, 1))
	grad.set_color(1, Color(0.8, 0.15, 0.0, 0))
	_fx.color_ramp = grad
	_fx.position = Vector3.UP * 0.7
	_fx.emitting = false
	add_child.call_deferred(_fx)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.5, 0.15)
	_light.omni_range = 3.5
	_light.light_energy = 0.0
	_light.position = Vector3.UP * 0.8
	add_child.call_deferred(_light)


func _physics_process(delta: float) -> void:
	var body := get_parent() as Node3D
	if body == null:
		return
	if not is_burning():
		_tick = maxf(_tick - delta, 0.0)   # ra vào liên tục ở mép lửa cũng không bị trừ dồn
		_set_fx(false)
		return
	_set_fx(true)
	if _fx and _fx.get_parent() == self:
		_fx.global_position = body.global_position + Vector3.UP * 0.7
		_light.global_position = body.global_position + Vector3.UP * 0.8
	var hot := _in_fire > 0.0
	_in_fire = maxf(_in_fire - delta, 0.0)
	if not hot:
		_after = maxf(_after - delta, 0.0)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = tick_time
	_burn(body, tick_damage if hot else afterburn_damage)


func _burn(body: Node3D, amount: int) -> void:
	var h := body.get_node_or_null("Health")
	if h == null or amount <= 0 or bool(h.get("immune")):
		return
	var hp := int(h.get("hp"))
	if hp <= 0:
		return
	if hp - amount <= 0:
		h.set("_invuln", 0.0)
		h.call("damage", amount, body.global_position)
		return
	h.set("hp", hp - amount)
	var quiet := not _first and "suppress_hurt_state" in body
	_first = false
	if quiet:
		body.set("suppress_hurt_state", true)
	h.emit_signal("changed", hp - amount, int(h.get("max_hp")))
	if quiet:
		body.set("suppress_hurt_state", false)
	if body.has_method("trigger_screen_shake"):
		body.call("trigger_screen_shake", 0.03, 0.08)


func _set_fx(on: bool) -> void:
	if _fx and _fx.emitting != on:
		_fx.emitting = on
	if _light:
		_light.light_energy = 1.4 if on else 0.0
