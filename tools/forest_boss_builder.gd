class_name ForestBossBuilder
extends RefCounted

## Dựng màn boss Rừng rậm (1-B) ra `OUTPUT` – bãi Cổ thụ Mẹ: sàn tròn phẳng bán kính ~15 m (tâm gốc tọa độ),
## phía bắc vách đá cao 7 m + Cổ thụ Mẹ sau lưng boss, phía nam gờ thấp 1,5 m (không che Foxy), lối vào từ nam:
## tới qua hốc Cổ thụ Mẹ ở map rừng (một chiều), đứng ở `SpawnPoint` – sau lưng là bụi rễ khép kín `Gate_Sealed` –
## + cổng bụi rào khóa khi đánh. Không có checkpoint: chết / thoát → vào lại là đứng ở checkpoint gần nhất của map
## (`Checkpoint07` trước Cổ thụ Mẹ, nửa sau Rừng đêm). `restart_scene` = scene CHÍNH của map (GameManager.LEVELS), dùng để biết màn boss thuộc map nào.
## Tường vô hình bao quanh sàn + 2 bên lối vào (gờ / sườn quanh sàn không nhảy lên được).
## Boss Elderroot đứng giữa, 3 điểm mọc hoa thành tam giác quanh sàn.
## Địa hình: ForestTerrain + dữ liệu .res riêng (`TERRAIN`). Chạy tools/build_forest_boss.gd (File → Run) – GHI ĐÈ.

const OUTPUT := "res://levels/forest/forest_boss.tscn"
const TERRAIN := "res://levels/forest/forest_boss_terrain.res"
const TERRAIN_MAT := "res://assets/materials/forest_terrain_mesh_material.tres"
const VARIANT_DIR := "res://assets/models/jungle/tree_variants/"

const FLOOR_R := 15.0
const SPACING := 0.5
const HALF := 30.0
const BOSS_POS := Vector3(0, 0, -3)
const FLOWERS := [Vector3(-9.5, 0, -5.0), Vector3(9.5, 0, -5.0), Vector3(0, 0, 8.5)]
const SEAL_Z := 26.0
const SPAWN_Z := 22.0
const CORRIDOR_END := 27.5
const GATE_Z := 17.0

var _root: Node3D
var _data: ForestTerrainData
var _rng := RandomNumberGenerator.new()


