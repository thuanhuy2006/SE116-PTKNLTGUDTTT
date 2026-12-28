class_name Checkpoint
extends Area3D

## Trụ checkpoint (assets/models/checkpoint/checkpoint.tscn). Ba trạng thái nhìn khác hẳn nhau:
##   - Chưa kích hoạt: viên đá xám mờ, vài đốm sáng lững lờ quanh đá (dễ nhận ra là vật đặc biệt).
##   - Đang là điểm hồi sinh: đá sáng xanh, ngọn lửa xanh trên đỉnh, đèn tỏa sáng.
##   - Đã kích hoạt trước đó (không phải điểm hiện tại): đá và lửa sáng dịu.
## Foxy tới trong 4,5 m (không bị vách che): hiệu ứng kích hoạt (vòng sáng lan trên đất, cột sáng, tia lửa, đá nảy), hồi đầy máu,
## HUD báo "Đã lưu điểm hồi sinh". Lại gần trụ cũ thì nó thành điểm hồi sinh hiện tại.

signal reached(checkpoint: Checkpoint)

## Mesh viên đá trên đỉnh trụ
@export var stone: MeshInstance3D
@export var active_color := Color(0.45, 0.85, 1.0)
## Điểm hồi sinh (Marker3D con, đặt cạnh trụ). Không gán thì hồi sinh tại gốc node + 0,5 m
@export var respawn_marker: Node3D
@export var saved_text := "Đã lưu điểm hồi sinh"

static var _current: Checkpoint

var activated := false
var _gem_mat: StandardMaterial3D
var _flame: Node3D
var _flame_mat: StandardMaterial3D
var _light: OmniLight3D
var _motes: CPUParticles3D
var _halo: MeshInstance3D
var _beam: MeshInstance3D
var _t := 0.0
var _pop := 0.0
## Foxy đang đứng trong vùng, chờ kích hoạt
var _waiting: Node3D
var _gm: Node


func _ready() -> void:
	_gm = get_tree().root.get_node_or_null("GameManager")
	add_to_group("checkpoint")
	add_to_group("highlightable")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_build_fx()
	_apply_look()


func is_current() -> bool:
	return _current == self


## InteractHighlight (12/2026): checkpoint đã có trụ đá + viên ngọc sáng riêng – không gắn thêm biểu tượng nổi
func can_highlight() -> bool:
	return false


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and not is_current():
		_waiting = body


func _on_body_exited(body: Node3D) -> void:
	if body == _waiting:
		_waiting = null


## Vùng nhận rộng (bán kính 4,5 m – đi ngang qua là dính) nên phải nhìn thấy nhau mới tính: không kích hoạt xuyên vách. Đang mở màn tải thì
## chờ, để người chơi thấy được hiệu ứng. Mỗi lần bước vào chỉ kích hoạt một lần.
func _physics_process(_delta: float) -> void:
	if _waiting == null:
		return
	if not is_instance_valid(_waiting) or is_current():
		_waiting = null
	elif not (_gm != null and _gm.call("is_loading_open")) and _sees(_waiting):
		activate(_waiting)


func _sees(body: Node3D) -> bool:
	var from := global_position + Vector3.UP * 2.2
	var to := body.global_position + Vector3.UP * 1.0
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	var skip: Array[RID] = [get_rid()]
	for n in find_children("*", "StaticBody3D", true, false):
		skip.append((n as StaticBody3D).get_rid())
	if body is CollisionObject3D:
		skip.append((body as CollisionObject3D).get_rid())
	q.exclude = skip
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Thành điểm hồi sinh hiện tại + hiệu ứng, hồi đầy máu, lưu (Level gọi thẳng cho checkpoint đầu tiên lúc vào màn)
func activate(body: Node3D) -> void:
	_waiting = null
	if is_current():
		return
	var first := not activated
	activated = true
	var prev := _current
	_current = self
	if prev and is_instance_valid(prev):
		prev._apply_look()
	_apply_look()
	_play_activate(first)
	Sfx.play_3d(&"checkpoint", global_position, -0.5, 0.03)
	var hp := body.get_node_or_null("Health")
	if hp and hp.has_method("heal_full"):
		hp.call("heal_full")
	get_tree().call_group("hud", "flash_message", saved_text, 2.0)
	reached.emit(self)


