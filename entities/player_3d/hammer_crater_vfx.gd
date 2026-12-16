class_name HammerCraterVFX
extends Node3D

## Hiệu ứng hố nứt lún mặt đất cho đòn Hold -> Knockup của Búa (`Knockup_hammer`):
## - Mốc 1 (`tier = 1`): Lún nhẹ, vết nứt vừa phải, đá vụn ít, tan nhanh.
## - Mốc 2 (`tier = 2`): Hố sâu rõ hơn, nứt tỏa nhiều nhánh, ánh nứt vàng rực và nhiều mảnh đất văng lên.
## - Mốc 3 (`tier = 3`): Hố lún sâu rộng, mạng nứt dày rực đỏ như có dung nham sôi bên dưới + tàn lửa bốc lên.

const GROUND_CRATER_SHADER := preload("res://assets/shaders/ground_crater.gdshader")
const WIND_VFX := preload("res://entities/player_3d/wind_vfx_helpers.gd")
const FxBatch := preload("res://components/perf/fx_batch.gd")

@export var tier: int = 1
@export var crater_radius: float = 4.2
@export var accent_color: Color = Color(0.25, 0.95, 0.45)

var lava_amount: float = 0.0
var slabs_count: int = 0

var _elapsed: float = 0.0
var _life_duration: float = 1.35
var _crater_mat: ShaderMaterial = null
var _shock_ring: MeshInstance3D = null
var _shock_mat: ShaderMaterial = null
var _crown_mesh: MeshInstance3D = null
var _crown_mat: ShaderMaterial = null
var _light: OmniLight3D = null
var _slabs_pivot: MeshInstance3D = null   # cả vành mảng đất gộp 1 mesh
var _slabs_mat: StandardMaterial3D = null
var _chunks: Array[Dictionary] = []
var _embers: Array[Dictionary] = []
var _fx: Node3D = null   # đá vụn / tàn lửa: ô trong FxBatch chung của màn (không tạo node cho từng mảnh)


func _ready() -> void:
	add_to_group("hammer_crater_vfx")
	top_level = true
	var t := clampi(tier, 1, 3)
	match t:
		1:
			_life_duration = 1.25
			lava_amount = 0.0
			slabs_count = 8
		2:
			_life_duration = 1.75
			lava_amount = 0.22
			slabs_count = 12
		_:
			_life_duration = 2.35
			lava_amount = 1.0
			slabs_count = 16
	_build_visuals(t)


