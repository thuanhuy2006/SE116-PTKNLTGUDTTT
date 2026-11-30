@tool
class_name AqueductRotatableTrough
extends StaticBody3D

## Modular multi-tier (1..3 tiers) rotatable/fixed aqueduct trough node.
## Live-updates inside the Godot Editor Inspector and emits `rotated(new_face)`.

signal rotated(new_face: int)

@export_range(1, 3, 1) var tier_count: int = 1:
	set(v):
		tier_count = clampi(v, 1, 3)
		_ensure_tiers()
		if is_node_ready():
			_rebuild_visuals()

@export var tiers: Array[AqueductTierSpec] = []:
	set(v):
		tiers = v
		_ensure_tiers()
		if is_node_ready():
			_rebuild_visuals()

@export var is_fixed: bool = false:
	set(v):
		is_fixed = v
		_sync_groups()
		if is_node_ready():
			_rebuild_visuals()

@export_range(0, 3, 1) var current_face: int = 0:
	set(v):
		current_face = posmod(v, 4)
		if not _animating_step:
			if _rot_tween != null and is_running_tween(_rot_tween):
				_rot_tween.kill()
			_visual_yaw = -float(current_face) * PI * 0.5
			if _pivot and is_instance_valid(_pivot):
				_pivot.rotation.y = _visual_yaw

@export_range(0, 3, 1) var target_face: int = 0
@export var reverse_water_flow: bool = false
@export var jam_blocker_path: NodePath
@export var jam_hint: String = "Trụ xoay đang bị kẹt! Hãy phá vật cản quanh chân trụ trước."

@export var column_radius: float = 0.72:
	set(v):
		column_radius = maxf(0.28, v)
		if is_node_ready():
			_rebuild_visuals()

@export var gear_height: float = 1.35:
	set(v):
		gear_height = maxf(0.45, v)
		if is_node_ready():
			_rebuild_visuals()

@export var surge_duration: float = 0.55
@export var interact_range: float = 4.2

var _visual_root: Node3D
var _pivot: Node3D
var _tier_nodes: Array[Node3D] = []
var _tier_waters: Array[Array] = [] # Array[Array[Dictionary{mi: MeshInstance3D, mat: ShaderMaterial}]]
var _rot_tween: Tween
var _shake_tween: Tween
var _animating_step: bool = false
var _visual_yaw: float = 0.0
var _hint_cd: float = 0.0
var _tail_hit_cd: float = 0.0
var _unjam_cd: float = 0.0
var _was_jammed: bool = false


func _ready() -> void:
	_ensure_tiers()
	_sync_groups()
	if not Engine.is_editor_hint():
		var saved_face: Variant = SaveManager.get_node_state(self, null)
		if saved_face != null:
			_animating_step = true
			current_face = posmod(int(saved_face), 4)
			_animating_step = false
	_visual_yaw = -float(current_face) * PI * 0.5
	_rebuild_visuals()
	_was_jammed = is_jammed()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _hint_cd > 0.0:
		_hint_cd = maxf(0.0, _hint_cd - delta)
	if _tail_hit_cd > 0.0:
		_tail_hit_cd = maxf(0.0, _tail_hit_cd - delta)
	if _unjam_cd > 0.0:
		_unjam_cd = maxf(0.0, _unjam_cd - delta)
	var now_jammed := is_jammed()
	if _was_jammed and not now_jammed:
		_unjam_cd = maxf(_unjam_cd, 0.35)
	_was_jammed = now_jammed


func rebuild() -> void:
	_ensure_tiers()
	_rebuild_visuals()


func _sync_groups() -> void:
	if Engine.is_editor_hint():
		return
	if not is_in_group(&"tail_hittable"):
		add_to_group(&"tail_hittable")
	if not is_in_group(&"weapon_switch"):
		add_to_group(&"weapon_switch")
	if is_fixed:
		if not is_in_group(&"no_gun_auto_aim"):
			add_to_group(&"no_gun_auto_aim")
		if not is_in_group(&"bullet_pass_through"):
			add_to_group(&"bullet_pass_through")
	else:
		if is_in_group(&"no_gun_auto_aim"):
			remove_from_group(&"no_gun_auto_aim")
		if is_in_group(&"bullet_pass_through"):
			remove_from_group(&"bullet_pass_through")