func get_respawn_position() -> Vector3:
	if respawn_marker:
		return respawn_marker.global_position
	return global_position + Vector3(0, 0.5, 0)


func _gem_pos() -> Vector3:
	return stone.position if stone else Vector3(0, 2.85, 0)


func _build_fx() -> void:
	_gem_mat = StandardMaterial3D.new()
	_gem_mat.albedo_color = Color(0.55, 0.58, 0.62)
	_gem_mat.roughness = 0.4
	_gem_mat.emission_enabled = true
	if stone:
		stone.material_override = _gem_mat
	var gp := _gem_pos()
	# Ngọn lửa xanh trên viên đá (2 hình nón lồng nhau)
	_flame = Node3D.new()
	_flame.name = "Flame"
	_flame.position = gp + Vector3(0, 0.3, 0)
	add_child(_flame)
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flame_mat.albedo_color = Color(0.25, 0.75, 1.0, 0.9)
	var core_mat := _flame_mat.duplicate() as StandardMaterial3D
	core_mat.albedo_color = Color(0.85, 0.97, 1.0, 0.95)
	for k in 2:
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 0.3 - k * 0.14
		c.height = 0.95 - k * 0.4
		c.radial_segments = 8
		c.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = c
		mi.material_override = _flame_mat if k == 0 else core_mat
		mi.position.y = c.height / 2.0 - 0.05
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flame.add_child(mi)
	# Vầng sáng quanh đá + cột sáng mờ đánh dấu điểm hồi sinh hiện tại (thấy từ xa)
	var hm := StandardMaterial3D.new()
	hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.albedo_color = Color(0.3, 0.8, 1.0, 0.28)
	hm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_halo = MeshInstance3D.new()
	_halo.name = "Halo"
	var hs := SphereMesh.new()
	hs.radius = 0.5
	hs.height = 1.0
	_halo.mesh = hs
	_halo.material_override = hm
	_halo.position = gp
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)
	_beam = MeshInstance3D.new()
	_beam.name = "Beam"
	var bc := CylinderMesh.new()
	bc.top_radius = 0.15
	bc.bottom_radius = 0.3
	bc.height = 6.0
	bc.cap_top = false
	bc.cap_bottom = false
	bc.radial_segments = 10
	_beam.mesh = bc
	var bmat := hm.duplicate() as StandardMaterial3D
	bmat.albedo_color = Color(0.3, 0.8, 1.0, 0.16)
	_beam.material_override = bmat
	_beam.position = gp + Vector3(0, 3.3, 0)
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	_light = OmniLight3D.new()
	_light.name = "Glow"
	_light.light_color = active_color
	_light.omni_range = 6.0
	_light.light_energy = 0.0
	_light.position = gp
	add_child(_light)
	# Đốm sáng lững lờ quanh đá (luôn có – báo đây là vật đặc biệt)
	_motes = CPUParticles3D.new()
	_motes.name = "Motes"
	_motes.position = gp
	_motes.amount = 10
	_motes.lifetime = 2.2
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_motes.emission_sphere_radius = 0.7
	_motes.direction = Vector3.UP
	_motes.spread = 30.0
	_motes.gravity = Vector3(0, 0.25, 0)
	_motes.initial_velocity_min = 0.05
	_motes.initial_velocity_max = 0.2
	_motes.scale_amount_min = 0.5
	_motes.scale_amount_max = 1.0
	var dm := SphereMesh.new()
	dm.radius = 0.04
	dm.height = 0.08
	dm.radial_segments = 6
	dm.rings = 3
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = active_color.lightened(0.3)
	dm.material = mm
	_motes.mesh = dm
	add_child(_motes)


