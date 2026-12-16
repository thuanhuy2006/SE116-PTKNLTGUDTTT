class_name FlameJet
extends Node3D

## Luồng lửa phụt hình quạt (chỉ là hình – không gây sát thương, không va chạm): các cụm lửa phun liên tục từ
## miệng lò, bay tới đúng tầm từng tia (`reach` – đã cắt theo vách), bốc lên rồi tan; kèm tàn lửa và ánh
## lửa hắt chạy theo luồng. Tự giải phóng sau `STREAM + LIFE` giây.
## Dựng theo trục thế giới (`top_level`) – không nhận xoay / phóng của node cha.

const JET_SHADER := preload("res://assets/shaders/flame_jet.gdshader")
## Thời gian phun (s) và thời gian sống của một cụm lửa (s)
const STREAM := 0.45
const LIFE := 0.5
const WAVES := 9

## Bề rộng cụm lửa ở cuối tầm (m)
var puff_size := 1.5
var _mat: ShaderMaterial


## `origin`: gốc luồng (ngang tầm các tia); `nozzle`: miệng lò so với gốc; `reach`: tầm từng tia, trải đều từ
## -`half_angle` tới +`half_angle` (rad) quanh `dir`; `full`: tầm tối đa (tia ngắn hơn = đập vào vách);
## `size`: bề rộng cụm lửa ở cuối tầm (m).
static func spawn(host: Node, origin: Vector3, dir: Vector3, reach: PackedFloat32Array, half_angle: float,
		full: float, nozzle: Vector3, size := 1.5) -> FlameJet:
	var j := FlameJet.new()
	j.name = "FlameJet"
	j.top_level = true
	j.puff_size = size
	host.add_child(j)
	j.global_transform = Transform3D(Basis(), origin)
	j._build(dir, reach, half_angle, full, nozzle)
	return j


func _build(dir: Vector3, reach: PackedFloat32Array, half: float, full: float, nozzle: Vector3) -> void:
	var ends := PackedVector3Array()
	var longest := 0.0
	for i in reach.size():
		var a := lerpf(-half, half, float(i) / float(maxi(reach.size() - 1, 1)))
		ends.append(dir.rotated(Vector3.UP, a) * reach[i])
		longest = maxf(longest, reach[i])

	_mat = ShaderMaterial.new()
	_mat.shader = JET_SHADER
	_mat.set_shader_parameter("jet_time", 0.0)
	_mat.set_shader_parameter("stream", STREAM)
	_mat.set_shader_parameter("life", LIFE)
	_mat.set_shader_parameter("nozzle", nozzle)
	var flames := MeshInstance3D.new()
	flames.name = "Flames"
	flames.mesh = _flame_mesh(ends, reach, full)
	flames.material_override = _mat
	flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flames.custom_aabb = AABB(Vector3.ONE * -(longest + 1.5), Vector3.ONE * 2.0 * (longest + 1.5))
	add_child(flames)
	add_child(_embers(dir, half, longest, nozzle))

	# Điện thoại: không có ánh lửa (bản đầy đủ đọc bộ đệm độ sâu – rất đắt trên WebGL điện thoại, xem fire_glow_lite)
	var glow: MeshInstance3D = null if StylizedFire.lite_glow() else StylizedFire.make_glow(clampf(longest * 0.95, 3.0, 5.7))
	var gm := glow.material_override as ShaderMaterial if glow != null else null
	if glow != null:
		gm.set_shader_parameter("inner", 0.3)
		gm.set_shader_parameter("strength", 0.0)
		glow.position = nozzle
		add_child(glow)

	var total := STREAM + LIFE
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_mat, "shader_parameter/jet_time", total, total)
	if glow != null:
		tw.tween_property(glow, "position", ends[ends.size() / 2] * 0.6, LIFE * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(gm, "shader_parameter/strength", 1.2, 0.12)
		tw.tween_property(gm, "shader_parameter/strength", 0.0, total - STREAM).set_delay(STREAM)
	tw.chain().tween_callback(queue_free)


func _flame_mesh(ends: PackedVector3Array, reach: PackedFloat32Array, full: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var puffs: Array = []
	for w in WAVES:
		for i in ends.size():
			# Tia giữa dày và xa nhất, hai mép ngắn dần → đầu luồng bo tròn, không cắt thẳng
			var off := absf(float(i) / float(maxi(ends.size() - 1, 1)) * 2.0 - 1.0)
			var blocked := reach[i] < full - 0.05
			var far := rng.randf_range(0.78, 1.0) * (1.0 - (0.0 if blocked else 0.14 * off * off))
			var end := ends[i] * far + Vector3(0, rng.randf_range(-0.30, 0.25), 0)
			var size := puff_size * rng.randf_range(0.70, 1.0) * clampf(reach[i] / 3.0, 0.45, 1.0)
			var delay := (float(w) + rng.randf()) / float(WAVES)
			puffs.append([end, Color(rng.randf(), delay, clampf(size * 0.5, 0.0, 1.0), 1.0 if blocked else 0.0)])
	# Lớp 0 (cả cụm, viền đỏ) vẽ trước, lớp 1 (phần nóng) đè lên – xem flame_jet.gdshader
	for layer in 2:
		for pf: Array in puffs:
			for uv: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				st.set_uv(uv)
				st.set_uv2(Vector2(layer, 0))
				st.set_color(pf[1])
				st.add_vertex(pf[0])
	return st.commit()


func _embers(dir: Vector3, half: float, longest: float, nozzle: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Embers"
	p.position = nozzle
	p.one_shot = true
	p.amount = 46
	p.lifetime = STREAM + LIFE
	p.explosiveness = 0.55
	p.randomness = 0.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.3
	p.direction = dir + Vector3(0, 0.12, 0)
	p.spread = rad_to_deg(half)
	p.flatness = 0.6
	p.initial_velocity_min = longest * 0.7
	p.initial_velocity_max = longest * 1.7
	p.damping_min = longest * 0.9
	p.damping_max = longest * 1.5
	p.gravity = Vector3(0, 1.4, 0)
	StylizedFire.setup_ember_look(p, 0.05, 0.13)
	p.emitting = true
	return p
