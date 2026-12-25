extends SceneTree

## Dựng cảnh Boss trong Đấu trường Vô Tận (levels/endless/bosses/<loại>_set.tscn) từ màn Boss cốt truyện: chép đúng Boss
## (mọi số), vật dụng cần cho trận, đặt lại chỗ cho sân tròn. GHI ĐÈ các file đó. Đổi số Boss ở màn → chạy lại.
##   godot --headless --path . --script res://tools/build_endless_boss_sets.gd [-- pharaoh elderroot mire dragon]

const DIR := "res://levels/endless/bosses/"

var _set: Node3D
var _room: Node


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for kind: String in ["pharaoh", "elderroot", "mire", "dragon"]:
		if only.is_empty() or only.has(kind):
			call("_" + kind)
	quit()


func _open(kind: String, room: String) -> void:
	_room = (load(room) as PackedScene).instantiate()
	_set = Node3D.new()
	_set.set_script(load(DIR + kind + "_set.gd"))
	_set.name = "BossSet"


## Chuyển node `path` của màn sang cảnh Boss.
func _take(path: String, at := Vector3.ZERO, parent: Node = null) -> Node3D:
	var n := _room.get_node(path) as Node3D
	n.get_parent().remove_child(n)
	_disown(n)
	(parent if parent != null else _set).add_child(n)
	n.position = at
	return n


func _disown(n: Node) -> void:
	if n.owner == _room:
		n.owner = null
	for c in n.get_children():
		_disown(c)


func _save(kind: String) -> void:
	_own(_set)
	var ps := PackedScene.new()
	assert(ps.pack(_set) == OK)
	ResourceSaver.save(ps, DIR + kind + "_set.tscn")
	print("Đã dựng ", DIR + kind + "_set.tscn")
	_set.free()
	_room.free()


## Con của scene lồng (scene_file_path) giữ nguyên trong scene đó, không chép ra.
func _own(n: Node) -> void:
	for c in n.get_children():
		c.owner = _set
		if c.scene_file_path == "":
			_own(c)


func _pharaoh() -> void:
	_open("pharaoh", "res://levels/desert/pyramid_boss_room.tscn")
	var tomb := _take("BossSarcophagus", Vector3(0, 0, -7.5))
	tomb.rotation.y = PI / 2.0      # phía Pharaoh bước ra (−X của màn) quay về Nam
	var glow := tomb.get_node("TombGlowLight") as OmniLight3D
	glow.light_energy = 0.0
	var pillars := Node3D.new()
	pillars.name = "CoverPillars"
	_set.add_child(pillars)
	for p: Array in [["NW", -1, -1], ["NE", 1, -1], ["SW", -1, 1], ["SE", 1, 1]]:
		_take("Architecture/CoverPillars/CoverPillar_" + p[0], Vector3(9.8 * p[1], 0, 9.8 * p[2]), pillars)
	var boss := _take("Gameplay/PharaohKhafraBoss", Vector3(0, 0.2, -7.5))
	boss.rotation = Vector3.ZERO
	boss.set("arena_center", Vector3.ZERO)
	boss.set("arena_min", Vector2(-12.5, -12.5))
	boss.set("arena_max", Vector2(12.5, 12.5))
	boss.set("front_dir", Vector3.BACK)
	boss.set("wave_ring_max_radius", 26.0)
	var ctrl := _take("PyramidBossRoomController")
	for p in ["tomb_trigger_path", "entrance_door_left_path", "entrance_door_right_path", "tomb_seal_wall_path", "victory_chest_path",
			"north_door_left_path", "north_door_right_path", "north_vault_chest_path", "return_portal_path"]:
		ctrl.set(p, NodePath(""))
	ctrl.set("boss_path", NodePath("../PharaohKhafraBoss"))
	ctrl.set("hud", NodePath("../../HUD/GameHud"))
	ctrl.set("in_arena", true)
	ctrl.set("boss_emerge_target", Vector3(0, 0, -3.5))
	ctrl.set("heal_half_size", 11.0)
	ctrl.set("cinematic_time_scale", 0.8)
	# điểm nhấn: hai tượng Anubis canh sân, cát tràn vào mép sàn
	_begin(41)
	for a: float in [-61.0, 61.0]:
		_put(DESERT + "desert_anubis_statue.tscn", a, 21.4, 5.4, true)
	for a: float in [-35.0, 35.0, -118.0, 118.0]:
		_put(DESERT + "palm_tree_3d.tscn", a, 21.3, 4.6, false)
	_overgrowth({"tex": load("res://assets/textures/desert/sand_v3.png"), "tex_scale": 0.09, "tint": Color(0.84, 0.78, 0.70), "tint2": Color(0.72, 0.64, 0.54),
		"edge_r": 16.0, "wobble": 6.0, "soft": 1.8, "rim": Color(0.80, 0.62, 0.36, 0.3), "rim_width": 0.8})
	_finish({"color": Color(0.95, 0.80, 0.50, 0.6), "color2": Color(0.90, 0.72, 0.42, 0.5), "add": false, "dir": Vector3(1.5, 0.1, 0.3), "size": 0.13})
	_save("pharaoh")