func _ensure_tiers() -> void:
	var count := clampi(tier_count, 1, 3)
	if tiers.size() != count:
		tiers.resize(count)
	var default_heights := [5.72, 5.72, 7.20] if count == 1 else [3.10, 5.72, 7.20]
	for i in range(count):
		var spec := tiers[i]
		if spec == null:
			spec = AqueductTierSpec.new()
			spec.height = default_heights[i]
			tiers[i] = spec
		if not spec.changed.is_connected(_on_spec_changed):
			spec.changed.connect(_on_spec_changed)


func _on_spec_changed() -> void:
	if is_node_ready():
		_rebuild_visuals()


func _clear_previous_visuals() -> void:
	var old_vis := get_node_or_null("Visual")
	if old_vis:
		remove_child(old_vis)
		old_vis.queue_free()
	for child in get_children():
		if child is CollisionShape3D:
			remove_child(child)
			child.queue_free()
	_visual_root = null
	_pivot = null
	_tier_nodes.clear()
	_tier_waters.clear()


func _rebuild_visuals() -> void:
	_ensure_tiers()
	_clear_previous_visuals()

	var stone_mat := AqueductMeshKit.make_sandstone_mat()
	var moss_mat := AqueductMeshKit.make_moss_mat()
	var bronze_mat := AqueductMeshKit.make_bronze_mat()
	var target_mat := AqueductMeshKit.make_target_mat()

	var vis := Node3D.new()
	vis.name = "Visual"
	add_child(vis)
	_visual_root = vis

	var floor_offset := AqueductMeshKit.CHANNEL_DEPTH_BELOW_WATER + AqueductMeshKit.CHANNEL_FLOOR_THICK
	var min_h := INF
	var max_h := 0.0
	for spec in tiers:
		if spec:
			min_h = minf(min_h, spec.height)
			max_h = maxf(max_h, spec.height)
	if is_inf(min_h):
		min_h = 5.72
		max_h = 5.72

	var lower_shaft_top := maxf(1.2, min_h - floor_offset)
	var pier_w := clampf((tiers[0].trough_width if tiers.size() > 0 and tiers[0] != null else 1.50) * 0.78, 0.68, 1.18)

	# Plinth base + central vertical column stopping cleanly below lowest tier floor.
	if is_fixed:
		AqueductMeshKit.add_box_mesh(vis, "PlinthBase", Vector3(pier_w + 0.24, 0.32, pier_w + 0.24),
			Vector3(0.0, 0.16, 0.0), moss_mat)
		AqueductMeshKit.add_box_mesh(vis, "ColumnShaft", Vector3(pier_w, lower_shaft_top, pier_w),
			Vector3(0.0, lower_shaft_top * 0.5, 0.0), stone_mat)
	else:
		AqueductMeshKit.add_cylinder_mesh(vis, "PlinthBase", column_radius + 0.14, column_radius + 0.22,
			0.32, Vector3(0.0, 0.16, 0.0), moss_mat, 16)
		AqueductMeshKit.add_cylinder_mesh(vis, "ColumnShaft", column_radius, column_radius + 0.04,
			lower_shaft_top, Vector3(0.0, lower_shaft_top * 0.5, 0.0), stone_mat, 16)

	var col_w := pier_w if is_fixed else column_radius * 2.0
	var col_h := lower_shaft_top if is_fixed else maxf(lower_shaft_top, gear_height + 0.6)
	var col_main := AqueductMeshKit.add_box_collider(self,
		Vector3(col_w, col_h, col_w),
		Vector3(0.0, col_h * 0.5, 0.0))
	col_main.name = "AutoCol_Shaft"

	var pivot := Node3D.new()
	pivot.name = "Pivot"
	pivot.rotation.y = _visual_yaw
	vis.add_child(pivot)
	_pivot = pivot

	if not is_fixed:
		_build_rotatable_gear_and_paddles(pivot, bronze_mat, target_mat)

	for ti in range(tiers.size()):
		var spec := tiers[ti]
		if absf(spec.height - min_h) < 0.01:
			var c_y := maxf(0.32, spec.height - floor_offset - 0.13)
			if is_fixed:
				AqueductMeshKit.add_box_mesh(vis, "Corbel_%d" % ti,
					Vector3(pier_w + 0.28, 0.26, pier_w + 0.28), Vector3(0.0, c_y, 0.0), moss_mat)
			else:
				var cap_r := maxf(column_radius + 0.14, spec.trough_width * 0.66)
				AqueductMeshKit.add_cylinder_mesh(vis, "Corbel_%d" % ti, cap_r, column_radius + 0.04,
					0.26, Vector3(0.0, c_y, 0.0), moss_mat, 16)
		elif ti > 0 and tiers[ti - 1] != null:
			var prev_floor_bot := tiers[ti - 1].height - floor_offset
			var cur_floor_bot := spec.height - floor_offset
			var span_h := cur_floor_bot - prev_floor_bot
			if span_h > 0.25:
				var mid_y := (prev_floor_bot + cur_floor_bot) * 0.5
				var p_idx := 0
				for sx in [-1.0, 1.0]:
					for sz in [-1.0, 1.0]:
						AqueductMeshKit.add_box_mesh(pivot, "TierPilaster_%d_%d" % [ti, p_idx],
							Vector3(0.24, span_h, 0.24),
							Vector3(sx * 1.05, mid_y, sz * 1.05), stone_mat)
						p_idx += 1
				var ring_y := cur_floor_bot - 0.11
				AqueductMeshKit.add_box_mesh(pivot, "TierFrameN_%d" % ti,
					Vector3(2.34, 0.22, 0.24), Vector3(0.0, ring_y, -1.05), moss_mat)
				AqueductMeshKit.add_box_mesh(pivot, "TierFrameS_%d" % ti,
					Vector3(2.34, 0.22, 0.24), Vector3(0.0, ring_y, 1.05), moss_mat)
				AqueductMeshKit.add_box_mesh(pivot, "TierFrameW_%d" % ti,
					Vector3(0.24, 0.22, 2.34), Vector3(-1.05, ring_y, 0.0), moss_mat)
				AqueductMeshKit.add_box_mesh(pivot, "TierFrameE_%d" % ti,
					Vector3(0.24, 0.22, 2.34), Vector3(1.05, ring_y, 0.0), moss_mat)

		var t_node := Node3D.new()
		t_node.name = "Tier_%d" % ti
		t_node.rotation.y = -float(spec.base_rot_steps) * PI * 0.5
		pivot.add_child(t_node)
		_tier_nodes.append(t_node)

		var waters := _build_tier_geometry(t_node, spec, stone_mat, moss_mat)
		_tier_waters.append(waters)


