@tool
class_name SubmergedMonolithBridge
extends Node3D

## Cầu phiến đá ngầm trồi lên từ lòng sông (mở khóa một chiều):
## - Gốc node đặt ở mố Bờ Đông (`y = 5.0`), hướng cầu vươn theo trục `-Z` cục bộ tới mố Bờ Tây (`z = -length`).
## - Lúc khóa: 5 phiến đá khắc rune chìm dưới mặt nước (`y = -submerged_depth`), chừa phần gờ mép đá ẩm
##   lấp ló sát mặt sông (`y ~ 4.64 m`) + 2 mố cầu neo xích đồng để người chơi bên Bờ Tây nhận diện ngay.
## - Khi đụn cát (`sand_blocker`) đã bị thổi bay bằng Quạt và công tắc (`source`) bật:
##   1) Vệt sáng rune chạy dọc đường rãnh (`ConduitPath`) từ công tắc ra mố Bờ Đông.
##   2) 5 phiến đá lần lượt trồi lên kiểu làn sóng Đông -> Tây kèm bọt nước, rung nhẹ và bụi cát khóa khớp.
##   3) Mở collider mặt cầu vĩnh viễn và lưu trạng thái qua SaveManager (không cướp camera).

const ABUTMENT_SCENE := preload("res://entities/objects/desert/monolith_bridge_abutment.tscn")
const SLAB_SCENE := preload("res://entities/objects/desert/monolith_bridge_slab.tscn")
const CONDUIT_SCENE := preload("res://entities/objects/desert/monolith_rune_conduit.tscn")

const DORMANT_RUNE_COLOR := Color(0.22, 0.38, 0.38)
const ACTIVE_RUNE_COLOR := Color(0.22, 0.95, 0.86)
const STEADY_EMISSION_ENERGY := 1.45
const PEAK_EMISSION_ENERGY := 2.65
const BASE_SLAB_LENGTH := 2.38

@export var source: NodePath
@export var sand_blocker: NodePath
@export var length: float = 13.97:
	set(v):
		length = v
		if is_inside_tree():
			_rebuild()
@export var width: float = 3.8:
	set(v):
		width = v
		if is_inside_tree():
			_rebuild()
@export var slab_count: int = 5:
	set(v):
		slab_count = maxi(1, v)
		if is_inside_tree():
			_rebuild()
@export var submerged_depth: float = 0.54
@export var conduit_wave_duration: float = 0.32
@export var slab_stagger: float = 0.17
@export var rise_duration: float = 0.72
@export var conduit_start_local: Vector3 = Vector3.ZERO:
	set(v):
		conduit_start_local = v
		if is_inside_tree():
			_rebuild()
@export var use_camera_focus: bool = false
@export var rise_message: String = "Các phiến đá ngầm dưới Sông Bắc đã trồi lên nối về Ngã Tư!"

@export_range(0.0, 1.0) var preview: float = 0.0:
	set(v):
		preview = v
		if Engine.is_editor_hint() and not _slabs.is_empty():
			_apply_preview(v)

var is_raised: bool = false
var is_open: bool = false
var is_opening: bool = false

var _src: Node = null
var _blocker: Node = null
var _latched: bool = false
var _elapsed: float = 0.0
var _announced: bool = false
var _pulse_time: float = 0.0

var _abutment_east: Node3D = null
var _abutment_west: Node3D = null
var _east_rune_mats: Array[StandardMaterial3D] = []
var _west_rune_mats: Array[StandardMaterial3D] = []
var _conduit_mats: Array[Array] = []
var _slabs: Array[Node3D] = []
var _slab_base_pos: Array[Vector3] = []
var _slab_rune_mats: Array[Array] = []
var _slab_ripples: Array[Node3D] = []
var _slab_splashed: Array[bool] = []
var _slab_landed: Array[bool] = []
var _deck_body: StaticBody3D = null
var _deck_col: CollisionShape3D = null


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		_apply_preview(preview)
		return

	_src = get_node_or_null(source) if not source.is_empty() else null
	_blocker = get_node_or_null(sand_blocker) if not sand_blocker.is_empty() else null

	var sm := _save_mgr()
	if sm != null and bool(sm.call("is_cleared", self)):
		set_raised_instant(true)
	else:
		set_raised_instant(false)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	_pulse_time += delta
	if not is_raised and not is_opening:
		_update_locked_ripples(_pulse_time)
		_check_trigger()
		return

	if is_opening:
		_step_rise_animation(delta)


