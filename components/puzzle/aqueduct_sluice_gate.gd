@tool
class_name AqueductSluiceGate
extends StaticBody3D

## Modular @tool Roman dam sluice gate feeding High Tier (5.72m) flush with SongBac stream.
## Features a chest-height glowing ChainLockTarget on the front dam face for Gun shots.

signal opened

@export var trough_height: float = 5.72:
	set(v):
		trough_height = maxf(1.50, v)
		if is_node_ready():
			_rebuild_visuals()

@export var trough_width: float = 1.50:
	set(v):
		trough_width = maxf(0.45, v)
		if is_node_ready():
			_rebuild_visuals()

@export var sluice_half_length: float = 1.50:
	set(v):
		sluice_half_length = maxf(0.80, v)
		if is_node_ready():
			_rebuild_visuals()

@export var target_height: float = 1.65:
	set(v):
		target_height = maxf(0.60, v)
		if is_node_ready():
			_rebuild_visuals()

@export var interact_range: float = 4.5
## Mở sẵn từ đầu (nước chảy ngay khi vào màn – người chơi chỉ việc xoay máng)
@export var start_open: bool = false

@export var intake_funnel_enabled: bool = true:
	set(v):
		intake_funnel_enabled = v
		if is_node_ready():
			_rebuild_visuals()

@export var funnel_length: float = 3.50:
	set(v):
		funnel_length = maxf(1.20, v)
		if is_node_ready():
			_rebuild_visuals()

@export var funnel_wide_width: float = 3.20:
	set(v):
		funnel_wide_width = maxf(1.60, v)
		if is_node_ready():
			_rebuild_visuals()

var is_on: bool = false
var _blade: Node3D
var _lock_target: Node3D
var _dn_water_mi: MeshInstance3D
var _dn_water_mat: ShaderMaterial
var _blade_base_y: float = 0.0
var _hint_cd: float = 0.0


func _ready() -> void:
	if not Engine.is_editor_hint():
		if not is_in_group(&"tail_hittable"):
			add_to_group(&"tail_hittable")
		if not is_in_group(&"weapon_switch"):
			add_to_group(&"weapon_switch")
	_rebuild_visuals()
	if not Engine.is_editor_hint() and (start_open or SaveManager.is_cleared(self)):
		activate.call_deferred()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _hint_cd > 0.0:
		_hint_cd = maxf(_hint_cd - delta, 0.0)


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
	_blade = null
	_lock_target = null
	_dn_water_mi = null
	_dn_water_mat = null


