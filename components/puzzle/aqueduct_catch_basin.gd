@tool
class_name AqueductCatchBasin
extends StaticBody3D

## Modular @tool catch reservoir & spillway basin for vertical aqueduct waterfalls.
## Modes: DROP_RECEIVER (catches high drop & exits +Z), WHEEL_POOL (feeds AqueductWaterWheel), BLOCKED_WALL.

enum BasinMode {
	DROP_RECEIVER = 0, ## Catches overhead drop & channels water out +Z spout
	WHEEL_POOL = 1,    ## Reservoir pit powering an adjacent AqueductWaterWheel
	BLOCKED_WALL = 2,  ## Closed masonry catch basin that pools & spills over front notch
}

@export var basin_mode: BasinMode = BasinMode.DROP_RECEIVER:
	set(v):
		basin_mode = v
		if is_node_ready():
			_rebuild_visuals()

@export var basin_height: float = 3.10:
	set(v):
		basin_height = maxf(0.45, v)
		if is_node_ready():
			_rebuild_visuals()

@export var pool_size: Vector2 = Vector2(3.00, 3.00):
	set(v):
		pool_size = Vector2(maxf(0.90, v.x), maxf(0.90, v.y))
		if is_node_ready():
			_rebuild_visuals()

@export var trough_width: float = 1.50:
	set(v):
		trough_width = maxf(0.36, v)
		if is_node_ready():
			_rebuild_visuals()

@export var exit_arm_length: float = 2.10:
	set(v):
		exit_arm_length = maxf(0.60, v)
		if is_node_ready():
			_rebuild_visuals()

@export var target_wheel_path: NodePath

var is_filled: bool = false
var water_level: float = 0.0

var _visual_root: Node3D
var _pool_water_mi: MeshInstance3D
var _pool_water_mat: ShaderMaterial
var _exit_water_mi: MeshInstance3D
var _exit_water_mat: ShaderMaterial
var _overflow_wf: Node3D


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
	_pool_water_mi = null
	_pool_water_mat = null
	_exit_water_mi = null
	_exit_water_mat = null
	_overflow_wf = null


