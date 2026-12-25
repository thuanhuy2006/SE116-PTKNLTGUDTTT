class_name FireflyCage
extends StaticBody3D

const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")

## Lồng đom đóm = NGUỒN ánh sáng (đèn lồng thì CẦN ánh sáng). Luật 24/12/2026: mở MỘT LẦN, từ đó đứng gần là nạp.
##   - ĐÓNG: lồng XẾP THẤP trên bệ (nan thụt xuống, nắp úp sát), ánh sáng nhấp nháy nhẹ, thấy được từ xa và qua sương – chưa nạp, chưa là chỗ
##     trú. Chém / bấm tương tác để mở (huy hiệu kiếm).
##   - MỞ (lưu lại): rung một nhịp rồi BUNG LÊN như lò xo – nan duỗi hết cỡ, nắp bật vọt lên rồi hạ xuống úp lại, đom đóm bay sang Foxy; từ
##     đó lồng đứng cao, sáng rực, cột sáng + vệt sáng loang. Lồng LUÔN dính với bệ (bản nhấc cả lồng lên trông như bay lên trời).
##     Đứng trong `clear_radius` m: ánh sáng không tàn và hồi nhanh, kể cả khi vừa hồi sinh và chưa có đàn.
## Lồng đầu tiên (`grants_swarm`) là nơi Foxy nhận đàn đom đóm (trước đó chưa có ánh sáng).

@export var grants_swarm := false
@export var clear_radius := 3.5

var is_open := false
## Nan lồng duỗi hết cao bấy nhiêu mét; lúc xếp chỉ còn `FOLDED` phần
const BAR_H := 1.5
const FOLDED := 0.45
const FOOT := 0.42
## 0 = xếp thấp, 1 = duỗi hết (nảy quá 1 một chút lúc bung) · độ tỏa sáng 0..1 · nắp bật lên thêm (m)
var _k := 0.0
var _glow := 0.0
var _hop := 0.0
var _shake := 0.0
var _lantern: Node3D
var _bars: Node3D
var _mid_ring: MeshInstance3D
var _core: MeshInstance3D
var _gold: StandardMaterial3D
var _core_mat: StandardMaterial3D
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
var _halo_mat: StandardMaterial3D
var _pool_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("fog_clearer")
	add_to_group("firefly_light")
	add_to_group("tail_hittable")
	add_to_group("firefly_cage")
	_build()
	if not Engine.is_editor_hint() and SaveManager.is_cleared(self):
		is_open = true
		_k = 1.0
		_glow = 1.0
		remove_from_group("tail_hittable")
	_pose()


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
	_gold = gold
	# bệ đá
	var base := CylinderMesh.new()
	base.top_radius = 0.75
	base.bottom_radius = 0.9
	base.height = 0.4
	base.radial_segments = 12
	_mi(base, stone, Vector3(0, 0.2, 0))
	# phần bung ra: nan, vành, nắp, đom đóm, lõi sáng
	_lantern = Node3D.new()
	_lantern.name = "Lantern"
	add_child(_lantern)
	# nan lồng (gốc ở mặt bệ – duỗi / xếp bằng scale.y)
	_bars = Node3D.new()
	_bars.position.y = FOOT
	_lantern.add_child(_bars)
	var bar := CylinderMesh.new()
	bar.top_radius = 0.035
	bar.bottom_radius = 0.035
	bar.height = 1.5
	bar.radial_segments = 5
	for i in 10:
		var a := i * TAU / 10.0
		_mi(bar, gold, Vector3(cos(a) * 0.6, BAR_H * 0.5, sin(a) * 0.6)).reparent(_bars, false)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.56
	ring.outer_radius = 0.66
	ring.rings = 16
	ring.ring_segments = 6
	_mi(ring, gold, Vector3(0, FOOT + 0.02, 0)).reparent(_lantern, false)
	_mid_ring = _mi(ring, gold, Vector3(0, 1.1, 0))
	_mid_ring.reparent(_lantern, false)
	# nắp lồng
	_cap = Node3D.new()
	_cap.position.y = 1.9
	_lantern.add_child(_cap)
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
		_lantern.add_child(mi)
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
	_core_mat = cm
	_core = _mi(core, cm, Vector3(0, 1.15, 0))
	_core.reparent(_lantern, false)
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
	# lúc đã mở: vệt sáng loang rộng trên đất (không vẽ vòng tròn)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring_mat.albedo_color = Color(1.0, 0.8, 0.35, 0.7)
	_ring_mat.albedo_texture = FireflySwarm._soft_tex()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * clear_radius * 2.4
	_mi(pm, _ring_mat, Vector3(0, 0.06, 0))
	# lúc còn đóng: vầng sáng loang trên đất + quầng vẽ sau sương (không dùng đèn thật – điện thoại tắt đèn điểm)
	_pool_mat = _glow_mat(FireflySwarm._soft_tex(), 4)
	var gm := PlaneMesh.new()
	gm.size = Vector2(6.4, 6.4)
	_mi(gm, _pool_mat, Vector3(0, 0.05, 0)).name = "ClosedPool"
	_halo_mat = _glow_mat(FireflySwarm._dot_tex(), 20)
	_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var hm := QuadMesh.new()
	hm.size = Vector2(4.6, 4.6)
	_mi(hm, _halo_mat, Vector3(0, 0.8, 0)).name = "ClosedHalo"
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.82, 0.42)
	_light.omni_range = clear_radius * 1.8
	_light.light_energy = 2.4
	_light.position.y = 1.5
	_lantern.add_child(_light)


