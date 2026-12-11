class_name FanWindDragonUlt
extends Node3D

## Tuyệt kỹ Quạt – Rồng Gió (chạy sau cutscene `Cut_Scene_Fan`):
## 1. EMERGE: Foxy biến mất, Rồng Gió (`WindDragon_Fly.glb`) trồi lên từ chỗ Foxy đứng, bão cát cuộn quanh.
## 2. CONTROL (`control_time` 3,5 s (12/2026: rút ngắn, nhịp lốc `capture_tick_damage` 20 để giữ tổng ~500)): người chơi điều khiển rồng bay (WASD). Quái thường trong bán kính
##    `suck_radius` (= bán kính hút của lốc xoáy Skill E Quạt) bị hút lên xoay quanh đầu rồng. Boss không bị hút.
## 3. ASCEND: rồng ngóc đầu bay thẳng lên trời (mang theo quái).
## 4. DIVE: rồng trút thẳng xuống đất tại chỗ Foxy (thân Foxy ẩn đi theo rồng ở mặt đất).
## 5. BLAST: nổ thành quả cầu gió xoáy khổng lồ (gần bằng khung hình), quái văng ra xa + nhận sát thương,
##    Foxy hiện ra ở tâm vụ nổ, quả cầu mờ dần.
## Trong suốt tuyệt kỹ Foxy bất tử (`Foxy3D.ult_invulnerable`).
## `player_done` = true khi người chơi được điều khiển Foxy lại (state Ultimate thoát), node tự hủy sau khi cầu mờ hết.

const DRAGON_SCENE := preload("res://assets/models/WindDragon/WindDragon_Fly.glb")
const THUNDER_VFX := preload("res://entities/player_3d/thunder_vfx.gd")

enum Phase { EMERGE, CONTROL, ASCEND, DIVE, BLAST }

## Thời gian người chơi điều khiển rồng (s)
var control_time: float = 3.5
## Bán kính hút quái quanh rồng (m) – bằng bán kính hút lốc xoáy Skill E Quạt
var suck_radius: float = 6.5
## Tốc độ bay của rồng (m/s)
var fly_speed: float = 12.5
## Độ cao đầu rồng khi bay (m)
var fly_height: float = 6.0
## Chiều dài rồng trong game (m)
var dragon_length: float = 25.0
## Bán kính tối đa quả cầu nổ (m)
var blast_radius: float = 16.0
## Bán kính bão cát (hình ảnh)
var storm_radius: float = 16.5
## Quái bị hút: sát thương mỗi nhịp và khoảng cách giữa các nhịp (s)
var capture_tick_damage: float = 20.0
var capture_tick_interval: float = 0.25
## Hệ số phóng camera lúc nổ để thấy trọn quả cầu
var blast_camera_zoom_mult: float = 2
## Sát thương vụ nổ lên mỗi quái trong cầu
var blast_damage: float = 120.0
## Lực văng quái khi nổ (m/s)
var blast_push: float = 22.0
## Hệ số phóng camera ra trong lúc cưỡi rồng
var camera_zoom_mult: float = 1.2

var foxy: Foxy3D = null
var player_done: bool = false
var phase: Phase = Phase.EMERGE

const EMERGE_TIME := 0.6
const ASCEND_TIME := 0.9
const TOP_HOLD := 0.15
const DIVE_TIME := 0.4
const BLAST_GROW := 0.35
const BLAST_HOLD := 0.2
const BLAST_FADE := 1.0
const PLAYER_RETURN_AFTER := 0.45

const SAND_COLOR := Color(0.86, 0.72, 0.48, 1.0)