func _build_visuals(t: int) -> void:
	# 1. Đĩa nứt lún mặt đất (giả lập độ lõm + nứt gãy + dung nham theo mốc)
	var plane := PlaneMesh.new()
	plane.size = Vector2(crater_radius * 2.0, crater_radius * 2.0)
	var crater_mi := MeshInstance3D.new()
	crater_mi.name = "CraterDecal"
	crater_mi.mesh = plane
	crater_mi.position = Vector3(0.0, 0.035, 0.0)
	crater_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_crater_mat = ShaderMaterial.new()
	_crater_mat.shader = GROUND_CRATER_SHADER
	_crater_mat.set_shader_parameter("depth_strength", 0.48 if t == 1 else (0.76 if t == 2 else 1.05))
	_crater_mat.set_shader_parameter("crack_reach", 0.72 if t == 1 else (0.86 if t == 2 else 0.96))
	_crater_mat.set_shader_parameter("crack_arms", 7.0 if t == 1 else (10.0 if t == 2 else 13.0))
	_crater_mat.set_shader_parameter("crack_width", 0.026 if t == 1 else (0.042 if t == 2 else 0.064))
	_crater_mat.set_shader_parameter("glow_color", accent_color)
	_crater_mat.set_shader_parameter("glow_strength", 0.65 if t == 1 else (0.88 if t == 2 else 1.02))
	_crater_mat.set_shader_parameter("lava_amount", lava_amount)
	_crater_mat.set_shader_parameter("fade_alpha", 1.0)
	_crater_mat.set_shader_parameter("seed", fmod(absf(global_position.x * 1.7 + global_position.z * 2.3), 17.0) + float(t))
	crater_mi.material_override = _crater_mat
	add_child(crater_mi)

	# 2. Vành mảng đất bị đẩy nghiêng quanh hố để tạo khối 3D lún xuống rõ rệt từ góc nhìn trên cao
	_slabs_pivot = MeshInstance3D.new()
	_slabs_pivot.name = "CraterRimSlabs"
	_slabs_pivot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_slabs_pivot)

	_slabs_mat = StandardMaterial3D.new()
	_slabs_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_slabs_mat.albedo_color = Color(0.24, 0.20, 0.17, 0.92) if t < 3 else Color(0.16, 0.12, 0.11, 0.96)
	_slabs_mat.roughness = 0.92
	_slabs_mat.emission_enabled = true
	_slabs_mat.emission = accent_color
	_slabs_mat.emission_energy_multiplier = 0.12 if t == 1 else (0.18 if t == 2 else 0.24)

	_slabs_pivot.mesh = _build_rim_mesh(t)
	_slabs_pivot.material_override = _slabs_mat

	# Bật nảy nhẹ vành đất khi mới đập xuống
	_slabs_pivot.scale = Vector3(0.75, 0.2, 0.75)
	var slab_tw := create_tween()
	slab_tw.tween_property(_slabs_pivot, "scale", Vector3.ONE, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# 3. Vòng sóng xung kích mặt đất bung ra khoảnh khắc chạm đất
	_shock_ring = MeshInstance3D.new()
	_shock_ring.name = "ImpactShockRing"
	var sp := PlaneMesh.new()
	sp.size = Vector2(crater_radius * 2.15, crater_radius * 2.15)
	_shock_ring.mesh = sp
	_shock_ring.position = Vector3(0.0, 0.06, 0.0)
	_shock_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_core := accent_color.lerp(Color.WHITE, 0.24)
	var ring_edge := accent_color
	_shock_mat = WIND_VFX.create_ground_ring_material({
		"color_core": ring_core,
		"color_edge": ring_edge,
		"alpha_strength": 0.94 if t >= 2 else 0.84,
		"emission_boost": 1.85 + float(t - 1) * 0.30,
		"rot_speed": 1.5,
		"ring_radius": 0.85,
		"ring_width": 0.070,
		"swirl_arms": 6.0,
		"swirl_twist": 1.6,
		"inward_scroll": -2.4,
		"inner_mist": 0.24,
	})
	_shock_ring.material_override = _shock_mat
	_shock_ring.scale = Vector3(0.35, 1.0, 0.35)
	add_child(_shock_ring)

	# 3b. Vành khí 3D bốc lên từ điểm đập mang đúng màu Mốc tụ lực
	_crown_mat = WIND_VFX.create_wind_flow_material({
		"color_core": accent_color.lerp(Color.WHITE, 0.38),
		"color_edge": accent_color,
		"alpha_strength": 0.84,
		"emission_boost": 1.55 + float(t - 1) * 0.28,
		"scroll_speed": Vector2(0.45, -2.5),
		"noise_scale": Vector2(5.2, 2.2),
		"threshold": 0.22,
		"fresnel_power": 1.2,
	})
	_crown_mesh = MeshInstance3D.new()
	_crown_mesh.name = "TierBlastCrown"
	_crown_mesh.mesh = _build_tier_crown_mesh(crater_radius * 0.36, crater_radius * 0.86, 0.65 + float(t - 1) * 0.22, 26)
	_crown_mesh.material_override = _crown_mat
	_crown_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crown_mesh.position = Vector3(0.0, 0.02, 0.0)
	_crown_mesh.scale = Vector3(0.50, 0.38, 0.50)
	add_child(_crown_mesh)

	_light = OmniLight3D.new()
	_light.name = "TierImpactLight"
	_light.light_color = accent_color
	_light.light_energy = 2.2 + float(t - 1) * 0.6
	_light.omni_range = crater_radius * 1.9
	_light.position = Vector3(0.0, 0.55, 0.0)
	add_child(_light)

	# 4. Đá vụn văng lên từ điểm va chạm rồi rơi xuống mặt đất
	var rock_count := 6 if t == 1 else (11 if t == 2 else 18)
	_fx = FxBatch.of(self)
	for i in range(rock_count):
		var glow := t >= 3 and i % 2 == 0
		var a := TAU * float(i) / float(rock_count) + 0.2
		var start_r := crater_radius * (0.14 + float(i % 4) * 0.10)
		var out_spd := (2.2 + float(i % 3) * 1.4) * (0.7 + float(t) * 0.35)
		var up_spd := (3.8 + float(i % 4) * 1.5) * (0.75 + float(t) * 0.35)
		_chunks.append({
			"slot": _fx.take(FxBatch.BOX_MIX),
			"pos": Vector3(cos(a) * start_r, 0.12, sin(a) * start_r),
			"rot": Vector3.ZERO,
			"size": Vector3(0.24, 0.16, 0.22) * (0.75 + float(i % 3) * 0.35) * (0.8 + float(t) * 0.22),
			"color": Color(1.0, 0.57, 0.18) if glow else (Color(0.28, 0.23, 0.19) if t < 3 else Color(0.25, 0.15, 0.13)),
			"vel": Vector3(cos(a) * out_spd, up_spd, sin(a) * out_spd),
			"spin": Vector3(6.0 + float(i % 3) * 3.0, 4.5, 5.0),
		})

	# 5. Tia khí / tàn lửa mang màu của Mốc tụ lực bốc lên từ vết nứt (cả 3 mốc)
	var ember_count := 6 if t == 1 else (12 if t == 2 else 22)
	for i in range(ember_count):
		var ang := float(i) * 2.39996
		var dist := crater_radius * (0.12 + 0.65 * sqrt(float(i + 1) / float(ember_count)))
		_embers.append({
			"slot": _fx.take(FxBatch.BOX_ADD),
			"base_x": cos(ang) * dist,
			"base_z": sin(ang) * dist,
			"speed_y": 1.4 + float(i % 4) * 0.55,
			"phase": float(i) * 0.9,
			"life": 0.85 + float(i % 3) * 0.35,
		})


func _exit_tree() -> void:
	if _fx == null or not is_instance_valid(_fx):
		return
	for ch in _chunks:
		_fx.drop(FxBatch.BOX_MIX, ch.slot)
		ch.slot = -1
	for em in _embers:
		_fx.drop(FxBatch.BOX_ADD, em.slot)
		em.slot = -1


## Vành mảng đất hếch quanh hố, gộp thành 1 mesh theo mốc + bán kính (dựng 1 lần)
func _build_rim_mesh(t: int) -> ArrayMesh:
	var key := "crater_rim|%d|%d|%.2f" % [t, slabs_count, crater_radius]
	var kept := WIND_VFX.cached(key)
	if kept != null:
		return kept
	var wedge := _build_wedge_slab_mesh().surface_get_arrays(0)
	var wv: PackedVector3Array = wedge[Mesh.ARRAY_VERTEX]
	var wn: PackedVector3Array = wedge[Mesh.ARRAY_NORMAL]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var rim_r := crater_radius * (0.44 if t == 1 else (0.52 if t == 2 else 0.58))
	for i in range(slabs_count):
		var ang := (TAU * float(i) / float(slabs_count)) + float(i % 3) * 0.09
		var radial := Vector3(cos(ang), 0.0, sin(ang))
		# Nghiêng mảng đất hếch ra ngoài -> tâm hố nhìn thụt xuống
		var tilt := deg_to_rad(18.0 + float(t) * 6.0 + float(i % 3) * 4.0)
		var rot := Basis.from_euler(Vector3(-tilt, atan2(radial.x, radial.z), 0.0))
		var size := Vector3((crater_radius / float(slabs_count)) * 3.1, 0.24 + float(t) * 0.14 + float(i % 2) * 0.08, 0.52 + float(t) * 0.16)
		var at := radial * (rim_r * (0.90 + float(i % 3) * 0.08)) + Vector3(0.0, -0.02, 0.0)
		for k in wv.size():
			v.append(at + rot * (wv[k] * size))
			n.append((rot * (wn[k] / size)).normalized())
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return WIND_VFX.keep(key, m)


## Dựng sẵn mesh của một mốc lúc vào màn (Foxy3D gọi) – khỏi khựng ở cú đập đầu tiên
static func prewarm(t: int, radius: float) -> void:
	var c: Node3D = new()
	c.crater_radius = radius
	c.slabs_count = 8 if t == 1 else (12 if t == 2 else 16)
	c._build_rim_mesh(t)
	c._build_tier_crown_mesh(radius * 0.36, radius * 0.86, 0.65 + float(t - 1) * 0.22, 26)
	c.free()


func _build_tier_crown_mesh(r_bottom: float, r_top: float, height: float, radial_seg: int) -> ArrayMesh:
	var key := "crater_crown|%.2f|%.2f|%.2f|%d" % [r_bottom, r_top, height, radial_seg]
	var kept := WIND_VFX.cached(key)
	if kept != null:
		return kept
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(radial_seg):
		var u0 := float(i) / float(radial_seg)
		var u1 := float(i + 1) / float(radial_seg)
		var a0 := u0 * TAU
		var a1 := u1 * TAU
		var p00 := Vector3(cos(a0) * r_bottom, 0.0, sin(a0) * r_bottom)
		var p10 := Vector3(cos(a1) * r_bottom, 0.0, sin(a1) * r_bottom)
		var p01 := Vector3(cos(a0) * r_top, height, sin(a0) * r_top)
		var p11 := Vector3(cos(a1) * r_top, height, sin(a1) * r_top)
		var n0 := Vector3(cos(a0), 0.35, sin(a0)).normalized()
		var n1 := Vector3(cos(a1), 0.35, sin(a1)).normalized()
		st.set_normal(n0); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_normal(n1); st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p10)
		st.set_normal(n1); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)
		st.set_normal(n0); st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_normal(n1); st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)
		st.set_normal(n0); st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p01)
	return WIND_VFX.keep(key, st.commit())


