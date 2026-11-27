class_name DesertAssetBuilder
extends RefCounted

## Bộ công cụ sinh toàn bộ tài nguyên 3D cho map Sa Mạc (Desert) & Khu Vực Kim Tự Tháp:
## 1. Sinh 32 texture pixel-art sa mạc + sao chép .glb vào `res://assets/grid_map/desert/`
## 2. Sinh `res://assets/meshlib/desert_library.meshlib` và `res://assets/meshlib/desert_library.tscn`
## 3. Sinh 24 mesh 3D low-poly (.tres) trong `res://assets/models/desert/`
## 4. Sinh 21 scene vật thể (.tscn) trong `res://entities/objects/desert/`

const FOREST_GRID_DIR := "res://assets/grid_map/forest"
const DESERT_GRID_DIR := "res://assets/grid_map/desert"
const FOREST_MESHLIB := "res://assets/meshlib/forest_library.meshlib"
const FOREST_LIB_TSCN := "res://assets/meshlib/forest_library.tscn"
const DESERT_MESHLIB := "res://assets/meshlib/desert_library.meshlib"
const DESERT_LIB_TSCN := "res://assets/meshlib/desert_library.tscn"
const MODELS_DIR := "res://assets/models/desert"
const OBJECTS_DIR := "res://entities/objects/desert"
const FOLIAGE_SHADER := "res://assets/shaders/desert_foliage.gdshader"

const GLB_PRESERVED_SCENES: Array[String] = [
	"torn_tent_large.tscn",
	"torn_tent_small.tscn",
	"desert_extinguished_campfire.tscn",
	"palm_tree_3d.tscn",
	"palm_twin_3d.tscn",
	"cactus_saguaro.tscn",
	"cactus_cluster.tscn",
	"cactus_prickly.tscn",
	"agave_plant.tscn",
	"dead_tree.tscn",
	"desert_grass.tscn",
	"desert_shrub.tscn",
	"sandstone_boulder.tscn",
	"sandstone_pillar.tscn",
	"ruin_pillar.tscn",
	"sandstone_arch.tscn",
	"desert_tree.tscn",
	"desert_dry_well.tscn",
	"ancient_watchtower.tscn",
	"sandstone_temple.tscn",
	"purple_ancient_gate.tscn",
	"desert_modular_house.tscn",
	"ruined_house_a.tscn",
	"ruined_house_b.tscn",
	"desert_house_1f.tscn",
	"desert_house_2f.tscn",
	"desert_bazaar_shop.tscn",
	"desert_gate_tower.tscn",
	"pyramid_stepped_shell.tscn",
	"arena_wall_curved.tscn",
	"arena_wall_curved_half.tscn",
	"arena_wall_curved_shoulder.tscn",
	"arena_wall_straight_ew.tscn",
	"arena_wall_straight_ns.tscn",
	"arena_wall_broken_corner.tscn",
	"arena_wall_gate_pillar.tscn",
	"arena_weapon_rack.tscn",
	"arena_dry_bones.tscn",
	"arena_horned_skull.tscn",
	"arena_crossed_spears.tscn",
	"oasis_reed_clump.tscn",
	"oasis_water_lily_patch.tscn",
	"oasis_date_palm_cluster.tscn",
	"oasis_shore_rocks.tscn",
	"oasis_floating_crates.tscn",
	"oasis_floating_plank.tscn",
	"desert_signpost.tscn",
	"desert_waymarker_banner.tscn",
	"desert_anubis_statue.tscn",
	"desert_hieroglyph_stele.tscn",
	"desert_ruin_relief.tscn",
	"monolith_bridge_abutment.tscn",
	"monolith_bridge_slab.tscn",
	"monolith_rune_conduit.tscn",
	"res://entities/objects/desert/torn_tent_large.tscn",
	"res://entities/objects/desert/torn_tent_small.tscn",
	"res://entities/objects/desert/desert_extinguished_campfire.tscn",
	"res://entities/objects/desert/palm_tree_3d.tscn",
	"res://entities/objects/desert/palm_twin_3d.tscn",
	"res://entities/objects/desert/cactus_saguaro.tscn",
	"res://entities/objects/desert/cactus_cluster.tscn",
	"res://entities/objects/desert/cactus_prickly.tscn",
	"res://entities/objects/desert/agave_plant.tscn",
	"res://entities/objects/desert/dead_tree.tscn",
	"res://entities/objects/desert/desert_grass.tscn",
	"res://entities/objects/desert/desert_shrub.tscn",
	"res://entities/objects/desert/sandstone_boulder.tscn",
	"res://entities/objects/desert/sandstone_pillar.tscn",
	"res://entities/objects/desert/ruin_pillar.tscn",
	"res://entities/objects/desert/sandstone_arch.tscn",
	"res://entities/objects/desert/desert_tree.tscn",
	"res://entities/objects/desert/desert_dry_well.tscn",
	"res://entities/objects/desert/ancient_watchtower.tscn",
	"res://entities/objects/desert/sandstone_temple.tscn",
	"res://entities/objects/desert/purple_ancient_gate.tscn",
	"res://entities/objects/desert/desert_modular_house.tscn",
	"res://entities/objects/desert/ruined_house_a.tscn",
	"res://entities/objects/desert/ruined_house_b.tscn",
	"res://entities/objects/desert/desert_house_1f.tscn",
	"res://entities/objects/desert/desert_house_2f.tscn",
	"res://entities/objects/desert/desert_bazaar_shop.tscn",
	"res://entities/objects/desert/desert_gate_tower.tscn",
	"res://entities/objects/desert/pyramid_stepped_shell.tscn",
	"res://entities/objects/desert/arena_wall_curved.tscn",
	"res://entities/objects/desert/arena_wall_curved_half.tscn",
	"res://entities/objects/desert/arena_wall_curved_shoulder.tscn",
	"res://entities/objects/desert/arena_wall_straight_ew.tscn",
	"res://entities/objects/desert/arena_wall_straight_ns.tscn",
	"res://entities/objects/desert/arena_wall_broken_corner.tscn",
	"res://entities/objects/desert/arena_wall_gate_pillar.tscn",
	"res://entities/objects/desert/arena_weapon_rack.tscn",
	"res://entities/objects/desert/arena_dry_bones.tscn",
	"res://entities/objects/desert/arena_horned_skull.tscn",
	"res://entities/objects/desert/arena_crossed_spears.tscn",
	"res://entities/objects/desert/oasis_reed_clump.tscn",
	"res://entities/objects/desert/oasis_water_lily_patch.tscn",
	"res://entities/objects/desert/oasis_date_palm_cluster.tscn",
	"res://entities/objects/desert/oasis_shore_rocks.tscn",
	"res://entities/objects/desert/oasis_floating_crates.tscn",
	"res://entities/objects/desert/oasis_floating_plank.tscn",
	"res://entities/objects/desert/desert_signpost.tscn",
	"res://entities/objects/desert/desert_waymarker_banner.tscn",
	"res://entities/objects/desert/desert_anubis_statue.tscn",
	"res://entities/objects/desert/desert_hieroglyph_stele.tscn",
	"res://entities/objects/desert/desert_ruin_relief.tscn",
	"res://entities/objects/desert/monolith_bridge_abutment.tscn",
	"res://entities/objects/desert/monolith_bridge_slab.tscn",
	"res://entities/objects/desert/monolith_rune_conduit.tscn",
]

const C_SAND_LIGHT := Color(0.93, 0.84, 0.65)
const C_SAND_MAIN := Color(0.87, 0.75, 0.56)
const C_SAND_WAVE := Color(0.82, 0.69, 0.49)
const C_SAND_DARK := Color(0.71, 0.56, 0.36)

const C_ROCK_HIGH := Color(0.85, 0.68, 0.42)
const C_ROCK_MAIN := Color(0.76, 0.56, 0.30)
const C_ROCK_MID := Color(0.62, 0.43, 0.20)
const C_ROCK_DARK := Color(0.45, 0.30, 0.13)
const C_ROCK_DEEP := Color(0.32, 0.21, 0.10)


static func build_all() -> Error:
	_ensure_dir(DESERT_GRID_DIR)
	_ensure_dir(MODELS_DIR)
	_ensure_dir(OBJECTS_DIR)

	var err := _build_gridmap_textures_and_library()
	if err != OK:
		return err

	err = _build_models_and_scenes()
	if err != OK:
		return err

	print("DesertAssetBuilder: Đã tạo xong toàn bộ assets sa mạc & kim tự tháp 3D!")
	return OK


static func _ensure_dir(res_path: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(res_path))


# =====================================================================
# 1. Texture & MeshLibrary cho GridMap 3D Sa mạc
# =====================================================================

static func _build_gridmap_textures_and_library() -> Error:
	var dir := DirAccess.open(FOREST_GRID_DIR)
	if dir == null:
		push_error("Không mở được " + FOREST_GRID_DIR)
		return ERR_CANT_OPEN

	var tex_map := {}
	for f: String in dir.get_files():
		if f.ends_with(".glb"):
			var src_glb := ProjectSettings.globalize_path(FOREST_GRID_DIR + "/" + f)
			var dst_glb := ProjectSettings.globalize_path(DESERT_GRID_DIR + "/" + f)
			if not FileAccess.file_exists(dst_glb):
				DirAccess.copy_absolute(src_glb, dst_glb)
		elif f.ends_with(".png"):
			var src_img := Image.new()
			var src_tex: Texture2D = load(FOREST_GRID_DIR + "/" + f)
			if src_tex != null and src_tex.get_image() != null:
				src_img = src_tex.get_image()
			else:
				src_img.load(ProjectSettings.globalize_path(FOREST_GRID_DIR + "/" + f))
			var dst_img := _convert_forest_tile_image(f, src_img)
			var dst_abs := ProjectSettings.globalize_path(DESERT_GRID_DIR + "/" + f)
			dst_img.save_png(dst_abs)
			tex_map[f] = ImageTexture.create_from_image(dst_img)

	var forest_lib: MeshLibrary = load(FOREST_MESHLIB)
	if forest_lib == null:
		push_error("Không tải được " + FOREST_MESHLIB)
		return ERR_CANT_OPEN

	var desert_lib := MeshLibrary.new()
	for id: int in forest_lib.get_item_list():
		var item_name := forest_lib.get_item_name(id)
		desert_lib.create_item(id)
		desert_lib.set_item_name(id, item_name)
		desert_lib.set_item_mesh_transform(id, forest_lib.get_item_mesh_transform(id))
		desert_lib.set_item_shapes(id, forest_lib.get_item_shapes(id))

		var orig_mesh: ArrayMesh = forest_lib.get_item_mesh(id)
		if orig_mesh != null:
			var new_mesh: ArrayMesh = orig_mesh.duplicate(true)
			var png_name := "%s_%s.png" % [item_name, item_name]
			var mat := StandardMaterial3D.new()
			mat.resource_name = item_name
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.roughness = 0.85
			mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			var res_png := DESERT_GRID_DIR + "/" + png_name
			if ResourceLoader.exists(res_png):
				mat.albedo_texture = load(res_png)
			elif tex_map.has(png_name):
				mat.albedo_texture = tex_map[png_name]
			if new_mesh.get_surface_count() > 0:
				new_mesh.surface_set_material(0, mat)
			desert_lib.set_item_mesh(id, new_mesh)

	var err := ResourceSaver.save(desert_lib, DESERT_MESHLIB)
	if err != OK:
		push_error("Lưu %s thất bại: %d" % [DESERT_MESHLIB, err])
		return err

	var lib_scene: PackedScene = load(FOREST_LIB_TSCN)
	if lib_scene != null:
		var root := lib_scene.instantiate()
		root.name = "DesertLibrary"
		for child in root.get_children():
			if child is MeshInstance3D:
				var mi := child as MeshInstance3D
				var id := desert_lib.find_item_by_name(mi.name)
				if id >= 0:
					mi.mesh = desert_lib.get_item_mesh(id)
		var packed := PackedScene.new()
		if packed.pack(root) == OK:
			ResourceSaver.save(packed, DESERT_LIB_TSCN)
		root.free()

	return OK


static func _convert_forest_tile_image(filename: String, src: Image) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)

	if filename.begins_with("floor_ground_0"):
		for y in h:
			for x in w:
				img.set_pixel(x, y, _sand_ripple_color(x, y, w, h))
		return img

	if filename.begins_with("floor_ground_1"):
		for y in h:
			for x in w:
				img.set_pixel(x, y, _sand_ripple_color(x, y, w, h))
		var pebbles := [
			Vector3(0.22, 0.65, 0.08),
			Vector3(0.35, 0.72, 0.05),
			Vector3(0.45, 0.54, 0.06),
			Vector3(0.18, 0.84, 0.06),
			Vector3(0.50, 0.82, 0.07),
		]
		for p: Vector3 in pebbles:
			_draw_pebble(img, int(p.x * w), int(p.y * h), maxi(2, int(p.z * w)))
		return img

	if filename.begins_with("floor_ground_2"):
		for y in h:
			for x in w:
				var base := _sand_ripple_color(x, y, w, h)
				var u := float(x) / float(w)
				var v := float(y) / float(h)
				var dx := (u - 0.32) * 1.15
				var dy := (v - 0.70) * 1.15
				var dist := sqrt(dx * dx + dy * dy) + 0.04 * sin(u * 25.0 + v * 19.0)
				if dist < 0.24:
					var cell := sin(u * 42.0 + sin(v * 30.0)) * cos(v * 42.0 + cos(u * 28.0))
					if absf(cell) < 0.16:
						img.set_pixel(x, y, C_ROCK_DEEP)
					else:
						img.set_pixel(x, y, C_ROCK_DARK.lerp(C_ROCK_MID, clampf(cell + 0.5, 0.0, 1.0)))
				elif dist < 0.28:
					img.set_pixel(x, y, C_SAND_DARK)
				else:
					img.set_pixel(x, y, base)
		return img

	if filename.begins_with("floor_ground_3"):
		for y in h:
			for x in w:
				img.set_pixel(x, y, _sand_ripple_color(x, y, w, h))
		var small_stones := [
			Vector3(0.32, 0.62, 0.05),
			Vector3(0.42, 0.68, 0.04),
			Vector3(0.26, 0.80, 0.05),
		]
		for p: Vector3 in small_stones:
			_draw_pebble(img, int(p.x * w), int(p.y * h), maxi(2, int(p.z * w)))
		return img

	if filename.begins_with("floor_path_"):
		for y in h:
			for x in w:
				var c := src.get_pixel(x, y)
				if c.g > c.r * 1.08 and c.g > c.b * 1.05:
					var base_sand := _sand_ripple_color(x, y, w, h)
					var lum := clampf((c.g - 0.18) / 0.68, 0.0, 1.0)
					if lum > 0.72:
						base_sand = base_sand.lerp(C_SAND_LIGHT, 0.55)
					elif lum < 0.35:
						base_sand = base_sand.lerp(C_SAND_DARK, 0.55)
					img.set_pixel(x, y, base_sand)
				else:
					var u := float(x) / float(maxi(w, 1))
					var v := float(y) / float(maxi(h, 1))
					var cobble := sin(u * 36.0 + sin(v * 24.0)) * cos(v * 36.0 + cos(u * 24.0))
					var col := C_ROCK_MID.lerp(C_ROCK_MAIN, clampf(cobble + 0.5, 0.0, 1.0))
					if absf(cobble) < 0.14:
						col = C_ROCK_DARK
					img.set_pixel(x, y, col)
		return img

	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			if c.a < 0.01:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			if c.r < 0.03 and c.g < 0.03 and c.b < 0.03:
				img.set_pixel(x, y, c)
				continue

			if c.g > c.r * 1.08 and c.g > c.b * 1.05:
				var lum := clampf((c.g - 0.18) / 0.68, 0.0, 1.0)
				var ripple := 0.5 + 0.5 * sin((float(x) / float(w) + float(y) / float(h)) * TAU * 3.0)
				var sand := C_SAND_DARK.lerp(C_SAND_MAIN, clampf(lum * 1.25, 0.0, 1.0))
				if lum > 0.72:
					sand = C_SAND_MAIN.lerp(C_SAND_LIGHT, (lum - 0.72) / 0.28)
				else:
					sand = sand.lerp(C_SAND_WAVE, ripple * 0.35)
				img.set_pixel(x, y, Color(sand.r, sand.g, sand.b, c.a))
			else:
				var lum := clampf((c.r - 0.15) / 0.58, 0.0, 1.0)
				var stripe := 0.5 + 0.5 * sin(float(y) / float(maxi(h, 1)) * TAU * 4.0)
				var rock: Color
				if lum < 0.30:
					rock = C_ROCK_DEEP.lerp(C_ROCK_DARK, lum / 0.30)
				elif lum < 0.62:
					rock = C_ROCK_DARK.lerp(C_ROCK_MID, (lum - 0.30) / 0.32)
				elif lum < 0.85:
					rock = C_ROCK_MID.lerp(C_ROCK_MAIN, (lum - 0.62) / 0.23)
				else:
					rock = C_ROCK_MAIN.lerp(C_ROCK_HIGH, (lum - 0.85) / 0.15)
				rock = rock.lerp(C_ROCK_HIGH, stripe * 0.08)
				img.set_pixel(x, y, Color(rock.r, rock.g, rock.b, c.a))

	return img


static func _sand_ripple_color(x: int, y: int, w: int, h: int) -> Color:
	var u := float(x) / float(maxi(w, 1))
	var v := float(y) / float(maxi(h, 1))
	var wave := sin((u * 2.0 + v * 2.0 + 0.06 * sin(u * TAU * 2.0)) * TAU)
	if wave > 0.45:
		return C_SAND_LIGHT
	elif wave < -0.35:
		return C_SAND_WAVE
	return C_SAND_MAIN


static func _draw_pebble(img: Image, cx: int, cy: int, r: int) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var px := cx + dx
			var py := cy + dy
			if px < 0 or px >= w or py < 0 or py >= h:
				continue
			var d := sqrt(float(dx * dx + dy * dy)) / float(maxi(r, 1))
			if d <= 1.0:
				var col := C_ROCK_HIGH if (dx + dy) < 0 else C_ROCK_MID
				if d > 0.78:
					col = C_ROCK_DARK
				img.set_pixel(px, py, col)


# =====================================================================
# 2. Sinh Mesh 3D Low-Poly & Scene Vật Thể Sa Mạc + Kim Tự Tháp
# =====================================================================