func _build_rotatable_gear_and_paddles(pivot: Node3D, bronze_mat: Material, target_mat: Material) -> void:
	var gear_y := gear_height
	var collar_r := column_radius + 0.22
	AqueductMeshKit.add_cylinder_mesh(pivot, "BronzeGear", collar_r, collar_r, 0.42,
		Vector3(0.0, gear_y, 0.0), bronze_mat, 16)
	for i in range(8):
		var a := float(i) * PI * 0.25
		var pos := Vector3(cos(a) * (collar_r + 0.08), gear_y, sin(a) * (collar_r + 0.08))
		AqueductMeshKit.add_box_mesh(pivot, "Tooth_%d" % i, Vector3(0.16, 0.30, 0.16), pos, bronze_mat, -a)
	for i in range(4):
		var a := float(i) * PI * 0.5
		var d := Vector3(cos(a), 0.0, sin(a))
		AqueductMeshKit.add_box_mesh(pivot, "TargetPaddle_%d" % i, Vector3(0.42, 0.38, 0.16),
			d * (collar_r + 0.22) + Vector3(0.0, gear_y, 0.0), target_mat, -a + PI * 0.5)

	var cs := CollisionShape3D.new()
	cs.name = "AutoCol_Gear"
	var cyl := CylinderShape3D.new()
	cyl.radius = collar_r + 0.32
	cyl.height = 0.90
	cs.shape = cyl
	cs.position = Vector3(0.0, gear_y, 0.0)
	add_child(cs)


