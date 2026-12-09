extends SceneTree

## Tự chọn cỡ cho mọi cây ForestTree trong màn sao cho cây KHÔNG che thân Foxy (cao 1 m) ở bất kỳ chỗ nào
## người chơi đứng được (camera chéo 45° nhìn từ phía nam). Cây không che gì thì giữ cỡ lớn (NORMAL / TALL ngẫu nhiên).
## Chỉ sửa dòng `size = …` của các cây trong file .tscn, không đụng phần khác.
## Chạy từ thư mục project (cần renderer vì đọc lưới tán lá):
##   godot --script res://tools/fit_tree_sizes.gd -- res://levels/forest/forest_region.tscn
## Chạy lại sau khi đổi model cây / thêm cây / sửa địa hình.

const VOX := 0.5          # cạnh voxel (đơn vị model)
const BODY_H := 1.0       # độ cao thân Foxy cần thấy được
const STEP := 0.2         # bước dò theo tia (m)

var _grid := {}           # Vector3i -> true (ô voxel có lá / thân, hệ tọa độ model)
var _bush_top := {}       # Vector2i (ô 0,1 m) -> độ cao mặt trên của mesh bụi
var _ts: Script


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var path: String = args[0] if args.size() > 0 else "res://levels/forest/forest_region.tscn"
	_ts = load("res://entities/objects/trees/forest_tree.gd")
	_build_voxels()
	_build_bush()
	var lvl: Node3D = load(path).instantiate()
	get_root().add_child(lvl)
	for i in 10:
		await physics_frame
	# Bệ rễ hẻm gió chìm lúc mới vào màn – nâng hết lên để tính cả chỗ đứng trên bệ
	for n in _all(lvl):
		if n.get_script() and str(n.get_script().resource_path).ends_with("root_step.gd"):
			n.set("linger", 1.0e9)
			n.set("_off_time", 0.0)
	for i in 60:
		await physics_frame
	var trees: Array[Node3D] = []
	var rids: Array[RID] = []
	for n in _all(lvl):
		if n.get_script() == _ts:
			trees.append(n)
			rids.append((n as CollisionObject3D).get_rid())
	var player := lvl.get_node_or_null("Player") as CollisionObject3D
	if player:
		rids.append(player.get_rid())
	var tree_cells := {}
	for t in trees:
		tree_cells[Vector2i(floori(t.global_position.x / 2.0), floori(t.global_position.z / 2.0))] = true
	var pts := _scan_points(lvl, rids, tree_cells)
	print("Cây: %d, điểm đứng: %d" % [trees.size(), pts.values().reduce(func(a, b): return a + b.size(), 0)])
	var result := {}   # đường dẫn node -> cỡ
	var sizes: Dictionary = _ts.get_script_constant_map()["Size"]
	var bush_warn: Array[String] = []
	for t in trees:
		var pos := t.global_position
		var big: int = sizes.TALL if _ts._rand(pos, 5.137) > 0.64 else sizes.NORMAL
		var chosen: int = sizes.BUSH
		for sz in range(big, sizes.BUSH, -1):
			if not _blocks(t, pos, sz, pts):
				chosen = sz
				break
		result[str(lvl.get_path_to(t))] = chosen
		if chosen == sizes.BUSH and _bush_blocks(pos, pts):
			bush_warn.append(str(t.name))
	if not bush_warn.is_empty():
		print("Cảnh báo: %d bụi vẫn che thân Foxy (nên bỏ bớt cây / dời chỗ đứng): %s" % [bush_warn.size(), bush_warn])
	_patch(path, result)
	quit()


