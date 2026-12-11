class_name HammerThunderAwaken
extends Node3D

## Trạng thái "Thần Lôi" sau cutscene Ultimate Búa (gắn làm con của Foxy3D, tự hủy khi hết giờ):
## - Hào quang vàng rực quanh người (dùng lại `HammerKiAura` tông vàng) + lớp phủ phát sáng vàng trên model.
## - Sét trắng – xanh chạy dọc thân Foxy theo các xương của skeleton (giật liên tục, đổi hình mỗi ~0,05 s),
##   thỉnh thoảng phóng 1 tia xuống đất cạnh chân.
## - Ánh sáng vàng toả ra xung quanh; 1 giây cuối hào quang chớp tắt báo sắp hết.
## Hiệu lực (bất tử, x2 sát thương, không tốn nội tại) nằm ở Foxy3D: `is_thunder_awakened()`.

const HAMMER_KI_AURA_SCRIPT := preload("res://entities/player_3d/hammer_ki_aura.gd")
const THUNDER_VFX := preload("res://entities/player_3d/thunder_vfx.gd")

## Một đoạn tia sét dựng sẵn (0,0,0) → (0,1,0); sét dọc thân = nhiều bản sao căng giữa hai xương (1 lần vẽ)
const BOLT_LINK := preload("res://assets/models/fx/thunder/link.res")
const WARM_INSTANCED := [BOLT_LINK]
const MAX_LINKS := 32

const GOLD := Color(1.0, 0.78, 0.18)
const GOLD_HOT := Color(1.0, 0.93, 0.55)

## Thời lượng (s)
var duration: float = 5.0
## Gọi khi hết giờ (Foxy3D khôi phục chỉ số)
var on_finished: Callable = Callable()

var foxy: Node3D = null
var time_left: float = 5.0

var _t: float = 0.0
var _rng := RandomNumberGenerator.new()
var _aura: Node3D = null
var _overlay_mat: StandardMaterial3D = null
var _meshes: Array[MeshInstance3D] = []
var _light: OmniLight3D = null
var _links: MultiMesh = null
var _link_n: int = 0
var _body_regen_t: float = 0.0
var _discharge_t: float = 0.3
var _skeleton: Skeleton3D = null
var _bone_parent: PackedInt32Array = PackedInt32Array()
var _bone_ok: Array[int] = []
var _body_mat: ShaderMaterial = null
var _finished: bool = false


func _ready() -> void:
	_rng.randomize()
	time_left = duration
	if foxy == null:
		foxy = get_parent() as Node3D

	# 1. Hào quang vàng (Ki aura) quanh người
	_aura = HAMMER_KI_AURA_SCRIPT.new()
	_aura.name = "ThunderGoldAura"
	add_child(_aura)

	# 2. Lớp phủ vàng phát sáng trên model Foxy
	_overlay_mat = StandardMaterial3D.new()
	_overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay_mat.albedo_color = Color(GOLD.r, GOLD.g, GOLD.b, 0.16)
	_overlay_mat.emission_enabled = true
	_overlay_mat.emission = GOLD
	_overlay_mat.emission_energy_multiplier = 1.1
	if foxy != null:
		var model_root := foxy.get_node_or_null("VisualRoot/Model")
		if model_root != null:
			for child in model_root.find_children("*", "MeshInstance3D", true, false):
				var mi := child as MeshInstance3D
				if mi != null:
					_meshes.append(mi)
			for child in model_root.find_children("*", "Skeleton3D", true, false):
				_skeleton = child as Skeleton3D
				break
	_collect_bones()

	# 3. Ánh sáng vàng
	_light = OmniLight3D.new()
	_light.name = "ThunderGoldLight"
	_light.light_color = GOLD_HOT
	_light.omni_range = 6.5
	_light.light_energy = 2.6
	_light.shadow_enabled = false
	add_child(_light)
	_light.position = Vector3(0.0, 1.1, 0.0)

	# 4. Sét dọc thân
	_body_mat = THUNDER_VFX.make_bolt_material(Color(1.0, 1.0, 1.0), Color(0.35, 0.62, 1.0), 2.4)
	_body_mat.set_shader_parameter("width", 0.15)
	_links = MultiMesh.new()
	_links.transform_format = MultiMesh.TRANSFORM_3D
	_links.mesh = BOLT_LINK
	_links.instance_count = MAX_LINKS
	_links.visible_instance_count = 0
	var body_node := MultiMeshInstance3D.new()
	body_node.name = "BodyLightning"
	body_node.top_level = true
	body_node.multimesh = _links
	body_node.material_override = _body_mat
	body_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body_node.ignore_occlusion_culling = true
	body_node.extra_cull_margin = 20.0   # các bản sao đặt theo tọa độ thế giới, đổi liên tục
	add_child(body_node)
	body_node.global_transform = Transform3D.IDENTITY


func _collect_bones() -> void:
	_bone_ok.clear()
	if _skeleton == null:
		return
	var n := _skeleton.get_bone_count()
	_bone_parent.resize(n)
	for i in range(n):
		_bone_parent[i] = _skeleton.get_bone_parent(i)
	# Chỉ lấy xương có cha và đủ dài (bỏ xương ngón tay li ti / xương gốc ở gốc toạ độ)
	for i in range(n):
		var p := _bone_parent[i]
		if p < 0:
			continue
		var a := _skeleton.get_bone_global_pose(i).origin
		var b := _skeleton.get_bone_global_pose(p).origin
		if a.distance_to(b) * _skeleton.global_transform.basis.get_scale().x >= 0.05:
			_bone_ok.append(i)


