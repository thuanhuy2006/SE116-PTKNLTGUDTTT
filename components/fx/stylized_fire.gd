@tool
class_name StylizedFire
extends Node3D

## Ngọn lửa dùng chung cho chậu lửa / lò lửa: chùm lưỡi lửa vẽ bằng shader (`stylized_fire.gdshader`) +
## tàn lửa bay lên. Gốc node = mặt than trong chậu. Không va chạm, không đổ bóng.

const FIRE_SHADER := preload("res://assets/shaders/stylized_fire.gdshader")
const GLOW_SHADER := preload("res://assets/shaders/fire_glow.gdshader")
## Điện thoại: ánh lửa bản nhẹ (tấm sáng trên mặt đất, không đọc bộ đệm – xem fire_glow_lite.gdshader)
const GLOW_LITE_SHADER := preload("res://assets/shaders/fire_glow_lite.gdshader")
## Công cụ đo / test: 1 = luôn dùng ánh lửa bản nhẹ, 0 = luôn bản đầy đủ, −1 = theo thiết bị (điện thoại → bản nhẹ)
static var glow_lite_force := -1

## Bán kính lòng chậu (m) – chân các lưỡi lửa nằm trong vòng này
@export var radius := 0.42:
	set(v):
		radius = v
		_rebuild()
## Chiều cao ngọn lửa giữa (m)
@export var height := 1.25:
	set(v):
		height = v
		_rebuild()
@export var tongues := 7:
	set(v):
		tongues = v
		_rebuild()
@export var embers := 10:
	set(v):
		embers = v
		_rebuild()
## Ánh lửa hắt lên đất / vách quanh chậu (bán kính m tính từ tâm ngọn lửa, 0 = không có – `fire_glow.gdshader`). Dùng thay đèn thật cho chậu trang trí: mỗi mảng địa
## hình chỉ nhận 8 đèn, nhiều chậu gắn OmniLight3D thì sàn bị cắt thành mảng sáng / tối.
@export var glow_radius := 0.0:
	set(v):
		glow_radius = v
		_rebuild()
## Dời tâm ánh lửa khỏi ngọn lửa (m) – vật có 2 ngọn lửa chỉ cần một vầng sáng ở giữa
@export var glow_offset := Vector3.ZERO:
	set(v):
		glow_offset = v
		_rebuild()

var _mat: ShaderMaterial
var _lean_tw: Tween


func _ready() -> void:
	_rebuild()