func _build_tier_geometry(tier_node: Node3D, spec: AqueductTierSpec, stone_mat: Material, moss_mat: Material) -> Array:
	var h := spec.height
	var arm := spec.arm_length
	var w := spec.trough_width
	var iw := AqueductMeshKit.inner_water_width(w)
	var wt := AqueductMeshKit.wall_thickness(w)
	var out_waters: Array = []

	match spec.shape:
		AqueductTierSpec.Shape.STRAIGHT:
			AqueductMeshKit.add_straight_u_channel(tier_node, "Chan",
				Vector3(0.0, 0.0, -arm), Vector3(0.0, 0.0, arm), h, w, stone_mat, moss_mat)
			var mat := AqueductMeshKit.make_trough_water_mat(arm * 2.0, iw)
			var mesh := AqueductMeshKit.build_straight_water_mesh(
				Vector3(0.0, h, -arm), Vector3(0.0, h, arm), iw, 12, mat)
			out_waters.append(_make_water_instance(tier_node, "Water", mesh, mat))

		AqueductTierSpec.Shape.ELBOW_L:
			var cr := AqueductMeshKit.elbow_corner_radius(arm, w)
			AqueductMeshKit.add_elbow_u_channel(tier_node, "Chan", arm, h, w, stone_mat, moss_mat)
			var arc_len := 2.0 * (arm - cr) + PI * 0.5 * cr
			var mat := AqueductMeshKit.make_trough_water_mat(arc_len, iw)
			var mesh := AqueductMeshKit.build_elbow_water_mesh(arm, h, iw, 16, mat, cr)
			out_waters.append(_make_water_instance(tier_node, "Water", mesh, mat))

		AqueductTierSpec.Shape.TEE_T:
			_build_tee_stone_channel(tier_node, arm, h, w, iw, wt, stone_mat, moss_mat)
			var m_w := AqueductMeshKit.make_trough_water_mat(arm, iw)
			var w_mesh := AqueductMeshKit.build_straight_water_mesh(
				Vector3(-arm, h, 0.0), Vector3(0.0, h, 0.0), iw, 8, m_w)
			out_waters.append(_make_water_instance(tier_node, "Water_0", w_mesh, m_w))

			var m_e := AqueductMeshKit.make_trough_water_mat(arm, iw)
			var e_mesh := AqueductMeshKit.build_straight_water_mesh(
				Vector3(arm, h, 0.0), Vector3(0.0, h, 0.0), iw, 8, m_e)
			out_waters.append(_make_water_instance(tier_node, "Water_1", e_mesh, m_e))

			var stem_start_z := iw * 0.5
			var m_s := AqueductMeshKit.make_trough_water_mat(maxf(0.25, arm - stem_start_z), iw)
			var s_mesh := AqueductMeshKit.build_straight_water_mesh(
				Vector3(0.0, h, arm), Vector3(0.0, h, stem_start_z), iw, 8, m_s)
			out_waters.append(_make_water_instance(tier_node, "Water_2", s_mesh, m_s))

	return out_waters