static func _build_models_and_scenes() -> Error:
	var shader: Shader = load(FOLIAGE_SHADER)
	var mat_sway := ShaderMaterial.new()
	mat_sway.shader = shader
	mat_sway.set_shader_parameter("wind_sway", 0.09)
	mat_sway.set_shader_parameter("sway_start_y", 0.35)

	var mat_rigid := ShaderMaterial.new()
	mat_rigid.shader = shader
	mat_rigid.set_shader_parameter("wind_sway", 0.0)
	mat_rigid.set_shader_parameter("tint_variation", 0.08)

	# 1..14: Thực vật & đá sa mạc
	var palm_mesh := _mesh_palm(mat_sway)
	ResourceSaver.save(palm_mesh, MODELS_DIR + "/palm_mesh.tres")

	var saguaro_mesh := _mesh_saguaro(mat_rigid)
	ResourceSaver.save(saguaro_mesh, MODELS_DIR + "/saguaro_mesh.tres")

	var barrel_mesh := _mesh_barrel_cluster(mat_rigid)
	ResourceSaver.save(barrel_mesh, MODELS_DIR + "/barrel_cactus_mesh.tres")

	var prickly_mesh := _mesh_prickly_pear(mat_rigid)
	ResourceSaver.save(prickly_mesh, MODELS_DIR + "/prickly_pear_mesh.tres")

	var agave_mesh := _mesh_agave(mat_sway)
	ResourceSaver.save(agave_mesh, MODELS_DIR + "/agave_mesh.tres")

	var dead_tree_mesh := _mesh_dead_tree(mat_rigid)
	ResourceSaver.save(dead_tree_mesh, MODELS_DIR + "/dead_tree_mesh.tres")

	var stump_mesh := _mesh_stump(mat_rigid)
	ResourceSaver.save(stump_mesh, MODELS_DIR + "/desert_stump_mesh.tres")

	var grass_mesh := _mesh_desert_grass(mat_sway)
	ResourceSaver.save(grass_mesh, MODELS_DIR + "/desert_grass_mesh.tres")

	var tumble_mesh := _mesh_tumbleweed(mat_sway)
	ResourceSaver.save(tumble_mesh, MODELS_DIR + "/tumbleweed_mesh.tres")

	var pillar_rock_mesh := _mesh_sandstone_pillar(mat_rigid)
	ResourceSaver.save(pillar_rock_mesh, MODELS_DIR + "/sandstone_pillar_mesh.tres")

	var boulder_mesh := _mesh_sandstone_boulder(mat_rigid)
	ResourceSaver.save(boulder_mesh, MODELS_DIR + "/sandstone_boulder_mesh.tres")

	var skull_mesh := _mesh_desert_skull(mat_rigid)
	ResourceSaver.save(skull_mesh, MODELS_DIR + "/desert_skull_mesh.tres")

	var ruin_mesh := _mesh_ruin_pillar(mat_rigid)
	ResourceSaver.save(ruin_mesh, MODELS_DIR + "/ruin_pillar_mesh.tres")

	var border_bush_mesh := _mesh_border_bush(mat_sway)
	ResourceSaver.save(border_bush_mesh, MODELS_DIR + "/desert_border_bush_mesh.tres")

	# 15..21: Vật thể Kim Tự Tháp (Tượng thần, Đuốc, Bẫy chông, Rương, Xương người, Quan tài, Bình cổ)
	var statue_mesh := _mesh_anubis_statue(mat_rigid)
	ResourceSaver.save(statue_mesh, MODELS_DIR + "/anubis_statue_mesh.tres")

	var torch_base_mesh := _mesh_torch_brazier(mat_rigid)
	var torch_flame_mesh := _mesh_torch_flame()
	ResourceSaver.save(torch_base_mesh, MODELS_DIR + "/pyramid_torch_mesh.tres")
	ResourceSaver.save(torch_flame_mesh, MODELS_DIR + "/torch_flame_mesh.tres")

	var trap_base_mesh := _mesh_spike_trap_base(mat_rigid)
	var trap_spikes_mesh := _mesh_spike_trap_spikes(mat_rigid)
	ResourceSaver.save(trap_base_mesh, MODELS_DIR + "/spike_trap_base_mesh.tres")
	ResourceSaver.save(trap_spikes_mesh, MODELS_DIR + "/spike_trap_spikes_mesh.tres")

	var chest_base_mesh := _mesh_chest_base(mat_rigid)
	var chest_lid_mesh := _mesh_chest_lid(mat_rigid)
	ResourceSaver.save(chest_base_mesh, MODELS_DIR + "/chest_base_mesh.tres")
	ResourceSaver.save(chest_lid_mesh, MODELS_DIR + "/chest_lid_mesh.tres")

	var skeleton_mesh := _mesh_human_skeleton(mat_rigid)
	ResourceSaver.save(skeleton_mesh, MODELS_DIR + "/human_skeleton_mesh.tres")

	var sarcophagus_mesh := _mesh_sarcophagus(mat_rigid)
	ResourceSaver.save(sarcophagus_mesh, MODELS_DIR + "/sarcophagus_mesh.tres")

	var jars_mesh := _mesh_canopic_jars(mat_rigid)
	ResourceSaver.save(jars_mesh, MODELS_DIR + "/canopic_jars_mesh.tres")

	# 22..29: Bộ Khối Nhà Bỏ Hoang Lắp Ghép 2×2×2 m (tương tự khối đất GridMap) & Lều Du Mục Rách tỉ lệ chuẩn với Player
	var house_blocks := _build_modular_house_block_meshes(mat_rigid)
	for bname: String in house_blocks:
		ResourceSaver.save(house_blocks[bname], MODELS_DIR + "/" + bname + "_mesh.tres")
	_append_house_blocks_to_meshlib(house_blocks)

	var house_a_mesh := _mesh_ruined_house_a(mat_rigid)
	ResourceSaver.save(house_a_mesh, MODELS_DIR + "/ruined_house_a_mesh.tres")

	var house_b_mesh := _mesh_ruined_house_b(mat_rigid)
	ResourceSaver.save(house_b_mesh, MODELS_DIR + "/ruined_house_b_mesh.tres")

	var tent_large_mesh := _mesh_torn_tent_large(mat_sway)
	ResourceSaver.save(tent_large_mesh, MODELS_DIR + "/torn_tent_large_mesh.tres")

	var tent_small_mesh := _mesh_torn_tent_small(mat_sway)
	ResourceSaver.save(tent_small_mesh, MODELS_DIR + "/torn_tent_small_mesh.tres")

	var dry_well_mesh := _mesh_desert_dry_well(mat_rigid)
	ResourceSaver.save(dry_well_mesh, MODELS_DIR + "/desert_dry_well_mesh.tres")

	var ruined_crates_mesh := _mesh_desert_ruined_crates(mat_rigid)
	ResourceSaver.save(ruined_crates_mesh, MODELS_DIR + "/desert_ruined_crates_mesh.tres")

	var broken_fence_mesh := _mesh_desert_broken_fence(mat_sway)
	ResourceSaver.save(broken_fence_mesh, MODELS_DIR + "/desert_broken_fence_mesh.tres")

	var campfire_mesh := _mesh_desert_extinguished_campfire(mat_rigid)
	ResourceSaver.save(campfire_mesh, MODELS_DIR + "/desert_extinguished_campfire_mesh.tres")

	# 30..44: 15 Assets mới cho Bản Đồ Hoang Mạc & Cổ Tích (Địa danh mới + Cơ quan giải đố mới)
	var watchtower_mesh := _mesh_ancient_watchtower(mat_rigid)
	ResourceSaver.save(watchtower_mesh, MODELS_DIR + "/ancient_watchtower_mesh.tres")

	var bridge_mesh := _mesh_suspension_bridge(mat_rigid)
	ResourceSaver.save(bridge_mesh, MODELS_DIR + "/suspension_bridge_mesh.tres")

	var cyan_stone_mesh := _mesh_stepping_stone_cyan(mat_rigid)
	ResourceSaver.save(cyan_stone_mesh, MODELS_DIR + "/stepping_stone_cyan_mesh.tres")

	var purple_gate_mesh := _mesh_purple_ancient_gate(mat_rigid)
	ResourceSaver.save(purple_gate_mesh, MODELS_DIR + "/purple_ancient_gate_mesh.tres")

	var temple_mesh := _mesh_sandstone_temple(mat_rigid)
	ResourceSaver.save(temple_mesh, MODELS_DIR + "/sandstone_temple_mesh.tres")

	var zip_pole_mesh := _mesh_zipline_pole(mat_rigid)
	var zip_trolley_mesh := _mesh_zipline_trolley(mat_rigid)
	ResourceSaver.save(zip_pole_mesh, MODELS_DIR + "/zipline_pole_mesh.tres")
	ResourceSaver.save(zip_trolley_mesh, MODELS_DIR + "/zipline_trolley_mesh.tres")

	var waterfall_mesh := _mesh_desert_waterfall()
	ResourceSaver.save(waterfall_mesh, MODELS_DIR + "/desert_waterfall_mesh.tres")

	var pier_mesh := _mesh_broken_wooden_pier(mat_rigid)
	ResourceSaver.save(pier_mesh, MODELS_DIR + "/broken_wooden_pier_mesh.tres")

	var totem_base_mesh := _mesh_sun_moon_totem_base(mat_rigid)
	var totem_ring_mesh := _mesh_sun_moon_totem_ring(mat_rigid)
	var totem_orb_mesh := _mesh_sun_moon_totem_orb()
	ResourceSaver.save(totem_base_mesh, MODELS_DIR + "/sun_moon_totem_base_mesh.tres")
	ResourceSaver.save(totem_ring_mesh, MODELS_DIR + "/sun_moon_totem_ring_mesh.tres")
	ResourceSaver.save(totem_orb_mesh, MODELS_DIR + "/sun_moon_totem_orb_mesh.tres")

	var mirror_base_mesh := _mesh_solar_mirror_base(mat_rigid)
	var mirror_frame_mesh := _mesh_solar_mirror_frame(mat_rigid)
	ResourceSaver.save(mirror_base_mesh, MODELS_DIR + "/solar_mirror_base_mesh.tres")
	ResourceSaver.save(mirror_frame_mesh, MODELS_DIR + "/solar_mirror_frame_mesh.tres")

	var obelisk_base_mesh := _mesh_light_obelisk_base(mat_rigid)
	var obelisk_crystal_mesh := _mesh_light_obelisk_crystal()
	ResourceSaver.save(obelisk_base_mesh, MODELS_DIR + "/light_obelisk_base_mesh.tres")
	ResourceSaver.save(obelisk_crystal_mesh, MODELS_DIR + "/light_obelisk_crystal_mesh.tres")

	var quicksand_mesh := _mesh_quicksand_pit()
	ResourceSaver.save(quicksand_mesh, MODELS_DIR + "/quicksand_pit_mesh.tres")

	var geyser_base_mesh := _mesh_sand_geyser_base(mat_rigid)
	var geyser_plume_mesh := _mesh_sand_geyser_plume()
	ResourceSaver.save(geyser_base_mesh, MODELS_DIR + "/sand_geyser_base_mesh.tres")
	ResourceSaver.save(geyser_plume_mesh, MODELS_DIR + "/sand_geyser_plume_mesh.tres")

	var chime_base_mesh := _mesh_wind_chime_base(mat_rigid)
	var chime_tubes_mesh := _mesh_wind_chime_tubes(mat_rigid)
	ResourceSaver.save(chime_base_mesh, MODELS_DIR + "/wind_chime_base_mesh.tres")
	ResourceSaver.save(chime_tubes_mesh, MODELS_DIR + "/wind_chime_tubes_mesh.tres")

	var dial_base_mesh := _mesh_hieroglyph_dial_base(mat_rigid)
	var dial_drum_mesh := _mesh_hieroglyph_dial_drum(mat_rigid)
	ResourceSaver.save(dial_base_mesh, MODELS_DIR + "/hieroglyph_dial_base_mesh.tres")
	ResourceSaver.save(dial_drum_mesh, MODELS_DIR + "/hieroglyph_dial_drum_mesh.tres")

	# 45..54: 10 Assets Xe Kéo & Sạp Chợ Sa Mạc (Bazaar & Trading Post)
	var cart_barrel_mesh := _mesh_desert_cart_barrel(mat_rigid)
	ResourceSaver.save(cart_barrel_mesh, MODELS_DIR + "/desert_cart_barrel_mesh.tres")

	var cart_supplies_mesh := _mesh_desert_cart_supplies(mat_rigid)
	ResourceSaver.save(cart_supplies_mesh, MODELS_DIR + "/desert_cart_supplies_mesh.tres")

	var cart_empty_mesh := _mesh_desert_cart_empty(mat_rigid)
	ResourceSaver.save(cart_empty_mesh, MODELS_DIR + "/desert_cart_empty_mesh.tres")

	var barrel_stack_mesh := _mesh_desert_barrel_stack(mat_rigid)
	ResourceSaver.save(barrel_stack_mesh, MODELS_DIR + "/desert_barrel_stack_mesh.tres")

	var supply_pile_mesh := _mesh_desert_supply_pile(mat_rigid)
	ResourceSaver.save(supply_pile_mesh, MODELS_DIR + "/desert_supply_pile_mesh.tres")

	var pottery_group_mesh := _mesh_desert_pottery_group(mat_rigid)
	ResourceSaver.save(pottery_group_mesh, MODELS_DIR + "/desert_pottery_group_mesh.tres")

	var stall_mesh := _mesh_desert_market_stall(mat_rigid, mat_sway)
	ResourceSaver.save(stall_mesh, MODELS_DIR + "/desert_market_stall_mesh.tres")

	var stall_stocked_mesh := _mesh_desert_market_stall_stocked(mat_rigid, mat_sway)
	ResourceSaver.save(stall_stocked_mesh, MODELS_DIR + "/desert_market_stall_stocked_mesh.tres")

	var stall_single_mesh := _mesh_desert_market_stall_single(mat_rigid, mat_sway)
	ResourceSaver.save(stall_single_mesh, MODELS_DIR + "/desert_market_stall_single_mesh.tres")

	var canopy_mesh := _mesh_desert_market_canopy(mat_rigid, mat_sway)
	ResourceSaver.save(canopy_mesh, MODELS_DIR + "/desert_market_canopy_mesh.tres")

	# Lưu các scene (.tscn) trong entities/objects/desert/
	_save_desert_tree_scene(palm_mesh, saguaro_mesh, dead_tree_mesh, border_bush_mesh)
	_save_static_prop_scene("PalmTree3D", OBJECTS_DIR + "/palm_tree_3d.tscn", palm_mesh, _cyl_shape(0.42, 4.5), Vector3(0, 2.25, 0))
	_save_static_prop_scene("CactusSaguaro", OBJECTS_DIR + "/cactus_saguaro.tscn", saguaro_mesh, _cyl_shape(0.45, 4.2), Vector3(0, 2.1, 0))
	_save_static_prop_scene("CactusCluster", OBJECTS_DIR + "/cactus_cluster.tscn", barrel_mesh, _cyl_shape(0.75, 1.3), Vector3(0, 0.65, 0))
	_save_static_prop_scene("CactusPrickly", OBJECTS_DIR + "/cactus_prickly.tscn", prickly_mesh, _cyl_shape(0.7, 1.6), Vector3(0, 0.8, 0))
	_save_static_prop_scene("AgavePlant", OBJECTS_DIR + "/agave_plant.tscn", agave_mesh, _cyl_shape(0.75, 1.1), Vector3(0, 0.55, 0))
	_save_static_prop_scene("DeadTree", OBJECTS_DIR + "/dead_tree.tscn", dead_tree_mesh, _cyl_shape(0.45, 3.2), Vector3(0, 1.6, 0))
	_save_static_prop_scene("DesertStump", OBJECTS_DIR + "/desert_stump.tscn", stump_mesh, _cyl_shape(0.65, 0.9), Vector3(0, 0.45, 0))
	_save_decor_scene("DesertGrass", OBJECTS_DIR + "/desert_grass.tscn", grass_mesh)
	_save_static_prop_scene("Tumbleweed", OBJECTS_DIR + "/tumbleweed.tscn", tumble_mesh, _sphere_shape(0.55), Vector3(0, 0.55, 0))
	_save_static_prop_scene("SandstonePillar", OBJECTS_DIR + "/sandstone_pillar.tscn", pillar_rock_mesh, _box_shape(Vector3(1.9, 2.6, 1.7)), Vector3(0, 1.3, 0))
	_save_static_prop_scene("SandstoneBoulder", OBJECTS_DIR + "/sandstone_boulder.tscn", boulder_mesh, _sphere_shape(0.95), Vector3(0, 0.6, 0))
	_save_static_prop_scene("DesertSkull", OBJECTS_DIR + "/desert_skull.tscn", skull_mesh, _box_shape(Vector3(1.2, 0.7, 1.2)), Vector3(0, 0.35, 0))
	_save_static_prop_scene("RuinPillar", OBJECTS_DIR + "/ruin_pillar.tscn", ruin_mesh, _cyl_shape(0.65, 3.6), Vector3(0, 1.8, 0))

	# Các scene cho Khu Vực Kim Tự Tháp
	_save_static_prop_scene("PyramidStatue", OBJECTS_DIR + "/pyramid_statue.tscn", statue_mesh, _box_shape(Vector3(1.3, 3.6, 1.5)), Vector3(0, 1.8, 0))
	_save_pyramid_torch_scene(torch_base_mesh, torch_flame_mesh)
	_save_pyramid_spike_trap_scene(trap_base_mesh, trap_spikes_mesh)
	_save_pyramid_chest_scene(chest_base_mesh, chest_lid_mesh)
	_save_static_prop_scene("PyramidSkeleton", OBJECTS_DIR + "/pyramid_skeleton.tscn", skeleton_mesh, _box_shape(Vector3(1.3, 0.45, 1.5)), Vector3(0, 0.22, 0))
	_save_static_prop_scene("PyramidSarcophagus", OBJECTS_DIR + "/pyramid_sarcophagus.tscn", sarcophagus_mesh, _box_shape(Vector3(1.5, 1.2, 2.5)), Vector3(0, 0.6, 0))
	_save_static_prop_scene("PyramidCanopicJars", OBJECTS_DIR + "/pyramid_canopic_jars.tscn", jars_mesh, _cyl_shape(0.55, 0.85), Vector3(0, 0.42, 0))

	# Các scene Nhà Bỏ Hoang dạng khối (cho phép chỉnh độ dài/rộng/cao tùy thích) & Lều Du Mục Rách tỉ lệ chuẩn Player
	_save_modular_house_scene("DesertModularHouse", OBJECTS_DIR + "/desert_modular_house.tscn", 4, 2, 2, 2)
	_save_modular_house_scene("RuinedHouseA", OBJECTS_DIR + "/ruined_house_a.tscn", 3, 2, 2, 0)
	_save_modular_house_scene("RuinedHouseB", OBJECTS_DIR + "/ruined_house_b.tscn", 3, 2, 2, 1)
	_save_static_prop_scene("TornTentLarge", OBJECTS_DIR + "/torn_tent_large.tscn", tent_large_mesh, _box_shape(Vector3(6.0, 4.2, 4.4)), Vector3(0, 2.1, 0))
	_save_static_prop_scene("TornTentSmall", OBJECTS_DIR + "/torn_tent_small.tscn", tent_small_mesh, _box_shape(Vector3(4.2, 3.1, 3.4)), Vector3(0, 1.55, 0))
	_save_static_prop_scene("DesertDryWell", OBJECTS_DIR + "/desert_dry_well.tscn", dry_well_mesh, _cyl_shape(1.4, 3.8), Vector3(0, 1.9, 0))
	_save_static_prop_scene("DesertRuinedCrates", OBJECTS_DIR + "/desert_ruined_crates.tscn", ruined_crates_mesh, _box_shape(Vector3(2.3, 1.3, 2.0)), Vector3(0, 0.65, 0))
	_save_static_prop_scene("DesertBrokenFence", OBJECTS_DIR + "/desert_broken_fence.tscn", broken_fence_mesh, _box_shape(Vector3(3.8, 2.0, 0.65)), Vector3(0, 1.0, 0))
	_save_static_prop_scene("DesertExtinguishedCampfire", OBJECTS_DIR + "/desert_extinguished_campfire.tscn", campfire_mesh, _cyl_shape(0.95, 1.7), Vector3(0, 0.85, 0))

	# Lưu 15 scene mới (.tscn) cho Bản Đồ Hoang Mạc & Cổ Tích
	_save_static_prop_scene("AncientWatchtower", OBJECTS_DIR + "/ancient_watchtower.tscn", watchtower_mesh, _box_shape(Vector3(5.6, 9.8, 5.6)), Vector3(0, 4.9, 0))
	_save_static_prop_scene("SuspensionBridge", OBJECTS_DIR + "/suspension_bridge.tscn", bridge_mesh, _box_shape(Vector3(2.8, 0.36, 8.0)), Vector3(0, 0.18, 0))
	_save_stepping_stone_cyan_scene(cyan_stone_mesh)
	_save_purple_ancient_gate_scene(purple_gate_mesh)
	_save_sandstone_temple_scene(temple_mesh)
	_save_ancient_zipline_scene(zip_pole_mesh, zip_trolley_mesh)
	_save_decor_scene("DesertWaterfall", OBJECTS_DIR + "/desert_waterfall.tscn", waterfall_mesh)
	_save_static_prop_scene("BrokenWoodenPier", OBJECTS_DIR + "/broken_wooden_pier.tscn", pier_mesh, _box_shape(Vector3(2.6, 0.45, 6.4)), Vector3(0, 0.72, 0))
	_save_sun_moon_totem_scene(totem_base_mesh, totem_ring_mesh, totem_orb_mesh)
	_save_solar_mirror_scene(mirror_base_mesh, mirror_frame_mesh)
	_save_light_obelisk_scene(obelisk_base_mesh, obelisk_crystal_mesh)
	_save_quicksand_pit_scene(quicksand_mesh)
	_save_sand_geyser_scene(geyser_base_mesh, geyser_plume_mesh)
	_save_wind_chime_totem_scene(chime_base_mesh, chime_tubes_mesh)
	_save_hieroglyph_dial_scene(dial_base_mesh, dial_drum_mesh)

	# Lưu 10 scene Xe Kéo & Sạp Chợ Sa Mạc (.tscn)
	_save_static_prop_scene("DesertCartBarrel", OBJECTS_DIR + "/desert_cart_barrel.tscn", cart_barrel_mesh, _box_shape(Vector3(1.8, 1.45, 3.2)), Vector3(0, 0.72, -0.2))
	_save_static_prop_scene("DesertCartSupplies", OBJECTS_DIR + "/desert_cart_supplies.tscn", cart_supplies_mesh, _box_shape(Vector3(1.8, 1.45, 3.2)), Vector3(0, 0.72, -0.2))
	_save_static_prop_scene("DesertCartEmpty", OBJECTS_DIR + "/desert_cart_empty.tscn", cart_empty_mesh, _box_shape(Vector3(1.8, 1.15, 3.2)), Vector3(0, 0.58, -0.2))
	_save_static_prop_scene("DesertBarrelStack", OBJECTS_DIR + "/desert_barrel_stack.tscn", barrel_stack_mesh, _box_shape(Vector3(2.35, 1.40, 1.35)), Vector3(0, 0.70, 0))
	_save_static_prop_scene("DesertSupplyPile", OBJECTS_DIR + "/desert_supply_pile.tscn", supply_pile_mesh, _box_shape(Vector3(1.85, 0.90, 1.40)), Vector3(0, 0.45, 0))
	_save_static_prop_scene("DesertPotteryGroup", OBJECTS_DIR + "/desert_pottery_group.tscn", pottery_group_mesh, _cyl_shape(0.65, 0.90), Vector3(0, 0.45, 0))
	_save_static_prop_scene("DesertMarketStall", OBJECTS_DIR + "/desert_market_stall.tscn", stall_mesh, _box_shape(Vector3(2.9, 2.7, 1.8)), Vector3(0, 1.35, 0))
	_save_static_prop_scene("DesertMarketStallStocked", OBJECTS_DIR + "/desert_market_stall_stocked.tscn", stall_stocked_mesh, _box_shape(Vector3(3.2, 2.7, 1.9)), Vector3(0, 1.35, 0))
	_save_static_prop_scene("DesertMarketStallSingle", OBJECTS_DIR + "/desert_market_stall_single.tscn", stall_single_mesh, _box_shape(Vector3(2.9, 2.7, 1.8)), Vector3(0, 1.35, 0))
	_save_market_canopy_scene(canopy_mesh)

	return OK


static func _is_preserved_scene(path: String) -> bool:
	if GLB_PRESERVED_SCENES.has(path) or GLB_PRESERVED_SCENES.has(path.get_file()):
		return true
	var res_path := OBJECTS_DIR + "/" + path.get_file()
	return GLB_PRESERVED_SCENES.has(res_path)


static func _save_desert_tree_scene(palm: ArrayMesh, saguaro: ArrayMesh, dead: ArrayMesh, bush: ArrayMesh) -> void:
	var tree_path := OBJECTS_DIR + "/desert_tree.tscn"
	if _is_preserved_scene(tree_path):
		return
	var root := StaticBody3D.new()
	root.name = "DesertTree"
	root.collision_mask = 0
	root.set_script(load("res://entities/objects/desert/desert_tree.gd"))

	var n_palm := MeshInstance3D.new()
	n_palm.name = "Palm"
	n_palm.mesh = palm
	root.add_child(n_palm)
	n_palm.owner = root

	var n_sag := MeshInstance3D.new()
	n_sag.name = "Saguaro"
	n_sag.mesh = saguaro
	n_sag.visible = false
	root.add_child(n_sag)
	n_sag.owner = root

	var n_dead := MeshInstance3D.new()
	n_dead.name = "DeadTree"
	n_dead.mesh = dead
	n_dead.visible = false
	root.add_child(n_dead)
	n_dead.owner = root

	var n_bush := MeshInstance3D.new()
	n_bush.name = "Bush"
	n_bush.mesh = bush
	n_bush.visible = false
	root.add_child(n_bush)
	n_bush.owner = root

	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	col.position = Vector3(0, 8, 0)
	col.shape = _box_shape(Vector3(2, 16, 2))
	root.add_child(col)
	col.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/desert_tree.tscn")
	root.free()


static func _save_static_prop_scene(node_name: String, path: String, mesh: ArrayMesh, shape: Shape3D, shape_pos: Vector3) -> void:
	if _is_preserved_scene(path):
		return
	var root := StaticBody3D.new()
	root.name = node_name

	var mi := MeshInstance3D.new()
	mi.name = "Visual"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = shape
	cs.position = shape_pos
	root.add_child(cs)
	cs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, path)
	root.free()


static func _save_decor_scene(node_name: String, path: String, mesh: ArrayMesh) -> void:
	if _is_preserved_scene(path):
		return
	var root := Node3D.new()
	root.name = node_name

	var mi := MeshInstance3D.new()
	mi.name = "Visual"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, path)
	root.free()


static func _save_pyramid_torch_scene(base_mesh: ArrayMesh, flame_mesh: ArrayMesh) -> void:
	var root := StaticBody3D.new()
	root.name = "PyramidTorch"
	root.set_script(load("res://entities/objects/desert/pyramid_torch.gd"))

	var vis := MeshInstance3D.new()
	vis.name = "Brazier"
	vis.mesh = base_mesh
	root.add_child(vis)
	vis.owner = root

	var flame := MeshInstance3D.new()
	flame.name = "Flame"
	flame.mesh = flame_mesh
	flame.position = Vector3(0, 1.72, 0)
	root.add_child(flame)
	flame.owner = root

	var light := OmniLight3D.new()
	light.name = "OmniLight3D"
	light.position = Vector3(0, 2.25, 0)
	light.light_color = Color(1.0, 0.68, 0.28)
	light.light_energy = 1.45
	light.omni_range = 9.5
	root.add_child(light)
	light.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = _cyl_shape(0.40, 1.9)
	cs.position = Vector3(0, 0.95, 0)
	root.add_child(cs)
	cs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/pyramid_torch.tscn")
	root.free()


static func _save_pyramid_spike_trap_scene(base_mesh: ArrayMesh, spikes_mesh: ArrayMesh) -> void:
	var root := Node3D.new()
	root.name = "PyramidSpikeTrap"
	root.set_script(load("res://entities/objects/desert/pyramid_spike_trap.gd"))

	var base := MeshInstance3D.new()
	base.name = "BasePlate"
	base.mesh = base_mesh
	root.add_child(base)
	base.owner = root

	var spikes := MeshInstance3D.new()
	spikes.name = "Spikes"
	spikes.mesh = spikes_mesh
	root.add_child(spikes)
	spikes.owner = root

	var area := Area3D.new()
	area.name = "HurtArea"
	area.collision_layer = 0
	area.collision_mask = 15
	root.add_child(area)
	area.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = _box_shape(Vector3(1.55, 0.9, 1.55))
	cs.position = Vector3(0, 0.45, 0)
	area.add_child(cs)
	cs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/pyramid_spike_trap.tscn")
	root.free()


static func _save_pyramid_chest_scene(base_mesh: ArrayMesh, lid_mesh: ArrayMesh) -> void:
	var root := StaticBody3D.new()
	root.name = "PyramidChest"
	root.set_script(load("res://entities/objects/desert/pyramid_chest.gd"))

	var base := MeshInstance3D.new()
	base.name = "Base"
	base.mesh = base_mesh
	root.add_child(base)
	base.owner = root

	var pivot := Node3D.new()
	pivot.name = "LidPivot"
	pivot.position = Vector3(0, 0.56, -0.45)
	root.add_child(pivot)
	pivot.owner = root

	var lid := MeshInstance3D.new()
	lid.name = "Lid"
	lid.mesh = lid_mesh
	pivot.add_child(lid)
	lid.owner = root

	var glow := MeshInstance3D.new()
	glow.name = "TreasureGlow"
	var sm := SphereMesh.new()
	sm.radius = 0.36
	sm.height = 0.35
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.86, 0.25)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.82, 0.20)
	gmat.emission_energy_multiplier = 1.5
	sm.material = gmat
	glow.mesh = sm
	glow.position = Vector3(0, 0.48, 0)
	glow.visible = false
	root.add_child(glow)
	glow.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = _box_shape(Vector3(1.4, 0.95, 0.95))
	cs.position = Vector3(0, 0.48, 0)
	root.add_child(cs)
	cs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/pyramid_chest.tscn")
	root.free()


# =====================================================================
# Hàm dựng lưới 3D chi tiết cho từng vật thể
# =====================================================================

static func _commit_mesh(st: SurfaceTool, mat: Material) -> ArrayMesh:
	st.generate_normals()
	var m := st.commit()
	if mat != null:
		m.surface_set_material(0, mat)
	return m