## Gió xô ngọn lửa theo `offset` (m, trục thế giới) trong `hold` giây rồi đứng thẳng lại.
func gust(offset: Vector3, hold: float) -> void:
	if _mat == null or not is_inside_tree():
		return
	if _lean_tw != null and _lean_tw.is_valid():
		_lean_tw.kill()
	_lean_tw = create_tween()
	_lean_tw.tween_property(_mat, "shader_parameter/lean", offset, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lean_tw.tween_interval(hold)
	_lean_tw.tween_property(_mat, "shader_parameter/lean", Vector3.ZERO, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		if c.has_meta(&"fire_part"):
			remove_child(c)
			c.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_mat = ShaderMaterial.new()
	_mat.shader = FIRE_SHADER
	_mat.set_shader_parameter("lean", Vector3.ZERO)
	# Mỗi chậu cháy lệch nhịp nhau
	_mat.set_shader_parameter("phase", fposmod(global_position.x * 1.37 + global_position.z * 2.11, 50.0))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Lưỡi nhỏ phía sau (xa camera) trước, lưỡi to ở giữa, lưỡi nhỏ phía trước vẽ sau cùng
	var cards: Array = []
	for i in tongues:
		var a := TAU * float(i) / float(tongues) + rng.randf_range(-0.25, 0.25)
		var r := radius * rng.randf_range(0.55, 0.85)
		cards.append([Vector3(cos(a) * r, 0.0, sin(a) * r), radius * rng.randf_range(0.95, 1.25),
			height * rng.randf_range(0.48, 0.72), rng.randf()])
	cards.append([Vector3(0, 0, -0.02), radius * 2.15, height, rng.randf()])
	cards.append([Vector3(radius * 0.22, 0, 0.05), radius * 1.5, height * 0.78, rng.randf()])
	cards.sort_custom(func(p: Array, q: Array) -> bool: return (p[0] as Vector3).z < (q[0] as Vector3).z)
	for c: Array in cards:
		_card(st, c[0], c[1], c[2], c[3])
	var mi := MeshInstance3D.new()
	mi.name = "Tongues"
	mi.mesh = st.commit()
	mi.material_override = _mat
	mi.custom_aabb = AABB(Vector3(-radius * 2.0 - 0.6, -0.1, -radius * 2.0 - 0.6), Vector3(radius * 4.0 + 1.2, height * 1.5 + 0.2, radius * 4.0 + 1.2))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_part(mi)

	if embers > 0:
		_add_part(_make_embers())
	if glow_radius > 0.0:
		_add_part(_make_glow())


func _add_part(n: Node3D) -> void:
	n.set_meta(&"fire_part", true)
	n.add_to_group(&"no_highlight")
	n.add_to_group(&"xray_ignore")
	add_child(n)


func _card(st: SurfaceTool, at: Vector3, w: float, h: float, sd: float) -> void:
	for uv: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_uv(uv)
		st.set_uv2(Vector2(w, h))
		st.set_color(Color(sd, 0, 0))
		st.add_vertex(at)


func _make_embers() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Embers"
	p.amount = embers
	p.lifetime = 1.5
	p.preprocess = 1.5
	p.randomness = 0.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius * 0.7
	p.position.y = height * 0.3
	p.direction = Vector3.UP
	p.spread = 16.0
	p.gravity = Vector3(0.15, 0.5, 0.0)
	p.initial_velocity_min = height * 0.6
	p.initial_velocity_max = height * 1.25
	setup_ember_look(p, 0.035, 0.075)
	return p


static var _ember_mesh: QuadMesh
static var _ember_ramp: Gradient
static var _lite_glow_frame := -1
static var _lite_glow_count := 0
const LITE_GLOW_PER_FRAME := 6


## Hình tàn lửa dùng chung (chấm sáng nhỏ quay về camera, vàng → đỏ rồi tắt) – lửa phụt cũng dùng.
static func setup_ember_look(p: CPUParticles3D, size_min: float, size_max: float) -> void:
	if _ember_mesh == null:
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		var gt := _radial(32, PackedFloat32Array([0.0, 0.45, 1.0]), PackedFloat32Array([1.0, 0.85, 0.0]))
		m.albedo_texture = gt
		q.material = m
		_ember_mesh = q
	if _ember_ramp == null:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		ramp.colors = PackedColorArray([Color(1.0, 0.9, 0.5), Color(1.0, 0.5, 0.12, 0.95), Color(0.8, 0.12, 0.02, 0.0)])
		_ember_ramp = ramp
	p.mesh = _ember_mesh
	p.scale_amount_min = size_min
	p.scale_amount_max = size_max
	p.color_ramp = _ember_ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Ánh lửa bản nhẹ? (điện thoại, lúc chạy – editor luôn bản đầy đủ)
static func lite_glow() -> bool:
	if Engine.is_editor_hint() or glow_lite_force == 0:
		return false
	if glow_lite_force == 1:
		return true
	var tree := Engine.get_main_loop() as SceneTree
	var sm := tree.root.get_node_or_null("SettingsManager") if tree != null else null
	return sm != null and bool(sm.call(&"is_mobile"))


func _make_glow() -> MeshInstance3D:
	if lite_glow():
		return _make_lite_glow()
	var mi := make_glow(glow_radius)
	(mi.material_override as ShaderMaterial).set_shader_parameter("phase", _mat.get_shader_parameter("phase"))
	mi.position = glow_offset + Vector3(0.0, height * 0.35, 0.0)
	return mi


## Bản nhẹ: tấm tròn nằm ngang, ẩn tới khi dò được mặt đất dưới tâm ánh lửa (bước vật lý đầu tiên) rồi nằm sát mặt đất đó.
func _make_lite_glow() -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * glow_radius * 2.0
	var m := ShaderMaterial.new()
	m.shader = GLOW_LITE_SHADER
	m.set_shader_parameter("radius", glow_radius)
	m.set_shader_parameter("phase", _mat.get_shader_parameter("phase"))
	m.render_priority = -1
	var mi := MeshInstance3D.new()
	mi.name = "Glow"
	mi.mesh = plane
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	mi.visible = false
	_place_lite_glow.call_deferred(mi)
	return mi


func _place_lite_glow(mi: MeshInstance3D) -> void:
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	if not is_instance_valid(mi) or not is_inside_tree():
		return
	while true:
		var fr := Engine.get_physics_frames()
		if fr != _lite_glow_frame:
			_lite_glow_frame = fr
			_lite_glow_count = 0
		if _lite_glow_count < LITE_GLOW_PER_FRAME:
			_lite_glow_count += 1
			break
		await get_tree().physics_frame
		if not is_instance_valid(mi) or not is_inside_tree():
			return
	var center := global_transform * (glow_offset + Vector3(0.0, height * 0.35, 0.0))
	var exclude: Array[RID] = []
	var n: Node = self
	while n != null:   # bỏ qua thân va chạm của chính chậu / đuốc chứa ngọn lửa
		if n is CollisionObject3D:
			exclude.append((n as CollisionObject3D).get_rid())
		n = n.get_parent()
	# 5 tia (tâm + 4 điểm cách 1,5 m), lấy độ cao ở giữa – một tia có thể trúng vật cạnh chậu (thùng, xe gỗ…)
	var space := get_world_3d().direct_space_state
	var ys: Array[float] = []
	for off: Vector3 in [Vector3.ZERO, Vector3(1.5, 0, 0), Vector3(-1.5, 0, 0), Vector3(0, 0, 1.5), Vector3(0, 0, -1.5)]:
		var q := PhysicsRayQueryParameters3D.create(center + off + Vector3.UP * 0.2, center + off + Vector3.DOWN * 9.0, 1)
		q.exclude = exclude
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			ys.append((hit.position as Vector3).y)
	if ys.size() < 3:
		return
	ys.sort()
	mi.global_transform = Transform3D(Basis.IDENTITY, Vector3(center.x, ys[ys.size() / 2] + 0.06, center.z))
	mi.visible = true


## Khối hắt ánh lửa lên bề mặt xung quanh (xem fire_glow.gdshader) – lửa phụt cũng dùng.
static func make_glow(glow_r: float) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = Vector3.ONE * glow_r * 2.0
	var m := ShaderMaterial.new()
	m.shader = GLOW_SHADER
	m.set_shader_parameter("radius", glow_r)
	m.render_priority = -1
	var mi := MeshInstance3D.new()
	mi.name = "Glow"
	mi.mesh = box
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Đĩa trắng, độ đậm giảm dần từ tâm ra mép.
static func _radial(px: int, offsets: PackedFloat32Array, alphas: PackedFloat32Array) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = offsets
	var cols := PackedColorArray()
	for a in alphas:
		cols.append(Color(1, 1, 1, a))
	g.colors = cols
	var gt := GradientTexture2D.new()
	gt.width = px
	gt.height = px
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.gradient = g
	return gt