func _build_tee_stone_channel(
	parent: Node3D,
	arm: float,
	h: float,
	w: float,
	iw: float,
	wt: float,
	stone_mat: Material,
	moss_mat: Material
) -> void:
	var floor_y := h - AqueductMeshKit.CHANNEL_DEPTH_BELOW_WATER - AqueductMeshKit.CHANNEL_FLOOR_THICK * 0.5
	var wall_bot := h - AqueductMeshKit.CHANNEL_DEPTH_BELOW_WATER
	var wall_top := h + AqueductMeshKit.CHANNEL_RIM_ABOVE_WATER
	var wall_h := wall_top - wall_bot
	var wall_y := (wall_bot + wall_top) * 0.5
	var side_off := iw * 0.5 + wt * 0.5

	# Full W..E crossbar floor & unbroken N wall
	AqueductMeshKit.add_box_mesh(parent, "Tee_CrossFloor",
		Vector3(arm * 2.0, AqueductMeshKit.CHANNEL_FLOOR_THICK, w), Vector3(0.0, floor_y, 0.0), moss_mat)
	AqueductMeshKit.add_box_mesh(parent, "Tee_WallN",
		Vector3(arm * 2.0, wall_h, wt), Vector3(0.0, wall_y, -side_off), stone_mat)

	# Split S crossbar wall around stem mouth
	var side_span := maxf(0.15, arm - iw * 0.5)
	var side_center_x := iw * 0.5 + side_span * 0.5
	AqueductMeshKit.add_box_mesh(parent, "Tee_WallSW",
		Vector3(side_span, wall_h, wt), Vector3(-side_center_x, wall_y, side_off), stone_mat)
	AqueductMeshKit.add_box_mesh(parent, "Tee_WallSE",
		Vector3(side_span, wall_h, wt), Vector3(side_center_x, wall_y, side_off), stone_mat)

	# South stem floor + outer stem walls
	var stem_len := maxf(0.15, arm - iw * 0.5)
	var stem_center_z := iw * 0.5 + stem_len * 0.5
	AqueductMeshKit.add_box_mesh(parent, "Tee_StemFloor",
		Vector3(w, AqueductMeshKit.CHANNEL_FLOOR_THICK, stem_len), Vector3(0.0, floor_y, stem_center_z), moss_mat)
	AqueductMeshKit.add_box_mesh(parent, "Tee_StemWallW",
		Vector3(wt, wall_h, stem_len), Vector3(-side_off, wall_y, stem_center_z), stone_mat)
	AqueductMeshKit.add_box_mesh(parent, "Tee_StemWallE",
		Vector3(wt, wall_h, stem_len), Vector3(side_off, wall_y, stem_center_z), stone_mat)


func _make_water_instance(parent: Node3D, node_name: String, mesh: Mesh, mat: ShaderMaterial) -> Dictionary:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	parent.add_child(mi)
	return {"mi": mi, "mat": mat}


func is_jammed() -> bool:
	if jam_blocker_path.is_empty():
		return false
	var blocker := get_node_or_null(jam_blocker_path)
	if blocker == null or not is_instance_valid(blocker):
		return false
	if blocker.get("is_destroyed") == true or blocker.get("is_blown") == true or blocker.get("is_on") == true:
		return false
	return blocker.visible


func is_aligned() -> bool:
	return is_fixed or current_face == target_face


func is_within_interact_range(from: Variant) -> bool:
	if from == null:
		return true
	var from_pos := Vector3.ZERO
	if from is Vector3:
		from_pos = from as Vector3
	elif from is Node3D and is_instance_valid(from):
		from_pos = (from as Node3D).global_position
	if from_pos == Vector3.ZERO:
		return true
	var horiz := Vector2(global_position.x - from_pos.x, global_position.z - from_pos.z).length()
	var dy := absf(global_position.y - from_pos.y)
	return horiz <= interact_range and dy <= 3.5


func _check_unjam_grace() -> bool:
	var now_jammed := is_jammed()
	if _was_jammed and not now_jammed:
		_was_jammed = false
		_unjam_cd = maxf(_unjam_cd, 0.35)
		return true
	return _unjam_cd > 0.0


