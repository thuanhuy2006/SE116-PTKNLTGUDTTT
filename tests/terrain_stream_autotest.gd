extends SceneTree

## Dựng dần mặt đất (ForestTerrain, bản điện thoại – 12/2026):
## - Vào màn chỉ dựng mảng quanh Foxy / camera, còn lại chờ (`pending_chunks`), va chạm vẫn đủ ngay.
## - Foxy dịch chuyển xa (hồi sinh / cửa hang) → mảng quanh chỗ mới có ngay trong vài khung.
## - Mảng dựng dần giống hệt mảng dựng một lần (cùng tên, cùng dữ liệu).
## - Bộ làm mờ vật che nhận mảng dựng sau.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/terrain_stream_autotest.gd

const LEVEL := "res://levels/mountain/mountain_caves.tscn"
var _fails := 0


func check(n: String, ok: bool, extra := "") -> void:
	print("CHECK %s %s %s" % [n, "PASS" if ok else "FAIL", extra])
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _chunks(t: Node) -> Dictionary:
	var out := {}
	for c in t.get_children():
		if c is MeshInstance3D and String(c.name).begins_with("TerrainChunk_"):
			out[String(c.name)] = c
	return out


func _sig(mi: MeshInstance3D) -> String:
	var a: Array = mi.mesh.surface_get_arrays(0)
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX]:
		h.update(var_to_bytes(a[k]))
	return h.finish().hex_encode()


func _missing_near(t: ForestTerrain, pos: Vector3, r: float) -> int:
	var have := _chunks(t)
	var data := t.data
	var sp := data.spacing
	var half := ForestTerrain.CHUNK * sp * 0.5
	var lp := t.to_local(pos)
	var miss := 0
	var cx := ceili(float(data.width - 1) / ForestTerrain.CHUNK)
	var cz := ceili(float(data.depth - 1) / ForestTerrain.CHUNK)
	for b in cz:
		for a in cx:
			var c := Vector2(data.origin.x + a * ForestTerrain.CHUNK * sp + half, data.origin.y + b * ForestTerrain.CHUNK * sp + half)
			if c.distance_to(Vector2(lp.x, lp.z)) - half > r:
				continue
			# mảng toàn lỗ / dưới vực không có mesh – bỏ qua: kiểm bằng bản dựng một lần
			if not have.has("TerrainChunk_%d_%d" % [a, b]) and _full.has("TerrainChunk_%d_%d" % [a, b]):
				miss += 1
	return miss


var _full := {}


func _run() -> void:
	var sm := root.get_node_or_null("SaveManager")
	if sm:
		sm.call("set_value", "resume", "checkpoint", null)

	# ---- bản dựng một lần (máy tính)
	ForestTerrain.stream_force = 0
	change_scene_to_file(LEVEL)
	await frames(3)
	var t0 := current_scene.find_children("*", "ForestTerrain", true, false)[0] as ForestTerrain
	for k: String in _chunks(t0):
		_full[k] = _sig(_chunks(t0)[k])
	check("full_has_chunks", _full.size() > 50, str(_full.size()))

	# ---- dựng dần
	ForestTerrain.stream_force = 1
	change_scene_to_file(LEVEL)
	await frames(3)
	var lv := current_scene
	var t := lv.find_children("*", "ForestTerrain", true, false)[0] as ForestTerrain
	var p := lv.get("player") as Node3D
	var first := _chunks(t).size()
	check("streams_fewer_at_start", first < _full.size() and t.pending_chunks() > 0, "%d / %d, chờ %d" % [first, _full.size(), t.pending_chunks()])
	check("near_player_built", _missing_near(t, p.global_position, ForestTerrain.STREAM_URGENT) == 0)
	var body := t.find_children("*", "StaticBody3D", false, false)
	check("collision_full", body.size() > 0)

	# dịch chuyển Foxy tới mảng xa nhất còn chờ
	var far_pos := p.global_position
	var best := -1.0
	for c: Vector2i in t._pending:
		var sp := t.data.spacing
		var cpos := t.to_global(Vector3(t.data.origin.x + (c.x + 0.5) * ForestTerrain.CHUNK * sp, 0.0, t.data.origin.y + (c.y + 0.5) * ForestTerrain.CHUNK * sp))
		var dd := cpos.distance_to(p.global_position)
		if dd > best and _full.has("TerrainChunk_%d_%d" % [c.x, c.y]):
			best = dd
			far_pos = cpos
	far_pos.y = ForestTerrain.height_any(far_pos.x, far_pos.z) + 1.0 if not is_nan(ForestTerrain.height_any(far_pos.x, far_pos.z)) else p.global_position.y
	p.global_position = far_pos
	await frames(3)
	check("teleport_builds_near", _missing_near(t, far_pos, ForestTerrain.STREAM_URGENT) == 0, "cách %.0f m" % best)

	# mảng đã dựng giống bản dựng một lần
	var diff := 0
	var have := _chunks(t)
	for k: String in have:
		if not _full.has(k) or _sig(have[k]) != _full[k]:
			diff += 1
	check("streamed_same_as_full", diff == 0 and have.size() > first, "%d mảng, khác %d" % [have.size(), diff])

	# bộ làm mờ vật che nhận mảng dựng sau
	var occ := get_first_node_in_group("camera_occlusion_controller")
	if occ != null:
		await frames(2)
		var known := 0
		for c: Variant in occ.get("_terrain_chunks"):
			if is_instance_valid(c) and (c as Node).get_parent() == t:
				known += 1
		check("occlusion_knows_streamed", known == _chunks(t).size(), "%d / %d" % [known, _chunks(t).size()])
	ForestTerrain.stream_force = -1
	print("RESULT %s (%d fail)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(0 if _fails == 0 else 1)
