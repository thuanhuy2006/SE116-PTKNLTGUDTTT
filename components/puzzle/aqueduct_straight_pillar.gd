@tool
class_name AqueductStraightPillar
extends StaticBody3D

## Modular @tool straight aqueduct pillar with optional open arch, dual-tier channel,
## waterfall drop lip, or blocked dead-end masonry spillway.

enum EndMode {
	OPEN = 0,             ## Both -Z and +Z ends open to flush channel neighbors
	DROP_WATERFALL = 1,   ## +Z end pours down via embedded FlowWaterfall to drop_to_height
	BLOCKED_DEAD_END = 2, ## +Z end is sealed by masonry and spills out a side/end notch when filled
}

@export var trough_height: float = 5.72:
	set(v):
		trough_height = maxf(0.50, v)
		if is_node_ready():
			_rebuild_visuals()

@export var trough_length: float = 4.20:
	set(v):
		trough_length = maxf(0.80, v)
		if is_node_ready():
			_rebuild_visuals()

@export var trough_width: float = 1.50:
	set(v):
		trough_width = maxf(0.36, v)
		if is_node_ready():
			_rebuild_visuals()

@export var end_mode: EndMode = EndMode.OPEN:
	set(v):
		end_mode = v
		if is_node_ready():
			_rebuild_visuals()

@export var drop_to_height: float = 3.10:
	set(v):
		drop_to_height = maxf(0.05, v)
		if is_node_ready():
			_rebuild_visuals()

@export var open_arch_underneath: bool = false:
	set(v):
		open_arch_underneath = v
		if is_node_ready():
			_rebuild_visuals()

@export var lower_tier_enabled: bool = false:
	set(v):
		lower_tier_enabled = v
		if is_node_ready():
			_rebuild_visuals()

@export var lower_tier_height: float = 3.10:
	set(v):
		lower_tier_height = maxf(0.45, v)
		if is_node_ready():
			_rebuild_visuals()

@export_range(-1, 1, 1) var blocked_spill_side: int = 0:
	set(v):
		blocked_spill_side = clampi(v, -1, 1)
		if is_node_ready():
			_rebuild_visuals()

@export var hide_upper_piers: bool = false:
	set(v):
		hide_upper_piers = v
		if is_node_ready():
			_rebuild_visuals()

var _visual_root: Node3D
var _water_upper_mi: MeshInstance3D
var _water_upper_mat: ShaderMaterial
var _water_lower_mi: MeshInstance3D
var _water_lower_mat: ShaderMaterial
var _drop_wf: Node3D
var _spill_wf: Node3D


func _ready() -> void:
	if not Engine.is_editor_hint() and not is_in_group(&"bullet_pass_through"):
		add_to_group(&"bullet_pass_through")
	_rebuild_visuals()


func rebuild() -> void:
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
	_water_upper_mi = null
	_water_upper_mat = null
	_water_lower_mi = null
	_water_lower_mat = null
	_drop_wf = null
	_spill_wf = null