func _check_trigger() -> void:
	if _latched:
		return
	if _src == null and not source.is_empty():
		_src = get_node_or_null(source)
	if _blocker == null and not sand_blocker.is_empty():
		_blocker = get_node_or_null(sand_blocker)

	if _blocker != null and _blocker.get("is_blown") != true:
		return
	if _src != null and _src.get("is_on") == true:
		_begin_unlock()


func _begin_unlock() -> void:
	_latched = true
	is_opening = true
	_elapsed = 0.0
	var sm := _save_mgr()
	if sm != null:
		sm.call("mark_cleared", self)
	if not _announced:
		_announced = true
		if rise_message != "" and is_inside_tree():
			get_tree().call_group("hud", "flash_message", rise_message, 2.6)


func _step_rise_animation(delta: float) -> void:
	_elapsed += delta
	var c_dur := maxf(conduit_wave_duration, 0.01)
	var r_dur := maxf(rise_duration, 0.01)

	# 1) Sóng ánh sáng chạy dọc rãnh dẫn từ công tắc -> mố Bờ Đông
	var tile_count := _conduit_mats.size()
	if tile_count > 0:
		var c_prog := clampf(_elapsed / c_dur, 0.0, 1.0)
		for idx in tile_count:
			var tile_start := float(idx) / float(tile_count) * 0.72
			var tile_t := clampf((c_prog - tile_start) / 0.35, 0.0, 1.0)
			var glow_energy := lerpf(0.0, STEADY_EMISSION_ENERGY + 0.55 * sin(tile_t * PI), tile_t)
			_set_rune_mats(_conduit_mats[idx], tile_t, glow_energy)

	var east_t := clampf((_elapsed - c_dur * 0.65) / maxf(c_dur * 0.35, 0.01), 0.0, 1.0)
	_set_rune_mats(_east_rune_mats, east_t, east_t * STEADY_EMISSION_ENERGY)

	# 2) Từng phiến đá trồi lên theo làn sóng Đông -> Tây
	for i in _slabs.size():
		var t_start := c_dur + float(i) * slab_stagger
		var slab := _slabs[i]
		var base_pos := _slab_base_pos[i]

		if _elapsed >= t_start and not _slab_splashed[i]:
			_slab_splashed[i] = true
			_spawn_water_splash(Vector3(base_pos.x, -0.26, base_pos.z))

		var u := clampf((_elapsed - t_start) / r_dur, 0.0, 1.0)
		var y_offset := -submerged_depth
		var rumble_x := 0.0
		var rumble_z := 0.0
		if u > 0.0:
			var main_rise := 1.0 - pow(1.0 - u, 3.0)
			var overshoot := 0.045 * sin(clampf((u - 0.55) / 0.45, 0.0, 1.0) * PI) if u > 0.55 and u < 1.0 else 0.0
			y_offset = lerpf(-submerged_depth, 0.0, main_rise) + overshoot
			if u > 0.05 and u < 0.88:
				var amp := 0.015 * (1.0 - u)
				rumble_x = sin(_elapsed * 58.0 + float(i) * 1.7) * amp
				rumble_z = cos(_elapsed * 47.0 + float(i) * 2.3) * amp

		slab.position = Vector3(base_pos.x + rumble_x, y_offset, base_pos.z + rumble_z)

		if i < _slab_ripples.size() and is_instance_valid(_slab_ripples[i]):
			var ripple := _slab_ripples[i]
			var fade := clampf(1.0 - u * 1.4, 0.0, 1.0)
			ripple.visible = fade > 0.02
			if ripple.visible:
				ripple.position.y = -0.26 - y_offset
				ripple.scale = Vector3.ONE * lerpf(1.0, 1.25, u)

		if u > 0.0:
			var flash := sin(clampf((u - 0.65) / 0.35, 0.0, 1.0) * PI) if u > 0.65 else 0.0
			var energy := lerpf(0.0, STEADY_EMISSION_ENERGY, clampf(u * 1.15, 0.0, 1.0)) + (PEAK_EMISSION_ENERGY - STEADY_EMISSION_ENERGY) * flash
			_set_rune_mats(_slab_rune_mats[i], clampf(u * 1.2, 0.0, 1.0), energy)

		if u >= 1.0 and not _slab_landed[i]:
			_slab_landed[i] = true
			_spawn_dust_ring(Vector3(base_pos.x, 0.02, base_pos.z))

	var total_dur := c_dur + float(maxi(0, _slabs.size() - 1)) * slab_stagger + r_dur
	if _elapsed >= total_dur:
		set_raised_instant(true)


