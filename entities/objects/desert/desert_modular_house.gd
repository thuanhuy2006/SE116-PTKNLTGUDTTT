@tool
class_name DesertModularHouse
extends StaticBody3D

## Ngôi nhà sa mạc bỏ hoang lắp ghép theo dạng khối 2×2×2 m (tương tự các khối đất GridMap).
## Cho phép chỉnh `length_cells` (chiều dài theo trục X), `depth_cells` (chiều sâu theo trục Z)
## và `height_cells` (số tầng khối 2 m) tùy thích; tự động sinh các khối tường, góc, cửa cao vừa Player,
## cửa sổ chớp gỗ, mái phẳng và góc tường sập đổ.

const CELL := 2.0

enum Style {
	ADOBE_VILLAGE = 0,   ## Nhà gạch bùn sa thạch có cửa đóng ván chữ X, mái hiên vải rách & góc Đông sập
	COLLAPSED_RUIN = 1,  ## Nhà đá sa thạch sập mái nặng, tường vỡ răng cưa
	LONG_BAZAAR = 2,     ## Dãy nhà phố cổ / kho trạm sa mạc dài có nhiều ô cửa sổ & mái hiên
}

@export_range(2, 12, 1) var length_cells: int = 3:
	set(v):
		length_cells = maxi(2, v)
		if is_inside_tree():
			rebuild_blocks()

@export_range(2, 8, 1) var depth_cells: int = 2:
	set(v):
		depth_cells = maxi(2, v)
		if is_inside_tree():
			rebuild_blocks()

@export_range(2, 4, 1) var height_cells: int = 2:
	set(v):
		height_cells = maxi(2, v)
		if is_inside_tree():
			rebuild_blocks()

@export var house_style: Style = Style.ADOBE_VILLAGE:
	set(v):
		house_style = v
		if is_inside_tree():
			rebuild_blocks()

static var _mesh_cache: Dictionary = {}


func _ready() -> void:
	if get_node_or_null("Blocks") == null or get_node("Blocks").get_child_count() == 0:
		rebuild_blocks()
	else:
		_update_collision()


func rebuild_blocks() -> void:
	var blocks_root := get_node_or_null("Blocks") as Node3D
	if blocks_root == null:
		blocks_root = Node3D.new()
		blocks_root.name = "Blocks"
		add_child(blocks_root)
		if owner != null:
			blocks_root.owner = owner

	for c in blocks_root.get_children():
		blocks_root.remove_child(c)
		c.free()

	var x_offset := -float(length_cells - 1) * CELL * 0.5
	var z_offset := -float(depth_cells - 1) * CELL * 0.5
	var door_ix := maxi(0, (length_cells - 1) / 2)

	for iy in height_cells:
		var is_top := (iy == height_cells - 1)
		for iz in depth_cells:
			for ix in length_cells:
				var is_south := (iz == depth_cells - 1)
				var is_north := (iz == 0)
				var is_west := (ix == 0)
				var is_east := (ix == length_cells - 1)
				var is_perimeter := is_south or is_north or is_west or is_east
				if not is_perimeter and not is_top:
					continue

				var pos := Vector3(x_offset + float(ix) * CELL, float(iy) * CELL, z_offset + float(iz) * CELL)
				var is_collapsed_corner := (house_style != Style.LONG_BAZAAR and is_east and is_north and is_top)
				if house_style == Style.COLLAPSED_RUIN and is_east and is_top:
					is_collapsed_corner = true

				var mesh_name := "house_wall_base"
				var rot_y := 0.0

				if not is_perimeter and is_top:
					mesh_name = "house_roof_flat"
				elif is_collapsed_corner:
					mesh_name = "house_wall_broken"
					rot_y = PI * 0.5 if is_east else 0.0
				elif (is_west or is_east) and (is_south or is_north):
					mesh_name = "house_corner_top" if is_top else "house_corner_base"
					if is_west and is_south:
						rot_y = 0.0
					elif is_east and is_south:
						rot_y = PI * 0.5
					elif is_east and is_north:
						rot_y = PI
					else:
						rot_y = -PI * 0.5
				elif is_south and ix == door_ix and iy < 2:
					mesh_name = "house_door_bottom" if iy == 0 else "house_door_top"
					rot_y = 0.0
				else:
					if is_top:
						if is_south and (ix != door_ix) and (ix % 2 == 1 or house_style == Style.LONG_BAZAAR):
							mesh_name = "house_window_top"
						else:
							mesh_name = "house_wall_top"
					else:
						mesh_name = "house_wall_base"

					if is_south:
						rot_y = 0.0
					elif is_east:
						rot_y = PI * 0.5
					elif is_north:
						rot_y = PI
					elif is_west:
						rot_y = -PI * 0.5

				var mi := MeshInstance3D.new()
				mi.name = "B_%d_%d_%d" % [ix, iy, iz]
				mi.mesh = _get_block_mesh(mesh_name)
				mi.position = pos
				mi.rotation.y = rot_y
				blocks_root.add_child(mi)
				if owner != null:
					mi.owner = owner

	_update_collision()


func _update_collision() -> void:
	var cs := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if cs == null:
		cs = CollisionShape3D.new()
		cs.name = "CollisionShape3D"
		add_child(cs)
		if owner != null:
			cs.owner = owner
	var total_w := float(length_cells) * CELL
	var total_h := float(height_cells) * CELL
	var total_d := float(depth_cells) * CELL
	var box := BoxShape3D.new()
	box.size = Vector3(total_w, total_h, total_d)
	cs.shape = box
	cs.position = Vector3(0.0, total_h * 0.5, 0.0)


static func _get_block_mesh(block_name: String) -> ArrayMesh:
	if _mesh_cache.has(block_name):
		return _mesh_cache[block_name]
	var path := "res://assets/models/desert/%s_mesh.tres" % block_name
	var m: ArrayMesh = load(path)
	if m != null:
		_mesh_cache[block_name] = m
	return m
