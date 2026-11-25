@tool
class_name AqueductMeshKit
extends RefCounted

## Shared procedural stone & water mesh builders for modular @tool aqueduct pieces.
## Ensures consistent sandstone triplanar tiling and upward (+Y) CW water winding.

const TEX_SANDSTONE := "res://assets/models/desert/aqueduct_pillar_straight/aqueduct_pillar_straight_tex_aqueduct_sandstone.png"
const TEX_MOSS := "res://assets/models/desert/aqueduct_pillar_straight/aqueduct_pillar_straight_tex_aqueduct_moss_trim.png"
const TEX_BRONZE := "res://assets/models/desert/aqueduct_rotatable_trough/aqueduct_rotatable_trough_tex_rot_bronze_gear.png"
const TEX_TARGET := "res://assets/models/desert/aqueduct_rotatable_trough/aqueduct_rotatable_trough_tex_paddle_target.png"
const FLOW_WATER_MAT_PATH := "res://assets/materials/flow_water_material.tres"
const FLOW_FALL_SCENE_PATH := "res://entities/objects/water/flow_waterfall.tscn"

const CHANNEL_FLOOR_THICK := 0.22
const CHANNEL_DEPTH_BELOW_WATER := 0.22
const CHANNEL_RIM_ABOVE_WATER := 0.26


static func make_sandstone_mat(triplanar := true, roughness := 0.88) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex := ResourceLoader.load(TEX_SANDSTONE) as Texture2D
	if tex:
		mat.albedo_texture = tex
	mat.albedo_color = Color(0.96, 0.91, 0.82)
	mat.roughness = roughness
	mat.uv1_triplanar = triplanar
	if triplanar:
		mat.uv1_scale = Vector3(0.42, 0.42, 0.42)
		mat.uv1_triplanar_sharpness = 4.0
	return mat


static func make_moss_mat(triplanar := true) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex := ResourceLoader.load(TEX_MOSS) as Texture2D
	if tex:
		mat.albedo_texture = tex
	mat.albedo_color = Color(0.92, 0.90, 0.84)
	mat.roughness = 0.85
	mat.uv1_triplanar = triplanar
	if triplanar:
		mat.uv1_scale = Vector3(0.42, 0.42, 0.42)
		mat.uv1_triplanar_sharpness = 4.0
	return mat


static func make_bronze_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex := ResourceLoader.load(TEX_BRONZE) as Texture2D
	if tex:
		mat.albedo_texture = tex
	mat.albedo_color = Color(0.95, 0.88, 0.76)
	mat.metallic = 0.48
	mat.roughness = 0.40
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.65, 0.65, 0.65)
	return mat


static func make_target_mat(emission_energy := 0.72) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex := ResourceLoader.load(TEX_TARGET) as Texture2D
	if tex:
		mat.albedo_texture = tex
	mat.albedo_color = Color(0.95, 0.96, 0.98)
	mat.roughness = 0.35
	mat.emission_enabled = true
	mat.emission = Color(0.18, 0.72, 0.86)
	mat.emission_energy_multiplier = emission_energy
	return mat


static func make_trough_water_mat(length_m: float, width_m: float, is_lake := false) -> ShaderMaterial:
	var base := ResourceLoader.load(FLOW_WATER_MAT_PATH) as ShaderMaterial
	var mat := (base.duplicate() as ShaderMaterial) if base else ShaderMaterial.new()
	mat.resource_local_to_scene = true
	mat.set_shader_parameter(&"length_m", maxf(0.25, length_m))
	mat.set_shader_parameter(&"width", maxf(0.25, width_m))
	mat.set_shader_parameter(&"is_lake", is_lake)
	mat.set_shader_parameter(&"depth_scale", 0.65)
	mat.set_shader_parameter(&"clarity", 0.0)
	mat.set_shader_parameter(&"foam_depth", 0.08)
	mat.set_shader_parameter(&"flow_speed", 0.15 if is_lake else 1.2)
	mat.set_shader_parameter(&"ripple_height", 0.012 if is_lake else 0.025)
	mat.set_shader_parameter(&"streak_amount", 0.18 if is_lake else 0.42)
	mat.set_shader_parameter(&"reverse_flow", false)
	mat.set_shader_parameter(&"flow_start", 0.0)
	mat.set_shader_parameter(&"flow_end", 0.0)
	mat.set_shader_parameter(&"flow_front_foam", 0.24)
	mat.set_shader_parameter(&"start_foam", 0.0)
	mat.set_shader_parameter(&"end_foam", 0.0)
	mat.render_priority = -1 if is_lake else 0
	return mat


static func inner_water_width(outer_w: float) -> float:
	var wt := wall_thickness(outer_w)
	return maxf(0.24, outer_w - wt * 2.0)