## Đặt tức thì trạng thái cầu (dùng lúc load save đã mở hoặc test/preview).
func set_raised_instant(raised: bool) -> void:
	is_opening = false
	is_raised = raised
	is_open = raised
	_latched = raised

	if _deck_col != null:
		_deck_col.set_deferred("disabled", not raised)

	var rune_t := 1.0 if raised else 0.0
	var energy := STEADY_EMISSION_ENERGY if raised else 0.0

	for tile_mats in _conduit_mats:
		_set_rune_mats(tile_mats, rune_t, energy)
	_set_rune_mats(_east_rune_mats, rune_t, energy)
	_set_rune_mats(_west_rune_mats, rune_t, energy)

	for i in _slabs.size():
		var base_pos := _slab_base_pos[i]
		_slabs[i].position = Vector3(base_pos.x, 0.0 if raised else -submerged_depth, base_pos.z)
		_slab_splashed[i] = raised
		_slab_landed[i] = raised
		_set_rune_mats(_slab_rune_mats[i], rune_t, energy)
		if i < _slab_ripples.size() and is_instance_valid(_slab_ripples[i]):
			_slab_ripples[i].visible = not raised
			_slab_ripples[i].scale = Vector3.ONE
			_slab_ripples[i].position.y = -0.26 - (-submerged_depth if not raised else 0.0)


func _apply_preview(k: float) -> void:
	var clamped := clampf(k, 0.0, 1.0)
	_set_rune_mats(_east_rune_mats, clamped, clamped * STEADY_EMISSION_ENERGY)
	_set_rune_mats(_west_rune_mats, clamped, clamped * STEADY_EMISSION_ENERGY)
	for tile_mats in _conduit_mats:
		_set_rune_mats(tile_mats, clamped, clamped * STEADY_EMISSION_ENERGY)
	for i in _slabs.size():
		var local_k := clampf((clamped * 1.4) - float(i) * 0.1, 0.0, 1.0)
		var base_pos := _slab_base_pos[i]
		_slabs[i].position = Vector3(base_pos.x, lerpf(-submerged_depth, 0.0, local_k), base_pos.z)
		_set_rune_mats(_slab_rune_mats[i], local_k, local_k * STEADY_EMISSION_ENERGY)
		if i < _slab_ripples.size() and is_instance_valid(_slab_ripples[i]):
			_slab_ripples[i].visible = local_k < 0.85


func _update_locked_ripples(t: float) -> void:
	for i in _slab_ripples.size():
		var r := _slab_ripples[i]
		if not is_instance_valid(r) or not r.visible:
			continue
		var s := 0.96 + 0.05 * sin(t * 2.2 + float(i) * 1.1)
		r.scale = Vector3(s, 1.0, s)


