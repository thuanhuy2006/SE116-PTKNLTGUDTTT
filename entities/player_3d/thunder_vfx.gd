class_name ThunderVfx
extends Node3D

## Hiệu ứng sấm sét cho Thần Lôi (Ultimate Búa): tia sét trắng lõi – quầng xanh lam, gấp khúc và phân nhánh
## (dải băng luôn quay mặt về camera, shader cộng sáng nên ăn glow của WorldEnvironment). Hình tia dựng SẴN bằng
## tools/build_thunder_bolts.gd (3 hình mỗi kiểu) – chớp giật = đổi hình + xoay, không dựng đỉnh lúc chạy.
## Ba kiểu:
## - STRIKE: sét giáng từ trời xuống một điểm + chớp sáng, vòng xung kích, tia điện bò trên mặt đất.
## - BURST: nổ sét tại chỗ (đánh thường / chém lướt) – quả cầu chớp + các tia điện bung tỏa ra quanh tâm.
## - RING_STORM: sét giáng liên tục quanh một vòng tròn (hold attack), giữa các điểm giáng có tia điện nối vòng.
## Sát thương do nơi gọi tự xử lý qua `on_impact` (Callable(pos: Vector3)), node này chỉ lo hình ảnh + âm thanh.

enum Mode { STRIKE, BURST, RING_STORM }

const CORE_COLOR := Color(1.0, 1.0, 1.0, 1.0)
const GLOW_COLOR := Color(0.28, 0.55, 1.0, 1.0)

const BOLT_SHADER := preload("res://assets/shaders/thunder_bolt.gdshader")
const SKY: Array[Mesh] = [preload("res://assets/models/fx/thunder/sky_0.res"), preload("res://assets/models/fx/thunder/sky_1.res"),
	preload("res://assets/models/fx/thunder/sky_2.res")]
const ARCS: Array[Mesh] = [preload("res://assets/models/fx/thunder/arcs_0.res"), preload("res://assets/models/fx/thunder/arcs_1.res"),
	preload("res://assets/models/fx/thunder/arcs_2.res")]
const BURST: Array[Mesh] = [preload("res://assets/models/fx/thunder/burst_0.res"), preload("res://assets/models/fx/thunder/burst_1.res"),
	preload("res://assets/models/fx/thunder/burst_2.res")]
const CHAIN: Array[Mesh] = [preload("res://assets/models/fx/thunder/chain_0.res"), preload("res://assets/models/fx/thunder/chain_1.res"),
	preload("res://assets/models/fx/thunder/chain_2.res")]

const GLOW_SHADER_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.36, 0.64, 1.0, 1.0);
uniform float intensity = 1.0;
uniform float star = 0.6;

void vertex() {
	// Billboard giữ tỉ lệ scale của node
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float core = 1.0 - smoothstep(0.0, 0.28, d);
	float glow = pow(clamp(1.0 - d, 0.0, 1.0), 2.6);
	// Tia chớp hình sao 4 cánh mảnh
	float rays = (pow(clamp(1.0 - abs(p.x) * 9.0, 0.0, 1.0), 2.0) + pow(clamp(1.0 - abs(p.y) * 9.0, 0.0, 1.0), 2.0)) * clamp(1.0 - d, 0.0, 1.0) * star;
	vec3 col = glow_color.rgb * (glow + rays * 0.8) + core_color.rgb * core * 1.4;
	ALBEDO = col * intensity * 2.0;
	ALPHA = clamp((glow + core + rays) * intensity, 0.0, 1.0);
}
"""

const RING_SHADER_CODE := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 glow_color : source_color = vec4(0.36, 0.64, 1.0, 1.0);
uniform float intensity = 1.0;
uniform float ring_pos = 0.82;
uniform float ring_width = 0.12;
uniform float fill = 0.18;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float ring = pow(clamp(1.0 - abs(d - ring_pos) / ring_width, 0.0, 1.0), 1.6);
	float inner = clamp(1.0 - d, 0.0, 1.0) * fill;
	vec3 col = glow_color.rgb * (ring + inner) + core_color.rgb * pow(ring, 3.0) * 0.9;
	ALBEDO = col * intensity * 2.0;
	ALPHA = clamp((ring + inner) * intensity, 0.0, 1.0) * step(d, 1.0);
}
"""

