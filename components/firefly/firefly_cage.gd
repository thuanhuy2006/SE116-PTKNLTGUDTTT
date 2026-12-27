class_name FireflyCage
extends StaticBody3D

const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")
const FarCheck := preload("res://components/perf/far_check.gd")

## Lồng đom đóm = NGUỒN ánh sáng (đèn lồng thì CẦN ánh sáng). Luật 24/12/2026: mở MỘT LẦN, từ đó đứng gần là nạp.
## Hình 25/12/2026 – "ÁNH SÁNG BỊ NHỐT": trước đây lồng đóng đã hắt sáng ra đất cùng màu, cùng chỗ với lúc mở (điện thoại tắt đèn điểm
## thì mở ra còn TỐI hơn), nắp là khối đặc che hết đom đóm khi nhìn từ trên xuống.
##   - ĐÓNG: thân lồng sáng rực, nắp là NAN CONG THƯA nên nhìn từ trên thấy đom đóm chen bên trong; mặt đất quanh lồng TỐI. Lồng xếp thấp
##     trên bệ. Foxy lại gần `NOTICE` m thì đom đóm dồn về phía Foxy, đập vào nan (`_bump`): lồng chồm tới, rung, kêu leng keng – không cần
##     chữ vẫn hiểu phải mở. Chém / bấm tương tác để mở (huy hiệu kiếm). Chưa nạp, chưa là chỗ trú.
##   - MỞ (lưu lại): rung một nhịp rồi BUNG LÊN như lò xo (nan duỗi hết cỡ, nắp bật vọt lên rồi úp lại), ánh sáng TRÀN ra đất tới
##     `clear_radius` 5 m (= vùng sáng đèn), một đàn đom đóm ở lại bay trong vùng đó – nhìn chúng là biết vùng sáng tới đâu.
##     Lồng LUÔN dính với bệ (bản nhấc cả lồng lên trông như bay lên trời; quấn dây leo thì tối, không nhận ra là vật tương tác).
##     Đứng trong `clear_radius` m: ánh sáng không tàn và hồi nhanh, kể cả khi vừa hồi sinh và chưa có đàn.
## Lồng đầu tiên (`grants_swarm`) là nơi Foxy nhận đàn đom đóm. Khi còn đóng, vài con ĐOM ĐÓM LẠC (`STRAY`) tách ra từ chỗ Foxy bay tới lồng rồi
## lượn quanh đó chờ bạn được thả; Foxy bỏ đi quá lồng (vào sương mà chưa có ánh sáng) thì thỉnh thoảng chúng lại bay từ Foxy về lồng.

@export var grants_swarm := false
@export var clear_radius := 5.0

var is_open := false
## Nan lồng duỗi hết cao bấy nhiêu mét; lúc xếp chỉ còn `FOLDED` phần
const BAR_H := 1.5
const FOLDED := 0.45
const FOOT := 0.42
const CAP_H := 0.46
const BARS := 10
## Foxy cách bấy nhiêu mét thì đom đóm trong lồng nhận ra
const NOTICE := 6.5
## Số đom đóm trong lồng · số ở lại bay trong vùng sáng sau khi mở (tất cả chung MỘT MultiMesh)
const INNER := 24
const ROAM := 28
const STRAY := 6
## Foxy còn cách lồng đầu tiên chừng này mét thì đom đóm lạc bay tới lồng · bay nhanh bao nhiêu m/s · bỏ đi xa hơn `STRAY_AWAY` m thì cứ
## `STRAY_AGAIN` giây lại có một đàn bay từ Foxy về
const STRAY_CALL := 27.0
const STRAY_SPEED := 7.0
const STRAY_AWAY := 13.0
const STRAY_REACH := 40.0
const STRAY_AGAIN := 11.0
## Xa hơn chừng này (cả Foxy lẫn chỗ camera nhìn) thì thôi cập nhật từng khung
const SLEEP := 34.0

