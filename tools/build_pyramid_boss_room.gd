extends SceneTree

## Builder sinh scene Phòng Đánh Boss Lăng Mộ Pharaoh: res://levels/desert/pyramid_boss_room.tscn
## Bố cục: Sân vuông 32m x 32m, bên trái (-X) là cổng vừa bước vào, bên phải (+X) là Ngôi Mộ Pharaoh.

const OUT_PATH := "res://levels/desert/pyramid_boss_room.tscn"
const TEX_PAVING := preload("res://assets/textures/desert/sandstone_paving_v3.png")

const S_LEVEL := preload("res://scripts/level.gd")
const S_HUD := preload("res://ui/jungle_hud.gd")
const S_PLAYER := preload("res://entities/player_3d/foxy_3d.tscn")
const S_KILL := preload("res://components/kill_zone.gd")
const S_BOSS := preload("res://entities/enemies/desert/sandstone_golem_boss.gd")
const S_CTRL := preload("res://levels/desert/pyramid_boss_room_controller.gd")
const S_BOSS_PORTAL := preload("res://components/pyramid_boss_portal.gd")

const PURPLE_GATE_SCENE := preload("res://entities/objects/desert/purple_ancient_gate.tscn")
const PORTAL_GOAL_SCENE := preload("res://entities/objects/desert/desert_portal_goal.tscn")
const PILLAR_SCENE := preload("res://entities/objects/desert/sandstone_pillar.tscn")
const STATUE_SCENE := preload("res://entities/objects/desert/pyramid_statue.tscn")
const TORCH_SCENE := preload("res://entities/objects/desert/pyramid_torch.tscn")
const BRAZIER_SCENE := preload("res://entities/objects/desert/desert_brazier.tscn")
const GOLD_CHEST_SCENE := preload("res://entities/objects/chests/gold_chest.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _make_stone_mat(tint: Color, tri_scale: float = 0.25, roughness: float = 0.86) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = TEX_PAVING
	m.roughness = roughness
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3.ONE * tri_scale
	return m


func _make_gold_mat(emissive: float = 0.15) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.96, 0.76, 0.24)
	m.metallic = 0.85
	m.roughness = 0.25
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = Color(0.95, 0.72, 0.20)
		m.emission_energy_multiplier = emissive
	return m