static var _glow_shader: Shader = null
static var _ring_shader: Shader = null

## Kiểu hiệu ứng
var mode: Mode = Mode.STRIKE
## Điểm tác động (mặt đất) – STRIKE / BURST / tâm của RING_STORM
var target_pos: Vector3 = Vector3.ZERO
## Bán kính vùng nổ (STRIKE / BURST) hoặc bán kính vòng (RING_STORM)
var radius: float = 1.6
## Độ cao điểm xuất phát tia sét giáng
var sky_height: float = 11.0
## Phóng to toàn bộ hiệu ứng (đòn 2 / chém lướt to hơn)
var power: float = 1.0
## BURST: kèm vài tia sét giáng từ trời quanh tâm
var with_sky_bolts: bool = false
## RING_STORM: số tia giáng / thời lượng / bán kính nổ mỗi tia
var storm_count: int = 12
var storm_duration: float = 1.1
var storm_strike_radius: float = 1.3
## Hướng về phía trước (BURST dồn tia điện về phía này một chút)
var facing: Vector3 = Vector3.ZERO
## Gọi khi tia sét chạm đất (STRIKE / mỗi tia của RING_STORM) hoặc khi nổ (BURST): Callable(pos: Vector3)
var on_impact: Callable = Callable()
## Bỏ âm thanh (tia con của RING_STORM tự phát âm thanh riêng thưa hơn)
var silent: bool = false

var _rng := RandomNumberGenerator.new()
var _t: float = 0.0
var _life: float = 0.55
var _bolt_nodes: Array[MeshInstance3D] = []
var _bolt_mats: Array[ShaderMaterial] = []
var _shape: int = 0
var _regen_t: float = 0.0
var _flash: MeshInstance3D = null
var _flash_mat: ShaderMaterial = null
var _flash2: MeshInstance3D = null
var _flash2_mat: ShaderMaterial = null
var _ring: MeshInstance3D = null
var _ring_mat: ShaderMaterial = null
var _light: OmniLight3D = null
var _impact_done: bool = false
var _storm_next: int = 0
var _storm_points: Array[Vector3] = []


# ---------------------------------------------------------------------------
# Hàm tĩnh tiện dụng
# ---------------------------------------------------------------------------

static func make_bolt_material(core: Color, glow: Color, energy: float = 2.4) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = BOLT_SHADER
	m.set_shader_parameter("core_color", core)
	m.set_shader_parameter("glow_color", glow)
	m.set_shader_parameter("energy", energy)
	return m


static func make_glow_material(core: Color = CORE_COLOR, glow: Color = GLOW_COLOR, star: float = 0.6) -> ShaderMaterial:
	if _glow_shader == null:
		_glow_shader = Shader.new()
		_glow_shader.code = GLOW_SHADER_CODE
	var m := ShaderMaterial.new()
	m.shader = _glow_shader
	m.set_shader_parameter("core_color", core)
	m.set_shader_parameter("glow_color", glow)
	m.set_shader_parameter("star", star)
	return m


static func make_ring_material(core: Color = CORE_COLOR, glow: Color = GLOW_COLOR) -> ShaderMaterial:
	if _ring_shader == null:
		_ring_shader = Shader.new()
		_ring_shader.code = RING_SHADER_CODE
	var m := ShaderMaterial.new()
	m.shader = _ring_shader
	m.set_shader_parameter("core_color", core)
	m.set_shader_parameter("glow_color", glow)
	return m


## Vẽ trước shader lúc vào màn (ShaderWarmup) – 3 shader tạo từ chuỗi
static func warm_materials() -> Array[Material]:
	return [make_bolt_material(CORE_COLOR, GLOW_COLOR, 1.9), make_glow_material(), make_ring_material()]