## 0 = xếp thấp, 1 = duỗi hết (nảy quá 1 một chút lúc bung) · độ tỏa sáng 0..1 · vùng sáng loang ra 0..1 · nắp bật lên thêm (m)
var _k := 0.0
var _glow := 0.0
var _spread := 0.0
var _hop := 0.0
var _shake := 0.0
## Đom đóm dồn về phía Foxy 0..1 · hướng tới Foxy · cú chồm 0..1 · đếm nhịp đập nan
var _want := 0.0
var _dir := Vector3.FORWARD
var _lean := 0.0
var _bump_t := 0.6
var _bumps := 0
## Đom đóm lạc: giây từ lúc bay đi (< 0 = chưa) · chỗ xuất phát (theo gốc lồng) · thời gian bay · còn hiện 0..1
var _stray_t := -1.0
var _stray_from := Vector3.ZERO
var _stray_dur := 1.0
var _stray_k := 0.0
var _lantern: Node3D
var _bars: MeshInstance3D
var _mid_ring: MeshInstance3D
var _core: MeshInstance3D
var _gold: StandardMaterial3D
var _core_mat: StandardMaterial3D
var _cap: MeshInstance3D
var _dots: MultiMesh
var _buf := PackedFloat32Array()
var _seed: Array[Vector3] = []
var _flyers: Array = []
var _light: OmniLight3D
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _pool: MeshInstance3D
var _pool_mat: StandardMaterial3D
var _halo: MeshInstance3D
var _halo_mat: StandardMaterial3D
var _player: Node3D
var _t := 0.0
var _pulse := 0.0
var _dot_mat: StandardMaterial3D

static var _bars_mesh: ArrayMesh
static var _cap_mesh: ArrayMesh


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
		_spread = 1.0
		remove_from_group("tail_hittable")
	_pose()
	_shine()
	_fly_inside()


# =====================================================================
# Dựng hình
# =====================================================================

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
	_gold = StandardMaterial3D.new()
	_gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_gold.albedo_color = Color(1.0, 0.76, 0.28)
	# bệ đá
	var base := CylinderMesh.new()
	base.top_radius = 0.75
	base.bottom_radius = 0.9
	base.height = 0.4
	base.radial_segments = 12
	_mi(base, stone, Vector3(0, 0.2, 0))
	# phần bung ra: nan, vành, nắp nan cong, lõi sáng
	_lantern = Node3D.new()
	_lantern.name = "Lantern"
	add_child(_lantern)
	if _bars_mesh == null:
		_bars_mesh = _make_bars()
		_cap_mesh = _make_cap()
	_bars = _mi(_bars_mesh, _gold, Vector3(0, FOOT, 0), _lantern)   # gốc ở mặt bệ – duỗi / xếp bằng scale.y
	var ring := TorusMesh.new()
	ring.inner_radius = 0.56
	ring.outer_radius = 0.66
	ring.rings = 16
	ring.ring_segments = 6
	_mi(ring, _gold, Vector3(0, FOOT + 0.02, 0), _lantern)
	_mid_ring = _mi(ring, _gold, Vector3(0, 1.1, 0), _lantern)
	_cap = _mi(_cap_mesh, _gold, Vector3(0, 1.9, 0), _lantern)
	var core := SphereMesh.new()
	core.radius = 0.34
	core.height = 0.68
	core.radial_segments = 16
	core.rings = 8
	_core_mat = _glow_mat(null, 0)
	_core_mat.albedo_color = Color(1.0, 0.62, 0.2)
	_core = _mi(core, _core_mat, Vector3(0, 1.0, 0), _lantern)
	# đom đóm trong lồng + đàn ở lại trong vùng sáng: một MultiMesh, tọa độ theo gốc lồng
	_dot_mat = dot_material()
	var q := QuadMesh.new()
	q.size = Vector2(0.27, 0.27)
	_dots = MultiMesh.new()
	_dots.transform_format = MultiMesh.TRANSFORM_3D
	_dots.mesh = q
	_dots.instance_count = INNER + ROAM + STRAY
	_buf.resize((INNER + ROAM + STRAY) * 12)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Dots"
	mmi.multimesh = _dots
	mmi.material_override = _dot_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var reach := STRAY_REACH if grants_swarm else clear_radius
	mmi.custom_aabb = AABB(Vector3(-reach, 0, -reach), Vector3(reach * 2.0, 4.0, reach * 2.0))
	add_child(mmi)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(name) + 5
	for i in INNER + ROAM + STRAY:
		_seed.append(Vector3(rng.randf() * TAU, rng.randf(), rng.randf_range(0.7, 1.4)))
	# cột sáng (chỉ khi mở)
	_beam_mat = _glow_mat(_beam_tex(), 20)
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.albedo_color = Color(1.0, 0.85, 0.4, 0.3)
	var bm := CylinderMesh.new()
	bm.top_radius = 0.7
	bm.bottom_radius = 0.45
	bm.height = 14.0
	bm.cap_top = false
	bm.cap_bottom = false
	bm.radial_segments = 14
	_beam = _mi(bm, _beam_mat, Vector3(0, 9.0, 0))
	# ánh sáng trên đất: đóng chỉ một vệt nhỏ sát bệ, mở thì loang ra hết `clear_radius` (không dùng đèn thật – điện thoại tắt đèn điểm)
	_pool_mat = _glow_mat(_pool_tex(), 4)
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	_pool = _mi(pm, _pool_mat, Vector3(0, 0.06, 0))
	_pool.name = "Pool"
	# quầng quanh thân lồng lúc đóng, vẽ sau sương – thấy từ xa
	_halo_mat = _glow_mat(FireflySwarm._dot_tex(), 20)
	_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var hm := QuadMesh.new()
	hm.size = Vector2(3.0, 3.0)
	_halo = _mi(hm, _halo_mat, Vector3(0, 1.15, 0))
	_halo.name = "ClosedHalo"
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.82, 0.42)
	_light.position.y = 1.5
	_lantern.add_child(_light)