const SAND_RIBBON_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 sand_color : source_color = vec4(0.86, 0.72, 0.48, 1.0);
uniform float alpha = 0.55;
uniform float speed = 1.6;
uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// Nhiễu lặp lại theo chu kỳ `period` trên trục x để không lộ mối nối quanh trụ
float pnoise(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(vec2(mod(i.x, period), i.y));
	float b = hash(vec2(mod(i.x + 1.0, period), i.y));
	float c = hash(vec2(mod(i.x, period), i.y + 1.0));
	float d = hash(vec2(mod(i.x + 1.0, period), i.y + 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float u = fract(UV.x + TIME * speed * 0.22 + seed);
	float n = pnoise(vec2(u * 16.0, UV.y * 3.0 + seed * 7.0), 16.0) * 0.6
		+ pnoise(vec2(u * 40.0, UV.y * 7.0 + seed * 3.0), 40.0) * 0.4;
	float streak = smoothstep(0.34, 0.75, n);
	float edge = smoothstep(0.0, 0.22, UV.y) * smoothstep(1.0, 0.78, UV.y);
	ALBEDO = sand_color.rgb * (0.75 + 0.45 * n);
	ALPHA = clamp(streak * edge * alpha, 0.0, 1.0);
}
"""

const NOISE_FUNCS := """
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float pnoise(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(vec2(mod(i.x, period), i.y));
	float b = hash(vec2(mod(i.x + 1.0, period), i.y));
	float c = hash(vec2(mod(i.x, period), i.y + 1.0));
	float d = hash(vec2(mod(i.x + 1.0, period), i.y + 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
"""

## Quả cầu gió kiểu Rasengan: đặc, lõi trắng sáng ở giữa, xoáy nét gió xanh chằng chịt, mép xanh đậm
const BLAST_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 mid_color : source_color = vec4(0.60, 0.87, 1.0, 1.0);
uniform vec4 edge_color : source_color = vec4(0.20, 0.52, 0.97, 1.0);
uniform float intensity = 1.0;
uniform float swirl_speed = 1.0;
""" + NOISE_FUNCS + """
void fragment() {
	vec3 n = normalize(NORMAL);
	float facing = clamp(n.z, 0.0, 1.0);
	vec2 q = n.xy;
	float r = length(q);
	float ang = (atan(q.y, q.x) + 3.14159265) / 6.2831853;
	float sw = fract(ang + r * 0.9 - TIME * swirl_speed * 0.35);
	float sw2 = fract(ang - r * 0.6 + TIME * swirl_speed * 0.22);
	float l1 = pnoise(vec2(sw * 24.0, r * 26.0), 24.0);
	float l2 = pnoise(vec2(sw * 48.0, r * 60.0 - TIME * 3.0), 48.0);
	float l3 = pnoise(vec2(sw2 * 36.0, r * 40.0 + TIME * 2.0), 36.0);
	float streaks = smoothstep(0.6, 0.9, l1) * 0.55 + smoothstep(0.64, 0.92, l2) * 0.5 + smoothstep(0.68, 0.95, l3) * 0.4;
	float swirl_band = smoothstep(0.35, 0.75, pnoise(vec2(sw * 6.0, r * 5.0), 6.0));
	vec3 col = mix(edge_color.rgb, mid_color.rgb, smoothstep(0.05, 0.8, facing));
	col = mix(col, edge_color.rgb * 1.1, swirl_band * 0.35 * (1.0 - facing * 0.6));
	col += vec3(0.88, 0.97, 1.0) * streaks * (0.55 + 0.45 * (1.0 - facing));
	col = mix(col, core_color.rgb, smoothstep(0.8, 0.99, facing));
	ALBEDO = col * 1.12;
	ALPHA = clamp(intensity, 0.0, 1.0);
}
"""

## Quầng khói xám mờ quanh quả cầu (billboard)
const SMOKE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

uniform float intensity = 1.0;
""" + NOISE_FUNCS + """
void vertex() {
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
	float ang = (atan(p.y, p.x) + 3.14159265) / 6.2831853;
	float n = pnoise(vec2(ang * 10.0 + TIME * 0.15, d * 5.0 - TIME * 0.6), 10.0) * 0.6
		+ pnoise(vec2(ang * 22.0 - TIME * 0.25, d * 11.0), 22.0) * 0.4;
	float inner = smoothstep(0.6, 0.7, d);
	float outer = 1.0 - smoothstep(0.78 + n * 0.12, 1.0, d);
	float halo = inner * outer;
	vec3 col = mix(vec3(0.72, 0.9, 0.92), vec3(0.42, 0.43, 0.46), smoothstep(0.66, 0.86, d));
	ALBEDO = col * (0.85 + 0.3 * n);
	ALPHA = clamp(halo * (0.55 + 0.45 * n) * intensity, 0.0, 1.0);
}
"""

## Vết chém gió nhỏ trên quái bị hút (billboard, vòng cung trắng xanh)
const SLASH_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;

uniform float intensity = 1.0;
uniform float rot = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float c = cos(rot);
	float s = sin(rot);
	p = vec2(c * p.x - s * p.y, s * p.x + c * p.y);
	float d = length(p + vec2(0.0, 0.55));
	float arc = 1.0 - smoothstep(0.0, 0.07, abs(d - 0.85));
	float span = smoothstep(0.85, 0.2, abs(p.x));
	float a = arc * span;
	ALBEDO = mix(vec3(0.45, 0.85, 1.0), vec3(1.0), a) * 2.0;
	ALPHA = clamp(a * intensity, 0.0, 1.0);
}
"""

static var _ribbon_shader: Shader = null
static var _blast_shader: Shader = null

var _t: float = 0.0
var _anchor: Vector3 = Vector3.ZERO
var _yaw_dir: Vector3 = Vector3.FORWARD
var _head_pos: Vector3 = Vector3.ZERO
var _head_dir: Vector3 = Vector3.FORWARD
var _ascend_from: Vector3 = Vector3.ZERO
var _top_pos: Vector3 = Vector3.ZERO

var _dragon_root: Node3D = null
var _model: Node3D = null
var _storm_root: Node3D = null
var _ribbons: Array[MeshInstance3D] = []
var _ribbon_mats: Array[ShaderMaterial] = []
var _grains_mm: MultiMesh = null
var _grains: Array[Dictionary] = []
var _storm_light: OmniLight3D = null
var _storm_fade: float = 0.0

var _captured: Dictionary = {}   # instance_id -> {node, phys, proc, slot}
## Quái không cuốn lên được (tinh anh / quái lớn không bị đẩy / BOSS) nằm trong vùng lốc: đứng tại chỗ nhưng vẫn bị gió
## cắt theo nhịp như quái bị cuốn (12/2026 – trước đây không mất máu gì). Boss nhiều phần nhận đòn (Rồng Đỏ) chỉ tính
## 1 nhịp / lần cho cả con.
var _cut_ticks: Dictionary = {}  # instance_id -> giây tới nhịp sau
var _capture_slot: int = 0

var _blast_root: Node3D = null
var _blast_shell: MeshInstance3D = null
var _blast_mat: ShaderMaterial = null
var _blast_ring: MeshInstance3D = null
var _blast_ring_mat: ShaderMaterial = null
var _blast_light: OmniLight3D = null

var _saved_zoom: float = 1.0
var _loop_playing: bool = false
var _finished_cleanup: bool = false
var _smoke: MeshInstance3D = null
var _smoke_mat: ShaderMaterial = null
var _slashes: Array[Dictionary] = []
static var _slash_shader: Shader = null
static var _smoke_shader: Shader = null


static func _make_shaders() -> void:
	if _ribbon_shader != null:
		return
	_ribbon_shader = Shader.new()
	_ribbon_shader.code = SAND_RIBBON_SHADER
	_blast_shader = Shader.new()
	_blast_shader.code = BLAST_SHADER
	_smoke_shader = Shader.new()
	_smoke_shader.code = SMOKE_SHADER
	_slash_shader = Shader.new()
	_slash_shader.code = SLASH_SHADER


## Vẽ trước shader lúc vào màn (ShaderWarmup) – 4 shader tạo từ chuỗi
static func warm_materials() -> Array[Material]:
	_make_shaders()
	var out: Array[Material] = []
	for sh: Shader in [_ribbon_shader, _blast_shader, _smoke_shader, _slash_shader]:
		var m := ShaderMaterial.new()
		m.shader = sh
		out.append(m)
	return out


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	if foxy == null:
		push_warning("FanWindDragonUlt: chưa gán foxy")
		queue_free()
		return
	_anchor = foxy.global_position
	var f := foxy.forward()
	f.y = 0.0
	_yaw_dir = f.normalized() if f.length_squared() > 0.0001 else Vector3.BACK
	_head_dir = _yaw_dir
	_head_pos = _anchor + Vector3.UP * 0.4

	# Foxy ẩn đi, bất tử, trôi trên mặt đất dưới đầu rồng (camera bám theo Foxy)
	foxy.ult_invulnerable = true
	if foxy.visual_root != null:
		foxy.visual_root.visible = false
	foxy.movement_enabled = true
	foxy.ignore_gravity = true
	foxy.velocity = Vector3.ZERO
	_saved_zoom = foxy.get_camera_zoom()
	foxy.set_camera_zoom(_saved_zoom * camera_zoom_mult, 0.7)

	_build_dragon()
	_build_storm()
	_apply_dragon_pose()

	Sfx.play(&"boss_roar", -2.0, 0.03, 1.35)
	Sfx.play(&"fan_wind_wave", 0.0, 0.05, 0.75)
	Sfx.start_loop(&"fan_tornado", -5.0)
	_loop_playing = true
	foxy.trigger_screen_shake(0.18, 0.35, 40.0)


func _build_dragon() -> void:
	_dragon_root = Node3D.new()
	_dragon_root.name = "WindDragon"
	add_child(_dragon_root)
	_model = DRAGON_SCENE.instantiate() as Node3D
	_dragon_root.add_child(_model)
	var s := dragon_length / 62.0
	# Model nhìn theo +X, đầu ở xương "head" (33,6 đơn vị từ gốc) → xoay +90° quanh Y để nhìn theo -Z,
	# dời model để đầu rồng nằm đúng gốc `_dragon_root`
	var head_local := Vector3(33.6, 0.0, 0.0)
	for sk in _model.find_children("*", "Skeleton3D", true, false):
		var s3 := sk as Skeleton3D
		var hb := s3.find_bone("head")
		if hb >= 0:
			head_local = (_model.global_transform.affine_inverse() * s3.global_transform) * s3.get_bone_global_rest(hb).origin
		break
	var mb := Basis(Vector3.UP, deg_to_rad(90.0)).scaled(Vector3.ONE * s)
	_model.transform = Transform3D(mb, -(mb * head_local))
	for ap in _model.find_children("*", "AnimationPlayer", true, false):
		var player := ap as AnimationPlayer
		var names := player.get_animation_list()
		if names.size() > 0:
			var anim := player.get_animation(names[0])
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
			player.play(names[0])
		break
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_storm() -> void:
	_make_shaders()
	_storm_root = Node3D.new()
	_storm_root.name = "SandStorm"
	add_child(_storm_root)
	# 4 dải cát xoáy hình phễu quanh rồng
	var specs := [
		[storm_radius * 0.5, storm_radius * 0.72, 7.8, 0.0, 2.2, 0.8],
		[storm_radius * 0.78, storm_radius * 0.95, 10.2, 1.2, -1.7, 0.7],
		[storm_radius * 0.35, storm_radius * 0.55, 12.6, 3.6, 2.8, 0.7],
		[storm_radius * 0.95, storm_radius * 1.05, 4.8, 0.0, 1.3, 0.65],
		[storm_radius * 0.62, storm_radius * 0.85, 9.0, 0.6, -2.4, 0.75],
		[storm_radius * 0.2, storm_radius * 0.4, 14.0, 0.0, 3.2, 0.6],
	]
	for i in range(specs.size()):
		var sp: Array = specs[i]
		var cm := CylinderMesh.new()
		cm.bottom_radius = sp[0]
		cm.top_radius = sp[1]
		cm.height = sp[2]
		cm.cap_top = false
		cm.cap_bottom = false
		cm.radial_segments = 40
		cm.rings = 2
		var mat := ShaderMaterial.new()
		mat.shader = _ribbon_shader
		mat.set_shader_parameter("sand_color", SAND_COLOR)
		mat.set_shader_parameter("alpha", sp[5])
		mat.set_shader_parameter("speed", sp[4])
		mat.set_shader_parameter("seed", float(i) * 0.37)
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0.0, sp[2] * 0.5 + sp[3], 0.0)
		_storm_root.add_child(mi)
		_ribbons.append(mi)
		_ribbon_mats.append(mat)

	# Hạt cát bay vòng (MultiMesh billboard)
	var grain_mat := StandardMaterial3D.new()
	grain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grain_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	grain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grain_mat.albedo_color = Color(SAND_COLOR.r, SAND_COLOR.g, SAND_COLOR.b, 0.85)
	grain_mat.vertex_color_use_as_albedo = true
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22)
	q.material = grain_mat
	_grains_mm = MultiMesh.new()
	_grains_mm.transform_format = MultiMesh.TRANSFORM_3D
	_grains_mm.use_colors = true
	_grains_mm.mesh = q
	var count := 700
	_grains_mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(count):
		_grains.append({
			"ang": rng.randf() * TAU,
			"r": rng.randf_range(1.0, storm_radius * 1.05),
			"h": rng.randf_range(0.1, 13.0),
			"spd": rng.randf_range(1.4, 3.4) * (1.0 if rng.randf() < 0.8 else -1.0),
			"bob": rng.randf() * TAU,
			"sz": rng.randf_range(0.6, 1.8),
		})
		var shade := rng.randf_range(0.75, 1.1)
		_grains_mm.set_instance_color(i, Color(shade, shade * 0.95, shade * 0.85, rng.randf_range(0.5, 0.95)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _grains_mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 30, 40))
	_storm_root.add_child(mmi)

	_storm_light = OmniLight3D.new()
	_storm_light.light_color = Color(0.55, 0.85, 1.0)
	_storm_light.light_energy = 1.6
	_storm_light.omni_range = 26.0
	_storm_light.position = Vector3(0.0, 6.0, 0.0)
	_storm_root.add_child(_storm_light)


func _physics_process(delta: float) -> void:
	_t += delta
	match phase:
		Phase.EMERGE:
			_update_emerge(delta)
		Phase.CONTROL:
			_update_control(delta)
		Phase.ASCEND:
			_update_ascend(delta)
		Phase.DIVE:
			_update_dive(delta)
		Phase.BLAST:
			_update_blast(delta)
	if phase != Phase.BLAST:
		_update_storm(delta, 1.0)
		_update_captured(delta)
		_apply_dragon_pose()


func _set_phase(p: Phase) -> void:
	phase = p
	_t = 0.0


# --- EMERGE ---
func _update_emerge(_delta: float) -> void:
	var k := clampf(_t / EMERGE_TIME, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	_anchor = foxy.global_position
	_head_pos = _anchor + _yaw_dir * (4.5 * e) + Vector3.UP * lerpf(0.4, fly_height, e)
	# Ngóc lên rồi bình lại
	var pitch := lerpf(70.0, 0.0, e)
	_head_dir = (_yaw_dir * cos(deg_to_rad(pitch)) + Vector3.UP * sin(deg_to_rad(pitch))).normalized()
	_storm_fade = e
	if k >= 1.0:
		_set_phase(Phase.CONTROL)


# --- CONTROL ---
func _update_control(delta: float) -> void:
	var dir := foxy.get_move_direction()
	dir.y = 0.0
	if dir.length_squared() > 0.0001:
		dir = dir.normalized()
		_yaw_dir = _yaw_dir.slerp(dir, clampf(delta * 5.5, 0.0, 1.0)).normalized()
		foxy.velocity = Vector3(dir.x * fly_speed, 0.0, dir.z * fly_speed)
	else:
		foxy.velocity = foxy.velocity.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))
		foxy.velocity.y = 0.0
	foxy.face_direction(_yaw_dir, true)
	_anchor = foxy.global_position
	var wave := sin(_t * 3.2) * 0.8
	_head_pos = _head_pos.lerp(_anchor + _yaw_dir * 4.5 + Vector3.UP * (fly_height + wave), clampf(delta * 10.0, 0.0, 1.0))
	var tilt := sin(_t * 2.1) * 0.08
	_head_dir = _head_dir.slerp((_yaw_dir + Vector3.UP * tilt).normalized(), clampf(delta * 6.0, 0.0, 1.0)).normalized()
	_capture_enemies()
	_cut_uncapturable(delta)
	if _t >= control_time:
		foxy.velocity = Vector3.ZERO
		_ascend_from = _head_pos
		_top_pos = _anchor + Vector3.UP * 45.0 + _yaw_dir * 3.0
		Sfx.play(&"boss_roar", -1.0, 0.03, 1.5)
		Sfx.play(&"fan_wind_wave", 0.0, 0.05, 0.6)
		_set_phase(Phase.ASCEND)


# --- ASCEND ---
func _update_ascend(_delta: float) -> void:
	foxy.velocity = Vector3.ZERO
	var k := clampf(_t / ASCEND_TIME, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	_head_pos = _ascend_from.lerp(_top_pos, e)
	var pitch := lerpf(0.0, 82.0, clampf(k * 2.2, 0.0, 1.0))
	_head_dir = (_yaw_dir * cos(deg_to_rad(pitch)) + Vector3.UP * sin(deg_to_rad(pitch))).normalized()
	_storm_fade = 1.0 - k * 0.6
	if _t >= ASCEND_TIME + TOP_HOLD:
		_set_phase(Phase.DIVE)


# --- DIVE ---
func _update_dive(_delta: float) -> void:
	foxy.velocity = Vector3.ZERO
	var k := clampf(_t / DIVE_TIME, 0.0, 1.0)
	var e := k * k
	var ground := foxy.project_to_ground(_anchor)
	_head_pos = _top_pos.lerp(ground, e)
	# Lật đầu cắm thẳng xuống
	var pitch := lerpf(82.0, -88.0, clampf(k * 3.0, 0.0, 1.0))
	_head_dir = (_yaw_dir * cos(deg_to_rad(pitch)) + Vector3.UP * sin(deg_to_rad(pitch))).normalized()
	_storm_fade = 0.4
	if k >= 1.0:
		_begin_blast(ground)


# --- BLAST ---
func _begin_blast(center: Vector3) -> void:
	_set_phase(Phase.BLAST)
	_anchor = center
	if _loop_playing:
		Sfx.stop_loop(&"fan_tornado")
		_loop_playing = false
	Sfx.play(&"ult_big_explosion", 2.0, 0.03, 0.9)
	Sfx.play(&"fan_wind_wave", 2.0, 0.03, 0.55)
	foxy.trigger_screen_shake(0.55, 0.6, 38.0)
	# Bắt đầu từ mức zoom lúc cưỡi rồng, lùi ra theo quả cầu đang nở rồi cuối vụ nổ zoom lại vào Foxy
	foxy.set_camera_zoom(_saved_zoom * blast_camera_zoom_mult, BLAST_GROW + 0.15)

	if _dragon_root != null:
		_dragon_root.queue_free()
		_dragon_root = null
	if _storm_root != null:
		_storm_root.queue_free()
		_storm_root = null

	# Foxy hiện ra ở tâm vụ nổ
	foxy.global_position = center + Vector3.UP * 0.05
	foxy.velocity = Vector3.ZERO
	if foxy.visual_root != null:
		foxy.visual_root.visible = true
	if foxy.animator != null:
		foxy.animator.play(&"idle", 0.1, 1.0, true)

	_build_blast(center)
	_release_and_blast(center)


func _build_blast(center: Vector3) -> void:
	_make_shaders()
	_blast_root = Node3D.new()
	_blast_root.name = "WindBlast"
	add_child(_blast_root)
	_blast_root.global_position = center + Vector3.UP * 0.5

	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 48
	sm.rings = 24
	_blast_mat = ShaderMaterial.new()
	_blast_mat.shader = _blast_shader
	_blast_shell = MeshInstance3D.new()
	_blast_shell.mesh = sm
	_blast_shell.material_override = _blast_mat
	_blast_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blast_root.add_child(_blast_shell)
	_blast_shell.scale = Vector3.ONE * 0.3

	_smoke_mat = ShaderMaterial.new()
	_smoke_mat.shader = _smoke_shader
	_smoke_mat.render_priority = -1
	_smoke = MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(2.0, 2.0)
	_smoke.mesh = sq
	_smoke.material_override = _smoke_mat
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blast_root.add_child(_smoke)
	_smoke.scale = Vector3.ONE * 0.5

	_blast_ring_mat = THUNDER_VFX.make_ring_material(Color(0.95, 1.0, 1.0), Color(0.35, 0.8, 1.0))
	_blast_ring_mat.set_shader_parameter("fill", 0.05)
	_blast_ring = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.0, 2.0)
	_blast_ring.mesh = pm
	_blast_ring.material_override = _blast_ring_mat
	_blast_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blast_ring)
	_blast_ring.global_position = center + Vector3.UP * 0.06

	_blast_light = OmniLight3D.new()
	_blast_light.light_color = Color(0.6, 0.88, 1.0)
	_blast_light.omni_range = blast_radius * 2.2
	_blast_light.light_energy = 1.4
	_blast_root.add_child(_blast_light)


func _update_blast(_delta: float) -> void:
	var grow := clampf(_t / BLAST_GROW, 0.0, 1.0)
	var ge := 1.0 - pow(1.0 - grow, 3.0)
	var fade := clampf((_t - BLAST_GROW - BLAST_HOLD) / BLAST_FADE, 0.0, 1.0)
	var alpha := 1.0 - fade * fade
	if _blast_shell != null:
		_blast_shell.scale = Vector3.ONE * lerpf(0.3, blast_radius, ge) * (1.0 + 0.05 * fade)
		_blast_mat.set_shader_parameter("intensity", alpha)
	if _smoke != null:
		# Quầng khói to hơn cầu ~1,5 lần, nở ra và mờ dần cùng cầu
		_smoke.scale = Vector3.ONE * lerpf(0.5, blast_radius * 1.5, ge) * (1.0 + 0.12 * fade)
		_smoke_mat.set_shader_parameter("intensity", (1.0 - fade) * 0.95)
	if _blast_ring != null:
		var rk := clampf(_t / (BLAST_GROW + 0.5), 0.0, 1.0)
		var rs := blast_radius * lerpf(0.3, 1.35, 1.0 - pow(1.0 - rk, 2.0))
		_blast_ring.scale = Vector3(rs, 1.0, rs)
		_blast_ring_mat.set_shader_parameter("intensity", (1.0 - rk) * 0.45)
	if _blast_light != null:
		_blast_light.light_energy = 1.4 * alpha
	if not player_done and _t >= PLAYER_RETURN_AFTER:
		_restore_player()
	if _t >= BLAST_GROW + BLAST_HOLD + BLAST_FADE:
		foxy.set_camera_zoom(_saved_zoom, 0.9)
		queue_free()


func _release_and_blast(center: Vector3) -> void:
	# Thả quái bị hút: trả xử lý, đặt quanh tâm rồi văng ra
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for id: int in _captured.keys():
		var info: Dictionary = _captured[id]
		if not is_instance_id_valid(id):
			continue
		var enemy := instance_from_id(id) as Node3D
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		var ang := rng.randf() * TAU
		enemy.global_position = foxy.project_to_ground(center + Vector3(cos(ang), 0.0, sin(ang)) * rng.randf_range(1.0, 2.2)) + Vector3.UP * 0.2
		enemy.set_physics_process(bool(info["phys"]))
		enemy.set_process(bool(info["proc"]))
	var captured_ids := _captured.keys()
	_captured.clear()

	var hit_ids: Dictionary = {}
	var targets: Array[Node3D] = foxy.find_enemies_in_sphere(center + Vector3.UP * 0.8, blast_radius)
	for id in captured_ids:
		if is_instance_id_valid(id):
			var n := instance_from_id(id) as Node3D
			if n != null and is_instance_valid(n):
				targets.append(n)
	for enemy in targets:
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		var iid := enemy.get_instance_id()
		if hit_ids.has(iid):
			continue
		hit_ids[iid] = true
		if not enemy.is_in_group("enemy"):
			if enemy.has_method("on_tail_hit"):
				enemy.call("on_tail_hit", center, false)
			continue
		var diff := enemy.global_position - center
		diff.y = 0.0
		var push_dir := diff.normalized() if diff.length_squared() > 0.01 else Vector3(cos(float(iid % 628) * 0.01), 0.0, sin(float(iid % 628) * 0.01))
		var vel := push_dir * blast_push + Vector3.UP * 7.0
		foxy.apply_enemy_displacement(enemy, vel, 0.9)
		var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
		if hurt != null:
			hurt.take_damage(push_dir, blast_damage)
		elif enemy.has_method("take_damage"):
			enemy.call("take_damage", blast_damage)
		foxy.apply_enemy_displacement(enemy, vel, 0.9)
		foxy.attack_landed.emit(enemy)


func _restore_player() -> void:
	player_done = true
	foxy.ult_invulnerable = false
	foxy.movement_enabled = true
	foxy.ignore_gravity = false
	if foxy.visual_root != null:
		foxy.visual_root.visible = true
	if phase != Phase.BLAST:
		foxy.set_camera_zoom(_saved_zoom, 0.8)


## Hủy giữa chừng (Foxy chết / state Ultimate bị thoát sớm): trả quái, hiện Foxy, xóa rồng
func abort() -> void:
	if _finished_cleanup:
		return
	for id: int in _captured.keys():
		if not is_instance_id_valid(id):
			continue
		var enemy := instance_from_id(id) as Node3D
		if enemy != null and is_instance_valid(enemy):
			var info: Dictionary = _captured[id]
			enemy.set_physics_process(bool(info["phys"]))
			enemy.set_process(bool(info["proc"]))
	_captured.clear()
	if not player_done:
		_restore_player()
	queue_free()


func _exit_tree() -> void:
	if _loop_playing:
		Sfx.stop_loop(&"fan_tornado")
		_loop_playing = false
	if foxy != null and is_instance_valid(foxy):
		if not player_done:
			_restore_player()
		if phase == Phase.BLAST and foxy.is_inside_tree():
			foxy.set_camera_zoom(_saved_zoom, 0.6)
	_finished_cleanup = true


# --- Bão cát + hút quái ---

func _storm_center() -> Vector3:
	return Vector3(_head_pos.x, _anchor.y, _head_pos.z)


func _update_storm(delta: float, _k: float) -> void:
	if _storm_root == null:
		return
	_storm_root.global_position = _storm_center() if phase != Phase.ASCEND and phase != Phase.DIVE else Vector3(_anchor.x, _anchor.y, _anchor.z)
	var sc := maxf(0.05, _storm_fade)
	_storm_root.scale = Vector3(sc, sc, sc)
	for i in range(_ribbons.size()):
		_ribbons[i].rotation.y += delta * (1.8 + float(i) * 0.6) * (1.0 if i % 2 == 0 else -1.0)
	if _storm_light != null:
		_storm_light.light_energy = 1.6 * _storm_fade
	if _grains_mm == null:
		return
	var tnow := float(Time.get_ticks_msec()) * 0.001
	for i in range(_grains.size()):
		var g: Dictionary = _grains[i]
		g["ang"] = float(g["ang"]) + float(g["spd"]) * delta
		var a := float(g["ang"])
		var r := float(g["r"])
		var h := float(g["h"]) + sin(tnow * 2.0 + float(g["bob"])) * 0.8
		var p := Vector3(cos(a) * r, h, sin(a) * r)
		var t := Transform3D(Basis().scaled(Vector3.ONE * float(g["sz"])), p)
		_grains_mm.set_instance_transform(i, t)


func _is_boss(enemy: Node) -> bool:
	if enemy.is_in_group("boss"):
		return true
	if foxy.is_enemy_knockback_immune(enemy as Node3D):
		return true
	var p := enemy.get_parent()
	return p != null and p.is_in_group("boss")


func _cut_uncapturable(delta: float) -> void:
	var center := _storm_center()
	var inside := {}
	for enemy in foxy.find_enemies_in_sphere(center + Vector3.UP * 1.0, suck_radius):
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		if not enemy.is_in_group("enemy") or not _is_boss(enemy):
			continue
		if _enemy_dead(enemy):
			continue
		# gộp các phần nhận đòn của cùng một boss thành một nhịp
		var owner_node: Node = enemy
		var anc: Node = enemy
		for k in 3:
			if anc == null:
				break
			if anc.is_in_group("boss"):
				owner_node = anc
				break
			anc = anc.get_parent()
		var id := owner_node.get_instance_id()
		if inside.has(id):
			continue
		inside[id] = true
		var t := float(_cut_ticks.get(id, capture_tick_interval * 0.5)) - delta
		if t <= 0.0:
			t = capture_tick_interval
			var dir := enemy.global_position - _head_pos
			dir.y = 0.0
			dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
			var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
			if hurt != null:
				hurt.take_damage(dir, capture_tick_damage)
			elif enemy.has_method("take_damage"):
				enemy.call("take_damage", capture_tick_damage)
			foxy.attack_landed.emit(enemy)
			var p := enemy.global_position + Vector3.UP * 0.9
			_spawn_slash(p, 1.8)
			_spawn_slash(p + Vector3(0.1, 0.2, 0.0), 1.4)
		_cut_ticks[id] = t
	for id in _cut_ticks.keys():
		if not inside.has(id):
			_cut_ticks.erase(id)


func _capture_enemies() -> void:
	var center := _storm_center()
	for enemy in foxy.find_enemies_in_sphere(center + Vector3.UP * 1.0, suck_radius):
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		if not enemy.is_in_group("enemy") or _is_boss(enemy):
			continue
		if enemy.has_method("is_dead") and bool(enemy.call("is_dead")):
			continue
		var id := enemy.get_instance_id()
		if _captured.has(id):
			continue
		_captured[id] = {
			"phys": enemy.is_physics_processing(),
			"proc": enemy.is_processing(),
			"slot": _capture_slot,
			"from": enemy.global_position,
			"t": 0.0,
			"tick": capture_tick_interval * 0.5,
		}
		_capture_slot += 1
		enemy.set_physics_process(false)
		enemy.set_process(false)
		if enemy is CharacterBody3D:
			(enemy as CharacterBody3D).velocity = Vector3.ZERO
		if _captured.size() % 3 == 1:
			Sfx.play_3d(&"fan_swing", enemy.global_position, -2.0, 0.1, 1.2)


func _update_captured(delta: float) -> void:
	if _captured.is_empty():
		return
	var tnow := float(Time.get_ticks_msec()) * 0.001
	for id: int in _captured.keys():
		if not is_instance_id_valid(id):
			_captured.erase(id)
			continue
		var enemy := instance_from_id(id) as Node3D
		if enemy == null or not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			_captured.erase(id)
			continue
		var info: Dictionary = _captured[id]
		info["t"] = float(info["t"]) + delta
		var slot := int(info["slot"])
		# Xoay vòng trên đầu rồng, mỗi con 1 tầng / 1 pha khác nhau
		var ang := tnow * 3.4 + float(slot) * 2.399
		var rad := 2.2 + float(slot % 3) * 1.0
		var target := _head_pos + Vector3(cos(ang) * rad, 2.2 + float(slot % 4) * 0.8, sin(ang) * rad)
		var k := clampf(float(info["t"]) / 0.35, 0.0, 1.0)
		var from: Vector3 = info["from"]
		enemy.global_position = from.lerp(target, k * k * (3.0 - 2.0 * k)) if k < 1.0 else target
		enemy.rotate_y(delta * 6.0)
		if enemy is CharacterBody3D:
			(enemy as CharacterBody3D).velocity = Vector3.ZERO
		# Gió cắt liên tục: sát thương theo nhịp + vết chém gió + hiệu ứng trúng đòn
		info["tick"] = float(info["tick"]) - delta
		if float(info["tick"]) <= 0.0:
			info["tick"] = capture_tick_interval
			_capture_tick(id, enemy)
	_update_slashes(delta)


func _enemy_dead(enemy: Node) -> bool:
	if enemy.has_method("is_dead") and bool(enemy.call("is_dead")):
		return true
	if "_dead" in enemy and bool(enemy.get("_dead")):
		return true
	return false


func _capture_tick(id: int, enemy: Node3D) -> void:
	if _enemy_dead(enemy):
		# Chết trên không: thả ra cho quái tự chạy hiệu ứng chết
		var info: Dictionary = _captured[id]
		enemy.set_physics_process(bool(info["phys"]))
		enemy.set_process(bool(info["proc"]))
		_captured.erase(id)
		return
	var dir := enemy.global_position - _head_pos
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
	var hurt := enemy.get_node_or_null("HurtArea3D") as HurtArea3D
	if hurt != null:
		hurt.take_damage(dir, capture_tick_damage)
	elif enemy.has_method("take_damage"):
		enemy.call("take_damage", capture_tick_damage)
	foxy.attack_landed.emit(enemy)
	var p := enemy.global_position + Vector3.UP * 0.6
	_spawn_slash(p, 1.6)
	_spawn_slash(p + Vector3(0.1, 0.15, 0.0), 1.2)
	if randf() < 0.35:
		Sfx.play_3d(&"fan_swing", p, -6.0, 0.15, 1.3)


func _spawn_slash(pos: Vector3, size: float) -> void:
	_make_shaders()
	var mat := ShaderMaterial.new()
	mat.shader = _slash_shader
	mat.set_shader_parameter("rot", randf() * TAU)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.0, 1.0)
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * size * 0.6
	_slashes.append({"node": mi, "mat": mat, "t": 0.0, "size": size})


func _update_slashes(delta: float) -> void:
	for i in range(_slashes.size() - 1, -1, -1):
		var sl: Dictionary = _slashes[i]
		sl["t"] = float(sl["t"]) + delta
		var k := float(sl["t"]) / 0.2
		var mi := sl["node"] as MeshInstance3D
		if k >= 1.0 or mi == null or not is_instance_valid(mi):
			if mi != null and is_instance_valid(mi):
				mi.queue_free()
			_slashes.remove_at(i)
			continue
		mi.scale = Vector3.ONE * float(sl["size"]) * lerpf(0.6, 1.25, k)
		(sl["mat"] as ShaderMaterial).set_shader_parameter("intensity", 1.0 - k * k)


func _apply_dragon_pose() -> void:
	if _dragon_root == null:
		return
	var fwd := _head_dir.normalized() if _head_dir.length_squared() > 0.0001 else Vector3.FORWARD
	var up := Vector3.UP
	if absf(fwd.dot(up)) > 0.98:
		up = -_yaw_dir if fwd.y > 0.0 else _yaw_dir
	_dragon_root.global_transform = Transform3D(Basis.looking_at(fwd, up), _head_pos)