func build(output := OUTPUT) -> Error:
	_rng.seed = 1107
	_root = Node3D.new()
	_root.name = "ForestBoss"
	_root.set_script(load(ForestMainBuilder.S_LEVEL))
	_build_environment()
	_build_terrain()
	_build_trees()
	var gp := _group(_root, "Gameplay")
	_build_walls()
	# Cuối lối vào: bụi rễ khép kín sau lưng (đường hầm hốc cây một chiều – không quay về map rừng) + cổng bụi rào
	# trước sàn (mở sẵn, khóa khi đánh)
	var sealed: Node3D = load(ForestMainBuilder.S_HEDGEGATE).new()
	sealed.name = "Gate_Sealed"
	sealed.position = Vector3(0, _h(0, SEAL_Z), SEAL_Z)
	sealed.set("width", 7.0)
	sealed.set("start_open", false)
	_add(gp, sealed)
	var gate: Node3D = load(ForestMainBuilder.S_HEDGEGATE).new()
	gate.name = "Gate_Boss"
	gate.position = Vector3(0, _h(0, GATE_Z), GATE_Z)
	gate.set("width", 6.0)
	gate.set("start_open", true)
	_add(gp, gate)
	# Boss
	var boss := ElderrootBoss.new()
	boss.name = "Elderroot"
	boss.position = BOSS_POS
	var fp := PackedVector3Array()
	for f in FLOWERS:
		fp.append(f)
	boss.flower_points = fp
	boss.arena_center = Vector3(0, 0, 0)
	boss.arena_radius = 13.0
	_add(gp, boss)
	# Đích (hiện khi hạ boss, dời tới chỗ boss gục)
	var goal: Area3D = Area3D.new()
	goal.name = "Goal_LifeCore"
	goal.set_script(load(ForestMainBuilder.S_GOAL))
	goal.set("start_active", false)
	var gcs := CollisionShape3D.new()
	gcs.name = "Shape"
	var gsh := SphereShape3D.new()
	gsh.radius = 1.6
	gcs.shape = gsh
	goal.add_child(gcs)
	goal.position = BOSS_POS + Vector3.UP
	_add(gp, goal)
	# HUD: GameHud (có thanh máu boss) + HudHost (ADR 0005) - HUD legacy đã xóa
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	_add(_root, hud)
	var game_hud: Control = load(ForestMainBuilder.HUD_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	game_hud.name = "GameHud"
	_add(hud, game_hud)
	var host := Node.new()
	host.name = "HudHost"
	host.set_script(load(ForestMainBuilder.S_HUD_HOST))
	host.set("hud", game_hud)
	_add(_root, host)
	# Vùng kích hoạt trận (lõi sàn)
	var arena := Area3D.new()
	arena.name = "BossArena"
	arena.set_script(load("res://components/boss_arena.gd"))
	var acs := CollisionShape3D.new()
	acs.name = "Shape"
	var cyl := CylinderShape3D.new()
	cyl.radius = 10.0
	cyl.height = 6.0
	acs.shape = cyl
	arena.add_child(acs)
	arena.position = Vector3(0, 3, 0)
	_add(gp, arena)
	arena.set("boss", arena.get_path_to(boss))
	var gates: Array[NodePath] = [arena.get_path_to(gate)]
	arena.set("gates", gates)
	arena.set("goal", arena.get_path_to(goal))
	arena.set("hud", arena.get_path_to(game_hud))
	arena.set("camera_zoom", 1.35)
	# Người chơi
	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = Vector3(0, _h(0, SPAWN_Z) + 0.3, SPAWN_Z)
	_add(gp, spawn)
	var player: Node3D = load(ForestMainBuilder.PLAYER_SCENE).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	player.name = "Player"
	player.position = spawn.position
	player.set("max_health", 100)
	# Tắt HUD Nội Tại dựng sẵn của Foxy3D: gauge thứ hai của cluster đã hiển thị Nội Tại
	player.set("show_passive_hud", false)
	_add(_root, player)
	_root.set("player", player)
	_root.set("spawn_point", spawn)
	# HudHost.player gán SAU khi player được tạo - export kiểu Node sẽ pack thành NodePath.
	host.set("player", player)
	# màn boss thuộc map Rừng đêm: chết / thoát thì vào lại ở checkpoint gần nhất của map
	_root.set("restart_on_death", true)
	_root.set("flash_lights_marked", true)   # phòng không đặt sẵn đèn điểm
	_root.set("restart_scene", "res://levels/forest/forest_night.tscn")
	var packed := PackedScene.new()
	var err := packed.pack(_root)
	if err == OK:
		err = ResourceSaver.save(packed, output)
	_root.free()
	if err != OK:
		push_error("Lưu %s thất bại: %s" % [output, error_string(err)])
		return err
	print("Đã dựng ", output)
	return OK


# ------------------------------------------------------------------ tường vô hình

## Mép sàn (cong như `_design_h`) + 2 bên lối vào + cuối lối: hộp va chạm cao 8 m, không hình
func _build_walls() -> void:
	var body := StaticBody3D.new()
	body.name = "InvisibleWalls"
	body.collision_layer = 1
	body.collision_mask = 0
	_add(_root, body)
	var n := 72
	var pts: Array[Vector3] = []
	for i in n + 1:
		var a := TAU * float(i) / n
		var e := FLOOR_R + 0.9 * sin(a * 5.0 + 0.7) + 0.6 * sin(a * 11.0 + 2.1) + 0.35
		pts.append(Vector3(cos(a) * e, 0, sin(a) * e))
	for i in n:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var mid := (p0 + p1) * 0.5
		if absf(mid.x) < 3.4 and mid.z > 0.0:
			continue   # chừa lối vào phía nam
		_wall_box(body, p0, p1)
	# 2 bên lối vào + cuối lối (sau Cổng Rễ)
	for sx in [-1.0, 1.0]:
		_wall_box(body, Vector3(3.4 * sx, 0, 12.5), Vector3(3.4 * sx, 0, CORRIDOR_END))
	_wall_box(body, Vector3(-3.6, 0, CORRIDOR_END), Vector3(3.6, 0, CORRIDOR_END))


func _wall_box(body: StaticBody3D, p0: Vector3, p1: Vector3) -> void:
	var d := p1 - p0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(d.length() + 0.4, 8.0, 0.6)
	cs.shape = bs
	var mid := (p0 + p1) * 0.5
	cs.transform = Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)), mid + Vector3.UP * 4.0)
	body.add_child(cs)
	cs.owner = _root


