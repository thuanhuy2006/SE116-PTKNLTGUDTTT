@tool
class_name DesertModularHouse
extends StaticBody3D

## Ngôi nhà sa mạc đất nung lắp ghép low-poly kết nối các mô hình .glb kit sa mạc v3.
## Cho phép tùy biến length_cells, depth_cells, height_cells và house_style.

const CELL := 2.0
const ANTI_CLIMB_HEIGHT := 16.0

enum Style {
	ADOBE_VILLAGE = 0,   ## Nhà gạch bùn sa thạch làng sa mạc
	COLLAPSED_RUIN = 1,  ## Nhà phế tích sa thạch đổ nát
	LONG_BAZAAR = 2,     ## Dãy nhà phố chợ / quầy hàng sa mạc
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

## Chặn nhảy lên nóc nhà bằng cách kéo dài collider lên cao theo trục Y
@export var block_roof_climb: bool = true:
	set(v):
		block_roof_climb = v
		if is_inside_tree():
			_update_collision()


func _ready() -> void:
	rebuild_blocks()


func rebuild_blocks() -> void:
	var old_blocks := get_node_or_null("Blocks")
	if old_blocks != null:
		remove_child(old_blocks)
		old_blocks.queue_free()

	# Xóa MỌI hình cũ ("Visual", "Visual2", "Visual3"… – bản lưu trong scene cũ bị trùng tên nên Godot đổi tên thêm số)
	for c in get_children():
		if String(c.name).begins_with("Visual"):
			remove_child(c)
			c.queue_free()

	var glb_path := ""
	var base_w := 6.2
	var base_h := 3.4
	var base_d := 5.0

	if house_style == Style.LONG_BAZAAR:
		glb_path = "res://assets/models/desert/v3_kit/adobe_bazaar_shop.glb"
		base_w = 7.2
		base_h = 3.6
		base_d = 4.6
	elif height_cells >= 2 or length_cells >= 4:
		glb_path = "res://assets/models/desert/v3_kit/adobe_house_2f.glb"
		base_w = 7.0
		base_h = 6.2
		base_d = 5.8
	else:
		glb_path = "res://assets/models/desert/v3_kit/adobe_house_1f.glb"
		base_w = 6.2
		base_h = 3.4
		base_d = 5.0

	if ResourceLoader.exists(glb_path):
		var scn: PackedScene = load(glb_path)
		if scn != null:
			var visual_node: Node = scn.instantiate()
			visual_node.name = "Visual"
			var target_w := float(length_cells) * CELL
			var target_h := float(height_cells) * CELL
			var target_d := float(depth_cells) * CELL
			var sx := clampf(target_w / base_w, 0.75, 1.45)
			var sy := clampf(target_h / base_h, 0.75, 1.45)
			var sz := clampf(target_d / base_d, 0.75, 1.45)
			if visual_node is Node3D:
				visual_node.scale = Vector3(sx, sy, sz)
			_apply_warm_sandstone_materials(visual_node)
			# KHÔNG gán owner: hình dựng lại mỗi lần _ready, không lưu vào scene (gán owner thì mỗi lần mở / lưu
			# desert.tscn trong editor lại sinh thêm Visual2, Visual3… → scene phình ra, merge xung đột)
			add_child(visual_node)

	_update_collision()


func _apply_warm_sandstone_materials(node: Node) -> void:
	var tex: Texture2D = null
	if ResourceLoader.exists("res://assets/textures/desert/sandstone_paving_v3.png"):
		tex = load("res://assets/textures/desert/sandstone_paving_v3.png")
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and cur.mesh != null:
			var m_inst := cur as MeshInstance3D
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = tex
			mat.albedo_color = Color(0.74, 0.58, 0.40) if house_style != Style.COLLAPSED_RUIN else Color(0.68, 0.52, 0.36)
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.32, 0.32, 0.32)
			mat.roughness = 0.88
			m_inst.material_override = mat
		for c in cur.get_children():
			stack.append(c)


func _update_collision() -> void:
	for c in get_children():
		if c is CollisionShape3D:
			remove_child(c)
			c.queue_free()

	var total_w := float(length_cells) * CELL
	var total_h := float(height_cells) * CELL
	var total_d := float(depth_cells) * CELL

	if height_cells >= 3 and house_style != Style.LONG_BAZAAR:
		var base_h := float(height_cells - 1) * CELL
		var col_base_h := maxf(base_h, ANTI_CLIMB_HEIGHT) if block_roof_climb else base_h
		var cs_base := CollisionShape3D.new()
		cs_base.name = "Col_Base"
		var box_base := BoxShape3D.new()
		box_base.size = Vector3(total_w, col_base_h, total_d)
		cs_base.shape = box_base
		cs_base.position = Vector3(0.0, col_base_h * 0.5, 0.0)
		add_child(cs_base)
		if owner != null:
			cs_base.owner = owner

		var cs_upper := CollisionShape3D.new()
		cs_upper.name = "Col_Upper"
		var box_upper := BoxShape3D.new()
		box_upper.size = Vector3(total_w * 0.75, CELL, total_d * 0.75)
		cs_upper.shape = box_upper
		cs_upper.position = Vector3(0.0, base_h + CELL * 0.5, -total_d * 0.1)
		add_child(cs_upper)
		if owner != null:
			cs_upper.owner = owner
	else:
		var col_h := maxf(total_h, ANTI_CLIMB_HEIGHT) if block_roof_climb else total_h
		var cs := CollisionShape3D.new()
		cs.name = "Col_Solid"
		var box := BoxShape3D.new()
		box.size = Vector3(total_w, col_h, total_d)
		cs.shape = box
		cs.position = Vector3(0.0, col_h * 0.5, 0.0)
		add_child(cs)
		if owner != null:
			cs.owner = owner