func _rebuild_visuals() -> void:
	_clear_previous_visuals()
	var stone_mat := AqueductMeshKit.make_sandstone_mat()
	var moss_mat := AqueductMeshKit.make_moss_mat()

	var vis := Node3D.new()
	vis.name = "Visual"
	add_child(vis)
	_visual_root = vis

	var hl := trough_length * 0.5
	var iw := AqueductMeshKit.inner_water_width(trough_width)
	var wt := AqueductMeshKit.wall_thickness(trough_width)
	var chan_floor_bot := trough_height - AqueductMeshKit.CHANNEL_DEPTH_BELOW_WATER - AqueductMeshKit.CHANNEL_FLOOR_THICK

	if not hide_upper_piers:
		_build_piers(vis, hl, chan_floor_bot, stone_mat, moss_mat)

	# Upper stone U-channel + collider
	AqueductMeshKit.add_straight_u_channel(vis, "UpperChan",
		Vector3(0.0, 0.0, -hl), Vector3(0.0, 0.0, hl),
		trough_height, trough_width, stone_mat, moss_mat, self)

	# Upper water ribbon (UV.y=0 at -hl, UV.y=length at +hl)
	_water_upper_mat = AqueductMeshKit.make_trough_water_mat(trough_length, iw)
	var u_mesh := AqueductMeshKit.build_straight_water_mesh(
		Vector3(0.0, trough_height, -hl), Vector3(0.0, trough_height, hl), iw, 12, _water_upper_mat)
	_water_upper_mi = MeshInstance3D.new()
	_water_upper_mi.name = "WaterUpper"
	_water_upper_mi.mesh = u_mesh
	_water_upper_mi.material_override = _water_upper_mat
	_water_upper_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water_upper_mi.visible = false
	vis.add_child(_water_upper_mi)

	if lower_tier_enabled:
		AqueductMeshKit.add_straight_u_channel(vis, "LowerChan",
			Vector3(0.0, 0.0, -hl), Vector3(0.0, 0.0, hl),
			lower_tier_height, trough_width, stone_mat, moss_mat, self)
		_water_lower_mat = AqueductMeshKit.make_trough_water_mat(trough_length, iw)
		var l_mesh := AqueductMeshKit.build_straight_water_mesh(
			Vector3(0.0, lower_tier_height, -hl), Vector3(0.0, lower_tier_height, hl), iw, 12, _water_lower_mat)
		_water_lower_mi = MeshInstance3D.new()
		_water_lower_mi.name = "WaterLower"
		_water_lower_mi.mesh = l_mesh
		_water_lower_mi.material_override = _water_lower_mat
		_water_lower_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_water_lower_mi.visible = false
		vis.add_child(_water_lower_mi)

	# End-mode caps & embedded FlowWaterfalls
	if end_mode == EndMode.DROP_WATERFALL:
		var drop_h := maxf(0.50, trough_height - drop_to_height)
		_drop_wf = AqueductMeshKit.create_embedded_waterfall(
			vis, "DropWaterfall",
			Vector3(0.0, trough_height, hl - 0.04),
			0.0,
			maxf(0.50, iw),
			drop_h,
			0.34,
			0.26,
			0.85
		)
	elif end_mode == EndMode.BLOCKED_DEAD_END:
		var wall_bot := trough_height - AqueductMeshKit.CHANNEL_DEPTH_BELOW_WATER
		var wall_top := trough_height + AqueductMeshKit.CHANNEL_RIM_ABOVE_WATER + 0.06
		var cap_h := wall_top - wall_bot
		var cap_pos := Vector3(0.0, (wall_bot + wall_top) * 0.5, hl - 0.12)
		AqueductMeshKit.add_box_mesh(vis, "DeadEndCap", Vector3(trough_width + 0.08, cap_h, 0.28),
			cap_pos, moss_mat, 0.0, self)

		var spill_h := maxf(0.50, trough_height - drop_to_height)
		var wf_pos := Vector3(0.0, trough_height - 0.02, hl + 0.02)
		var wf_yaw := 0.0
		if blocked_spill_side != 0:
			var side_x := float(blocked_spill_side) * (iw * 0.5 + wt * 0.85)
			wf_pos = Vector3(side_x, trough_height - 0.02, hl - 0.55)
			wf_yaw = PI * 0.5 if blocked_spill_side > 0 else -PI * 0.5
		_spill_wf = AqueductMeshKit.create_embedded_waterfall(
			vis, "BlockedSpill",
			wf_pos,
			wf_yaw,
			maxf(0.50, iw),
			spill_h,
			0.34,
			0.26,
			0.85
		)


func _build_piers(vis: Node3D, hl: float, chan_bot: float, stone_mat: Material, moss_mat: Material) -> void:
	if chan_bot < 0.25:
		return
	var pw := clampf(trough_width * 0.78, 0.68, 1.18)
	var base_h := chan_bot
	if lower_tier_enabled:
		base_h = maxf(0.35, lower_tier_height - AqueductMeshKit.CHANNEL_DEPTH_BELOW_WATER - AqueductMeshKit.CHANNEL_FLOOR_THICK)

	var pier_len := 0.86
	var pier_off_z := maxf(0.5, hl - pier_len * 0.5 - 0.04)
	if open_arch_underneath and trough_length >= 2.2:
		for idx in [-1, 1]:
			var pz := float(idx) * pier_off_z
			AqueductMeshKit.add_box_mesh(vis, "Pier_%d" % idx, Vector3(pw, base_h, pier_len),
				Vector3(0.0, base_h * 0.5, pz), stone_mat, 0.0, self)
			AqueductMeshKit.add_box_mesh(vis, "Plinth_%d" % idx, Vector3(pw + 0.22, 0.30, pier_len + 0.22),
				Vector3(0.0, 0.15, pz), moss_mat)
		if base_h > 1.8:
			var brace_y := base_h - 0.26
			for idx in [-1, 1]:
				AqueductMeshKit.add_box_mesh(vis, "ArchShoulder_%d" % idx, Vector3(pw * 0.92, 0.48, 0.68),
					Vector3(0.0, brace_y, float(idx) * (pier_off_z - 0.42)), stone_mat)
	else:
		var col_len := minf(1.15, trough_length * 0.48)
		AqueductMeshKit.add_box_mesh(vis, "CenterPier", Vector3(pw, base_h, col_len),
			Vector3(0.0, base_h * 0.5, 0.0), stone_mat, 0.0, self)
		AqueductMeshKit.add_box_mesh(vis, "CenterPlinth", Vector3(pw + 0.24, 0.32, col_len + 0.24),
			Vector3(0.0, 0.16, 0.0), moss_mat)

	# Upper Pont-du-Gard deck pilasters flanking LowerChan cleanly to support UpperChan
	if lower_tier_enabled and chan_bot > base_h + 0.45:
		var upper_span_h := chan_bot - base_h
		var flank_x := trough_width * 0.5 + 0.16
		var beam_w := trough_width + 0.64
		var z_list := [-pier_off_z, pier_off_z] if (open_arch_underneath and trough_length >= 2.2) else [0.0]
		for zi in range(z_list.size()):
			var pz := float(z_list[zi])
			for sx_idx in [-1, 1]:
				AqueductMeshKit.add_box_mesh(vis, "UpperPilaster_%d_%d" % [zi, sx_idx],
					Vector3(0.32, upper_span_h, pier_len),
					Vector3(float(sx_idx) * flank_x, base_h + upper_span_h * 0.5, pz), stone_mat, 0.0, self)
			AqueductMeshKit.add_box_mesh(vis, "UpperLintel_%d" % zi,
				Vector3(beam_w, 0.28, pier_len),
				Vector3(0.0, chan_bot - 0.14, pz), moss_mat)


