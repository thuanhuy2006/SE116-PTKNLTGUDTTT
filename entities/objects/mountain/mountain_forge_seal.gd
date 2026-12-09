class_name MountainForgeSeal
extends StaticBody3D

## Vách phong ấn Cổng Đại Lò Rèn: tấm bazan sẫm chắn ngay trước 2 cánh cửa (gốc = chân giữa vách, mặt trước +Z
## cục bộ). Mặt trước có 3 đĩa đá khắc vạch I / II / III – mỗi Ấn Ký khóa thì đĩa tương ứng chuyển từ tím than
## mờ sang xanh lơ rực (`set_disc_lit`). Đủ 3 ấn → `sink`: tắt va chạm ngay (Foxy đứng sát không bị kẹt), vách rung
## nhẹ, bụi bốc lên và hạ hẳn xuống lòng đất trong `SINK_TIME` giây.
## Dựng hình bằng code (như `SunSealSlab`) theo `size` – `MountainForgeGate` đo khẩu độ 2 cánh cửa rồi đặt `size`
## trước khi thêm vào cây. API an toàn khi cây pause (cổng được đặt `PROCESS_MODE_ALWAYS`, vách kế thừa): tween tạo
## trên chính node, gọi lặp không chạy lại hoạt ảnh.

const SINK_TIME := 2.2
const SHAKE_AMP := 0.05
const SHAKE_HZ := 13.0
const DISC_OFF_ALBEDO := Color(0.2, 0.13, 0.3)
const DISC_OFF_EMISSION := Color(0.35, 0.2, 0.6)
const DISC_OFF_ENERGY := 0.3
const DISC_ON_ALBEDO := Color(0.55, 0.85, 0.95)
const DISC_ON_EMISSION := Color(0.3, 0.95, 1.0)
const DISC_ON_ENERGY := 3.0
## Năng lượng đỉnh của chớp sáng lúc thắp (không instant)
const DISC_FLASH_ENERGY := 7.0
const DISC_LIGHT_ENERGY := 1.1
const BASALT_TEX := preload("res://assets/textures/mountain/cooled_basalt_albedo.png")
const DUST_COLOR := Color(0.3, 0.27, 0.25, 0.7)

## Rộng × cao × dày (m). Cổng đặt lại theo khẩu độ cửa trước khi `_ready`.
@export var size := Vector3(7.6, 6.9, 1.2)

## true khi đã hạ xong hẳn (hoặc chốt tức thì).
var is_sunk := false

var _vis: Node3D
var _col: CollisionShape3D
var _disc_mats: Array[StandardMaterial3D] = []
var _disc_lights: Array[OmniLight3D] = []
var _lit: Array[bool] = [false, false, false]
var _disc_tweens: Array[Tween] = [null, null, null]
var _sinking := false
var _sink_tween: Tween
var _dust: CPUParticles3D
var _sink_light: OmniLight3D


func _ready() -> void:
	add_to_group(&"no_gun_auto_aim")
	if _vis == null:
		_build()


## Số đĩa đang sáng.
func lit_count() -> int:
	return _lit.count(true)


## Năng lượng phát sáng hiện tại của đĩa i (0 nếu không có).
func disc_energy(i: int) -> float:
	if i < 0 or i >= _disc_mats.size():
		return 0.0
	return _disc_mats[i].emission_energy_multiplier


func sink_duration() -> float:
	return SINK_TIME


## Thắp đĩa i (0..2). `instant` = đặt màu cuối ngay; không thì chớp sáng nhỏ rồi dịu về mức sáng.
## Gọi lặp không chạy lại hiệu ứng (gọi `instant` khi đang chớp → chốt màu cuối).
func set_disc_lit(i: int, instant: bool) -> void:
	if i < 0 or i >= 3:
		return
	if _vis == null:
		_build()
	if _lit[i]:
		if instant:
			_finish_disc(i)
		return
	_lit[i] = true
	var m := _disc_mats[i]
	m.albedo_color = DISC_ON_ALBEDO
	m.emission = DISC_ON_EMISSION
	if instant or _sinking or is_sunk or not is_inside_tree():
		_finish_disc(i)
		return
	# sáng ngay từ khung này (không chờ tween chạy), rồi chớp lên đỉnh và dịu về mức sáng
	m.emission_energy_multiplier = DISC_ON_ENERGY
	var l := _disc_lights[i]
	l.visible = true
	l.light_energy = DISC_LIGHT_ENERGY
	var tw := create_tween()
	_disc_tweens[i] = tw
	tw.tween_property(m, "emission_energy_multiplier", DISC_FLASH_ENERGY, 0.12)
	tw.parallel().tween_property(l, "light_energy", DISC_LIGHT_ENERGY * 3.0, 0.12)
	tw.tween_property(m, "emission_energy_multiplier", DISC_ON_ENERGY, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "light_energy", DISC_LIGHT_ENERGY, 0.55)
	tw.tween_callback(_finish_disc.bind(i))


