class_name AqueductFlowController
extends Node3D

## Dynamic 3D port-graph BFS water flow & continuous unbroken tail-draining controller.
## Discovers AqueductSluiceGate, multi-tier AqueductRotatableTrough, AqueductStraightPillar,
## and AqueductCatchBasin children automatically and solves horizontal + waterfall drop flow.

const FILL_SPEED_MPS := 20.0
const DRAIN_SPEED_MPS := 15.0
const PORT_MATCH_XZ := 0.55
const PORT_MATCH_Y := 0.25
const POUR_HEAD_THRESHOLD := 0.95
const POUR_TAIL_THRESHOLD := 0.98

var _sluice: Node3D
var _sluice_dn_mi: MeshInstance3D
var _sluice_dn_mat: ShaderMaterial
var _sluice_head: float = 0.0

var _nodes: Array[Node3D] = []
var _states: Dictionary = {}   # seg_key -> Dictionary state
var _descs: Dictionary = {}    # seg_key -> Dictionary segment descriptor
var _bfs_parent: Dictionary = {}
var _bfs_in_arm: Dictionary = {}
var _bfs_out_arms: Dictionary = {}
var _phys_in: Dictionary = {}  # seg_key -> Array[Dictionary{from_key, from_arm, to_arm}]
var _dirty: bool = true


func _ready() -> void:
	_discover_children()
	_rebuild_graph()


func _discover_children() -> void:
	_nodes.clear()
	_states.clear()
	_sluice = get_node_or_null("AqueductSluiceGate") as Node3D
	if _sluice:
		_sluice_dn_mi = _sluice.get_node_or_null("Visual/DownstreamWater") as MeshInstance3D
		if _sluice_dn_mi and _sluice_dn_mi.material_override is ShaderMaterial:
			_sluice_dn_mat = _sluice_dn_mi.material_override as ShaderMaterial
		if _sluice.has_signal(&"opened") and not _sluice.is_connected(&"opened", _on_topology_changed):
			_sluice.connect(&"opened", _on_topology_changed)

	for child in get_children():
		if not (child is Node3D):
			continue
		if child.has_method(&"get_flow_segments"):
			var n3 := child as Node3D
			_nodes.append(n3)
			if n3.has_signal(&"rotated") and not n3.is_connected(&"rotated", _on_topology_changed):
				n3.connect(&"rotated", _on_topology_changed)
			var segs: Array = n3.call(&"get_flow_segments")
			for s in segs:
				var sd: Dictionary = s
				var sk: String = String(sd["seg_key"])
				_states[sk] = {
					"key": sk,
					"node": n3,
					"tier_index": int(sd.get("tier_index", 0)),
					"is_basin": bool(sd.get("is_basin", false)),
					"head": 0.0,
					"tail": 0.0,
					"in_arm": -1,
					"out_arms": [],
					"length_m": maxf(2.2, float(sd.get("length_m", 3.2))),
				}


func _on_topology_changed(_arg: Variant = null) -> void:
	_dirty = true


func force_refresh() -> void:
	_dirty = true
	_rebuild_graph()


