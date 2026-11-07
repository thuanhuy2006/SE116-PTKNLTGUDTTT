class_name PlatePopupTarget
extends Node3D

## Cơ chế giải đố Súng (Gun):
## Gồm 1 tấm bệ dẫm (Pressure Plate) và 1 bia ngắm nổi (Popup Target Pillar).
## Khi người chơi dẫm lên bệ: bệ lún xuống, bia ngắm trồi lên khỏi trụ đá.
## Rời khỏi bệ: bia ngắm lập tức tụt xuống để chống chém cận chiến.
## Khi đang đứng trên bệ và bắn Súng (on_shot) trúng bia ngắm:
## -> Kích hoạt vĩnh viễn (is_on = true), bia phát sáng, mở cổng liên kết!

signal activated
signal deactivated

const _KIT := preload("res://entities/objects/desert/low_poly_kit.gd")
const _SHADER := preload("res://assets/shaders/desert_foliage.gdshader")

# Bảng màu sa thạch và cổ ngữ sa mạc
const sandstone_dark := Color(0.45, 0.30, 0.13)
const sandstone_light := Color(0.85, 0.68, 0.42)
const bronze_col := Color(0.72, 0.52, 0.24)
const rune_col := Color(0.25, 0.95, 0.88)
const gold_col := Color(0.95, 0.78, 0.22)

@export var stay_active: bool = true
@export var popup_height: float = 2.4
@export var hidden_y: float = 0.0
@export var popped_y: float = 2.4
@export var plate_depth: float = 0.12

var is_on: bool = false
var _player_on_plate: bool = false
var _tween: Tween

var _rune_meshes: Array[MeshInstance3D] = []
var _target_rune_meshes: Array[MeshInstance3D] = []
var _rune_mat: ShaderMaterial
var _target_rune_mat: ShaderMaterial
var _desert_plate_vis: Node3D
var _desert_target_vis: Node3D

@onready var plate_visual: Node3D = get_node_or_null("PlateArea/Visual")
@onready var target_body: AnimatableBody3D = _find_target_body()
@onready var target_mesh: MeshInstance3D = _find_target_mesh()


func _ready() -> void:
	var plate_area := get_node_or_null("PlateArea") as Area3D
	if plate_area:
		if not plate_area.body_entered.is_connected(_on_plate_body_entered):
			plate_area.body_entered.connect(_on_plate_body_entered)
		if not plate_area.body_exited.is_connected(_on_plate_body_exited):
			plate_area.body_exited.connect(_on_plate_body_exited)
	var tb := _find_target_body()
	if tb and (hidden_y != 0.0 or popped_y != 2.4):
		tb.position.y = hidden_y
	ensure_desert_visuals()
	update_visual_state()


func _find_target_body() -> AnimatableBody3D:
	if target_body != null and is_instance_valid(target_body):
		return target_body
	var tb := get_node_or_null("TargetBody") as AnimatableBody3D
	if tb != null:
		return tb
	tb = get_node_or_null("TargetPillar/TargetBody") as AnimatableBody3D
	return tb


func _find_target_mesh() -> MeshInstance3D:
	if target_mesh != null and is_instance_valid(target_mesh):
		return target_mesh
	var tm := get_node_or_null("TargetPillar/TargetBody/Visual/TargetHead") as MeshInstance3D
	if tm != null:
		return tm
	tm = get_node_or_null("TargetBody/Visual/TargetHead") as MeshInstance3D
	return tm