func _elderroot() -> void:
	_open("elderroot", "res://levels/forest/forest_boss.tscn")
	var boss := _take("Gameplay/Elderroot", Vector3(0, 0, -5))
	# sân rộng hơn trảng rừng (18 so với 15 m): rễ, hoa, chỗ đứng pha 2 giãn theo
	boss.set("arena_radius", 17.2)
	boss.set("move_radius", 13.0)
	boss.set("flower_points", PackedVector3Array([Vector3(-11, 0, -5), Vector3(11, 0, -5), Vector3(0, 0, 10)]))
	boss.set("wall_point", Vector3(0, 0, -10.5))
	boss.set("in_arena", true)
	boss.set("dark_strength", 0.6)
	_take_fight("Elderroot")
	# điểm nhấn: rễ đan kín sau hàng rào, vài rễ lớn vắt qua tường bò lên sàn, rêu ở mép
	_begin(7)
	for i in 19:
		var a := -108.0 + 12.0 * i
		if absf(a) > 13.0 and absf(absf(a) - 90.0) > 7.0:
			_put(MANGROVE + ["root_wall", "root_wall_sparse", "root_wall"][i % 3] + ".tscn", a, 19.75, 0.0, true, _rng.randf_range(0.92, 1.12))
	_overgrowth({"tex": load("res://assets/textures/swamp/swamp_mud_moss.png"), "tex_scale": 0.15, "tint": Color(0.95, 0.9, 0.8), "tint2": Color(1.2, 1.15, 0.85),
		"edge_r": 16.0, "wobble": 6.0, "soft": 0.8, "rim": Color(0.10, 0.12, 0.05, 0.5), "rim_width": 0.5})
	_creepers()
	_finish({"color": Color(0.62, 0.78, 0.30, 0.9), "color2": Color(0.80, 0.70, 0.28, 0.9), "add": false, "dir": Vector3(0.7, -0.55, 0.2), "size": 0.16})
	_save("elderroot")


func _take_fight(boss: String) -> Area3D:
	var fight := _take("Gameplay/BossArena", Vector3(0, 0, 0)) as Area3D
	fight.set("boss", NodePath("../" + boss))
	fight.set("gates", [] as Array[NodePath])
	fight.set("defeat_text", "")      # Vô Tận đã có dòng "Đã hạ …!"
	fight.set("goal", NodePath(""))
	fight.set("hud", NodePath("../../HUD/GameHud"))
	fight.monitoring = false      # vào trận do cảnh gọi (<loại>_set.gd), không chờ bước vào vùng
	return fight


# ---------------------------------------------------------------- Boss làm biến đổi sân
# Mỗi sân MỘT điểm nhấn, ít vật: (1) lớp phủ mỏng ở mép sàn `_overgrowth`, (2) vài vật lớn sau hàng rào, (3) màu con sông phía Nam (RIVER trong <loại>_set.gd).
# Mắt người chơi phải ở giữa sân. Chỗ đặt vật (để không xuyên địa hình): r 19,4–23 m; tránh tượng vũ khí (±24°, ±46°), chậu lửa
# (±13°, ±76°, ±104°), cổng (0°, ±90°), khán đài từ r 23,6; phía Nam (quá ±125°) để trống cho dải bờ sông.
const DESERT := "res://entities/objects/desert/"
const MOUNTAIN := "res://entities/objects/mountain/"
const MANGROVE := "res://assets/models/swamp/mangrove/"
const NOISE := "res://assets/textures/wind_noise_16_6.png"

var _rng := RandomNumberGenerator.new()
var _at := {}
var _leaf := {}


func _begin(sd: int) -> void:
	_rng.seed = sd
	_at = {}
	_leaf = {}