static func _rand_unit(rng: RandomNumberGenerator) -> Vector3:
	var v := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
	return v.normalized() if v.length_squared() > 0.0001 else Vector3.RIGHT


## Tạo hiệu ứng sét giáng tại `pos` (mặt đất)
static func spawn_strike(host: Node, pos: Vector3, impact_radius: float = 1.6, power_mult: float = 1.0, impact_cb: Callable = Callable(), no_sound: bool = false) -> ThunderVfx:
	var fx := ThunderVfx.new()
	fx.mode = Mode.STRIKE
	fx.target_pos = pos
	fx.radius = impact_radius
	fx.power = power_mult
	fx.on_impact = impact_cb
	fx.silent = no_sound
	return _attach(host, fx)


## Tạo vụ nổ sét tại `pos` (mặt đất)
static func spawn_burst(host: Node, pos: Vector3, burst_radius: float, power_mult: float = 1.0, sky_bolts: bool = false, dir: Vector3 = Vector3.ZERO, impact_cb: Callable = Callable(), no_sound: bool = false) -> ThunderVfx:
	var fx := ThunderVfx.new()
	fx.silent = no_sound
	fx.mode = Mode.BURST
	fx.target_pos = pos
	fx.radius = burst_radius
	fx.power = power_mult
	fx.with_sky_bolts = sky_bolts
	fx.facing = dir
	fx.on_impact = impact_cb
	return _attach(host, fx)


## Bão sét giáng quanh vòng tròn tâm `center`
static func spawn_ring_storm(host: Node, center: Vector3, ring_radius: float, count: int, duration: float, strike_radius: float, impact_cb: Callable = Callable()) -> ThunderVfx:
	var fx := ThunderVfx.new()
	fx.mode = Mode.RING_STORM
	fx.target_pos = center
	fx.radius = ring_radius
	fx.storm_count = maxi(1, count)
	fx.storm_duration = maxf(0.05, duration)
	fx.storm_strike_radius = strike_radius
	fx.on_impact = impact_cb
	return _attach(host, fx)


static func _attach(host: Node, fx: ThunderVfx) -> ThunderVfx:
	fx.name = "ThunderVfx"
	if host == null or not host.is_inside_tree():
		fx.free()
		return null
	host.add_child(fx)
	return fx


# ---------------------------------------------------------------------------
# Vòng đời node
# ---------------------------------------------------------------------------

func _ready() -> void:
	_rng.randomize()
	top_level = true
	global_transform = Transform3D.IDENTITY
	_shape = _rng.randi()
	match mode:
		Mode.STRIKE:
			_life = 0.5 + 0.08 * power
			_add_bolts(0.5 * power)
			_add_bolts(0.2 * power)
			_setup_impact_visuals(radius * 1.15, true)
			_regen_strike()
			_impact()
		Mode.BURST:
			_life = 0.42 + 0.1 * power
			_add_bolts(0.3 * power)
			_setup_impact_visuals(radius, false)
			_regen_burst()
			_impact()
			if with_sky_bolts:
				var n := 2 if power < 1.4 else 3
				for i in range(n):
					var ang := _rng.randf() * TAU
					var off := Vector3(cos(ang), 0.0, sin(ang)) * radius * _rng.randf_range(0.2, 0.6)
					ThunderVfx.spawn_strike(get_parent(), target_pos + off, radius * 0.45, 0.8, Callable(), true)
		Mode.RING_STORM:
			_life = storm_duration + 0.6
			for i in range(storm_count):
				var ang := TAU * float(i) / float(storm_count)
				_storm_points.append(target_pos + Vector3(cos(ang), 0.0, sin(ang)) * radius)
			_storm_points.shuffle()
			_add_bolts(0.22)
			_setup_impact_visuals(radius, false)
			if _flash != null:
				_flash.visible = false
			if _ring_mat != null:
				_ring_mat.set_shader_parameter("ring_pos", 0.9)
				_ring_mat.set_shader_parameter("ring_width", 0.08)
				_ring_mat.set_shader_parameter("fill", 0.06)
			_regen_storm_chain()