func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.free()

	_abutment_east = null
	_abutment_west = null
	_east_rune_mats.clear()
	_west_rune_mats.clear()
	_conduit_mats.clear()
	_slabs.clear()
	_slab_base_pos.clear()
	_slab_rune_mats.clear()
	_slab_ripples.clear()
	_slab_splashed.clear()
	_slab_landed.clear()
	_deck_body = null
	_deck_col = null

	var width_scale := maxf(width / 3.8, 0.5)

	# 1. Hai mố cầu đá thấp bám 2 bờ (East ở gốc 0, West ở -length)
	_abutment_east = ABUTMENT_SCENE.instantiate() as Node3D
	_abutment_east.name = "AbutmentEast"
	_abutment_east.position = Vector3.ZERO
	_abutment_east.scale = Vector3(width_scale, 1.0, 1.0)
	add_child(_abutment_east)
	_east_rune_mats = _collect_and_override_rune_mats(_abutment_east)

	_abutment_west = ABUTMENT_SCENE.instantiate() as Node3D
	_abutment_west.name = "AbutmentWest"
	_abutment_west.position = Vector3(0.0, 0.0, -length)
	_abutment_west.rotation.y = PI
	_abutment_west.scale = Vector3(width_scale, 1.0, 1.0)
	add_child(_abutment_west)
	_west_rune_mats = _collect_and_override_rune_mats(_abutment_west)

	# 2. Đường rãnh rune nối gọn giữa rìa công tắc Bờ Đông -> mép ngoài mố Bờ Đông
	if conduit_start_local.length() > 0.5:
		var conduit_root := Node3D.new()
		conduit_root.name = "ConduitPath"
		add_child(conduit_root)

		var end_pt := Vector3(0.0, 0.0, 0.96)
		var delta_vec := end_pt - conduit_start_local
		delta_vec.y = 0.0
		if delta_vec.length() > 0.2:
			var inset := delta_vec.normalized() * minf(0.82, delta_vec.length() * 0.28)
			var start_pt := Vector3(conduit_start_local.x, 0.0, conduit_start_local.z) + inset
			var conduit_yaw := atan2(-delta_vec.x, -delta_vec.z)
			var vis_len := start_pt.distance_to(end_pt)
			var tile_count := maxi(1, mini(3, int(round(vis_len / 0.92))))
			for idx in tile_count:
				var t := (float(idx) + 0.5) / float(tile_count)
				var tile := CONDUIT_SCENE.instantiate() as Node3D
				tile.name = "ConduitTile_%d" % idx
				tile.position = start_pt.lerp(end_pt, t)
				tile.rotation.y = conduit_yaw
				conduit_root.add_child(tile)
				_conduit_mats.append(_collect_and_override_rune_mats(tile))

	# 3. 5 phiến đá ngầm khắc rune trải đều giữa 2 mố bờ
	var slabs_root := Node3D.new()
	slabs_root.name = "Slabs"
	add_child(slabs_root)

	var inner_span := maxf(length - 1.85, 2.0)
	var gap := 0.08
	var slot_len := (inner_span - gap * float(maxi(0, slab_count - 1))) / float(slab_count)
	var z_scale := clampf(slot_len / BASE_SLAB_LENGTH, 0.45, 1.6)
	var z_start := -0.925 - slot_len * 0.5

	var ripple_mat := StandardMaterial3D.new()
	ripple_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ripple_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ripple_mat.albedo_color = Color(0.88, 0.95, 1.0, 0.28)
	ripple_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for i in slab_count:
		var z_pos := z_start - float(i) * (slot_len + gap)
		var slab := SLAB_SCENE.instantiate() as Node3D
		slab.name = "Slab_%d" % i
		slab.scale = Vector3(width_scale, 1.0, z_scale)
		var base_pos := Vector3(0.0, 0.0, z_pos)
		slab.position = Vector3(base_pos.x, -submerged_depth, base_pos.z)
		slabs_root.add_child(slab)

		# 2 dải bọt sóng mảnh dọc gờ ngoài để lộ mặt nước xanh ở giữa khi khóa
		var ripple_grp := Node3D.new()
		ripple_grp.name = "WaterRipple"
		ripple_grp.position = Vector3(0.0, -0.26 + submerged_depth, 0.0)
		for sx in [-1.0, 1.0]:
			var strip := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.24, 0.02, BASE_SLAB_LENGTH * 0.92)
			strip.mesh = bm
			strip.material_override = ripple_mat
			strip.position = Vector3(sx * 1.72, 0.0, 0.0)
			ripple_grp.add_child(strip)
		slab.add_child(ripple_grp)

		_slabs.append(slab)
		_slab_base_pos.append(base_pos)
		_slab_rune_mats.append(_collect_and_override_rune_mats(slab))
		_slab_ripples.append(ripple_grp)
		_slab_splashed.append(false)
		_slab_landed.append(false)

	# 4. Collider mặt cầu an toàn trên WaterKillZone (y đỉnh = 0.0 cục bộ -> y = 5.0 thế giới)
	_deck_body = StaticBody3D.new()
	_deck_body.name = "DeckCollider"
	add_child(_deck_body)

	_deck_col = CollisionShape3D.new()
	_deck_col.name = "CollisionShape3D"
	var box := BoxShape3D.new()
	box.size = Vector3(width, 0.50, length + 0.6)
	_deck_col.shape = box
	_deck_col.position = Vector3(0.0, -0.25, -length * 0.5)
	_deck_col.disabled = true
	_deck_body.add_child(_deck_col)