func _mi(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(mi)
	return mi


func _glow_mat(tex: Texture2D, priority: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.76, 0.34)
	m.albedo_texture = tex
	m.render_priority = priority
	return m


static func dot_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_color = Color(1.0, 0.92, 0.5)
	m.albedo_texture = FireflySwarm._dot_tex()
	m.render_priority = 21   # sau lớp sương: thấy được cả khi lồng / Foxy ở trong sương
	return m


## Vật liệu hạt (instancing) – ShaderWarmup vẽ trước
static func warm_instanced_materials() -> Array[Material]:
	return [dot_material()]


## Ống mảnh nối các điểm (4 cạnh)
static func _tube(st: SurfaceTool, pts: PackedVector3Array, r: float) -> void:
	for i in pts.size() - 1:
		var d := (pts[i + 1] - pts[i]).normalized()
		var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized() * r
		var v := d.cross(u).normalized() * r
		for k in 4:
			var a := u * cos(k * TAU / 4.0) + v * sin(k * TAU / 4.0)
			var b := u * cos((k + 1) * TAU / 4.0) + v * sin((k + 1) * TAU / 4.0)
			for p: Vector3 in [pts[i] + a, pts[i + 1] + a, pts[i + 1] + b, pts[i] + a, pts[i + 1] + b, pts[i] + b]:
				st.add_vertex(p)


static func _make_bars() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in BARS:
		var o := Vector3(cos(i * TAU / BARS), 0, sin(i * TAU / BARS)) * 0.6
		_tube(st, PackedVector3Array([o, o + Vector3.UP * BAR_H]), 0.04)
	st.generate_normals()
	return st.commit()


## Nắp: vành + nan cong thưa chụm vào núm trên đỉnh
static func _make_cap() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in BARS:
		var o := Vector3(cos(i * TAU / BARS), 0, sin(i * TAU / BARS))
		var pts := PackedVector3Array()
		for k in 7:
			var a := k / 6.0 * PI * 0.5
			pts.append(o * 0.62 * cos(a) + Vector3.UP * CAP_H * sin(a))
		_tube(st, pts, 0.035)
	var hoop := PackedVector3Array()
	for k in 21:
		hoop.append(Vector3(cos(k * TAU / 20.0) * 0.62, 0, sin(k * TAU / 20.0) * 0.62))
	_tube(st, hoop, 0.055)
	for k in 4:   # núm
		_tube(st, PackedVector3Array([Vector3(0, CAP_H - 0.06, 0), Vector3(0, CAP_H + 0.17, 0)]), 0.13 - k * 0.02)
	st.generate_normals()
	return st.commit()


# =====================================================================
# Luật
# =====================================================================

func lights_point(p: Vector3) -> bool:
	return is_open and Vector2(p.x - global_position.x, p.z - global_position.z).length() <= clear_radius


func fog_clear_points() -> Array[Vector4]:
	return [Vector4(global_position.x, global_position.z, lerpf(2.2, clear_radius, _spread), lerpf(0.85, 1.0, clampf(_glow, 0.0, 1.0)))]


func interact_weapon() -> StringName:
	return &"Sword"


func can_highlight() -> bool:
	return not is_open


## Đốm sáng / huy hiệu tính theo thân lồng, không theo cột sáng và vệt sáng trên đất
func highlight_root() -> Node:
	return _lantern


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
	tw.tween_property(self, "_spread", 1.0, 0.75).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var cap := create_tween()
	cap.tween_property(self, "_hop", 0.75, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	cap.tween_property(self, "_hop", 0.0, 0.45).set_delay(0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var top := global_position + Vector3.UP * 1.5
	Sfx.play_3d(&"checkpoint", global_position, 0.0, 0.02, 1.4)
	SUPPORT_FX.burst(self, top, Color(1.0, 0.85, 0.4), 34, 6.5, 0.28)
	SUPPORT_FX.ground_pulse(self, global_position + Vector3.UP * 0.1, clear_radius, Color(1.0, 0.82, 0.4), 0.75)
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


# =====================================================================
# Mỗi khung hình
# =====================================================================

## Chiều cao nan hiện tại (m)
func _height() -> float:
	return BAR_H * lerpf(FOLDED, 1.0, _k)


## Ánh chập chờn nhẹ lúc còn đóng (0,7..1)
func _flicker() -> float:
	return 0.86 + 0.08 * sin(_t * 2.6) + 0.04 * sin(_t * 6.7 + 1.3) + 0.03 * sin(_t * 15.0)


## Hình theo độ duỗi `_k`: chân luôn đứng trên bệ; rung lúc bị chém / bị đom đóm đập, chồm về phía Foxy theo `_lean`
func _pose() -> void:
	var h := _height()
	_lantern.position = Vector3(sin(_t * 61.0), 0, sin(_t * 47.0)) * 0.05 * _shake
	_lantern.basis = Basis(Vector3.UP.cross(_dir).normalized(), 0.13 * _lean)
	_bars.scale.y = h / BAR_H
	_mid_ring.position.y = FOOT + h * 0.5
	_cap.position.y = FOOT + h - 0.02 + _hop
	_core.position = Vector3(0, FOOT + h * 0.52, 0) + _dir * 0.1 * _want
	_core.scale = Vector3(1.0, clampf(h / BAR_H, 0.6, 1.0), 1.0)


func _shine() -> void:
	var nk := clampf(_glow, 0.0, 1.0)
	var fl := _flicker()
	_core_mat.albedo_color.a = lerpf(0.6 * fl, 0.75, nk)   # vừa đủ ấm lòng lồng – sáng quá thì nuốt mất từng con đom đóm
	_halo.visible = nk < 0.99
	_halo_mat.albedo_color.a = (0.62 * fl + 0.25 * _lean) * (1.0 - nk)
	_beam.visible = nk > 0.01
	_beam_mat.albedo_color.a = (0.26 + 0.08 * sin(_t * 1.7)) * nk + _pulse * 0.3
	# vệt sáng trên đất: đóng 1,5 m và mờ · mở loang tới hết vùng trú
	var r := lerpf(1.5, clear_radius * 1.08, _spread)
	_pool.scale = Vector3(r, 1.0, r)
	var e := lerpf(0.16 * fl, 1.0 + 0.06 * sin(_t * 2.0), nk) + _pulse * 0.4
	_pool_mat.albedo_color = Color(1.0 * e, 0.72 * e, 0.3 * e, 1.0)
	_light.light_energy = lerpf(0.5 * fl, 2.8 + 0.35 * sin(_t * 2.6), nk) + _pulse * 3.0
	_light.omni_range = lerpf(2.4, clear_radius * 1.5, nk)


## Đóng: cả đàn chen trong lồng thấp, Foxy lại gần thì dồn về phía Foxy · mở: xoáy cao trong lồng, một đàn nữa bay khắp vùng sáng
func _fly_inside() -> void:
	var nk := clampf(_glow, 0.0, 1.0)
	var hh := _height() + CAP_H * 0.5
	var fl := _flicker()
	for i in INNER:
		var s := _seed[i]
		var h := fposmod(s.y + _t * lerpf(0.1, 0.25, nk) * s.z, 1.0)
		var a := s.x + _t * lerpf(1.3, 2.2, nk) * s.z
		var r := 0.42 * sin(h * PI) + 0.08
		var at := Vector3(cos(a) * r, FOOT + 0.1 + h * (hh - 0.15), sin(a) * r)
		if _want > 0.01:
			# dồn vào nan phía Foxy, mỗi cú chồm thì ép sát hơn
			var press := _dir * (0.4 + 0.16 * _lean) + Vector3(-_dir.z, 0, _dir.x) * sin(a * 1.7) * 0.3
			at = at.lerp(Vector3(press.x, at.y, press.z), _want * (0.55 + 0.35 * s.y))
		_put_dot(i, at, (0.85 + 0.4 * sin(_t * 7.0 + s.x * 3.0)) * lerpf(1.05 * fl, 1.1, nk))
	for i in ROAM:
		var s := _seed[INNER + i]
		# rải đều diện tích (căn bậc hai), nhiều con ở gần rìa để thấy vùng sáng tới đâu
		var r := clear_radius * lerpf(0.3, 0.97, sqrt(s.y)) + 0.25 * sin(_t * 0.9 * s.z + s.x)
		var a := s.x + _t * 0.11 * s.z * (1.0 if i % 2 == 0 else -1.0)
		var at := Vector3(cos(a) * r, 0.5 + 0.55 * s.z + 0.35 * sin(_t * 1.3 * s.z + s.x * 2.0), sin(a) * r)
		_put_dot(INNER + i, at * Vector3(_spread, 1.0, _spread), (0.95 + 0.5 * sin(_t * 2.4 * s.z + s.x * 5.0)) * _spread)
	for i in STRAY:
		_put_dot(INNER + ROAM + i, _stray_at(i), _stray_k * (1.5 + 0.4 * sin(_t * 6.0 + i * 1.9)))
	_dots.buffer = _buf


## Chỗ con đom đóm lạc thứ i (theo gốc lồng): nối đuôi nhau từ chỗ Foxy bay tới, vào quỹ đạo lượn quanh lồng
func _stray_at(i: int) -> Vector3:
	var a := i * TAU / STRAY + _t * (1.5 + 0.12 * (i % 3))
	var ring := Vector3(cos(a) * 1.3, 1.35 + 0.5 * sin(_t * 1.9 + i * 2.1), sin(a) * 1.3)
	var k := clampf((_stray_t - i * 0.13) / _stray_dur, 0.0, 1.0)
	if k >= 1.0:
		return ring
	var wob := Vector3(sin(_t * 5.0 + i), 0.8 * sin(_t * 3.4 + i * 1.7), cos(_t * 4.2 + i)) * 0.32 * minf(1.0, 4.0 * (1.0 - k))
	return _stray_from.lerp(ring, k * (2.0 - k) * 0.35 + k * 0.65) + wob


func _update_strays(delta: float) -> void:
	if not grants_swarm:
		return
	if is_open:
		_stray_k = move_toward(_stray_k, 0.0, delta / 0.8)
		return
	if _player == null:
		return
	var d := _player.global_position - global_position
	var far := Vector2(d.x, d.z).length()
	var again := _stray_t > STRAY_AGAIN and far > STRAY_AWAY and far < STRAY_REACH - 3.0
	if (_stray_t < 0.0 and far < STRAY_CALL) or again:
		_stray_t = 0.0
		_stray_k = 0.0
		_stray_from = Vector3(d.x, d.y + 1.7, d.z).move_toward(Vector3(0, 1.4, 0), minf(1.5, far))
		_stray_dur = maxf(0.6, far / STRAY_SPEED)
	if _stray_t >= 0.0:
		_stray_t += delta
		_stray_k = move_toward(_stray_k, 1.0, delta / 0.5)


func _put_dot(i: int, at: Vector3, size: float) -> void:
	var o := i * 12
	var k := maxf(size, 0.001)
	_buf[o] = k
	_buf[o + 3] = at.x
	_buf[o + 5] = k
	_buf[o + 7] = at.y
	_buf[o + 10] = k
	_buf[o + 11] = at.z


## Foxy đứng gần lồng còn đóng: đom đóm dồn tới, cứ đập hai nhịp rồi nghỉ. Leng keng nhỏ dần rồi thôi – đứng lâu không bị ồn
func _call_out(delta: float) -> void:
	var near := false
	if not is_open and _player:
		var d := _player.global_position - global_position
		d.y = 0.0
		near = d.length() < NOTICE and d.length() > 0.05
		if near:
			_dir = _dir.slerp(d.normalized(), 1.0 - exp(-6.0 * delta)).normalized() if _dir.dot(d.normalized()) > -0.95 else d.normalized()
	_want = move_toward(_want, 1.0 if near else 0.0, delta * 2.5)
	_lean = maxf(0.0, _lean - delta * 4.5)
	if not near:
		_bump_t = minf(_bump_t, 0.6)
		_bumps = 0
		return
	_bump_t -= delta
	if _bump_t <= 0.0:
		_bump_t = 0.3 if _bumps % 2 == 0 else 1.7
		_bump()


func _bump() -> void:
	_lean = 1.0
	_shake = maxf(_shake, 0.45)
	if _bumps < 8:
		Sfx.play_3d(&"bell_chime", global_position, -9.0 - _bumps * 1.2, 0.06, 2.1 if _bumps % 2 == 0 else 1.9)
	_bumps += 1


func _process(delta: float) -> void:
	_t += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _flyers.is_empty() and _pulse <= 0.0 and FarCheck.is_far(self, global_position, STRAY_REACH if grants_swarm and not is_open else SLEEP):
		return
	_pulse = maxf(0.0, _pulse - delta * 0.8)
	_shake = maxf(0.0, _shake - delta * 2.6)
	_call_out(delta)
	_update_strays(delta)
	_pose()
	_shine()
	_fly_inside()
	_fly_to_player(delta)
	if is_open or _player == null or not InputMap.has_action("interact"):
		return
	if Input.is_action_just_pressed("interact") and _player.global_position.distance_to(global_position) < 2.8:
		_open()


func _fly_to_player(delta: float) -> void:
	for f in _flyers.duplicate():
		f.t += delta * 1.6
		var mi: MeshInstance3D = f.n
		if f.t < 0.0:
			continue
		var k := minf(f.t, 1.0)
		var from := _lantern.global_position + Vector3.UP * (FOOT + _height() * 0.5)
		var to := (_player.global_position + Vector3(0, 1.3, 0)) if _player else from
		var mid := from.lerp(to, 0.5) + Vector3(cos(f.a), 1.3, sin(f.a)) * 1.3
		mi.global_position = from.lerp(mid, k).lerp(mid.lerp(to, k), k)
		if f.t >= 1.0:
			mi.queue_free()
			_flyers.erase(f)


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


## Vệt sáng trên đất: giữ sáng tới gần rìa rồi mới tắt – thấy rõ vùng sáng rộng tới đâu, không có viền gắt
static func _pool_tex() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 0.88, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.36), Color(1, 1, 1, 0.14), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t