## Nhìn theo trạng thái: chưa kích hoạt / đang là điểm hồi sinh / đã kích hoạt trước đó
func _apply_look() -> void:
	if _gem_mat == null:
		return
	var cur := is_current()
	if not activated:
		_gem_mat.albedo_color = Color(0.55, 0.58, 0.62)
		_gem_mat.emission = active_color
		_gem_mat.emission_energy_multiplier = 0.15
		_flame.visible = false
		_halo.visible = false
		_beam.visible = false
		_light.light_energy = 0.0
		_motes.amount = 6
	elif cur:
		_gem_mat.albedo_color = active_color
		_gem_mat.emission = active_color
		_gem_mat.emission_energy_multiplier = 2.2
		_flame.visible = true
		_flame.scale = Vector3.ONE
		_halo.visible = true
		_beam.visible = true
		_light.light_energy = 1.4
		_motes.amount = 14
	else:
		_gem_mat.albedo_color = active_color.darkened(0.3)
		_gem_mat.emission = active_color
		_gem_mat.emission_energy_multiplier = 0.7
		_flame.visible = true
		_flame.scale = Vector3.ONE * 0.55
		_halo.visible = false
		_beam.visible = false
		_light.light_energy = 0.35
		_motes.amount = 8


func _process(delta: float) -> void:
	_t += delta
	if stone:
		stone.rotation.y += delta * (1.6 if is_current() else 0.5)
		var s := 1.0 + _pop * 0.6
		stone.scale = Vector3.ONE * s
	_pop = maxf(_pop - delta * 2.5, 0.0)
	if _flame.visible:
		var k := 1.0 + sin(_t * 11.0) * 0.1 + sin(_t * 23.0) * 0.05
		var base := 1.0 if is_current() else 0.55
		_flame.scale = Vector3(base, base * k * (1.0 + _pop), base)
	if _halo.visible:
		_halo.scale = Vector3.ONE * (1.0 + sin(_t * 3.0) * 0.1 + _pop * 0.8)
	if not activated and _gem_mat:
		# Đá chưa kích hoạt "thở" nhẹ để gây chú ý
		_gem_mat.emission_energy_multiplier = 0.15 + (sin(_t * 2.2) * 0.5 + 0.5) * 0.35


## Hiệu ứng kích hoạt: vòng sáng lan trên đất, cột sáng, tia lửa, đá nảy, đèn bừng
func _play_activate(big: bool) -> void:
	_pop = 1.0
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(0.3, 0.8, 1.0, 0.9)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.82
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 4
	ring.mesh = tm
	ring.material_override = ring_mat
	ring.position.y = 0.08
	ring.scale = Vector3(0.5, 0.05, 0.5)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	var tw := create_tween().set_parallel()
	var r_end := 5.0 if big else 3.0
	tw.tween_property(ring, "scale", Vector3(r_end, 0.05, r_end), 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring_mat, "albedo_color:a", 0.0, 0.8)
	tw.chain().tween_callback(ring.queue_free)
	if big:
		var pil_mat := ring_mat.duplicate() as StandardMaterial3D
		pil_mat.albedo_color.a = 0.55
		pil_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var pil := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35
		cm.bottom_radius = 0.6
		cm.height = 9.0
		cm.radial_segments = 12
		cm.cap_top = false
		cm.cap_bottom = false
		pil.mesh = cm
		pil.material_override = pil_mat
		pil.position.y = 4.5
		pil.scale = Vector3(0.2, 1, 0.2)
		pil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pil)
		var tp := create_tween()
		tp.tween_property(pil, "scale", Vector3(1, 1, 1), 0.15)
		tp.tween_property(pil_mat, "albedo_color:a", 0.0, 0.9)
		tp.tween_callback(pil.queue_free)
	# Tia lửa bắn lên
	var sp := CPUParticles3D.new()
	sp.position = _gem_pos()
	sp.one_shot = true
	sp.explosiveness = 0.9
	sp.amount = 28 if big else 14
	sp.lifetime = 0.9
	sp.direction = Vector3.UP
	sp.spread = 70.0
	sp.initial_velocity_min = 2.5
	sp.initial_velocity_max = 5.0
	sp.gravity = Vector3(0, -6.0, 0)
	sp.mesh = _motes.mesh
	add_child(sp)
	sp.emitting = true
	get_tree().create_timer(1.5).timeout.connect(sp.queue_free)
	# Đèn bừng lên rồi dịu về mức sáng của điểm hồi sinh hiện tại
	var tl := create_tween()
	tl.tween_property(_light, "light_energy", 4.0, 0.12)
	tl.tween_property(_light, "light_energy", 1.4, 0.7)