## 1. Cây Cọ Ốc Đảo 3D
static func _mesh_palm(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var trunk_dark := Color(0.42, 0.25, 0.13)
	var trunk_light := Color(0.56, 0.35, 0.18)
	var segs := 8
	var h_total := 3.9
	var prev_center := Vector3.ZERO
	var prev_r := 0.36
	for i in range(1, segs + 1):
		var t := float(i) / float(segs)
		var y := t * h_total
		var curve_x := sin(t * PI * 0.65) * 0.42
		var cur_center := Vector3(curve_x, y, 0.0)
		var cur_r := lerpf(0.35, 0.20, t)
		var col := trunk_light if i % 2 == 0 else trunk_dark
		_add_frustum_ring(st, prev_center, cur_center, prev_r, cur_r * 1.08, 7, col)
		prev_center = cur_center
		prev_r = cur_r

	var crown := prev_center + Vector3(0, 0.05, 0)
	var coco_col := Color(0.32, 0.18, 0.09)
	for a in [0.4, 2.5, 4.6]:
		_add_octa_sphere(st, crown + Vector3(cos(a) * 0.24, -0.12, sin(a) * 0.24), Vector3(0.16, 0.18, 0.16), coco_col)

	var leaf_bright := Color(0.20, 0.72, 0.27)
	var leaf_mid := Color(0.14, 0.58, 0.23)
	var leaf_dark := Color(0.09, 0.42, 0.18)
	for i in 7:
		var yaw := TAU * float(i) / 7.0 + 0.15
		_add_palm_frond(st, crown, yaw, 1.95, 0.58, 0.25, -0.55, leaf_bright if i % 2 == 0 else leaf_mid, leaf_dark)
	for i in 4:
		var yaw := TAU * float(i) / 4.0 + 0.55
		_add_palm_frond(st, crown + Vector3(0, 0.18, 0), yaw, 1.35, 0.44, 0.52, -0.25, leaf_bright.lightened(0.1), leaf_mid)

	return _commit_mesh(st, mat)


static func _add_palm_frond(st: SurfaceTool, origin: Vector3, yaw: float, length: float, width: float,
		rise: float, droop: float, col_top: Color, col_bot: Color) -> void:
	var dir := Vector3(cos(yaw), 0.0, sin(yaw))
	var side := Vector3(-sin(yaw), 0.0, cos(yaw))
	var steps := 5
	for s in steps:
		var t0 := float(s) / float(steps)
		var t1 := float(s + 1) / float(steps)
		var y0 := sin(t0 * PI) * rise + t0 * t0 * droop
		var y1 := sin(t1 * PI) * rise + t1 * t1 * droop
		var w0 := sin(maxf(t0, 0.08) * PI) * width
		var w1 := sin(t1 * PI) * width
		var c0 := origin + dir * (t0 * length) + Vector3(0, y0 + 0.06, 0)
		var c1 := origin + dir * (t1 * length) + Vector3(0, y1 + 0.06, 0)
		var l0 := c0 - side * w0 + Vector3(0, -w0 * 0.22, 0)
		var r0 := c0 + side * w0 + Vector3(0, -w0 * 0.22, 0)
		var l1 := c1 - side * w1 + Vector3(0, -w1 * 0.22, 0)
		var r1 := c1 + side * w1 + Vector3(0, -w1 * 0.22, 0)
		var col := col_top.lerp(col_bot, t0 * 0.65)
		_add_quad(st, c0, c1, l1, l0, col)
		_add_quad(st, r0, r1, c1, c0, col.darkened(0.08))


## 2. Xương rồng trụ Saguaro 3D
static func _mesh_saguaro(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var c_main := Color(0.18, 0.64, 0.29)
	var c_rib := Color(0.28, 0.76, 0.36)
	var c_dark := Color(0.11, 0.45, 0.22)

	_add_fluted_column(st, Vector3.ZERO, 4.1, 0.36, 0.32, 8, c_main, c_rib)
	_add_octa_sphere(st, Vector3(0, 4.1, 0), Vector3(0.32, 0.26, 0.32), c_rib)

	_add_saguaro_arm(st, Vector3(0.28, 1.7, 0.0), Vector3(1, 0, 0), 0.72, 1.45, 0.24, c_main, c_rib, c_dark)
	_add_saguaro_arm(st, Vector3(-0.26, 2.3, 0.08), Vector3(-0.95, 0, 0.31).normalized(), 0.65, 1.25, 0.22, c_main, c_rib, c_dark)

	var flower_red := Color(0.92, 0.24, 0.30)
	var flower_gold := Color(0.98, 0.82, 0.25)
	_add_octa_sphere(st, Vector3(0, 4.38, 0), Vector3(0.18, 0.14, 0.18), flower_red)
	_add_octa_sphere(st, Vector3(0, 4.48, 0), Vector3(0.09, 0.08, 0.09), flower_gold)
	_add_octa_sphere(st, Vector3(0.28 + 0.72, 1.7 + 1.45 + 0.2, 0), Vector3(0.14, 0.12, 0.14), flower_red)

	return _commit_mesh(st, mat)


static func _add_fluted_column(st: SurfaceTool, base: Vector3, h: float, r0: float, r1: float, ribs: int, c_a: Color, c_b: Color) -> void:
	var n := ribs * 2
	for i in n:
		var a0 := TAU * float(i) / float(n)
		var a1 := TAU * float(i + 1) / float(n)
		var f0 := 1.0 if i % 2 == 0 else 0.84
		var f1 := 1.0 if (i + 1) % 2 == 0 else 0.84
		var b0 := base + Vector3(cos(a0) * r0 * f0, 0.0, sin(a0) * r0 * f0)
		var b1 := base + Vector3(cos(a1) * r0 * f1, 0.0, sin(a1) * r0 * f1)
		var t0 := base + Vector3(cos(a0) * r1 * f0, h, sin(a0) * r1 * f0)
		var t1 := base + Vector3(cos(a1) * r1 * f1, h, sin(a1) * r1 * f1)
		var col := c_b if i % 2 == 0 else c_a
		_add_quad(st, b0, t0, t1, b1, col)


static func _add_saguaro_arm(st: SurfaceTool, start: Vector3, dir: Vector3, out_len: float, up_len: float,
		r: float, c_main: Color, c_rib: Color, c_dark: Color) -> void:
	var elbow := start + dir * out_len + Vector3(0, 0.12, 0)
	_add_frustum_ring(st, start, elbow, r * 0.95, r, 6, c_dark)
	_add_octa_sphere(st, elbow, Vector3(r * 1.05, r * 1.05, r * 1.05), c_main)
	_add_fluted_column(st, elbow, up_len, r, r * 0.9, 6, c_main, c_rib)
	_add_octa_sphere(st, elbow + Vector3(0, up_len, 0), Vector3(r * 0.9, r * 0.8, r * 0.9), c_rib)


## 3. Cụm xương rồng tròn & 3 trụ hoa đỏ
static func _mesh_barrel_cluster(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var c_green := Color(0.18, 0.66, 0.28)
	var c_light := Color(0.32, 0.78, 0.36)
	var c_red := Color(0.88, 0.22, 0.20)
	var c_gold := Color(0.95, 0.82, 0.30)

	_add_fluted_column(st, Vector3(-0.32, 0.0, 0.12), 0.85, 0.42, 0.38, 7, c_green, c_light)
	_add_octa_sphere(st, Vector3(-0.32, 0.82, 0.12), Vector3(0.38, 0.22, 0.38), c_light)
	_add_octa_sphere(st, Vector3(-0.32, 1.02, 0.12), Vector3(0.14, 0.08, 0.14), c_gold)

	var stems := [
		[Vector3(0.36, 0.0, -0.18), 0.95, 0.22],
		[Vector3(0.58, 0.0, 0.20), 0.75, 0.19],
		[Vector3(0.20, 0.0, 0.32), 0.58, 0.18],
	]
	for s in stems:
		var p: Vector3 = s[0]
		var h: float = s[1]
		var r: float = s[2]
		_add_fluted_column(st, p, h, r, r * 0.95, 6, c_green, c_light)
		_add_octa_sphere(st, p + Vector3(0, h + 0.04, 0), Vector3(r * 1.08, 0.14, r * 1.08), c_red)
		_add_octa_sphere(st, p + Vector3(0, h + 0.12, 0), Vector3(r * 0.55, 0.07, r * 0.55), c_gold)

	return _commit_mesh(st, mat)


## 4. Xương rồng tai thỏ / lê gai (Prickly Pear)
static func _mesh_prickly_pear(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var c_pad := Color(0.20, 0.68, 0.30)
	var c_pad2 := Color(0.28, 0.78, 0.38)
	var c_bud := Color(0.82, 0.24, 0.64)

	_add_oriented_ellipsoid(st, Vector3(0, 0.42, 0), Vector3(0.38, 0.46, 0.16), Vector3(0, 0.1, 0), c_pad)
	_add_oriented_ellipsoid(st, Vector3(-0.38, 0.92, 0.04), Vector3(0.32, 0.38, 0.14), Vector3(0, 0.2, 0.42), c_pad2)
	_add_oriented_ellipsoid(st, Vector3(0.36, 0.88, -0.05), Vector3(0.30, 0.36, 0.14), Vector3(0, -0.25, -0.38), c_pad2)
	_add_oriented_ellipsoid(st, Vector3(0.05, 1.18, 0.08), Vector3(0.26, 0.32, 0.13), Vector3(0.15, 0.4, 0.1), c_pad)

	_add_octa_sphere(st, Vector3(-0.56, 1.26, 0.04), Vector3(0.12, 0.14, 0.12), c_bud)
	_add_octa_sphere(st, Vector3(0.52, 1.20, -0.05), Vector3(0.12, 0.14, 0.12), c_bud)
	_add_octa_sphere(st, Vector3(0.08, 1.50, 0.08), Vector3(0.13, 0.15, 0.13), c_bud.lightened(0.12))

	return _commit_mesh(st, mat)


## 5. Cây thùa sa mạc (Agave)
static func _mesh_agave(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var c_outer := Color(0.18, 0.56, 0.44)
	var c_inner := Color(0.28, 0.72, 0.54)
	var c_tip := Color(0.88, 0.70, 0.28)

	for i in 9:
		var yaw := TAU * float(i) / 9.0
		_add_agave_blade(st, Vector3.ZERO, yaw, 0.92, 0.22, 0.42, c_outer, c_tip)
	for i in 6:
		var yaw := TAU * float(i) / 6.0 + 0.32
		_add_agave_blade(st, Vector3(0, 0.08, 0), yaw, 0.68, 0.18, 0.68, c_inner, c_tip)
	_add_cone_simple(st, Vector3(0, 0.1, 0), 0.16, 0.78, 6, c_inner.lightened(0.1))

	return _commit_mesh(st, mat)


static func _add_agave_blade(st: SurfaceTool, origin: Vector3, yaw: float, length: float, width: float,
		height: float, col: Color, tip_col: Color) -> void:
	var dir := Vector3(cos(yaw), 0.0, sin(yaw))
	var side := Vector3(-sin(yaw), 0.0, cos(yaw))
	var b_l := origin - side * (width * 0.65)
	var b_r := origin + side * (width * 0.65)
	var b_c := origin + dir * 0.10 + Vector3(0, 0.12, 0)
	var mid := origin + dir * (length * 0.55) + Vector3(0, height * 0.58, 0)
	var m_l := mid - side * width + Vector3(0, 0.04, 0)
	var m_r := mid + side * width + Vector3(0, 0.04, 0)
	var m_b := mid + Vector3(0, -0.08, 0)
	var tip := origin + dir * length + Vector3(0, height, 0)

	_add_tri(st, b_l, b_c, m_l, col)
	_add_tri(st, b_c, mid, m_l, col)
	_add_tri(st, b_c, b_r, m_r, col.darkened(0.08))
	_add_tri(st, b_c, m_r, mid, col.darkened(0.08))
	_add_tri(st, m_l, mid, tip, tip_col)
	_add_tri(st, mid, m_r, tip, tip_col.darkened(0.08))
	_add_tri(st, m_r, m_b, tip, col.darkened(0.2))
	_add_tri(st, m_b, m_l, tip, col.darkened(0.2))


## 6. Cây khô sa mạc nhiều nhánh
static func _mesh_dead_tree(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var c_dark := Color(0.36, 0.22, 0.12)
	var c_mid := Color(0.48, 0.31, 0.17)
	var c_tip := Color(0.58, 0.39, 0.22)

	var p0 := Vector3(0, 0, 0)
	var p1 := Vector3(0.06, 1.05, 0.0)
	_add_frustum_ring(st, p0, p1, 0.30, 0.21, 6, c_dark)

	var branches := [
		[p1, Vector3(-0.65, 2.15, 0.18), 0.19, 0.11, c_mid],
		[p1, Vector3(0.62, 2.05, -0.15), 0.18, 0.11, c_mid],
		[p1, Vector3(0.05, 2.35, 0.42), 0.15, 0.09, c_mid],
		[Vector3(-0.65, 2.15, 0.18), Vector3(-1.12, 3.15, 0.35), 0.11, 0.05, c_tip],
		[Vector3(-0.65, 2.15, 0.18), Vector3(-0.32, 3.25, -0.18), 0.10, 0.04, c_tip],
		[Vector3(0.62, 2.05, -0.15), Vector3(1.10, 3.05, -0.32), 0.11, 0.05, c_tip],
		[Vector3(0.62, 2.05, -0.15), Vector3(0.38, 3.18, 0.22), 0.10, 0.04, c_tip],
		[Vector3(0.05, 2.35, 0.42), Vector3(-0.18, 3.30, 0.72), 0.09, 0.04, c_tip],
		[Vector3(0.05, 2.35, 0.42), Vector3(0.35, 3.10, 0.65), 0.08, 0.04, c_tip],
	]
	for b in branches:
		_add_frustum_ring(st, b[0], b[1], b[2], b[3], 5, b[4])

	return _commit_mesh(st, mat)


## 7. Gốc cây khô sa mạc
static func _mesh_stump(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var c_bark := Color(0.52, 0.35, 0.19)
	var c_top := Color(0.76, 0.58, 0.34)
	_add_frustum_ring(st, Vector3.ZERO, Vector3(0, 0.68, 0), 0.56, 0.40, 8, c_bark)
	_add_frustum_ring(st, Vector3(0, 0.68, 0), Vector3(0, 0.72, 0), 0.40, 0.01, 8, c_top)

	for i in 4:
		var a := TAU * float(i) / 4.0 + 0.35
		var dir := Vector3(cos(a), 0, sin(a))
		_add_frustum_ring(st, dir * 0.32 + Vector3(0, 0.32, 0), dir * 0.88 + Vector3(0, 0.04, 0), 0.18, 0.06, 5, c_bark.darkened(0.08))

	return _commit_mesh(st, mat)


## 8. Cụm cỏ sa mạc / ốc đảo
static func _mesh_desert_grass(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var c_base := Color(0.12, 0.45, 0.22)
	var c_tip := Color(0.26, 0.72, 0.32)
	var tufts := [
		[Vector3(0, 0, 0), 0.85],
		[Vector3(-0.35, 0, 0.22), 0.68],
		[Vector3(0.38, 0, 0.18), 0.72],
		[Vector3(0.12, 0, -0.32), 0.64],
	]
	for tf in tufts:
		var center: Vector3 = tf[0]
		var sc: float = tf[1]
		for i in 7:
			var a := TAU * float(i) / 7.0 + center.x
			_add_agave_blade(st, center, a, 0.38 * sc, 0.09 * sc, 0.75 * sc, c_base, c_tip)

	return _commit_mesh(st, mat)


## 9. Bụi gai lăn sa mạc (Tumbleweed)
static func _mesh_tumbleweed(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var c1 := Color(0.64, 0.46, 0.25)
	var c2 := Color(0.50, 0.35, 0.18)
	var center := Vector3(0, 0.52, 0)
	_add_octa_sphere(st, center, Vector3(0.36, 0.34, 0.36), c2)
	for i in 12:
		var a := TAU * float(i) / 12.0
		var b := float(i) * 1.1
		var d1 := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b)).normalized()
		var d2 := Vector3(-sin(a), cos(a) * 0.6, sin(b)).normalized()
		_add_frustum_ring(st, center - d1 * 0.48, center + d1 * 0.48, 0.06, 0.04, 4, c1 if i % 2 == 0 else c2)
		_add_frustum_ring(st, center + d1 * 0.32, center + d2 * 0.52, 0.05, 0.03, 4, c1)

	return _commit_mesh(st, mat)


## 10. Mỏm đá sa thạch 2 tầng
static func _mesh_sandstone_pillar(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	_add_tapered_block(st, Vector3(0.28, 0.0, 0.0), 2.45, Vector2(1.05, 1.05), Vector2(0.72, 0.72), C_ROCK_MAIN, C_ROCK_HIGH)
	_add_tapered_block(st, Vector3(-0.48, 0.0, 0.08), 1.35, Vector2(1.02, 0.96), Vector2(0.78, 0.74), C_ROCK_MID, C_ROCK_HIGH)
	_add_octa_sphere(st, Vector3(0.68, 0.38, 0.42), Vector3(0.45, 0.42, 0.42), C_ROCK_MAIN.darkened(0.06))

	return _commit_mesh(st, mat)


## 11. Cụm tảng đá sa thạch xếp chồng
static func _mesh_sandstone_boulder(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	_add_octa_sphere(st, Vector3(-0.32, 0.35, 0.12), Vector3(0.55, 0.42, 0.48), C_ROCK_MID)
	_add_octa_sphere(st, Vector3(0.32, 0.32, 0.16), Vector3(0.48, 0.38, 0.44), C_ROCK_MAIN)
	_add_octa_sphere(st, Vector3(-0.04, 0.78, 0.04), Vector3(0.46, 0.40, 0.42), C_ROCK_HIGH)
	_add_tapered_block(st, Vector3(0.45, 0.0, -0.38), 0.48, Vector2(0.78, 0.58), Vector2(0.62, 0.46), C_ROCK_MAIN, C_ROCK_HIGH)

	return _commit_mesh(st, mat)


## 12. Đầu lâu bò sừng cong & xương chéo
static func _mesh_desert_skull(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var bone := Color(0.93, 0.91, 0.82)
	var horn := Color(0.72, 0.67, 0.56)
	var dark := Color(0.24, 0.20, 0.16)

	_add_octa_sphere(st, Vector3(0, 0.34, -0.10), Vector3(0.36, 0.28, 0.34), bone)
	_add_tapered_block(st, Vector3(0, 0.08, 0.22), 0.32, Vector2(0.36, 0.48), Vector2(0.26, 0.38), bone.darkened(0.05), bone)
	_add_octa_sphere(st, Vector3(-0.20, 0.34, 0.06), Vector3(0.09, 0.09, 0.09), dark)
	_add_octa_sphere(st, Vector3(0.20, 0.34, 0.06), Vector3(0.09, 0.09, 0.09), dark)
	for sgn in [-1.0, 1.0]:
		var h0 := Vector3(sgn * 0.28, 0.42, -0.14)
		var h1 := Vector3(sgn * 0.62, 0.52, -0.10)
		var h2 := Vector3(sgn * 0.78, 0.78, 0.04)
		_add_frustum_ring(st, h0, h1, 0.11, 0.07, 5, horn)
		_add_frustum_ring(st, h1, h2, 0.07, 0.02, 5, horn.darkened(0.1))

	_add_frustum_ring(st, Vector3(-0.55, 0.08, 0.48), Vector3(0.45, 0.08, 0.68), 0.06, 0.06, 5, bone)
	_add_frustum_ring(st, Vector3(-0.45, 0.12, 0.72), Vector3(0.52, 0.12, 0.42), 0.06, 0.06, 5, bone.darkened(0.04))

	return _commit_mesh(st, mat)


## 13. Cột đá cổ tàn tích sa mạc
static func _mesh_ruin_pillar(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone := Color(0.82, 0.66, 0.42)
	var stone_dark := Color(0.64, 0.48, 0.26)
	var rune := Color(0.38, 0.92, 0.82)

	_add_tapered_block(st, Vector3.ZERO, 0.35, Vector2(1.45, 1.45), Vector2(1.30, 1.30), stone_dark, stone)
	_add_tapered_block(st, Vector3(0, 0.35, 0), 0.30, Vector2(1.18, 1.18), Vector2(1.05, 1.05), stone, stone.lightened(0.08))
	_add_fluted_column(st, Vector3(0, 0.65, 0), 2.45, 0.48, 0.44, 8, stone_dark, stone)
	_add_frustum_ring(st, Vector3(0, 1.75, 0), Vector3(0, 1.92, 0), 0.50, 0.50, 8, rune)
	_add_tapered_block(st, Vector3(0, 3.10, 0), 0.38, Vector2(1.12, 1.12), Vector2(1.32, 1.32), stone_dark, stone.lightened(0.1))

	return _commit_mesh(st, mat)


## 14. Bụi thấp ranh giới (~1.15 m) cho DesertTree.Size.BUSH
static func _mesh_border_bush(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var c_green := Color(0.18, 0.64, 0.28)
	var c_light := Color(0.30, 0.76, 0.36)
	var c_flower := Color(0.90, 0.26, 0.38)

	_add_octa_sphere(st, Vector3(-0.35, 0.32, -0.15), Vector3(0.55, 0.38, 0.50), C_ROCK_MAIN)
	_add_fluted_column(st, Vector3(0.28, 0.0, 0.15), 0.92, 0.38, 0.34, 7, c_green, c_light)
	_add_octa_sphere(st, Vector3(0.28, 0.92, 0.15), Vector3(0.34, 0.20, 0.34), c_light)
	_add_octa_sphere(st, Vector3(0.28, 1.10, 0.15), Vector3(0.14, 0.10, 0.14), c_flower)

	for i in 6:
		var a := TAU * float(i) / 6.0
		_add_agave_blade(st, Vector3(-0.15, 0.0, 0.35), a, 0.42, 0.10, 0.65, c_green, c_light)

	return _commit_mesh(st, mat)


## 15. Tượng Thần Hộ Vệ Anubis / Pharaoh 3D (cao ~3.5 m)
static func _mesh_anubis_statue(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var obsidian := Color(0.16, 0.15, 0.20)
	var obsidian_hi := Color(0.24, 0.23, 0.30)
	var gold := Color(0.95, 0.76, 0.26)
	var cyan := Color(0.22, 0.82, 0.78)
	var stone := Color(0.80, 0.64, 0.40)
	var stone_dark := Color(0.62, 0.46, 0.26)

	_add_tapered_block(st, Vector3.ZERO, 0.40, Vector2(1.40, 1.55), Vector2(1.26, 1.42), stone_dark, stone)
	_add_tapered_block(st, Vector3(0, 0.40, 0), 0.14, Vector2(1.28, 1.44), Vector2(1.22, 1.38), gold.darkened(0.1), gold)
	_add_tapered_block(st, Vector3(0, 0.54, 0), 0.36, Vector2(1.12, 1.28), Vector2(0.98, 1.14), stone_dark, stone)

	_add_tapered_block(st, Vector3(0, 0.90, -0.18), 1.15, Vector2(0.86, 0.68), Vector2(0.76, 0.58), obsidian, obsidian_hi)
	_add_tapered_block(st, Vector3(0, 0.90, 0.18), 0.75, Vector2(0.66, 0.42), Vector2(0.58, 0.36), gold.darkened(0.08), gold)
	_add_tapered_block(st, Vector3(-0.22, 0.90, 0.26), 0.85, Vector2(0.24, 0.48), Vector2(0.20, 0.32), obsidian, obsidian_hi)
	_add_tapered_block(st, Vector3(0.22, 0.90, 0.20), 0.85, Vector2(0.24, 0.48), Vector2(0.20, 0.32), obsidian, obsidian_hi)

	_add_tapered_block(st, Vector3(0, 1.65, -0.02), 0.82, Vector2(0.64, 0.42), Vector2(0.82, 0.48), obsidian, obsidian_hi)
	_add_tapered_block(st, Vector3(0, 2.28, 0.02), 0.22, Vector2(0.88, 0.54), Vector2(0.74, 0.46), gold, cyan)

	_add_tapered_block(st, Vector3(0, 2.48, -0.06), 0.56, Vector2(0.68, 0.52), Vector2(0.54, 0.44), gold, cyan)
	_add_octa_sphere(st, Vector3(0, 2.76, 0.04), Vector3(0.26, 0.26, 0.28), obsidian_hi)
	_add_tapered_block(st, Vector3(0, 2.64, 0.28), 0.20, Vector2(0.22, 0.38), Vector2(0.14, 0.30), obsidian, obsidian_hi)
	_add_octa_sphere(st, Vector3(-0.14, 2.82, 0.22), Vector3(0.05, 0.04, 0.05), Color(1.0, 0.88, 0.25))
	_add_octa_sphere(st, Vector3(0.14, 2.82, 0.22), Vector3(0.05, 0.04, 0.05), Color(1.0, 0.88, 0.25))
	_add_tapered_block(st, Vector3(-0.16, 3.00, -0.02), 0.52, Vector2(0.12, 0.16), Vector2(0.03, 0.05), obsidian, gold)
	_add_tapered_block(st, Vector3(0.16, 3.00, -0.02), 0.52, Vector2(0.12, 0.16), Vector2(0.03, 0.05), obsidian, gold)

	_add_frustum_ring(st, Vector3(0.46, 0.90, 0.32), Vector3(0.46, 3.35, 0.32), 0.05, 0.05, 6, gold)
	_add_octa_sphere(st, Vector3(0.46, 3.42, 0.32), Vector3(0.12, 0.16, 0.12), cyan)

	return _commit_mesh(st, mat)


## 16. Chân đế & Chậu đuốc lửa Kim Tự Tháp 3D
static func _mesh_torch_brazier(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var bronze := Color(0.32, 0.23, 0.14)
	var gold := Color(0.90, 0.68, 0.22)
	var stone := Color(0.74, 0.56, 0.32)
	var coal := Color(0.18, 0.12, 0.10)

	_add_tapered_block(st, Vector3.ZERO, 0.24, Vector2(0.72, 0.72), Vector2(0.56, 0.56), stone.darkened(0.1), stone)
	_add_frustum_ring(st, Vector3(0, 0.24, 0), Vector3(0, 1.35, 0), 0.18, 0.13, 8, bronze)
	_add_frustum_ring(st, Vector3(0, 0.75, 0), Vector3(0, 0.88, 0), 0.21, 0.21, 8, gold)
	_add_frustum_ring(st, Vector3(0, 1.35, 0), Vector3(0, 1.72, 0), 0.16, 0.42, 8, bronze)
	_add_frustum_ring(st, Vector3(0, 1.66, 0), Vector3(0, 1.74, 0), 0.43, 0.44, 8, gold)
	_add_octa_sphere(st, Vector3(0, 1.70, 0), Vector3(0.34, 0.10, 0.34), coal)

	return _commit_mesh(st, mat)


static func _mesh_torch_flame() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var c_outer := Color(1.0, 0.42, 0.10)
	var c_inner := Color(1.0, 0.86, 0.25)
	_add_cone_simple(st, Vector3.ZERO, 0.26, 0.72, 7, c_outer)
	_add_cone_simple(st, Vector3(0.08, 0.04, 0.05), 0.16, 0.52, 6, c_inner)
	_add_cone_simple(st, Vector3(-0.07, 0.04, -0.06), 0.15, 0.48, 6, c_inner)

	var fmat := StandardMaterial3D.new()
	fmat.vertex_color_use_as_albedo = true
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.58, 0.15)
	fmat.emission_energy_multiplier = 1.6
	return _commit_mesh(st, fmat)


## 17. Bẫy chông sàn Kim Tự Tháp 3D
static func _mesh_spike_trap_base(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var slab := Color(0.66, 0.50, 0.30)
	var border := Color(0.48, 0.35, 0.20)
	var hole := Color(0.14, 0.10, 0.08)

	_add_tapered_block(st, Vector3.ZERO, 0.12, Vector2(1.85, 1.85), Vector2(1.75, 1.75), border, slab)
	for ix in [-1, 0, 1]:
		for iz in [-1, 0, 1]:
			var hp := Vector3(ix * 0.48, 0.12, iz * 0.48)
			_add_frustum_ring(st, hp, hp + Vector3(0, 0.03, 0), 0.14, 0.12, 6, hole)

	return _commit_mesh(st, mat)


static func _mesh_spike_trap_spikes(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var steel := Color(0.72, 0.75, 0.80)
	var gold_tip := Color(0.95, 0.76, 0.28)
	for ix in [-1, 0, 1]:
		for iz in [-1, 0, 1]:
			var sp := Vector3(ix * 0.48, 0.08, iz * 0.48)
			_add_frustum_ring(st, sp, sp + Vector3(0, 0.42, 0), 0.10, 0.05, 6, steel)
			_add_cone_simple(st, sp + Vector3(0, 0.42, 0), 0.05, 0.28, 6, gold_tip)

	return _commit_mesh(st, mat)


## 18. Rương kho báu cổ đại 3D
static func _mesh_chest_base(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var wood := Color(0.45, 0.26, 0.13)
	var gold := Color(0.95, 0.76, 0.24)
	var gem := Color(0.90, 0.18, 0.26)

	_add_tapered_block(st, Vector3.ZERO, 0.56, Vector2(1.32, 0.88), Vector2(1.36, 0.92), wood, gold.darkened(0.15))
	_add_tapered_block(st, Vector3(-0.56, 0.0, 0.0), 0.57, Vector2(0.14, 0.94), Vector2(0.14, 0.96), gold, gold)
	_add_tapered_block(st, Vector3(0.56, 0.0, 0.0), 0.57, Vector2(0.14, 0.94), Vector2(0.14, 0.96), gold, gold)
	_add_tapered_block(st, Vector3(0.0, 0.32, 0.45), 0.22, Vector2(0.24, 0.08), Vector2(0.24, 0.08), gold, gold)
	_add_octa_sphere(st, Vector3(0.0, 0.43, 0.49), Vector3(0.07, 0.08, 0.04), gem)

	return _commit_mesh(st, mat)


static func _mesh_chest_lid(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var wood := Color(0.50, 0.29, 0.15)
	var gold := Color(0.95, 0.76, 0.24)
	var cyan := Color(0.22, 0.85, 0.80)

	_add_tapered_block(st, Vector3(0.0, 0.0, 0.45), 0.34, Vector2(1.36, 0.92), Vector2(1.12, 0.64), wood, gold)
	_add_tapered_block(st, Vector3(-0.56, 0.0, 0.45), 0.36, Vector2(0.15, 0.94), Vector2(0.14, 0.66), gold, gold)
	_add_tapered_block(st, Vector3(0.56, 0.0, 0.45), 0.36, Vector2(0.15, 0.94), Vector2(0.14, 0.66), gold, gold)
	_add_tapered_block(st, Vector3(0.0, 0.34, 0.45), 0.08, Vector2(0.42, 0.36), Vector2(0.32, 0.26), cyan, gold)

	return _commit_mesh(st, mat)


## 19. Bộ xương người / xác chết nhà thám hiểm trong Kim Tự Tháp 3D
static func _mesh_human_skeleton(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var bone := Color(0.92, 0.89, 0.79)
	var bone_dark := Color(0.76, 0.72, 0.62)
	var eye := Color(0.18, 0.15, 0.13)
	var bronze := Color(0.68, 0.48, 0.22)

	_add_octa_sphere(st, Vector3(-0.32, 0.22, -0.35), Vector3(0.22, 0.20, 0.24), bone)
	_add_tapered_block(st, Vector3(-0.30, 0.06, -0.18), 0.14, Vector2(0.20, 0.18), Vector2(0.18, 0.16), bone_dark, bone)
	_add_octa_sphere(st, Vector3(-0.39, 0.22, -0.16), Vector3(0.05, 0.05, 0.05), eye)
	_add_octa_sphere(st, Vector3(-0.23, 0.22, -0.16), Vector3(0.05, 0.05, 0.05), eye)

	_add_frustum_ring(st, Vector3(-0.25, 0.10, -0.10), Vector3(0.18, 0.08, 0.35), 0.05, 0.04, 5, bone_dark)
	for i in 4:
		var t := float(i) / 3.0
		var sp := Vector3(lerpf(-0.18, 0.08, t), 0.12, lerpf(-0.02, 0.24, t))
		_add_oriented_ellipsoid(st, sp + Vector3(-0.14, 0.04, 0.04), Vector3(0.14, 0.08, 0.04), Vector3(0, -0.6, 0.3), bone)
		_add_oriented_ellipsoid(st, sp + Vector3(0.14, 0.04, -0.04), Vector3(0.14, 0.08, 0.04), Vector3(0, -0.6, -0.3), bone)

	_add_tapered_block(st, Vector3(0.22, 0.05, 0.38), 0.12, Vector2(0.32, 0.20), Vector2(0.28, 0.16), bone_dark, bone)
	_add_frustum_ring(st, Vector3(0.12, 0.07, 0.44), Vector3(0.28, 0.06, 0.85), 0.05, 0.04, 5, bone)
	_add_frustum_ring(st, Vector3(0.32, 0.07, 0.38), Vector3(0.62, 0.06, 0.68), 0.05, 0.04, 5, bone)
	_add_frustum_ring(st, Vector3(-0.36, 0.07, 0.02), Vector3(-0.62, 0.06, 0.34), 0.04, 0.04, 5, bone_dark)
	_add_frustum_ring(st, Vector3(0.35, 0.05, -0.28), Vector3(0.58, 0.05, 0.12), 0.04, 0.02, 4, bronze)

	return _commit_mesh(st, mat)


## 20. Quan tài đá Pharaoh 3D (Sarcophagus)
static func _mesh_sarcophagus(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone := Color(0.82, 0.66, 0.42)
	var stone_dark := Color(0.60, 0.44, 0.24)
	var gold := Color(0.95, 0.76, 0.25)
	var cyan := Color(0.22, 0.82, 0.78)

	_add_tapered_block(st, Vector3.ZERO, 0.28, Vector2(1.56, 2.56), Vector2(1.42, 2.42), stone_dark, stone)
	_add_tapered_block(st, Vector3(0, 0.28, 0), 0.62, Vector2(1.28, 2.26), Vector2(1.34, 2.32), stone_dark, gold)
	_add_tapered_block(st, Vector3(0, 0.90, 0), 0.20, Vector2(1.24, 2.22), Vector2(0.96, 1.96), gold, cyan)
	_add_octa_sphere(st, Vector3(0, 1.16, -0.55), Vector3(0.34, 0.16, 0.38), gold)
	_add_tapered_block(st, Vector3(0, 1.10, 0.20), 0.12, Vector2(0.52, 0.95), Vector2(0.38, 0.82), cyan, gold)

	return _commit_mesh(st, mat)


## 21. Cụm bình gốm cổ Canopic
static func _mesh_canopic_jars(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var clay := Color(0.76, 0.44, 0.24)
	var gold := Color(0.94, 0.75, 0.25)
	var cyan := Color(0.22, 0.80, 0.76)

	var jars := [
		[Vector3(-0.24, 0, 0.12), 0.72, 0.22],
		[Vector3(0.24, 0, 0.16), 0.60, 0.19],
		[Vector3(0.02, 0, -0.22), 0.82, 0.24],
	]
	for j in jars:
		var p: Vector3 = j[0]
		var h: float = j[1]
		var r: float = j[2]
		_add_frustum_ring(st, p, p + Vector3(0, h * 0.65, 0), r * 0.65, r, 7, clay)
		_add_frustum_ring(st, p + Vector3(0, h * 0.65, 0), p + Vector3(0, h * 0.88, 0), r, r * 0.55, 7, cyan)
		_add_octa_sphere(st, p + Vector3(0, h * 0.96, 0), Vector3(r * 0.62, 0.14, r * 0.62), gold)

	return _commit_mesh(st, mat)


## Thêm 9 khối nhà lắp ghép 2×2×2 m trực tiếp vào `desert_library.meshlib` (để dùng trong GridMap như khối đất)
static func _append_house_blocks_to_meshlib(house_blocks: Dictionary) -> void:
	var desert_lib: MeshLibrary = load(DESERT_MESHLIB)
	if desert_lib == null:
		return
	var next_id := 40
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.0, 2.0)
	var shape_xform := Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 0))
	for bname: String in house_blocks:
		var existing := desert_lib.find_item_by_name(bname)
		var id := existing if existing >= 0 else next_id
		if existing < 0:
			desert_lib.create_item(id)
			next_id += 1
		desert_lib.set_item_name(id, bname)
		desert_lib.set_item_mesh(id, house_blocks[bname])
		desert_lib.set_item_shapes(id, [box, shape_xform])
	ResourceSaver.save(desert_lib, DESERT_MESHLIB)


static func _save_modular_house_scene(node_name: String, path: String, len_c: int, dep_c: int, h_c: int, style_idx: int) -> void:
	if _is_preserved_scene(path):
		return
	var root := StaticBody3D.new()
	root.name = node_name
	var script: Script = load("res://entities/objects/desert/desert_modular_house.gd")
	root.set_script(script)
	root.set("length_cells", len_c)
	root.set("depth_cells", dep_c)
	root.set("height_cells", h_c)
	root.set("house_style", style_idx)
	root.call("rebuild_blocks")
	for c in root.get_children():
		if c is CollisionShape3D:
			continue
		c.owner = root
		for gc in c.get_children():
			gc.owner = root
	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, path)
	root.free()


## Sinh 9 khối nhà lắp ghép 2×2×2 m (tương tự các khối đất GridMap, ghép độ dài tùy ý)
static func _build_modular_house_block_meshes(mat: Material) -> Dictionary:
	return {
		"house_wall_base": _mesh_house_block(mat, "wall_base"),
		"house_wall_top": _mesh_house_block(mat, "wall_top"),
		"house_wall_broken": _mesh_house_block(mat, "wall_broken"),
		"house_corner_base": _mesh_house_block(mat, "corner_base"),
		"house_corner_top": _mesh_house_block(mat, "corner_top"),
		"house_door_bottom": _mesh_house_block(mat, "door_bottom"),
		"house_door_top": _mesh_house_block(mat, "door_top"),
		"house_window_top": _mesh_house_block(mat, "window_top"),
		"house_roof_flat": _mesh_house_block(mat, "roof_flat"),
	}


static func _mesh_house_block(mat: Material, kind: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone_base := Color(0.68, 0.52, 0.32)
	var adobe := Color(0.86, 0.72, 0.48)
	var adobe_dark := Color(0.74, 0.58, 0.36)
	var brick := Color(0.74, 0.40, 0.24)
	var brick_dark := Color(0.58, 0.29, 0.17)
	var wood := Color(0.45, 0.27, 0.14)
	var wood_dark := Color(0.32, 0.19, 0.10)
	var void_dark := Color(0.15, 0.11, 0.08)
	var shutter_teal := Color(0.30, 0.58, 0.56)
	var cloth_red := Color(0.76, 0.28, 0.22)
	var cloth_cream := Color(0.88, 0.80, 0.62)

	match kind:
		"wall_base":
			# Khối tường tầng dưới 2×2×2 m: chân móng đá sa thạch + thân tường vữa lộ gạch đất nung ở mặt +Z
			_add_tapered_block(st, Vector3(0, 0, 0), 0.36, Vector2(2.02, 2.02), Vector2(2.00, 2.00), stone_base, adobe_dark)
			_add_tapered_block(st, Vector3(0, 0.36, 0), 1.64, Vector2(2.00, 2.00), Vector2(2.00, 2.00), adobe, adobe_dark)
			_add_oriented_box(st, Vector3(-0.38, 1.05, 1.01), Vector3(0.48, 0.22, 0.06), Vector3.ZERO, brick, brick.lightened(0.08))
			_add_oriented_box(st, Vector3(-0.12, 1.32, 1.01), Vector3(0.42, 0.20, 0.06), Vector3.ZERO, brick_dark, brick)
		"wall_top":
			# Khối tường tầng trên 2×2×2 m: tường vữa + gờ mái phẳng + 2 đầu xà gỗ tròn (vigas) nhô ra ở mặt +Z
			_add_tapered_block(st, Vector3(0, 0, 0), 1.72, Vector2(2.00, 2.00), Vector2(1.96, 1.96), adobe, adobe_dark)
			_add_tapered_block(st, Vector3(0, 1.72, 0.82), 0.28, Vector2(1.96, 0.32), Vector2(1.92, 0.28), adobe_dark, adobe)
			for xv in [-0.52, 0.52]:
				_add_frustum_ring(st, Vector3(xv, 1.48, 0.65), Vector3(xv, 1.48, 1.24), 0.09, 0.08, 6, wood)
			_add_oriented_box(st, Vector3(0.42, 0.72, 1.00), Vector3(0.44, 0.20, 0.06), Vector3.ZERO, brick, brick_dark)
		"wall_broken":
			# Khối góc/tường tầng trên bị sập dạng cầu thang sa mạc (2×2×2 m):
			# Bậc thấp (0.72m) -> Bậc cao (1.38m) -> Sàn mái phẳng (2.0m) giúp người chơi leo lên mái nhà!
			# 1. Bậc 1: Thềm móng đá & gạch nung sa mạc cao 0.72m (mặt trên phẳng ở y=0.72m, kích thước 2.0×2.0m)
			_add_tapered_block(st, Vector3(0, 0, 0), 0.72, Vector2(2.00, 2.00), Vector2(1.96, 1.96), adobe_dark, brick_dark)
			_add_oriented_box(st, Vector3(0.0, 0.72, 0.48), Vector3(1.92, 0.04, 0.96), Vector3.ZERO, brick, adobe)

			# 2. Bậc 2: Thềm gạch nung sa mạc tầng giữa cao 1.38m (mặt trên phẳng ở y=1.38m, chiếm nửa trong z < 0)
			_add_tapered_block(st, Vector3(0, 0.72, -0.48), 0.66, Vector2(1.96, 1.04), Vector2(1.92, 0.98), brick, brick_dark)
			_add_oriented_box(st, Vector3(0.0, 1.38, -0.48), Vector3(1.88, 0.04, 0.92), Vector3.ZERO, brick.lightened(0.08), brick)

			# 3. Mảng tường vỡ góc ngoài nhô cao 1.85m tạo hình sứt mẻ tự nhiên
			_add_tapered_block(st, Vector3(-0.72, 1.38, -0.72), 0.48, Vector2(0.52, 0.52), Vector2(0.42, 0.42), adobe, brick_dark)

			# 4. Xà gỗ gãy nghiêng nối từ tường vỡ xuống bậc thang như tay vịn dầm nhà sập
			_add_frustum_ring(st, Vector3(-0.68, 1.82, -0.68), Vector3(0.65, 1.38, -0.22), 0.08, 0.07, 6, wood)
			_add_frustum_ring(st, Vector3(-0.45, 1.38, 0.15), Vector3(0.85, 0.72, 0.55), 0.07, 0.06, 6, wood_dark)

			# 5. Đá sa thạch và gạch vụn nhỏ dẹp rải ở mép bậc
			_add_octa_sphere(st, Vector3(0.65, 0.78, 0.62), Vector3(0.24, 0.12, 0.20), stone_base)
			_add_octa_sphere(st, Vector3(-0.62, 0.76, 0.68), Vector3(0.26, 0.11, 0.22), brick_dark)
		"corner_base":
			# Khối trụ góc tầng dưới 2×2×2 m có đá tảng bo góc
			_add_tapered_block(st, Vector3(0, 0, 0), 0.40, Vector2(2.04, 2.04), Vector2(2.00, 2.00), stone_base, adobe_dark)
			_add_tapered_block(st, Vector3(0, 0.40, 0), 1.60, Vector2(2.00, 2.00), Vector2(2.00, 2.00), adobe, adobe_dark)
			for ky in [0.65, 1.15, 1.65]:
				_add_oriented_box(st, Vector3(-0.82, ky, 0.82), Vector3(0.42, 0.28, 0.42), Vector3.ZERO, stone_base, adobe_dark)
		"corner_top":
			# Khối trụ góc tầng trên 2×2×2 m có gờ mái chữ L và đầu xà gỗ
			_add_tapered_block(st, Vector3(0, 0, 0), 1.72, Vector2(2.00, 2.00), Vector2(1.96, 1.96), adobe, adobe_dark)
			_add_tapered_block(st, Vector3(0, 1.72, 0.82), 0.28, Vector2(1.96, 0.32), Vector2(1.92, 0.28), adobe_dark, adobe)
			_add_tapered_block(st, Vector3(-0.82, 1.72, 0.0), 0.28, Vector2(0.32, 1.96), Vector2(0.28, 1.92), adobe_dark, adobe)
			_add_frustum_ring(st, Vector3(0.15, 1.48, 0.65), Vector3(0.15, 1.48, 1.24), 0.09, 0.08, 6, wood)
		"door_bottom":
			# Khối cửa chính tầng dưới 2×2×2 m (nửa dưới của cửa cao 3.5 m vừa chiều cao Player!)
			_add_tapered_block(st, Vector3(0, 0, 0), 2.00, Vector2(2.00, 2.00), Vector2(2.00, 2.00), adobe, adobe_dark)
			_add_tapered_block(st, Vector3(0, 0, 1.12), 0.22, Vector2(1.68, 0.46), Vector2(1.58, 0.38), stone_base, adobe)
			_add_tapered_block(st, Vector3(0, 0.22, 0.92), 1.78, Vector2(1.42, 0.24), Vector2(1.42, 0.24), void_dark, void_dark)
			_add_tapered_block(st, Vector3(-0.76, 0.22, 0.96), 1.78, Vector2(0.18, 0.28), Vector2(0.18, 0.28), wood, wood)
			_add_tapered_block(st, Vector3(0.76, 0.22, 0.96), 1.78, Vector2(0.18, 0.28), Vector2(0.18, 0.28), wood, wood)
			# 2 tấm ván gỗ đóng chéo chữ X chắn ngang cửa nhà bỏ hoang
			_add_oriented_box(st, Vector3(0, 1.25, 1.05), Vector3(1.62, 0.18, 0.08), Vector3(0, 0, 0.42), wood, wood.lightened(0.08))
			_add_oriented_box(st, Vector3(0, 1.12, 1.07), Vector3(1.62, 0.18, 0.08), Vector3(0, 0, -0.36), wood_dark, wood)
		"door_top":
			# Khối vòm cửa tầng trên (ghép lên door_bottom tạo cửa cao 3.45 m!) + mái hiên vải bạt đỏ-kem rách
			_add_tapered_block(st, Vector3(0, 0, 0), 1.72, Vector2(2.00, 2.00), Vector2(1.96, 1.96), adobe, adobe_dark)
			_add_tapered_block(st, Vector3(0, 1.72, 0.82), 0.28, Vector2(1.96, 0.32), Vector2(1.92, 0.28), adobe_dark, adobe)
			_add_tapered_block(st, Vector3(0, 0.0, 0.92), 1.38, Vector2(1.42, 0.24), Vector2(1.36, 0.24), void_dark, void_dark)
			_add_tapered_block(st, Vector3(-0.76, 0.0, 0.96), 1.42, Vector2(0.18, 0.28), Vector2(0.18, 0.28), wood, wood)
			_add_tapered_block(st, Vector3(0.76, 0.0, 0.96), 1.42, Vector2(0.18, 0.28), Vector2(0.18, 0.28), wood, wood)
			_add_oriented_box(st, Vector3(0, 1.46, 1.02), Vector3(1.82, 0.22, 0.32), Vector3(0, 0, -0.03), wood_dark, wood)
			# Mái hiên vải bạt đỏ - kem che trên đỉnh cửa (ở độ cao ~3.55 m so với đất)
			_add_oriented_box(st, Vector3(-0.48, 1.56, 1.42), Vector3(0.96, 0.08, 0.92), Vector3(0.32, 0.0, 0.04), cloth_red, cloth_red.lightened(0.08))
			_add_oriented_box(st, Vector3(0.48, 1.50, 1.40), Vector3(0.92, 0.08, 0.88), Vector3(0.38, 0.0, -0.08), cloth_cream, cloth_cream)
		"window_top":
			# Khối tường tầng trên có cửa sổ & cánh cửa chớp gỗ xanh ngọc lam bị bung bản lề
			_add_tapered_block(st, Vector3(0, 0, 0), 1.72, Vector2(2.00, 2.00), Vector2(1.96, 1.96), adobe, adobe_dark)
			_add_tapered_block(st, Vector3(0, 1.72, 0.82), 0.28, Vector2(1.96, 0.32), Vector2(1.92, 0.28), adobe_dark, adobe)
			_add_tapered_block(st, Vector3(0, 0.38, 0.92), 0.86, Vector2(0.84, 0.22), Vector2(0.84, 0.22), void_dark, void_dark)
			_add_oriented_box(st, Vector3(0, 0.34, 1.02), Vector3(0.98, 0.12, 0.26), Vector3.ZERO, wood_dark, wood)
			_add_oriented_box(st, Vector3(0.58, 0.78, 1.05), Vector3(0.42, 0.84, 0.08), Vector3(0.08, -0.25, -0.32), shutter_teal, shutter_teal.lightened(0.1))
			_add_frustum_ring(st, Vector3(-0.52, 1.48, 0.65), Vector3(-0.52, 1.48, 1.24), 0.09, 0.08, 6, wood)
		_: # "roof_flat"
			_add_tapered_block(st, Vector3(0, 0, 0), 1.72, Vector2(2.00, 2.00), Vector2(2.00, 2.00), adobe_dark, adobe_dark)

	return _commit_mesh(st, mat)


## 22 & 23. Mesh đại diện cho Nhà gạch bùn (6×4×4 m, cửa cao 3.45 m chuẩn tỉ lệ Player)
static func _mesh_ruined_house_a(mat: Material) -> ArrayMesh:
	return _mesh_house_block(mat, "door_bottom")


static func _mesh_ruined_house_b(mat: Material) -> ArrayMesh:
	return _mesh_house_block(mat, "wall_broken")


## 24. Lều vải du mục sa mạc lớn bị rách (6.2 × 4.6 × 4.3 m, cửa lều cao 3.05 m vừa vặn chiều cao Player!)
static func _mesh_torn_tent_large(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var pole_wood := Color(0.44, 0.26, 0.13)
	var rope_col := Color(0.74, 0.62, 0.40)
	var indigo := Color(0.25, 0.34, 0.56)
	var crimson := Color(0.74, 0.25, 0.22)
	var canvas := Color(0.88, 0.79, 0.60)
	var shadow_in := Color(0.16, 0.12, 0.10)
	var rug_gold := Color(0.86, 0.64, 0.24)

	# Thảm thổ cẩm lớn trải dưới nền lều (5.4 × 4.1 m) + khối tối bên trong lòng lều
	_add_tapered_block(st, Vector3(0.0, 0.0, 0.22), 0.10, Vector2(5.40, 4.10), Vector2(5.25, 3.95), crimson, rug_gold)
	_add_tapered_block(st, Vector3(0.0, 0.10, -0.10), 2.75, Vector2(4.75, 3.35), Vector2(3.10, 2.10), shadow_in, shadow_in)

	# Cọc gỗ chính cao 4.35 m & cọc hiên lều cao 2.55 m + dây thừng neo xuống cọc nhỏ dưới cát
	var poles := [
		[Vector3(-1.65, 0.0, 0.0), Vector3(-1.52, 4.35, 0.0), 0.13],
		[Vector3(1.65, 0.0, 0.0), Vector3(1.78, 4.10, 0.08), 0.13],
		[Vector3(-2.85, 0.0, 1.95), Vector3(-2.68, 2.55, 1.85), 0.10],
		[Vector3(2.85, 0.0, 1.95), Vector3(2.65, 2.30, 1.82), 0.10],
		[Vector3(-2.85, 0.0, -1.95), Vector3(-2.68, 2.48, -1.85), 0.10],
		[Vector3(2.85, 0.0, -1.95), Vector3(2.62, 2.18, -1.78), 0.10],
	]
	for pl in poles:
		_add_frustum_ring(st, pl[0], pl[1], pl[2], pl[2] * 0.85, 6, pole_wood)
	# Thanh xà ngang nối đỉnh lều (lộ ra ở chỗ vải rách)
	_add_frustum_ring(st, Vector3(-1.60, 4.22, 0.0), Vector3(1.85, 3.98, 0.08), 0.11, 0.11, 6, pole_wood)

	# Mái vải bạt chia dải sọc thổ cẩm (Indigo - Canvas - Crimson) có khe rách toác bên phải
	var strips := [
		[-2.75, -1.58, indigo, 4.26, 2.52, false],
		[-1.58, -0.35, canvas, 4.22, 2.56, false],
		[-0.35, 0.72, crimson, 4.14, 2.48, false],
		[1.02, 1.92, canvas, 4.02, 2.24, true], # Khoảng hở 0.72..1.02 là vết rách toác trên mái!
		[1.92, 2.75, indigo, 3.94, 2.12, false],
	]
	for s in strips:
		var x0: float = s[0]
		var x1: float = s[1]
		var col: Color = s[2]
		var h_top: float = s[3]
		var h_eave: float = s[4]
		var torn: bool = s[5]
		_add_quad(st,
			Vector3(x0, h_eave, 1.88), Vector3(x0, h_top, 0.0),
			Vector3(x1, h_top - 0.05, 0.0), Vector3(x1, h_eave - (0.35 if torn else 0.04), 1.88), col)
		_add_quad(st,
			Vector3(x1, h_eave, -1.88), Vector3(x1, h_top - 0.05, 0.0),
			Vector3(x0, h_top, 0.0), Vector3(x0, h_eave, -1.88), col.darkened(0.10))
		_add_quad(st,
			Vector3(x1, 0.08, -2.28), Vector3(x1, h_eave, -1.88),
			Vector3(x0, h_eave, -1.88), Vector3(x0, 0.08, -2.28), col.darkened(0.16))

	# Hai vách đầu hồi Tây & Đông + các tua vải rách rủ xuống ở mép trước (+Z)
	_add_tri(st, Vector3(-2.75, 2.52, 1.88), Vector3(-1.58, 4.26, 0.0), Vector3(-2.75, 2.52, -1.88), indigo.darkened(0.08))
	_add_quad(st, Vector3(-3.08, 0.0, 2.02), Vector3(-2.75, 2.52, 1.88), Vector3(-2.75, 2.52, -1.88), Vector3(-3.08, 0.0, -2.02), crimson.darkened(0.12))
	_add_tri(st, Vector3(2.75, 2.12, -1.88), Vector3(1.78, 3.98, 0.0), Vector3(2.75, 2.12, 1.88), indigo.darkened(0.08))
	_add_quad(st, Vector3(2.75, 2.12, -1.88), Vector3(2.75, 2.12, 1.88), Vector3(3.05, 0.0, 2.00), Vector3(3.05, 0.0, -2.00), crimson.darkened(0.14))

	# Các dải vải rách tua rua (tattered flaps) ở mặt trước lều
	for fx in [-2.35, -1.72, 1.18, 2.08]:
		var flap_col := crimson if absf(fx) > 1.8 else canvas
		_add_tri(st,
			Vector3(fx - 0.32, 2.45, 1.88),
			Vector3(fx + 0.32, 2.40, 1.88),
			Vector3(fx + 0.08, 1.05, 2.12), flap_col)

	# Dây thừng neo góc lều + cọc neo dưới cát
	for stake in [
		[Vector3(-2.68, 2.50, 1.85), Vector3(-3.55, 0.0, 2.58)],
		[Vector3(2.65, 2.25, 1.82), Vector3(3.50, 0.0, 2.52)],
	]:
		_add_frustum_ring(st, stake[0], stake[1], 0.032, 0.032, 4, rope_col)
		_add_frustum_ring(st, stake[1], stake[1] + Vector3(0, 0.45, 0), 0.07, 0.05, 5, pole_wood)

	return _commit_mesh(st, mat)


## 25. Lều vải nhỏ / Mái bạt du mục bị gãy cọc sập (4.4 × 3.6 × 3.25 m, chuẩn tỉ lệ với Player)
static func _mesh_torn_tent_small(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var wood := Color(0.45, 0.27, 0.14)
	var ochre := Color(0.84, 0.62, 0.26)
	var teal := Color(0.28, 0.58, 0.54)
	var patch_col := Color(0.72, 0.34, 0.22)
	var shadow_in := Color(0.16, 0.12, 0.09)

	# Khối tối dưới gầm lều sập + cuộn chiếu cói cũ cạnh cửa
	_add_tapered_block(st, Vector3(0.0, 0.0, 0.0), 1.65, Vector2(3.40, 2.80), Vector2(1.85, 1.65), shadow_in, shadow_in)
	_add_frustum_ring(st, Vector3(-1.45, 0.22, 1.52), Vector3(0.48, 0.22, 1.68), 0.22, 0.20, 7, ochre.lightened(0.15))

	# Cọc trước còn đứng nghiêng (h=3.25 m cao hơn đầu Foxy), cọc sau bị gãy thấp (h=1.62 m) làm mái lều sụp xuống
	var p_front := Vector3(-0.22, 3.25, 1.32)
	var p_back := Vector3(0.35, 1.62, -1.42)
	_add_frustum_ring(st, Vector3(0.0, 0.0, 1.38), p_front, 0.11, 0.09, 6, wood)
	_add_frustum_ring(st, Vector3(0.0, 0.0, -1.45), p_back, 0.11, 0.09, 6, wood)
	_add_frustum_ring(st, p_front, p_back, 0.095, 0.085, 6, wood)

	# Hai cánh bạt chữ A bị võng & rách một mảng ở sườn phải
	var b_fl := Vector3(-2.18, 0.08, 1.65)
	var b_bl := Vector3(-2.05, 0.08, -1.58)
	var b_fr := Vector3(2.18, 0.08, 1.58)
	var b_br := Vector3(1.98, 0.08, -1.52)
	_add_quad(st, b_fl, p_front, p_back, b_bl, ochre)
	_add_tri(st, p_front, b_fr, Vector3(1.08, 0.96, 0.28), teal)
	_add_tri(st, p_back, Vector3(1.20, 0.76, -0.24), b_br, teal.darkened(0.10))
	# Mảnh vải vá màu đỏ gạch trên mái lều trái
	_add_oriented_box(st, Vector3(-1.02, 1.68, 0.10), Vector3(0.88, 0.07, 1.02), Vector3(0.32, 0.08, 0.78), patch_col, patch_col)

	return _commit_mesh(st, mat)


## 26. Giếng nước đá cổ bị cạn & sập mái che (cao 3.85 m, rộng 2.8 m cân đối với Player)
static func _mesh_desert_dry_well(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone := Color(0.78, 0.62, 0.38)
	var stone_dark := Color(0.58, 0.44, 0.25)
	var dry_sand := Color(0.42, 0.30, 0.18)
	var wood := Color(0.44, 0.26, 0.13)
	var rope_col := Color(0.72, 0.58, 0.36)
	var tile_red := Color(0.72, 0.34, 0.22)

	# Bệ đá quanh giếng + thành giếng đá tròn + lòng giếng cạn khô
	_add_frustum_ring(st, Vector3.ZERO, Vector3(0, 0.24, 0), 1.52, 1.42, 8, stone_dark)
	_add_frustum_ring(st, Vector3(0, 0.24, 0), Vector3(0, 1.32, 0), 1.18, 1.15, 8, stone)
	_add_frustum_ring(st, Vector3(0, 1.32, 0), Vector3(0, 1.46, 0), 1.26, 1.20, 8, stone_dark)
	_add_octa_sphere(st, Vector3(0, 0.48, 0), Vector3(0.98, 0.26, 0.98), dry_sand)

	# Vài viên đá thành giếng bị sứt rơi xuống nền đất cạnh giếng
	_add_oriented_box(st, Vector3(1.32, 0.26, 0.76), Vector3(0.44, 0.28, 0.34), Vector3(0.2, 0.5, -0.3), stone, stone_dark)
	_add_oriented_box(st, Vector3(-1.22, 0.22, 0.85), Vector3(0.38, 0.24, 0.30), Vector3(-0.1, -0.4, 0.2), stone_dark, stone)

	# 2 trụ gỗ cao đỡ mái che giếng (trụ phải bị nghiêng) + trục quay tời gỗ + xô gỗ vỡ
	_add_frustum_ring(st, Vector3(-1.08, 1.32, 0), Vector3(-1.08, 3.65, 0), 0.11, 0.09, 6, wood)
	_add_frustum_ring(st, Vector3(1.08, 1.32, 0), Vector3(1.22, 3.42, 0.12), 0.11, 0.09, 6, wood)
	_add_frustum_ring(st, Vector3(-1.14, 2.75, 0), Vector3(1.22, 2.60, 0.08), 0.12, 0.12, 6, wood.darkened(0.12))
	_add_frustum_ring(st, Vector3(-0.22, 2.70, 0), Vector3(0.26, 2.66, 0.03), 0.20, 0.20, 7, rope_col)
	_add_frustum_ring(st, Vector3(0.03, 2.66, 0.03), Vector3(0.18, 1.45, 0.46), 0.04, 0.04, 4, rope_col)
	# Xô gỗ vỡ nằm nghiêng trên thành giếng
	_add_oriented_box(st, Vector3(0.24, 1.48, 0.58), Vector3(0.42, 0.48, 0.42), Vector3(0.65, 0.25, -0.35), wood, wood.darkened(0.2))

	# Mái che giếng ở độ cao ~3.75 m bị gãy sập mất một nửa bên phải
	_add_oriented_box(st, Vector3(-0.46, 3.72, 0.0), Vector3(1.72, 0.15, 1.82), Vector3(0.0, 0.0, 0.28), tile_red, tile_red.lightened(0.08))
	_add_oriented_box(st, Vector3(0.75, 3.32, -0.26), Vector3(1.12, 0.12, 0.96), Vector3(0.25, -0.18, -0.58), wood, tile_red.darkened(0.1))

	return _commit_mesh(st, mat)


## 27. Cụm chum gốm vỡ, thùng gỗ mục & kiện hàng rách nát (tỉ lệ cân đối với Player)
static func _mesh_desert_ruined_crates(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var wood := Color(0.52, 0.33, 0.17)
	var wood_dark := Color(0.36, 0.22, 0.11)
	var sack := Color(0.78, 0.66, 0.44)
	var sand := Color(0.90, 0.74, 0.38)
	var clay := Color(0.76, 0.42, 0.24)
	var clay_dark := Color(0.56, 0.28, 0.16)

	# 1. Thùng gỗ vuông (crate) cao 1.15 m bị sập ván nắp trên
	_add_tapered_block(st, Vector3(-0.58, 0.0, -0.22), 1.12, Vector2(1.12, 1.12), Vector2(1.08, 1.08), wood, wood_dark)
	_add_oriented_box(st, Vector3(-0.58, 1.06, -0.22), Vector3(1.02, 0.09, 0.38), Vector3(0.0, 0.22, -0.28), wood.lightened(0.08), wood)

	# 2. Thùng gỗ tròn (barrel) nằm đổ nghiêng
	_add_frustum_ring(st, Vector3(0.52, 0.42, -0.65), Vector3(1.05, 0.38, 0.18), 0.38, 0.42, 7, wood_dark)
	_add_frustum_ring(st, Vector3(0.18, 0.42, -1.05), Vector3(0.52, 0.42, -0.65), 0.32, 0.38, 7, wood)

	# 3. Bao tải vải bố bị rách miệng tràn cát vàng ra ngoài
	_add_octa_sphere(st, Vector3(-0.48, 0.36, 0.65), Vector3(0.50, 0.38, 0.42), sack)
	_add_octa_sphere(st, Vector3(-0.12, 0.12, 0.88), Vector3(0.38, 0.16, 0.32), sand)

	# 4. Chum gốm đất nung đứng nghiêng + chum gốm vỡ toác kèm mảnh gốm văng trên đất
	_add_frustum_ring(st, Vector3(0.35, 0.0, 0.48), Vector3(0.38, 0.68, 0.52), 0.26, 0.38, 7, clay)
	_add_frustum_ring(st, Vector3(0.38, 0.68, 0.52), Vector3(0.42, 1.02, 0.54), 0.38, 0.21, 7, clay_dark)
	_add_oriented_box(st, Vector3(0.88, 0.12, 0.74), Vector3(0.42, 0.18, 0.34), Vector3(0.35, 0.6, -0.4), clay, clay_dark)
	_add_oriented_box(st, Vector3(0.65, 0.09, 1.02), Vector3(0.32, 0.12, 0.28), Vector3(-0.25, -0.5, 0.3), clay_dark, clay)

	return _commit_mesh(st, mat)


## 28. Hàng rào gỗ mục gãy & cọc treo vải rách (rộng 3.6 m, cao 2.05 m ngang vai Player)
static func _mesh_desert_broken_fence(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var wood := Color(0.46, 0.28, 0.15)
	var wood_dark := Color(0.34, 0.20, 0.10)
	var rag_red := Color(0.76, 0.28, 0.22)
	var rag_sand := Color(0.86, 0.76, 0.56)

	# 3 cọc gỗ sa mạc (trái, giữa cao 2.05 m, phải nghiêng gãy)
	_add_frustum_ring(st, Vector3(-1.68, 0.0, 0.0), Vector3(-1.62, 1.78, 0.04), 0.11, 0.09, 5, wood)
	_add_frustum_ring(st, Vector3(0.0, 0.0, 0.0), Vector3(-0.06, 2.05, -0.04), 0.12, 0.095, 5, wood_dark)
	_add_frustum_ring(st, Vector3(1.68, 0.0, 0.0), Vector3(1.88, 1.28, 0.12), 0.11, 0.085, 5, wood)

	# Thanh rào ngang bên trái còn bám cọc, thanh bên phải bị gãy chúc một đầu xuống đất
	_add_oriented_box(st, Vector3(-0.84, 1.28, 0.06), Vector3(1.88, 0.16, 0.09), Vector3(0.0, 0.0, 0.08), wood, wood.lightened(0.08))
	_add_oriented_box(st, Vector3(-0.84, 0.64, 0.06), Vector3(1.85, 0.15, 0.09), Vector3(0.0, 0.0, -0.05), wood_dark, wood)
	_add_oriented_box(st, Vector3(0.88, 0.72, 0.09), Vector3(1.95, 0.16, 0.09), Vector3(0.05, 0.08, -0.52), wood, wood_dark)

	# Dải vải rách buộc trên đầu cọc giữa bay nhẹ trong gió
	_add_tri(st, Vector3(-0.12, 1.92, 0.06), Vector3(0.46, 1.75, 0.12), Vector3(0.18, 0.96, 0.18), rag_red)
	_add_tri(st, Vector3(-0.06, 1.68, -0.06), Vector3(-0.52, 1.45, -0.12), Vector3(-0.28, 0.85, -0.16), rag_sand)

	return _commit_mesh(st, mat)


## 29. Đống lửa trại đã tắt (đường kính 1.7 m, giá treo nồi cao 1.65 m cân đối với lều & Player)
static func _mesh_desert_extinguished_campfire(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ash := Color(0.38, 0.36, 0.34)
	var charcoal := Color(0.16, 0.14, 0.13)
	var stone := Color(0.52, 0.44, 0.34)
	var wood := Color(0.42, 0.25, 0.13)
	var pot_col := Color(0.32, 0.24, 0.20)

	# Nền tro xám & vòng 8 viên đá cuội ám khói
	_add_octa_sphere(st, Vector3(0, 0.06, 0), Vector3(0.76, 0.12, 0.76), ash)
	for i in 8:
		var ang := TAU * float(i) / 8.0
		var sp := Vector3(cos(ang) * 0.82, 0.12, sin(ang) * 0.82)
		_add_octa_sphere(st, sp, Vector3(0.25, 0.18, 0.22), stone.darkened(0.08 if i % 2 == 0 else 0.0))

	# Các khúc củi cháy thành than đen xếp chéo ở giữa
	_add_oriented_box(st, Vector3(0.0, 0.16, 0.0), Vector3(0.92, 0.14, 0.16), Vector3(0.0, 0.45, 0.12), charcoal, ash)
	_add_oriented_box(st, Vector3(0.0, 0.18, 0.0), Vector3(0.86, 0.14, 0.16), Vector3(0.0, -0.65, -0.10), charcoal, charcoal)

	# Giá gỗ 3 chân (tripod) bắc chéo trên đống tro + chiếc nồi đất cũ
	var top_p := Vector3(0.06, 1.56, -0.04)
	for leg in [Vector3(-0.88, 0.0, 0.52), Vector3(0.88, 0.0, 0.45), Vector3(0.0, 0.0, -0.92)]:
		_add_frustum_ring(st, leg, top_p, 0.065, 0.05, 5, wood)
	_add_octa_sphere(st, Vector3(0.06, 0.68, 0.0), Vector3(0.36, 0.30, 0.36), pot_col)

	return _commit_mesh(st, mat)


# =====================================================================
# 30..44: 15 Assets Mới cho Bản Đồ Hoang Mạc & Cổ Tích
# =====================================================================

## 30. Tháp Canh Cổ Đại (Ancient Watchtower - cao 10.2 m, rộng 5.6 m)
static func _mesh_ancient_watchtower(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var adobe := Color(0.83, 0.54, 0.30)
	var adobe_dark := Color(0.66, 0.40, 0.21)
	var stone_trim := Color(0.90, 0.74, 0.45)
	var wood := Color(0.44, 0.26, 0.13)
	var void_dark := Color(0.14, 0.10, 0.08)
	var fire_gold := Color(1.0, 0.78, 0.22)
	var banner_red := Color(0.82, 0.24, 0.20)

	# Chân đế bậc thang đá + Thân tháp thuôn 3 tầng cao 9.2 m
	_add_tapered_block(st, Vector3(0, 0.0, 0), 1.2, Vector2(6.0, 6.0), Vector2(5.4, 5.4), adobe_dark, stone_trim)
	_add_tapered_block(st, Vector3(0, 1.2, 0), 3.6, Vector2(5.2, 5.2), Vector2(4.6, 4.6), adobe, adobe_dark)
	_add_tapered_block(st, Vector3(0, 4.8, 0), 0.35, Vector2(4.9, 4.9), Vector2(4.8, 4.8), stone_trim, stone_trim)
	_add_tapered_block(st, Vector3(0, 5.15, 0), 3.4, Vector2(4.5, 4.5), Vector2(4.0, 4.0), adobe, adobe_dark)
	_add_tapered_block(st, Vector3(0, 8.55, 0), 0.45, Vector2(4.6, 4.6), Vector2(4.6, 4.6), stone_trim, adobe_dark)

	# Lỗ châu mai trên đỉnh tháp & Đài lửa báo hiệu
	for sx in [-1.6, 0.0, 1.6]:
		for sz in [-1.95, 1.95]:
			_add_tapered_block(st, Vector3(sx, 9.0, sz), 0.75, Vector2(0.85, 0.55), Vector2(0.80, 0.50), adobe_dark, stone_trim)
			_add_tapered_block(st, Vector3(sz, 9.0, sx), 0.75, Vector2(0.55, 0.85), Vector2(0.50, 0.80), adobe_dark, stone_trim)

	# Chảo lửa báo hiệu trên đỉnh tháp
	_add_frustum_ring(st, Vector3(0, 9.0, 0), Vector3(0, 9.65, 0), 0.65, 1.05, 8, adobe_dark.darkened(0.25))
	_add_cone_simple(st, Vector3(0, 9.6, 0), 0.82, 1.25, 7, fire_gold)

	# Cửa vòm mặt Nam (+Z) & Dải cờ đỏ treo dọc thân tháp
	_add_tapered_block(st, Vector3(0, 1.2, 2.35), 2.5, Vector2(1.6, 0.5), Vector2(1.4, 0.5), void_dark, void_dark)
	_add_tapered_block(st, Vector3(0, 5.8, 2.12), 2.1, Vector2(0.95, 0.12), Vector2(1.1, 0.12), banner_red, banner_red)
	_add_frustum_ring(st, Vector3(-0.7, 7.95, 2.22), Vector3(0.7, 7.95, 2.22), 0.08, 0.08, 6, wood)

	return _commit_mesh(st, mat)


## 31. Cầu Treo Gỗ Dây Thừng (Suspension Bridge - dài 8.0 m, rộng 2.8 m)
static func _mesh_suspension_bridge(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var wood := Color(0.52, 0.33, 0.17)
	var wood_dark := Color(0.38, 0.23, 0.11)
	var rope := Color(0.78, 0.65, 0.40)

	# 4 cột trụ gỗ ở 2 đầu cầu (-Z và +Z)
	for x in [-1.32, 1.32]:
		for z in [-3.85, 3.85]:
			_add_frustum_ring(st, Vector3(x, -0.4, z), Vector3(x, 1.85, z), 0.18, 0.15, 7, wood_dark)
			_add_octa_sphere(st, Vector3(x, 1.92, z), Vector3(0.19, 0.14, 0.19), rope)

	# 2 dây cáp/thừng chịu lực võng hình parabol hai bên thành cầu + dây treo dọc
	var segs := 8
	for s in segs:
		var t0 := float(s) / float(segs)
		var t1 := float(s + 1) / float(segs)
		var z0 := lerpf(-3.85, 3.85, t0)
		var z1 := lerpf(-3.85, 3.85, t1)
		var y0 := 1.72 - sin(t0 * PI) * 0.58
		var y1 := 1.72 - sin(t1 * PI) * 0.58
		for x in [-1.32, 1.32]:
			_add_frustum_ring(st, Vector3(x, y0, z0), Vector3(x, y1, z1), 0.055, 0.055, 5, rope)
			_add_frustum_ring(st, Vector3(x, 0.18, z0), Vector3(x, y0, z0), 0.035, 0.035, 4, rope.darkened(0.08))

	# 11 tấm ván gỗ lát mặt cầu + 2 thanh đà dọc dưới đáy
	_add_tapered_block(st, Vector3(-1.05, 0.0, 0.0), 0.14, Vector2(0.22, 7.9), Vector2(0.22, 7.9), wood_dark, wood_dark)
	_add_tapered_block(st, Vector3(1.05, 0.0, 0.0), 0.14, Vector2(0.22, 7.9), Vector2(0.22, 7.9), wood_dark, wood_dark)
	for i in 11:
		var pz := -3.5 + float(i) * 0.70
		var col := wood if i % 2 == 0 else wood.darkened(0.08)
		_add_tapered_block(st, Vector3(0.0, 0.12, pz), 0.14, Vector2(2.68, 0.56), Vector2(2.64, 0.54), wood_dark, col)

	return _commit_mesh(st, mat)


## 32. Đá Nhảy Ngọc Lam Cổ Đại (Stepping Stone Cyan - 2.3 × 0.55 × 2.3 m)
static func _mesh_stepping_stone_cyan(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var cyan_top := Color(0.45, 0.90, 0.94)
	var cyan_side := Color(0.26, 0.72, 0.80)
	var cyan_glow := Color(0.68, 0.98, 1.0)

	_add_tapered_block(st, Vector3(0, -0.35, 0), 0.45, Vector2(2.35, 2.35), Vector2(2.15, 2.15), cyan_side.darkened(0.15), cyan_side)
	_add_tapered_block(st, Vector3(0, 0.10, 0), 0.24, Vector2(2.15, 2.15), Vector2(1.92, 1.92), cyan_side, cyan_top)
	_add_tapered_block(st, Vector3(0, 0.34, 0), 0.05, Vector2(1.18, 1.18), Vector2(1.05, 1.05), cyan_glow, cyan_glow)

	return _commit_mesh(st, mat)


## 33. Cổng Đá Cổ Màu Tím (Purple Ancient Gate - rộng 6.4 m, cao 6.2 m đúng như hình 3D)
static func _mesh_purple_ancient_gate(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var purp_main := Color(0.66, 0.24, 0.86)
	var purp_dark := Color(0.45, 0.14, 0.62)
	var purp_light := Color(0.82, 0.42, 0.96)
	var rune_gold := Color(1.0, 0.78, 0.28)

	# 2 cột trụ lớn hai bên cổng + chân đế đá
	for sx in [-2.2, 2.2]:
		_add_tapered_block(st, Vector3(sx, 0.0, 0.0), 0.65, Vector2(1.55, 1.55), Vector2(1.32, 1.32), purp_dark, purp_main)
		_add_tapered_block(st, Vector3(sx, 0.65, 0.0), 4.65, Vector2(1.22, 1.22), Vector2(1.05, 1.05), purp_main, purp_light)
		_add_tapered_block(st, Vector3(sx, 2.6, 0.0), 0.35, Vector2(1.30, 1.30), Vector2(1.30, 1.30), rune_gold, rune_gold)

	# Xà ngang kép trên đỉnh cổng (Torii / Archway style) + Ngọc đỏ/vàng ở tâm
	_add_tapered_block(st, Vector3(0.0, 4.85, 0.0), 0.55, Vector2(6.2, 1.28), Vector2(6.0, 1.22), purp_dark, purp_main)
	_add_tapered_block(st, Vector3(0.0, 5.40, 0.0), 0.68, Vector2(6.8, 1.48), Vector2(7.2, 1.56), purp_main, purp_light)
	_add_octa_sphere(st, Vector3(0.0, 4.55, 0.0), Vector3(0.55, 0.55, 0.55), rune_gold)

	return _commit_mesh(st, mat)


## 34. Đền Cổ 4 Cột Lớn (Sandstone Temple - 12.0 × 10.0 m, cao 7.8 m cho Núi Đền)
static func _mesh_sandstone_temple(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var gold_stone := Color(0.95, 0.84, 0.46)
	var mid_stone := Color(0.84, 0.70, 0.35)
	var dark_stone := Color(0.68, 0.54, 0.25)
	var cyan_trim := Color(0.28, 0.86, 0.82)

	# Thềm tam cấp đế đền rộng 12 × 10 m
	_add_tapered_block(st, Vector3(0, 0.0, 0), 0.45, Vector2(12.2, 10.2), Vector2(11.8, 9.8), dark_stone, mid_stone)
	_add_tapered_block(st, Vector3(0, 0.45, 0), 0.45, Vector2(11.2, 9.2), Vector2(10.8, 8.8), mid_stone, gold_stone)

	# 4 đại trụ đá ở 4 góc + 2 trụ trung tâm phía Bắc
	for p in [
		Vector3(-4.4, 0.9, -3.4), Vector3(4.4, 0.9, -3.4),
		Vector3(-4.4, 0.9, 3.4), Vector3(4.4, 0.9, 3.4),
		Vector3(-1.6, 0.9, -3.4), Vector3(1.6, 0.9, -3.4),
	]:
		_add_tapered_block(st, p, 0.45, Vector2(1.45, 1.45), Vector2(1.25, 1.25), dark_stone, mid_stone)
		_add_fluted_column(st, p + Vector3(0, 0.45, 0), 4.6, 0.56, 0.50, 8, gold_stone, mid_stone)
		_add_tapered_block(st, p + Vector3(0, 5.05, 0), 0.45, Vector2(1.25, 1.25), Vector2(1.55, 1.55), dark_stone, gold_stone)

	# Mái đền phẳng nhiều tầng + phù điêu ngọc lam
	_add_tapered_block(st, Vector3(0, 6.4, 0), 0.75, Vector2(11.6, 9.6), Vector2(12.0, 10.0), mid_stone, gold_stone)
	_add_tapered_block(st, Vector3(0, 7.15, 0), 0.25, Vector2(12.1, 10.1), Vector2(12.1, 10.1), cyan_trim, cyan_trim)
	_add_tapered_block(st, Vector3(0, 7.40, 0), 0.55, Vector2(10.4, 8.4), Vector2(9.6, 7.6), dark_stone, gold_stone)

	return _commit_mesh(st, mat)


## 35. Trụ & Con Lăn Cáp Trượt Cổ Đại (Ancient Zipline Pole & Trolley)
static func _mesh_zipline_pole(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone := Color(0.76, 0.58, 0.34)
	var wood := Color(0.46, 0.27, 0.13)
	var gold := Color(0.94, 0.76, 0.24)
	var red_orb := Color(0.92, 0.24, 0.22)

	_add_tapered_block(st, Vector3.ZERO, 0.85, Vector2(1.65, 1.65), Vector2(1.25, 1.25), stone.darkened(0.15), stone)
	_add_frustum_ring(st, Vector3(0, 0.85, 0), Vector3(0, 4.15, 0), 0.26, 0.20, 8, wood)
	_add_tapered_block(st, Vector3(0, 3.70, 0), 0.32, Vector2(0.85, 0.85), Vector2(0.85, 0.85), gold, gold)
	_add_octa_sphere(st, Vector3(0, 4.45, 0), Vector3(0.38, 0.38, 0.38), red_orb)

	return _commit_mesh(st, mat)


static func _mesh_zipline_trolley(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var gold := Color(0.94, 0.76, 0.24)
	var wood := Color(0.44, 0.25, 0.12)
	_add_tapered_block(st, Vector3(0, -0.15, 0), 0.32, Vector2(0.42, 0.65), Vector2(0.42, 0.65), gold.darkened(0.15), gold)
	_add_frustum_ring(st, Vector3(0, -0.95, 0), Vector3(0, -0.15, 0), 0.05, 0.05, 6, gold)
	_add_frustum_ring(st, Vector3(-0.45, -0.95, 0), Vector3(0.45, -0.95, 0), 0.07, 0.07, 6, wood)

	return _commit_mesh(st, mat)


## 36. Thác Nước Sa Mạc (Desert Waterfall - rộng 4.2 m, cao 6.0 m)
static func _mesh_desert_waterfall() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var water_bright := Color(0.42, 0.88, 0.96, 0.88)
	var water_mid := Color(0.24, 0.74, 0.88, 0.88)
	var foam := Color(0.92, 0.98, 1.0, 0.95)

	_add_tapered_block(st, Vector3(0, 0.0, 0), 6.0, Vector2(4.0, 0.65), Vector2(3.8, 0.55), water_mid, water_bright)
	for x in [-1.4, -0.45, 0.45, 1.4]:
		_add_octa_sphere(st, Vector3(x, 0.32, 0.42), Vector3(0.62, 0.38, 0.52), foam)
		_add_octa_sphere(st, Vector3(x * 0.9, 5.85, 0.25), Vector3(0.50, 0.28, 0.42), foam)

	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.2
	return _commit_mesh(st, m)


## 37. Bến Tàu / Cầu Cảng Gỗ Gãy (Broken Wooden Pier - 2.6 × 6.4 m)
static func _mesh_broken_wooden_pier(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var wood := Color(0.48, 0.30, 0.15)
	var wood_dark := Color(0.34, 0.20, 0.10)
	var rope := Color(0.75, 0.62, 0.38)

	for x in [-1.1, 1.1]:
		for z in [-2.8, -0.8, 1.2, 2.8]:
			var h := 1.35 if z < 2.5 else 0.95
			_add_frustum_ring(st, Vector3(x, -0.8, z), Vector3(x, h, z), 0.15, 0.13, 6, wood_dark)
	_add_octa_sphere(st, Vector3(-1.1, 1.42, -2.8), Vector3(0.20, 0.12, 0.20), rope)

	for i in 9:
		var pz := -2.8 + float(i) * 0.68
		var yaw := 0.0 if i < 7 else (0.18 if i == 7 else -0.24)
		_add_oriented_box(st, Vector3(0.0, 0.82, pz), Vector3(2.55, 0.14, 0.52), Vector3(0, yaw, 0), wood_dark, wood)

	return _commit_mesh(st, mat)


## 38. Trụ Nhật Nguyệt Chuyển Ngày/Đêm (Sun/Moon Totem)
static func _mesh_sun_moon_totem_base(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var stone := Color(0.82, 0.66, 0.38)
	var stone_dark := Color(0.58, 0.44, 0.24)
	var gold := Color(0.98, 0.78, 0.24)
	var cyan := Color(0.28, 0.82, 0.96)

	_add_tapered_block(st, Vector3.ZERO, 0.45, Vector2(2.2, 2.2), Vector2(1.8, 1.8), stone_dark, stone)
	_add_tapered_block(st, Vector3(0, 0.45, 0), 1.65, Vector2(1.25, 1.25), Vector2(0.95, 0.95), stone, stone_dark)
	_add_tapered_block(st, Vector3(0, 1.15, 0), 0.24, Vector2(1.32, 1.32), Vector2(1.32, 1.32), gold, gold)
	_add_tapered_block(st, Vector3(0, 1.65, 0), 0.20, Vector2(1.18, 1.18), Vector2(1.18, 1.18), cyan, cyan)
	_add_tapered_block(st, Vector3(0, 2.10, 0), 0.28, Vector2(1.35, 1.35), Vector2(1.55, 1.55), stone_dark, gold)

	return _commit_mesh(st, mat)


static func _mesh_sun_moon_totem_ring(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gold := Color(0.98, 0.80, 0.25)
	var segs := 8
	var r := 0.78
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := Vector3(cos(a0) * r, sin(a0) * r, 0.0)
		var p1 := Vector3(cos(a1) * r, sin(a1) * r, 0.0)
		_add_frustum_ring(st, p0, p1, 0.075, 0.075, 5, gold)
	return _commit_mesh(st, mat)


static func _mesh_sun_moon_totem_orb() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_octa_sphere(st, Vector3.ZERO, Vector3(0.42, 0.42, 0.42), Color(1.0, 0.85, 0.28))
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.85, 0.28)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.82, 0.22)
	m.emission_energy_multiplier = 1.8
	return _commit_mesh(st, m)


## 39. Gương Phản Chiếu Nhật Nguyệt (Solar/Lunar Mirror)
static func _mesh_solar_mirror_base(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.78, 0.62, 0.36)
	var dark := Color(0.56, 0.42, 0.22)
	var gold := Color(0.95, 0.76, 0.24)
	_add_frustum_ring(st, Vector3.ZERO, Vector3(0, 0.35, 0), 0.95, 0.78, 8, dark)
	_add_frustum_ring(st, Vector3(0, 0.35, 0), Vector3(0, 0.85, 0), 0.48, 0.42, 8, stone)
	_add_frustum_ring(st, Vector3(0, 0.85, 0), Vector3(0, 0.98, 0), 0.55, 0.52, 8, gold)
	return _commit_mesh(st, mat)


static func _mesh_solar_mirror_frame(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gold := Color(0.96, 0.78, 0.22)
	var mirror_glass := Color(0.75, 0.96, 1.0)
	_add_frustum_ring(st, Vector3(-0.62, 0.98, 0), Vector3(-0.62, 1.65, 0), 0.08, 0.07, 6, gold)
	_add_frustum_ring(st, Vector3(0.62, 0.98, 0), Vector3(0.62, 1.65, 0), 0.08, 0.07, 6, gold)
	_add_tapered_block(st, Vector3(0, 1.02, 0), 1.05, Vector2(1.18, 0.22), Vector2(1.18, 0.22), gold, gold)
	_add_tapered_block(st, Vector3(0, 1.12, 0.06), 0.85, Vector2(0.96, 0.14), Vector2(0.96, 0.14), mirror_glass, mirror_glass)
	return _commit_mesh(st, mat)


## 40. Cột Đá Thu Sáng (Light Obelisk)
static func _mesh_light_obelisk_base(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.80, 0.64, 0.36)
	var dark := Color(0.58, 0.44, 0.24)
	var gold := Color(0.96, 0.78, 0.24)
	_add_tapered_block(st, Vector3.ZERO, 0.50, Vector2(1.65, 1.65), Vector2(1.35, 1.35), dark, stone)
	_add_tapered_block(st, Vector3(0, 0.50, 0), 2.35, Vector2(1.10, 1.10), Vector2(0.68, 0.68), stone, gold)
	return _commit_mesh(st, mat)


static func _mesh_light_obelisk_crystal() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(1.0, 0.85, 0.26)
	_add_cone_simple(st, Vector3(0, 2.85, 0), 0.46, 0.75, 4, col)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 1.2
	return _commit_mesh(st, m)


## 41. Hố Cát Lún Xoáy (Quicksand Pit - đường kính 5.2 m)
static func _mesh_quicksand_pit() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_cols := [
		Color(0.84, 0.68, 0.42),
		Color(0.74, 0.56, 0.32),
		Color(0.60, 0.43, 0.22),
		Color(0.42, 0.28, 0.14),
	]
	var radii := [2.6, 2.0, 1.35, 0.70]
	for i in 4:
		_add_frustum_ring(st, Vector3(0, 0.02 + float(i) * 0.015, 0), Vector3(0, 0.05 + float(i) * 0.015, 0), radii[i], radii[i] * 0.65, 12, ring_cols[i])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	return _commit_mesh(st, m)


## 42. Mạch Phun Cát / Cột Gió Nhiệt (Thermal Sand Geyser)
static func _mesh_sand_geyser_base(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rock := Color(0.72, 0.52, 0.28)
	var dark := Color(0.36, 0.24, 0.12)
	_add_frustum_ring(st, Vector3.ZERO, Vector3(0, 0.38, 0), 1.35, 0.85, 8, rock)
	_add_frustum_ring(st, Vector3(0, 0.05, 0), Vector3(0, 0.40, 0), 0.62, 0.55, 8, dark)
	return _commit_mesh(st, mat)


static func _mesh_sand_geyser_plume() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sand_wind := Color(0.96, 0.84, 0.55, 0.52)
	_add_frustum_ring(st, Vector3(0, 0.2, 0), Vector3(0, 2.8, 0), 0.55, 1.05, 8, sand_wind)
	_add_frustum_ring(st, Vector3(0, 2.8, 0), Vector3(0, 5.5, 0), 1.05, 1.45, 8, sand_wind.lightened(0.1))
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _commit_mesh(st, m)


## 43. Trụ Phong Linh Sa Mạc (Wind Chime Totem)
static func _mesh_wind_chime_base(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.76, 0.58, 0.34)
	var wood := Color(0.46, 0.28, 0.14)
	_add_tapered_block(st, Vector3.ZERO, 0.55, Vector2(1.35, 1.35), Vector2(1.05, 1.05), stone.darkened(0.15), stone)
	_add_frustum_ring(st, Vector3(0, 0.55, 0), Vector3(0, 3.25, 0), 0.16, 0.13, 7, wood)
	_add_frustum_ring(st, Vector3(-0.85, 3.05, 0), Vector3(0.85, 3.05, 0), 0.09, 0.09, 6, wood)
	return _commit_mesh(st, mat)


static func _mesh_wind_chime_tubes(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var brass := Color(0.95, 0.78, 0.28)
	var teal := Color(0.28, 0.85, 0.78)
	for x in [-0.62, -0.22, 0.22, 0.62]:
		var len := 0.95 + absf(x) * 0.45
		_add_frustum_ring(st, Vector3(x, 0.0, 0), Vector3(x, -len, 0), 0.065, 0.065, 6, brass)
	_add_octa_sphere(st, Vector3(0, -0.45, 0), Vector3(0.18, 0.18, 0.18), teal)
	return _commit_mesh(st, mat)


## 44. Trụ Xoay Phù Điêu 4 Mặt (Hieroglyph Dial)
static func _mesh_hieroglyph_dial_base(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.76, 0.58, 0.32)
	var dark := Color(0.54, 0.38, 0.20)
	_add_tapered_block(st, Vector3.ZERO, 0.55, Vector2(1.65, 1.65), Vector2(1.38, 1.38), dark, stone)
	_add_tapered_block(st, Vector3(0, 2.35, 0), 0.35, Vector2(1.38, 1.38), Vector2(1.52, 1.52), dark, stone)
	return _commit_mesh(st, mat)


static func _mesh_hieroglyph_dial_drum(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.84, 0.68, 0.38)
	var gold := Color(0.98, 0.80, 0.24)
	var cyan := Color(0.25, 0.88, 0.84)
	var red := Color(0.88, 0.28, 0.24)
	var purp := Color(0.72, 0.32, 0.92)
	_add_tapered_block(st, Vector3(0, -0.90, 0), 1.80, Vector2(1.18, 1.18), Vector2(1.18, 1.18), stone, stone.darkened(0.1))
	# 4 biểu tượng nổi trên 4 mặt (+Z: Mặt trời vàng, +X: Trăng xanh, -Z: Hồng ngọc, -X: Tím cổ đại)
	_add_tapered_block(st, Vector3(0, -0.35, 0.60), 0.70, Vector2(0.55, 0.12), Vector2(0.55, 0.12), gold, gold)
	_add_tapered_block(st, Vector3(0.60, -0.35, 0), 0.70, Vector2(0.12, 0.55), Vector2(0.12, 0.55), cyan, cyan)
	_add_tapered_block(st, Vector3(0, -0.35, -0.60), 0.70, Vector2(0.55, 0.12), Vector2(0.55, 0.12), red, red)
	_add_tapered_block(st, Vector3(-0.60, -0.35, 0), 0.70, Vector2(0.12, 0.55), Vector2(0.12, 0.55), purp, purp)
	return _commit_mesh(st, mat)


# =====================================================================
# Hàm đóng gói Scene (.tscn) cho các Assets & Cơ quan Giải đố Mới
# =====================================================================

static func _save_stepping_stone_cyan_scene(mesh: ArrayMesh) -> void:
	var root := AnimatableBody3D.new()
	root.name = "SteppingStoneCyan"
	root.set_script(load("res://components/puzzle/tidal_stepping_stone.gd"))

	var mi := MeshInstance3D.new()
	mi.name = "Visual"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = _box_shape(Vector3(2.15, 0.65, 2.15))
	cs.position = Vector3(0, 0.02, 0)
	root.add_child(cs)
	cs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/stepping_stone_cyan.tscn")
	root.free()


static func _save_purple_ancient_gate_scene(mesh: ArrayMesh) -> void:
	var path := OBJECTS_DIR + "/purple_ancient_gate.tscn"
	if _is_preserved_scene(path):
		return
	var root := StaticBody3D.new()
	root.name = "PurpleAncientGate"

	var mi := MeshInstance3D.new()
	mi.name = "Visual"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root

	for sx in [-2.2, 2.2]:
		var cs := CollisionShape3D.new()
		cs.name = "PillarColW" if sx < 0 else "PillarColE"
		cs.shape = _box_shape(Vector3(1.3, 5.4, 1.3))
		cs.position = Vector3(sx, 2.7, 0.0)
		root.add_child(cs)
		cs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/purple_ancient_gate.tscn")
	root.free()


static func _save_sandstone_temple_scene(mesh: ArrayMesh) -> void:
	var path := OBJECTS_DIR + "/sandstone_temple.tscn"
	if _is_preserved_scene(path):
		return
	var root := StaticBody3D.new()
	root.name = "SandstoneTemple"

	var mi := MeshInstance3D.new()
	mi.name = "Visual"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root

	var base_cs := CollisionShape3D.new()
	base_cs.name = "BaseCol"
	base_cs.shape = _box_shape(Vector3(11.6, 0.9, 9.6))
	base_cs.position = Vector3(0, 0.45, 0)
	root.add_child(base_cs)
	base_cs.owner = root

	var idx := 1
	for p in [
		Vector3(-4.4, 3.4, -3.4), Vector3(4.4, 3.4, -3.4),
		Vector3(-4.4, 3.4, 3.4), Vector3(4.4, 3.4, 3.4),
	]:
		var pcs := CollisionShape3D.new()
		pcs.name = "PillarCol_%d" % idx
		idx += 1
		pcs.shape = _cyl_shape(0.65, 5.2)
		pcs.position = p
		root.add_child(pcs)
		pcs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/sandstone_temple.tscn")
	root.free()


static func _save_ancient_zipline_scene(pole_mesh: ArrayMesh, trolley_mesh: ArrayMesh) -> void:
	var root := Node3D.new()
	root.name = "AncientZipline"
	root.set_script(load("res://components/puzzle/ancient_zipline.gd"))

	var start_pole := MeshInstance3D.new()
	start_pole.name = "StartPole"
	start_pole.mesh = pole_mesh
	root.add_child(start_pole)
	start_pole.owner = root

	var end_pole := MeshInstance3D.new()
	end_pole.name = "EndPole"
	end_pole.mesh = pole_mesh
	end_pole.position = Vector3(0, -24.0, 72.0)
	root.add_child(end_pole)
	end_pole.owner = root

	var cable := MeshInstance3D.new()
	cable.name = "CableMesh"
	root.add_child(cable)
	cable.owner = root

	var trolley := MeshInstance3D.new()
	trolley.name = "Trolley"
	trolley.mesh = trolley_mesh
	trolley.position = Vector3(0, 3.8, 0)
	root.add_child(trolley)
	trolley.owner = root

	var grab := Area3D.new()
	grab.name = "GrabArea"
	grab.collision_layer = 0
	grab.collision_mask = 15
	grab.position = Vector3(0, 2.2, 0)
	root.add_child(grab)
	grab.owner = root

	var gcs := CollisionShape3D.new()
	gcs.name = "CollisionShape3D"
	gcs.shape = _box_shape(Vector3(3.2, 3.6, 3.2))
	grab.add_child(gcs)
	gcs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/ancient_zipline.tscn")
	root.free()


static func _save_sun_moon_totem_scene(base_mesh: ArrayMesh, ring_mesh: ArrayMesh, orb_mesh: ArrayMesh) -> void:
	var root := StaticBody3D.new()
	root.name = "SunMoonTotem"
	root.set_script(load("res://components/puzzle/sun_moon_totem.gd"))

	var vis := Node3D.new()
	vis.name = "Visual"
	root.add_child(vis)
	vis.owner = root

	var base := MeshInstance3D.new()
	base.name = "BasePillar"
	base.mesh = base_mesh
	vis.add_child(base)
	base.owner = root

	var ring := MeshInstance3D.new()
	ring.name = "HaloRing"
	ring.mesh = ring_mesh
	ring.position = Vector3(0, 2.75, 0)
	vis.add_child(ring)
	ring.owner = root

	var orb := MeshInstance3D.new()
	orb.name = "SunMoonOrb"
	orb.mesh = orb_mesh
	orb.position = Vector3(0, 2.75, 0)
	vis.add_child(orb)
	orb.owner = root

	var light := OmniLight3D.new()
	light.name = "OmniLight3D"
	light.position = Vector3(0, 3.1, 0)
	light.light_color = Color(1.0, 0.82, 0.24)
	light.light_energy = 1.8
	light.omni_range = 10.0
	root.add_child(light)
	light.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = _cyl_shape(0.85, 2.8)
	cs.position = Vector3(0, 1.4, 0)
	root.add_child(cs)
	cs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/sun_moon_totem.tscn")
	root.free()


static func _save_solar_mirror_scene(base_mesh: ArrayMesh, frame_mesh: ArrayMesh) -> void:
	var root := StaticBody3D.new()
	root.name = "SolarMirror"
	root.set_script(load("res://components/puzzle/solar_mirror.gd"))

	var vis := Node3D.new()
	vis.name = "Visual"
	root.add_child(vis)
	vis.owner = root

	var base := MeshInstance3D.new()
	base.name = "Pedestal"
	base.mesh = base_mesh
	vis.add_child(base)
	base.owner = root

	var frame := MeshInstance3D.new()
	frame.name = "MirrorFrame"
	frame.mesh = frame_mesh
	vis.add_child(frame)
	frame.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = _cyl_shape(0.75, 2.1)
	cs.position = Vector3(0, 1.05, 0)
	root.add_child(cs)
	cs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/solar_mirror.tscn")
	root.free()


static func _save_light_obelisk_scene(base_mesh: ArrayMesh, crystal_mesh: ArrayMesh) -> void:
	var root := StaticBody3D.new()
	root.name = "LightObelisk"
	root.set_script(load("res://components/puzzle/light_obelisk.gd"))

	var vis := Node3D.new()
	vis.name = "Visual"
	root.add_child(vis)
	vis.owner = root

	var base := MeshInstance3D.new()
	base.name = "Shaft"
	base.mesh = base_mesh
	vis.add_child(base)
	base.owner = root

	var crys := MeshInstance3D.new()
	crys.name = "TopCrystal"
	crys.mesh = crystal_mesh
	vis.add_child(crys)
	crys.owner = root

	var light := OmniLight3D.new()
	light.name = "OmniLight3D"
	light.position = Vector3(0, 3.4, 0)
	light.light_color = Color(1.0, 0.82, 0.24)
	light.light_energy = 0.4
	light.omni_range = 8.0
	root.add_child(light)
	light.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = _box_shape(Vector3(1.3, 3.5, 1.3))
	cs.position = Vector3(0, 1.75, 0)
	root.add_child(cs)
	cs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/light_obelisk.tscn")
	root.free()


static func _save_quicksand_pit_scene(mesh: ArrayMesh) -> void:
	var root := Node3D.new()
	root.name = "QuicksandPit"
	root.set_script(load("res://components/hazards/quicksand_pit.gd"))

	var vis := MeshInstance3D.new()
	vis.name = "Visual"
	vis.mesh = mesh
	root.add_child(vis)
	vis.owner = root

	var area := Area3D.new()
	area.name = "SinkArea"
	area.collision_layer = 0
	area.collision_mask = 15
	root.add_child(area)
	area.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = _cyl_shape(2.45, 1.2)
	cs.position = Vector3(0, 0.4, 0)
	area.add_child(cs)
	cs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/quicksand_pit.tscn")
	root.free()


static func _save_sand_geyser_scene(base_mesh: ArrayMesh, plume_mesh: ArrayMesh) -> void:
	var root := Node3D.new()
	root.name = "SandGeyser"
	root.set_script(load("res://components/puzzle/sand_geyser.gd"))

	var base := MeshInstance3D.new()
	base.name = "VentBase"
	base.mesh = base_mesh
	root.add_child(base)
	base.owner = root

	var plume := MeshInstance3D.new()
	plume.name = "Plume"
	plume.mesh = plume_mesh
	root.add_child(plume)
	plume.owner = root

	var area := Area3D.new()
	area.name = "UpdraftArea"
	area.collision_layer = 0
	area.collision_mask = 15
	root.add_child(area)
	area.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = _cyl_shape(1.35, 8.8)
	cs.position = Vector3(0, 4.4, 0)
	area.add_child(cs)
	cs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/sand_geyser.tscn")
	root.free()


static func _save_wind_chime_totem_scene(base_mesh: ArrayMesh, tubes_mesh: ArrayMesh) -> void:
	var root := StaticBody3D.new()
	root.name = "WindChimeTotem"
	root.set_script(load("res://components/puzzle/wind_chime_totem.gd"))

	var vis := Node3D.new()
	vis.name = "Visual"
	root.add_child(vis)
	vis.owner = root

	var base := MeshInstance3D.new()
	base.name = "BasePost"
	base.mesh = base_mesh
	vis.add_child(base)
	base.owner = root

	var tubes := MeshInstance3D.new()
	tubes.name = "ChimeTubes"
	tubes.mesh = tubes_mesh
	tubes.position = Vector3(0, 3.05, 0)
	vis.add_child(tubes)
	tubes.owner = root

	var orb := MeshInstance3D.new()
	orb.name = "AuraOrb"
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.48
	orb.mesh = sm
	orb.position = Vector3(0, 3.45, 0)
	vis.add_child(orb)
	orb.owner = root

	var barea := Area3D.new()
	barea.name = "BulletCatchArea"
	barea.collision_layer = 0
	barea.collision_mask = 15
	barea.position = Vector3(0, 2.3, 0)
	root.add_child(barea)
	barea.owner = root

	var bcs := CollisionShape3D.new()
	bcs.name = "CollisionShape3D"
	bcs.shape = _box_shape(Vector3(1.8, 2.2, 1.2))
	barea.add_child(bcs)
	bcs.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = _cyl_shape(0.65, 3.3)
	cs.position = Vector3(0, 1.65, 0)
	root.add_child(cs)
	cs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/wind_chime_totem.tscn")
	root.free()


static func _save_hieroglyph_dial_scene(base_mesh: ArrayMesh, drum_mesh: ArrayMesh) -> void:
	var root := StaticBody3D.new()
	root.name = "HieroglyphDial"
	root.set_script(load("res://components/puzzle/hieroglyph_dial.gd"))

	var vis := Node3D.new()
	vis.name = "Visual"
	root.add_child(vis)
	vis.owner = root

	var base := MeshInstance3D.new()
	base.name = "BasePedestal"
	base.mesh = base_mesh
	vis.add_child(base)
	base.owner = root

	var drum := MeshInstance3D.new()
	drum.name = "DialDrum"
	drum.mesh = drum_mesh
	drum.position = Vector3(0, 1.45, 0)
	vis.add_child(drum)
	drum.owner = root

	var crest := MeshInstance3D.new()
	crest.name = "TopCrest"
	var sm := SphereMesh.new()
	sm.radius = 0.28
	sm.height = 0.56
	crest.mesh = sm
	crest.position = Vector3(0, 2.95, 0)
	vis.add_child(crest)
	crest.owner = root

	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	cs.shape = _box_shape(Vector3(1.4, 2.9, 1.4))
	cs.position = Vector3(0, 1.45, 0)
	root.add_child(cs)
	cs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/hieroglyph_dial.tscn")
	root.free()


# =====================================================================
# Hàm hình học cơ sở (SurfaceTool)
# =====================================================================

static func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)
	st.set_color(col)
	st.add_vertex(c)


static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_add_tri(st, a, b, c, col)
	_add_tri(st, a, c, d, col)


static func _add_frustum_ring(st: SurfaceTool, p0: Vector3, p1: Vector3, r0: float, r1: float, seg: int, col: Color) -> void:
	var axis := (p1 - p0).normalized()
	var up := Vector3.UP if absf(axis.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
	var side := axis.cross(up).normalized()
	var fwd := side.cross(axis).normalized()
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var d0 := side * cos(a0) + fwd * sin(a0)
		var d1 := side * cos(a1) + fwd * sin(a1)
		var b0 := p0 + d0 * r0
		var b1 := p0 + d1 * r0
		var t0 := p1 + d0 * r1
		var t1 := p1 + d1 * r1
		var c := col.darkened(0.10) if i % 2 == 1 else col
		_add_quad(st, b0, t0, t1, b1, c)


static func _add_cone_simple(st: SurfaceTool, base: Vector3, r: float, h: float, seg: int, col: Color) -> void:
	var tip := base + Vector3(0, h, 0)
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var b0 := base + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var b1 := base + Vector3(cos(a1) * r, 0, sin(a1) * r)
		_add_tri(st, b0, tip, b1, col.darkened(0.08) if i % 2 == 1 else col)


static func _add_octa_sphere(st: SurfaceTool, center: Vector3, radii: Vector3, col: Color) -> void:
	var rings := 4
	var segs := 8
	for r in rings:
		var v0 := PI * float(r) / float(rings)
		var v1 := PI * float(r + 1) / float(rings)
		for s in segs:
			var u0 := TAU * float(s) / float(segs)
			var u1 := TAU * float(s + 1) / float(segs)
			var p00 := center + Vector3(sin(v0) * cos(u0) * radii.x, cos(v0) * radii.y, sin(v0) * sin(u0) * radii.z)
			var p01 := center + Vector3(sin(v0) * cos(u1) * radii.x, cos(v0) * radii.y, sin(v0) * sin(u1) * radii.z)
			var p10 := center + Vector3(sin(v1) * cos(u0) * radii.x, cos(v1) * radii.y, sin(v1) * sin(u0) * radii.z)
			var p11 := center + Vector3(sin(v1) * cos(u1) * radii.x, cos(v1) * radii.y, sin(v1) * sin(u1) * radii.z)
			var shade := col.lightened(0.08) if r < 2 else col.darkened(0.10)
			if (r + s) % 2 == 1:
				shade = shade.darkened(0.06)
			_add_quad(st, p00, p01, p11, p10, shade)


static func _add_oriented_ellipsoid(st: SurfaceTool, center: Vector3, radii: Vector3, rot: Vector3, col: Color) -> void:
	var basis := Basis.from_euler(rot)
	var rings := 4
	var segs := 8
	for r in rings:
		var v0 := PI * float(r) / float(rings)
		var v1 := PI * float(r + 1) / float(rings)
		for s in segs:
			var u0 := TAU * float(s) / float(segs)
			var u1 := TAU * float(s + 1) / float(segs)
			var p00 := center + basis * Vector3(sin(v0) * cos(u0) * radii.x, cos(v0) * radii.y, sin(v0) * sin(u0) * radii.z)
			var p01 := center + basis * Vector3(sin(v0) * cos(u1) * radii.x, cos(v0) * radii.y, sin(v0) * sin(u1) * radii.z)
			var p10 := center + basis * Vector3(sin(v1) * cos(u0) * radii.x, cos(v1) * radii.y, sin(v1) * sin(u0) * radii.z)
			var p11 := center + basis * Vector3(sin(v1) * cos(u1) * radii.x, cos(v1) * radii.y, sin(v1) * sin(u1) * radii.z)
			var shade := col.lightened(0.06) if r < 2 else col.darkened(0.08)
			_add_quad(st, p00, p01, p11, p10, shade)


static func _add_tapered_block(st: SurfaceTool, base_center: Vector3, h: float, b_size: Vector2, t_size: Vector2,
		col_side: Color, col_top: Color) -> void:
	var bx := b_size.x * 0.5
	var bz := b_size.y * 0.5
	var tx := t_size.x * 0.5
	var tz := t_size.y * 0.5
	var b0 := base_center + Vector3(-bx, 0, -bz)
	var b1 := base_center + Vector3(bx, 0, -bz)
	var b2 := base_center + Vector3(bx, 0, bz)
	var b3 := base_center + Vector3(-bx, 0, bz)
	var t0 := base_center + Vector3(-tx, h, -tz)
	var t1 := base_center + Vector3(tx, h, -tz)
	var t2 := base_center + Vector3(tx, h, tz)
	var t3 := base_center + Vector3(-tx, h, tz)

	_add_quad(st, b0, t0, t1, b1, col_side.darkened(0.12))
	_add_quad(st, b1, t1, t2, b2, col_side)
	_add_quad(st, b2, t2, t3, b3, col_side.lightened(0.05))
	_add_quad(st, b3, t3, t0, b0, col_side.darkened(0.08))
	_add_quad(st, t0, t3, t2, t1, col_top)


static func _add_oriented_box(st: SurfaceTool, center: Vector3, size: Vector3, rot: Vector3,
		col_side: Color, col_top: Color) -> void:
	var basis := Basis.from_euler(rot)
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var b0 := center + basis * Vector3(-hx, -hy, -hz)
	var b1 := center + basis * Vector3(hx, -hy, -hz)
	var b2 := center + basis * Vector3(hx, -hy, hz)
	var b3 := center + basis * Vector3(-hx, -hy, hz)
	var t0 := center + basis * Vector3(-hx, hy, -hz)
	var t1 := center + basis * Vector3(hx, hy, -hz)
	var t2 := center + basis * Vector3(hx, hy, hz)
	var t3 := center + basis * Vector3(-hx, hy, hz)

	_add_quad(st, b0, t0, t1, b1, col_side.darkened(0.12))
	_add_quad(st, b1, t1, t2, b2, col_side)
	_add_quad(st, b2, t2, t3, b3, col_side.lightened(0.05))
	_add_quad(st, b3, t3, t0, b0, col_side.darkened(0.08))
	_add_quad(st, t0, t3, t2, t1, col_top)
	_add_quad(st, b0, b1, b2, b3, col_side.darkened(0.20))


static func _box_shape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


static func _cyl_shape(r: float, h: float) -> CylinderShape3D:
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	return s


static func _sphere_shape(r: float) -> SphereShape3D:
	var s := SphereShape3D.new()
	s.radius = r
	return s


# =====================================================================
# HÌNH HỌC VÀ SCENE CHO 10 ASSETS XE KÉO & SẠP CHỢ SA MẠC (CHI TIẾT & SÁNG)
# =====================================================================

# Bảng màu sa mạc ấm áp, sáng và rực rỡ dưới ánh nắng (Sunlit Desert Acacia & Sandstone)
const BZ_WOOD := Color(0.86, 0.60, 0.32)
const BZ_WOOD_LIGHT := Color(0.92, 0.68, 0.38)
const BZ_WOOD_DARK := Color(0.70, 0.46, 0.22)
const BZ_WOOD_POLE := Color(0.84, 0.56, 0.26)

const BZ_IRON := Color(0.70, 0.72, 0.76)
const BZ_IRON_DARK := Color(0.52, 0.54, 0.58)
const BZ_ROPE := Color(0.90, 0.80, 0.56)

const BZ_CLAY := Color(0.92, 0.62, 0.40)
const BZ_CLAY_DARK := Color(0.76, 0.46, 0.26)
const BZ_CLAY_BAND := Color(0.98, 0.84, 0.66)

const BZ_CANVAS := Color(0.98, 0.96, 0.88)
const BZ_CANVAS_UNDER := Color(0.90, 0.85, 0.74)
const BZ_SACK := Color(0.88, 0.78, 0.58)
const BZ_GRAIN := Color(0.96, 0.84, 0.48)


static func _add_disc(st: SurfaceTool, center: Vector3, normal: Vector3, r: float, seg: int, col: Color) -> void:
	var norm := normal.normalized()
	var up := Vector3.UP if absf(norm.dot(Vector3.UP)) < 0.90 else Vector3.RIGHT
	var side := norm.cross(up).normalized()
	var fwd := side.cross(norm).normalized()
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var p0 := center + (side * cos(a0) + fwd * sin(a0)) * r
		var p1 := center + (side * cos(a1) + fwd * sin(a1)) * r
		_add_tri(st, center, p0, p1, col)


static func _add_barrel(st: SurfaceTool, center: Vector3, axis: Vector3, length: float,
		r_mid: float, r_end: float, seg: int, col_wood: Color, col_iron: Color) -> void:
	var ax := axis.normalized()
	var p_start := center - ax * (length * 0.5)
	var p_end := center + ax * (length * 0.5)
	var p_mid := center
	var p_q1 := center - ax * (length * 0.25)
	var p_q2 := center + ax * (length * 0.25)
	var r_quarter: float = lerp(r_end, r_mid, 0.72)

	_add_frustum_ring(st, p_start, p_q1, r_end, r_quarter, seg, col_wood)
	_add_frustum_ring(st, p_q1, p_mid, r_quarter, r_mid, seg, col_wood.lightened(0.04))
	_add_frustum_ring(st, p_mid, p_q2, r_mid, r_quarter, seg, col_wood.darkened(0.04))
	_add_frustum_ring(st, p_q2, p_end, r_quarter, r_end, seg, col_wood.darkened(0.08))

	# Nắp thùng thụt vào nhẹ bên trong vành (chime rim)
	_add_disc(st, p_start + ax * 0.02, -ax, r_end * 0.96, seg, col_wood.darkened(0.14))
	_add_disc(st, p_end - ax * 0.02, ax, r_end * 0.96, seg, col_wood.darkened(0.10))

	# 4 Đai sắt sáng bóng (2 đai mép + 2 đai bụng)
	var hoop_w := length * 0.045
	var r_h_mid := r_mid + 0.012
	var r_h_end: float = lerp(r_end, r_mid, 0.35) + 0.012

	var h_pos_q1 := center - ax * (length * 0.18)
	var h_pos_q2 := center + ax * (length * 0.18)
	var h_pos_e1 := center - ax * (length * 0.40)
	var h_pos_e2 := center + ax * (length * 0.40)

	_add_frustum_ring(st, h_pos_q1 - ax * (hoop_w * 0.5), h_pos_q1 + ax * (hoop_w * 0.5), r_h_mid, r_h_mid, seg, col_iron)
	_add_frustum_ring(st, h_pos_q2 - ax * (hoop_w * 0.5), h_pos_q2 + ax * (hoop_w * 0.5), r_h_mid, r_h_mid, seg, col_iron)
	_add_frustum_ring(st, h_pos_e1 - ax * (hoop_w * 0.5), h_pos_e1 + ax * (hoop_w * 0.5), r_h_end, r_h_end, seg, col_iron)
	_add_frustum_ring(st, h_pos_e2 - ax * (hoop_w * 0.5), h_pos_e2 + ax * (hoop_w * 0.5), r_h_end, r_h_end, seg, col_iron)

	# Lỗ xả bung-hole với vành kim loại & nút gỗ/đồng
	var up_dir := Vector3.UP if absf(ax.dot(Vector3.UP)) < 0.85 else Vector3.FORWARD
	var plug_pos := center + up_dir * (r_mid + 0.012)
	_add_frustum_ring(st, plug_pos, plug_pos + up_dir * 0.025, 0.042, 0.038, 7, col_iron)
	_add_cone_simple(st, plug_pos + up_dir * 0.02, 0.032, 0.035, 6, col_wood.lightened(0.12))


static func _add_cart_wheel(st: SurfaceTool, center: Vector3, radius: float, is_left: bool,
		col_wood: Color, col_iron: Color) -> void:
	var width := 0.085
	var h_len := 0.20
	var hub_x0 := center.x - (h_len * 0.5 if is_left else -h_len * 0.5)
	var hub_x1 := center.x + (h_len * 0.5 if is_left else -h_len * 0.5)
	var hub_p0 := Vector3(hub_x0, center.y, center.z)
	var hub_p1 := Vector3(hub_x1, center.y, center.z)

	# Trục moay-ơ gỗ bậc kép
	_add_frustum_ring(st, hub_p0, hub_p1, 0.09, 0.08, 8, col_wood.darkened(0.08))
	_add_disc(st, hub_p1, Vector3.LEFT if is_left else Vector3.RIGHT, 0.08, 8, col_iron)

	# Chốt hãm nan hoa (linchpin) nhô ra ngoài trục
	var pin_x := hub_x1 + (0.04 if is_left else -0.04)
	_add_oriented_box(st, Vector3(pin_x, center.y, center.z), Vector3(0.025, 0.14, 0.025), Vector3.ZERO, col_wood.lightened(0.10), col_wood.lightened(0.15))

	var r_in := radius - 0.075
	var r_out := radius
	var r_iron := radius + 0.014
	var seg := 16
	var x_in := center.x - width * 0.5
	var x_out := center.x + width * 0.5

	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var c0 := cos(a0)
		var s0 := sin(a0)
		var c1 := cos(a1)
		var s1 := sin(a1)

		var p_in0_a := Vector3(x_in, center.y + s0 * r_in, center.z + c0 * r_in)
		var p_in0_b := Vector3(x_out, center.y + s0 * r_in, center.z + c0 * r_in)
		var p_in1_a := Vector3(x_in, center.y + s1 * r_in, center.z + c1 * r_in)
		var p_in1_b := Vector3(x_out, center.y + s1 * r_in, center.z + c1 * r_in)

		var p_out0_a := Vector3(x_in, center.y + s0 * r_out, center.z + c0 * r_out)
		var p_out0_b := Vector3(x_out, center.y + s0 * r_out, center.z + c0 * r_out)
		var p_out1_a := Vector3(x_in, center.y + s1 * r_out, center.z + c1 * r_out)
		var p_out1_b := Vector3(x_out, center.y + s1 * r_out, center.z + c1 * r_out)

		var p_ir0_a := Vector3(x_in, center.y + s0 * r_iron, center.z + c0 * r_iron)
		var p_ir0_b := Vector3(x_out, center.y + s0 * r_iron, center.z + c0 * r_iron)
		var p_ir1_a := Vector3(x_in, center.y + s1 * r_iron, center.z + c1 * r_iron)
		var p_ir1_b := Vector3(x_out, center.y + s1 * r_iron, center.z + c1 * r_iron)

		var wood_shade := col_wood if i % 2 == 0 else col_wood.lightened(0.04)
		_add_quad(st, p_in0_a, p_in1_a, p_out1_a, p_out0_a, wood_shade)
		_add_quad(st, p_in0_b, p_out0_b, p_out1_b, p_in1_b, wood_shade)
		_add_quad(st, p_in0_a, p_in0_b, p_in1_b, p_in1_a, col_wood.darkened(0.12))
		# Vành thép sáng bên ngoài
		_add_quad(st, p_ir0_a, p_ir1_a, p_ir1_b, p_ir0_b, col_iron)

	# 8 Nan hoa căm gỗ có tán và vát côn
	for k in 8:
		var ang := TAU * float(k) / 8.0
		var dir := Vector3(0, sin(ang), cos(ang))
		var spk_start := center + dir * 0.08
		var spk_end := center + dir * r_in
		_add_frustum_ring(st, spk_start, spk_end, 0.026, 0.022, 6, col_wood.lightened(0.06))
		# Đinh tán vành sắt tại chân nan hoa
		var rivet_pos := center + dir * r_out
		_add_oriented_box(st, Vector3(center.x + (0.045 if is_left else -0.045), rivet_pos.y, rivet_pos.z),
				Vector3(0.015, 0.02, 0.02), Vector3.ZERO, col_iron.darkened(0.2), col_iron)


static func _add_cart_chassis(st: SurfaceTool, axle_y: float, tilt_rad: float,
		col_wood: Color, col_dark: Color, col_iron: Color) -> void:
	var wheel_r := 0.46
	_add_cart_wheel(st, Vector3(-0.78, axle_y, 0.0), wheel_r, true, col_wood, col_iron)
	_add_cart_wheel(st, Vector3(0.78, axle_y, 0.0), wheel_r, false, col_wood, col_iron)

	# Cụm dầm trục thép & đế giữ gỗ
	_add_oriented_box(st, Vector3(0.0, axle_y, 0.0), Vector3(1.52, 0.09, 0.09), Vector3.ZERO, col_dark, col_wood)
	_add_oriented_box(st, Vector3(-0.52, axle_y + 0.05, 0.0), Vector3(0.12, 0.06, 0.12), Vector3.ZERO, col_iron, col_iron.lightened(0.1))
	_add_oriented_box(st, Vector3(0.52, axle_y + 0.05, 0.0), Vector3(0.12, 0.06, 0.12), Vector3.ZERO, col_iron, col_iron.lightened(0.1))

	var basis := Basis.from_euler(Vector3(tilt_rad, 0, 0))
	var cart_center := Vector3(0, axle_y + 0.06, 0)
	var rot_euler := Vector3(tilt_rad, 0, 0)

	# 2 Càng xe kéo dọc dài
	var beam_len := 2.75
	var beam_z_mid := -0.30
	var beam_size := Vector3(0.085, 0.095, beam_len)
	_add_oriented_box(st, cart_center + basis * Vector3(-0.52, 0.0, beam_z_mid), beam_size, rot_euler, col_wood, col_wood.lightened(0.06))
	_add_oriented_box(st, cart_center + basis * Vector3(0.52, 0.0, beam_z_mid), beam_size, rot_euler, col_wood, col_wood.lightened(0.06))

	# Tay nắm kéo ngang phía đầu càng xe (Crossbar Handle)
	_add_oriented_box(st, cart_center + basis * Vector3(0.0, 0.0, -1.60), Vector3(1.12, 0.07, 0.07), rot_euler, col_wood.lightened(0.05), col_wood.lightened(0.10))

	# 2 Chân chống đỡ phụ dưới đầu càng
	_add_oriented_box(st, cart_center + basis * Vector3(-0.52, -0.16, -1.35), Vector3(0.065, 0.30, 0.065), rot_euler, col_dark, col_wood)
	_add_oriented_box(st, cart_center + basis * Vector3(0.52, -0.16, -1.35), Vector3(0.065, 0.30, 0.065), rot_euler, col_dark, col_wood)

	# 4 Dầm ngang chịu lực sàn xe
	var cross_z: Array[float] = [-0.60, -0.10, 0.45, 0.98]
	for cz: float in cross_z:
		_add_oriented_box(st, cart_center + basis * Vector3(0.0, 0.0, cz), Vector3(0.98, 0.075, 0.08), rot_euler, col_dark, col_wood)

	# 6 Ván lót sàn xe có khe và vân so le
	var plank_len := 1.60
	var plank_z := 0.20
	var plank_x: Array[float] = [-0.44, -0.26, -0.09, 0.09, 0.26, 0.44]
	for px: float in plank_x:
		var p_col: Color = col_wood.lightened(0.05) if int(absf(px * 100)) % 2 == 0 else col_wood
		_add_oriented_box(st, cart_center + basis * Vector3(px, 0.06, plank_z), Vector3(0.16, 0.04, plank_len), rot_euler, p_col.darkened(0.06), p_col)

	# 3 Cặp trụ cọc thành xe mỗi bên
	var stake_z: Array[float] = [-0.55, 0.20, 0.95]
	for sz: float in stake_z:
		_add_oriented_box(st, cart_center + basis * Vector3(-0.54, 0.24, sz), Vector3(0.065, 0.40, 0.065), rot_euler, col_wood, col_wood.lightened(0.06))
		_add_oriented_box(st, cart_center + basis * Vector3(0.54, 0.24, sz), Vector3(0.065, 0.40, 0.065), rot_euler, col_wood, col_wood.lightened(0.06))

	# Thanh tay vịn trên thành xe
	var rail_len := 1.56
	_add_oriented_box(st, cart_center + basis * Vector3(-0.54, 0.42, 0.20), Vector3(0.06, 0.07, rail_len), rot_euler, col_dark, col_wood.lightened(0.06))
	_add_oriented_box(st, cart_center + basis * Vector3(0.54, 0.42, 0.20), Vector3(0.06, 0.07, rail_len), rot_euler, col_dark, col_wood.lightened(0.06))

	# CHI TIẾT ĐẶC TRƯNG TỪ HÌNH 1: Giằng chéo chữ X trên thành xe (Diagonal Cross-Braces)
	var x_bays: Array[Vector2] = [Vector2(-0.55, 0.20), Vector2(0.20, 0.95)]
	for bay: Vector2 in x_bays:
		var z_mid := (bay.x + bay.y) * 0.5
		var bay_len := bay.y - bay.x
		_add_oriented_box(st, cart_center + basis * Vector3(-0.54, 0.22, z_mid), Vector3(0.035, 0.045, bay_len * 1.05), rot_euler + Vector3(0.38, 0, 0), col_wood.lightened(0.08), col_wood)
		_add_oriented_box(st, cart_center + basis * Vector3(-0.54, 0.22, z_mid), Vector3(0.035, 0.045, bay_len * 1.05), rot_euler - Vector3(0.38, 0, 0), col_wood.lightened(0.08), col_wood)
		_add_oriented_box(st, cart_center + basis * Vector3(0.54, 0.22, z_mid), Vector3(0.035, 0.045, bay_len * 1.05), rot_euler + Vector3(0.38, 0, 0), col_wood.lightened(0.08), col_wood)
		_add_oriented_box(st, cart_center + basis * Vector3(0.54, 0.22, z_mid), Vector3(0.035, 0.045, bay_len * 1.05), rot_euler - Vector3(0.38, 0, 0), col_wood.lightened(0.08), col_wood)

	# Ván chắn trước & sau thành xe
	_add_oriented_box(st, cart_center + basis * Vector3(0.0, 0.24, -0.55), Vector3(1.04, 0.18, 0.045), rot_euler, col_wood, col_wood.lightened(0.05))
	_add_oriented_box(st, cart_center + basis * Vector3(0.0, 0.20, 0.98), Vector3(1.04, 0.14, 0.045), rot_euler, col_wood, col_wood.lightened(0.05))

	# Bản mã bọc góc bằng sắt (Iron Corner Brackets) ở 4 góc thùng xe
	var corner_corners: Array[Vector2] = [
		Vector2(-0.54, -0.55), Vector2(0.54, -0.55),
		Vector2(-0.54, 0.98), Vector2(0.54, 0.98)
	]
	for cc: Vector2 in corner_corners:
		_add_oriented_box(st, cart_center + basis * Vector3(cc.x, 0.16, cc.y), Vector3(0.08, 0.16, 0.08), rot_euler, col_iron.darkened(0.15), col_iron)


static func _add_sack(st: SurfaceTool, center: Vector3, radii: Vector3, rot: Vector3, col: Color) -> void:
	_add_oriented_ellipsoid(st, center, radii, rot, col)
	var basis := Basis.from_euler(rot)
	var neck_pos := center + basis * Vector3(0, radii.y * 0.92, 0)
	var rope_col := BZ_ROPE
	_add_frustum_ring(st, neck_pos, neck_pos + basis * Vector3(0, 0.045, 0), radii.x * 0.30, radii.x * 0.28, 7, rope_col)
	var tuft_base := neck_pos + basis * Vector3(0, 0.04, 0)
	_add_cone_simple(st, tuft_base, radii.x * 0.38, 0.09, 7, col.lightened(0.10))


static func _add_open_sack(st: SurfaceTool, center: Vector3, radii: Vector3, rot: Vector3, col: Color, col_grain: Color) -> void:
	_add_oriented_ellipsoid(st, center, radii, rot, col)
	var basis := Basis.from_euler(rot)
	var rim_pos := center + basis * Vector3(0, radii.y * 0.70, 0)
	_add_frustum_ring(st, rim_pos, rim_pos + basis * Vector3(0, 0.06, 0), radii.x * 0.85, radii.x * 0.88, 8, col.darkened(0.06))
	_add_disc(st, rim_pos + basis * Vector3(0, 0.05, 0), basis * Vector3.UP, radii.x * 0.80, 8, col_grain)


static func _add_amphora(st: SurfaceTool, base: Vector3, h: float, r_max: float, col: Color, col_dark: Color) -> void:
	var r_pedestal := r_max * 0.44
	var r_belly := r_max
	var r_shoulder := r_max * 0.60
	var r_neck := r_max * 0.38
	var r_rim := r_max * 0.56

	var y0 := base
	var y1 := base + Vector3(0, h * 0.10, 0)
	var y2 := base + Vector3(0, h * 0.48, 0)
	var y3 := base + Vector3(0, h * 0.72, 0)
	var y4 := base + Vector3(0, h * 0.92, 0)
	var y5 := base + Vector3(0, h, 0)

	_add_frustum_ring(st, y0, y1, r_pedestal * 0.85, r_pedestal, 8, col_dark)
	_add_frustum_ring(st, y1, y2, r_pedestal, r_belly, 8, col)
	_add_frustum_ring(st, y2, y3, r_belly, r_shoulder, 8, col.lightened(0.06))
	# Vành hoa văn trang trí kẻ chỉ quanh vai bình
	_add_frustum_ring(st, y3 - Vector3(0, h * 0.04, 0), y3, r_shoulder * 1.02, r_shoulder, 8, BZ_CLAY_BAND)
	_add_frustum_ring(st, y3, y4, r_shoulder, r_neck, 8, col_dark)
	# Vành trang trí quanh cổ bình
	_add_frustum_ring(st, y4 - Vector3(0, h * 0.03, 0), y4, r_neck * 1.04, r_neck, 8, BZ_CLAY_BAND)
	_add_frustum_ring(st, y4, y5, r_neck, r_rim, 8, col.lightened(0.08))
	_add_disc(st, y0, Vector3.DOWN, r_pedestal * 0.85, 8, col_dark)
	_add_disc(st, y5, Vector3.UP, r_rim * 0.82, 8, Color(0.24, 0.14, 0.08))

	# 2 Quai cong thanh thoát phong cách amphora cổ
	for sign_x: float in [-1.0, 1.0]:
		var h0 := base + Vector3(sign_x * r_belly * 0.85, h * 0.58, 0)
		var h1 := base + Vector3(sign_x * (r_belly + 0.11), h * 0.78, 0)
		var h2 := base + Vector3(sign_x * r_neck * 1.15, h * 0.90, 0)
		_add_frustum_ring(st, h0, h1, 0.024, 0.022, 5, col)
		_add_frustum_ring(st, h1, h2, 0.022, 0.020, 5, col)


static func _add_round_pot(st: SurfaceTool, base: Vector3, h: float, r_max: float, col: Color) -> void:
	var y0 := base
	var y1 := base + Vector3(0, h * 0.15, 0)
	var y2 := base + Vector3(0, h * 0.60, 0)
	var y3 := base + Vector3(0, h * 0.85, 0)
	var y4 := base + Vector3(0, h, 0)
	_add_frustum_ring(st, y0, y1, r_max * 0.55, r_max * 0.75, 8, col.darkened(0.12))
	_add_frustum_ring(st, y1, y2, r_max * 0.75, r_max, 8, col)
	# Vành hoa văn sáng quanh thân
	_add_frustum_ring(st, y2 - Vector3(0, h * 0.05, 0), y2, r_max * 1.02, r_max, 8, BZ_CLAY_BAND)
	_add_frustum_ring(st, y2, y3, r_max, r_max * 0.72, 8, col.lightened(0.05))
	_add_frustum_ring(st, y3, y4, r_max * 0.72, r_max * 0.82, 8, col.darkened(0.08))
	_add_disc(st, y0, Vector3.DOWN, r_max * 0.55, 8, col.darkened(0.15))
	_add_disc(st, y4, Vector3.UP, r_max * 0.72, 8, Color(0.20, 0.12, 0.07))
	# Nắp đậy gốm có núm tròn trên đỉnh
	var lid_base := y4 + Vector3(0, 0.01, 0)
	_add_frustum_ring(st, lid_base, lid_base + Vector3(0, h * 0.12, 0), r_max * 0.74, r_max * 0.20, 8, col.lightened(0.08))
	_add_octa_sphere(st, lid_base + Vector3(0, h * 0.15, 0), Vector3(0.035, 0.035, 0.035), BZ_CLAY_BAND)


static func _add_bottle(st: SurfaceTool, base: Vector3, h: float, r: float, col: Color, col_cork: Color) -> void:
	var y0 := base
	var y1 := base + Vector3(0, h * 0.62, 0)
	var y2 := base + Vector3(0, h * 0.78, 0)
	var y3 := base + Vector3(0, h * 0.92, 0)
	var y4 := base + Vector3(0, h, 0)
	_add_frustum_ring(st, y0, y1, r, r, 7, col)
	_add_frustum_ring(st, y1, y2, r, r * 0.40, 7, col.lightened(0.12))
	_add_frustum_ring(st, y2, y3, r * 0.40, r * 0.35, 7, col)
	_add_frustum_ring(st, y3, y4, r * 0.34, r * 0.30, 6, col_cork)
	_add_disc(st, y0, Vector3.DOWN, r, 7, col.darkened(0.15))
	_add_disc(st, y4, Vector3.UP, r * 0.30, 6, col_cork.lightened(0.12))


static func _add_market_timber_frame(st: SurfaceTool, col_wood: Color, col_dark: Color, col_rope: Color) -> void:
	# 4 Cột trụ đứng (cao hơn ở phía sau: 2.75m, phía trước: 2.30m)
	# Cột nhô cao quá điểm nối giao điểm mái ~0.20m đúng phong cách rustic timber trong hình
	var posts := [
		[Vector3(-1.30, 0, -0.80), Vector3(-1.30, 2.80, -0.80), 0.07],
		[Vector3(1.30, 0, -0.80), Vector3(1.30, 2.80, -0.80), 0.07],
		[Vector3(-1.30, 0, 0.80), Vector3(-1.30, 2.45, 0.80), 0.07],
		[Vector3(1.30, 0, 0.80), Vector3(1.30, 2.45, 0.80), 0.07],
	]
	for pl in posts:
		var p0: Vector3 = pl[0]
		var p1: Vector3 = pl[1]
		var r: float = pl[2]
		_add_frustum_ring(st, p0, p1, r, r * 0.86, 7, col_wood)

	# Xà ngang nóc & xà ngang trước/sau vươn dài ra ngoài 2 bên đầu hồi (Overhanging Beam Tips)
	_add_frustum_ring(st, Vector3(-1.55, 2.58, -0.80), Vector3(1.55, 2.58, -0.80), 0.055, 0.055, 7, col_dark)
	_add_frustum_ring(st, Vector3(-1.55, 2.18, 0.80), Vector3(1.55, 2.18, 0.80), 0.055, 0.055, 7, col_dark)
	_add_frustum_ring(st, Vector3(-1.30, 2.58, -1.02), Vector3(-1.30, 2.18, 1.02), 0.055, 0.055, 7, col_wood)
	_add_frustum_ring(st, Vector3(1.30, 2.58, -1.02), Vector3(1.30, 2.18, 1.02), 0.055, 0.055, 7, col_wood)
	_add_frustum_ring(st, Vector3(0.0, 2.58, -0.98), Vector3(0.0, 2.18, 0.98), 0.050, 0.050, 7, col_dark)

	# CHI TIẾT TỪ HÌNH 2: Thanh giằng chéo 2 bên hông (Side Diagonal Bracing Poles)
	_add_frustum_ring(st, Vector3(-1.30, 0.40, -0.78), Vector3(-1.30, 2.10, 0.78), 0.040, 0.036, 6, col_wood.darkened(0.06))
	_add_frustum_ring(st, Vector3(-1.30, 0.40, 0.78), Vector3(-1.30, 2.48, -0.78), 0.040, 0.036, 6, col_wood.darkened(0.06))
	_add_frustum_ring(st, Vector3(1.30, 0.40, -0.78), Vector3(1.30, 2.10, 0.78), 0.040, 0.036, 6, col_wood.darkened(0.06))
	_add_frustum_ring(st, Vector3(1.30, 0.40, 0.78), Vector3(1.30, 2.48, -0.78), 0.040, 0.036, 6, col_wood.darkened(0.06))

	# Dây thừng bện sáng màu quấn chặt quanh tất cả các điểm giao mộng gỗ (Rope Lashings)
	var rope_nodes: Array[Vector3] = [
		Vector3(-1.30, 2.58, -0.80), Vector3(1.30, 2.58, -0.80),
		Vector3(-1.30, 2.18, 0.80), Vector3(1.30, 2.18, 0.80),
		Vector3(0.0, 2.58, -0.80), Vector3(0.0, 2.18, 0.80),
		Vector3(-1.30, 1.25, 0.0), Vector3(1.30, 1.25, 0.0)
	]
	for rn: Vector3 in rope_nodes:
		_add_frustum_ring(st, rn - Vector3(0, 0.05, 0), rn + Vector3(0, 0.05, 0), 0.085, 0.085, 7, col_rope)


static func _add_market_counter_steps(st: SurfaceTool, col_wood: Color, col_dark: Color) -> void:
	# Bậc quầy thấp (y=0.82m) & Bậc quầy cao (y=1.12m)
	_add_oriented_box(st, Vector3(0.0, 0.82, 0.48), Vector3(2.36, 0.06, 0.48), Vector3.ZERO, col_dark, col_wood.lightened(0.06))
	_add_oriented_box(st, Vector3(0.0, 1.12, 0.02), Vector3(2.36, 0.06, 0.48), Vector3.ZERO, col_dark, col_wood.lightened(0.08))

	# Ván ốp mặt trước (Front Clapboards) 3 thanh gỗ xếp lớp chồng mí tạo vân nổi
	_add_oriented_box(st, Vector3(0.0, 0.20, 0.71), Vector3(2.36, 0.36, 0.04), Vector3.ZERO, col_wood, col_dark)
	_add_oriented_box(st, Vector3(0.0, 0.52, 0.72), Vector3(2.36, 0.36, 0.04), Vector3.ZERO, col_wood.lightened(0.04), col_wood)
	_add_oriented_box(st, Vector3(0.0, 0.97, 0.25), Vector3(2.36, 0.28, 0.04), Vector3.ZERO, col_wood, col_wood.lightened(0.05))

	# 2 Tấm ốp thành bên hông quầy
	_add_oriented_box(st, Vector3(-1.16, 0.55, 0.25), Vector3(0.05, 1.10, 0.94), Vector3.ZERO, col_dark, col_wood)
	_add_oriented_box(st, Vector3(1.16, 0.55, 0.25), Vector3(0.05, 1.10, 0.94), Vector3.ZERO, col_dark, col_wood)


static func _add_canvas_awning(st: SurfaceTool, x0: float, x1: float,
		col_canvas: Color, col_underside: Color) -> void:
	# Đường cong võng tự nhiên của vải bạt (Catinary Sag) + Rủ trước che nắng (Front Valance)
	var pts: Array[Vector2] = [
		Vector2(-0.82, 2.60), # Neo phía sau
		Vector2(-0.30, 2.44), # Võng nhẹ giữa nhịp
		Vector2(0.28, 2.30),  # Dốc về phía trước
		Vector2(0.82, 2.20),  # Vắt qua xà trước
		Vector2(0.84, 1.82),  # Tà rủ xuống chắn nắng sa mạc
	]
	for idx in pts.size() - 1:
		var pt_a: Vector2 = pts[idx]
		var pt_b: Vector2 = pts[idx + 1]
		var z_a: float = pt_a.x
		var y_a: float = pt_a.y
		var z_b: float = pt_b.x
		var y_b: float = pt_b.y

		var p0 := Vector3(x0, y_a, z_a)
		var p1 := Vector3(x1, y_a, z_a)
		var p2 := Vector3(x1, y_b, z_b)
		var p3 := Vector3(x0, y_b, z_b)

		_add_quad(st, p0, p1, p2, p3, col_canvas)
		_add_quad(st, p0, p3, p2, p1, col_underside)

	# 4 Dây chằng góc giữ mép bạt căng vào cột
	var cord_col := BZ_ROPE
	_add_frustum_ring(st, Vector3(x0, 2.60, -0.82), Vector3(x0, 2.75, -0.82), 0.015, 0.015, 4, cord_col)
	_add_frustum_ring(st, Vector3(x1, 2.60, -0.82), Vector3(x1, 2.75, -0.82), 0.015, 0.015, 4, cord_col)
	_add_frustum_ring(st, Vector3(x0, 2.20, 0.82), Vector3(x0, 2.35, 0.82), 0.015, 0.015, 4, cord_col)
	_add_frustum_ring(st, Vector3(x1, 2.20, 0.82), Vector3(x1, 2.35, 0.82), 0.015, 0.015, 4, cord_col)


static func _add_market_goods(st: SurfaceTool) -> void:
	var wood_plate := Color(0.68, 0.44, 0.22)
	var meat_crust := Color(0.78, 0.28, 0.18)
	var meat_cut := Color(0.88, 0.38, 0.28)
	var bone_col := Color(0.96, 0.94, 0.88)
	var cheese_col := Color(0.98, 0.86, 0.32)
	var bread_col := Color(0.90, 0.66, 0.36)
	var clay := BZ_CLAY
	var sack := BZ_SACK
	var cork := Color(0.84, 0.68, 0.45)
	var brass := Color(0.92, 0.78, 0.32)

	# 1. TREO TRÊN XÀ NHÀ (Ceiling Rafter Hangings - Hình 2)
	# Lồng đèn dầu bằng đồng treo móc xích
	_add_cone_simple(st, Vector3(-0.45, 2.36, 0.15), 0.09, 0.08, 6, brass)
	_add_frustum_ring(st, Vector3(-0.45, 2.28, 0.15), Vector3(-0.45, 2.36, 0.15), 0.07, 0.08, 6, Color(0.98, 0.90, 0.60))
	_add_cone_simple(st, Vector3(-0.45, 2.28, 0.15), 0.07, -0.06, 6, brass.darkened(0.15))
	_add_frustum_ring(st, Vector3(-0.45, 2.36, 0.15), Vector3(-0.45, 2.50, 0.15), 0.012, 0.012, 4, BZ_IRON)

	# Chuỗi 4 củ tỏi ngà treo bện dây
	var garlic_y := 2.45
	for gi in 4:
		var g_pos := Vector3(0.40, garlic_y - float(gi) * 0.065, 0.15)
		_add_octa_sphere(st, g_pos, Vector3(0.032, 0.035, 0.032), Color(0.96, 0.94, 0.88))
	_add_frustum_ring(st, Vector3(0.40, garlic_y, 0.15), Vector3(0.40, 2.55, 0.15), 0.012, 0.012, 4, BZ_ROPE)

	# Chuỗi 4 quả ớt đỏ / xúc xích khô treo
	var pepper_y := 2.45
	for pi in 4:
		var p_pos := Vector3(0.58, pepper_y - float(pi) * 0.07, 0.15)
		_add_oriented_ellipsoid(st, p_pos, Vector3(0.024, 0.045, 0.024), Vector3(0.1, 0, 0.2), Color(0.85, 0.18, 0.15))
	_add_frustum_ring(st, Vector3(0.58, pepper_y, 0.15), Vector3(0.58, 2.55, 0.15), 0.012, 0.012, 4, BZ_ROPE)

	# 2. QUẦY DƯỚI (Main Counter Level, y = 0.82m)
	# Mâm gỗ đựng đùi cừu nướng với vết cắt thịt hồng và ống xương trắng
	_add_oriented_box(st, Vector3(-0.62, 0.86, 0.48), Vector3(0.44, 0.03, 0.34), Vector3.ZERO, wood_plate, wood_plate.lightened(0.08))
	_add_oriented_ellipsoid(st, Vector3(-0.65, 0.94, 0.48), Vector3(0.18, 0.09, 0.12), Vector3(0, 0.2, 0), meat_crust)
	_add_disc(st, Vector3(-0.52, 0.94, 0.48), Vector3.RIGHT, 0.08, 7, meat_cut)
	_add_frustum_ring(st, Vector3(-0.50, 0.94, 0.45), Vector3(-0.36, 1.00, 0.42), 0.026, 0.018, 5, bone_col)

	# Bánh phô mai lớn vàng ươm bị khuyết 1 lát cắt (wedge)
	_add_frustum_ring(st, Vector3(-0.16, 0.85, 0.48), Vector3(-0.16, 0.96, 0.48), 0.16, 0.16, 8, cheese_col)
	_add_disc(st, Vector3(-0.16, 0.96, 0.48), Vector3.UP, 0.16, 8, cheese_col.lightened(0.08))
	# Miếng phô mai cắt rời để bên cạnh
	_add_cone_simple(st, Vector3(0.04, 0.85, 0.40), 0.09, 0.08, 4, cheese_col.lightened(0.05))

	# 2 Ổ bánh mì vàng giòn trên đĩa
	_add_octa_sphere(st, Vector3(0.22, 0.90, 0.40), Vector3(0.13, 0.055, 0.11), bread_col)
	_add_octa_sphere(st, Vector3(0.32, 0.90, 0.50), Vector3(0.12, 0.050, 0.10), bread_col.darkened(0.06))

	# 3 Bát gia vị thơm lừng sắc màu (ớt đỏ paprika, nghệ vàng saffron, muối biển)
	_add_round_pot(st, Vector3(0.58, 0.85, 0.48), 0.14, 0.11, clay)
	_add_disc(st, Vector3(0.58, 0.98, 0.48), Vector3.UP, 0.09, 7, Color(0.94, 0.22, 0.16)) # Paprika đỏ

	_add_round_pot(st, Vector3(0.84, 0.85, 0.48), 0.14, 0.11, clay.lightened(0.06))
	_add_disc(st, Vector3(0.84, 0.98, 0.48), Vector3.UP, 0.09, 7, Color(0.98, 0.78, 0.18)) # Saffron vàng

	_add_round_pot(st, Vector3(1.05, 0.85, 0.48), 0.12, 0.09, clay.darkened(0.10))
	_add_disc(st, Vector3(1.05, 0.96, 0.48), Vector3.UP, 0.075, 7, Color(0.96, 0.96, 0.94)) # Muối biển

	# 3. QUẦY TRÊN (Upper Shelf Level, y = 1.12m)
	# Dãy 4 chai thủy tinh màu sắc tươi sáng có nút bấc bần
	_add_bottle(st, Vector3(-0.85, 1.15, 0.02), 0.32, 0.055, Color(0.30, 0.62, 0.35), cork) # Dầu ô liu xanh
	_add_bottle(st, Vector3(-0.70, 1.15, 0.02), 0.35, 0.060, Color(0.78, 0.18, 0.22), cork) # Rượu vang đỏ
	_add_bottle(st, Vector3(-0.55, 1.15, 0.02), 0.28, 0.050, Color(0.90, 0.65, 0.20), cork) # Giấm táo hổ phách
	_add_bottle(st, Vector3(-0.40, 1.15, 0.02), 0.26, 0.045, Color(0.28, 0.58, 0.82), cork) # Nước thần xanh lam

	# Hộp tráp đựng tiền/gia vị quý bằng gỗ viền đồng
	_add_oriented_box(st, Vector3(0.78, 1.22, 0.02), Vector3(0.34, 0.15, 0.22), Vector3(0, 0.15, 0), wood_plate, brass)
	_add_oriented_box(st, Vector3(0.78, 1.25, 0.13), Vector3(0.04, 0.05, 0.02), Vector3(0, 0.15, 0), brass, brass.lightened(0.2))

	# 2 Chén uống nước đất nung
	_add_round_pot(st, Vector3(0.18, 1.15, 0.02), 0.12, 0.08, clay.lightened(0.08))
	_add_round_pot(st, Vector3(0.38, 1.15, 0.02), 0.11, 0.075, clay)

	# 4. BÊN HÔNG & DƯỚI ĐẤT (Sides & Ground)
	# Vò amphora lớn có hoa văn & bình vò có nắp bên trái
	_add_amphora(st, Vector3(-1.46, 0.0, 0.65), 0.88, 0.30, clay, BZ_CLAY_DARK)
	_add_round_pot(st, Vector3(-1.46, 0.0, 0.15), 0.48, 0.26, clay.lightened(0.06))

	# Bao tải ngũ cốc mở miệng lộ hạt vàng ươm & bao thắt miệng bên phải
	_add_open_sack(st, Vector3(1.48, 0.24, 0.42), Vector3(0.34, 0.24, 0.30), Vector3(0, 0.25, 0), sack, BZ_GRAIN)
	_add_sack(st, Vector3(1.48, 0.54, 0.38), Vector3(0.28, 0.18, 0.24), Vector3(0.1, -0.2, 0.15), sack.lightened(0.06))


# =====================================================================
# SINH MESH CHO 10 ASSETS XE KÉO & SẠP CHỢ SA MẠC
# =====================================================================

static func _mesh_desert_cart_empty(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_wood := BZ_WOOD
	var col_dark := BZ_WOOD_DARK
	var col_iron := BZ_IRON
	_add_cart_chassis(st, 0.46, -0.13, col_wood, col_dark, col_iron)

	# Dây thừng cuộn & vò gốm để trên sàn xe rỗng
	var basis := Basis.from_euler(Vector3(-0.13, 0, 0))
	var cart_center := Vector3(0, 0.52, 0)
	_add_frustum_ring(st, cart_center + basis * Vector3(0.20, 0.10, 0.10), cart_center + basis * Vector3(0.20, 0.16, 0.10), 0.14, 0.13, 7, BZ_ROPE)
	_add_round_pot(st, cart_center + basis * Vector3(-0.22, 0.08, 0.35), 0.28, 0.15, BZ_CLAY)

	var m := st.commit()
	if mat != null:
		m.surface_set_material(0, mat)
	return m


static func _mesh_desert_cart_barrel(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_wood := BZ_WOOD
	var col_dark := BZ_WOOD_DARK
	var col_iron := BZ_IRON
	var clay := BZ_CLAY
	var tilt := -0.06
	_add_cart_chassis(st, 0.46, tilt, col_wood, col_dark, col_iron)

	var basis := Basis.from_euler(Vector3(tilt, 0, 0))
	var cart_center := Vector3(0, 0.52, 0)

	# 2 Khối nêm gỗ chữ V chèn thùng (Cradle Support Chocks)
	_add_oriented_box(st, cart_center + basis * Vector3(0.0, 0.12, -0.15), Vector3(0.78, 0.13, 0.14), Vector3(tilt, 0, 0), col_dark, col_wood)
	_add_oriented_box(st, cart_center + basis * Vector3(0.0, 0.12, 0.55), Vector3(0.78, 0.13, 0.14), Vector3(tilt, 0, 0), col_dark, col_wood)

	# Thùng bồn nước lớn với 4 đai thép sáng
	var b_center := cart_center + basis * Vector3(0.0, 0.46, 0.20)
	_add_barrel(st, b_center, basis * Vector3.FORWARD, 1.28, 0.40, 0.31, 10, col_wood.lightened(0.04), col_iron)

	# 2 Dây thừng/đai sắt chằng chặt thùng vào sàn xe (Tie-down Straps)
	_add_frustum_ring(st, b_center - basis * Vector3(0, 0, 0.30), b_center - basis * Vector3(0, 0, 0.26), 0.41, 0.41, 8, BZ_ROPE)
	_add_frustum_ring(st, b_center + basis * Vector3(0, 0, 0.30), b_center + basis * Vector3(0, 0, 0.34), 0.41, 0.41, 8, BZ_ROPE)

	# Vòi đồng rót nước/rượu ở đuôi thùng (Bronze Spigot / Valve)
	var spigot_pos := b_center + basis * Vector3(0.0, -0.12, 0.65)
	_add_frustum_ring(st, spigot_pos, spigot_pos + basis * Vector3(0, 0, 0.08), 0.024, 0.020, 5, Color(0.92, 0.78, 0.32))
	_add_oriented_box(st, spigot_pos + basis * Vector3(0, 0.03, 0.06), Vector3(0.06, 0.015, 0.015), Vector3(tilt, 0, 0), Color(0.92, 0.78, 0.32), Color(0.96, 0.85, 0.40))

	# Chum amphora hoa văn & bình gốm có nắp đặt bên xe dưới đất
	_add_amphora(st, Vector3(-0.95, 0.0, 0.45), 0.62, 0.24, clay, BZ_CLAY_DARK)
	_add_round_pot(st, Vector3(-0.95, 0.0, 0.05), 0.38, 0.20, clay.lightened(0.06))

	var m := st.commit()
	if mat != null:
		m.surface_set_material(0, mat)
	return m


static func _mesh_desert_cart_supplies(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_wood := BZ_WOOD
	var col_dark := BZ_WOOD_DARK
	var col_iron := BZ_IRON
	var sack := BZ_SACK
	var clay := BZ_CLAY
	var tilt := -0.06
	_add_cart_chassis(st, 0.46, tilt, col_wood, col_dark, col_iron)

	var basis := Basis.from_euler(Vector3(tilt, 0, 0))
	var cart_center := Vector3(0, 0.52, 0)

	# Hòm rương gỗ chở hàng nẹp góc sắt đặt ở đuôi xe
	_add_oriented_box(st, cart_center + basis * Vector3(0.0, 0.24, 0.62), Vector3(0.68, 0.32, 0.42), Vector3(tilt, 0, 0), col_dark, col_wood.lightened(0.08))
	_add_oriented_box(st, cart_center + basis * Vector3(0.0, 0.25, 0.62), Vector3(0.70, 0.06, 0.44), Vector3(tilt, 0, 0), col_iron, col_iron.lightened(0.12))

	# 4 Bao tải hàng xếp so le trên sàn xe
	_add_sack(st, cart_center + basis * Vector3(-0.20, 0.24, -0.15), Vector3(0.26, 0.18, 0.22), Vector3(tilt, 0.2, 0.0), sack)
	_add_sack(st, cart_center + basis * Vector3(0.20, 0.24, 0.15), Vector3(0.25, 0.17, 0.23), Vector3(tilt, -0.15, 0.0), sack.lightened(0.06))
	_add_sack(st, cart_center + basis * Vector3(-0.16, 0.24, 0.22), Vector3(0.27, 0.18, 0.24), Vector3(tilt, 0.1, 0.0), sack.darkened(0.05))
	_add_sack(st, cart_center + basis * Vector3(0.02, 0.46, 0.05), Vector3(0.25, 0.17, 0.22), Vector3(tilt, -0.1, 0.0), sack.lightened(0.04))

	# Chum gốm amphora & bình vò chèn cùng hàng
	_add_amphora(st, cart_center + basis * Vector3(0.26, 0.08, -0.32), 0.50, 0.19, clay, BZ_CLAY_DARK)
	_add_round_pot(st, cart_center + basis * Vector3(-0.25, 0.08, -0.32), 0.34, 0.17, clay.lightened(0.08))

	# Đèn dầu đồng nhỏ treo trên cọc thành xe phía sau
	var l_pos := cart_center + basis * Vector3(-0.58, 0.48, 0.20)
	_add_cone_simple(st, l_pos, 0.065, 0.06, 5, Color(0.92, 0.78, 0.32))
	_add_frustum_ring(st, l_pos - basis * Vector3(0, 0.06, 0), l_pos, 0.05, 0.06, 5, Color(0.98, 0.90, 0.60))

	# Dưới đất: Chum amphora đứng & 2 chai rượu
	_add_amphora(st, Vector3(0.98, 0.0, 0.30), 0.56, 0.22, clay, BZ_CLAY_DARK)
	_add_bottle(st, Vector3(0.98, 0.0, 0.65), 0.28, 0.05, Color(0.30, 0.62, 0.35), Color(0.84, 0.68, 0.45))
	_add_bottle(st, Vector3(1.10, 0.0, 0.60), 0.24, 0.045, Color(0.78, 0.18, 0.22), Color(0.84, 0.68, 0.45))

	var m := st.commit()
	if mat != null:
		m.surface_set_material(0, mat)
	return m


static func _mesh_desert_barrel_stack(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_wood := BZ_WOOD
	var col_dark := BZ_WOOD_DARK
	var col_iron := BZ_IRON
	var clay := BZ_CLAY

	# 2 Thanh dầm gỗ lót đáy (Foundation Runner Beams)
	_add_oriented_box(st, Vector3(0.0, 0.05, -0.40), Vector3(2.20, 0.10, 0.12), Vector3.ZERO, col_dark, col_wood)
	_add_oriented_box(st, Vector3(0.0, 0.05, 0.40), Vector3(2.20, 0.10, 0.12), Vector3.ZERO, col_dark, col_wood)

	# 3 Thùng tầng đáy
	_add_barrel(st, Vector3(-0.70, 0.42, 0.0), Vector3.FORWARD, 1.22, 0.38, 0.30, 10, col_wood, col_iron)
	_add_barrel(st, Vector3(0.0, 0.42, 0.0), Vector3.FORWARD, 1.22, 0.38, 0.30, 10, col_wood.lightened(0.05), col_iron)
	_add_barrel(st, Vector3(0.70, 0.42, 0.0), Vector3.FORWARD, 1.22, 0.38, 0.30, 10, col_wood.darkened(0.04), col_iron)

	# 2 Thùng tầng trên đỉnh (Pyramid Tier)
	_add_barrel(st, Vector3(-0.35, 1.06, 0.0), Vector3.FORWARD, 1.22, 0.38, 0.30, 10, col_wood.lightened(0.03), col_iron)
	_add_barrel(st, Vector3(0.35, 1.06, 0.0), Vector3.FORWARD, 1.22, 0.38, 0.30, 10, col_wood, col_iron)

	# 4 Khối nêm gỗ hình tam giác chống lăn 2 bên
	_add_cone_simple(st, Vector3(-1.12, 0.08, -0.30), 0.12, 0.18, 4, col_dark)
	_add_cone_simple(st, Vector3(-1.12, 0.08, 0.30), 0.12, 0.18, 4, col_dark)
	_add_cone_simple(st, Vector3(1.12, 0.08, -0.30), 0.12, 0.18, 4, col_dark)
	_add_cone_simple(st, Vector3(1.12, 0.08, 0.30), 0.12, 0.18, 4, col_dark)

	# Dây thừng thắt chằng ngang 2 thùng đỉnh
	_add_frustum_ring(st, Vector3(0.0, 1.44, -0.25), Vector3(0.0, 1.44, -0.21), 0.40, 0.40, 7, BZ_ROPE)

	# Xô gỗ múc nước & chum gốm bên đống thùng
	_add_frustum_ring(st, Vector3(-1.22, 0.0, 0.55), Vector3(-1.22, 0.34, 0.55), 0.15, 0.18, 8, col_wood.darkened(0.06))
	_add_frustum_ring(st, Vector3(-1.22, 0.08, 0.55), Vector3(-1.22, 0.12, 0.55), 0.165, 0.165, 8, col_iron)
	_add_amphora(st, Vector3(1.22, 0.0, 0.48), 0.54, 0.22, clay, BZ_CLAY_DARK)

	var m := st.commit()
	if mat != null:
		m.surface_set_material(0, mat)
	return m


static func _mesh_desert_supply_pile(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sack := BZ_SACK
	var clay := BZ_CLAY
	var cork := Color(0.84, 0.68, 0.45)

	# Hòm gỗ nhỏ đựng đồ quý có nắp thanh ván
	_add_oriented_box(st, Vector3(-0.62, 0.16, -0.15), Vector3(0.48, 0.32, 0.34), Vector3(0, 0.25, 0), BZ_WOOD_DARK, BZ_WOOD.lightened(0.08))
	_add_oriented_box(st, Vector3(-0.62, 0.17, -0.15), Vector3(0.50, 0.05, 0.36), Vector3(0, 0.25, 0), BZ_IRON, BZ_IRON.lightened(0.12))

	# 5 Bao tải xếp chồng: bao trước mở miệng thấy hạt vàng óng
	_add_open_sack(st, Vector3(0.12, 0.20, -0.20), Vector3(0.32, 0.22, 0.28), Vector3(0, -0.15, 0), sack.lightened(0.05), BZ_GRAIN)
	_add_sack(st, Vector3(-0.16, 0.20, -0.12), Vector3(0.30, 0.20, 0.26), Vector3(0, 0.25, 0), sack)
	_add_sack(st, Vector3(0.52, 0.20, 0.08), Vector3(0.28, 0.19, 0.25), Vector3(0, 0.35, 0), sack.darkened(0.05))
	_add_sack(st, Vector3(-0.05, 0.50, -0.05), Vector3(0.28, 0.18, 0.24), Vector3(0.1, -0.1, 0.05), sack.lightened(0.04))
	_add_sack(st, Vector3(0.32, 0.48, 0.08), Vector3(0.26, 0.17, 0.22), Vector3(-0.1, 0.2, -0.05), sack)

	# Chum amphora hoa văn kẻ chỉ, 2 vò gốm & 2 chai thủy tinh
	_add_amphora(st, Vector3(-0.58, 0.0, 0.38), 0.68, 0.25, clay, BZ_CLAY_DARK)
	_add_round_pot(st, Vector3(0.06, 0.0, 0.36), 0.44, 0.23, clay.lightened(0.06))
	_add_round_pot(st, Vector3(0.72, 0.0, -0.18), 0.36, 0.18, clay)

	_add_bottle(st, Vector3(-0.18, 0.0, 0.44), 0.26, 0.045, Color(0.30, 0.62, 0.35), cork)
	_add_bottle(st, Vector3(-0.06, 0.0, 0.46), 0.22, 0.040, Color(0.78, 0.18, 0.22), cork)

	var m := st.commit()
	if mat != null:
		m.surface_set_material(0, mat)
	return m


static func _mesh_desert_pottery_group(mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clay := BZ_CLAY
	var clay_dark := BZ_CLAY_DARK

	# Đại vò amphora cao lớn 2 quai kiêu hãnh với vành trang trí & dây thừng cổ
	_add_amphora(st, Vector3(-0.25, 0.0, -0.08), 0.88, 0.30, clay, clay_dark)
	_add_frustum_ring(st, Vector3(-0.25, 0.76, -0.08), Vector3(-0.25, 0.79, -0.08), 0.13, 0.13, 8, BZ_ROPE)

	# Vò tròn có nắp đậy tinh xảo núm tròn đồng
	_add_round_pot(st, Vector3(0.28, 0.0, 0.12), 0.56, 0.28, clay.lightened(0.06))

	# Cối/bát đất nung miệng rộng có chày gỗ
	_add_frustum_ring(st, Vector3(-0.06, 0.0, 0.34), Vector3(-0.06, 0.22, 0.34), 0.14, 0.22, 8, clay)
	_add_disc(st, Vector3(-0.06, 0.0, 0.34), Vector3.DOWN, 0.14, 8, clay_dark)
	_add_disc(st, Vector3(-0.06, 0.18, 0.34), Vector3.UP, 0.19, 8, clay.lightened(0.05))
	_add_frustum_ring(st, Vector3(-0.08, 0.12, 0.34), Vector3(0.04, 0.28, 0.34), 0.024, 0.020, 5, BZ_WOOD_LIGHT)

	# Bình chiết dầu ô-liu thon cao nắp bấc bần
	_add_bottle(st, Vector3(0.36, 0.0, -0.20), 0.36, 0.07, clay.lightened(0.08), Color(0.84, 0.68, 0.45))

	var m := st.commit()
	if mat != null:
		m.surface_set_material(0, mat)
	return m


static func _mesh_desert_market_stall(mat_rigid: Material, mat_sway: Material) -> ArrayMesh:
	var st_rigid := SurfaceTool.new()
	st_rigid.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_market_timber_frame(st_rigid, BZ_WOOD_POLE, BZ_WOOD_DARK, BZ_ROPE)
	_add_market_counter_steps(st_rigid, BZ_WOOD, BZ_WOOD_DARK)

	var mesh := st_rigid.commit()
	if mat_rigid != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat_rigid)

	var st_sway := SurfaceTool.new()
	st_sway.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_canvas_awning(st_sway, -1.25, -0.06, BZ_CANVAS, BZ_CANVAS_UNDER)
	_add_canvas_awning(st_sway, 0.06, 1.25, BZ_CANVAS, BZ_CANVAS_UNDER)

	mesh = st_sway.commit(mesh)
	if mat_sway != null and mesh.get_surface_count() > 1:
		mesh.surface_set_material(1, mat_sway)

	return mesh


static func _mesh_desert_market_stall_stocked(mat_rigid: Material, mat_sway: Material) -> ArrayMesh:
	var st_rigid := SurfaceTool.new()
	st_rigid.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_market_timber_frame(st_rigid, BZ_WOOD_POLE, BZ_WOOD_DARK, BZ_ROPE)
	_add_market_counter_steps(st_rigid, BZ_WOOD, BZ_WOOD_DARK)
	_add_market_goods(st_rigid)

	var mesh := st_rigid.commit()
	if mat_rigid != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat_rigid)

	var st_sway := SurfaceTool.new()
	st_sway.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_canvas_awning(st_sway, -1.25, -0.06, BZ_CANVAS, BZ_CANVAS_UNDER)
	_add_canvas_awning(st_sway, 0.06, 1.25, BZ_CANVAS, BZ_CANVAS_UNDER)

	mesh = st_sway.commit(mesh)
	if mat_sway != null and mesh.get_surface_count() > 1:
		mesh.surface_set_material(1, mat_sway)

	return mesh


static func _mesh_desert_market_stall_single(mat_rigid: Material, mat_sway: Material) -> ArrayMesh:
	var st_rigid := SurfaceTool.new()
	st_rigid.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_market_timber_frame(st_rigid, BZ_WOOD_POLE, BZ_WOOD_DARK, BZ_ROPE)
	_add_market_counter_steps(st_rigid, BZ_WOOD, BZ_WOOD_DARK)

	var mesh := st_rigid.commit()
	if mat_rigid != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat_rigid)

	var st_sway := SurfaceTool.new()
	st_sway.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_canvas_awning(st_sway, 0.06, 1.25, BZ_CANVAS, BZ_CANVAS_UNDER)

	mesh = st_sway.commit(mesh)
	if mat_sway != null and mesh.get_surface_count() > 1:
		mesh.surface_set_material(1, mat_sway)

	return mesh


static func _mesh_desert_market_canopy(mat_rigid: Material, mat_sway: Material) -> ArrayMesh:
	var st_rigid := SurfaceTool.new()
	st_rigid.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_market_timber_frame(st_rigid, BZ_WOOD_POLE, BZ_WOOD_DARK, BZ_ROPE)

	var mesh := st_rigid.commit()
	if mat_rigid != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat_rigid)

	var st_sway := SurfaceTool.new()
	st_sway.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_canvas_awning(st_sway, -1.25, -0.06, BZ_CANVAS, BZ_CANVAS_UNDER)
	_add_canvas_awning(st_sway, 0.06, 1.25, BZ_CANVAS, BZ_CANVAS_UNDER)

	mesh = st_sway.commit(mesh)
	if mat_sway != null and mesh.get_surface_count() > 1:
		mesh.surface_set_material(1, mat_sway)

	return mesh


static func _save_market_canopy_scene(mesh: ArrayMesh) -> void:
	var root := StaticBody3D.new()
	root.name = "DesertMarketCanopy"

	var mi := MeshInstance3D.new()
	mi.name = "Visual"
	mi.mesh = mesh
	root.add_child(mi)
	mi.owner = root

	var posts: Array[Vector3] = [
		Vector3(-1.30, 1.35, -0.80),
		Vector3(1.30, 1.35, -0.80),
		Vector3(-1.30, 1.15, 0.80),
		Vector3(1.30, 1.15, 0.80),
	]
	for idx in posts.size():
		var cs := CollisionShape3D.new()
		cs.name = "PostCol_%d" % idx
		var h: float = 2.70 if idx < 2 else 2.30
		cs.shape = _cyl_shape(0.12, h)
		cs.position = posts[idx]
		root.add_child(cs)
		cs.owner = root

	var packed := PackedScene.new()
	if packed.pack(root) == OK:
		ResourceSaver.save(packed, OBJECTS_DIR + "/desert_market_canopy.tscn")
	root.free()