func _finish(motes: Dictionary) -> void:
	var list: Array[Dictionary] = []
	for path: String in _at:
		var d := {"scene": load(path), "at": _at[path]}
		if _leaf.has(path):
			d["leaf"] = _leaf[path]
		list.append(d)
	_set.set("decor", list)
	_set.set("motes", motes)


func _mesh_node(nm: String, m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_set.add_child(mi)
	return mi


func _ground_mat(shader: String, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/%s.gdshader" % shader)
	m.set_shader_parameter("noise_tex", load(NOISE))
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


## Lớp phủ mép sàn, lan dần từ tường vào lúc Boss xuất hiện (EndlessBossSet.rise).
func _overgrowth(params: Dictionary) -> void:
	var m := _ground_mat("arena_overgrowth", params)
	m.render_priority = -20      # dưới mọi vòng báo đòn
	_mesh_node("Overgrowth", _ring(9.0, 18.95, 48), m).position.y = 0.012


## Vài rễ lớn của Elderroot vắt qua hàng rào (cao hơn ngọn giáo) rồi bò ngoằn ngoèo trên sàn (dẹt dần, không va chạm).
func _creepers() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := [-66.0, -35.0, 34.0, 61.0, -108.0, 107.0]
	for i in at.size():
		var a: float = at[i]
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		var r0 := _rng.randf_range(0.25, 0.31)
		var top := 3.1
		var reach := _rng.randf_range(12.6, 14.6)
		var bend := _rng.randf_range(-1.0, 1.0)
		for p: Array in [[20.6, -0.4], [20.3, top * 0.55], [19.6, top * 0.93], [18.75, top], [18.05, top * 0.80], [17.7, top * 0.42], [17.5, 0.42], [17.0, 0.12]]:
			pts.append(_polar(a + bend * (20.6 - p[0]) * 0.9, p[0], p[1]))
			rad.append(r0)
		var n := 13
		var last := a + bend * 3.24
		for k in range(1, n + 1):
			var t := k / float(n)
			var r := lerpf(17.0, reach, t)
			pts.append(_polar(last + bend * 13.0 * t + 4.5 * sin(t * 9.0 + i), r, 0.06 * (1.0 - t) + 0.01))
			rad.append(lerpf(r0 * 0.72, 0.045, t))
		MangroveBuilder._tube(st, pts, rad, 8, -1.0)
		for v in 2:      # hai dây nhỏ quấn quanh rễ chính, chạm sàn thì tẽ ra
			var vp := PackedVector3Array()
			var vr := PackedFloat32Array()
			for k in range(0, 33):
				var t := k / 32.0 * 9.5
				var q := pts[int(t)].lerp(pts[int(t) + 1], t - int(t))
				var ph := t * 2.3 + PI * v
				var out := Vector3(q.x, 0, q.z).normalized()
				var off := out.cross(Vector3.UP) * cos(ph) + (out * 0.6 + Vector3.UP * 0.8) * sin(ph)
				var pos := q + off * (r0 + 0.05) + out.cross(Vector3.UP) * maxf(t - 7.0, 0.0) * 0.45 * (1.0 if v == 0 else -1.0)
				pos.y = maxf(pos.y, 0.03)
				vp.append(pos)
				vr.append(lerpf(0.12, 0.03, k / 32.0))
			MangroveBuilder._tube(st, vp, vr, 6, -1.0)
		for f in 2:      # nhánh con tẽ ra trên sàn
			var from := 8 + f * 4
			var bp := PackedVector3Array()
			var br := PackedFloat32Array()
			var sgn := 1.0 if (i + f) % 2 == 0 else -1.0
			for k in 8:
				var t := k / 7.0
				var o := pts[from]
				var deg := rad_to_deg(atan2(o.x, -o.z))
				bp.append(_polar(deg + sgn * (15.0 * t + 2.0 * sin(t * 8.0)), Vector2(o.x, o.z).length() - 1.6 * t, 0.03))
				br.append(lerpf(rad[from] * 0.7, 0.03, t))
			MangroveBuilder._tube(st, bp, br, 5, -1.0)
	st.generate_normals()
	st.index()
	var path := DIR + "creepers.res"
	ResourceSaver.save(st.commit(), path, ResourceSaver.FLAG_COMPRESS)
	_mesh_node("Creepers", load(path), MangroveBuilder._bark_material()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _polar(deg: float, r: float, y: float) -> Vector3:
	var a := deg_to_rad(deg)
	return Vector3(sin(a) * r, y, -cos(a) * r)


func _moat(params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/arena_moat.gdshader")
	m.set_shader_parameter("foam_tex", load("res://assets/textures/swamp/water_foam.png"))
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


## Góc 0 = Bắc, chiều kim đồng hồ. Phóng mẫu cho cao đúng `h` m (0 = dùng cỡ `k`); `face` = quay mặt vào sân.
func _put(path: String, deg: float, r: float, h: float, face: bool, k := 1.0, y := -1.0) -> Transform3D:
	var box := _bounds(path)
	if h > 0.0:
		k = h / box.size.y
	var a := deg_to_rad(deg)
	var b := Basis(Vector3.UP, -a if face else _rng.randf() * TAU).scaled(Vector3.ONE * k)
	var sunk := -maxf(box.position.y, -0.4 * box.size.y) * k * 0.6 - 0.05
	var t := Transform3D(b, Vector3(sin(a) * r, y if y >= 0.0 else sunk, -cos(a) * r))
	if not _at.has(path):
		_at[path] = [] as Array[Transform3D]
	(_at[path] as Array).append(t)
	return t


var _boxes := {}


func _bounds(path: String) -> AABB:
	if not _boxes.has(path):
		var n := (load(path) as PackedScene).instantiate() as Node3D
		var box := AABB()
		var first := true
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var b := m.get_aabb()
			var p: Node = m
			while p != n and p is Node3D:
				b = (p as Node3D).transform * b
				p = p.get_parent()
			box = b if first else box.merge(b)
			first = false
		_boxes[path] = box
		n.free()
	return _boxes[path]


const SWAMP_WATER := {"deep": Color(0.055, 0.085, 0.06), "shallow": Color(0.17, 0.215, 0.115), "foam": Color(0.62, 0.68, 0.5)}


func _mire() -> void:
	_open("mire", "res://levels/swamp/swamp_boss.tscn")
	var boss := _take("Gameplay/MireSovereign", Vector3(0, 0, -6))
	var isle := 10.8      # = ISLAND trong mire_set.gd
	boss.set("in_arena", true)
	boss.set("den_radius", 16.5)
	boss.set("deck_radius", isle)
	boss.set("raft_half", Vector2(isle, isle))
	boss.set("water_lift", 0.8)
	boss.set("p2_camera_tilt", 0.0)
	boss.set("stage_path", NodePath(".."))
	_take_fight("MireSovereign").set("camera_zoom", 1.45)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# điểm nhấn: nước đầm ngập mép sàn có lá súng, vài cây đước (pha 2 nước dâng thật)
	_begin(23)
	for a: float in [-35.0, 35.0, -61.0, 61.0, -117.0, 117.0]:
		_put(MANGROVE + "mangrove_s.tscn", a, 21.5, 0.0, false, _rng.randf_range(0.85, 0.98))
	for i in 9:      # lá súng nằm trên lớp nước nông
		_put("res://assets/models/jungle/flora/lily.tscn", 20.0 + 40.0 * i + _rng.randf_range(-9, 9), _rng.randf_range(16.7, 17.5), 0.0, false, _rng.randf_range(1.0, 1.6), 0.04)
	_leaf["res://assets/models/jungle/flora/lily.tscn"] = [Color(0.20, 0.36, 0.15), Color(0.09, 0.20, 0.09)]
	_overgrowth({"tex": load("res://assets/textures/swamp/water_foam.png"), "water": 1.0, "tint": Color(0.045, 0.085, 0.06), "tint2": Color(0.15, 0.20, 0.11),
		"edge_r": 15.2, "wobble": 5.0, "soft": 0.35, "opacity": 0.93, "rim": Color(0.60, 0.68, 0.50, 0.6), "rim_width": 0.2})
	_finish({"color": Color(0.75, 1.0, 0.35, 0.9), "color2": Color(0.45, 0.95, 0.60, 0.8), "add": true, "dir": Vector3(0.25, 0.35, 0.1), "size": 0.20})
	# pha 2: nước vành khuyên + kè đá quanh đảo
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = _ring(isle + 0.25, 18.7, 64)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.material_override = _moat(SWAMP_WATER)
	_set.add_child(water)
	var rim := Node3D.new()
	rim.name = "Rim"
	_set.add_child(rim)
	for i in 44:
		var a := TAU * i / 44.0 + rng.randf_range(-0.04, 0.04)
		_rock(rim, "Kerb_%d" % i, Vector3(sin(a) * (isle + 0.45), 0.0, cos(a) * (isle + 0.45)), rng, rng.randf_range(0.75, 0.95), 1.55)
	_save("mire")


## Đá rêu cao chừng `h` m
func _rock(parent: Node3D, node_name: String, at: Vector3, rng: RandomNumberGenerator, h: float, wide := 1.15) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = load("res://assets/models/jungle/rock/rock_%s_mesh.tres" % ["a", "b", "c"][rng.randi() % 3])
	var box := mi.mesh.get_aabb()
	var k := h / box.size.y
	mi.scale = Vector3(k * wide, k, k * wide)
	mi.rotation.y = rng.randf() * TAU
	mi.position = at - Vector3(0, box.position.y * k + 0.08, 0)
	if mi.mesh.surface_get_material(0) == null:
		mi.material_override = load("res://assets/models/jungle/rock/rock_moss_material.tres")
	parent.add_child(mi)


## Vành khuyên phẳng: UV.x = mét dọc vòng (số nguyên lần lặp ảnh), UV.y = 0 trong → 1 ngoài
func _ring(r0: float, r1: float, seg: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in seg + 1:
		var a := TAU * i / float(seg)
		for j in 3:
			var r := lerpf(r0, r1, j * 0.5)
			v.append(Vector3(sin(a) * r, 0, cos(a) * r))
			n.append(Vector3.UP)
			uv.append(Vector2(200.0 * i / float(seg), j * 0.5))
	for i in seg:
		for j in 2:
			var b := i * 3 + j
			idx.append_array(PackedInt32Array([b, b + 4, b + 1, b, b + 3, b + 4]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _dragon() -> void:
	_open("dragon", "res://levels/mountain/mountain_boss.tscn")
	var boss := _take("Gameplay/RedDragon", Vector3(0, 0, -6))
	# sân 18 m thay cho sàn 45 m: rồng nhỏ lại (tầm đánh nhân theo), lửa / mưa thiên thạch vẫn phủ khắp sân
	boss.set("model_scale", 0.68)
	boss.set("arena_radius", 12.0)
	boss.set("hover_height", 10.5)
	boss.set("hover_distance", 9.5)
	boss.set("fire_range", 50.0)
	boss.set("fire_fx_scale", 0.55)
	boss.set("melee_overreach", 3.0)
	boss.set("meteor_floor_radius", 17.0)
	boss.set("meteor_radius", 3.4)
	boss.set("air_fire_patch_radius", 3.2)
	boss.set("air_side", Vector3(0, 0, -1))
	boss.set("warn_clip_radius", 18.2)
	var ctrl := _take("BossController")
	ctrl.set("in_arena", true)
	ctrl.set("boss_path", NodePath("../RedDragon"))
	ctrl.set("hud_path", NodePath(""))
	ctrl.set("arena_trigger_path", NodePath(""))
	ctrl.set("rocks_parent_path", NodePath(".."))
	ctrl.set("land_point", Vector3(0, 0, -6))
	ctrl.set("floor_radius", 18.0)
	ctrl.set("gun_aim_radius", 22.0)
	# điểm nhấn: mép sàn cháy nứt, vài cụm bazan đâm lên
	_begin(31)
	for q: Array in [[-35.0, 4.8], [35.0, 4.2], [-58.0, 3.2], [-64.0, 4.6], [60.0, 5.0], [-117.0, 3.4], [116.0, 3.8]]:
		_put(MOUNTAIN + "basalt_column_cluster.tscn", q[0], 21.4, q[1], false)
	_overgrowth({"tex": load("res://assets/textures/mountain/lava_rocks_albedo.png"), "tex_scale": 0.13, "tint": Color(0.52, 0.42, 0.42), "tint2": Color(0.38, 0.32, 0.34),
		"glow_color": Color(0.85, 0.16, 0.02), "glow": 0.4, "edge_r": 16.0, "wobble": 5.5, "soft": 0.5, "rim": Color(0.05, 0.035, 0.035, 0.85), "rim_width": 0.9})
	_finish({"color": Color(1.0, 0.62, 0.20, 0.95), "color2": Color(0.90, 0.22, 0.05, 0.8), "add": true, "dir": Vector3(0.3, 0.9, 0.1), "size": 0.15})
	_save("dragon")
