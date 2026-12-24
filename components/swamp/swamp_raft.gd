@tool
class_name SwampRaft
extends AnimatableBody3D

## Bè ghép giữa đầm (trận mở màn Đầm lầy): sàn `size` (x × z) mặt sàn cao `deck_y` so với gốc,
## 4 cọc góc có đèn lồng (cọc phía bắc cao, phía nam thấp – không che Foxy),
## vài thùng / bao tải thấp làm vật cản nhỏ. Va chạm = một hộp sàn + các thùng. Phần hình bập bềnh nhẹ (va chạm đứng
## yên). Sàn là các khúc gỗ tròn nằm dọc chiều trôi, buộc dây vào 3 thanh ngang dưới bè; bọt nước quanh mạn + vệt sóng sau
## đuôi (shader `raft_wake.gdshader`) và bụi nước ở mũi theo tốc độ trôi của `SwampDrift`. Dựng lúc `_ready` (không lưu vào scene).
## Viền vô hình cao `rim_height` quanh mép (layer 4 – Foxy va, tầm ngắm/đạn Súng bỏ qua): bị đánh bật ở mép không rơi
## xuống nước; muốn nhảy qua thì vẫn được. Cạnh bắc mở khi bè cập bến (`open_north`). Bè thuộc group
## "bullet_pass_through" (đạn Súng bay sát mặt sàn không bị sàn chặn).
## AnimatableBody3D (sync_to_physics): lúc cập bến bè chạy thật (`RaftLanding` dời vị trí trong `_physics_process`) – Foxy
## đứng trên bè được chở theo. `travel_speed` (m/s) = tốc độ chạy thật (bọt / vệt sóng theo tốc độ này hoặc tốc độ cảnh trôi).

@export var size := Vector2(16.0, 14.0):
	set(v):
		size = v
		_rebuild()
@export var deck_y := 0.5:
	set(v):
		deck_y = v
		_rebuild()
@export var bob := true
@export var rim_height := 1.1
## false: không đặt thùng gỗ vật cản trên sàn (bè đấu boss Đầm lầy – sàn trống để né đòn)
@export var crates := true

var _vis: Node3D
var _t := 0.0
var _rim_north: CollisionShape3D
var _wake_mat: ShaderMaterial
var _spray: CPUParticles3D
var _scroll := 0.0
var _flow := 2.2
## Tốc độ bè đang chạy thật (RaftLanding đặt lúc cập bến)
var travel_speed := 0.0
## Độ nghiêng thêm (rad) cộng vào nhịp bập bềnh – vd boss bám mép bè trèo lên làm bè chúi xuống
var extra_tilt := Vector3.ZERO


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group("bullet_pass_through")
	_rebuild()