func _rebuild_graph() -> void:
	_dirty = false
	_descs.clear()
	_bfs_parent.clear()
	_bfs_in_arm.clear()
	_bfs_out_arms.clear()
	_phys_in.clear()

	for n3 in _nodes:
		if not is_instance_valid(n3):
			continue
		var segs: Array = n3.call(&"get_flow_segments")
		for s in segs:
			var sd: Dictionary = s
			var sk: String = String(sd["seg_key"])
			_descs[sk] = sd
			_phys_in[sk] = []

	var keys := _descs.keys()
	for ka in keys:
		var da: Dictionary = _descs[ka]
		var ports_a: Array = da.get("ports", [])
		for pa in ports_a:
			var pda: Dictionary = pa
			var pa_pos: Vector3 = pda["pos"]
			var pa_dir: Vector3 = pda["dir"]
			var pa_h: float = float(pda["height"])
			var pa_arm: int = int(pda["arm_index"])
			var is_drop_port := bool(pda.get("is_drop", false))

			for kb in keys:
				if kb == ka:
					continue
				var db: Dictionary = _descs[kb]
				if bool(db.get("is_basin", false)):
					if not bool(da.get("is_basin", false)):
						var basin_node := db["node"] as Node
						if basin_node.call(&"accepts_drop_from", pa_pos, pa_dir, pa_h) == true:
							(_phys_in[kb] as Array).append({
								"from_key": ka,
								"from_arm": pa_arm,
								"to_arm": 0,
							})
					continue

				if is_drop_port:
					continue

				for pb in db.get("ports", []):
					var pdb: Dictionary = pb
					if bool(pdb.get("is_exit_only", false)):
						continue
					var pb_pos: Vector3 = pdb["pos"]
					var pb_dir: Vector3 = pdb["dir"]
					var pb_h: float = float(pdb["height"])
					if absf(pa_h - pb_h) > PORT_MATCH_Y:
						continue
					var xz_d := Vector2(pa_pos.x - pb_pos.x, pa_pos.z - pb_pos.z).length()
					if xz_d <= PORT_MATCH_XZ and pa_dir.dot(pb_dir) <= -0.75:
						(_phys_in[kb] as Array).append({
							"from_key": ka,
							"from_arm": pa_arm,
							"to_arm": int(pdb["arm_index"]),
						})

	if _sluice == null or not bool(_sluice.get(&"is_on")):
		return

	var sluice_pos: Vector3
	var sluice_dir: Vector3
	var sluice_h: float
	if _sluice.has_method(&"get_exit_port"):
		var ep: Dictionary = _sluice.call(&"get_exit_port")
		sluice_pos = ep["pos"]
		sluice_dir = ep["dir"]
		sluice_h = float(ep["height"])
	else:
		sluice_pos = _sluice.global_transform * Vector3(0.0, 5.72, -1.50)
		sluice_dir = (_sluice.global_transform.basis * Vector3(0.0, 0.0, -1.0)).normalized()
		sluice_h = _sluice.global_position.y + 5.72

	var queue: Array[String] = []
	for kb in keys:
		var db: Dictionary = _descs[kb]
		if bool(db.get("is_basin", false)):
			continue
		for pb in db.get("ports", []):
			var pdb: Dictionary = pb
			if bool(pdb.get("is_exit_only", false)):
				continue
			var pb_pos: Vector3 = pdb["pos"]
			var pb_dir: Vector3 = pdb["dir"]
			var pb_h: float = float(pdb["height"])
			if absf(sluice_h - pb_h) > PORT_MATCH_Y:
				continue
			var xz_d := Vector2(sluice_pos.x - pb_pos.x, sluice_pos.z - pb_pos.z).length()
			if xz_d <= PORT_MATCH_XZ and sluice_dir.dot(pb_dir) <= -0.75:
				_bfs_parent[kb] = "SLUICE"
				_bfs_in_arm[kb] = int(pdb["arm_index"])
				_bfs_out_arms[kb] = _other_arms(db, int(pdb["arm_index"]))
				queue.append(kb)
				break

	# Standard BFS across horizontal and waterfall edges
	var qi := 0
	while qi < queue.size():
		var cur_k := queue[qi]
		qi += 1
		var cur_in_arm := int(_bfs_in_arm.get(cur_k, -1))
		var cur_is_basin := bool(_descs.get(cur_k, {}).get("is_basin", false))
		for kb in keys:
			if _bfs_parent.has(kb):
				continue
			var edges: Array = _phys_in.get(kb, [])
			for e in edges:
				var ed: Dictionary = e
				if String(ed["from_key"]) == cur_k and (cur_is_basin or int(ed["from_arm"]) != cur_in_arm):
					_bfs_parent[kb] = cur_k
					_bfs_in_arm[kb] = int(ed["to_arm"])
					_bfs_out_arms[kb] = _other_arms(_descs[kb], int(ed["to_arm"]))
					queue.append(kb)
					break


func _other_arms(desc: Dictionary, in_arm: int) -> Array:
	var out: Array = []
	for p in desc.get("ports", []):
		var ai := int((p as Dictionary)["arm_index"])
		if ai != in_arm:
			out.append(ai)
	return out


## Foxy ở xa cụm máng (ngoài tầm nhìn) → mô phỏng nước chạy thưa (mỗi `FAR_STEP` bước, cộng dồn thời gian) – kết quả như
## cũ, chỉ thô hơn. Bước đầy đủ tốn ~1,2 ms trên điện thoại (12/2026), chạy suốt cả map Sa mạc.
const FarCheck := preload("res://components/perf/far_check.gd")
const FAR_MARGIN := 45.0
const FAR_STEP := 6
var _far_center := Vector3.INF
var _far_radius := 0.0
var _far_acc := 0.0
var _far_n := 0


func _is_far() -> bool:
	if _far_center == Vector3.INF:
		var sum := Vector3.ZERO
		var pts: Array[Vector3] = []
		for c in get_children():
			if c is Node3D:
				pts.append((c as Node3D).global_position)
				sum += (c as Node3D).global_position
		if pts.is_empty():
			return false
		_far_center = sum / pts.size()
		for q in pts:
			_far_radius = maxf(_far_radius, q.distance_to(_far_center))
	return FarCheck.is_far(self, _far_center, _far_radius + FAR_MARGIN)


