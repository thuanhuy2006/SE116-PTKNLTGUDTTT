@tool
class_name DrawBridge
extends Node3D

## Cầu kéo (khu ẩn H2 – Súng): bản lề ở ĐẦU BÊN KIA vực (gốc node, mặt cầu y = 0), mặt cầu dài `length` theo
## trục −Z cục bộ (về phía người chơi). Lúc đầu cầu dựng đứng, treo nhờ dây và quả đối trọng (treo trước mặt cầu,
## phía người chơi, trên khoảng không của vực) trên khung cầu
## (khung + dây + đối trọng nhìn thấy rõ từ bên này vực → người chơi biết bên kia có đường).
## Đối trọng là một WeaponObstacle EYE_SWITCH ẩn hình (`source`): Súng bắn trúng → dây đứt, đối trọng rơi,
## cầu đổ xuống thành lối qua (đã hạ thì giữ mãi). `is_down` cho test / câu đố khác.

@export var source: NodePath
@export var length := 11.0
@export var width := 3.4
@export var lower_time := 1.6
@export var use_camera_focus := true
@export var show_counterweight := true:
	set(v):
		show_counterweight = v
		if is_inside_tree():
			_build()
			_apply(preview if Engine.is_editor_hint() else (1.0 if is_down else 0.0))
@export var desert_style := false:
	set(v):
		desert_style = v
		if is_inside_tree():
			_build()
			_apply(preview if Engine.is_editor_hint() else (1.0 if is_down else 0.0))
@export var lower_message := ""
## Ổ khóa tinh thể tím trên dây đối trọng (dễ nhận chỗ cần bắn từ camera trên cao)
@export var show_target := true
## Xem trước trong editor: 0 = dựng đứng, 1 = đã hạ
@export_range(0.0, 1.0) var preview := 0.0:
	set(v):
		preview = v
		if Engine.is_editor_hint() and _deck_pivot:
			_apply(v)

var is_down := false
var is_raised := true
var _src: Node
var _deck_pivot: Node3D
var _body: AnimatableBody3D
var _weight: Node3D
var _rope: Node3D
var _chains: Array[MeshInstance3D] = []
var _t := 0.0
var _cut := false
var _weight_vel := 0.0

const FRAME_H := 3.4
## Độ cao đối trọng (so với mặt cầu) – thấp để nằm trong khung hình khi đứng ở mép bên này vực
const WEIGHT_Y := 1.3


func _ready() -> void:
	add_to_group(&"xray_ignore")   # cầu là mặt đi – không làm mờ khi Foxy đứng ở đầu cầu
	_build()
	_src = get_node_or_null(source) if not source.is_empty() else null
	is_down = false
	is_raised = true
	_apply(preview if Engine.is_editor_hint() else 0.0)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or is_down:
		return
	if _src == null and not source.is_empty():
		_src = get_node_or_null(source)
	if not _cut and _src != null and bool(_src.get("is_on")):
		_cut = true
		Sfx.play_3d(&"object_cut", global_position, 0.5, 0.05)
		Sfx.play_3d(&"lever_gate", global_position, 0.0, 0.04, 0.80)
		if _rope != null:
			_rope.visible = false
		if use_camera_focus:
			CameraFocus.show(self, global_position + Vector3(0, 0, -length * 0.5), 1.4)
		if lower_message != "" and is_inside_tree():
			get_tree().call_group("hud", "flash_message", lower_message, 2.4)
	if not _cut:
		return
	# đối trọng rơi tự do xuống vực
	if _weight != null and _weight.visible:
		_weight_vel += 22.0 * delta
		_weight.position.y -= _weight_vel * delta
		if _weight.position.y < -30.0:
			_weight.visible = false
	_t = minf(1.0, _t + delta / maxf(lower_time, 0.01))
	# đổ nhanh dần như bị buông (ease-in), chạm mép bên này thì nảy nhẹ
	var k := _t * _t
	if _t >= 1.0:
		is_down = true
		is_raised = false
		Sfx.play_3d(&"hammer_slam", global_position + Vector3(0, 0, -length * 0.5), 0.5, 0.04, 0.82)
	_apply(k)


