class_name MothPhantom
extends Node3D

## Pha sương: bướm thật bay ra khỏi sương, làm ĐÚNG đòn quạt phấn của pha 1 (lùi, dựng cánh hết cỡ, khựng, vỗ – cùng động tác, dấu "!",
## tiếng và cách né) nhưng sóng lớn quét hết sân và xé sương (`MothDustWave.big`), rồi tan lại vào sương. Màu TRẮNG BẠC, để không lẫn với
## bóng: cặp mắt tím = bóng sắp lao · đôi cánh trắng bạc = bướm sắp quạt. Pha sương không dạy gì mới, chỉ làm khó thứ pha 1 đã dạy.
## Chỉ là hình (không đánh trúng được). MothArena đặt chỗ và nhịp.

const WAVE := preload("res://entities/bosses/forest/moth_dust_wave.gd")
const SHADER := preload("res://assets/shaders/moth_phantom.gdshader")
const MODEL := preload("res://assets/models/enemies/forest/night_moth/night_moth.glb")
const APPEAR := 0.45
const LEAVE := 0.6
const SIZE := 1.45

var arena: Node
## Bằng quạt phấn pha 1 (NightMoth.fan_windup / fan_lock)
var windup := 1.05
var lock := 0.22
var damage := 10
var dim_part := 0.25

var _t := 0.0
var _fired := false
var _dir := Vector3.BACK
var _piv: Node3D
var _anim: AnimationPlayer
var _mats: Array[ShaderMaterial] = []
var _gather: CPUParticles3D
var _sign: Label3D
var _posed := false


static func silver_material(is_eye: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = 21
	m.set_shader_parameter("eye", 1.0 if is_eye else 0.0)
	return m


static func warm_materials() -> Array[Material]:
	return [silver_material(false), silver_material(true)]


func _ready() -> void:
	add_to_group("moth_dust")   # MothArena._clear_dust dọn cùng
	add_to_group("moth_phantom")
	add_to_group("xray_ignore")
	_piv = Node3D.new()
	add_child(_piv)
	var m := MODEL.instantiate() as Node3D
	_piv.add_child(m)
	_piv.scale = Vector3.ONE * SIZE
	for x in m.find_children("*", "MeshInstance3D", true, false):
		var mi := x as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for g in ["no_highlight", "no_hit_flash", "xray_ignore"]:
			mi.add_to_group(g)
		for i in mi.mesh.get_surface_count():
			var sm := silver_material(i > 0)
			mi.set_surface_override_material(i, sm)
			_mats.append(sm)
	_anim = m.find_children("*", "AnimationPlayer", true, false)[0]
	_anim.play(&"Move")
	_gather = NightMoth.make_gather()
	(_gather.mesh as QuadMesh).material.render_priority = 22
	_gather.position.y = 1.8
	add_child(_gather)
	_sign = Label3D.new()
	_sign.text = "!"
	_sign.font_size = 128
	_sign.pixel_size = 0.011
	_sign.outline_size = 30
	_sign.outline_modulate = Color(0.15, 0.02, 0.0)
	_sign.modulate = ForestEnemy.ALERT_COLOR
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.no_depth_test = true
	_sign.render_priority = 40
	_sign.outline_render_priority = 39
	_sign.position.y = 4.6
	_sign.visible = false
	add_child(_sign)
	_look(100.0)
	_set_alpha(0.0)
	Sfx.play_3d(&"fan_swing", global_position, 2.0, 0.04, 0.6)


func _set_alpha(a: float) -> void:
	for m in _mats:
		m.set_shader_parameter("alpha", a)


func _look(delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p:
		var d := p.global_position - global_position
		d.y = 0.0
		if d.length() > 0.1:
			_dir = d.normalized()
	_piv.rotation.y = rotate_toward(_piv.rotation.y, atan2(_dir.x, _dir.z), 9.0 * delta)


func _physics_process(delta: float) -> void:
	_t += delta
	var w := _t - APPEAR            # thời gian gồng
	if _fired:
		var k := clampf((w - windup - 0.45) / LEAVE, 0.0, 1.0)
		_piv.position.y = 0.4 + 3.0 * k * k
		_set_alpha(1.0 - k)
		_glow(1.0 - k)
		if k >= 1.0:
			queue_free()
		return
	_set_alpha(clampf(_t / APPEAR, 0.0, 1.0))
	_piv.position.y = lerpf(2.6, 0.4, smoothstep(0.0, 1.0, clampf(_t / APPEAR, 0.0, 1.0)))
	if w < windup - lock:
		_look(delta)
	if w < 0.0:
		return
	if not _posed:
		_posed = true
		_gather.emitting = true
		_anim.speed_scale = 0.87 / (windup * 0.5)
		_anim.play(&"Telegraph", 0.12)
		Sfx.play_3d(&"gun_kameha_charge", global_position, 2.0, 0.03, 1.35)
		Sfx.play_3d(&"roar_moth", global_position, -4.0, 0.04, 1.3)
	if w < windup * 0.4:
		global_position -= _piv.global_basis.z.normalized() * 2.6 * delta
	_glow(clampf(w / (windup * 0.6), 0.0, 1.0))
	_piv.scale = Vector3.ONE * SIZE * (1.0 + 0.14 * clampf(w / (windup * 0.5), 0.0, 1.0))
	_piv.position.x = 0.07 * sin(w * 95.0) if w > windup - lock else 0.0
	_sign.visible = true
	_sign.modulate = ForestEnemy.ALERT_BRIGHT_COLOR if w > windup - lock else ForestEnemy.ALERT_COLOR
	if w >= windup:
		_fire()


func _glow(v: float) -> void:
	for m in _mats:
		m.set_shader_parameter("glow", v)


func _fire() -> void:
	_fired = true
	_sign.visible = false
	_gather.emitting = false
	_anim.speed_scale = 1.0
	_anim.play(&"Attack", 0.03)
	Sfx.play_3d(&"fan_wind_wave", global_position, 5.0, 0.03, 0.75)
	Sfx.play_3d(&"fan_tornado", global_position, 1.0, 0.03, 1.0)
	if arena and arena.get("boss"):
		(arena.get("boss") as Node).call("shake_camera", 0.28)
	var wv := WAVE.new() as MothDustWave
	wv.name = "GreatWave"
	wv.arena = arena
	wv.big = true
	wv.damage = damage
	wv.dim_part = dim_part
	arena.add_child(wv)
	wv.global_position = Vector3(global_position.x, arena.global_position.y, global_position.z)
	wv.global_rotation = Vector3(0, _piv.global_rotation.y, 0)