static func wall_thickness(outer_w: float) -> float:
	return clampf(outer_w * 0.15, 0.12, 0.24)


static func elbow_corner_radius(arm_len: float, outer_w: float) -> float:
	var side_off := inner_water_width(outer_w) * 0.5 + wall_thickness(outer_w) * 0.5
	return clampf(maxf(side_off + 0.36, arm_len * 0.48), 0.35, arm_len)


## Builds an upward-facing (+Y normal, CW top-down verified) ribbon mesh along a 3D spine.
static func build_water_strip_from_spine(pts: Array[Vector3], width_m: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if mat:
		st.set_material(mat)
	var n := pts.size()
	if n < 2:
		return st.commit()

	var arc_len := PackedFloat32Array()
	arc_len.resize(n)
	arc_len[0] = 0.0
	for i in range(1, n):
		arc_len[i] = arc_len[i - 1] + pts[i].distance_to(pts[i - 1])
	var total_len := maxf(0.001, arc_len[n - 1])
	var hw := width_m * 0.5
	if mat is ShaderMaterial:
		var smat := mat as ShaderMaterial
		smat.set_shader_parameter(&"length_m", total_len)
		smat.set_shader_parameter(&"width", maxf(0.25, width_m))

	for i in range(n):
		var p := pts[i]
		var t := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)])
		t.y = 0.0
		if t.length_squared() < 1e-6:
			t = Vector3(0.0, 0.0, 1.0)
		else:
			t = t.normalized()
		# Verified: right = t x UP with [a, c, a+1, a+1, c, c+1] produces +Y upward normal.
		var right := t.cross(Vector3.UP).normalized()
		var dist_along := arc_len[i]
		st.set_uv(Vector2(0.0, dist_along))
		st.add_vertex(p - right * hw)
		st.set_uv(Vector2(width_m, dist_along))
		st.add_vertex(p + right * hw)

	for i in range(n - 1):
		var a := i * 2
		var c := (i + 1) * 2
		st.add_index(a)
		st.add_index(c)
		st.add_index(a + 1)
		st.add_index(a + 1)
		st.add_index(c)
		st.add_index(c + 1)

	st.generate_normals()
	return st.commit()


static func build_straight_water_mesh(start_p: Vector3, end_p: Vector3, width_m: float, segs: int, mat: Material) -> ArrayMesh:
	var pts: Array[Vector3] = []
	var steps := maxi(2, segs)
	for i in range(steps + 1):
		pts.append(start_p.lerp(end_p, float(i) / float(steps)))
	return build_water_strip_from_spine(pts, width_m, mat)


## Centered C1 quarter-circle elbow from DIR_N (0, y, -arm_len) to DIR_E (arm_len, y, 0).
static func build_elbow_water_mesh(
	arm_len: float,
	y: float,
	width_m: float,
	segs: int,
	mat: Material,
	corner_r: float = -1.0
) -> ArrayMesh:
	var r := corner_r if corner_r > 0.0 else clampf(maxf(width_m * 0.5 + 0.48, arm_len * 0.48), 0.35, arm_len)
	var pts: Array[Vector3] = []
	var steps := maxi(8, segs)
	if arm_len - r > 0.04:
		pts.append(Vector3(0.0, y, -arm_len))
		pts.append(Vector3(0.0, y, -(arm_len + r) * 0.5))
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var ang := lerpf(PI, PI * 0.5, t)
		pts.append(Vector3(r + cos(ang) * r, y, -r + sin(ang) * r))
	if arm_len - r > 0.04:
		pts.append(Vector3((arm_len + r) * 0.5, y, 0.0))
		pts.append(Vector3(arm_len, y, 0.0))
	return build_water_strip_from_spine(pts, width_m, mat)


static func build_pool_water_mesh(size_xz: Vector2, y: float, mat: Material) -> ArrayMesh:
	var hz := size_xz.y * 0.5
	return build_straight_water_mesh(Vector3(0.0, y, -hz), Vector3(0.0, y, hz), size_xz.x, 8, mat)