func _save_mgr() -> Node:
	if not is_inside_tree() or get_tree() == null:
		return null
	return get_tree().root.get_node_or_null("SaveManager")


func _collect_and_override_rune_mats(root: Node) -> Array[StandardMaterial3D]:
	var mats: Array[StandardMaterial3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var is_rune := String(mi.name).contains("RuneGlow")
			if not is_rune and mi.mesh != null:
				for s in mi.mesh.get_surface_count():
					var sm := mi.get_active_material(s)
					if sm != null and String(sm.resource_name).to_lower().contains("rune"):
						is_rune = true
						break
			if is_rune:
				var m := StandardMaterial3D.new()
				m.albedo_color = DORMANT_RUNE_COLOR
				m.roughness = 0.35
				m.metallic = 0.15
				m.emission_enabled = false
				m.emission = ACTIVE_RUNE_COLOR
				m.emission_energy_multiplier = 0.0
				mi.material_override = m
				mats.append(m)
		for ch in cur.get_children():
			stack.append(ch)
	return mats


func _set_rune_mats(mats: Array, t: float, emission_energy: float) -> void:
	for item in mats:
		var m := item as StandardMaterial3D
		if m == null:
			continue
		m.albedo_color = DORMANT_RUNE_COLOR.lerp(ACTIVE_RUNE_COLOR, t)
		m.emission_enabled = emission_energy > 0.01
		m.emission = ACTIVE_RUNE_COLOR
		m.emission_energy_multiplier = emission_energy


func _spawn_water_splash(local_pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var host := Node3D.new()
	host.name = "WaterSplashFX"
	host.position = local_pos
	add_child(host)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(0.92, 0.97, 1.0, 0.78)
	var ring := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.9
	cyl.bottom_radius = 2.0
	cyl.height = 0.05
	cyl.radial_segments = 12
	ring.mesh = cyl
	ring.material_override = ring_mat
	host.add_child(ring)

	var rtw := host.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	rtw.tween_property(ring, "scale", Vector3(1.55, 1.0, 1.35), 0.45)
	rtw.parallel().tween_property(ring_mat, "albedo_color:a", 0.0, 0.45)

	var drop_mat := StandardMaterial3D.new()
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop_mat.albedo_color = Color(0.90, 0.97, 1.0, 0.85)
	for k in 8:
		var ang := TAU * float(k) / 8.0
		var d := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.22, 0.22, 0.22)
		d.mesh = bm
		d.material_override = drop_mat
		d.position = Vector3(cos(ang) * 1.45, 0.04, sin(ang) * 0.95)
		host.add_child(d)
		var peak := Vector3(cos(ang) * 2.15, 0.72 + float(k % 2) * 0.22, sin(ang) * 1.35)
		var end_p := Vector3(cos(ang) * 2.45, -0.08, sin(ang) * 1.55)
		var dtw := host.create_tween()
		dtw.tween_property(d, "position", peak, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		dtw.tween_property(d, "position", end_p, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		dtw.parallel().tween_property(d, "scale", Vector3.ONE * 0.15, 0.22)

	var cleanup := host.create_tween()
	cleanup.tween_interval(0.50)
	cleanup.tween_callback(host.queue_free)


func _spawn_dust_ring(local_pos: Vector3) -> void:
	if not is_inside_tree():
		return
	var host := Node3D.new()
	host.name = "DustLockFX"
	host.position = local_pos
	add_child(host)

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.88, 0.76, 0.56, 0.65)
	for k in 6:
		var ang := TAU * float(k) / 6.0
		var puff := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.28, 0.16, 0.28)
		puff.mesh = bm
		puff.material_override = mat
		puff.position = Vector3(cos(ang) * 1.4, 0.04, sin(ang) * 0.85)
		host.add_child(puff)
		var tw := host.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(puff, "position", Vector3(cos(ang) * 2.05, 0.28, sin(ang) * 1.25), 0.28)
		tw.parallel().tween_property(puff, "scale", Vector3.ONE * 0.1, 0.28)

	var cleanup := host.create_tween()
	cleanup.tween_interval(0.32)
	cleanup.tween_callback(host.queue_free)