func _process(delta: float) -> void:
	if _finished:
		return
	_t += delta
	time_left -= delta
	if foxy == null or not is_instance_valid(foxy) or (foxy.has_method("is_dead") and bool(foxy.call("is_dead"))):
		finish()
		return
	if time_left <= 0.0:
		finish()
		return

	# Chớp tắt 1 giây cuối
	var ending := time_left < 1.0
	var blink := 1.0
	if ending:
		blink = 0.35 + 0.65 * float(int(time_left * 10.0) % 2)

	if _aura != null and _aura.has_method("update_aura"):
		_aura.call("update_aura", delta, 3, GOLD)
		_aura.visible = blink > 0.5 or not ending

	var pulse := 0.5 + 0.5 * sin(_t * 9.0)
	if _overlay_mat != null:
		_overlay_mat.albedo_color = Color(GOLD.r, GOLD.g, GOLD.b, lerpf(0.10, 0.22, pulse) * blink)
		_overlay_mat.emission_energy_multiplier = lerpf(0.8, 1.5, pulse) * blink
	# Giữ lớp phủ vàng (state Hold tạm thay bằng lớp phủ tụ lực của nó, xong thì trả về null)
	for mi in _meshes:
		if mi != null and is_instance_valid(mi) and mi.material_overlay == null:
			mi.material_overlay = _overlay_mat

	if _light != null:
		_light.light_energy = (2.2 + 1.2 * pulse) * blink

	# Sét chạy dọc thân
	_body_regen_t += delta
	if _body_regen_t >= 0.05:
		_body_regen_t = 0.0
		_regen_body_bolts()
	var flick := (0.65 + 0.35 * _rng.randf()) * (blink if ending else 1.0)
	_body_mat.set_shader_parameter("alpha", clampf(flick, 0.0, 1.0))

	# Thỉnh thoảng phóng 1 tia nhỏ từ người xuống đất
	_discharge_t -= delta
	if _discharge_t <= 0.0:
		_discharge_t = _rng.randf_range(0.35, 0.7)
		var ang := _rng.randf() * TAU
		var ground := foxy.global_position + Vector3(cos(ang), 0.0, sin(ang)) * _rng.randf_range(0.9, 1.7)
		ground.y = foxy.global_position.y + 0.05
		var host := foxy.get_parent()
		if host != null:
			THUNDER_VFX.spawn_burst(host, ground, 0.6, 0.45, false, Vector3.ZERO, Callable(), true)


func _bone_world(i: int) -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(i).origin


func _regen_body_bolts() -> void:
	_link_n = 0
	var center := foxy.global_position + Vector3.UP * 0.8
	var arcs := 6
	if _skeleton != null and _bone_ok.size() > 0:
		for _k in range(arcs):
			# Chuỗi 2–4 xương nối nhau (vd. bàn tay → cẳng tay → vai), tia sét chạy theo chuỗi đó
			var b := _bone_ok[_rng.randi() % _bone_ok.size()]
			var chain: Array[Vector3] = [_bone_world(b)]
			var steps := _rng.randi_range(2, 4)
			var cur := b
			for _s in range(steps):
				var p := _bone_parent[cur]
				if p < 0:
					break
				chain.append(_bone_world(p))
				cur = p
			if chain.size() < 2:
				continue
			if _rng.randf() < 0.5:
				chain.reverse()
			for j in range(chain.size() - 1):
				_add_link(_push_out(chain[j], center), _push_out(chain[j + 1], center))
			# 1 nhánh nhỏ văng ra ngoài
			if _rng.randf() < 0.6:
				var s := _push_out(chain[_rng.randi() % chain.size()], center)
				var out := (s - center)
				out.y *= 0.4
				out = out.normalized() if out.length_squared() > 0.0001 else Vector3.UP
				_add_link(s, s + (out + THUNDER_VFX._rand_unit(_rng) * 0.6).normalized() * _rng.randf_range(0.25, 0.55))
	else:
		# Không có skeleton: sét chạy theo mặt trụ quanh người
		for _k in range(arcs):
			var a0 := _rng.randf() * TAU
			var a1 := a0 + _rng.randf_range(-1.4, 1.4)
			var r := 0.42
			var p0 := foxy.global_position + Vector3(cos(a0) * r, _rng.randf_range(0.1, 1.5), sin(a0) * r)
			var p1 := foxy.global_position + Vector3(cos(a1) * r, _rng.randf_range(0.1, 1.5), sin(a1) * r)
			_add_link(p0, p1)
	_links.visible_instance_count = _link_n


## Căng một đoạn sét giữa hai điểm (xoay ngẫu nhiên quanh trục nên mỗi đoạn nhìn một khác)
func _add_link(a: Vector3, b: Vector3) -> void:
	var y := b - a
	var l := y.length()
	if _link_n >= MAX_LINKS or l < 0.01:
		return
	var x := y.cross(Vector3.RIGHT if absf(y.x) < l * 0.8 else Vector3.UP).normalized().rotated(y / l, _rng.randf() * TAU)
	_links.set_instance_transform(_link_n, Transform3D(Basis(x * l, y, x.cross(y / l) * l), a))
	_link_n += 1


## Đẩy điểm xương ra ngoài bề mặt cơ thể một chút để tia sét nằm trên da chứ không chìm trong model
func _push_out(p: Vector3, center: Vector3) -> Vector3:
	var d := p - center
	d.y *= 0.3
	if d.length_squared() < 0.0001:
		return p
	return p + d.normalized() * 0.1


func finish() -> void:
	if _finished:
		return
	_finished = true
	for mi in _meshes:
		if mi != null and is_instance_valid(mi) and mi.material_overlay == _overlay_mat:
			mi.material_overlay = null
	_meshes.clear()
	if on_finished.is_valid():
		on_finished.call()
	queue_free()