## Builds an upward-facing (+Y CW) trapezoidal water ribbon tapering smoothly from start_w to end_w.
static func build_tapered_water_mesh(
	start_p: Vector3,
	end_p: Vector3,
	start_w: float,
	end_w: float,
	segs: int,
	mat: Material
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if mat:
		st.set_material(mat)
	var steps := maxi(2, segs)
	var span := end_p - start_p
	var flat_span := Vector3(span.x, 0.0, span.z)
	var total_len := maxf(0.001, span.length())
	var fwd := flat_span.normalized() if flat_span.length_squared() > 1e-6 else Vector3(0.0, 0.0, -1.0)
	# Match build_water_strip_from_spine: right = fwd x UP + [a, c, a+1, a+1, c, c+1] produces +Y normal.
	var right := fwd.cross(Vector3.UP).normalized()
	var max_w := maxf(0.25, maxf(start_w, end_w))
	if mat is ShaderMaterial:
		var smat := mat as ShaderMaterial
		smat.set_shader_parameter(&"length_m", total_len)
		smat.set_shader_parameter(&"width", max_w)

	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var p := start_p.lerp(end_p, t)
		var cur_hw := maxf(0.12, lerpf(start_w, end_w, t) * 0.5)
		var dist_along := total_len * t
		st.set_uv(Vector2(0.0, dist_along))
		st.add_vertex(p - right * cur_hw)
		st.set_uv(Vector2(max_w, dist_along))
		st.add_vertex(p + right * cur_hw)

	for i in range(steps):
		var a := i * 2
		var c := (i + 1) * 2
		st.add_index(a)
		st.add_index(c)
		st.add_index(a + 1)
		st.add_index(a + 1)
		st.add_index(c)
		st.add_index(c + 1)

	st.generate_normals()
	return st.commit()


static func add_box_mesh(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	rot_y := 0.0,
	col_owner: CollisionObject3D = null
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	if col_owner != null:
		add_box_collider(col_owner, size, pos, rot_y)
	return mi


static func add_box_collider(col_owner: CollisionObject3D, size: Vector3, pos: Vector3, rot_y := 0.0) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = "AutoCol_Box"
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	cs.rotation.y = rot_y
	col_owner.add_child(cs)
	return cs


static func add_cylinder_mesh(
	parent: Node3D,
	node_name: String,
	r_top: float,
	r_bot: float,
	height_m: float,
	pos: Vector3,
	mat: Material,
	radial_segs := 16
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height_m
	cm.radial_segments = radial_segs
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	parent.add_child(mi)
	return mi


## Builds a straight stone U-channel along local span between start_p and end_p (horizontal XZ).
static func add_straight_u_channel(
	parent: Node3D,
	prefix: String,
	start_p: Vector3,
	end_p: Vector3,
	y_water: float,
	outer_w: float,
	sandstone_mat: Material,
	moss_mat: Material = null,
	col_owner: CollisionObject3D = null,
	include_floor := true
) -> void:
	var span := end_p - start_p
	span.y = 0.0
	var length_m := span.length()
	if length_m < 0.05:
		return
	var mid := (start_p + end_p) * 0.5
	var dir := span / length_m
	# Align local +Z with dir: BoxMesh Z-axis rotated by atan2(dir.x, dir.z)
	var yaw := atan2(dir.x, dir.z)
	var wt := wall_thickness(outer_w)
	var iw := inner_water_width(outer_w)
	var right := dir.cross(Vector3.UP).normalized()

	var floor_y := y_water - CHANNEL_DEPTH_BELOW_WATER - CHANNEL_FLOOR_THICK * 0.5
	var wall_bot := y_water - CHANNEL_DEPTH_BELOW_WATER
	var wall_top := y_water + CHANNEL_RIM_ABOVE_WATER
	var wall_h := wall_top - wall_bot
	var wall_y := (wall_bot + wall_top) * 0.5
	var side_off := iw * 0.5 + wt * 0.5

	if include_floor:
		add_box_mesh(parent, prefix + "_Floor", Vector3(outer_w, CHANNEL_FLOOR_THICK, length_m),
			Vector3(mid.x, floor_y, mid.z), moss_mat if moss_mat else sandstone_mat, yaw, col_owner)
	add_box_mesh(parent, prefix + "_WallL", Vector3(wt, wall_h, length_m),
		Vector3(mid.x - right.x * side_off, wall_y, mid.z - right.z * side_off), sandstone_mat, yaw, col_owner)
	add_box_mesh(parent, prefix + "_WallR", Vector3(wt, wall_h, length_m),
		Vector3(mid.x + right.x * side_off, wall_y, mid.z + right.z * side_off), sandstone_mat, yaw, col_owner)


## Builds a centered curved U-channel connecting DIR_N (0, 0, -arm_len) to DIR_E (arm_len, 0, 0).
static func add_elbow_u_channel(
	parent: Node3D,
	prefix: String,
	arm_len: float,
	y_water: float,
	outer_w: float,
	sandstone_mat: Material,
	moss_mat: Material = null,
	col_owner: CollisionObject3D = null,
	segs := 8
) -> void:
	var wt := wall_thickness(outer_w)
	var iw := inner_water_width(outer_w)
	var side_off := iw * 0.5 + wt * 0.5
	var r := elbow_corner_radius(arm_len, outer_w)
	var r_outer := r + side_off
	var r_inner := maxf(0.15, r - side_off)

	if arm_len - r > 0.04:
		add_straight_u_channel(parent, prefix + "_StubN",
			Vector3(0.0, 0.0, -arm_len), Vector3(0.0, 0.0, -r),
			y_water, outer_w, sandstone_mat, moss_mat, col_owner)
		add_straight_u_channel(parent, prefix + "_StubE",
			Vector3(r, 0.0, 0.0), Vector3(arm_len, 0.0, 0.0),
			y_water, outer_w, sandstone_mat, moss_mat, col_owner)

	var floor_y := y_water - CHANNEL_DEPTH_BELOW_WATER - CHANNEL_FLOOR_THICK * 0.5
	var wall_bot := y_water - CHANNEL_DEPTH_BELOW_WATER
	var wall_top := y_water + CHANNEL_RIM_ABOVE_WATER
	var wall_h := wall_top - wall_bot
	var wall_y := (wall_bot + wall_top) * 0.5
	var c := Vector3(r, 0.0, -r)

	for i in range(segs):
		var a0 := lerpf(PI, PI * 0.5, float(i) / float(segs))
		var a1 := lerpf(PI, PI * 0.5, float(i + 1) / float(segs))
		var amid := (a0 + a1) * 0.5
		var rad := Vector3(cos(amid), 0.0, sin(amid))
		var tang := Vector3(sin(amid), 0.0, -cos(amid)).normalized()
		var yaw := atan2(tang.x, tang.z)
		var dtheta := absf(a1 - a0)

		var seg_floor_len := r * dtheta + 0.06
		var seg_outer_len := r_outer * dtheta + 0.06
		var seg_inner_len := r_inner * dtheta + 0.06

		var p_mid := c + rad * r
		var p_out := c + rad * r_outer
		var p_in := c + rad * r_inner

		add_box_mesh(parent, "%s_F%d" % [prefix, i], Vector3(outer_w, CHANNEL_FLOOR_THICK, seg_floor_len),
			Vector3(p_mid.x, floor_y, p_mid.z), moss_mat if moss_mat else sandstone_mat, yaw, col_owner)
		add_box_mesh(parent, "%s_WO%d" % [prefix, i], Vector3(wt, wall_h, seg_outer_len),
			Vector3(p_out.x, wall_y, p_out.z), sandstone_mat, yaw, col_owner)
		add_box_mesh(parent, "%s_WI%d" % [prefix, i], Vector3(wt, wall_h, seg_inner_len),
			Vector3(p_in.x, wall_y, p_in.z), sandstone_mat, yaw, col_owner)


## Instantiates a FlowWaterfall with unique per-instance QuadMesh/PoolMesh & ShaderMaterials.
static func create_embedded_waterfall(
	parent: Node3D,
	wf_name: String,
	local_pos: Vector3,
	rot_y: float,
	width_m: float,
	height_m: float,
	lip_len := 0.28,
	bend_r := 0.20,
	pool_spread := 0.55
) -> Node3D:
	var scene := ResourceLoader.load(FLOW_FALL_SCENE_PATH) as PackedScene
	if not scene:
		return null
	var wf := scene.instantiate() as Node3D
	if not wf:
		return null
	wf.name = wf_name
	wf.position = local_pos
	wf.rotation.y = rot_y
	for child_name in ["Water", "Pool"]:
		var mi := wf.get_node_or_null(child_name) as MeshInstance3D
		if mi and mi.mesh:
			var mesh_dup := mi.mesh.duplicate() as Mesh
			var orig_mat := mesh_dup.surface_get_material(0)
			if orig_mat:
				mesh_dup.surface_set_material(0, orig_mat.duplicate())
			if mesh_dup is QuadMesh:
				(mesh_dup as QuadMesh).material = mesh_dup.surface_get_material(0)
			elif mesh_dup is PlaneMesh:
				(mesh_dup as PlaneMesh).material = mesh_dup.surface_get_material(0)
			mi.mesh = mesh_dup

	var cl_h := maxf(0.50, height_m)
	wf.set(&"width", maxf(0.50, width_m))
	wf.set(&"height", cl_h)
	wf.set(&"lip_length", lip_len)
	wf.set(&"bend_radius", minf(bend_r, cl_h * 0.45))
	wf.set(&"flow_speed", 1.25)
	wf.set(&"gravity", 3.5)
	wf.set(&"pool_spread", pool_spread)
	wf.set(&"pool_fill", false)
	wf.set(&"splash_enabled", true)
	parent.add_child(wf)
	set_waterfall_active(wf, false)
	return wf


static func set_waterfall_active(wf: Node3D, active: bool) -> void:
	if not wf or not is_instance_valid(wf):
		return
	wf.visible = active
	for p_name in ["Splash", "Mist", "LipSpray"]:
		var p := wf.get_node_or_null(p_name) as CPUParticles3D
		if p:
			p.emitting = active
			p.visible = active