func _rebuild_visuals() -> void:
	_clear_previous_visuals()

	var stone_mat := AqueductMeshKit.make_sandstone_mat()
	var moss_mat := AqueductMeshKit.make_moss_mat()
	var bronze_mat := AqueductMeshKit.make_bronze_mat()
	var target_mat := AqueductMeshKit.make_target_mat(1.1)

	var vis := Node3D.new()
	vis.name = "Visual"
	add_child(vis)

	var h := trough_height
	var w := trough_width
	var hl := sluice_half_length
	var iw := AqueductMeshKit.inner_water_width(w)
	var wt := AqueductMeshKit.wall_thickness(w)

	# Massive masonry dam pier & cliff-anchor plinth
	var pier_h := maxf(1.0, h - 0.30)
	AqueductMeshKit.add_box_mesh(vis, "DamPier", Vector3(2.80, pier_h, 2.40),
		Vector3(0.0, pier_h * 0.5, 0.0), stone_mat)
	AqueductMeshKit.add_box_mesh(vis, "DamPlinth", Vector3(3.16, 0.42, 2.76),
		Vector3(0.0, 0.21, 0.0), moss_mat)

	# Straight top U-channel along local Z (-hl .. +hl)
	AqueductMeshKit.add_straight_u_channel(vis, "SluiceChan",
		Vector3(0.0, 0.0, -hl), Vector3(0.0, 0.0, hl), h, w, stone_mat, moss_mat)

	# Gateway arch posts & top winch lintel above trough
	var post_h := 1.55
	var post_y := h - AqueductMeshKit.CHANNEL_DEPTH_BELOW_WATER + post_h * 0.5
	var post_x := iw * 0.5 + wt + 0.16
	for idx in [-1, 1]:
		AqueductMeshKit.add_box_mesh(vis, "GatePost_%d" % idx, Vector3(0.38, post_h, 0.48),
			Vector3(float(idx) * post_x, post_y, 0.0), stone_mat)
	AqueductMeshKit.add_box_mesh(vis, "GateLintel", Vector3(w + 0.78, 0.44, 0.56),
		Vector3(0.0, h - AqueductMeshKit.CHANNEL_DEPTH_BELOW_WATER + post_h + 0.18, 0.0), moss_mat)

	# Movable sluice blade blocking center of channel (lifts +1.15m when shot)
	var blade := Node3D.new()
	blade.name = "SluiceBlade"
	blade.position = Vector3(0.0, h + 0.10, 0.0)
	vis.add_child(blade)
	AqueductMeshKit.add_box_mesh(blade, "BladePanel", Vector3(iw + 0.08, 0.72, 0.16),
		Vector3.ZERO, bronze_mat)
	AqueductMeshKit.add_box_mesh(blade, "BladeRib", Vector3(iw + 0.12, 0.14, 0.22),
		Vector3(0.0, 0.24, 0.0), moss_mat)
	_blade = blade
	_blade_base_y = blade.position.y

	# Chest-height glowing ChainLockTarget facing -Z (West into basin) + twin chains to blade
	var tgt_z := -(hl - 0.15)
	var lock_tgt := Node3D.new()
	lock_tgt.name = "ChainLockTarget"
	lock_tgt.position = Vector3(0.0, target_height, tgt_z)
	vis.add_child(lock_tgt)
	AqueductMeshKit.add_box_mesh(lock_tgt, "TargetPlate", Vector3(0.76, 0.76, 0.20),
		Vector3.ZERO, target_mat)
	AqueductMeshKit.add_box_mesh(lock_tgt, "TargetRim", Vector3(0.92, 0.92, 0.14),
		Vector3(0.0, 0.0, 0.04), bronze_mat)
	_lock_target = lock_tgt

	var chain_bot := target_height + 0.40
	var chain_top := h + 0.10
	var chain_len := maxf(0.40, chain_top - chain_bot)
	var chain_mid_y := (chain_bot + chain_top) * 0.5
	for c_idx in [-1, 1]:
		var cx := float(c_idx) * 0.24
		AqueductMeshKit.add_box_mesh(vis, "Chain_%d" % c_idx, Vector3(0.08, chain_len, 0.08),
			Vector3(cx, chain_mid_y, tgt_z + 0.14), bronze_mat)

	# CW +Y UpstreamWater (+hl -> +0.10, visible) and DownstreamWater (-0.10 -> -hl, hidden initially)
	var up_len := maxf(0.30, hl - 0.10)
	var up_mat := AqueductMeshKit.make_trough_water_mat(up_len, iw)
	up_mat.set_shader_parameter(&"flow_start", 0.0)
	up_mat.set_shader_parameter(&"flow_end", 1.0)
	up_mat.set_shader_parameter(&"flow_front_foam", 0.0)
	var up_mi := MeshInstance3D.new()
	up_mi.name = "UpstreamWater"
	up_mi.mesh = AqueductMeshKit.build_straight_water_mesh(
		Vector3(0.0, h, hl), Vector3(0.0, h, 0.10), iw, 8, up_mat)
	up_mi.material_override = up_mat
	up_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	up_mi.visible = true
	vis.add_child(up_mi)

	var dn_len := maxf(0.30, hl - 0.10)
	var dn_mat := AqueductMeshKit.make_trough_water_mat(dn_len, iw)
	dn_mat.set_shader_parameter(&"flow_start", 0.0)
	dn_mat.set_shader_parameter(&"flow_end", 1.0)
	var dn_mi := MeshInstance3D.new()
	dn_mi.name = "DownstreamWater"
	dn_mi.mesh = AqueductMeshKit.build_straight_water_mesh(
		Vector3(0.0, h, -0.10), Vector3(0.0, h, -hl), iw, 8, dn_mat)
	dn_mi.material_override = dn_mat
	dn_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dn_mi.visible = false
	vis.add_child(dn_mi)
	_dn_water_mi = dn_mi
	_dn_water_mat = dn_mat

	# Tapered masonry + water funnel intake (+hl -> +hl + funnel_length) joining wide SongBac_AqueductFeed
	if intake_funnel_enabled:
		var fl := funnel_length
		var z0 := hl
		var z1 := hl + fl
		var w_in_0 := iw * 0.5
		var w_out_0 := w * 0.5
		var w_in_1 := funnel_wide_width * 0.5
		var w_out_1 := w_in_1 + 0.46
		var f_top_y := h - AqueductMeshKit.CHANNEL_DEPTH_BELOW_WATER
		var f_bot_y := h - 1.85
		var wall_bot := h - 2.05
		var wall_top := h + AqueductMeshKit.CHANNEL_RIM_ABOVE_WATER + 0.14

		_add_prism_mi(vis, "FunnelFloor", z0, z1, -w_out_0, w_out_0, -w_out_1, w_out_1, f_bot_y, f_top_y, moss_mat)
		_add_prism_mi(vis, "FunnelWall_L", z0, z1, -w_out_0, -w_in_0, -w_out_1, -w_in_1, wall_bot, wall_top, stone_mat)
		_add_prism_mi(vis, "FunnelWall_R", z0, z1, w_in_0, w_out_0, w_in_1, w_out_1, wall_bot, wall_top, stone_mat)
		_add_prism_mi(vis, "FunnelCap_L", z0, z1, -w_out_0 - 0.04, -w_in_0 + 0.03, -w_out_1 - 0.04, -w_in_1 + 0.03, wall_top, wall_top + 0.10, moss_mat)
		_add_prism_mi(vis, "FunnelCap_R", z0, z1, w_in_0 - 0.03, w_out_0 + 0.04, w_in_1 - 0.03, w_out_1 + 0.04, wall_top, wall_top + 0.10, moss_mat)
		var pier_y_mid := (wall_bot + wall_top + 0.14) * 0.5
		var pier_h_end := (wall_top + 0.14) - wall_bot
		AqueductMeshKit.add_box_mesh(vis, "FunnelEndPier_L", Vector3(0.68, pier_h_end, 0.85),
			Vector3(-(w_in_1 + 0.24), pier_y_mid, z1), stone_mat)
		AqueductMeshKit.add_box_mesh(vis, "FunnelEndPier_R", Vector3(0.68, pier_h_end, 0.85),
			Vector3(w_in_1 + 0.24, pier_y_mid, z1), stone_mat)

		var fw_len := fl + 0.34
		var fw_start_w := funnel_wide_width + 0.30
		var fw_mat := AqueductMeshKit.make_trough_water_mat(fw_len, fw_start_w)
		fw_mat.set_shader_parameter(&"flow_start", 0.0)
		fw_mat.set_shader_parameter(&"flow_end", 1.0)
		fw_mat.set_shader_parameter(&"flow_front_foam", 0.0)
		fw_mat.set_shader_parameter(&"start_fade", 0.42)
		var fw_mi := MeshInstance3D.new()
		fw_mi.name = "FunnelWater"
		fw_mi.mesh = AqueductMeshKit.build_tapered_water_mesh(
			Vector3(0.0, h + 0.004, z1 + 0.30), Vector3(0.0, h + 0.002, z0 - 0.04),
			fw_start_w, iw, 12, fw_mat)
		fw_mi.material_override = fw_mat
		fw_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fw_mi.visible = true
		vis.add_child(fw_mi)

		for sgn_v in [-1.0, 1.0]:
			var sgn := float(sgn_v)
			var wx0: float = sgn * ((w_in_0 + w_out_0) * 0.5)
			var wx1: float = sgn * ((w_in_1 + w_out_1) * 0.5)
			var mid_p := Vector3((wx0 + wx1) * 0.5, (wall_bot + wall_top) * 0.5, (z0 + z1) * 0.5)
			var wall_dir := Vector3(wx1 - wx0, 0.0, z1 - z0)
			AqueductMeshKit.add_box_collider(self, Vector3(0.48, wall_top - wall_bot, wall_dir.length() + 0.2), mid_p, atan2(wall_dir.x, wall_dir.z))

	# Full-height collider covering dam pier and target so GunBullet & melee hit cleanly
	var total_h := h + 1.50
	var col := AqueductMeshKit.add_box_collider(self,
		Vector3(2.80, total_h, hl * 2.0),
		Vector3(0.0, total_h * 0.5, 0.0))
	col.name = "CollisionShape3D"