func _rebuild_visuals() -> void:
	_clear_previous_visuals()
	var stone_mat := AqueductMeshKit.make_sandstone_mat()
	var moss_mat := AqueductMeshKit.make_moss_mat()

	var vis := Node3D.new()
	vis.name = "Visual"
	add_child(vis)
	_visual_root = vis

	var rim_wt := 0.22
	var base_top := maxf(0.18, basin_height - 0.16)
	var wall_top := basin_height + 0.24
	var wall_h := wall_top - base_top
	var wall_y := (base_top + wall_top) * 0.5
	var sx := pool_size.x
	var sz := pool_size.y
	var iw := AqueductMeshKit.inner_water_width(trough_width)

	# Heavy sandstone pedestal slab up to tank floor + collider
	AqueductMeshKit.add_box_mesh(vis, "PlinthBlock", Vector3(sx, base_top, sz),
		Vector3(0.0, base_top * 0.5, 0.0), stone_mat, 0.0, self)
	AqueductMeshKit.add_box_mesh(vis, "PlinthTrim", Vector3(sx + 0.16, 0.24, sz + 0.16),
		Vector3(0.0, 0.12, 0.0), moss_mat)

	# North, West, East perimeter walls
	AqueductMeshKit.add_box_mesh(vis, "WallN", Vector3(sx, wall_h, rim_wt),
		Vector3(0.0, wall_y, -(sz * 0.5 - rim_wt * 0.5)), stone_mat, 0.0, self)
	var side_len := maxf(0.2, sz - rim_wt * 2.0)
	AqueductMeshKit.add_box_mesh(vis, "WallW", Vector3(rim_wt, wall_h, side_len),
		Vector3(-(sx * 0.5 - rim_wt * 0.5), wall_y, 0.0), stone_mat, 0.0, self)
	AqueductMeshKit.add_box_mesh(vis, "WallE", Vector3(rim_wt, wall_h, side_len),
		Vector3(sx * 0.5 - rim_wt * 0.5, wall_y, 0.0), stone_mat, 0.0, self)

	# South wall & optional +Z exit spout
	var arm_end_z := maxf(sz * 0.5 + 0.25, exit_arm_length)
	if basin_mode == BasinMode.DROP_RECEIVER:
		var wing_w := maxf(0.14, (sx - iw) * 0.5)
		var wing_off_x := iw * 0.5 + wing_w * 0.5
		for idx in [-1, 1]:
			AqueductMeshKit.add_box_mesh(vis, "WallS_%d" % idx, Vector3(wing_w, wall_h, rim_wt),
				Vector3(float(idx) * wing_off_x, wall_y, sz * 0.5 - rim_wt * 0.5), stone_mat, 0.0, self)
		var spout_start := sz * 0.5 - rim_wt
		AqueductMeshKit.add_straight_u_channel(vis, "ExitSpout",
			Vector3(0.0, 0.0, spout_start), Vector3(0.0, 0.0, arm_end_z),
			basin_height, trough_width, stone_mat, moss_mat, self)

		_exit_water_mat = AqueductMeshKit.make_trough_water_mat(maxf(0.3, arm_end_z - spout_start), iw)
		var exit_mesh := AqueductMeshKit.build_straight_water_mesh(
			Vector3(0.0, basin_height, spout_start), Vector3(0.0, basin_height, arm_end_z),
			iw, 10, _exit_water_mat)
		_exit_water_mi = MeshInstance3D.new()
		_exit_water_mi.name = "ExitWater"
		_exit_water_mi.mesh = exit_mesh
		_exit_water_mi.material_override = _exit_water_mat
		_exit_water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_exit_water_mi.visible = false
		vis.add_child(_exit_water_mi)
	else:
		AqueductMeshKit.add_box_mesh(vis, "WallS", Vector3(sx, wall_h, rim_wt),
			Vector3(0.0, wall_y, sz * 0.5 - rim_wt * 0.5), stone_mat, 0.0, self)
		if basin_mode == BasinMode.BLOCKED_WALL:
			_overflow_wf = AqueductMeshKit.create_embedded_waterfall(
				vis, "BlockedOverflow",
				Vector3(0.0, basin_height, sz * 0.5),
				0.0,
				maxf(0.50, iw),
				maxf(0.50, basin_height - 0.05),
				0.22,
				0.18,
				0.55
			)

	# Interior reservoir water plane
	var pool_inner := Vector2(maxf(0.4, sx - rim_wt * 2.0), maxf(0.4, sz - rim_wt * 2.0))
	var use_lake := (basin_mode == BasinMode.WHEEL_POOL)
	_pool_water_mat = AqueductMeshKit.make_trough_water_mat(pool_inner.y, pool_inner.x, use_lake)
	var pool_mesh := AqueductMeshKit.build_pool_water_mesh(pool_inner, basin_height, _pool_water_mat)
	_pool_water_mi = MeshInstance3D.new()
	_pool_water_mi.name = "PoolWater"
	_pool_water_mi.mesh = pool_mesh
	_pool_water_mi.material_override = _pool_water_mat
	_pool_water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool_water_mi.visible = false
	vis.add_child(_pool_water_mi)


func accepts_drop_from(world_pos: Vector3, world_dir: Vector3, src_world_height: float) -> bool:
	var my_surface_y := global_position.y + basin_height
	if src_world_height <= my_surface_y + 0.22:
		return false
	# Check either the port lip or slightly ahead (+0.30 along flow) against local basin XZ bounds
	var xf_inv := global_transform.affine_inverse()
	var samples: Array[Vector3] = [world_pos, world_pos + world_dir * 0.35, world_pos + world_dir * 0.55]
	for sample in samples:
		var lp: Vector3 = xf_inv * sample
		if absf(lp.x) <= pool_size.x * 0.68 and absf(lp.z) <= pool_size.y * 0.68:
			return true
	return false


