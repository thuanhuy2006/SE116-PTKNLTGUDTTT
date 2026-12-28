@tool
class_name MothGate
extends StaticBody3D

## Cổng sân Hồ Trăng (trận Bướm đêm): hai TRỤ RỄ cổ thụ xoắn đứng cố định hai bên lối (lúc nào cũng thấy – mốc của sân đấu), ngọn uốn
## vào giữa treo kén đèn. KHÓA: dây gai có nụ mắt tím trồi từ hai chân trụ vào giữa, kén đèn tím. MỞ: nụ mắt lóe rồi tắt, dây gai héo rút
## xuống đất từ giữa ra hai bên, kén đèn chuyển vàng ấm. Chỉ `MothArena` / Cây Trăng đóng mở (không sợ ánh đèn như Gai bóng tối ShadowBramble).
## Trục X cục bộ = bề ngang lối. Mesh dựng sẵn bằng `tools/build_moth_gate.gd`.

const PILLAR := preload("res://assets/models/forest_night/moth_gate/pillar.res")
const VINES: Array[ArrayMesh] = [
	preload("res://assets/models/forest_night/moth_gate/vine_a.res"),
	preload("res://assets/models/forest_night/moth_gate/vine_b.res"),
	preload("res://assets/models/forest_night/moth_gate/vine_c.res")]
const BARK := preload("res://assets/textures/tree_bark_painted.png")
const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")
const C_LOCK := Color(0.72, 0.3, 1.0)
const C_OPEN := Color(1.0, 0.8, 0.36)
const GROW := 0.55
const WITHER := 0.9

## Khoảng cách giữa hai tâm trụ (m) = bề rộng lối tại chỗ đặt
@export var width := 9.0
@export var start_closed := false

var is_open := true
var _shape: CollisionShape3D
var _vines: Array[Node3D] = []
var _order: Array[float] = []      # 0 = sát trụ, 1 = giữa lối
var _k: Array[float] = []          # độ mọc từng dây
var _eye_mat: StandardMaterial3D
var _lamp_mat: StandardMaterial3D
var _lights: Array[OmniLight3D] = []
var _t := 99.0
var _glow := 0.0


func _ready() -> void:
	add_to_group("xray_ignore")
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width + 4.0, 5.0, 1.0)      # ăn vào vách hai bên: vách chặn theo ô 2 m, sát trụ có thể hở một khe lách lọt
	_shape.shape = bs
	_shape.position.y = 2.5
	add_child(_shape)
	_build_pillars()
	_build_vines()
	is_open = not start_closed
	_shape.disabled = is_open
	for i in _k.size():
		_k[i] = 0.0 if is_open else 1.0
	_glow = 0.0 if is_open else 1.0
	_pose()
	set_process(false)


static func bark_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = BARK
	m.albedo_color = Color(2.6, 2.4, 2.4)   # đêm tối, ảnh vỏ cây sẫm: trụ phải nổi khỏi nền
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.6, 0.4, 0.6)
	m.roughness = 1.0
	return m


static func color_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	return m


