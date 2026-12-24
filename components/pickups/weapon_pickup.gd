class_name WeaponPickup
extends Area3D

## Vũ khí rơi lại sau khi hạ boss (boss Rừng → Quạt): bệ rễ trồi lên từ đất, vũ khí lơ lửng xoay trong cột sáng.
## Foxy chạm vào → khựng lại cầm vũ khí lên (đổi sang vũ khí đó), vũ khí bay vào tay, HUD báo, lưu cờ đã có vũ khí
## (`SaveManager` mục "progress" / `save_key`) rồi phát `picked`. Chưa khóa vũ khí – cờ chỉ để màn sau dùng.

signal picked

@export var weapon: StringName = &"Fan"
@export var display_name := "Quạt Gió"
@export var hint := "Phím 2 – thổi bay đống lá, đẩy lùi quái. Vũ khí của vùng Sa mạc."
@export_file("*.tscn") var model_scene := "res://assets/models/weapon/fan/fan.tscn"
## cạnh dài nhất của vũ khí khi trưng (m)
@export var model_size := 2.0
@export var save_key := "weapon_fan"
@export var glow := Color(0.55, 1.0, 0.75)
## false: không dựng bệ rễ (vũ khí trồi lên từ chỗ khác, ví dụ trong quan tài Pharaoh) – chỉ giữ cột sáng + vòng sáng
@export var show_pedestal := true
## false: Foxy chạm vào không tự nhặt – nơi khác gọi `give_to(foxy)` (vd Sylph trao Quạt sau boss Rừng)
@export var auto_collect := true

var taken := false
var _pivot: Node3D
var _base: Node3D
var _light: OmniLight3D
var _t := 0.0


## Đã nhận vũ khí `key` chưa (đọc file save)
static func has_weapon(key: String) -> bool:
	var ml := Engine.get_main_loop() as SceneTree
	var sm := ml.root.get_node_or_null("SaveManager") if ml else null
	return sm != null and bool(sm.call("get_value", "progress", key, false))