func _add_prism_mi(
	parent: Node3D,
	node_name: String,
	z0: float,
	z1: float,
	x0_min: float,
	x0_max: float,
	x1_min: float,
	x1_max: float,
	y_bot: float,
	y_top: float,
	mat: Material
) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if mat:
		st.set_material(mat)
	var b00 := Vector3(x0_min, y_bot, z0)
	var b10 := Vector3(x0_max, y_bot, z0)
	var b01 := Vector3(x1_min, y_bot, z1)
	var b11 := Vector3(x1_max, y_bot, z1)
	var t00 := Vector3(x0_min, y_top, z0)
	var t10 := Vector3(x0_max, y_top, z0)
	var t01 := Vector3(x1_min, y_top, z1)
	var t11 := Vector3(x1_max, y_top, z1)

	var quads := [
		[t00, t10, t11, t01], # +Y top
		[b00, b01, b11, b10], # -Y bottom
		[b00, t00, t01, b01], # -X left
		[b10, b11, t11, t10], # +X right
		[b00, b10, t10, t00], # -Z front
		[b01, t01, t11, b11], # +Z back
	]
	for q in quads:
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(q[0])
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(q[1])
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(q[2])
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(q[0])
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(q[2])
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(q[3])

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func get_exit_port() -> Dictionary:
	var in_tree := is_inside_tree()
	var xf := global_transform if in_tree else transform
	var base_y := global_position.y if in_tree else position.y
	return {
		"pos": xf * Vector3(0.0, trough_height, -sluice_half_length),
		"dir": (xf.basis * Vector3(0.0, 0.0, -1.0)).normalized(),
		"height": base_y + trough_height,
	}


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
	var vert_ok := from_pos.y >= global_position.y - 2.0 and from_pos.y <= global_position.y + trough_height + 1.5
	return horiz <= interact_range and vert_ok