## Tự động thay thế BoxMesh/CylinderMesh thô sơ bằng mô hình điêu khắc sa thạch LowPolyKit
func ensure_desert_visuals() -> void:
	# 1. Bệ dẫm sa mạc (DesertPlateVisuals)
	var plate_area := get_node_or_null("PlateArea") as Area3D
	if plate_area:
		# Ẩn mesh nguyên thủy cũ nếu có
		var old_vis := plate_area.get_node_or_null("Visual")
		if old_vis:
			for c in old_vis.get_children():
				if c is MeshInstance3D:
					c.visible = false
		if plate_area.has_node("PlateMesh"):
			var old_mesh := plate_area.get_node("PlateMesh") as MeshInstance3D
			if old_mesh:
				old_mesh.visible = false

		var desert_plate_vis := plate_area.get_node_or_null("DesertPlateVisuals") as Node3D
		if desert_plate_vis == null:
			desert_plate_vis = Node3D.new()
			desert_plate_vis.name = "DesertPlateVisuals"
			plate_area.add_child(desert_plate_vis)

			# Đế sa thạch vát cạnh bậc dưới
			_KIT.add_mesh(desert_plate_vis, _KIT.box(Vector3(2.2, 0.10, 2.2), sandstone_dark, 0.03, 701), Vector3(0.0, 0.05, 0.0))
			# Phiến đá trung tâm khắc chìm
			_KIT.add_mesh(desert_plate_vis, _KIT.box(Vector3(1.75, 0.14, 1.75), sandstone_light, 0.02, 702), Vector3(0.0, 0.10, 0.0))
			# 4 trụ góc viền đồng cổ đại
			for i in 4:
				var cx: float = 0.85 if (i % 2 == 0) else -0.85
				var cz: float = 0.85 if (i < 2) else -0.85
				_KIT.add_mesh(desert_plate_vis, _KIT.box(Vector3(0.28, 0.18, 0.28), bronze_col, 0.02, 703 + i), Vector3(cx, 0.09, cz))

			# Vòng cổ tự phát sáng ở mặt trên
			_rune_mat = _KIT.make_material(0.0)
			var rune_ring := _KIT.add_mesh(desert_plate_vis, _KIT.cyl(0.55, 0.62, 0.16, 8, rune_col, 0.0, 710), Vector3(0.0, 0.18, 0.0), Vector3.ZERO, _rune_mat)
			_rune_meshes.append(rune_ring)

			# 2 thanh chữ thập cổ tự
			var bar_x := _KIT.add_mesh(desert_plate_vis, _KIT.box(Vector3(0.9, 0.02, 0.12), rune_col, 0.0, 711), Vector3(0.0, 0.19, 0.0), Vector3.ZERO, _rune_mat)
			var bar_z := _KIT.add_mesh(desert_plate_vis, _KIT.box(Vector3(0.12, 0.02, 0.9), rune_col, 0.0, 712), Vector3(0.0, 0.19, 0.0), Vector3.ZERO, _rune_mat)
			_rune_meshes.append(bar_x)
			_rune_meshes.append(bar_z)

		_desert_plate_vis = desert_plate_vis
		if plate_visual == null:
			plate_visual = desert_plate_vis

	# 2. Trụ bia ngắm sa mạc (DesertTargetVisuals)
	target_body = _find_target_body()
	if target_body:
		# Ẩn mesh nguyên thủy cũ
		var old_tb_vis := target_body.get_node_or_null("Visual")
		if old_tb_vis:
			for c in old_tb_vis.get_children():
				if c is MeshInstance3D:
					c.visible = false
		if target_body.has_node("TargetMesh"):
			var old_tm := target_body.get_node("TargetMesh") as MeshInstance3D
			if old_tm:
				old_tm.visible = false
		if has_node("TargetPillar/PillarMesh"):
			var old_pm := get_node("TargetPillar/PillarMesh") as MeshInstance3D
			if old_pm:
				old_pm.visible = false

		var desert_target_vis := target_body.get_node_or_null("DesertTargetVisuals") as Node3D
		if desert_target_vis == null:
			desert_target_vis = Node3D.new()
			desert_target_vis.name = "DesertTargetVisuals"
			target_body.add_child(desert_target_vis)

			# Chân đế obelisk sa thạch
			_KIT.add_mesh(desert_target_vis, _KIT.box(Vector3(1.15, 0.45, 1.15), sandstone_dark, 0.03, 720), Vector3(0.0, 0.225, 0.0))
			# Thân trụ obelisk thuôn lên
			_KIT.add_mesh(desert_target_vis, _KIT.cyl(0.36, 0.48, 1.75, 8, sandstone_light, 0.03, 721), Vector3(0.0, 1.05, 0.0))
			# Đỉnh chóp kim tự tháp nhỏ
			_KIT.add_mesh(desert_target_vis, _KIT.cone(0.38, 0.42, 4, bronze_col, 0.02, 722), Vector3(0.0, 2.12, 0.0), Vector3(0.0, PI * 0.25, 0.0))

			# Phù điêu bia ngắm Mặt Trời / Mắt Thần ở cao độ y = 1.25 m
			_target_rune_mat = _KIT.make_material(0.0)
			# Đĩa viền đồng xoay dựng đứng
			_KIT.add_mesh(desert_target_vis, _KIT.cyl(0.52, 0.52, 0.26, 12, bronze_col, 0.01, 723), Vector3(0.0, 1.25, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
			# Vòng ngọc lam dựng đứng
			var eye_ring := _KIT.add_mesh(desert_target_vis, _KIT.cyl(0.34, 0.34, 0.30, 12, rune_col, 0.0, 724), Vector3(0.0, 1.25, 0.0), Vector3(PI * 0.5, 0.0, 0.0), _target_rune_mat)
			_target_rune_meshes.append(eye_ring)
			# Hồng tâm vàng rực dựng đứng
			var eye_bullseye := _KIT.add_mesh(desert_target_vis, _KIT.cyl(0.16, 0.16, 0.34, 10, gold_col, 0.0, 725), Vector3(0.0, 1.25, 0.0), Vector3(PI * 0.5, 0.0, 0.0), _target_rune_mat)
			_target_rune_meshes.append(eye_bullseye)

		_desert_target_vis = desert_target_vis


## Đổi màu phát sáng của cổ tự trên bệ đá và đường dẫn năng lượng khi người chơi đứng lên bục hoặc khi bia đã bị bắn trúng
func update_visual_state() -> void:
	_update_target_visual()

	if _rune_mat:
		if is_on:
			_rune_mat.set_shader_parameter("tint", gold_col)
			_rune_mat.set_shader_parameter("emission", gold_col)
			_rune_mat.set_shader_parameter("emission_energy", 3.0)
		elif _player_on_plate:
			_rune_mat.set_shader_parameter("tint", rune_col)
			_rune_mat.set_shader_parameter("emission", rune_col)
			_rune_mat.set_shader_parameter("emission_energy", 2.2)
		else:
			_rune_mat.set_shader_parameter("tint", rune_col.darkened(0.3))
			_rune_mat.set_shader_parameter("emission", rune_col.darkened(0.3))
			_rune_mat.set_shader_parameter("emission_energy", 0.4)

	if _target_rune_mat:
		if is_on:
			_target_rune_mat.set_shader_parameter("tint", gold_col)
			_target_rune_mat.set_shader_parameter("emission", gold_col)
			_target_rune_mat.set_shader_parameter("emission_energy", 3.5)
		elif _player_on_plate:
			_target_rune_mat.set_shader_parameter("tint", rune_col)
			_target_rune_mat.set_shader_parameter("emission", rune_col)
			_target_rune_mat.set_shader_parameter("emission_energy", 2.2)
		else:
			_target_rune_mat.set_shader_parameter("tint", rune_col.darkened(0.4))
			_target_rune_mat.set_shader_parameter("emission", rune_col.darkened(0.4))
			_target_rune_mat.set_shader_parameter("emission_energy", 0.3)


## Trả về vị trí tâm hồng tâm ngắm (độ cao y = 1.25 m so với TargetBody)
func get_target_center() -> Vector3:
	var tb := _find_target_body()
	if tb:
		return tb.global_position + Vector3(0.0, 1.25, 0.0)
	return global_position + Vector3(0.0, 1.25, 0.0)


func _on_plate_body_entered(body: Node3D) -> void:
	if not _is_player(body):
		return
	_player_on_plate = true
	update_visual_state()
	if is_on:
		return
	_animate_plate(true)
	_animate_target(true)


func _on_plate_body_exited(body: Node3D) -> void:
	if not _is_player(body):
		return
	_player_on_plate = false
	update_visual_state()
	if is_on:
		return
	_animate_plate(false)
	_animate_target(false)


func _is_player(body: Node3D) -> bool:
	return body != null and (body.is_in_group(&"player") or body.name == "Player")


func _animate_plate(pressed: bool) -> void:
	var vis := _desert_plate_vis if _desert_plate_vis != null else plate_visual
	if vis == null:
		return
	var tw := create_tween()
	var target_y := -plate_depth if pressed else 0.0
	tw.tween_property(vis, "position:y", target_y, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _animate_target(popped: bool) -> void:
	var tb := _find_target_body()
	if tb == null:
		return
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	var target_y := popped_y if popped else hidden_y
	_tween.tween_property(tb, "position:y", target_y, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT if popped else Tween.EASE_IN)


## Được gọi khi đạn súng (GunBullet) bắn trúng TargetBody
func on_shot(_bullet_or_pos = null) -> void:
	if is_on:
		return
	var tb := _find_target_body()
	# Chỉ kích hoạt khi người chơi đang đứng trên bệ dẫm hoặc bia ngắm đang trồi lên
	if not _player_on_plate and (tb == null or tb.position.y < lerpf(hidden_y, popped_y, 0.5)):
		return

	is_on = true
	update_visual_state()
	activated.emit()

	# Hiệu ứng nảy nhẹ khi trúng đạn (scale trên visual để tránh cảnh báo Jolt physics)
	if tb:
		if _tween and _tween.is_valid():
			_tween.kill()
		tb.position.y = popped_y
		var punch_node: Node3D = _desert_target_vis if _desert_target_vis != null else tb
		var punch := create_tween()
		punch.tween_property(punch_node, "scale", Vector3(1.25, 0.8, 1.25), 0.08)
		punch.tween_property(punch_node, "scale", Vector3.ONE, 0.15)


## Bị chém đuôi cận chiến -> chặn và báo hiệu cần dùng Súng
func on_tail_hit(_dir: Vector3 = Vector3.ZERO) -> void:
	if is_on:
		return
	var tree := get_tree()
	if tree:
		var hud = tree.get_first_node_in_group(&"hud")
		if hud and hud.has_method("show_subtitles"):
			hud.show_subtitles("Bia ngắm quá xa hoặc cần vũ khí tầm xa (Súng) để kích hoạt!", 2.5)


func on_target_hit(bullet_or_pos = null) -> void:
	on_shot(bullet_or_pos)


func _update_target_visual() -> void:
	target_mesh = _find_target_mesh()
	if target_mesh == null:
		return
	var mat := target_mesh.get_surface_override_material(0)
	if mat is StandardMaterial3D:
		var dup: StandardMaterial3D = mat.duplicate()
		if is_on:
			dup.albedo_color = Color(0.2, 0.9, 1.0, 1.0)
			dup.emission_enabled = true
			dup.emission = Color(0.3, 0.95, 1.0, 1.0)
			dup.emission_energy_multiplier = 2.5
		else:
			dup.albedo_color = Color(0.85, 0.35, 0.15, 1.0)
			dup.emission_enabled = false
		target_mesh.set_surface_override_material(0, dup)