func _ready() -> void:
	add_to_group("weapon_pickup")
	collision_layer = 0
	collision_mask = 1 | 2
	monitorable = false
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 1.4
	sh.height = 3.0
	cs.shape = sh
	cs.position.y = 1.5
	add_child(cs)
	_build()
	if auto_collect:
		body_entered.connect(_on_body)
	# bệ rễ trồi lên
	_base.position.y = -2.2
	var tw := create_tween()
	tw.tween_property(_base, "position:y", 0.0, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pivot.scale = Vector3.ONE * 0.01
	tw.tween_property(_pivot, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	if _pivot and not taken:
		_pivot.rotation.y += delta * 1.6
		_pivot.position.y = 2.1 + sin(_t * 2.2) * 0.15
	if _light and not taken:
		_light.light_energy = 2.2 + 0.5 * sin(_t * 3.0)


## Trao vũ khí cho Foxy (bay vào tay) – dùng khi `auto_collect` tắt
func give_to(b: Node3D) -> void:
	_on_body(b)


func _on_body(b: Node3D) -> void:
	if taken or not b.is_in_group("player"):
		return
	taken = true
	var ml := get_tree().root.get_node_or_null("SaveManager")
	if ml:
		ml.call("set_value", "progress", save_key, true)
	# Foxy khựng lại, cầm vũ khí lên
	if "cinematic_lock" in b:
		b.set("cinematic_lock", true)
	if b is CharacterBody3D:
		(b as CharacterBody3D).velocity = Vector3.ZERO
	var hand := b.global_position + Vector3.UP * 1.3
	var tw := create_tween()
	tw.tween_property(_pivot, "global_position", hand, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_pivot, "scale", Vector3.ONE * 0.4, 0.45)
	tw.tween_callback(func() -> void:
		_pivot.visible = false
		_burst(hand)
		Sfx.play(&"weapon_unlock", 0.5, 0.02)
		if b.has_method("switch_weapon"):
			b.call("switch_weapon", weapon)
		var cam := get_viewport().get_camera_3d()
		if cam:
			cam.h_offset = 0.08
			var ct := cam.create_tween()
			ct.tween_property(cam, "h_offset", 0.0, 0.25)
		get_tree().call_group("hud", "flash_message", "Nhận được %s!  %s" % [display_name, hint], 4.0))
	tw.tween_interval(0.9)
	tw.tween_callback(func() -> void:
		if is_instance_valid(b) and "cinematic_lock" in b:
			b.set("cinematic_lock", false)
		picked.emit())
	tw.tween_property(_base, "position:y", -2.4, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_light, "light_energy", 0.0, 1.0)
	tw.tween_callback(queue_free)


func _build() -> void:
	_base = Node3D.new()
	_base.name = "Base"
	add_child(_base)
	var bark := StandardMaterial3D.new()
	var tex := load("res://assets/textures/tree_bark_painted.png") as Texture2D
	if tex:
		bark.albedo_texture = tex
		bark.uv1_triplanar = true
		bark.uv1_scale = Vector3.ONE * 0.7
	bark.albedo_color = Color(0.6, 0.48, 0.38)
	# bệ rễ: gốc to + 4 rễ cong ôm lên
	if show_pedestal:
		_build_pedestal(bark)
	_build_glow()


func _build_pedestal(bark: StandardMaterial3D) -> void:
	var stump := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.55
	cm.bottom_radius = 0.85
	cm.height = 1.1
	cm.radial_segments = 10
	stump.mesh = cm
	stump.material_override = bark
	stump.position.y = 0.55
	_base.add_child(stump)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var r := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.06
		rm.bottom_radius = 0.18
		rm.height = 1.7
		rm.radial_segments = 6
		r.mesh = rm
		r.material_override = bark
		r.position = Vector3(cos(a) * 0.75, 0.75, sin(a) * 0.75)
		r.rotation = Vector3(sin(a) * 0.45, 0, -cos(a) * 0.45)
		_base.add_child(r)


func _build_glow() -> void:
	# vòng sáng trên mặt bệ + cột sáng mờ
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(glow.r, glow.g, glow.b, 0.9)
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.emission_enabled = true
	gm.emission = glow
	gm.emission_energy_multiplier = 2.0
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.45
	tm.outer_radius = 0.56
	ring.mesh = tm
	ring.material_override = gm
	ring.position.y = 1.12
	ring.scale = Vector3(1, 0.3, 1)
	_base.add_child(ring)
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.9
	bm.bottom_radius = 0.6
	bm.height = 7.0
	bm.cap_top = false
	bm.cap_bottom = false
	bm.radial_segments = 16
	beam.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(glow.r, glow.g, glow.b, 0.16)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.material_override = bmat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position.y = 4.6
	_base.add_child(beam)
	# vũ khí lơ lửng
	_pivot = Node3D.new()
	_pivot.name = "Weapon"
	_pivot.position.y = 2.1
	add_child(_pivot)
	var ps := load(model_scene) as PackedScene
	if ps:
		var m := ps.instantiate() as Node3D
		_pivot.add_child(m)
		var aabb := _aabb(m)
		var big := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		if big > 0.001:
			m.scale *= model_size / big
			m.position = -(aabb.get_center() * (model_size / big))
	_light = OmniLight3D.new()
	_light.light_color = glow
	_light.omni_range = 6.0
	_light.position.y = 2.2
	add_child(_light)
	var motes := CPUParticles3D.new()
	motes.amount = 24
	motes.lifetime = 2.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = 0.9
	motes.direction = Vector3.UP
	motes.spread = 15.0
	motes.gravity = Vector3.ZERO
	motes.initial_velocity_min = 0.5
	motes.initial_velocity_max = 1.2
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	sm.radial_segments = 4
	sm.rings = 2
	sm.material = gm
	motes.mesh = sm
	motes.position.y = 1.4
	_base.add_child(motes)


func _aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not _shown(n, m):
			continue   # bỏ mesh bị ẩn (vd. Clip_low / Plane001 của súng) – nếu tính vào, vũ khí bị thu nhỏ tí xíu
		var t := (n as Node3D).global_transform.affine_inverse() * m.global_transform if m.is_inside_tree() else _rel(n, m)
		var b := t * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func _shown(root: Node, n: Node) -> bool:
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D and not (cur as Node3D).visible:
			return false
		cur = cur.get_parent()
	return true


func _rel(root: Node, n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


func _burst(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 30
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -3, 0)
	var m := SphereMesh.new()
	m.radial_segments = 6   # cầu mặc định của Godot 4.224 tam giác – nhân số hạt thì rất nặng
	m.rings = 3
	m.radius = 0.07
	m.height = 0.14
	var mat := StandardMaterial3D.new()
	mat.albedo_color = glow
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = glow
	mat.emission_energy_multiplier = 2.5
	m.material = mat
	p.mesh = m
	get_parent().add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)
