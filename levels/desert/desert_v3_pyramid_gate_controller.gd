class_name DesertV3PyramidGateController
extends Node3D

## Bộ điều khiển cửa phong ấn Kim Tự Tháp Desert V3:
## - Theo dõi trạng thái giải đố của Quiz 1 (cánh Trái/Bắc) và Quiz 2 (cánh Phải/Nam).
## - Khi giải 1/2: phóng quả cầu lửa bay vòng cung từ bàn đích Quiz tới ổ khóa tương ứng,
##   lia camera tới cửa cho người chơi thấy ổ khóa bùng sáng rồi trả camera về.
## - Khi giải 2/2: phóng cầu lửa kích hoạt ổ khóa còn lại -> giữ camera tại cửa trong suốt
##   chuỗi nung sáng huy hiệu, vỡ xích & trượt 2 cánh cửa đá sang 2 bên -> trả camera về player.

signal gate_opened

const FIREBALL_FLIGHT_TIME := 1.05
const HOLD_SINGLE_LOCK := 1.45
const HOLD_UNLOCK_SEQUENCE := 3.70

@export var quiz1_path: NodePath
@export var quiz2_path: NodePath
@export var gate_path: NodePath
@export var cinematic_enabled: bool = true

var quiz1_solved: bool = false
var quiz2_solved: bool = false
var gate_unlocked: bool = false
var is_on: bool = false

var _quiz1: Node
var _quiz2: Node
var _gate: Node


func _ready() -> void:
	if not quiz1_path.is_empty():
		_quiz1 = get_node_or_null(quiz1_path)
	if not quiz2_path.is_empty():
		_quiz2 = get_node_or_null(quiz2_path)
	if not gate_path.is_empty():
		_gate = get_node_or_null(gate_path)

	if _gate != null and _gate.has_method(&"set_lock_lit"):
		_gate.call(&"set_lock_lit", 1, false, false)
		_gate.call(&"set_lock_lit", 2, false, false)

	if _quiz1 != null:
		if _quiz1.has_signal(&"puzzle_solved") and not _quiz1.is_connected(&"puzzle_solved", _on_quiz1_solved):
			_quiz1.connect(&"puzzle_solved", _on_quiz1_solved)
		if bool(_quiz1.get(&"is_on")):
			_on_quiz_solved(1, true)

	if _quiz2 != null:
		if _quiz2.has_signal(&"puzzle_solved") and not _quiz2.is_connected(&"puzzle_solved", _on_quiz2_solved):
			_quiz2.connect(&"puzzle_solved", _on_quiz2_solved)
		if bool(_quiz2.get(&"is_on")):
			_on_quiz_solved(2, true)


func _on_quiz1_solved() -> void:
	_on_quiz_solved(1, false)


func _on_quiz2_solved() -> void:
	_on_quiz_solved(2, false)


func _on_quiz_solved(idx: int, immediate: bool = false) -> void:
	if idx == 1:
		if quiz1_solved:
			return
		quiz1_solved = true
	elif idx == 2:
		if quiz2_solved:
			return
		quiz2_solved = true
	else:
		return

	var both_done := quiz1_solved and quiz2_solved
	var player := get_tree().get_first_node_in_group(&"player") if is_inside_tree() else null
	var use_cinematic := (
		not immediate
		and cinematic_enabled
		and DisplayServer.get_name() != "headless"
		and player != null
		and bool(player.get(&"camera_focus_enabled"))
		and _gate != null
	)

	if not use_cinematic:
		if _gate != null and _gate.has_method(&"set_lock_lit"):
			_gate.call(&"set_lock_lit", idx, true, false)
		if both_done:
			if not gate_unlocked:
				gate_unlocked = true
				is_on = true
				if _gate != null and _gate.has_method(&"open"):
					_gate.call(&"open", true)
				gate_opened.emit()
				_flash_hud("Cả 2 Quiz đã hoàn thành — Cửa Kim Tự Tháp đã mở!", 3.0)
		else:
			_flash_hud("Đã giải Quiz %d (1/2) — Ổ khóa Kim Tự Tháp đã thắp sáng!" % idx, 2.5)
		return

	# Gameplay thực tế: bắn quả cầu lửa từ bàn đích Quiz tới ổ khóa & lia camera theo dõi toàn bộ
	var target_lock_pos: Vector3 = _gate.call(&"get_lock_world_pos", idx)
	_spawn_fireball_vfx(_get_quiz_fireball_origin(idx), target_lock_pos, FIREBALL_FLIGHT_TIME)
	var cam_target: Vector3 = _gate.call(&"get_camera_focus_world_pos")

	if both_done:
		if not gate_unlocked:
			gate_unlocked = true
			is_on = true
			gate_opened.emit()
		CameraFocus.show(self, cam_target, HOLD_UNLOCK_SEQUENCE, func() -> void:
			if not is_instance_valid(_gate):
				return
			if _gate.has_method(&"set_lock_lit"):
				_gate.call(&"set_lock_lit", idx, true, true)
			_flash_hud("Cả 2 Quiz đã hoàn thành — Cửa Kim Tự Tháp đang mở!", 3.5)
			if is_inside_tree():
				get_tree().create_timer(0.45).timeout.connect(func() -> void:
					if is_instance_valid(_gate) and _gate.has_method(&"open"):
						_gate.call(&"open", false)
				)
		)
	else:
		CameraFocus.show(self, cam_target, HOLD_SINGLE_LOCK, func() -> void:
			if not is_instance_valid(_gate):
				return
			if _gate.has_method(&"set_lock_lit"):
				_gate.call(&"set_lock_lit", idx, true, true)
			_flash_hud("Đã giải Quiz %d (1/2) — Ổ khóa Kim Tự Tháp đã thắp sáng!" % idx, 2.8)
		)