func _build_wedge_slab_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Mảnh đá hình nêm vát (mặt ngoài rộng hơi xiên, đỉnh nhô vừa phải)
	var verts := [
		Vector3(-0.48, 0.0, -0.45),
		Vector3(0.48, 0.0, -0.45),
		Vector3(0.38, 0.0, 0.50),
		Vector3(-0.38, 0.0, 0.50),
		Vector3(-0.34, 0.55, -0.25),
		Vector3(0.34, 0.55, -0.25),
		Vector3(0.28, 0.25, 0.42),
		Vector3(-0.28, 0.25, 0.42),
	]
	var tris := [
		[4, 5, 6], [4, 6, 7], # mặt trên nghiêng
		[0, 1, 5], [0, 5, 4], # thành trong hướng về tâm hố
		[1, 2, 6], [1, 6, 5], # cạnh phải
		[3, 0, 4], [3, 4, 7], # cạnh trái
		[2, 3, 7], [2, 7, 6], # rìa ngoài
	]
	for tri in tris:
		var a: Vector3 = verts[tri[0]]
		var b: Vector3 = verts[tri[1]]
		var c: Vector3 = verts[tri[2]]
		var n := (c - a).cross(b - a).normalized()
		st.set_normal(n)
		st.add_vertex(a)
		st.set_normal(n)
		st.add_vertex(b)
		st.set_normal(n)
		st.add_vertex(c)
	return st.commit()