## k: 0 dựng đứng (+Y) → 1 nằm ngang (−Z)
func _apply(k: float) -> void:
	if _deck_pivot == null:
		return
	_deck_pivot.rotation.x = lerpf(PI * 0.5, 0.0, k)
	_body.position = Vector3.ZERO
	_body.rotation = _deck_pivot.rotation
	# xích từ xà ngang tới đầu cầu
	var tip := _deck_pivot.transform * Vector3(0, 0.1, -length)
	for i in _chains.size():
		var base := Vector3((i * 2 - 1) * (width * 0.5 + 0.25), FRAME_H - 0.2, 0.45)
		var end := tip + Vector3((i * 2 - 1) * (width * 0.5), 0, 0)
		var mid := (base + end) * 0.5
		var d := end - base
		var c := _chains[i]
		c.position = mid
		if d.length_squared() > 0.0001:
			c.basis = Basis(Quaternion(Vector3.UP, d.normalized())).scaled(Vector3(1, d.length(), 1))
		c.visible = k < 0.999 and not _cut


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_chains.clear()
	_weight = null
	_rope = null
	var wood := StandardMaterial3D.new()
	var dark := StandardMaterial3D.new()
	var frame_mat: StandardMaterial3D
	var iron := StandardMaterial3D.new()
	if desert_style:
		wood.albedo_color = Color(0.68, 0.53, 0.35)
		wood.albedo_texture = load("res://assets/textures/wood_texture.png")
		wood.uv1_triplanar = true
		wood.roughness = 0.86
		dark.albedo_color = Color(0.42, 0.30, 0.18)
		dark.albedo_texture = load("res://assets/textures/wood_texture.png")
		dark.uv1_triplanar = true
		dark.roughness = 0.88
		frame_mat = StandardMaterial3D.new()
		frame_mat.albedo_color = Color(0.76, 0.61, 0.43)
		frame_mat.albedo_texture = load("res://assets/textures/desert/sandstone_paving_v3.png")
		frame_mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
		frame_mat.uv1_triplanar = true
		frame_mat.roughness = 0.88
		iron.albedo_color = Color(0.52, 0.40, 0.24)
		iron.metallic = 0.55
		iron.roughness = 0.45
	else:
		wood.albedo_color = Color(0.55, 0.38, 0.22)
		wood.albedo_texture = load("res://assets/textures/tree_bark_painted.png")
		wood.uv1_triplanar = true
		dark.albedo_color = Color(0.32, 0.22, 0.13)
		frame_mat = dark
		iron.albedo_color = Color(0.3, 0.3, 0.33)
		iron.metallic = 0.6
	# mặt cầu (xoay quanh bản lề)
	_deck_pivot = Node3D.new()
	_deck_pivot.name = "Deck"
	add_child(_deck_pivot)
	var planks := int(length / 0.55)
	for i in planks:
		var z := -(i + 0.5) * length / planks
		var p := _box(Vector3(width * (0.94 + 0.06 * sin(i * 2.1)), 0.16, length / planks - 0.06), wood)
		p.position = Vector3(0, -0.08, z)
		p.rotation.y = sin(i * 1.3) * 0.02
		_deck_pivot.add_child(p)
	for s in [-1, 1]:
		var beam := _box(Vector3(0.22, 0.26, length), dark)
		beam.position = Vector3(s * width * 0.5, -0.16, -length * 0.5)
		_deck_pivot.add_child(beam)
	# va chạm mặt cầu (xoay cùng – lúc dựng đứng thành tường chắn)
	_body = AnimatableBody3D.new()
	_body.name = "DeckBody"
	_body.sync_to_physics = false
	add_child(_body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, 0.3, length + 0.6)
	cs.shape = bs
	cs.position = Vector3(0, -0.15, -length * 0.5)
	_body.add_child(cs)
	# khung cầu bên kia: 2 cột + xà ngang (cao, nhìn thấy từ xa)
	var frame := StaticBody3D.new()
	frame.name = "Frame"
	add_child(frame)
	for s in [-1, 1]:
		var post := _box(Vector3(0.45, FRAME_H, 0.45), frame_mat)
		post.position = Vector3(s * (width * 0.5 + 0.35), FRAME_H * 0.5, 0.45)
		frame.add_child(post)
		var pc := CollisionShape3D.new()
		var pb := BoxShape3D.new()
		pb.size = Vector3(0.45, FRAME_H, 0.45)
		pc.shape = pb
		pc.position = post.position
		frame.add_child(pc)
	var top := _box(Vector3(width + 1.4, 0.45, 0.45), frame_mat)
	top.position = Vector3(0, FRAME_H, 0.45)
	frame.add_child(top)
	# Đèn lồng ở chân khung (bên kia) và mố cầu + đèn ở mép bên này: nhìn từ mép này thấy rõ có đường qua
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.8, 0.4)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.65, 0.25)
	glow.emission_energy_multiplier = 1.8
	for s in [-1, 1]:
		_lantern(Vector3(s * (width * 0.5 + 0.35), 1.6, -0.1), glow, iron)
		# mố cầu bên này: cọc gỗ/đá + đèn
		var post := _box(Vector3(0.35, 1.6, 0.35), frame_mat)
		post.position = Vector3(s * (width * 0.5 + 0.3), 0.8, -length - 0.5)
		add_child(post)
		_lantern(Vector3(s * (width * 0.5 + 0.3), 1.75, -length - 0.5), glow, iron)
	var stub := _box(Vector3(width, 0.2, 1.0), wood)
	stub.position = Vector3(0, -0.1, -length - 0.6)
	add_child(stub)
	if show_counterweight:
		# ròng rọc + dây + đối trọng (treo phía sau khung)
		var wheel := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = 0.35
		wm.bottom_radius = 0.35
		wm.height = 0.2
		wheel.mesh = wm
		wheel.material_override = iron
		wheel.rotation.z = PI * 0.5
		wheel.position = Vector3(0, FRAME_H + 0.35, -0.4)
		add_child(wheel)
		# dây dài từ ròng rọc thả xuống, đối trọng treo thấp (ngang tầm mép vực) để đứng bên này vẫn thấy và bắn được
		var rope_len := FRAME_H + 0.35 - WEIGHT_Y
		var rope_mat := StandardMaterial3D.new()
		rope_mat.albedo_color = Color(0.85, 0.7, 0.42)
		rope_mat.emission_enabled = true
		rope_mat.emission = Color(1.0, 0.75, 0.35)
		rope_mat.emission_energy_multiplier = 0.6
		_rope = _box(Vector3(0.13, rope_len, 0.13), rope_mat)
		_rope.position = Vector3(0, WEIGHT_Y + rope_len * 0.5, -1.2)
		add_child(_rope)
		_weight = Node3D.new()
		_weight.name = "Counterweight"
		_weight.position = Vector3(0, WEIGHT_Y, -1.2)
		add_child(_weight)
		var stone := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.6
		sm.height = 1.2
		sm.radial_segments = 8
		sm.rings = 4
		stone.mesh = sm
		var sw := StandardMaterial3D.new()
		sw.albedo_color = Color(0.5, 0.5, 0.52)
		sw.emission_enabled = true
		sw.emission = Color(0.55, 0.25, 0.9)
		sw.emission_energy_multiplier = 0.35
		stone.material_override = sw
		_weight.add_child(stone)
		var band := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.55
		tm.outer_radius = 0.66
		band.mesh = tm
		band.material_override = iron
		_weight.add_child(band)
		# 12/2026: ổ khóa tinh thể tím (của bọn xâm chiếm) trên dây giữ đối trọng – người chơi đứng bên này vực
		# nhận ra "chỗ cần bắn" dù camera nhìn từ trên xuống (quy ước: tinh thể tím phát sáng = phá được)
		if show_target:
			_weight.add_child(_make_target())
	for i in 2:
		var ch := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.04
		cm.height = 1.0
		cm.radial_segments = 4
		cm.rings = 1
		ch.mesh = cm
		ch.material_override = iron
		add_child(ch)
		_chains.append(ch)