# ------------------------------------------------------------------ địa hình

## Độ cao thiết kế tại (x, z): sàn 0 trong bán kính FLOOR_R (mép gồ ghề); bắc vách 7 m, nam gờ 1,5 m;
## lối vào phía nam (|x| < 2,6) giữ 0 tới hết bản đồ
func _design_h(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var a := atan2(z, x)
	var edge := FLOOR_R + 0.9 * sin(a * 5.0 + 0.7) + 0.6 * sin(a * 11.0 + 2.1)
	if absf(x) < 2.6 + 0.4 * sin(z * 0.7) and z > 8.0:
		return 0.0
	if r <= edge:
		return 0.0
	# bắc (z < 0) cao, nam thấp – trộn mượt theo hướng
	var north := clampf(0.5 - z / (2.0 * maxf(r, 1.0)) * 1.4, 0.0, 1.0)
	var top := lerpf(1.5, 7.5, north)
	var k := clampf((r - edge) / (1.2 + 1.8 * (1.0 - north)), 0.0, 1.0)
	var h := top * k
	return h + 0.25 * sin(x * 0.9) * cos(z * 0.8) * k


func _build_terrain() -> void:
	_data = ForestTerrainData.new()
	var n := int(HALF * 2.0 / SPACING) + 1
	_data.origin = Vector2(-HALF, -HALF)
	_data.spacing = SPACING
	_data.width = n
	_data.depth = n
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	var sp := PackedByteArray()
	sp.resize(n * n * 3)
	for j in n:
		for i in n:
			var x := -HALF + i * SPACING
			var z := -HALF + j * SPACING
			var h := _design_h(x, z)
			hs[j * n + i] = h
			var r := Vector2(x, z).length()
			var noise := 0.5 + 0.5 * sin(x * 0.37 + z * 0.21) * cos(z * 0.43 - x * 0.17)
			var dirt := 0.0
			var leaf := 0.0
			var moss := 0.0
			if h < 0.05:
				# sàn: đất lộ quanh chỗ boss đứng, lá khô + rêu ra mép
				var c := clampf(1.0 - Vector2(x - BOSS_POS.x, z - BOSS_POS.z).length() / 7.0, 0.0, 1.0)
				dirt = 0.35 + 0.5 * c
				leaf = 0.5 * noise * (1.0 - c)
				moss = 0.25 * (1.0 - noise) * clampf(r / FLOOR_R, 0.0, 1.0)
			else:
				leaf = 0.4 * noise
				moss = 0.5 * (1.0 - noise)
			sp[(j * n + i) * 3] = int(clampf(dirt, 0.0, 1.0) * 255)
			sp[(j * n + i) * 3 + 1] = int(clampf(leaf, 0.0, 1.0) * 255)
			sp[(j * n + i) * 3 + 2] = int(clampf(moss, 0.0, 1.0) * 255)
	_data.heights = hs
	_data.splat = sp
	ResourceSaver.save(_data, TERRAIN, ResourceSaver.FLAG_CHANGE_PATH | ResourceSaver.FLAG_COMPRESS)
	_data.take_over_path(TERRAIN)
	var t := ForestTerrain.new()
	t.name = "Terrain"
	t.collision = true
	t.data = _data
	t.material = load(TERRAIN_MAT)
	_add(_root, t)


func _h(x: float, z: float) -> float:
	return _data.height_at(x, z) if _data else 0.0


# ------------------------------------------------------------------ cây

func _build_trees() -> void:
	var g := _group(_root, "Trees")
	var scene: PackedScene = load(ForestMainBuilder.TREE_SCENE)
	var count := 0
	for k in 900:
		var x := _rng.randf_range(-HALF + 2, HALF - 2)
		var z := _rng.randf_range(-HALF + 2, HALF - 2)
		var r := Vector2(x, z).length()
		if r < FLOOR_R + 2.5 or (absf(x) < 4.5 and z > 8.0):
			continue
		# phía nam: chỉ trồng xa (≥ 10 m sau gờ) và thấp
		if z > 4.0 and r < FLOOR_R + 7.0:
			continue
		var too_close := false
		for c in g.get_children():
			if Vector2(c.position.x - x, c.position.z - z).length() < 3.2:
				too_close = true
				break
		if too_close:
			continue
		var t: Node3D = scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		t.name = "Tree%03d" % count
		t.position = Vector3(x, _h(x, z), z)
		var south := z > 4.0
		t.set("size", _rng.randi_range(1, 2) if south else _rng.randi_range(3, 4))
		var kinds := ["conifer", "autumn", "", "blossom"]
		var v: String = kinds[_rng.randi() % kinds.size()]
		if v != "":
			t.set("variant", load(VARIANT_DIR + v + ("_lite" if r > FLOOR_R + 10.0 else "") + ".tscn"))
		if r > FLOOR_R + 8.0:
			t.set("cast_shadows", false)
			t.process_mode = Node.PROCESS_MODE_DISABLED
		_add(g, t)
		count += 1
		if count >= 150:
			break
	# Cổ thụ Mẹ sau lưng boss (mép bắc sàn)
	var mother: Node3D = (load("res://entities/objects/trees/ancient_tree.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	mother.name = "MotherTree"
	mother.position = Vector3(0, _h(0, -15.5), -15.5)
	mother.scale = Vector3.ONE * 1.4
	_add(g, mother)


# ------------------------------------------------------------------ môi trường (giống map rừng, hơi u tối hơn)

func _build_environment() -> void:
	var env_root := _group(_root, "Environment")
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_opacity = 0.85
	sun.light_energy = 1.0
	sun.light_color = Color(1.0, 0.94, 0.85)
	sun.rotation_degrees = Vector3(-50, 35, 0)
	_add(env_root, sun)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.28, 0.36, 0.5)
	sky_mat.sky_horizon_color = Color(0.48, 0.5, 0.58)
	sky_mat.ground_horizon_color = Color(0.45, 0.5, 0.48)
	sky_mat.ground_bottom_color = Color(0.16, 0.2, 0.17)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.4, 0.45, 0.55)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.85
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.9
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.4, 0.42, 0.55)
	env.fog_density = 0.7
	env.fog_depth_begin = 22.0
	env.fog_depth_end = 70.0
	env.fog_sky_affect = 0.4
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.0
	env.glow_hdr_scale = 1.5
	env.glow_intensity = 0.6
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(env_root, we)
	var amb := Node3D.new()
	amb.name = "ForestAmbience"
	amb.set_script(load("res://components/forest_ambience.gd"))
	_add(env_root, amb)


# ------------------------------------------------------------------ tiện ích

func _group(parent: Node, n: String) -> Node3D:
	var g := Node3D.new()
	g.name = n
	_add(parent, g)
	return g


func _add(parent: Node, n: Node) -> void:
	parent.add_child(n)
	n.owner = _root
	_own(n)


## Node con dựng sẵn (không phải instance scene) cũng phải có owner để được lưu
func _own(n: Node) -> void:
	if n.scene_file_path != "":
		return
	for c in n.get_children():
		if c.owner == null:
			c.owner = _root
			_own(c)