func _add_bolts(width: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Bolts"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0   # bề rộng dải băng tính trong shader, AABB của mesh không có
	var m := make_bolt_material(CORE_COLOR, GLOW_COLOR, 1.9)
	m.set_shader_parameter("width", width)
	mi.material_override = m
	add_child(mi)
	_bolt_nodes.append(mi)
	_bolt_mats.append(m)


## Đổi sang hình tia kế tiếp của bộ `shapes`, đặt ở `pos`, quay `yaw`, phóng `scl`
func _pose_bolts(i: int, shapes: Array[Mesh], pos: Vector3, yaw: float, scl: Vector3) -> void:
	_bolt_nodes[i].mesh = shapes[_shape % shapes.size()]
	_bolt_nodes[i].transform = Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(scl), pos)


func _process(delta: float) -> void:
	_t += delta
	match mode:
		Mode.STRIKE:
			_update_strike(delta)
		Mode.BURST:
			_update_burst(delta)
		Mode.RING_STORM:
			_update_storm(delta)
	if _t >= _life:
		queue_free()


func _impact() -> void:
	if _impact_done:
		return
	_impact_done = true
	if on_impact.is_valid():
		on_impact.call(target_pos)
	if silent:
		return
	if mode == Mode.STRIKE:
		Sfx.play_3d(&"thunder_strike", target_pos, -1.0 + 1.5 * (power - 1.0), 0.1, 1.0)
	else:
		Sfx.play_3d(&"thunder_crackle", target_pos, 0.0 + 2.0 * (power - 1.0), 0.1, 1.05 - 0.1 * (power - 1.0))


func _setup_impact_visuals(r: float, sky_glow: bool) -> void:
	_flash_mat = make_glow_material()
	_flash = MeshInstance3D.new()
	_flash.name = "Flash"
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	_flash.mesh = q
	_flash.material_override = _flash_mat
	_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flash)
	_flash.global_position = target_pos + Vector3.UP * 0.7
	_flash.scale = Vector3.ONE * r * 2.4

	if sky_glow:
		_flash2_mat = make_glow_material(CORE_COLOR, GLOW_COLOR, 0.2)
		_flash2 = MeshInstance3D.new()
		_flash2.name = "SkyGlow"
		_flash2.mesh = q
		_flash2.material_override = _flash2_mat
		_flash2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_flash2)
		_flash2.global_position = target_pos + Vector3.UP * sky_height
		_flash2.scale = Vector3.ONE * 3.2

	_ring_mat = make_ring_material()
	_ring_mat.set_shader_parameter("fill", 0.07)
	_ring = MeshInstance3D.new()
	_ring.name = "GroundRing"
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.0, 2.0)
	_ring.mesh = pm
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_ring.global_position = target_pos + Vector3.UP * 0.06
	_ring.scale = Vector3(r * 0.4, 1.0, r * 0.4)

	_light = OmniLight3D.new()
	_light.name = "ThunderLight"
	_light.light_color = Color(0.62, 0.8, 1.0)
	_light.omni_range = maxf(5.0, r * 3.2)
	_light.light_energy = _light_base()
	_light.shadow_enabled = false
	add_child(_light)
	_light.global_position = target_pos + Vector3.UP * 1.4


# --- STRIKE ---

func _regen_strike() -> void:
	_shape += 1
	_pose_bolts(0, SKY, target_pos, _rng.randf() * TAU, Vector3.ONE * sky_height / 11.0)
	_pose_bolts(1, ARCS, target_pos, _rng.randf() * TAU, Vector3.ONE * radius)
	_redraw(1.0)


func _update_strike(delta: float) -> void:
	_regen_t += delta
	# Chớp giật: vài lần dựng lại hình tia trong 0,2 s đầu, sáng tắt không đều
	if _t < 0.22 and _regen_t >= 0.05:
		_regen_t = 0.0
		_regen_strike()
	var a := 1.0
	if _t < 0.22:
		a = [1.0, 0.55, 1.0, 0.75, 1.0][int(_t / 0.045) % 5]
	else:
		a = clampf(1.0 - (_t - 0.22) / maxf(_life - 0.3, 0.05), 0.0, 1.0)
		a *= a
	_redraw(a)
	_update_impact_visuals(a)