func _lantern(pos: Vector3, glow: Material, iron: Material) -> void:
	var cage := _box(Vector3(0.32, 0.4, 0.32), iron)
	cage.position = pos
	add_child(cage)
	var core := _box(Vector3(0.24, 0.3, 0.24), glow)
	core.position = pos
	add_child(core)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.35)
	light.light_energy = 0.8
	light.omni_range = 4.0
	light.position = pos
	add_child(light)


static func _box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	return mi


## Vị trí đối trọng (thế giới) – builder đặt WeaponObstacle ẩn hình trùng chỗ này
func weight_global() -> Vector3:
	return global_transform * Vector3(0, WEIGHT_Y, -1.2)



var _target: Node3D
var _glow_mat: StandardMaterial3D


## Ổ khóa tinh thể tím của bọn xâm chiếm buộc trên dây giữ đối trọng – cùng loại tinh thể trên lưng quái bị nhiễm
## (quy ước chung: thấy tinh thể tím phát sáng = phá được). Súng bắn trúng đối trọng → tinh thể vỡ, dây tuột.
func _make_target() -> Node3D:
	var root := Node3D.new()
	root.name = "CrystalLock"
	root.position = Vector3(0, 0.75, 0)
	var col := Color(0.62, 0.18, 1.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 2.2
	m.roughness = 0.2
	_glow_mat = m
	var shards := [[Vector3(0, 0.05, 0), 0.62, Vector3(0, 0, 0)], [Vector3(0.2, -0.05, 0.05), 0.42, Vector3(0, 0, -0.7)],
		[Vector3(-0.2, -0.04, -0.05), 0.45, Vector3(0.2, 0, 0.75)], [Vector3(0.05, -0.08, 0.2), 0.36, Vector3(0.8, 0, 0.1)],
		[Vector3(-0.05, -0.08, -0.22), 0.34, Vector3(-0.8, 0, -0.1)]]
	for sh in shards:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = float(sh[1]) * 0.32
		cm.height = float(sh[1])
		cm.radial_segments = 5
		cm.rings = 1
		mi.mesh = cm
		mi.material_override = m
		mi.position = sh[0] + Vector3(0, float(sh[1]) * 0.4, 0)
		mi.rotation = sh[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	# dây quấn quanh chân cụm tinh thể
	var wrap := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.16
	tm.outer_radius = 0.24
	wrap.mesh = tm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.85, 0.7, 0.42)
	wrap.material_override = wm
	wrap.position.y = -0.05
	root.add_child(wrap)
	# quầng tím mờ (nhìn xuyên vật cản, cỡ cố định trên màn hình – người chơi thấy từ bên này vực)
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 31.5
			img.set_pixel(x, y, Color(0.7, 0.3, 1.0, clampf(1.0 - r, 0.0, 1.0) * clampf(1.0 - r, 0.0, 1.0) * 0.8))
	var halo := Sprite3D.new()
	halo.texture = ImageTexture.create_from_image(img)
	halo.pixel_size = 0.03
	halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	halo.no_depth_test = true
	halo.shaded = false
	halo.render_priority = 18
	halo.position.y = 0.3
	root.add_child(halo)
	_target = root
	return root


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or _target == null or not is_instance_valid(_target):
		return
	if _cut:
		if _target.visible:
			_shatter()
		return
	var t := Time.get_ticks_msec() * 0.001
	_target.rotation.y = t * 0.6
	if _glow_mat:
		_glow_mat.emission_energy_multiplier = 1.8 + 0.8 * sin(t * 4.0)


## Tinh thể vỡ tung (mảnh tím bay ra) rồi ẩn
func _shatter() -> void:
	var at := _target.global_position
	_target.visible = false
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 24
	p.lifetime = 0.9
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0, -12, 0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.12, 0.12, 0.12)
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.7, 0.3, 1.0)
	mm.emission_enabled = true
	mm.emission = Color(0.7, 0.3, 1.0)
	mm.emission_energy_multiplier = 2.0
	bm.material = mm
	p.mesh = bm
	p.top_level = true
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)
