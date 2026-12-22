class_name FireflyCage
extends StaticBody3D

## Lồng đom đóm – ĐIỂM NẠP đom đóm (map Rừng đêm). Hình khác hẳn đèn lồng để nhận ra từ xa trong bóng tối:
## lồng tròn nan vàng phát sáng đứng trên bệ đá, bên trong cả đàn đom đóm xoáy dày, cột sáng vàng bắn lên trời,
## vòng sáng vàng trên mặt đất. Chém hoặc bấm tương tác cạnh lồng: nắp lồng bật lên, đom đóm bay sang Foxy –
## đàn đầy lại cả số con lẫn năng lượng. Không hồi chiêu, dùng bao nhiêu lần cũng được.
## Lồng đầu tiên (`grants_swarm`) là nơi Foxy nhận đàn đom đóm (trước đó chưa có ánh sáng).

@export var grants_swarm := false
@export var clear_radius := 3.5

var _cap: Node3D
var _inner: Array[MeshInstance3D] = []
var _seed: Array[Vector3] = []
var _flyers: Array = []
var _light: OmniLight3D
var _beam_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _player: Node3D
var _t := 0.0
var _pulse := 0.0
var _dot_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("fog_clearer")
	add_to_group("firefly_light")
	add_to_group("tail_hittable")
	add_to_group("firefly_cage")
	_build()


func _build() -> void:
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.7
	cyl.height = 2.2
	cs.shape = cyl
	cs.position.y = 1.1
	add_child(cs)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.36, 0.36, 0.42)
	stone.roughness = 0.95
	var gold := StandardMaterial3D.new()
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.albedo_color = Color(1.0, 0.78, 0.3)
	# bệ đá
	var base := CylinderMesh.new()
	base.top_radius = 0.75
	base.bottom_radius = 0.9
	base.height = 0.4
	base.radial_segments = 12
	_mi(base, stone, Vector3(0, 0.2, 0))
	# nan lồng
	var bar := CylinderMesh.new()
	bar.top_radius = 0.035
	bar.bottom_radius = 0.035
	bar.height = 1.5
	bar.radial_segments = 5
	for i in 10:
		var a := i * TAU / 10.0
		_mi(bar, gold, Vector3(cos(a) * 0.6, 1.15, sin(a) * 0.6))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.56
	ring.outer_radius = 0.66
	ring.rings = 16
	ring.ring_segments = 6
	_mi(ring, gold, Vector3(0, 0.42, 0))
	_mi(ring, gold, Vector3(0, 1.1, 0))
	# nắp lồng (bật lên khi mở)
	_cap = Node3D.new()
	_cap.position.y = 1.9
	add_child(_cap)
	var dome := SphereMesh.new()
	dome.radius = 0.68
	dome.height = 0.7
	dome.is_hemisphere = true
	dome.radial_segments = 12
	dome.rings = 4
	var dm := MeshInstance3D.new()
	dm.mesh = dome
	dm.material_override = gold
	_cap.add_child(dm)
	var knob := SphereMesh.new()
	knob.radius = 0.12
	knob.height = 0.24
	var km := MeshInstance3D.new()
	km.mesh = knob
	km.material_override = gold
	km.position.y = 0.42
	_cap.add_child(km)
	# đom đóm bên trong
	_dot_mat = StandardMaterial3D.new()
	_dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dot_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_dot_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_dot_mat.albedo_color = Color(1.0, 0.92, 0.5)
	_dot_mat.albedo_texture = FireflySwarm._dot_tex()
	var q := QuadMesh.new()
	q.size = Vector2(0.34, 0.34)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name) + 5
	for i in 24:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = _dot_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_inner.append(mi)
		_seed.append(Vector3(rng.randf() * TAU, rng.randf(), rng.randf_range(0.7, 1.4)))
	# lõi sáng
	var core := SphereMesh.new()
	core.radius = 0.32
	core.height = 0.64
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cm.albedo_color = Color(1.0, 0.85, 0.45, 0.55)
	_mi(core, cm, Vector3(0, 1.15, 0))
	# cột sáng
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.albedo_color = Color(1.0, 0.85, 0.4, 0.3)
	_beam_mat.albedo_texture = _beam_tex()
	_beam_mat.render_priority = 20
	var bm := CylinderMesh.new()
	bm.top_radius = 0.7
	bm.bottom_radius = 0.45
	bm.height = 14.0
	bm.cap_top = false
	bm.cap_bottom = false
	bm.radial_segments = 14
	_mi(bm, _beam_mat, Vector3(0, 9.0, 0))
	# vòng sáng trên đất
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring_mat.albedo_color = Color(1.0, 0.8, 0.35, 0.7)
	_ring_mat.albedo_texture = _ring_tex()
	var pm := PlaneMesh.new()
	pm.size = Vector2(5.2, 5.2)
	_mi(pm, _ring_mat, Vector3(0, 0.06, 0))
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.82, 0.42)
	_light.omni_range = clear_radius * 1.8
	_light.light_energy = 2.4
	_light.position.y = 1.5
	add_child(_light)