# --- BURST ---

func _regen_burst() -> void:
	_shape += 1
	var fwd := Vector3(facing.x, 0.0, facing.z)
	# hình dựng sẵn hơi dồn về +Z: có hướng thì quay theo (lệch nhẹ), không thì quay ngẫu nhiên
	var yaw := atan2(fwd.x, fwd.z) + _rng.randf_range(-0.5, 0.5) if fwd.length_squared() > 0.001 else _rng.randf() * TAU
	_pose_bolts(0, BURST, target_pos + Vector3.UP * 0.75, yaw, Vector3.ONE * radius)
	_redraw(1.0)


func _update_burst(delta: float) -> void:
	_regen_t += delta
	if _t < 0.3 and _regen_t >= 0.045:
		_regen_t = 0.0
		_regen_burst()
	var a := 1.0
	if _t < 0.3:
		a = [1.0, 0.7, 1.0, 0.85][int(_t / 0.04) % 4]
	else:
		a = clampf(1.0 - (_t - 0.3) / maxf(_life - 0.3, 0.05), 0.0, 1.0)
	_redraw(a)
	_update_impact_visuals(a)


# --- RING_STORM ---

func _regen_storm_chain() -> void:
	_shape += 1
	_pose_bolts(0, CHAIN, target_pos, _rng.randf() * TAU, Vector3(radius / 3.5, 1.0, radius / 3.5))


func _update_storm(delta: float) -> void:
	var spawn_end := storm_duration
	while _storm_next < _storm_points.size() and _t >= spawn_end * float(_storm_next) / float(_storm_points.size()):
		var p: Vector3 = _storm_points[_storm_next]
		_storm_next += 1
		# Phát âm thanh thưa (1/2 tia) để không bị rè
		ThunderVfx.spawn_strike(get_parent(), p, storm_strike_radius, 0.85, on_impact, _storm_next % 2 == 0)
	_regen_t += delta
	if _t < storm_duration and _regen_t >= 0.06:
		_regen_t = 0.0
		_regen_storm_chain()
	var a := 1.0 if _t < storm_duration else clampf(1.0 - (_t - storm_duration) / 0.5, 0.0, 1.0)
	a *= 0.75 + 0.25 * sin(_t * 47.0)
	_redraw(a)
	if _ring_mat != null:
		_ring_mat.set_shader_parameter("intensity", a * 0.9)
		_ring.scale = Vector3(radius, 1.0, radius)
	if _light != null:
		_light.light_energy = a * 3.5
		_light.omni_range = radius * 2.2


func _redraw(alpha: float) -> void:
	for i in _bolt_nodes.size():
		_bolt_nodes[i].visible = alpha > 0.001
		_bolt_mats[i].set_shader_parameter("alpha", clampf(alpha, 0.0, 1.0))


func _update_impact_visuals(a: float) -> void:
	var k := clampf(_t / _life, 0.0, 1.0)
	if _flash_mat != null:
		var pop := 1.0 + 0.6 * exp(-_t * 18.0)
		_flash_mat.set_shader_parameter("intensity", a * pop * (0.42 if mode == Mode.BURST else 0.7))
		var fs := (1.1 if mode == Mode.BURST else 1.6) + 0.7 * exp(-_t * 10.0)
		_flash.scale = Vector3.ONE * radius * fs
	if _flash2_mat != null:
		_flash2_mat.set_shader_parameter("intensity", a * 0.7)
	if _ring_mat != null:
		var rk := 1.0 - pow(1.0 - k, 3.0)
		var rs := radius * lerpf(0.3, 1.2, rk)
		_ring.scale = Vector3(rs, 1.0, rs)
		_ring_mat.set_shader_parameter("intensity", (1.0 - k) * 0.85 * minf(power, 1.0))
	if _light != null:
		_light.light_energy = _light_base() * a


func _light_base() -> float:
	return (3.2 if mode == Mode.BURST else 4.5) * power