func get_flow_segments() -> Array[Dictionary]:
	var in_tree := is_inside_tree()
	var xf := global_transform if in_tree else transform
	var base_y := global_position.y if in_tree else position.y
	var ports: Array[Dictionary] = []
	if basin_mode == BasinMode.DROP_RECEIVER:
		var arm_end_z := maxf(pool_size.y * 0.5 + 0.25, exit_arm_length)
		ports.append({
			"arm_index": 0,
			"pos": xf * Vector3(0.0, basin_height, arm_end_z),
			"dir": (xf.basis * Vector3(0.0, 0.0, 1.0)).normalized(),
			"height": base_y + basin_height,
			"is_exit_only": true,
		})
	return [{
		"seg_key": "%d_B" % get_instance_id(),
		"node": self,
		"tier_index": 0,
		"is_basin": true,
		"basin_mode": basin_mode,
		"height": base_y + basin_height,
		"ports": ports,
		"length_m": maxf(pool_size.y, exit_arm_length),
	}]


func apply_basin_flow(active: bool, head_01: float, tail_01: float) -> void:
	var has_pool := active and head_01 > tail_01 + 0.005
	water_level = clampf(head_01 - tail_01, 0.0, 1.0) if has_pool else 0.0
	is_filled = has_pool and head_01 >= 0.72 and tail_01 <= 0.72

	if basin_mode == BasinMode.DROP_RECEIVER:
		# Phase 0.0..0.4 fills/drains pool, 0.4..1.0 fills/drains +Z spout continuously
		var p_head := clampf(head_01 / 0.40, 0.0, 1.0)
		var p_tail := clampf(tail_01 / 0.40, 0.0, 1.0)
		var show_pool := active and p_head > p_tail + 0.005
		_set_water_node(_pool_water_mi, _pool_water_mat, show_pool, p_tail, p_head)

		var e_head := clampf((head_01 - 0.40) / 0.60, 0.0, 1.0)
		var e_tail := clampf((tail_01 - 0.40) / 0.60, 0.0, 1.0)
		var show_exit := active and e_head > e_tail + 0.005
		_set_water_node(_exit_water_mi, _exit_water_mat, show_exit, e_tail, e_head)
	else:
		_set_water_node(_pool_water_mi, _pool_water_mat, has_pool, tail_01, head_01)
		if basin_mode == BasinMode.BLOCKED_WALL and _overflow_wf:
			AqueductMeshKit.set_waterfall_active(_overflow_wf, active and head_01 >= 0.90 and tail_01 <= 0.90)

	if basin_mode == BasinMode.WHEEL_POOL:
		var wheel := _resolve_wheel()
		if wheel and wheel.has_method("set_water_fed"):
			wheel.call("set_water_fed", is_filled)


func _set_water_node(mi: MeshInstance3D, mat: ShaderMaterial, show: bool, tail_01: float, head_01: float) -> void:
	if not mi or not is_instance_valid(mi):
		return
	mi.visible = show
	if mat:
		mat.set_shader_parameter(&"reverse_flow", false)
		mat.set_shader_parameter(&"flow_start", tail_01 if show else 0.0)
		mat.set_shader_parameter(&"flow_end", head_01 if show else 0.0)


func _resolve_wheel() -> Node:
	if not target_wheel_path.is_empty():
		var w := get_node_or_null(target_wheel_path)
		if w != null:
			return w
	var parent := get_parent()
	if parent == null:
		return null
	var best: Node3D = null
	var best_d := 4.5
	for ch in parent.get_children():
		if ch is Node3D and ch.has_method("set_water_fed"):
			var d := (ch as Node3D).global_position.distance_to(global_position)
			if d < best_d:
				best_d = d
				best = ch as Node3D
	return best
