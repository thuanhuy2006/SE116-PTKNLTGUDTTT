extends SceneTree

## Builder sinh scene Phòng Đánh Boss Lăng Mộ Pharaoh: res://levels/desert/pyramid_boss_room.tscn
## Bố cục: Sân chữ nhật 50m x 40m (kéo dài +25% về hướng Đông), bên trái (-X) là cổng vừa bước vào, bên phải (+X) là Ngôi Mộ Pharaoh.

const OUT_PATH := "res://levels/desert/pyramid_boss_room.tscn"
const TEX_PAVING := preload("res://assets/textures/desert/sandstone_paving_v3.png")
const TEX_BRICK_ALBEDO := preload("res://assets/textures/desert/bricks_084_albedo.png")
const TEX_BRICK_NORMAL := preload("res://assets/textures/desert/bricks_084_normal.png")
const TEX_BRICK_ROUGH := preload("res://assets/textures/desert/bricks_084_roughness.png")
const TEX_CRACKED := preload("res://assets/textures/desert/dirt_cracked_v3.png")

const S_LEVEL_PATH := "res://scripts/level.gd"
const HUD_SCENE := preload("res://ui/hud/game_hud.tscn")
const S_HUD_HOST := preload("res://ui/hud/hud_host.gd")
const S_PLAYER_PATH := "res://entities/player_3d/foxy_3d.tscn"
const S_KILL_PATH := "res://components/kill_zone.gd"
const S_BOSS_PATH := "res://entities/enemies/desert/pharaoh_mummy_boss.gd"
const S_CTRL_PATH := "res://levels/desert/pyramid_boss_room_controller.gd"
const S_BOSS_PORTAL_PATH := "res://components/pyramid_boss_portal.gd"