## Hạ vách xuống lòng đất. Va chạm tắt NGAY lúc bắt đầu. `instant` (hoặc ngoài cây) = chốt vị trí cuối.
## Gọi lặp khi đang hạ không chạy lại; `sink(true)` lúc đang hạ → chốt ngay.
func sink(instant: bool) -> void:
	if is_sunk:
		return
	if _vis == null:
		_build()
	_set_collision(false)
	if instant or not is_inside_tree():
		_finish_sink()
		return
	if _sinking:
		return
	_sinking = true
	for k in 3:
		if _lit[k]:
			_finish_disc(k)
	_dust.emitting = true
	_sink_light.visible = true
	_sink_tween = create_tween()
	_sink_tween.tween_method(_sink_step, 0.0, 1.0, SINK_TIME)
	_sink_tween.tween_callback(_finish_sink)


func _sink_drop() -> float:
	return size.y + 0.2


## t 0..1: hạ dần (êm lúc đầu và cuối), rung ngang ±SHAKE_AMP, đèn / bụi dịu dần cuối hành trình.
func _sink_step(t: float) -> void:
	var e := t * t * (3.0 - 2.0 * t)
	var shake := SHAKE_AMP * sin(t * SINK_TIME * TAU * SHAKE_HZ) * (1.0 - t * t)
	_vis.position = Vector3(shake, -_sink_drop() * e, 0.0)
	_sink_light.light_energy = 1.6 * (1.0 - t)
	# đèn đĩa đi theo vách xuống đất → tắt dần sớm (không rọi xuyên mặt đất)
	for l in _disc_lights:
		l.light_energy = DISC_LIGHT_ENERGY * maxf(1.0 - t * 4.0, 0.0)
	if t > 0.8:
		_dust.emitting = false


func _finish_sink() -> void:
	if _sink_tween != null and _sink_tween.is_valid():
		_sink_tween.kill()
	_sink_tween = null
	_sinking = false
	is_sunk = true
	_vis.position = Vector3(0.0, -_sink_drop(), 0.0)
	_vis.visible = false
	for l in _disc_lights:
		l.visible = false
	_dust.emitting = false
	_sink_light.visible = false


func _finish_disc(i: int) -> void:
	var tw := _disc_tweens[i]
	if tw != null and tw.is_valid():
		tw.kill()
	_disc_tweens[i] = null
	var m := _disc_mats[i]
	m.albedo_color = DISC_ON_ALBEDO
	m.emission = DISC_ON_EMISSION
	m.emission_energy_multiplier = DISC_ON_ENERGY
	var l := _disc_lights[i]
	# vách đã chìm: đèn đĩa nằm dưới đất → tắt
	l.visible = not is_sunk
	l.light_energy = DISC_LIGHT_ENERGY


func _set_collision(on: bool) -> void:
	collision_layer = 1 if on else 0
	if _col != null:
		_col.set_deferred("disabled", not on)


# --- Dựng hình ---