func on_shot(from: Variant = null) -> void:
	if not is_within_interact_range(from):
		_flash_hint("Hãy lại gần trụ xoay hơn để xoay máng nước!")
		return
	if _check_unjam_grace():
		return
	rotate_step()


func on_tail_hit(from: Variant = null, _from_echo: bool = false) -> void:
	if not is_within_interact_range(from):
		_flash_hint("Hãy lại gần trụ xoay hơn để xoay máng nước!")
		return
	if _check_unjam_grace():
		_tail_hit_cd = maxf(_tail_hit_cd, 0.28)
		return
	if _tail_hit_cd > 0.0:
		return
	_tail_hit_cd = 0.28
	if is_fixed:
		_flash_hint("Trụ dẫn cố định này không thể xoay!")
		return
	if is_jammed():
		_play_jam_shake()
		_flash_hint(jam_hint)
		return
	rotate_step()


func rotate_step() -> void:
	if is_fixed:
		_flash_hint("Trụ dẫn cố định này không thể xoay!")
		return
	if is_jammed():
		_play_jam_shake()
		_flash_hint(jam_hint)
		return
	_animating_step = true
	current_face = posmod(current_face + 1, 4)
	_animating_step = false
	if not Engine.is_editor_hint():
		SaveManager.set_node_state(self, current_face)
	_animate_pivot_step()
	rotated.emit(current_face)


func _animate_pivot_step() -> void:
	if _pivot == null or not is_instance_valid(_pivot):
		return
	if _rot_tween != null and is_running_tween(_rot_tween):
		_rot_tween.kill()
	if _shake_tween != null and is_running_tween(_shake_tween):
		_shake_tween.kill()
	# Step continuously clockwise from committed _visual_yaw so rapid shots never drift.
	var next_yaw := _visual_yaw - PI * 0.5
	_visual_yaw = next_yaw
	if is_inside_tree():
		_rot_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_rot_tween.tween_property(_pivot, "rotation:y", next_yaw, 0.22)
	else:
		_pivot.rotation.y = next_yaw


func is_running_tween(tw: Tween) -> bool:
	return tw != null and is_instance_valid(tw) and tw.is_running()


func _play_jam_shake() -> void:
	if _pivot == null or not is_instance_valid(_pivot) or not is_inside_tree():
		return
	if _shake_tween != null and is_running_tween(_shake_tween):
		_shake_tween.kill()
	var base_y := _visual_yaw
	var tw := create_tween()
	tw.tween_property(_pivot, "rotation:y", base_y - 0.09, 0.05)
	tw.tween_property(_pivot, "rotation:y", base_y + 0.08, 0.06)
	tw.tween_property(_pivot, "rotation:y", base_y, 0.06)
	_shake_tween = tw


func _flash_hint(msg: String) -> void:
	if _hint_cd > 0.0 or not is_inside_tree() or get_tree() == null:
		return
	_hint_cd = 2.0
	get_tree().call_group("hud", "flash_message", msg, 2.2)


func _find_player() -> Node3D:
	if not is_inside_tree() or get_tree() == null:
		return null
	var ps := get_tree().get_nodes_in_group(&"player")
	return ps[0] as Node3D if not ps.is_empty() else null


