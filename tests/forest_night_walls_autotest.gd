extends SceneTree
## Rừng đêm: chỗ nào bị chặn cũng phải thấy vật chắn, và không lọt được ra ngoài rừng.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/forest_night_walls_autotest.gd -- [1] [2] [walk]
##   1 / 2  quét lưới 0,5 m cả nửa đầu / nửa sau bằng thân Foxy, loang từ các checkpoint (coi gai, cổng, đèn, lồng như đã mở):
##          vùng L.FILL_EDGES không có hộp ForestWall nào chặn mà gần đó không có cây; không loang ra được ngoài rừng
##   walk   Foxy đi thật: qua giữa các cụm cây từng có hộp vô hình ở P3, và hai đầu bờ suối từng lách ra ngoài map
## In thêm số hộp chặn không thấy vật ở phần còn lại của map (chưa trồng bụi) để biết còn bao nhiêu

const FS := 0.5
const X0 := -8.0
const Z0 := -14.0
const W := 480
const H := 380
const SOFT := ["Bramble", "Gate", "Lamp", "Cage", "FellTree", "RootVeil", "Thorn", "Hedge"]

var fails := 0
var lvl: Node3D
var p: CharacterBody3D


func check(ok: bool, msg: String) -> void:
	print(("  OK   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for part in [1, 2]:
		if args.is_empty() or str(part) in args or (part == 1 and "walk" in args):
			await _load(part)
			if args.is_empty() or str(part) in args:
				_scan(part)
			if part == 1 and (args.is_empty() or "walk" in args):
				await _walk()
	print("DONE fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _load(part: int) -> void:
	if lvl:
		lvl.free()
	lvl = load("res://levels/forest/forest_night%s.tscn" % ("" if part == 1 else "_2")).instantiate()
	load("res://components/firefly/night_debug_start.gd").call("clean", lvl)
	root.add_child(lvl)
	current_scene = lvl
	p = lvl.get_node("Player")
	p.set("camera_focus_enabled", false)
	p.get_node("Health").set("immune", true)
	for e in get_nodes_in_group("enemy"):
		e.queue_free()
	await frames(8)


func _scan(part: int) -> void:
	print("== nửa %d" % part)
	var L: GDScript = load("res://tools/forest_night%s_layout.gd" % ("" if part == 1 else "_2"))
	var terr: Node = lvl.get_node("Terrain")
	var q := PhysicsShapeQueryParameters3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.42
	cyl.height = 1.2
	q.shape = cyl
	q.collision_mask = p.collision_mask
	q.exclude = [p.get_rid()]
	var sp := lvl.get_world_3d().direct_space_state
	# 0 chưa xét · 1 trống · 2 nước / dốc · 3 vật thấy được · 4 chỉ có hộp chặn vô hình
	var g := PackedByteArray()
	g.resize(W * H)
	var probe := func(i: int, j: int) -> int:
		var k := j * W + i
		if g[k] != 0:
			return g[k]
		var x := X0 + i * FS
		var z := Z0 + j * FS
		var y: float = terr.call("height_at", x, z)
		var v := 1
		if is_nan(y) or absf(y - 1.0) > 0.45:
			v = 2
		else:
			q.transform = Transform3D(Basis(), Vector3(x, y + 1.0, z))
			for h in sp.intersect_shape(q, 10):
				var col: Node = h.collider
				var nm := str(lvl.get_path_to(col))
				if col == terr or terr.is_ancestor_of(col) or SOFT.any(func(s: String) -> bool: return nm.contains(s)):
					continue
				if nm == "ForestWall" or nm.ends_with("EdgeWalls"):
					v = maxi(v, 4) if v != 3 else 3
				else:
					v = 3
		g[k] = v
		return v
	var seen := {}
	var queue: Array[Vector2i] = []
	for c in lvl.get_node("Gameplay").get_children():
		if String(c.name).begins_with("Checkpoint") or c.name == &"SpawnPoint":
			for dj in range(-3, 4):
				for di in range(-3, 4):
					var c2 := Vector2i(roundi((c.position.x - X0) / FS) + di, roundi((c.position.z - Z0) / FS) + dj)
					if probe.call(c2.x, c2.y) == 1 and not seen.has(c2):
						seen[c2] = true
						queue.append(c2)
	var trees: Array[Vector2] = []
	for t: Node3D in lvl.get_node("Forest").get_children():
		trees.append(Vector2(t.global_position.x, t.global_position.z))
	var hidden := {}
	var bad: Array[Vector2] = []
	var n := 0
	while n < queue.size():
		var c := queue[n]
		n += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var e: Vector2i = c + d
			if e.x < 0 or e.y < 0 or e.x >= W or e.y >= H or seen.has(e):
				continue
			var v: int = probe.call(e.x, e.y)
			if v == 1:
				seen[e] = true
				queue.append(e)
			elif v == 4:
				var at := Vector2(X0 + e.x * FS, Z0 + e.y * FS)
				if trees.any(func(t: Vector2) -> bool: return t.distance_to(at) < 1.75):
					continue
				hidden[Vector2i(floori(at.x / 2.0), floori(at.y / 2.0))] = true
				if L.FILL_EDGES.any(func(r: Array) -> bool: return at.x >= r[0] and at.y >= r[1] and at.x <= r[2] and at.y <= r[3]):
					bad.append(at)
	check(bad.is_empty(), "vùng FILL_EDGES: chỗ nào bị chặn cũng có cây / bụi %s" % [bad.slice(0, 8)])
	# ngoài rừng = ô đi được mà cách mọi khu / đường mòn của bố cục hơn 6 m
	var out: Array[Vector2] = []
	for c: Vector2i in seen:
		var at := Vector2(X0 + c.x * FS, Z0 + c.y * FS)
		if c.x % 4 == 0 and c.y % 4 == 0 and not _in_layout(L, at):
			out.append(at)
	check(out.is_empty(), "không lọt ra ngoài rừng (đi được %d m²) %s" % [seen.size() / 4, out.slice(0, 6)])
	print("       hộp chặn không thấy vật ở phần còn lại của nửa này: ~%d ô" % hidden.size())


func _in_layout(L: GDScript, at: Vector2) -> bool:
	for zn: Array in L.ZONES:
		if Vector2((at.x - zn[2]) / (zn[4] + 6.0), (at.y - zn[3]) / (zn[5] + 6.0)).length() <= 1.0:
			return true
	for ph: Array in L.PATHS:
		var pts: Array = ph[3]
		for i in pts.size() - 1:
			var a := Vector2(pts[i][0], pts[i][1])
			var b := Vector2(pts[i + 1][0], pts[i + 1][1])
			if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) <= ph[2] * 0.5 + 6.0:
				return true
	return false


## Đi bằng phím thật tới lần lượt các điểm; trả về false nếu bị chặn
func _go(pts: Array) -> bool:
	for q: Array in pts:
		var n := 0
		while Vector2(p.global_position.x - q[0], p.global_position.z - q[1]).length() > 0.5 and n < 200:
			n += 1
			var d := Vector2(q[0] - p.global_position.x, q[1] - p.global_position.z).normalized()
			for a in [["right", d.x], ["left", -d.x], ["down", d.y], ["up", -d.y]]:
				if a[1] > 0.05:
					Input.action_press(a[0], a[1])
				else:
					Input.action_release(a[0])
			await physics_frame
		for a in ["right", "left", "down", "up"]:
			Input.action_release(a)
		if n >= 200:
			return false
	return true


func _put(q: Array) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(q[0], 1.4, q[1])
	await frames(20)


func _walk() -> void:
	print("== đi thật ở P3")
	for t in [["cụm (18, 64)", [[23, 63], [15, 63]]], ["cụm (53, 50)", [[50, 52], [56, 52]]], ["cụm (9, 74)", [[12, 72.6], [5, 72.6]]], ["cụm (36, 77)", [[34.5, 80], [34.5, 74]]]]:
		await _put(t[1][0])
		check(await _go([t[1][1]]), "đi thẳng qua %s" % t[0])
	for t in [["bờ tây", [[22.9, 86.5], [23, 89.0], [22.9, 90.3], [18, 90.4], [15.5, 88.6], [12, 87]]], ["bờ đông", [[35, 88], [37.6, 90.2], [40, 90.3], [42.6, 90.3], [45, 87.5]]]]:
		await _put(t[1][0])
		check(not await _go(t[1].slice(1)), "%s suối: không lách men mép nước ra ngoài rừng được (dừng ở %s)" % [t[0], p.global_position.snapped(Vector3.ONE * 0.1)])