func _process(delta: float) -> void:
	_elapsed += delta
	var progress := clampf(_elapsed / maxf(_life_duration, 0.1), 0.0, 1.0)

	# Vòng xung kích nở hết tầm trong 0.34s đầu rồi tan biến
	var ring_u := clampf(_elapsed / 0.34, 0.0, 1.0)
	var ring_ease := 1.0 - pow(1.0 - ring_u, 2.4)
	if _shock_ring != null:
		var rs := lerpf(0.30, 1.15, ring_ease)
		_shock_ring.scale = Vector3(rs, 1.0, rs)
	if _shock_mat != null:
		_shock_mat.set_shader_parameter("alpha_strength", (0.90 if tier >= 2 else 0.78) * (1.0 - ring_u))

	var crown_u := clampf(_elapsed / 0.32, 0.0, 1.0)
	var crown_ease := 1.0 - pow(1.0 - crown_u, 2.4)
	if _crown_mesh != null:
		var cs := lerpf(0.50, 1.15, crown_ease)
		var ch := lerpf(0.38, 1.05, sin(crown_u * PI * 0.72))
		_crown_mesh.scale = Vector3(cs, maxf(ch, 0.14), cs)
	if _crown_mat != null:
		_crown_mat.set_shader_parameter("alpha_strength", 0.84 * (1.0 - crown_u))
	if _light != null:
		var lt := clampf(1.0 - _elapsed / 0.28, 0.0, 1.0)
		_light.light_energy = (2.2 + float(tier - 1) * 0.6) * lt * lt

	# Mờ dần vết nứt & mảnh đất trong 45% thời gian cuối
	var fade := 1.0
	if progress > 0.55:
		fade = clampf(1.0 - (progress - 0.55) / 0.45, 0.0, 1.0)
	if _crater_mat != null:
		_crater_mat.set_shader_parameter("fade_alpha", fade)
	if _slabs_mat != null:
		_slabs_mat.albedo_color.a = 0.94 * fade
		_slabs_mat.emission_energy_multiplier = (0.12 if tier == 1 else (0.18 if tier == 2 else 0.24)) * fade
	if _slabs_pivot != null and progress > 0.72:
		var sink_t := (progress - 0.72) / 0.28
		_slabs_pivot.position.y = -sink_t * 0.18
	# Đá vụn bay lên rồi rơi xuống đất
	var here := global_position
	for ch in _chunks:
		var v: Vector3 = ch.vel
		var p: Vector3 = ch.pos
		v.y -= 22.0 * delta
		p += v * delta
		if p.y < 0.06:
			p.y = 0.06
			v.x *= 0.65
			v.z *= 0.65
			v.y = 0.0
		else:
			ch.rot = (ch.rot as Vector3) + (ch.spin as Vector3) * delta
		ch.vel = v
		ch.pos = p
		_fx.put(FxBatch.BOX_MIX, ch.slot, Transform3D(Basis.from_euler(ch.rot) * Basis.from_scale(ch.size), here + p), Color(ch.color, fade))

	# Tàn lửa dung nham bốc lên nhẹ từ các đường nứt
	var ember_basis := Basis.from_scale(Vector3(0.06, 0.20, 0.012))
	for em in _embers:
		if int(em.slot) < 0:
			continue
		var eu := clampf(_elapsed / float(em.life), 0.0, 1.0)
		if eu >= 1.0:
			_fx.drop(FxBatch.BOX_ADD, em.slot)
			em.slot = -1
			continue
		_fx.put(FxBatch.BOX_ADD, em.slot, Transform3D(ember_basis, here + Vector3(
				float(em.base_x) + sin(_elapsed * 5.0 + float(em.phase)) * 0.16,
				0.08 + _elapsed * float(em.speed_y),
				float(em.base_z) + cos(_elapsed * 4.5 + float(em.phase)) * 0.16)), Color(accent_color, (1.0 - eu) * 0.92))

	if progress >= 1.0:
		queue_free()