## Mở cạnh bắc của viền (bè đã cập bến – bước sang cầu)
func open_north() -> void:
	if _rim_north:
		_rim_north.disabled = true


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not bob or _vis == null:
		return
	_t += delta
	# tốc độ nước lấy từ SwampDrift (group "swamp_drift") – bè cập bến thì bọt / bụi nước tắt dần
	var dr := get_tree().get_first_node_in_group("swamp_drift")
	_flow = maxf(float(dr.get("speed")) if dr else 0.0, travel_speed)
	var k := clampf(_flow / 2.2, 0.0, 1.0)
	# bập bềnh: nhấp nhô + chòng chành 2 trục lệch pha, mạnh hơn khi đang trôi
	var amp := 0.5 + 0.5 * k
	_vis.position.y = (sin(_t * 1.1) * 0.05 + sin(_t * 2.3 + 0.7) * 0.015) * amp
	_vis.rotation = Vector3(sin(_t * 0.8) * 0.014 * amp, sin(_t * 0.3) * 0.004, sin(_t * 0.95 + 1.0) * 0.018 * amp) + extra_tilt
	_scroll += _flow * delta
	if _wake_mat:
		_wake_mat.set_shader_parameter(&"scroll", _scroll)
		_wake_mat.set_shader_parameter(&"strength", 0.25 + 0.75 * k)
	if _spray:
		_spray.emitting = k > 0.25


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		if c.has_meta("gen"):
			remove_child(c)
			c.free()
	var wood := _bark(Color(0.62, 0.46, 0.3), 0.5)
	var dark := _bark(Color(0.38, 0.28, 0.2), 0.6)
	var rope := StandardMaterial3D.new()
	rope.albedo_color = Color(0.7, 0.6, 0.4)
	# va chạm sàn
	_box_col(Vector3(size.x, 0.4, size.y), Vector3(0, deck_y - 0.2, 0))
	_build_rim()
	_build_wake()
	_vis = Node3D.new()
	_vis.name = "Visual"
	_gen(_vis)
	add_child(_vis)
	# sàn = các khúc gỗ tròn nằm dọc (theo z – chiều trôi), so le hai đầu, nửa chìm dưới nước
	var n := int(round(size.x / 0.58))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var end_m := StandardMaterial3D.new()
	end_m.albedo_color = Color(0.78, 0.63, 0.42)
	end_m.roughness = 1.0
	var ring_m := StandardMaterial3D.new()
	ring_m.albedo_color = Color(0.55, 0.4, 0.25)
	ring_m.roughness = 1.0
	var step := size.x / n
	for i in n:
		var x := -size.x * 0.5 + (i + 0.5) * step
		var r := step * 0.5 * rng.randf_range(0.95, 1.08)
		var len := size.y + rng.randf_range(-0.2, 0.9)
		var zc := rng.randf_range(-0.35, 0.35)
		var lg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r * rng.randf_range(0.9, 1.0)
		cm.bottom_radius = r
		cm.height = len
		cm.radial_segments = 9
		cm.rings = 1
		lg.mesh = cm
		lg.material_override = wood if i % 4 else dark
		# nằm dọc z, xoay quanh trục khúc gỗ cho vân gỗ mỗi khúc một khác
		lg.basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		lg.position = Vector3(x, deck_y + 0.03 - r, zc)
		_vis.add_child(lg)
		# mặt cắt hai đầu: gỗ sáng + vòng tuổi
		for sz in [-1, 1]:
			var ez: float = zc + sz * (len * 0.5 + 0.005)
			_disc(Vector3(x, deck_y + 0.03 - r, ez), r * 0.92, end_m)
			_disc(Vector3(x, deck_y + 0.03 - r, ez + sz * 0.006), r * 0.45, ring_m)
	# 3 thanh ngang buộc dưới bè (thò ra hai mạn) + dây quấn ngang mặt bè
	for z in [-size.y * 0.38, 0.0, size.y * 0.38]:
		var bar := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 0.17
		bc.bottom_radius = 0.17
		bc.height = size.x + 1.4
		bc.radial_segments = 8
		bar.mesh = bc
		bar.material_override = dark
		bar.rotation.z = PI * 0.5
		bar.position = Vector3(0, deck_y - step - 0.05, z)
		_vis.add_child(bar)
		var band := MeshInstance3D.new()
		var rc := CylinderMesh.new()
		rc.top_radius = 0.045
		rc.bottom_radius = 0.045
		rc.height = size.x - 0.2
		rc.radial_segments = 6
		band.mesh = rc
		band.material_override = rope
		band.rotation.z = PI * 0.5
		band.position = Vector3(0, deck_y + 0.04, z)
		_vis.add_child(band)
		for i2 in range(0, n, 2):
			# nút dây quấn quanh từng cặp khúc gỗ
			var kx := -size.x * 0.5 + (i2 + 1.0) * step
			_mesh_box(Vector3(0.1, 0.08, 0.16), Vector3(kx, deck_y + 0.05, z), rope)
		for sx in [-1, 1]:
			_mesh_box(Vector3(0.16, 0.36, 0.16), Vector3(sx * (size.x * 0.5 + 0.45), deck_y - step, z), rope)
	# cọc góc + đèn lồng
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.75, 0.4)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.65, 0.3)
	glow.emission_energy_multiplier = 1.6
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var h := 2.2 if sz < 0 else 0.9
			var p := Vector3(sx * (size.x * 0.5 - 0.3), deck_y, sz * (size.y * 0.5 - 0.3))
			_mesh_box(Vector3(0.22, h, 0.22), p + Vector3(0, h * 0.5, 0), dark)
			_lantern(p + Vector3(0, h + 0.15, 0), glow)
	# vật cản thấp: thùng gỗ + bao tải
	for c in ([[-5.0, -2.5, 1.0], [-4.1, -1.6, 0.8], [5.2, 3.2, 0.9]] if crates else []):
		var s: float = c[2]
		var cp := Vector3(c[0], deck_y + s * 0.4, c[1])
		_mesh_box(Vector3(s, s * 0.8, s), cp, wood)
		_box_col(Vector3(s, s * 0.8, s), cp)
	var sackm := StandardMaterial3D.new()
	sackm.albedo_color = Color(0.62, 0.55, 0.4)
	for c in [[4.3, 4.0], [-6.2, 4.6], [6.4, -4.8]]:
		var sack := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.42
		sm.height = 0.6
		sm.radial_segments = 20
		sm.rings = 10
		sack.mesh = sm
		sack.material_override = sackm
		sack.position = Vector3(c[0], deck_y + 0.25, c[1])
		_vis.add_child(sack)
	# ~300 khúc gỗ, mặt cắt, nút dây = 300 lượt vẽ → 1 mesh, mỗi vật liệu một lượt
	if not Engine.is_editor_hint():
		MeshMerge.merge(_vis)