func _physics_process(delta: float) -> void:
	if not _dirty and _is_far():
		_far_acc += delta
		_far_n += 1
		if _far_n < FAR_STEP:
			return
		delta = _far_acc
	_far_acc = 0.0
	_far_n = 0
	if _dirty:
		_rebuild_graph()

	# 1. Advance Sluice DownstreamWater when sluice is open
	var sluice_open := _sluice != null and bool(_sluice.get(&"is_on"))
	if sluice_open:
		_sluice_head = minf(1.0, _sluice_head + delta * 6.0)
	else:
		_sluice_head = 0.0
	if _sluice_dn_mi and is_instance_valid(_sluice_dn_mi):
		_sluice_dn_mi.visible = sluice_open and _sluice_head > 0.01
		if _sluice_dn_mat:
			_sluice_dn_mat.set_shader_parameter(&"reverse_flow", false)
			_sluice_dn_mat.set_shader_parameter(&"flow_start", 0.0)
			_sluice_dn_mat.set_shader_parameter(&"flow_end", _sluice_head)
	var sluice_pouring := sluice_open and _sluice_head >= POUR_HEAD_THRESHOLD

	# 2. Snapshot previous frame pour states so downstream segments never cut in 1 frame
	var prev_pouring: Dictionary = {}
	for sk in _states.keys():
		var st: Dictionary = _states[sk]
		prev_pouring[sk] = (
			float(st["head"]) >= POUR_HEAD_THRESHOLD
			and float(st["tail"]) < POUR_TAIL_THRESHOLD
		)

	# 3. Advance fill / continuous unbroken tail-drain per segment
	for sk in _states.keys():
		var st: Dictionary = _states[sk]
		var fed := false
		var cur_in_arm := int(st["in_arm"])
		var cur_out_arms: Array = st["out_arms"]

		if _bfs_parent.has(sk):
			var prev_in_arm := int(st["in_arm"])
			cur_in_arm = int(_bfs_in_arm[sk])
			if prev_in_arm >= 0 and cur_in_arm != prev_in_arm:
				st["head"] = 0.0
				st["tail"] = 0.0
			cur_out_arms = _bfs_out_arms[sk]
			st["in_arm"] = cur_in_arm
			st["out_arms"] = cur_out_arms
			var p_key := String(_bfs_parent[sk])
			if p_key == "SLUICE":
				fed = sluice_pouring
			else:
				fed = bool(prev_pouring.get(p_key, false))
		else:
			# Not directly connected to sluice: keep receiving continuously while immediate upstream drains
			if cur_in_arm >= 0 or bool(st["is_basin"]):
				for e in _phys_in.get(sk, []):
					var ed: Dictionary = e
					var fk := String(ed["from_key"])
					if not bool(prev_pouring.get(fk, false)):
						continue
					var f_st: Dictionary = _states.get(fk, {})
					if f_st.is_empty():
						continue
					var f_in := int(f_st["in_arm"])
					var f_is_basin := bool(f_st.get("is_basin", false))
					if f_is_basin or (f_in >= 0 and f_in != int(ed["from_arm"])):
						if bool(st["is_basin"]) or int(ed["to_arm"]) == cur_in_arm:
							fed = true
							break

		var len_m := float(st["length_m"])
		var h_val := float(st["head"])
		var t_val := float(st["tail"])
		if fed:
			if h_val <= t_val + 0.005:
				h_val = 0.0
				t_val = 0.0
			var fill_step := (FILL_SPEED_MPS * delta) / len_m
			h_val = minf(1.0, h_val + fill_step)
			if t_val > 0.0:
				t_val = maxf(0.0, t_val - fill_step * 2.0)
		elif h_val > t_val + 0.005:
			var drain_step := (DRAIN_SPEED_MPS * delta) / len_m
			if h_val < 1.0:
				h_val = minf(1.0, h_val + drain_step * 0.5)
			t_val = minf(h_val, t_val + drain_step)
			if t_val >= h_val - 0.005:
				h_val = 0.0
				t_val = 0.0
				st["in_arm"] = -1
				st["out_arms"] = []
				cur_in_arm = -1
				cur_out_arms = []
		else:
			h_val = 0.0
			t_val = 0.0
			st["in_arm"] = -1
			st["out_arms"] = []
			cur_in_arm = -1
			cur_out_arms = []

		st["head"] = h_val
		st["tail"] = t_val
		var n3 := st["node"] as Node3D
		if not is_instance_valid(n3):
			continue
		if bool(st["is_basin"]):
			n3.call(&"apply_basin_flow", h_val > t_val + 0.005, h_val, t_val)
		else:
			n3.call(&"apply_tier_flow", int(st["tier_index"]), cur_in_arm, h_val, t_val, cur_out_arms)


func get_segment_state(node_name: String, tier_idx := 0) -> Dictionary:
	for sk in _states.keys():
		var st: Dictionary = _states[sk]
		var n3 := st["node"] as Node3D
		if is_instance_valid(n3) and n3.name == node_name and int(st["tier_index"]) == tier_idx:
			return st.duplicate(true)
	return {}