func _build() -> void:
	_vis = Node3D.new()
	_vis.name = "Visual"
	add_child(_vis)
	var stone := _stone_mat(Color(0.34, 0.32, 0.37))
	var dark := _stone_mat(Color(0.2, 0.19, 0.23))
	# Thân vách
	_box(_vis, "Slab", size, Vector3(0.0, size.y * 0.5, 0.0), stone)
	# Gờ chân + mũ đỉnh + 2 sườn dọc (nổi ra trước)
	_box(_vis, "Plinth", Vector3(size.x + 0.2, 0.45, size.z + 0.3), Vector3(0.0, 0.225, 0.0), dark)
	_box(_vis, "Cap", Vector3(size.x + 0.3, 0.4, size.z + 0.25), Vector3(0.0, size.y - 0.2, 0.0), dark)
	for sx: float in [-1.0, 1.0]:
		_box(_vis, "Rib", Vector3(0.35, size.y - 0.85, 0.2), Vector3(sx * (size.x * 0.5 - 0.3), size.y * 0.5, size.z * 0.5 + 0.08), dark)
	# Dải khắc ngang nối 3 đĩa
	var face_z := size.z * 0.5
	var disc_y := size.y * 0.56
	_box(_vis, "Band", Vector3(size.x - 1.2, 0.3, 0.1), Vector3(0.0, disc_y, face_z + 0.04), dark)
	var spacing := minf(size.x * 0.29, 2.3)
	var radius := minf(spacing * 0.38, 0.85)
	for i in 3:
		var c := Vector3((float(i) - 1.0) * spacing, disc_y, face_z)
		# Vành đá quanh đĩa
		var bezel := _disc_mesh("Bezel_%d" % (i + 1), radius + 0.18, 0.16, dark)
		bezel.position = c + Vector3(0.0, 0.0, 0.08)
		_vis.add_child(bezel)
		# Đĩa phát sáng – vật liệu riêng mỗi đĩa
		var m := StandardMaterial3D.new()
		m.albedo_color = DISC_OFF_ALBEDO
		m.roughness = 0.5
		m.emission_enabled = true
		m.emission = DISC_OFF_EMISSION
		m.emission_energy_multiplier = DISC_OFF_ENERGY
		_disc_mats.append(m)
		var disc := _disc_mesh("Disc_%d" % (i + 1), radius, 0.12, m)
		disc.position = c + Vector3(0.0, 0.0, 0.2)
		_vis.add_child(disc)
		# Vạch I / II / III nổi trên mặt đĩa (đá sẫm – nổi bật trên nền sáng)
		var bars := i + 1
		for k in bars:
			var bx := (float(k) - float(bars - 1) * 0.5) * radius * 0.42
			_box(_vis, "Mark_%d_%d" % [i + 1, k + 1], Vector3(radius * 0.17, radius * 1.05, 0.1), c + Vector3(bx, 0.0, 0.3), dark)
		var l := OmniLight3D.new()
		l.name = "DiscLight_%d" % (i + 1)
		l.light_color = DISC_ON_EMISSION
		l.light_energy = 0.0
		l.omni_range = 3.5
		l.visible = false
		l.position = c + Vector3(0.0, 0.0, 1.0)
		_vis.add_child(l)
		_disc_lights.append(l)
	# Va chạm thân vách (không gồm hình nổi mặt trước)
	_col = CollisionShape3D.new()
	_col.name = "SlabShape"
	var bs := BoxShape3D.new()
	bs.size = size
	_col.shape = bs
	_col.position.y = size.y * 0.5
	add_child(_col)
	# Bụi + đèn lúc hạ – đứng yên ở chân vách (không theo vách xuống đất)
	_dust = _make_dust()
	add_child(_dust)
	_sink_light = OmniLight3D.new()
	_sink_light.name = "SinkLight"
	_sink_light.light_color = Color(1.0, 0.55, 0.25)
	_sink_light.omni_range = 7.0
	_sink_light.light_energy = 0.0
	_sink_light.visible = false
	_sink_light.position = Vector3(0.0, 0.8, size.z * 0.5 + 1.2)
	add_child(_sink_light)


func _stone_mat(tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = BASALT_TEX
	m.albedo_color = tint
	m.roughness = 0.9
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.35, 0.35, 0.35)
	return m


func _box(parent: Node3D, n: String, s: Vector3, p: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.material_override = mat
	mi.position = p
	parent.add_child(mi)
	return mi


## Trụ dẹt quay mặt ra +Z.
func _disc_mesh(n: String, r: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 24
	mi.mesh = cm
	mi.material_override = mat
	mi.rotation.x = PI * 0.5
	return mi


func _make_dust() -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	ps.name = "SinkDust"
	ps.emitting = false
	ps.amount = 70
	ps.lifetime = 1.4
	ps.position = Vector3(0.0, 0.15, 0.0)
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ps.emission_box_extents = Vector3(size.x * 0.5, 0.1, size.z * 0.5 + 0.3)
	ps.direction = Vector3.UP
	ps.spread = 50.0
	ps.initial_velocity_min = 1.0
	ps.initial_velocity_max = 2.6
	ps.gravity = Vector3(0.0, -1.2, 0.0)
	ps.damping_min = 0.8
	ps.damping_max = 1.6
	var m := SphereMesh.new()
	m.radius = 0.32
	m.height = 0.64
	m.radial_segments = 6
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = DUST_COLOR
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mat
	ps.mesh = m
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.45))
	sc.add_point(Vector2(1, 1.0))
	ps.scale_amount_curve = sc
	return ps