func _mi(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func lights_point(p: Vector3) -> bool:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() <= clear_radius


func fog_clear_points() -> Array[Vector4]:
	return [Vector4(global_position.x, global_position.z, clear_radius, 1.0)]


func interact_weapon() -> StringName:
	return &""


func can_highlight() -> bool:
	var s := _swarm()
	return s == null or not s.is_full()


func on_tail_hit(_from: Vector3, _from_echo := false) -> void:
	_open()


func _swarm() -> FireflySwarm:
	return get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm


func _open() -> void:
	var s := _swarm()
	if s == null:
		return
	var first := not s.has_swarm
	if s.is_full():
		return
	if first or grants_swarm:
		s.obtain()
	else:
		s.refill_full()
	_pulse = 1.0
	var tw := create_tween()
	tw.tween_property(_cap, "position:y", 2.6, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cap, "position:y", 1.9, 0.5).set_delay(0.5)
	# đom đóm bay từ lồng sang Foxy
	var q := QuadMesh.new()
	q.size = Vector2(0.32, 0.32)
	for i in 10:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = _dot_mat
		mi.top_level = true
		add_child(mi)
		mi.global_position = global_position + Vector3(0, 1.6, 0)
		_flyers.append({"n": mi, "t": -i * 0.05, "a": randf() * TAU})
	get_tree().call_group("firefly_guide", "on_step")


func _process(delta: float) -> void:
	_t += delta
	_pulse = maxf(0.0, _pulse - delta * 0.8)
	for i in _inner.size():
		var s := _seed[i]
		var h := fposmod(s.y + _t * 0.25 * s.z, 1.0)
		var a := s.x + _t * 2.2 * s.z
		var r := 0.42 * sin(h * PI) + 0.08
		_inner[i].position = Vector3(cos(a) * r, 0.5 + h * 1.3, sin(a) * r)
		_inner[i].scale = Vector3.ONE * (0.7 + 0.5 * sin(_t * 7.0 + s.x * 3.0))
	_light.light_energy = 2.4 + 0.35 * sin(_t * 2.6) + _pulse * 3.0
	_beam_mat.albedo_color.a = 0.26 + 0.08 * sin(_t * 1.7) + _pulse * 0.3
	_ring_mat.albedo_color.a = 0.6 + 0.2 * sin(_t * 2.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	for f in _flyers.duplicate():
		f.t += delta * 1.6
		var mi: MeshInstance3D = f.n
		if f.t < 0.0:
			continue
		var k := minf(f.t, 1.0)
		var from := global_position + Vector3(0, 1.6, 0)
		var to := (_player.global_position + Vector3(0, 1.3, 0)) if _player else from
		var mid := from.lerp(to, 0.5) + Vector3(cos(f.a), 1.6, sin(f.a)) * 1.2
		mi.global_position = from.lerp(mid, k).lerp(mid.lerp(to, k), k)
		if f.t >= 1.0:
			mi.queue_free()
			_flyers.erase(f)
	if _player == null or Engine.is_editor_hint() or not InputMap.has_action("interact"):
		return
	if Input.is_action_just_pressed("interact") and _player.global_position.distance_to(global_position) < 2.8:
		_open()


static func _beam_tex() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0, 1)
	t.fill_to = Vector2(0, 0)
	t.width = 4
	t.height = 64
	return t


static func _ring_tex() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 0.72, 0.8, 0.88, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.25), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.3),
		Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t