func _make_glow_mat(col: Color, energy: float = 2.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color.a = alpha
	return m


func _add_mesh_box(parent: Node, n: String, pos: Vector3, size: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _add_static_box(parent: Node, n: String, pos: Vector3, size: Vector3, mat: Material = null, with_visual: bool = true) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = n
	sb.position = pos
	parent.add_child(sb)

	if with_visual and mat != null:
		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
		mi.material_override = mat
		sb.add_child(mi)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	return sb


func _set_owner_rec(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		if c.owner == null:
			c.owner = owner_node
		_set_owner_rec(c, owner_node)


func _run() -> void:
	var root := Node3D.new()
	root.name = "PyramidBossRoom"
	root.set_script(S_LEVEL)

	# -----------------------------------------------------------------
	# 1. Environment & Ánh sáng hầm mộ ấm áp (tương thích GL Compatibility)
	# -----------------------------------------------------------------
	var env_grp := Node3D.new()
	env_grp.name = "Environment"
	root.add_child(env_grp)

	var sun := DirectionalLight3D.new()
	sun.name = "TombSunLight"
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_color = Color(1.0, 0.88, 0.68)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 75.0
	env_grp.add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "TombFillLight"
	fill.rotation_degrees = Vector3(-38.0, 140.0, 0.0)
	fill.light_color = Color(0.88, 0.72, 0.54)
	fill.light_energy = 0.35
	fill.shadow_enabled = false
	env_grp.add_child(fill)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.06, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.48, 0.32)
	env.ambient_light_energy = 0.72
	env.fog_enabled = true
	env.fog_light_color = Color(0.20, 0.14, 0.08)
	env.fog_density = 0.006
	env.glow_enabled = true
	env.glow_intensity = 0.45

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	env_grp.add_child(we)

	# -----------------------------------------------------------------
	# 2. Kiến trúc Sân Đấu Hình Vuông 32m x 32m (x, z in [-16, +16])
	# -----------------------------------------------------------------
	var arch := Node3D.new()
	arch.name = "Architecture"
	root.add_child(arch)

	var mat_floor := _make_stone_mat(Color(0.84, 0.70, 0.48), 0.24, 0.88)
	var mat_carpet := _make_stone_mat(Color(0.62, 0.26, 0.18), 0.32, 0.82)
	var mat_wall := _make_stone_mat(Color(0.76, 0.60, 0.39), 0.20, 0.86)
	var mat_trim := _make_stone_mat(Color(0.88, 0.74, 0.50), 0.25, 0.82)
	var mat_dark := _make_stone_mat(Color(0.55, 0.42, 0.27), 0.25, 0.90)
	var mat_gold := _make_gold_mat(0.18)
	var mat_void := StandardMaterial3D.new()
	mat_void.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_void.albedo_color = Color(0.02, 0.015, 0.015)

	# Sàn đá chính 32m x 32m (mặt đi ở y = 0.0)
	_add_static_box(arch, "ArenaFloor", Vector3(0.0, -0.5, 0.0), Vector3(32.0, 1.0, 32.0), mat_floor)

	# Thảm đá dẫn từ cổng Trái tới bệ mộ Phải & vòng tròn nghi lễ giữa sân
	_add_mesh_box(arch, "CeremonialRunner", Vector3(-3.0, 0.015, 0.0), Vector3(22.0, 0.03, 4.4), mat_carpet)
	_add_mesh_box(arch, "RunnerBorderN", Vector3(-3.0, 0.018, -2.35), Vector3(22.0, 0.035, 0.3), mat_gold)
	_add_mesh_box(arch, "RunnerBorderS", Vector3(-3.0, 0.018, 2.35), Vector3(22.0, 0.035, 0.3), mat_gold)

	var ring_center := MeshInstance3D.new()
	ring_center.name = "ArenaMedallion"
	var cyl_m := CylinderMesh.new()
	cyl_m.top_radius = 5.4
	cyl_m.bottom_radius = 5.6
	cyl_m.height = 0.04
	cyl_m.radial_segments = 24
	ring_center.mesh = cyl_m
	ring_center.material_override = mat_dark
	ring_center.position = Vector3(-1.0, 0.02, 0.0)
	arch.add_child(ring_center)

	var ring_gold := MeshInstance3D.new()
	ring_gold.name = "ArenaMedallionRim"
	var torus_m := TorusMesh.new()
	torus_m.inner_radius = 4.6
	torus_m.outer_radius = 5.1
	torus_m.rings = 28
	torus_m.ring_segments = 6
	ring_gold.mesh = torus_m
	ring_gold.material_override = mat_gold
	ring_gold.position = Vector3(-1.0, 0.05, 0.0)
	ring_gold.scale = Vector3(1.0, 0.12, 1.0)
	arch.add_child(ring_gold)

	# Tường Bắc (z = -16.6, cao 10m) & Tường Đông (x = +16.6, cao 10m)
	_add_static_box(arch, "WallNorth", Vector3(0.0, 5.0, -16.6), Vector3(34.4, 10.0, 1.2), mat_wall)
	_add_static_box(arch, "WallEast", Vector3(16.6, 5.0, 0.0), Vector3(1.2, 10.0, 34.4), mat_wall)

	# Tường Tây (-X, x = -16.6) chừa cửa vào rộng 5.6m ở chính giữa z in [-2.8, +2.8]
	_add_static_box(arch, "WallWestNorth", Vector3(-16.6, 5.0, -9.7), Vector3(1.2, 10.0, 13.8), mat_wall)
	_add_static_box(arch, "WallWestSouth", Vector3(-16.6, 5.0, 9.7), Vector3(1.2, 10.0, 13.8), mat_wall)
	_add_static_box(arch, "WallWestLintel", Vector3(-16.6, 7.6, 0.0), Vector3(1.2, 4.8, 6.0), mat_wall)
	_add_mesh_box(arch, "WestDoorBackdrop", Vector3(-17.4, 2.8, 0.0), Vector3(0.3, 5.8, 6.2), mat_void)

	# Tường Nam (+Z): thành thấp 1.6m (<= 2.0m chuẩn camera CLAUDE.md) + collider vô hình cao 8m chặn rơi
	_add_static_box(arch, "WallSouthLowRim", Vector3(0.0, 0.8, 16.6), Vector3(34.4, 1.6, 1.2), mat_trim)
	_add_mesh_box(arch, "WallSouthGoldTrim", Vector3(0.0, 1.65, 16.6), Vector3(34.5, 0.12, 1.26), mat_gold)
	_add_static_box(arch, "WallSouthInvisibleClip", Vector3(0.0, 4.8, 16.6), Vector3(34.4, 8.0, 1.2), null, false)

	# Đường phào chỉ vàng & trụ áp tường tạo chiều sâu kiến trúc Ai Cập trên tường Bắc & Đông
	_add_mesh_box(arch, "WallNorthFrieze", Vector3(0.0, 6.8, -15.9), Vector3(31.8, 0.45, 0.25), mat_gold)
	_add_mesh_box(arch, "WallEastFrieze", Vector3(15.9, 6.8, 0.0), Vector3(0.25, 0.45, 31.8), mat_gold)
	for px in [-10.0, -3.5, 3.5, 10.0]:
		_add_mesh_box(arch, "PilasterN_%s" % str(px), Vector3(px, 4.8, -15.85), Vector3(1.2, 9.6, 0.55), mat_trim)
	for pz in [-10.0, -4.5, 4.5, 10.0]:
		_add_mesh_box(arch, "PilasterE_%s" % str(pz), Vector3(15.85, 4.8, pz), Vector3(0.55, 9.6, 1.2), mat_trim)

	# Bệ Ngôi Mộ Pharaoh ở phía Đông (+X, tâm x = 11.5)
	_add_static_box(arch, "TombDaisTier1", Vector3(11.6, 0.15, 0.0), Vector3(7.4, 0.30, 10.4), mat_trim)
	_add_static_box(arch, "TombDaisTier2", Vector3(11.9, 0.425, 0.0), Vector3(6.4, 0.25, 8.8), mat_dark)
	_add_mesh_box(arch, "TombDaisTrim1", Vector3(7.9, 0.31, 0.0), Vector3(0.18, 0.06, 10.45), mat_gold)
	_add_mesh_box(arch, "TombDaisTrim2", Vector3(8.7, 0.56, 0.0), Vector3(0.18, 0.06, 8.85), mat_gold)

	# Cổng cổ đại bên trái (-X) vừa bước vào + Cửa phong ấn khóa đấu trường khi mở mộ
	var entry_arch := PURPLE_GATE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	entry_arch.name = "EntranceArch"
	entry_arch.position = Vector3(-15.7, 0.0, 0.0)
	entry_arch.rotation.y = PI * 0.5
	arch.add_child(entry_arch)

	var seal_mat := _make_glow_mat(Color(0.95, 0.62, 0.18, 0.72), 1.8, 0.72)
	var seal_gate := _add_static_box(arch, "EntranceSealGate", Vector3(-15.2, 2.5, 0.0), Vector3(0.45, 5.0, 4.8), seal_mat)
	seal_gate.visible = false

	# Trang trí cột, tượng Pharaoh, đuốc và chậu lửa
	var decor := Node3D.new()
	decor.name = "Decor"
	root.add_child(decor)

	for p_pos in [
		["CornerPillar_NW", Vector3(-13.2, 0.0, -13.2)],
		["CornerPillar_NE", Vector3(13.2, 0.0, -13.2)],
		["CornerPillar_SW", Vector3(-13.2, 0.0, 12.8)],
		["CornerPillar_SE", Vector3(13.2, 0.0, 12.8)],
	]:
		var pil := PILLAR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		pil.name = p_pos[0]
		pil.position = p_pos[1]
		pil.scale = Vector3(1.15, 1.35, 1.15)
		decor.add_child(pil)

	for st_spec in [
		["Statue_TombN", Vector3(8.5, 0.0, -7.2), -PI * 0.5],
		["Statue_TombS", Vector3(8.5, 0.0, 7.2), -PI * 0.5],
		["Statue_NorthWallW", Vector3(-4.5, 0.0, -13.6), 0.0],
		["Statue_NorthWallE", Vector3(4.5, 0.0, -13.6), 0.0],
	]:
		var st := STATUE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		st.name = st_spec[0]
		st.position = st_spec[1]
		st.rotation.y = float(st_spec[2])
		decor.add_child(st)

	for t_spec in [
		["Torch_GateN", Vector3(-14.2, 0.0, -3.5)],
		["Torch_GateS", Vector3(-14.2, 0.0, 3.5)],
		["Torch_HallN", Vector3(-3.5, 0.0, -13.8)],
		["Torch_HallE", Vector3(3.5, 0.0, -13.8)],
		["Torch_TombN", Vector3(7.4, 0.0, -4.4)],
		["Torch_TombS", Vector3(7.4, 0.0, 4.4)],
	]:
		var tr := TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		tr.name = t_spec[0]
		tr.position = t_spec[1]
		decor.add_child(tr)

	for bz_spec in [
		["Brazier_TombN", Vector3(9.6, 0.55, -3.4)],
		["Brazier_TombS", Vector3(9.6, 0.55, 3.4)],
	]:
		var bz := BRAZIER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		bz.name = bz_spec[0]
		bz.position = bz_spec[1]
		decor.add_child(bz)

	# Ánh sáng điểm ấm quanh cổng & ngôi mộ
	for l_spec in [
		["Light_Entrance", Vector3(-12.5, 3.8, 0.0), Color(0.55, 0.78, 1.0), 1.8, 12.0],
		["Light_Center", Vector3(0.0, 5.8, 0.0), Color(1.0, 0.80, 0.45), 2.4, 22.0],
		["Light_TombAmbient", Vector3(10.5, 4.2, 0.0), Color(1.0, 0.68, 0.25), 2.6, 15.0],
	]:
		var l := OmniLight3D.new()
		l.name = l_spec[0]
		l.position = l_spec[1]
		l.light_color = l_spec[2]
		l.light_energy = float(l_spec[3])
		l.omni_range = float(l_spec[4])
		decor.add_child(l)

	# -----------------------------------------------------------------
	# 3. Ngôi Mộ Pharaoh Có Nắp Trượt Mở (BossSarcophagus) & Vùng Kích Hoạt
	# -----------------------------------------------------------------
	var tomb := Node3D.new()
	tomb.name = "BossSarcophagus"
	tomb.position = Vector3(11.6, 0.55, 0.0)
	root.add_child(tomb)

	var sarc_base := StaticBody3D.new()
	sarc_base.name = "SarcophagusBase"
	tomb.add_child(sarc_base)

	var mat_sarc := _make_stone_mat(Color(0.68, 0.52, 0.30), 0.35, 0.80)
	var mat_sarc_core := _make_glow_mat(Color(1.0, 0.62, 0.16), 2.4)

	# 4 thành hòm quan tài tạo lòng rỗng ở giữa + đế đáy + collider bao gọn hòm
	_add_mesh_box(sarc_base, "WallN", Vector3(0.0, 0.58, -0.92), Vector3(3.8, 1.16, 0.28), mat_sarc)
	_add_mesh_box(sarc_base, "WallS", Vector3(0.0, 0.58, 0.92), Vector3(3.8, 1.16, 0.28), mat_sarc)
	_add_mesh_box(sarc_base, "WallE", Vector3(1.74, 0.58, 0.0), Vector3(0.32, 1.16, 2.12), mat_sarc)
	_add_mesh_box(sarc_base, "WallW", Vector3(-1.74, 0.58, 0.0), Vector3(0.32, 1.16, 2.12), mat_sarc)
	_add_mesh_box(sarc_base, "BaseRimGold", Vector3(0.0, 0.08, 0.0), Vector3(4.05, 0.16, 2.35), mat_gold)
	_add_mesh_box(sarc_base, "InnerGlowCore", Vector3(0.0, 0.22, 0.0), Vector3(3.15, 0.12, 1.48), mat_sarc_core)

	var sarc_col := CollisionShape3D.new()
	sarc_col.name = "CollisionShape3D"
	var sarc_box := BoxShape3D.new()
	sarc_box.size = Vector3(3.85, 1.25, 2.15)
	sarc_col.shape = sarc_box
	sarc_col.position = Vector3(0.0, 0.625, 0.0)
	sarc_base.add_child(sarc_col)

	# Nắp quan tài chạm khắc vàng tách riêng để controller nhấc & trượt bật mở
	var sarc_lid := Node3D.new()
	sarc_lid.name = "SarcophagusLid"
	sarc_lid.position = Vector3(0.0, 1.16, 0.0)
	tomb.add_child(sarc_lid)

	_add_mesh_box(sarc_lid, "LidSlab", Vector3(0.0, 0.18, 0.0), Vector3(3.96, 0.36, 2.24), mat_trim)
	_add_mesh_box(sarc_lid, "LidCrownSpine", Vector3(0.0, 0.42, 0.0), Vector3(3.40, 0.16, 0.85), mat_gold)
	_add_mesh_box(sarc_lid, "LidRuneSeal", Vector3(-0.75, 0.52, 0.0), Vector3(0.95, 0.08, 0.95), mat_sarc_core)
	for gz in [-0.72, 0.72]:
		_add_mesh_box(sarc_lid, "LidTrim_%s" % str(gz), Vector3(0.0, 0.38, gz), Vector3(3.75, 0.08, 0.14), mat_gold)

	var tomb_light := OmniLight3D.new()
	tomb_light.name = "TombGlowLight"
	tomb_light.position = Vector3(-0.3, 1.45, 0.0)
	tomb_light.light_color = Color(1.0, 0.74, 0.28)
	tomb_light.light_energy = 1.1
	tomb_light.omni_range = 11.0
	tomb.add_child(tomb_light)

	var sw_mesh := MeshInstance3D.new()
	sw_mesh.name = "TombShockwaveRing"
	var sw_torus := TorusMesh.new()
	sw_torus.inner_radius = 0.75
	sw_torus.outer_radius = 1.0
	sw_torus.rings = 28
	sw_torus.ring_segments = 4
	sw_mesh.mesh = sw_torus
	sw_mesh.material_override = _make_glow_mat(Color(1.0, 0.68, 0.18, 0.9), 2.5, 0.9)
	sw_mesh.position = Vector3(0.0, 0.12, 0.0)
	sw_mesh.scale = Vector3(0.5, 0.2, 0.5)
	sw_mesh.visible = false
	tomb.add_child(sw_mesh)

	# Vùng Trigger khi Foxy tiến lại gần nửa phải sân đấu (x >= 1.5)
	var trigger := Area3D.new()
	trigger.name = "TombTriggerZone"
	trigger.position = Vector3(7.0, 1.8, 0.0)
	trigger.collision_layer = 0
	trigger.collision_mask = 3
	root.add_child(trigger)

	var t_cs := CollisionShape3D.new()
	t_cs.name = "CollisionShape3D"
	var t_box := BoxShape3D.new()
	t_box.size = Vector3(11.0, 3.8, 22.0)
	t_cs.shape = t_box
	trigger.add_child(t_cs)

	# -----------------------------------------------------------------
	# 4. Gameplay: Boss, Victory Chest, Return Portal, SpawnPoint, Player, HUD, KillZone
	# -----------------------------------------------------------------
	var gp := Node3D.new()
	gp.name = "Gameplay"
	root.add_child(gp)

	var boss: CharacterBody3D = S_BOSS.new()
	boss.name = "SandstoneGolemBoss"
	boss.position = Vector3(11.6, 0.2, 0.0)
	boss.rotation.y = -PI * 0.5
	gp.add_child(boss)

	var chest := GOLD_CHEST_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	chest.name = "BossVictoryChest"
	chest.position = Vector3(10.6, 0.55, -3.1)
	chest.rotation.y = -PI * 0.5
	chest.set("amber", 100)
	chest.set("heal", true)
	chest.set("label_text", "Kho Báu Pharaoh")
	gp.add_child(chest)

	var ret_portal := PORTAL_GOAL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Area3D
	ret_portal.name = "ReturnPortal"
	ret_portal.position = Vector3(-14.2, 0.0, 0.0)
	ret_portal.rotation.y = PI * 0.5
	ret_portal.set_script(S_BOSS_PORTAL)
	ret_portal.set("start_active", false)
	ret_portal.set("target_scene_path", "res://levels/desert/desert_region_v3.tscn")
	ret_portal.set("transition_message", "Rời Lăng Mộ trở về Sa Mạc...")
	gp.add_child(ret_portal)

	var kz: Area3D = S_KILL.new()
	kz.name = "KillZone"
	kz.position = Vector3(0.0, -8.0, 0.0)
	gp.add_child(kz)
	var kz_cs := CollisionShape3D.new()
	kz_cs.name = "CollisionShape3D"
	var kz_box := BoxShape3D.new()
	kz_box.size = Vector3(80.0, 4.0, 80.0)
	kz_cs.shape = kz_box
	kz.add_child(kz_cs)

	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = Vector3(-11.5, 0.25, 0.0)
	gp.add_child(spawn)

	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(S_HUD)
	root.add_child(hud)

	var player := S_PLAYER.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as CharacterBody3D
	player.name = "Player"
	player.position = spawn.position
	player.set("max_health", 20)
	root.add_child(player)

	root.set("player", player)
	root.set("spawn_point", spawn)

	# Controller điều phối toàn bộ trình tự phòng Boss
	var ctrl: Node3D = S_CTRL.new()
	ctrl.name = "PyramidBossRoomController"
	root.add_child(ctrl)
	ctrl.set("tomb_trigger_path", ctrl.get_path_to(trigger))
	ctrl.set("sarcophagus_base_path", ctrl.get_path_to(sarc_base))
	ctrl.set("sarcophagus_lid_path", ctrl.get_path_to(sarc_lid))
	ctrl.set("tomb_glow_light_path", ctrl.get_path_to(tomb_light))
	ctrl.set("tomb_shockwave_path", ctrl.get_path_to(sw_mesh))
	ctrl.set("boss_path", ctrl.get_path_to(boss))
	ctrl.set("entrance_seal_path", ctrl.get_path_to(seal_gate))
	ctrl.set("victory_chest_path", ctrl.get_path_to(chest))
	ctrl.set("return_portal_path", ctrl.get_path_to(ret_portal))

	# Đảm bảo toàn bộ cây node thuộc owner = root để PackedScene lưu đầy đủ
	# Lưu ý giữ nguyên subscene internal children đối với các node đã instance từ PackedScene nếu scene_file_path != ""
	_assign_owners(root, root)

	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err == OK:
		err = ResourceSaver.save(packed, OUT_PATH)
	root.free()

	if err != OK:
		push_error("Lưu %s thất bại: %s" % [OUT_PATH, error_string(err)])
		quit(1)
		return

	print("✓ Đã tạo scene Phòng Boss Lăng Mộ Pharaoh: %s" % OUT_PATH)
	quit(0)


func _assign_owners(node: Node, root_owner: Node) -> void:
	for c in node.get_children():
		c.owner = root_owner
		if c.scene_file_path.is_empty():
			_assign_owners(c, root_owner)