func _all(n: Node) -> Array[Node]:
	var out: Array[Node] = [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out


## Voxel hóa tán lá (kể cả phần lá phóng ra theo hướng camera) và thân cây trong hệ tọa độ model
func _build_voxels() -> void:
	var model: Node3D = load("res://assets/models/jungle/tree/tree.tscn").instantiate()
	var leaves := model.get_node("Icosphere") as MeshInstance3D
	var mesh: Mesh = _ts.LITE_CANOPY if _ts.USE_LITE_CANOPY else leaves.mesh
	var mat := leaves.get_surface_override_material(0) as ShaderMaterial
	var ls: float = float(mat.get_shader_parameter("leaves_scale")) if mat else 1.0
	# Shader đẩy mỗi đỉnh lá ~0,87 × leaves_scale × scale theo hướng camera; leaves_scale đã chia cho scale
	var grow: float = 0.87 * ls * float(_ts.leaf_scale_factor())
	var r := int(ceil(grow / VOX))
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for v in verts:
		var c := Vector3i((v / VOX).floor())
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				for dz in range(-r, r + 1):
					if Vector3(dx, dy, dz).length() * VOX <= grow + VOX:
						_grid[c + Vector3i(dx, dy, dz)] = true
	var trunk := (model.get_node("Cylinder") as MeshInstance3D).mesh.get_aabb()
	var tr := trunk.size.x / 2.0
	for y in range(int(trunk.position.y / VOX), int(trunk.end.y / VOX) + 1):
		for x in range(int(-tr / VOX) - 1, int(tr / VOX) + 2):
			for z in range(int(-tr / VOX) - 1, int(tr / VOX) + 2):
				if Vector2(x, z).length() * VOX <= tr + VOX * 0.5:
					_grid[Vector3i(x, y, z)] = true
	model.free()


## Mặt trên của mesh bụi (cỡ BUSH) theo từng cột 0,1 m – bụi coi như đặc từ mặt đất lên
func _build_bush() -> void:
	var t = load("res://entities/objects/trees/forest_tree.tscn").instantiate()
	var mesh: Mesh = (t.get_node("Bush") as MeshInstance3D).mesh
	t.free()
	var verts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	# rải điểm trên các tam giác để không hở giữa các đỉnh
	var n := idx.size() / 3 if idx.size() > 0 else verts.size() / 3
	for i in n:
		var a := verts[idx[i * 3]] if idx.size() > 0 else verts[i * 3]
		var b := verts[idx[i * 3 + 1]] if idx.size() > 0 else verts[i * 3 + 1]
		var c := verts[idx[i * 3 + 2]] if idx.size() > 0 else verts[i * 3 + 2]
		for u in 6:
			for w in 6 - u:
				var p := a + (b - a) * (u / 5.0) + (c - a) * (w / 5.0)
				var k := Vector2i(floori(p.x / 0.1), floori(p.z / 0.1))
				_bush_top[k] = maxf(_bush_top.get(k, 0.0), p.y)


func _bush_blocks(pos: Vector3, pts: Dictionary) -> bool:
	var c := Vector2i(floori(pos.x / 2.0), floori(pos.z / 2.0))
	var rot := Basis(Vector3.UP, -_ts._rand(pos, 73.1561) * TAU)
	for wz in range(c.y - 3, c.y + 1):
		for wx in range(c.x - 1, c.x + 2):
			var cell := Vector2i(wx, wz)
			if not pts.has(cell):
				continue
			for p: Vector3 in pts[cell]:
				var d := maxf(0.0, pos.z - 1.2 - p.z)
				while d <= pos.z + 1.2 - p.z:
					var lp := rot * (Vector3(p.x, p.y + d, p.z + d) - pos)
					var k := Vector2i(floori(lp.x / 0.1), floori(lp.z / 0.1))
					if _bush_top.has(k) and lp.y <= _bush_top[k] and lp.y >= 0.0:
						return true
					d += 0.05
	return false


## Điểm người chơi đứng được: dò mặt đất mỗi 0,5 m (bỏ qua ô có cây, đáy vực / dưới vùng rơi)
func _scan_points(lvl: Node3D, exclude: Array[RID], tree_cells: Dictionary) -> Dictionary:
	var ss := lvl.get_world_3d().direct_space_state
	var pts := {}
	var x := -12.0
	while x < 160.0:
		var z := -12.0
		while z < 110.0:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 80, z), Vector3(x, -20, z), 1, exclude)
			var h := ss.intersect_ray(q)
			var c := Vector2i(floori(x / 2.0), floori(z / 2.0))
			if h and h.normal.y > 0.7 and h.position.y > -1.0 and not tree_cells.has(c):
				if not pts.has(c):
					pts[c] = []
				pts[c].append(Vector3(x, h.position.y + BODY_H, z))
			z += 0.5
		x += 0.5
	return pts


func _blocks(t: Node3D, pos: Vector3, sz: int, pts: Dictionary) -> bool:
	var vt: Transform3D = _ts.visual_transform(pos, sz)
	var world := Transform3D(Basis(), pos) * vt
	var inv := world.affine_inverse()
	var k: float = _ts.scale_of(sz)
	var reach := 9.5 * k + 0.5
	var top := 24.0 * k
	var c := Vector2i(floori(pos.x / 2.0), floori(pos.z / 2.0))
	for wz in range(c.y - 14, c.y + 3):
		for wx in range(c.x - 3, c.x + 4):
			var cell := Vector2i(wx, wz)
			if not pts.has(cell):
				continue
			for p: Vector3 in pts[cell]:
				if absf(p.x - pos.x) > reach:
					continue
				var d0 := maxf(0.0, pos.z - reach - p.z)
				var d1 := pos.z + reach - p.z
				var d := d0
				while d <= d1:
					var wpos := Vector3(p.x, p.y + d, p.z + d)
					if wpos.y > pos.y + top:
						break
					var lp := inv * wpos
					if _grid.has(Vector3i((lp / VOX).floor())):
						return true
					d += STEP
	return false


## Sửa dòng `size = …` của từng cây trong file .tscn
func _patch(path: String, result: Dictionary) -> void:
	var text := FileAccess.get_file_as_string(path)
	var lines := text.split("\n")
	var out := PackedStringArray()
	var cur := ""
	var changed := 0
	var counts := {}
	var i := 0
	while i < lines.size():
		var line := lines[i]
		if line.begins_with("[node "):
			cur = _node_path(line)
		if result.has(cur) and line.begins_with("[node "):
			var want: int = result[cur]
			counts[want] = counts.get(want, 0) + 1
			# chép header + các dòng thuộc tính, thay / thêm dòng size
			out.append(line)
			i += 1
			var had := -1
			var block := PackedStringArray()
			while i < lines.size() and not lines[i].begins_with("["):
				if lines[i].begins_with("size = "):
					had = int(lines[i].substr(7))
				else:
					block.append(lines[i])
				i += 1
			# block kết thúc bằng dòng trống
			var props := PackedStringArray()
			var tail := PackedStringArray()
			for b in block:
				if b == "" and props.size() > 0 or (b == "" and tail.size() > 0):
					tail.append(b)
				elif b != "":
					props.append(b)
				else:
					tail.append(b)
			if want != 3:
				props.append("size = %d" % want)
			out.append_array(props)
			out.append_array(tail)
			if had != want and not (had == -1 and want == 3):
				changed += 1
			continue
		out.append(line)
		i += 1
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(out))
	f.close()
	print("Đã đổi cỡ %d cây. Thống kê cỡ (0 bụi … 4 cao): %s" % [changed, counts])


func _node_path(header: String) -> String:
	var re := RegEx.new()
	re.compile('name="([^"]*)"(?:[^\\]]*?parent="([^"]*)")?')
	var m := re.search(header)
	if m == null:
		return ""
	var parent := m.get_string(2)
	if parent == "":
		return "."
	return m.get_string(1) if parent == "." else parent + "/" + m.get_string(1)
