class_name PyramidSealedDoor
extends Node3D

## Cửa đá đôi phong ấn lối vào Đại Kim Tự Tháp (Gồm 2 cánh trượt, 2 ổ khóa cổ ngữ Trái/Phải, huy hiệu tâm & xiềng xích đồng).
## Khi giải 1/2 Quiz: thắp sáng ổ khóa tương ứng (Quiz 1 = Trái/Bắc, Quiz 2 = Phải/Nam).
## Khi giải 2/2 Quiz: nung sáng huy hiệu trung tâm -> vỡ tan xích & phong ấn -> tách 2 cánh cửa sang 2 bên.

const TEX_RUNE_OFF := preload("res://assets/models/desert/pyramid_sealed_door/tex_door_rune_off.png")
const TEX_RUNE_LIT := preload("res://assets/models/desert/pyramid_sealed_door/tex_door_rune_lit.png")
const SEAL_PIVOT := Vector3(0.0, 3.65, -0.56)

@export var slide_distance: float = 3.85
@export var blocked_hint: String = "Cửa Kim Tự Tháp bị phong ấn! Hãy giải Quiz 1 (Bắc) và Quiz 2 (Nam) để thắp sáng 2 ổ khóa."

var is_open: bool = false
var lock1_lit: bool = false
var lock2_lit: bool = false

var _warn_cd: float = 0.0
var _open_tween: Tween
var _center_orig_pos: Vector3 = Vector3.ZERO
var _chains_orig_pos: Vector3 = Vector3.ZERO

@onready var _left_pivot: Node3D = get_node_or_null("DoorLeftPivot") as Node3D
@onready var _right_pivot: Node3D = get_node_or_null("DoorRightPivot") as Node3D
@onready var _gem_left: MeshInstance3D = get_node_or_null("DoorLeftPivot/LockGem_Left") as MeshInstance3D
@onready var _gem_right: MeshInstance3D = get_node_or_null("DoorRightPivot/LockGem_Right") as MeshInstance3D
@onready var _light_left: OmniLight3D = get_node_or_null("DoorLeftPivot/LockLight_Left") as OmniLight3D
@onready var _light_right: OmniLight3D = get_node_or_null("DoorRightPivot/LockLight_Right") as OmniLight3D
@onready var _center_seal: MeshInstance3D = get_node_or_null("CenterSeal") as MeshInstance3D
@onready var _seal_chains: MeshInstance3D = get_node_or_null("SealChains") as MeshInstance3D
@onready var _center_light: OmniLight3D = get_node_or_null("CenterLight") as OmniLight3D
@onready var _body_col: CollisionShape3D = get_node_or_null("Body/CollisionShape3D") as CollisionShape3D
@onready var _warn_area: Area3D = get_node_or_null("WarnArea") as Area3D


func _ready() -> void:
	if _center_seal != null:
		_center_orig_pos = _center_seal.position
	if _seal_chains != null:
		_chains_orig_pos = _seal_chains.position

	if _warn_area != null and not _warn_area.body_entered.is_connected(_on_warn_body_entered):
		_warn_area.body_entered.connect(_on_warn_body_entered)

	# Đồng bộ trạng thái đèn/vật liệu ban đầu (tránh để đèn bật sẵn khi vừa vào map)
	set_lock_lit(1, lock1_lit, false)
	set_lock_lit(2, lock2_lit, false)
	if _center_light != null and not is_open:
		_center_light.visible = false
		_center_light.light_energy = 0.0


func _process(delta: float) -> void:
	if _warn_cd > 0.0:
		_warn_cd = maxf(_warn_cd - delta, 0.0)


func get_lock_world_pos(idx: int) -> Vector3:
	if idx == 1:
		return to_global(Vector3(1.95, 3.65, -0.58))
	return to_global(Vector3(-1.95, 3.65, -0.58))


func get_camera_focus_world_pos() -> Vector3:
	# Đứng chéo nhẹ phía trước mặt cửa (-Z cục bộ / hướng Tây thế giới) để thấy trọn 2 ổ khóa & 2 cánh cửa trượt
	return to_global(Vector3(0.5, 2.5, -7.0))