func get_flow_segments() -> Array[Dictionary]:
	var segs: Array[Dictionary] = []
	var in_tree := is_inside_tree()
	var xf := global_transform if in_tree else transform
	var base_y := global_position.y if in_tree else position.y
	var hl := trough_length * 0.5
	var dir_n := (xf.basis * Vector3(0.0, 0.0, -1.0)).normalized()
	var dir_s := (xf.basis * Vector3(0.0, 0.0, 1.0)).normalized()

	var upper_ports: Array[Dictionary] = [
		{
			"arm_index": 0,
			"pos": xf * Vector3(0.0, trough_height, -hl),
			"dir": dir_n,
			"height": base_y + trough_height,
			"is_exit_only": false,
		},
	]
	if end_mode != EndMode.BLOCKED_DEAD_END:
		var exit_port := {
			"arm_index": 1,
			"pos": xf * Vector3(0.0, trough_height, hl),
			"dir": dir_s,
			"height": base_y + trough_height,
		}
		if end_mode == EndMode.DROP_WATERFALL:
			exit_port["is_drop"] = true
			exit_port["drop_to_world_y"] = base_y + drop_to_height
			exit_port["drop_landing_pos"] = xf * Vector3(0.0, drop_to_height, hl + 0.22)
		upper_ports.append(exit_port)

	segs.append({
		"seg_key": "%d_U" % get_instance_id(),
		"node": self,
		"tier_index": 0,
		"height": base_y + trough_height,
		"end_mode": end_mode,
		"ports": upper_ports,
		"length_m": trough_length,
	})

	if lower_tier_enabled:
		segs.append({
			"seg_key": "%d_L" % get_instance_id(),
			"node": self,
			"tier_index": 1,
			"height": base_y + lower_tier_height,
			"end_mode": EndMode.OPEN,
			"ports": [
				{
					"arm_index": 0,
					"pos": xf * Vector3(0.0, lower_tier_height, -hl),
					"dir": dir_n,
					"height": base_y + lower_tier_height,
				},
				{
					"arm_index": 1,
					"pos": xf * Vector3(0.0, lower_tier_height, hl),
					"dir": dir_s,
					"height": base_y + lower_tier_height,
				},
			],
			"length_m": trough_length,
		})

	return segs


func apply_tier_flow(
	tier_index: int,
	in_arm_idx: int,
	head_01: float,
	tail_01: float,
	_active_out_arms: Array = []
) -> void:
	var mi := _water_upper_mi if tier_index == 0 else _water_lower_mi
	var mat := _water_upper_mat if tier_index == 0 else _water_lower_mat
	var active := head_01 > tail_01 + 0.005 and in_arm_idx >= 0
	if mi and is_instance_valid(mi):
		mi.visible = active
		if mat:
			var rev := (in_arm_idx == 1)
			mat.set_shader_parameter(&"reverse_flow", rev)
			mat.set_shader_parameter(&"flow_start", clampf(tail_01, 0.0, 1.0) if active else 0.0)
			mat.set_shader_parameter(&"flow_end", clampf(head_01, 0.0, 1.0) if active else 0.0)

	if tier_index == 0:
		var pouring_end := active and head_01 >= 0.94 and tail_01 <= 0.94
		if end_mode == EndMode.DROP_WATERFALL and _drop_wf:
			AqueductMeshKit.set_waterfall_active(_drop_wf, pouring_end)
		elif end_mode == EndMode.BLOCKED_DEAD_END and _spill_wf:
			AqueductMeshKit.set_waterfall_active(_spill_wf, pouring_end)