## Returns port-graph segment descriptors in world space for AqueductFlowController.
func get_flow_segments() -> Array[Dictionary]:
	_ensure_tiers()
	var segs: Array[Dictionary] = []
	var in_tree := is_inside_tree()
	var xf := global_transform if in_tree else transform
	var base_y := global_position.y if in_tree else position.y
	for ti in range(tiers.size()):
		var spec := tiers[ti]
		if spec == null:
			continue
		var total_rot := posmod(spec.base_rot_steps + current_face, 4)
		var dirs := spec.get_arm_dirs(current_face)
		var ports: Array[Dictionary] = []
		for ai in range(dirs.size()):
			var local_d := dirs[ai]
			var local_pos := local_d * spec.arm_length + Vector3(0.0, spec.height, 0.0)
			var world_pos := xf * local_pos
			var world_dir := (xf.basis * local_d).normalized()
			ports.append({
				"arm_index": ai,
				"pos": world_pos,
				"dir": world_dir,
				"height": base_y + spec.height,
			})
		var seg_len := spec.arm_length * 2.0
		if spec.shape == AqueductTierSpec.Shape.ELBOW_L:
			var cr := AqueductMeshKit.elbow_corner_radius(spec.arm_length, spec.trough_width)
			seg_len = 2.0 * (spec.arm_length - cr) + PI * 0.5 * cr
		segs.append({
			"seg_key": "%d_T%d" % [get_instance_id(), ti],
			"node": self,
			"tier_index": ti,
			"height": base_y + spec.height,
			"shape": spec.shape,
			"rot_steps": total_rot,
			"ports": ports,
			"length_m": seg_len,
		})
	return segs


## Animates tier water meshes given entry port index, normalized head/tail progress, and open output arms.
func apply_tier_flow(
	tier_index: int,
	in_arm_idx: int,
	head_01: float,
	tail_01: float,
	active_out_arms: Array = []
) -> void:
	if tier_index < 0 or tier_index >= _tier_waters.size():
		return
	var waters := _tier_waters[tier_index]
	var spec := tiers[tier_index] if tier_index < tiers.size() else null
	if spec == null:
		return

	var has_water := head_01 > tail_01 + 0.005 and in_arm_idx >= 0
	if spec.shape == AqueductTierSpec.Shape.TEE_T:
		for ai in range(mini(3, waters.size())):
			var entry: Dictionary = waters[ai]
			var mi := entry["mi"] as MeshInstance3D
			var mat := entry["mat"] as ShaderMaterial
			if not has_water:
				_set_water_span(mi, mat, false, 0.0, 0.0)
				continue
			if ai == in_arm_idx:
				# Incoming arm: Tip (UV.y=0) -> Hub (UV.y=1) occupies progress [0.0 .. 0.5]
				var ih := clampf(head_01 * 2.0, 0.0, 1.0)
				var it := clampf(tail_01 * 2.0, 0.0, 1.0)
				_set_water_span(mi, mat, false, it, ih)
			elif active_out_arms.is_empty() or active_out_arms.has(ai):
				# Outgoing arm: Hub (UV.y=1) -> Tip (UV.y=0) occupies progress [0.5 .. 1.0]
				var oh := clampf((head_01 - 0.5) * 2.0, 0.0, 1.0)
				var ot := clampf((tail_01 - 0.5) * 2.0, 0.0, 1.0)
				_set_water_span(mi, mat, true, ot, oh)
			else:
				_set_water_span(mi, mat, false, 0.0, 0.0)
	else:
		if waters.is_empty():
			return
		var entry: Dictionary = waters[0]
		var mi := entry["mi"] as MeshInstance3D
		var mat := entry["mat"] as ShaderMaterial
		if not has_water:
			_set_water_span(mi, mat, false, 0.0, 0.0)
			return
		var rev := (in_arm_idx == 1)
		_set_water_span(mi, mat, rev, clampf(tail_01, 0.0, 1.0), clampf(head_01, 0.0, 1.0))


func _set_water_span(mi: MeshInstance3D, mat: ShaderMaterial, rev: bool, tail_01: float, head_01: float) -> void:
	if not mi or not is_instance_valid(mi):
		return
	var active := head_01 > tail_01 + 0.005
	mi.visible = active
	if mat:
		mat.set_shader_parameter(&"reverse_flow", rev)
		mat.set_shader_parameter(&"flow_start", tail_01 if active else 0.0)
		mat.set_shader_parameter(&"flow_end", head_01 if active else 0.0)


func set_water_state(filled: bool, progress: float = 1.0) -> void:
	apply_tier_flow(0, 0 if filled else -1, progress if filled else 0.0, 0.0)