const PURPLE_GATE_SCENE := preload("res://entities/objects/desert/purple_ancient_gate.tscn")
const STATUE_SCENE := preload("res://entities/objects/desert/pyramid_statue.tscn")
const TORCH_SCENE := preload("res://entities/objects/desert/pyramid_torch.tscn")
const BRAZIER_SCENE := preload("res://entities/objects/desert/desert_brazier.tscn")
const GOLD_CHEST_PATH := "res://entities/objects/chests/gold_chest.tscn"
const GOLD_CHEST_VISUAL_SCENE := preload("res://assets/models/chests/gold_chest_visual.tscn")
const S_VAULT_CHEST_REWARD_PATH := "res://components/puzzle/boss_vault_chest_reward.gd"
const COVER_PILLAR_SCENE := preload("res://entities/objects/desert/pyramid_cover_pillar.tscn")
const ANUBIS_STATUE_SCENE := preload("res://entities/objects/desert/desert_anubis_statue.tscn")
const HIEROGLYPH_STELE_SCENE := preload("res://entities/objects/desert/desert_hieroglyph_stele.tscn")
const POTTERY_GROUP_SCENE := preload("res://entities/objects/desert/desert_pottery_group.tscn")
const RUIN_RELIEF_SCENE := preload("res://entities/objects/desert/desert_ruin_relief.tscn")
const WAYMARKER_BANNER_SCENE := preload("res://entities/objects/desert/desert_waymarker_banner.tscn")
const WEAPON_RACK_SCENE := preload("res://entities/objects/desert/arena_weapon_rack.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _make_stone_mat(
	tint: Color,
	tri_scale: float = 0.25,
	roughness: float = 0.86,
	world_triplanar: bool = false,
	albedo_tex: Texture2D = TEX_PAVING,
	with_normal: bool = false,
	normal_strength: float = 0.9,
	with_cracks: bool = false,
	with_rough_tex: bool = false
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = albedo_tex
	m.roughness = roughness
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world_triplanar
	m.uv1_scale = Vector3.ONE * tri_scale
	if with_normal:
		m.normal_enabled = true
		m.normal_texture = TEX_BRICK_NORMAL
		m.normal_scale = normal_strength
	if with_rough_tex:
		m.roughness_texture = TEX_BRICK_ROUGH
	if with_cracks:
		m.detail_enabled = true
		m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		m.detail_albedo = TEX_CRACKED
	return m


func _make_gold_mat(emissive: float = 0.10, aged: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.84, 0.65, 0.22) if aged else Color(0.96, 0.76, 0.24)
	m.metallic = 0.72 if aged else 0.85
	m.roughness = 0.42 if aged else 0.25
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = Color(0.92, 0.66, 0.18)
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


func _add_mesh_box(
	parent: Node,
	n: String,
	pos: Vector3,
	size: Vector3,
	mat: Material,
	rot := Vector3.ZERO,
	cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = cast_shadow
	parent.add_child(mi)
	return mi


func _add_static_box(
	parent: Node,
	n: String,
	pos: Vector3,
	size: Vector3,
	mat: Material = null,
	with_visual: bool = true,
	cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> StaticBody3D:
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
		mi.cast_shadow = cast_shadow
		sb.add_child(mi)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	return sb


func _add_boss_door(
	parent: Node,
	door_name: String,
	pos: Vector3,
	mat_bronze: Material,
	mat_gold: Material,
	mat_trim: Material,
	center_dir: float
) -> StaticBody3D:
	var door_size := Vector3(0.55, 5.2, 2.80)
	var door := _add_static_box(parent, door_name, pos, door_size, mat_bronze)
	# Viền vàng, khung dọc tiếp giáp giữa 2 cánh & phù điêu nổi bật trên cánh cửa đồng cổ
	_add_mesh_box(door, "GoldFrameTop", Vector3(0.0, 2.48, 0.0), Vector3(0.64, 0.24, 2.82), mat_gold)
	_add_mesh_box(door, "GoldFrameMid", Vector3(0.0, 0.0, 0.0), Vector3(0.66, 0.26, 2.74), mat_gold)
	_add_mesh_box(door, "GoldCenterSeam", Vector3(0.0, 0.0, center_dir * 1.32), Vector3(0.68, 5.08, 0.18), mat_gold)
	_add_mesh_box(door, "StonePanelInset", Vector3(0.0, 0.0, 0.0), Vector3(0.60, 4.30, 2.15), mat_trim)
	return door


func _add_north_boss_door(
	parent: Node,
	door_name: String,
	pos: Vector3,
	mat_bronze: Material,
	mat_gold: Material,
	mat_trim: Material,
	center_dir: float
) -> StaticBody3D:
	var door_size := Vector3(2.84, 5.2, 0.55)
	var door := _add_static_box(parent, door_name, pos, door_size, mat_bronze)
	_add_mesh_box(door, "GoldFrameTop", Vector3(0.0, 2.48, 0.0), Vector3(2.82, 0.24, 0.64), mat_gold)
	_add_mesh_box(door, "GoldFrameMid", Vector3(0.0, 0.0, 0.0), Vector3(2.74, 0.26, 0.66), mat_gold)
	_add_mesh_box(door, "GoldCenterSeam", Vector3(center_dir * 1.32, 0.0, 0.0), Vector3(0.18, 5.08, 0.68), mat_gold)
	_add_mesh_box(door, "StonePanelInset", Vector3(0.0, 0.0, 0.0), Vector3(2.15, 4.30, 0.60), mat_trim)
	return door


func _add_wall_column(
	parent: Node,
	col_name: String,
	pos: Vector3,
	height: float,
	mat_trim: Material,
	mat_wall: Material,
	mat_gold: Material,
	footprint: Vector2 = Vector2(1.4, 1.4)
) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = col_name
	sb.position = pos
	parent.add_child(sb)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(footprint.x, height, footprint.y)
	cs.shape = shape
	cs.position = Vector3(0.0, height * 0.5, 0.0)
	sb.add_child(cs)

	_add_mesh_box(sb, "BasePlinth", Vector3(0.0, 0.375, 0.0), Vector3(footprint.x + 0.35, 0.75, footprint.y + 0.35), mat_trim)
	_add_mesh_box(sb, "Shaft", Vector3(0.0, height * 0.5, 0.0), Vector3(footprint.x, height - 1.5, footprint.y), mat_wall)
	_add_mesh_box(sb, "GoldBandLow", Vector3(0.0, 0.85, 0.0), Vector3(footprint.x + 0.14, 0.16, footprint.y + 0.14), mat_gold)
	_add_mesh_box(sb, "GoldBandHigh", Vector3(0.0, height - 0.90, 0.0), Vector3(footprint.x + 0.14, 0.16, footprint.y + 0.14), mat_gold)
	_add_mesh_box(sb, "Capital", Vector3(0.0, height - 0.375, 0.0), Vector3(footprint.x + 0.42, 0.75, footprint.y + 0.42), mat_trim)
	return sb


func _add_south_wall_pier(
	parent: Node,
	pier_name: String,
	pos: Vector3,
	mat_trim: Material,
	mat_wall: Material,
	mat_gold: Material
) -> StaticBody3D:
	var pier_h := 2.85
	var sb := StaticBody3D.new()
	sb.name = pier_name
	sb.position = pos
	parent.add_child(sb)

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.55, pier_h, 1.55)
	cs.shape = shape
	cs.position = Vector3(0.0, pier_h * 0.5, 0.0)
	sb.add_child(cs)

	_add_mesh_box(sb, "PierBody", Vector3(0.0, pier_h * 0.5, 0.0), Vector3(1.55, pier_h, 1.55), mat_wall)
	_add_mesh_box(sb, "PierCap", Vector3(0.0, pier_h - 0.18, 0.0), Vector3(1.72, 0.24, 1.72), mat_trim)
	_add_mesh_box(sb, "PierGoldTrim", Vector3(0.0, pier_h - 0.01, 0.0), Vector3(1.66, 0.14, 1.66), mat_gold)
	return sb


func _set_owner_rec(node: Node, owner_node: Node) -> void:
	for c in node.get_children():
		if c.owner == null:
			c.owner = owner_node
		_set_owner_rec(c, owner_node)


func _run() -> void:
	var root := Node3D.new()
	root.name = "PyramidBossRoom"
	root.set_script(load(S_LEVEL_PATH))

	# -----------------------------------------------------------------
	# 1. Environment & Ánh sáng hầm mộ tối trầm ánh lửa đuốc (GL Compatibility)
	# -----------------------------------------------------------------
	var env_grp := Node3D.new()
	env_grp.name = "Environment"
	root.add_child(env_grp)

	var sun := DirectionalLight3D.new()
	sun.name = "TombSunLight"
	sun.rotation_degrees = Vector3(-68.0, -25.0, 0.0)
	sun.light_color = Color(0.84, 0.65, 0.44)
	sun.light_energy = 0.50
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.55
	# 2 tầng bóng, 60 m – camera trận boss cách Foxy ~28 m (4 tầng / 100 m tốn gấp đôi draw call)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	env_grp.add_child(sun)

	# KHÔNG thêm đèn trời thứ hai: vật liệu nào cũng phải dịch lại shader (web máy tính vào phòng chậm thêm ~13 s) – ánh sáng
	# phụ nằm trong ambient_light_energy

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.02, 0.015)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.38, 0.28, 0.18)
	env.ambient_light_energy = 0.95
	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.07, 0.04)
	# sương theo độ sâu + trời đen: cùng kiểu với các màn khác → vật liệu đã dịch ở màn trước dùng lại được
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 0.56
	env.fog_depth_curve = 0.5
	env.fog_depth_begin = 0.0
	env.fog_depth_end = 120.0
	var black := ProceduralSkyMaterial.new()
	for k in ["sky_top_color", "sky_horizon_color", "ground_bottom_color", "ground_horizon_color"]:
		black.set(k, Color.BLACK)
	black.sun_angle_max = 0.0
	black.energy_multiplier = 0.0
	env.sky = Sky.new()
	env.sky.sky_material = black
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_bloom = 0.18

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	env_grp.add_child(we)

	# -----------------------------------------------------------------
	# 2. Kiến trúc Sân Đấu Hình Vuông 40m x 40m, Tường Nam thật & Vực Chìm
	# -----------------------------------------------------------------
	var arch := Node3D.new()
	arch.name = "Architecture"
	root.add_child(arch)

	# Vật liệu đá gạch cổ hơi cũ nứt theo không gian thế giới
	var mat_floor := _make_stone_mat(Color(0.78, 0.64, 0.45), 0.24, 0.90, false, TEX_PAVING, true, 0.65, true)
	var mat_carpet := _make_stone_mat(Color(0.52, 0.21, 0.14), 0.32, 0.88, false, TEX_PAVING, false, 0.0, true)
	var mat_wall := _make_stone_mat(Color(0.74, 0.60, 0.42), 0.22, 0.92, true, TEX_BRICK_ALBEDO, true, 1.25, true, true)
	var mat_trim := _make_stone_mat(Color(0.82, 0.68, 0.48), 0.24, 0.88, true, TEX_BRICK_ALBEDO, true, 0.90, false, true)
	var mat_dark := _make_stone_mat(Color(0.42, 0.32, 0.22), 0.22, 0.94, true, TEX_BRICK_ALBEDO, true, 0.85, false)
	var mat_chasm_stone := _make_stone_mat(Color(0.28, 0.21, 0.14), 0.20, 0.96, true, TEX_BRICK_ALBEDO, true, 0.80, false)
	var mat_chasm_floor := _make_stone_mat(Color(0.18, 0.13, 0.09), 0.20, 0.96, false, TEX_PAVING, false, 0.0, true)
	var mat_crack := StandardMaterial3D.new()
	mat_crack.albedo_color = Color(0.18, 0.12, 0.07)
	mat_crack.roughness = 0.96
	var mat_gold := _make_gold_mat(0.10, true)
	var mat_door_bronze := _make_stone_mat(Color(0.28, 0.19, 0.12), 0.35, 0.68, false, TEX_PAVING, true, 0.7)
	var mat_door_gold := _make_gold_mat(0.30, false)
	var mat_void := StandardMaterial3D.new()
	mat_void.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_void.albedo_color = Color(0.015, 0.01, 0.01)

	# Sàn đá chính 50m x 40m (kéo dài +25% về hướng Đông: x in [-20, +30], mặt đi ở y = 0.0)
	_add_static_box(arch, "ArenaFloor", Vector3(5.0, -0.5, 0.0), Vector3(50.0, 1.0, 40.0), mat_floor)

	# Thảm đá nối sát mép cửa Trái (-20.0) tới bệ mộ Phải (+20.6) & vòng tròn nghi lễ
	_add_mesh_box(arch, "CeremonialRunner", Vector3(0.3, 0.015, 0.0), Vector3(40.6, 0.03, 5.0), mat_carpet)
	_add_mesh_box(arch, "RunnerBorderN", Vector3(0.3, 0.018, -2.65), Vector3(40.6, 0.035, 0.32), mat_gold)
	_add_mesh_box(arch, "RunnerBorderS", Vector3(0.3, 0.018, 2.65), Vector3(40.6, 0.035, 0.32), mat_gold)

	var ring_center := MeshInstance3D.new()
	ring_center.name = "ArenaMedallion"
	var cyl_m := CylinderMesh.new()
	cyl_m.top_radius = 6.75
	cyl_m.bottom_radius = 7.0
	cyl_m.height = 0.04
	cyl_m.radial_segments = 24
	ring_center.mesh = cyl_m
	ring_center.material_override = mat_dark
	ring_center.position = Vector3(4.0, 0.02, 0.0)
	arch.add_child(ring_center)

	var ring_gold := MeshInstance3D.new()
	ring_gold.name = "ArenaMedallionRim"
	var torus_m := TorusMesh.new()
	torus_m.inner_radius = 5.75
	torus_m.outer_radius = 6.35
	torus_m.rings = 28
	torus_m.ring_segments = 6
	ring_gold.mesh = torus_m
	ring_gold.material_override = mat_gold
	ring_gold.position = Vector3(4.0, 0.05, 0.0)
	ring_gold.scale = Vector3(1.0, 0.12, 1.0)
	arch.add_child(ring_gold)

	# Tường Bắc (z = -21.0, mở lối đi rộng 6.0m ở x in [2, 8], y in [0, 5.8] dẫn vào Phòng Kho Báu Phía Bắc)
	_add_static_box(arch, "WallNorthWest", Vector3(-10.0, 4.5, -21.0), Vector3(24.0, 9.0, 2.0), mat_wall)
	_add_static_box(arch, "WallNorthUpper", Vector3(-10.0, 16.5, -21.0), Vector3(24.0, 15.0, 2.0), mat_wall, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_static_box(arch, "WallNorthEast", Vector3(20.0, 4.5, -21.0), Vector3(24.0, 9.0, 2.0), mat_wall)
	_add_static_box(arch, "WallNorthEastUpper", Vector3(20.0, 16.5, -21.0), Vector3(24.0, 15.0, 2.0), mat_wall, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_static_box(arch, "WallNorthLintel", Vector3(5.0, 7.4, -21.0), Vector3(6.0, 3.2, 2.0), mat_wall)
	_add_static_box(arch, "WallNorthLintelUpper", Vector3(5.0, 16.5, -21.0), Vector3(6.0, 15.0, 2.0), mat_wall, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Cổng Bắc & Cửa Đôi Khóa (đóng kín trước & trong trận Boss, mở khi hạ Boss)
	var north_arch := PURPLE_GATE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	north_arch.name = "NorthVaultArch"
	north_arch.position = Vector3(5.0, 0.0, -20.6)
	north_arch.rotation.y = 0.0
	arch.add_child(north_arch)

	var north_doors_grp := Node3D.new()
	north_doors_grp.name = "NorthVaultDoubleDoors"
	north_doors_grp.position = Vector3(5.0, 0.0, -20.4)
	arch.add_child(north_doors_grp)
	var north_door_left := _add_north_boss_door(north_doors_grp, "NorthDoorLeft", Vector3(-1.40, 2.6, 0.0), mat_door_bronze, mat_door_gold, mat_trim, 1.0)
	var north_door_right := _add_north_boss_door(north_doors_grp, "NorthDoorRight", Vector3(1.40, 2.6, 0.0), mat_door_bronze, mat_door_gold, mat_trim, -1.0)

	# Phòng Kho Báu Phía Bắc mở rộng gấp đôi (lòng đi lại 24m x 24m, không trần để camera top-down nhìn thoáng)
	_add_static_box(arch, "NorthVaultFloor", Vector3(5.0, -0.5, -33.0), Vector3(26.0, 1.0, 26.0), mat_floor)
	_add_mesh_box(arch, "NorthVaultRunner", Vector3(5.0, 0.015, -28.0), Vector3(4.0, 0.03, 16.0), mat_carpet)
	_add_mesh_box(arch, "NorthVaultRunnerBorderW", Vector3(2.84, 0.018, -28.0), Vector3(0.32, 0.035, 16.0), mat_gold)
	_add_mesh_box(arch, "NorthVaultRunnerBorderE", Vector3(7.16, 0.018, -28.0), Vector3(0.32, 0.035, 16.0), mat_gold)
	_add_mesh_box(arch, "NorthVaultCrossRunnerW", Vector3(-1.4, 0.012, -29.5), Vector3(8.8, 0.024, 2.6), mat_dark)
	_add_mesh_box(arch, "NorthVaultCrossRunnerE", Vector3(11.4, 0.012, -29.5), Vector3(8.8, 0.024, 2.6), mat_dark)

	var vault_medallion := MeshInstance3D.new()
	vault_medallion.name = "NorthVaultMedallion"
	var vault_cyl := CylinderMesh.new()
	vault_cyl.top_radius = 3.5
	vault_cyl.bottom_radius = 3.65
	vault_cyl.height = 0.036
	vault_cyl.radial_segments = 24
	vault_medallion.mesh = vault_cyl
	vault_medallion.material_override = mat_dark
	vault_medallion.position = Vector3(5.0, 0.018, -29.5)
	arch.add_child(vault_medallion)

	var vault_medallion_rim := MeshInstance3D.new()
	vault_medallion_rim.name = "NorthVaultMedallionRim"
	var vault_torus := TorusMesh.new()
	vault_torus.inner_radius = 2.95
	vault_torus.outer_radius = 3.35
	vault_torus.rings = 24
	vault_torus.ring_segments = 6
	vault_medallion_rim.mesh = vault_torus
	vault_medallion_rim.material_override = mat_gold
	vault_medallion_rim.position = Vector3(5.0, 0.042, -29.5)
	vault_medallion_rim.scale = Vector3(1.0, 0.12, 1.0)
	arch.add_child(vault_medallion_rim)

	_add_static_box(arch, "NorthVaultDais", Vector3(5.0, 0.12, -39.0), Vector3(11.2, 0.24, 7.2), mat_trim)
	_add_mesh_box(arch, "NorthVaultDaisTrimS", Vector3(5.0, 0.25, -35.4), Vector3(11.26, 0.06, 0.18), mat_gold)
	_add_static_box(arch, "NorthVaultDaisTier2", Vector3(5.0, 0.36, -39.5), Vector3(6.8, 0.24, 4.6), mat_dark)
	_add_mesh_box(arch, "NorthVaultDaisTier2TrimS", Vector3(5.0, 0.49, -37.2), Vector3(6.86, 0.06, 0.18), mat_gold)

	_add_static_box(arch, "NorthVaultWallN", Vector3(5.0, 4.5, -45.0), Vector3(26.0, 9.0, 2.0), mat_wall)
	_add_static_box(arch, "NorthVaultWallNUpper", Vector3(5.0, 16.5, -45.0), Vector3(26.0, 15.0, 2.0), mat_wall, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_static_box(arch, "NorthVaultWallW", Vector3(-8.0, 4.5, -33.5), Vector3(2.0, 9.0, 25.0), mat_wall)
	_add_static_box(arch, "NorthVaultWallWUpper", Vector3(-8.0, 16.5, -33.5), Vector3(2.0, 15.0, 25.0), mat_wall, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_static_box(arch, "NorthVaultWallE", Vector3(18.0, 4.5, -33.5), Vector3(2.0, 9.0, 25.0), mat_wall)
	_add_static_box(arch, "NorthVaultWallEUpper", Vector3(18.0, 16.5, -33.5), Vector3(2.0, 15.0, 25.0), mat_wall, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Hệ cột ốp tường riêng cho Phòng Kho Báu Phía Bắc (tách khỏi Architecture/WallColumns)
	var vault_cols := Node3D.new()
	vault_cols.name = "NorthVaultColumns"
	arch.add_child(vault_cols)
	var vault_n_xs := [-6.2, 0.0, 10.0, 16.2]
	for vni in range(vault_n_xs.size()):
		_add_wall_column(vault_cols, "VaultCol_N%d" % vni, Vector3(float(vault_n_xs[vni]), 0.0, -43.3), 8.2, mat_trim, mat_wall, mat_gold)
	var vault_side_zs := [-22.6, -29.8, -36.8]
	for vsi in range(vault_side_zs.size()):
		_add_wall_column(vault_cols, "VaultCol_W%d" % vsi, Vector3(-6.3, 0.0, float(vault_side_zs[vsi])), 8.2, mat_trim, mat_wall, mat_gold)
		_add_wall_column(vault_cols, "VaultCol_E%d" % vsi, Vector3(16.3, 0.0, float(vault_side_zs[vsi])), 8.2, mat_trim, mat_wall, mat_gold)

	# Tường Đông (x = +31.0, kéo dài tới z = +46.6m, cao 24m + chân vách vực)

	_add_static_box(arch, "WallEast", Vector3(31.0, 4.5, 12.3), Vector3(2.0, 9.0, 68.6), mat_wall)
	_add_static_box(arch, "WallEastUpper", Vector3(31.0, 16.5, 12.3), Vector3(2.0, 15.0, 68.6), mat_wall, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_static_box(arch, "WallEastChasmSkirt", Vector3(31.0, -4.5, 33.3), Vector3(2.0, 9.0, 26.6), mat_chasm_stone)

	# Tường Tây (-X, x = -21.0) cao 24m chừa cửa vào rộng 6.0m (z in [-3, +3], y in [0, 5.8]) + chân vách vực
	_add_static_box(arch, "WallWestNorth", Vector3(-21.0, 4.5, -12.5), Vector3(2.0, 9.0, 19.0), mat_wall)
	_add_static_box(arch, "WallWestNorthUpper", Vector3(-21.0, 16.5, -12.5), Vector3(2.0, 15.0, 19.0), mat_wall, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_static_box(arch, "WallWestSouth", Vector3(-21.0, 4.5, 24.8), Vector3(2.0, 9.0, 43.6), mat_wall)
	_add_static_box(arch, "WallWestSouthUpper", Vector3(-21.0, 16.5, 24.8), Vector3(2.0, 15.0, 43.6), mat_wall, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_static_box(arch, "WallWestChasmSkirt", Vector3(-21.0, -4.5, 33.3), Vector3(2.0, 9.0, 26.6), mat_chasm_stone)
	_add_static_box(arch, "WallWestLintel", Vector3(-21.0, 7.4, 0.0), Vector3(2.0, 3.2, 6.0), mat_wall)
	_add_static_box(arch, "WallWestLintelUpper", Vector3(-21.0, 16.5, 0.0), Vector3(2.0, 15.0, 6.0), mat_wall, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Hành lang tối phía sau cửa Tây (x in [-24, -20]) chứa bức tường vô hình trở về Sa Mạc
	_add_static_box(arch, "WestDoorFloor", Vector3(-22.0, -0.5, 0.0), Vector3(4.0, 1.0, 6.6), mat_dark)
	_add_static_box(arch, "WestDoorSideN", Vector3(-22.0, 3.0, -3.2), Vector3(4.0, 6.0, 0.4), mat_wall)
	_add_static_box(arch, "WestDoorSideS", Vector3(-22.0, 3.0, 3.2), Vector3(4.0, 6.0, 0.4), mat_wall)
	_add_static_box(arch, "WestDoorCeiling", Vector3(-22.0, 6.2, 0.0), Vector3(4.0, 0.4, 6.6), mat_wall)
	_add_mesh_box(arch, "WestDoorBackdrop", Vector3(-23.8, 3.0, 0.0), Vector3(0.3, 6.0, 6.4), mat_void)

	# Tường Nam thật chia 5 đoạn 10m (cao 2.4m, dày 1.2m): chỉ làm mờ đúng đoạn đang che Foxy khi áp sát
	var south_xs := [-15.0, -5.0, 5.0, 15.0, 25.0]
	for si in range(south_xs.size()):
		var w_south := _add_static_box(arch, "WallSouth_%d" % si, Vector3(float(south_xs[si]), 1.2, 20.6), Vector3(10.0, 2.4, 1.2), mat_wall)
		_add_mesh_box(w_south, "WallSouthCap", Vector3(0.0, 1.12, 0.0), Vector3(10.02, 0.22, 1.34), mat_trim)
		_add_mesh_box(w_south, "WallSouthTrim", Vector3(0.0, 1.24, 0.0), Vector3(9.96, 0.12, 1.28), mat_gold)
	_add_static_box(arch, "WallSouthInvisibleClip", Vector3(5.0, 5.0, 20.6), Vector3(54.0, 10.0, 1.2), null, false)

	# Vực hầm mộ giật bậc chìm sâu phía ngoài tường Nam (z = +20.6..+46.6) thay cho sàn phẳng
	var chasm := Node3D.new()
	chasm.name = "SunkenChasm"
	chasm.add_to_group(&"xray_ignore")
	arch.add_child(chasm)
	_add_mesh_box(chasm, "ChasmDropWall", Vector3(5.0, -4.5, 20.6), Vector3(50.0, 9.0, 1.2), mat_chasm_stone)
	_add_mesh_box(chasm, "ChasmTier1", Vector3(5.0, -5.8, 23.0), Vector3(50.0, 6.4, 3.8), mat_dark)
	_add_mesh_box(chasm, "ChasmTier1Lip", Vector3(5.0, -2.55, 24.85), Vector3(50.0, 0.16, 0.30), mat_chasm_stone)
	_add_mesh_box(chasm, "ChasmTier2", Vector3(5.0, -7.1, 27.2), Vector3(50.0, 3.8, 4.8), mat_chasm_stone)
	_add_mesh_box(chasm, "ChasmFloor", Vector3(5.0, -8.7, 37.8), Vector3(54.0, 1.0, 17.0), mat_chasm_floor)
	_add_mesh_box(chasm, "ChasmFarWall", Vector3(5.0, -2.5, 45.8), Vector3(54.0, 13.0, 1.6), mat_chasm_stone)
	for bi in range(5):
		var bx := -15.0 + float(bi) * 10.0
		_add_mesh_box(chasm, "ChasmButtress_%d" % bi, Vector3(bx, -5.2, 23.8), Vector3(2.4, 7.2, 2.2), mat_chasm_stone)
		_add_mesh_box(chasm, "ChasmRuinBlock_%d" % bi, Vector3(bx + 1.8, -6.2, 28.4), Vector3(2.6, 4.8, 2.4), mat_dark)

	# Hệ cột kiến trúc ốp quanh 4 cạnh tường Bắc/Tây/Đông và trụ phân đoạn tường Nam
	var wall_cols := Node3D.new()
	wall_cols.name = "WallColumns"
	arch.add_child(wall_cols)
	var north_col_xs := [-19.2, -10.0, 0.0, 10.0, 20.0, 29.2]
	for nci in range(north_col_xs.size()):
		_add_wall_column(wall_cols, "WallCol_North_%d" % nci, Vector3(float(north_col_xs[nci]), 0.0, -19.2), 8.2, mat_trim, mat_wall, mat_gold)
	_add_wall_column(wall_cols, "WallCol_West_N", Vector3(-19.2, 0.0, -10.0), 8.2, mat_trim, mat_wall, mat_gold)
	_add_wall_column(wall_cols, "WallCol_West_S", Vector3(-19.2, 0.0, 10.0), 8.2, mat_trim, mat_wall, mat_gold)
	_add_wall_column(wall_cols, "WallCol_East_N", Vector3(29.2, 0.0, -10.0), 8.2, mat_trim, mat_wall, mat_gold)
	_add_wall_column(wall_cols, "WallCol_East_S", Vector3(29.2, 0.0, 10.0), 8.2, mat_trim, mat_wall, mat_gold)
	_add_wall_column(wall_cols, "WallCol_EastTomb_N", Vector3(29.55, 0.0, -4.0), 8.2, mat_trim, mat_wall, mat_gold, Vector2(0.85, 1.15))
	_add_wall_column(wall_cols, "WallCol_EastTomb_S", Vector3(29.55, 0.0, 4.0), 8.2, mat_trim, mat_wall, mat_gold, Vector2(0.85, 1.15))
	var south_pier_xs := [-19.4, -10.0, 0.0, 10.0, 20.0, 29.4]
	for spi in range(south_pier_xs.size()):
		_add_south_wall_pier(wall_cols, "WallPier_South_%d" % spi, Vector3(float(south_pier_xs[spi]), 0.0, 20.6), mat_trim, mat_wall, mat_gold)

	# 4 Cột Đền Ai Cập tự nhiên bất hoại ở 4 góc (NW / SW / NE / SE) để nấp khỏi Quang Pháo Mặt Trời 360° (Giai đoạn 2)
	var cover_pillars := Node3D.new()
	cover_pillars.name = "CoverPillars"
	arch.add_child(cover_pillars)
	for cp_spec in [
		["CoverPillar_NW", Vector3(-10.5, 0.0, -10.5), 0.0],
		["CoverPillar_SW", Vector3(-10.5, 0.0, 10.5), 0.0],
		["CoverPillar_NE", Vector3(13.5, 0.0, -10.5), 0.0],
		["CoverPillar_SE", Vector3(13.5, 0.0, 10.5), 0.0],
	]:
		var cp := COVER_PILLAR_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
		cp.name = String(cp_spec[0])
		cp.position = cp_spec[1]
		cp.rotation.y = float(cp_spec[2])
		cp.add_to_group(&"solar_cover_pillar", true)
		cover_pillars.add_child(cp)

	# Chi tiết phong hóa cổ đại: phào vàng đứt quãng & khe nứt gạch trên sàn/tường (không che hay cản va chạm)
	var weathering := Node3D.new()
	weathering.name = "Weathering"
	weathering.add_to_group(&"xray_ignore")
	arch.add_child(weathering)
	for f_spec in [
		["WallNorthFrieze_W", Vector3(-14.6, 7.4, -19.9), Vector3(6.2, 0.45, 0.25)],
		["WallNorthFrieze_MidW", Vector3(-5.0, 7.4, -19.9), Vector3(6.8, 0.45, 0.25)],
		["WallNorthFrieze_MidE", Vector3(15.0, 7.4, -19.9), Vector3(6.8, 0.45, 0.25)],
		["WallNorthFrieze_E", Vector3(24.6, 7.4, -19.9), Vector3(6.2, 0.45, 0.25)],
		["WallEastFrieze_N", Vector3(29.9, 7.4, -14.8), Vector3(0.25, 0.45, 6.4)],
		["WallEastFrieze_Mid", Vector3(29.9, 7.4, 0.0), Vector3(0.25, 0.45, 5.2)],
		["WallEastFrieze_S", Vector3(29.9, 7.4, 14.8), Vector3(0.25, 0.45, 6.4)],
		["VaultFrieze_N", Vector3(5.0, 7.4, -43.9), Vector3(20.0, 0.45, 0.25)],
		["VaultFrieze_W", Vector3(-6.9, 7.4, -33.0), Vector3(0.25, 0.45, 19.0)],
		["VaultFrieze_E", Vector3(16.9, 7.4, -33.0), Vector3(0.25, 0.45, 19.0)],
	]:
		_add_mesh_box(weathering, String(f_spec[0]), f_spec[1], f_spec[2], mat_gold)

	# Cụm vết nứt gãy ngắn (dạng nhánh 0.7..1.1m, mảnh) và phiến đá sậm cũ rải góc sân
	var floor_cracks := [
		[Vector3(-10.2, 0.004, -7.2), Vector3(0.95, 0.008, 0.045), Vector3(0.0, 0.38, 0.0)],
		[Vector3(-9.4, 0.004, -6.7), Vector3(0.75, 0.008, 0.038), Vector3(0.0, -0.45, 0.0)],
		[Vector3(5.6, 0.004, -11.4), Vector3(1.05, 0.008, 0.045), Vector3(0.0, -0.25, 0.0)],
		[Vector3(6.4, 0.004, -10.8), Vector3(0.72, 0.008, 0.035), Vector3(0.0, 0.52, 0.0)],
		[Vector3(-6.2, 0.004, 12.6), Vector3(1.10, 0.008, 0.045), Vector3(0.0, -0.32, 0.0)],
		[Vector3(-5.3, 0.004, 13.0), Vector3(0.68, 0.008, 0.035), Vector3(0.0, 0.42, 0.0)],
		[Vector3(14.8, 0.004, 8.8), Vector3(0.90, 0.008, 0.042), Vector3(0.0, 0.50, 0.0)],
		[Vector3(15.5, 0.004, 9.3), Vector3(0.65, 0.008, 0.032), Vector3(0.0, -0.30, 0.0)],
		[Vector3(16.2, 0.004, -10.6), Vector3(0.98, 0.008, 0.042), Vector3(0.0, 0.28, 0.0)],
		[Vector3(17.0, 0.004, -10.0), Vector3(0.70, 0.008, 0.034), Vector3(0.0, -0.46, 0.0)],
	]
	for ci in range(floor_cracks.size()):
		_add_mesh_box(weathering, "CrackFloor_%d" % ci, floor_cracks[ci][0], floor_cracks[ci][1], mat_crack, floor_cracks[ci][2], GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	for slab_spec in [
		["WornFloorSlab_0", Vector3(-12.5, 0.005, -14.2), Vector3(2.4, 0.010, 1.8), mat_dark],
		["WornFloorSlab_1", Vector3(21.8, 0.005, -14.8), Vector3(2.1, 0.010, 2.2), mat_dark],
		["WornFloorSlab_2", Vector3(-13.2, 0.005, 13.5), Vector3(2.6, 0.010, 1.9), mat_dark],
		["WornFloorSlab_3", Vector3(19.4, 0.005, 14.4), Vector3(2.0, 0.010, 2.4), mat_dark],
		["WornFloorSlab_4", Vector3(11.6, 0.005, -13.6), Vector3(2.2, 0.010, 2.0), mat_dark],
	]:
		_add_mesh_box(weathering, String(slab_spec[0]), slab_spec[1], slab_spec[2], slab_spec[3], Vector3.ZERO, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Bệ Ngôi Mộ Pharaoh ở phía Đông (+X, tâm x = 24.8)
	_add_static_box(arch, "TombDaisTier1", Vector3(24.8, 0.15, 0.0), Vector3(8.4, 0.30, 12.0), mat_trim)
	_add_static_box(arch, "TombDaisTier2", Vector3(25.1, 0.425, 0.0), Vector3(7.2, 0.25, 10.2), mat_dark)
	_add_mesh_box(arch, "TombDaisTrim1", Vector3(20.6, 0.31, 0.0), Vector3(0.18, 0.06, 12.05), mat_gold)
	_add_mesh_box(arch, "TombDaisTrim2", Vector3(21.5, 0.56, 0.0), Vector3(0.18, 0.06, 10.25), mat_gold)

	# Cổng cổ đại bên trái (-X) & Cửa 2 cánh đóng chặt khi Boss thức tỉnh
	var entry_arch := PURPLE_GATE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	entry_arch.name = "EntranceArch"
	entry_arch.position = Vector3(-19.8, 0.0, 0.0)
	entry_arch.rotation.y = PI * 0.5
	arch.add_child(entry_arch)

	# Hộp tường đá hai bên cổng để giấu gọn 2 cánh cửa khi đang mở
	_add_static_box(arch, "DoorPocketN", Vector3(-19.55, 2.75, -4.45), Vector3(0.90, 5.5, 3.2), mat_wall)
	_add_static_box(arch, "DoorPocketS", Vector3(-19.55, 2.75, 4.45), Vector3(0.90, 5.5, 3.2), mat_wall)

	var doors_grp := Node3D.new()
	doors_grp.name = "EntranceDoubleDoors"
	doors_grp.position = Vector3(-19.55, 0.0, 0.0)
	arch.add_child(doors_grp)
	var door_left := _add_boss_door(doors_grp, "EntranceDoorLeft", Vector3(0.0, 2.6, -4.35), mat_door_bronze, mat_door_gold, mat_trim, 1.0)
	var door_right := _add_boss_door(doors_grp, "EntranceDoorRight", Vector3(0.0, 2.6, 4.35), mat_door_bronze, mat_door_gold, mat_trim, -1.0)

	# Tường vô hình phong ấn CHỈ khu vực Bệ Ngôi Mộ & Tượng Mộ (x >= 19.8, z in [-8.6, +8.6]) để 2 góc NE/SE thông thoáng
	var tomb_seal_wall := StaticBody3D.new()
	tomb_seal_wall.name = "TombSealWall"
	tomb_seal_wall.position = Vector3(19.8, 0.0, 0.0)
	tomb_seal_wall.visible = false
	tomb_seal_wall.add_to_group(&"xray_ignore")
	arch.add_child(tomb_seal_wall)

	for seal_spec in [
		["CollisionShape3D", Vector3(0.0, 4.5, 0.0), Vector3(0.6, 9.0, 17.2)],
		["SealFlankNorth", Vector3(5.2, 4.5, -8.6), Vector3(10.8, 9.0, 0.6)],
		["SealFlankSouth", Vector3(5.2, 4.5, 8.6), Vector3(10.8, 9.0, 0.6)],
	]:
		var ts_col := CollisionShape3D.new()
		ts_col.name = String(seal_spec[0])
		var ts_box := BoxShape3D.new()
		ts_box.size = seal_spec[2]
		ts_col.shape = ts_box
		ts_col.position = seal_spec[1]
		ts_col.disabled = true
		tomb_seal_wall.add_child(ts_col)

	# Trang trí CHỈ giữ quanh khu vực Ngôi Mộ Pharaoh (đã bỏ sạch torch/statue/pillar rải trên sân)
	var decor := Node3D.new()
	decor.name = "Decor"
	root.add_child(decor)

	for st_spec in [
		["Statue_TombN", Vector3(21.4, 0.0, -7.8), -PI * 0.5],
		["Statue_TombS", Vector3(21.4, 0.0, 7.8), -PI * 0.5],
	]:
		var st := STATUE_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		st.name = st_spec[0]
		st.position = st_spec[1]
		st.rotation.y = float(st_spec[2])
		st.add_to_group(&"solar_cover_blocker", true)
		decor.add_child(st)

	# Trang trí Phòng Kho Báu Phía Bắc (tinh gọn ~40% cho không gian thoáng rộng, chừa lối thảm đỏ tới rương)
	var vault_decor := Node3D.new()
	vault_decor.name = "NorthVaultDecor"
	decor.add_child(vault_decor)

	for vd_spec in [
		[ANUBIS_STATUE_SCENE, "VaultAnubis_W", Vector3(0.4, 0.0, -30.0), PI * 0.5, 1.0],
		[ANUBIS_STATUE_SCENE, "VaultAnubis_E", Vector3(9.6, 0.0, -30.0), -PI * 0.5, 1.0],
		[STATUE_SCENE, "VaultPharaohStatue_W", Vector3(-2.8, 0.0, -39.5), 0.25, 1.0],
		[STATUE_SCENE, "VaultPharaohStatue_E", Vector3(12.8, 0.0, -39.5), -0.25, 1.0],
		[WAYMARKER_BANNER_SCENE, "VaultBanner_DaisW", Vector3(0.3, 0.24, -36.2), 0.0, 1.0],
		[WAYMARKER_BANNER_SCENE, "VaultBanner_DaisE", Vector3(9.7, 0.24, -36.2), 0.0, 1.0],
		[RUIN_RELIEF_SCENE, "VaultRelief_CenterN", Vector3(5.0, 1.35, -43.55), 0.0, 1.45],
		[HIEROGLYPH_STELE_SCENE, "VaultStele_NW", Vector3(-3.2, 0.0, -43.2), 0.0, 1.0],
		[HIEROGLYPH_STELE_SCENE, "VaultStele_NE", Vector3(13.2, 0.0, -43.2), 0.0, 1.0],
		[WEAPON_RACK_SCENE, "VaultWeaponRack_W", Vector3(-5.8, 0.0, -33.3), PI * 0.5, 1.0],
		[WEAPON_RACK_SCENE, "VaultWeaponRack_E", Vector3(15.8, 0.0, -33.3), -PI * 0.5, 1.0],
		[POTTERY_GROUP_SCENE, "VaultPottery_NW", Vector3(-5.4, 0.0, -42.4), 0.6, 1.0],
		[POTTERY_GROUP_SCENE, "VaultPottery_NE", Vector3(15.4, 0.0, -42.4), -0.6, 1.0],
	]:
		var prop_scene: PackedScene = vd_spec[0]
		var prop := prop_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		prop.name = String(vd_spec[1])
		prop.position = vd_spec[2]
		prop.rotation.y = float(vd_spec[3])
		var sc := float(vd_spec[4])
		if not is_equal_approx(sc, 1.0):
			prop.scale = Vector3.ONE * sc
		vault_decor.add_child(prop)

	_add_static_box(vault_decor, "VaultReliefCenterBase", Vector3(5.0, 0.68, -43.55), Vector3(3.4, 1.36, 0.7), mat_trim)

	for t_spec in [
		["Torch_TombN", Vector3(20.2, 0.0, -4.8)],
		["Torch_TombS", Vector3(20.2, 0.0, 4.8)],
		["Torch_VaultSW", Vector3(-4.6, 0.0, -24.5)],
		["Torch_VaultSE", Vector3(14.6, 0.0, -24.5)],
		["Torch_VaultNW", Vector3(-2.0, 0.0, -42.2)],
		["Torch_VaultNE", Vector3(12.0, 0.0, -42.2)],
	]:
		var tr := TORCH_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		tr.name = t_spec[0]
		tr.position = t_spec[1]
		decor.add_child(tr)

	for bz_spec in [
		["Brazier_TombN", Vector3(22.6, 0.55, -3.6)],
		["Brazier_TombS", Vector3(22.6, 0.55, 3.6)],
		["Brazier_VaultDaisW", Vector3(0.5, 0.24, -38.8)],
		["Brazier_VaultDaisE", Vector3(9.5, 0.24, -38.8)],
	]:
		var bz := BRAZIER_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		bz.name = bz_spec[0]
		bz.position = bz_spec[1]
		decor.add_child(bz)

	# Ánh sáng lửa đuốc hổ phách ấm vừa đủ sáng rõ đều khắp sân đấu 50m, ngôi mộ, khe vực & phòng kho báu mở rộng
	for l_spec in [
		["Light_Entrance", Vector3(-16.5, 4.2, 0.0), Color(0.96, 0.58, 0.24), 3.0, 18.0, 1.2],
		["Light_ArenaWest", Vector3(-7.0, 6.2, 0.0), Color(0.96, 0.60, 0.26), 2.2, 22.0, 1.3],
		["Light_Center", Vector3(4.0, 7.2, 0.0), Color(0.96, 0.62, 0.28), 3.8, 34.0, 1.3],
		["Light_ArenaEast", Vector3(14.5, 6.2, 0.0), Color(0.96, 0.60, 0.26), 2.4, 22.0, 1.3],
		["Light_TombAmbient", Vector3(23.8, 4.4, 0.0), Color(1.0, 0.58, 0.20), 4.8, 23.0, 1.2],
		["Light_TombTorchN", Vector3(20.2, 2.8, -4.8), Color(1.0, 0.52, 0.16), 2.9, 15.0, 1.3],
		["Light_TombTorchS", Vector3(20.2, 2.8, 4.8), Color(1.0, 0.52, 0.16), 2.9, 15.0, 1.3],
		["Light_ChasmGlow", Vector3(5.0, -4.2, 27.5), Color(0.50, 0.30, 0.14), 2.4, 38.0, 1.1],
		["Light_VaultSouth", Vector3(5.0, 5.5, -26.0), Color(0.96, 0.62, 0.28), 3.6, 20.0, 1.2],
		["Light_VaultWest", Vector3(-2.5, 4.5, -33.5), Color(0.98, 0.64, 0.26), 2.8, 16.0, 1.2],
		["Light_VaultEast", Vector3(12.5, 4.5, -33.5), Color(0.98, 0.64, 0.26), 2.8, 16.0, 1.2],
		["Light_VaultChest", Vector3(5.0, 3.8, -39.4), Color(1.0, 0.80, 0.32), 4.2, 16.0, 1.2],
	]:
		var l := OmniLight3D.new()
		l.name = l_spec[0]
		l.position = l_spec[1]
		l.light_color = l_spec[2]
		l.light_energy = float(l_spec[3])
		l.omni_range = float(l_spec[4])
		l.omni_attenuation = float(l_spec[5])
		decor.add_child(l)

	# -----------------------------------------------------------------
	# 3. Ngôi Mộ Pharaoh Có Nắp Trượt Mở (BossSarcophagus) & Vùng Kích Hoạt
	# -----------------------------------------------------------------
	var tomb := Node3D.new()
	tomb.name = "BossSarcophagus"
	tomb.position = Vector3(24.8, 0.55, 0.0)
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

	# Vùng Trigger khi Foxy đi tới trung tâm vòng tròn nghi lễ (x >= 2.5, tâm vòng tròn ở x = 4.0)
	var trigger := Area3D.new()
	trigger.name = "TombTriggerZone"
	trigger.position = Vector3(11.5, 1.8, 0.0)
	trigger.collision_layer = 0
	trigger.collision_mask = 3
	root.add_child(trigger)

	var t_cs := CollisionShape3D.new()
	t_cs.name = "CollisionShape3D"
	var t_box := BoxShape3D.new()
	t_box.size = Vector3(18.0, 3.8, 30.0)
	t_cs.shape = t_box
	trigger.add_child(t_cs)

	# -----------------------------------------------------------------
	# 4. Gameplay: Boss, Victory Chest, Tường vô hình trở về, SpawnPoint, Player, HUD, KillZone
	# -----------------------------------------------------------------
	var gp := Node3D.new()
	gp.name = "Gameplay"
	root.add_child(gp)

	var s_boss_script := load(S_BOSS_PATH) as Script
	var boss: CharacterBody3D = s_boss_script.new()
	boss.name = "PharaohKhafraBoss"
	boss.position = Vector3(24.8, 0.2, 0.0)
	boss.rotation.y = -PI * 0.5
	gp.add_child(boss)

	var gold_chest_scene := load(GOLD_CHEST_PATH) as PackedScene
	var chest := gold_chest_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as StaticBody3D
	chest.name = "BossVictoryChest"
	chest.position = Vector3(24.8, 0.55, 3.3)
	chest.rotation.y = -PI * 0.5
	chest.set("amber", 15)  # 12/2026: tổng Sa mạc ~175 (tools/material_budget.gd)
	chest.set("heal", true)
	chest.set("label_text", "Kho Báu Pharaoh")
	gp.add_child(chest)

	# Rương Lớn phần thưởng trong Phòng Kho Báu Phía Bắc (tự mở khóa khi hạ Boss, tương tác rơi Súng)
	var vault_chest := StaticBody3D.new()
	vault_chest.name = "NorthVaultChest"
	vault_chest.set_script(load(S_VAULT_CHEST_REWARD_PATH))
	vault_chest.position = Vector3(5.0, 0.48, -39.6)
	vault_chest.set("open_range", 4.5)
	vault_chest.set("material_amount", 40)
	vault_chest.set("drop_offset", Vector3(0.0, 0.0, 4.8))
	gp.add_child(vault_chest)

	var vault_chest_vis := GOLD_CHEST_VISUAL_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	vault_chest_vis.name = "Visual"
	vault_chest_vis.scale = Vector3.ONE * 2.25
	vault_chest.add_child(vault_chest_vis)

	var vc_cs := CollisionShape3D.new()
	vc_cs.name = "CollisionShape3D"
	var vc_box := BoxShape3D.new()
	vc_box.size = Vector3(3.83, 2.60, 2.50)
	vc_cs.shape = vc_box
	vc_cs.position = Vector3(0.0, 1.30, 0.0)
	vault_chest.add_child(vc_cs)

	var vc_beacon := OmniLight3D.new()
	vc_beacon.name = "BeaconLight"
	vc_beacon.position = Vector3(0.0, 3.35, 0.0)
	vc_beacon.light_color = Color(1.0, 0.84, 0.32)
	vc_beacon.light_energy = 2.6
	vc_beacon.omni_range = 11.0
	vc_beacon.visible = false
	vault_chest.add_child(vc_beacon)

	# Tường vô hình ở cửa hầm Tây (-X) quay về desert_region_v3 (mở sẵn ban đầu, tự khóa khi boss tỉnh dậy)
	var ret_portal := Area3D.new()
	ret_portal.name = "ReturnPortal"
	ret_portal.position = Vector3(-21.8, 0.0, 0.0)
	ret_portal.collision_layer = 0
	ret_portal.collision_mask = 3
	ret_portal.set_script(load(S_BOSS_PORTAL_PATH))
	ret_portal.set("start_active", true)
	ret_portal.set("invisible_trigger", true)
	ret_portal.set("target_scene_path", "res://levels/desert/desert.tscn")
	ret_portal.set("transition_message", "Rời Lăng Mộ trở về Sa Mạc...")
	gp.add_child(ret_portal)

	var rp_cs := CollisionShape3D.new()
	rp_cs.name = "CollisionShape3D"
	var rp_box := BoxShape3D.new()
	rp_box.size = Vector3(1.2, 5.8, 5.8)
	rp_cs.shape = rp_box
	rp_cs.position = Vector3(0.0, 2.9, 0.0)
	ret_portal.add_child(rp_cs)

	var s_kill_script := load(S_KILL_PATH) as Script
	var kz: Area3D = s_kill_script.new()
	kz.name = "KillZone"
	kz.position = Vector3(5.0, -8.0, 0.0)
	gp.add_child(kz)
	var kz_cs := CollisionShape3D.new()
	kz_cs.name = "CollisionShape3D"
	var kz_box := BoxShape3D.new()
	kz_box.size = Vector3(120.0, 4.0, 100.0)
	kz_cs.shape = kz_box
	kz.add_child(kz_cs)

	var spawn := Marker3D.new()
	spawn.name = "SpawnPoint"
	spawn.position = Vector3(-14.5, 0.25, 0.0)
	gp.add_child(spawn)

	# HUD: GameHud (thụ động) + HudHost (phía game, ADR 0005) - HUD legacy đã xóa
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	root.add_child(hud)

	var game_hud: Control = HUD_SCENE.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	game_hud.name = "GameHud"
	hud.add_child(game_hud)

	var host := Node.new()
	host.name = "HudHost"
	host.set_script(S_HUD_HOST)
	host.set("hud", game_hud)
	root.add_child(host)

	var s_player_scene := load(S_PLAYER_PATH) as PackedScene
	var player := s_player_scene.instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as CharacterBody3D
	player.name = "Player"
	player.position = spawn.position
	player.set("max_health", 100)   # thang 100 máu như mọi màn (trước đây 20)
	# Tắt HUD Nội Tại dựng sẵn của Foxy3D: gauge thứ hai của cluster đã hiển thị Nội Tại
	player.set("show_passive_hud", false)
	root.add_child(player)

	root.set("player", player)
	root.set("spawn_point", spawn)
	# thua trận boss = nạp lại map Sa mạc ở checkpoint gần nhất; hạ boss + qua cổng ra = hoàn thành map Sa mạc
	root.set("restart_on_death", true)
	root.set("restart_scene", "res://levels/desert/desert.tscn")
	# đèn chỉ chiếu đồ đạc / Foxy / Boss, cột và chi tiết trang trí gộp lúc vào màn (Level, FlashLight – 12/2026)
	root.set("flash_lights_marked", true)
	root.set("room_lit", true)
	root.set("steady_lights", [NodePath("Decor/Light_Center")] as Array[NodePath])
	root.set("merge_each", [NodePath("Architecture/WallColumns"), NodePath("Architecture/NorthVaultColumns"),
		NodePath("Architecture/EntranceDoubleDoors"), NodePath("Architecture/NorthVaultDoubleDoors")] as Array[NodePath])
	root.set("merge_all", [NodePath("Architecture/Weathering"), NodePath("Architecture/SunkenChasm")] as Array[NodePath])
	root.set("shadow_static", [NodePath("Architecture"), NodePath("Decor")] as Array[NodePath])
	root.set("shadow_own", [NodePath("Architecture/WallSouth_0"), NodePath("Architecture/WallSouth_1"), NodePath("Architecture/WallSouth_2"), NodePath("Architecture/WallSouth_3"), NodePath("Architecture/WallSouth_4"), NodePath("Architecture/WallColumns"), NodePath("Architecture/NorthVaultColumns"), NodePath("Architecture/CoverPillars"), NodePath("Architecture/EntranceDoubleDoors"), NodePath("Architecture/WallWestChasmSkirt"), NodePath("Architecture/WallWestLintel"), NodePath("Architecture/WallWestLintelUpper"), NodePath("Architecture/WallWestNorth"), NodePath("Architecture/WallWestNorthUpper"), NodePath("Architecture/WallWestSouth"), NodePath("Architecture/WallWestSouthUpper"), NodePath("Architecture/EntranceArch"), NodePath("Architecture/NorthVaultDoubleDoors")] as Array[NodePath])
	root.set("complete_message", "Hoàn thành khu Sa mạc! Hệ sinh thái đã hồi sinh.")
	# HudHost.player gán SAU khi player được tạo - export kiểu Node sẽ pack thành NodePath.
	host.set("player", player)

	# Controller điều phối toàn bộ trình tự phòng Boss
	var s_ctrl_script := load(S_CTRL_PATH) as Script
	var ctrl: Node3D = s_ctrl_script.new()
	ctrl.name = "PyramidBossRoomController"
	root.add_child(ctrl)
	ctrl.set("tomb_trigger_path", ctrl.get_path_to(trigger))
	ctrl.set("sarcophagus_base_path", ctrl.get_path_to(sarc_base))
	ctrl.set("sarcophagus_lid_path", ctrl.get_path_to(sarc_lid))
	ctrl.set("tomb_glow_light_path", ctrl.get_path_to(tomb_light))
	ctrl.set("tomb_shockwave_path", ctrl.get_path_to(sw_mesh))
	ctrl.set("boss_path", ctrl.get_path_to(boss))
	ctrl.set("entrance_door_left_path", ctrl.get_path_to(door_left))
	ctrl.set("entrance_door_right_path", ctrl.get_path_to(door_right))
	ctrl.set("tomb_seal_wall_path", ctrl.get_path_to(tomb_seal_wall))
	ctrl.set("boss_emerge_target", Vector3(17.8, 0.0, 0.0))
	ctrl.set("victory_chest_path", ctrl.get_path_to(chest))
	ctrl.set("north_door_left_path", ctrl.get_path_to(north_door_left))
	ctrl.set("north_door_right_path", ctrl.get_path_to(north_door_right))
	ctrl.set("north_vault_chest_path", ctrl.get_path_to(vault_chest))
	ctrl.set("return_portal_path", ctrl.get_path_to(ret_portal))
	ctrl.set("hud", ctrl.get_path_to(game_hud))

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