func set_lock_lit(idx: int, lit: bool, with_fx: bool = true) -> void:
	var gem_mesh: MeshInstance3D = null
	var lock_light: OmniLight3D = null
	if idx == 1:
		lock1_lit = lit
		gem_mesh = _gem_left
		lock_light = _light_left
	elif idx == 2:
		lock2_lit = lit
		gem_mesh = _gem_right
		lock_light = _light_right
	else:
		return

	if gem_mesh != null:
		if lit:
			gem_mesh.set_surface_override_material(0, _make_lit_rune_material(3.2))
		else:
			gem_mesh.set_surface_override_material(0, null)

	if lock_light != null:
		lock_light.visible = lit
		lock_light.light_energy = 4.2 if lit else 0.0

	if lit and with_fx and is_inside_tree():
		_spawn_spark_burst(get_lock_world_pos(idx), 1.0, 22)
		_shake_player_camera(0.08, 0.25)


func open(immediate: bool = false) -> void:
	if is_open and not immediate:
		return
	is_open = true

	if _body_col != null:
		if immediate:
			_body_col.disabled = true
		else:
			_body_col.set_deferred("disabled", true)
	if _warn_area != null:
		if immediate:
			_warn_area.monitoring = false
		else:
			_warn_area.set_deferred("monitoring", false)

	if _open_tween != null and _open_tween.is_valid():
		_open_tween.kill()

	if immediate or not is_inside_tree():
		if _center_seal != null:
			_center_seal.visible = false
		if _seal_chains != null:
			_seal_chains.visible = false
		if _center_light != null:
			_center_light.visible = false
			_center_light.light_energy = 0.0
		if _left_pivot != null:
			_left_pivot.position.x = slide_distance
		if _right_pivot != null:
			_right_pivot.position.x = -slide_distance
		return

	# Pha 1 (0.00..0.55s): Nung sáng lõi huy hiệu giữa cửa & rung căng dây xích đồng
	var core_idx := _find_center_core_surface_index()
	if _center_seal != null and core_idx >= 0:
		_center_seal.set_surface_override_material(core_idx, _make_lit_rune_material(4.0))
	if _center_light != null:
		_center_light.visible = true
		_center_light.light_energy = 0.2

	_open_tween = create_tween()
	if _center_light != null:
		_open_tween.tween_property(_center_light, "light_energy", 5.5, 0.45)
	_open_tween.parallel().tween_method(_apply_tension_jitter, 0.0, 1.0, 0.55)

	# Pha 2 (0.55..1.00s): Huy hiệu & 4 dây xích đồng vỡ tan trong chớp lửa vàng (co theo tâm Y=3.65m)
	_open_tween.tween_callback(_on_chains_shatter_burst)
	if _center_seal != null:
		_open_tween.tween_method(func(s: float) -> void: _scale_centered(_center_seal, _center_orig_pos, s), 1.0, 1.18, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _seal_chains != null:
		_open_tween.parallel().tween_method(func(s: float) -> void: _scale_centered(_seal_chains, _chains_orig_pos, s), 1.0, 1.12, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _center_seal != null:
		_open_tween.tween_method(func(s: float) -> void: _scale_centered(_center_seal, _center_orig_pos, s), 1.18, 0.02, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _seal_chains != null:
		_open_tween.parallel().tween_method(func(s: float) -> void: _scale_centered(_seal_chains, _chains_orig_pos, s), 1.12, 0.02, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_open_tween.tween_callback(_hide_center_seal_and_chains)

	# Pha 3 (1.00..2.45s): Cả 2 cánh cửa đá nặng trượt dạt sang Trái (Bắc) và Phải (Nam) vào hốc trụ Pylon
	_open_tween.tween_callback(func() -> void:
		_shake_player_camera(0.09, 1.4)
		Sfx.play_3d(&"stone_door", global_position, -2.0, 0.03))
	if _left_pivot != null:
		_open_tween.tween_property(_left_pivot, "position:x", slide_distance, 1.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _right_pivot != null:
		_open_tween.parallel().tween_property(_right_pivot, "position:x", -slide_distance, 1.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if _center_light != null:
		_open_tween.parallel().tween_property(_center_light, "light_energy", 0.0, 1.1)
	_open_tween.tween_callback(func() -> void:
		if _center_light != null:
			_center_light.visible = false
	)


func _on_warn_body_entered(body: Node) -> void:
	if is_open or _warn_cd > 0.0:
		return
	if body != null and (body.is_in_group(&"player") or body.name == "Player"):
		_warn_cd = 2.5
		if is_inside_tree():
			get_tree().call_group(&"hud", &"flash_message", blocked_hint, 2.8)


func _apply_tension_jitter(phase: float) -> void:
	var amp := 0.045 * sin(phase * PI)
	var ox := sin(phase * 48.0) * amp
	var oy := cos(phase * 39.0) * amp * 0.7
	var off := Vector3(ox, oy, 0.0)
	if _center_seal != null:
		_center_seal.position = _center_orig_pos + off
	if _seal_chains != null:
		_seal_chains.position = _chains_orig_pos - off * 0.8


func _on_chains_shatter_burst() -> void:
	if _center_seal != null:
		_center_seal.position = _center_orig_pos
	if _seal_chains != null:
		_seal_chains.position = _chains_orig_pos
	if is_inside_tree():
		_spawn_spark_burst(to_global(Vector3(0.0, 3.65, -0.65)), 1.5, 36)
		_shake_player_camera(0.14, 0.35)


func _scale_centered(node: Node3D, base_pos: Vector3, s: float) -> void:
	if node == null:
		return
	node.scale = Vector3.ONE * s
	node.position = base_pos + SEAL_PIVOT * (1.0 - s)


func _hide_center_seal_and_chains() -> void:
	if _center_seal != null:
		_center_seal.visible = false
	if _seal_chains != null:
		_seal_chains.visible = false


func _find_center_core_surface_index() -> int:
	if _center_seal == null or _center_seal.mesh == null:
		return -1
	var count := _center_seal.mesh.get_surface_count()
	for si in range(count):
		var mat := _center_seal.mesh.surface_get_material(si)
		if mat != null and mat.resource_name == "mat_center_seal_core":
			return si
	return count - 1


func _make_lit_rune_material(energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = TEX_RUNE_LIT
	m.albedo_color = Color(1.0, 0.92, 0.72)
	m.roughness = 0.25
	m.metallic = 0.12
	m.emission_enabled = true
	m.emission = Color(1.0, 0.58, 0.14)
	m.emission_texture = TEX_RUNE_LIT
	m.emission_energy_multiplier = energy
	return m


func _spawn_spark_burst(world_pos: Vector3, scale_mul: float, count: int) -> void:
	if not is_inside_tree():
		return
	var host: Node = get_tree().current_scene
	if host == null:
		host = self
	var burst := Node3D.new()
	burst.name = "DoorRuneBurst"
	host.add_child(burst)
	burst.global_position = world_pos

	# Quả cầu lóe sáng mở rộng nhanh tại điểm kích hoạt
	var flash_mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.45 * scale_mul
	sph.height = 0.90 * scale_mul
	flash_mi.mesh = sph
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fmat.albedo_color = Color(1.0, 0.76, 0.28, 0.95)
	flash_mi.material_override = fmat
	burst.add_child(flash_mi)

	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.vertex_color_use_as_albedo = true

	var pmesh := SphereMesh.new()
	pmesh.radius = 0.08 * scale_mul
	pmesh.height = 0.16 * scale_mul
	pmesh.radial_segments = 6
	pmesh.rings = 3
	pmesh.material = pmat

	var sparks := CPUParticles3D.new()
	sparks.mesh = pmesh
	sparks.amount = count
	sparks.lifetime = 0.65
	sparks.one_shot = true
	sparks.explosiveness = 0.92
	sparks.direction = Vector3(0.0, 0.35, 0.0)
	sparks.spread = 180.0
	sparks.initial_velocity_min = 2.8 * scale_mul
	sparks.initial_velocity_max = 6.2 * scale_mul
	sparks.gravity = Vector3(0.0, -5.0, 0.0)
	sparks.scale_amount_min = 0.7
	sparks.scale_amount_max = 1.4
	sparks.color = Color(1.0, 0.68, 0.18, 1.0)
	sparks.emitting = true
	burst.add_child(sparks)

	var tw := burst.create_tween()
	tw.tween_property(flash_mi, "scale", Vector3.ONE * 2.6, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(fmat, "albedo_color:a", 0.0, 0.28)
	tw.tween_interval(0.60)
	tw.tween_callback(burst.queue_free)


func _shake_player_camera(amp: float, dur: float) -> void:
	if not is_inside_tree():
		return
	var p := get_tree().get_first_node_in_group(&"player")
	if p != null and p.has_method(&"trigger_screen_shake"):
		p.call(&"trigger_screen_shake", amp, dur)