static func glow_material(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	return m


func _build_pillars() -> void:
	var bark := bark_material()
	var rock := color_material()
	_lamp_mat = glow_material(C_LOCK)
	var pod := SphereMesh.new()
	pod.radius = 0.26
	pod.height = 0.72
	pod.radial_segments = 10
	pod.rings = 6
	for s: float in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.name = "Pillar%s" % ("L" if s < 0.0 else "R")
		piv.position.x = s * width * 0.5
		piv.rotation.y = 0.0 if s < 0.0 else PI
		add_child(piv)
		var mi := MeshInstance3D.new()
		mi.mesh = PILLAR
		mi.set_surface_override_material(0, bark)
		mi.set_surface_override_material(1, rock)
		mi.scale = Vector3.ONE * (1.0 if s < 0.0 else 0.93)
		piv.add_child(mi)
		# kén đèn treo ở ngọn uốn
		var p := MeshInstance3D.new()
		p.mesh = pod
		p.material_override = _lamp_mat
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.position = Vector3(1.85, 3.0, 0.05) * mi.scale
		piv.add_child(p)
		var l := OmniLight3D.new()
		l.omni_range = 5.5
		l.shadow_enabled = false
		l.position = p.position - Vector3(0, 0.5, 0)
		piv.add_child(l)
		_lights.append(l)
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.75
		cy.height = 5.0
		cs.shape = cy
		cs.position = Vector3(s * width * 0.5, 2.5, 0)
		add_child(cs)


func _build_vines() -> void:
	var vm := color_material()
	_eye_mat = glow_material(Color.WHITE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var inner := width - 1.0
	var n := maxi(3, roundi(inner / 1.45))
	for i in n:
		var u := (i + 0.5) / n
		var v := MeshInstance3D.new()
		v.name = "Vine%d" % i
		v.mesh = VINES[i % VINES.size()]
		v.set_surface_override_material(0, vm)
		v.set_surface_override_material(1, _eye_mat)
		v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.position = Vector3((u - 0.5) * inner, 0, (0.38 if i % 2 == 0 else -0.38) + rng.randf_range(-0.1, 0.1))
		v.rotation.y = rng.randf_range(-0.32, 0.32)
		add_child(v)
		_vines.append(v)
		_order.append(1.0 - absf(u - 0.5) * 2.0)
		_k.append(0.0)


func open(_announce := false) -> void:
	if is_open:
		return
	is_open = true
	_shape.set_deferred("disabled", true)
	_t = 0.0
	set_process(true)
	Sfx.play_3d(&"wood_break", global_position, 0.0, 0.04, 0.7)
	Sfx.play_3d(&"checkpoint", global_position, 0.0, 0.02, 0.9)
	for v in _vines:
		SUPPORT_FX.burst(self, v.global_position + Vector3.UP * 1.6, C_OPEN, 12, 2.6, 0.28)


## Mở sẵn, không hiệu ứng (vào lại màn)
func open_now() -> void:
	is_open = true
	_shape.set_deferred("disabled", true)
	_k.fill(0.0)
	_glow = 0.0
	_pose()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_shape.set_deferred("disabled", false)
	_t = 0.0
	set_process(true)
	Sfx.play_3d(&"lever_gate", global_position, 0.0, 0.04, 0.8)
	for v in _vines:
		SUPPORT_FX.burst(self, v.global_position + Vector3.UP * 0.2, C_LOCK, 6, 2.4, 0.26)


func _process(delta: float) -> void:
	_t += delta
	var busy := false
	for i in _vines.size():
		var u: float
		if is_open:
			u = 1.0 - clampf((_t - 0.35 - (1.0 - _order[i]) * 0.55) / WITHER, 0.0, 1.0)
			u = u * u * (3.0 - 2.0 * u)
			busy = busy or u > 0.0
			_k[i] = minf(_k[i], u)
		else:
			u = clampf((_t - _order[i] * 0.4) / GROW, 0.0, 1.0)
			busy = busy or u < 1.0
			# trồi quá đà rồi lún về
			_k[i] = maxf(_k[i] if _k[i] < 1.0 else 0.0, u + 0.16 * sin(u * PI))
			if u >= 1.0:
				_k[i] = 1.0
	_glow = move_toward(_glow, 0.0 if is_open else 1.0, delta * 1.6)
	_pose()
	if not busy and is_equal_approx(_glow, 0.0 if is_open else 1.0):
		set_process(false)


func _pose() -> void:
	for i in _vines.size():
		var k := _k[i]
		_vines[i].visible = k > 0.01
		_vines[i].scale = Vector3(lerpf(0.75, 1.0, minf(k, 1.0)), maxf(k, 0.01), lerpf(0.6, 1.0, minf(k, 1.0)))
		_vines[i].position.y = -0.5 * (1.0 - minf(k, 1.0))
	# lóe sáng lúc vừa mở rồi tắt
	var fl := maxf(0.0, 1.0 - absf(_t - 0.2) * 4.0) if is_open else 0.0
	_eye_mat.albedo_color = Color(1, 1, 1).lerp(Color(0.25, 0.2, 0.3), (1.0 - _glow) * (1.0 - fl)) * (1.0 + 1.5 * fl)
	var c := C_OPEN.lerp(C_LOCK, _glow)
	_lamp_mat.albedo_color = c
	for l in _lights:
		l.light_color = c
		l.light_energy = 1.6