func _glow_mat(tex: Texture2D, priority: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.76, 0.34)
	m.albedo_texture = tex
	m.render_priority = priority
	return m


## Ánh nhấp nháy nhẹ lúc còn đóng (0,6..1)
func _flicker() -> float:
	return 0.8 + 0.12 * sin(_t * 2.6) + 0.06 * sin(_t * 6.7 + 1.3) + 0.04 * sin(_t * 15.0)


func _mi(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func lights_point(p: Vector3) -> bool:
	return is_open and Vector2(p.x - global_position.x, p.z - global_position.z).length() <= clear_radius


func fog_clear_points() -> Array[Vector4]:
	return [Vector4(global_position.x, global_position.z, lerpf(2.2, clear_radius, _glow), lerpf(0.85, 1.0, _glow))]


func interact_weapon() -> StringName:
	return &"Sword"


func can_highlight() -> bool:
	return not is_open


func on_tail_hit(_from: Vector3, _from_echo := false) -> void:
	_open()


func _swarm() -> FireflySwarm:
	return get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm


func _open() -> void:
	if is_open:
		return
	is_open = true
	remove_from_group("tail_hittable")
	SaveManager.mark_cleared(self)
	var s := _swarm()
	if s:
		s.obtain()
	Sfx.play_3d(&"weapon_block", global_position, -8.0, 0.05, 1.3)
	# rung một nhịp → bung lên như lò xo, nắp vọt lên rồi hạ xuống, đom đóm bay sang Foxy
	_shake = 1.0
	var tw := create_tween()
	tw.tween_interval(0.14)
	tw.tween_callback(_burst)


func _burst() -> void:
	_pulse = 1.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "_k", 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_glow", 1.0, 0.25)
	var cap := create_tween()
	cap.tween_property(self, "_hop", 0.75, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	cap.tween_property(self, "_hop", 0.0, 0.45).set_delay(0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var top := global_position + Vector3.UP * 1.5
	Sfx.play_3d(&"checkpoint", global_position, 0.0, 0.02, 1.4)
	SUPPORT_FX.burst(self, top, Color(1.0, 0.85, 0.4), 34, 6.5, 0.28)
	SUPPORT_FX.ground_pulse(self, global_position + Vector3.UP * 0.1, clear_radius, Color(1.0, 0.82, 0.4))
	var q := QuadMesh.new()
	q.size = Vector2(0.32, 0.32)
	for i in 12:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = _dot_mat
		mi.top_level = true
		add_child(mi)
		mi.global_position = top
		_flyers.append({"n": mi, "t": -i * 0.05, "a": TAU * i / 12.0})
	get_tree().call_group("firefly_guide", "on_step")


## Chiều cao nan hiện tại (m)
func _height() -> float:
	return BAR_H * lerpf(FOLDED, 1.0, _k)


func _core_at() -> Vector3:
	return _lantern.global_position + Vector3.UP * (FOOT + _height() * 0.5)


## Hình theo độ duỗi `_k`: chân luôn đứng trên bệ, rung lúc vừa bị chém
func _pose() -> void:
	var h := _height()
	_lantern.position = Vector3(sin(_t * 61.0), 0, sin(_t * 47.0)) * 0.05 * _shake
	_bars.scale.y = h / BAR_H
	_mid_ring.position.y = FOOT + h * 0.5
	_cap.position.y = FOOT + h - 0.02 + _hop
	_core.position.y = FOOT + h * 0.5
	_core.scale = Vector3(1.0, clampf(h / BAR_H, 0.45, 1.0), 1.0)
	_gold.albedo_color = Color(0.85, 0.62, 0.24).lerp(Color(1.0, 0.8, 0.34), clampf(_glow, 0.0, 1.0))


func _process(delta: float) -> void:
	_t += delta
	_pulse = maxf(0.0, _pulse - delta * 0.8)
	_shake = maxf(0.0, _shake - delta * 2.6)
	_pose()
	var nk := clampf(_glow, 0.0, 1.0)
	# đóng: vài con bò quanh trong lồng thấp · mở: cả đàn xoáy cao trong lồng
	var fl := _flicker()
	var hh := _height()
	for i in _inner.size():
		_inner[i].visible = i < 10 or nk > 0.3
		var s := _seed[i]
		var h := fposmod(s.y + _t * lerpf(0.06, 0.25, nk) * s.z, 1.0)
		var a := s.x + _t * lerpf(0.8, 2.2, nk) * s.z
		var r := lerpf(0.4, 0.44, nk) * sin(h * PI) + 0.08
		_inner[i].position = Vector3(cos(a) * r, FOOT + 0.08 + h * (hh - 0.1), sin(a) * r)
		_inner[i].scale = Vector3.ONE * (0.75 + 0.45 * sin(_t * 7.0 + s.x * 3.0)) * lerpf(0.7 * fl, 1.1, nk)
	_core_mat.albedo_color.a = lerpf(0.5 * fl, 0.7, nk)
	_halo_mat.albedo_color.a = 0.5 * fl * (1.0 - nk)
	_pool_mat.albedo_color.a = 0.55 * fl * (1.0 - nk)
	_light.light_energy = lerpf(1.7 * fl, 2.8 + 0.35 * sin(_t * 2.6), nk) + _pulse * 3.0
	_light.omni_range = lerpf(4.5, clear_radius * 1.8, nk)
	_beam_mat.albedo_color.a = (0.26 + 0.08 * sin(_t * 1.7)) * nk + _pulse * 0.3
	_ring_mat.albedo_color.a = (0.5 + 0.08 * sin(_t * 2.0)) * nk + _pulse * 0.4
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	for f in _flyers.duplicate():
		f.t += delta * 1.6
		var mi: MeshInstance3D = f.n
		if f.t < 0.0:
			continue
		var k := minf(f.t, 1.0)
		var from := _core_at()
		var to := (_player.global_position + Vector3(0, 1.3, 0)) if _player else from
		var mid := from.lerp(to, 0.5) + Vector3(cos(f.a), 1.3, sin(f.a)) * 1.3
		mi.global_position = from.lerp(mid, k).lerp(mid.lerp(to, k), k)
		if f.t >= 1.0:
			mi.queue_free()
			_flyers.erase(f)
	if is_open or _player == null or Engine.is_editor_hint() or not InputMap.has_action("interact"):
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