func _get_quiz_fireball_origin(idx: int) -> Vector3:
	var q: Node = _quiz1 if idx == 1 else _quiz2
	if q == null:
		return global_position + Vector3(0.0, 2.0, 0.0)
	if q.has_method(&"ensure_loaded"):
		var loaded: Variant = q.call(&"ensure_loaded")
		if loaded is Node3D:
			q = loaded
	if not (q is Node3D):
		return global_position + Vector3(0.0, 2.0, 0.0)
	for child_name in ["GoalPad", "GoalPlatform", "PuzzleBall"]:
		var n := q.get_node_or_null(child_name)
		if n is Node3D:
			return (n as Node3D).global_position + Vector3(0.0, 1.35, 0.0)
	return (q as Node3D).global_position + Vector3(9.0, 1.35, 10.0)


func _spawn_fireball_vfx(from_pos: Vector3, to_pos: Vector3, duration: float) -> void:
	if not is_inside_tree():
		return
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_parent() if get_parent() != null else self

	var orb := Node3D.new()
	orb.name = "QuizUnlockFireball"
	host.add_child(orb)
	orb.global_position = from_pos

	var core := MeshInstance3D.new()
	var core_sph := SphereMesh.new()
	core_sph.radius = 0.42
	core_sph.height = 0.84
	core.mesh = core_sph
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.92, 0.55)
	core.material_override = core_mat
	orb.add_child(core)

	var aura := MeshInstance3D.new()
	var aura_sph := SphereMesh.new()
	aura_sph.radius = 0.78
	aura_sph.height = 1.56
	aura.mesh = aura_sph
	var aura_mat := StandardMaterial3D.new()
	aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	aura_mat.albedo_color = Color(1.0, 0.48, 0.10, 0.62)
	aura.material_override = aura_mat
	orb.add_child(aura)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.56, 0.14)
	light.light_energy = 5.0
	light.omni_range = 10.0
	orb.add_child(light)

	var ember_mat := StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ember_mat.vertex_color_use_as_albedo = true

	var ember_mesh := SphereMesh.new()
	ember_mesh.radius = 0.12
	ember_mesh.height = 0.24
	ember_mesh.radial_segments = 6
	ember_mesh.rings = 3
	ember_mesh.material = ember_mat

	var trail := CPUParticles3D.new()
	trail.mesh = ember_mesh
	trail.local_coords = false
	trail.amount = 40
	trail.lifetime = 0.55
	trail.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	trail.emission_sphere_radius = 0.35
	trail.gravity = Vector3(0.0, 1.2, 0.0)
	trail.initial_velocity_min = 0.4
	trail.initial_velocity_max = 1.6
	trail.scale_amount_min = 0.5
	trail.scale_amount_max = 1.3
	trail.color = Color(1.0, 0.58, 0.12, 0.92)
	trail.emitting = true
	orb.add_child(trail)

	var tw := orb.create_tween()
	tw.tween_method(func(t: float) -> void:
		var p := from_pos.lerp(to_pos, t)
		p.y += sin(t * PI) * 8.5
		orb.global_position = p
		aura.scale = Vector3.ONE * (1.0 + 0.16 * sin(t * 28.0))
	, 0.0, 1.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		core.visible = false
		aura.visible = false
		light.light_energy = 0.0
		trail.emitting = false
	)
	tw.tween_interval(0.6)
	tw.tween_callback(orb.queue_free)


func _flash_hud(msg: String, duration: float) -> void:
	if is_inside_tree():
		get_tree().call_group(&"hud", &"flash_message", msg, duration)