func _flash_far_hint() -> void:
	if _hint_cd <= 0.0 and is_inside_tree() and get_tree() != null:
		_hint_cd = 1.8
		get_tree().call_group("hud", "flash_message", "Hãy lại gần cửa đập hơn để mở chốt khóa!", 1.8)


func on_shot(from: Variant = null) -> void:
	if is_on:
		return
	if not is_within_interact_range(from):
		_flash_far_hint()
		return
	activate()


func on_tail_hit(from: Variant = null, _from_echo: bool = false) -> void:
	if is_on:
		return
	if not is_within_interact_range(from):
		_flash_far_hint()
		return
	activate()


func activate() -> void:
	if is_on:
		return
	is_on = true
	if not Engine.is_editor_hint():
		SaveManager.mark_cleared(self)
	add_to_group(&"no_gun_auto_aim")
	if _lock_target == null:
		_lock_target = get_node_or_null("Visual/ChainLockTarget") as Node3D
	if _blade == null:
		_blade = get_node_or_null("Visual/SluiceBlade") as Node3D
		if _blade != null:
			_blade_base_y = _blade.position.y

	if _lock_target != null:
		var lt := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		lt.tween_property(_lock_target, "scale", Vector3.ONE * 0.02, 0.16)
		lt.tween_callback(func() -> void:
			if is_instance_valid(_lock_target):
				_lock_target.visible = false
		)

	if _blade != null:
		var bt := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bt.tween_property(_blade, "position:y", _blade_base_y + 1.15, 0.45)

	if _dn_water_mat != null:
		_dn_water_mat.set_shader_parameter(&"flow_speed", 2.0)
		_dn_water_mat.set_shader_parameter(&"ripple_height", 0.036)
		var wt := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_parallel(true)
		wt.tween_property(_dn_water_mat, "shader_parameter/flow_speed", 1.2, 0.5)
		wt.tween_property(_dn_water_mat, "shader_parameter/ripple_height", 0.025, 0.5)

	opened.emit()


func _find_player() -> Node3D:
	if not is_inside_tree() or get_tree() == null:
		return null
	var ps := get_tree().get_nodes_in_group(&"player")
	return ps[0] as Node3D if not ps.is_empty() else null