func _disc(at: Vector3, r: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 0.012
	cm.radial_segments = 9
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.rotation.x = PI * 0.5
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vis.add_child(mi)


func _lantern(at: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.3, 0.38, 0.3)
	mi.mesh = bm
	mi.material_override = m
	mi.position = at
	_vis.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.72, 0.45)
	l.light_energy = 0.9
	l.omni_range = 6.0
	l.position = at
	_vis.add_child(l)


func _bark(tint: Color, uv: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var tex := load("res://assets/textures/tree_bark_painted.png") as Texture2D
	if tex:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * uv
	m.albedo_color = tint
	m.roughness = 0.95
	return m


func _mesh_box(sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	_vis.add_child(mi)
	return mi


func _box_col(sz: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = pos
	_gen(cs)
	add_child(cs)


func _gen(n: Node) -> void:
	n.set_meta("gen", true)


func _build_rim() -> void:
	if rim_height <= 0.0:
		return
	var rim := StaticBody3D.new()
	rim.name = "Rim"
	rim.collision_layer = 8
	rim.collision_mask = 0
	rim.add_to_group("bullet_pass_through")
	_gen(rim)
	add_child(rim)
	var t := 0.3
	var y := deck_y + rim_height * 0.5
	var sides := [
		[Vector3(size.x + t * 2.0, rim_height, t), Vector3(0, y, -size.y * 0.5 - t * 0.5)],   # bắc
		[Vector3(size.x + t * 2.0, rim_height, t), Vector3(0, y, size.y * 0.5 + t * 0.5)],
		[Vector3(t, rim_height, size.y), Vector3(-size.x * 0.5 - t * 0.5, y, 0)],
		[Vector3(t, rim_height, size.y), Vector3(size.x * 0.5 + t * 0.5, y, 0)],
	]
	for i in sides.size():
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sides[i][0]
		cs.shape = bs
		cs.position = sides[i][1]
		rim.add_child(cs)
		if i == 0:
			_rim_north = cs


## Bọt nước quanh bè (shader raft_wake) + bụi nước tung ở mũi bè (mép bắc – phía nước chảy tới)
func _build_wake() -> void:
	var mi := MeshInstance3D.new()
	_gen(mi)
	var pm := PlaneMesh.new()
	pm.size = Vector2(size.x + 16.0, size.y + 44.0)
	pm.subdivide_width = 1
	pm.subdivide_depth = 1
	pm.center_offset = Vector3(0, 0, 14.0)   # lùi về phía đuôi (nam) để chứa vệt sóng sau bè
	mi.mesh = pm
	mi.position = Vector3(0, 0.03, 0)
	_wake_mat = ShaderMaterial.new()
	_wake_mat.shader = load("res://assets/shaders/raft_wake.gdshader")
	_wake_mat.set_shader_parameter(&"half_size", size * 0.5)
	mi.material_override = _wake_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if Engine.is_editor_hint():
		return
	_spray = CPUParticles3D.new()
	_gen(_spray)
	_spray.amount = 40
	_spray.lifetime = 0.8
	_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_spray.emission_box_extents = Vector3(size.x * 0.5, 0.05, 0.2)
	_spray.position = Vector3(0, 0.1, -size.y * 0.5 - 0.35)
	_spray.direction = Vector3(0, 1, 0.6)
	_spray.spread = 25.0
	_spray.initial_velocity_min = 1.2
	_spray.initial_velocity_max = 2.4
	_spray.gravity = Vector3(0, -7, 0)
	_spray.scale_amount_min = 0.6
	_spray.scale_amount_max = 1.2
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	sm.radial_segments = 4
	sm.rings = 2
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.82, 0.88, 0.76)
	sm.material = m
	_spray.mesh = sm
	add_child(_spray)
