extends SceneTree

## Tạo assets/meshlib/forest_ground_library.meshlib = bản sao forest_library.meshlib, trong đó MỌI ô
## (nền, vách, bậc thang) dùng vật liệu địa hình vẽ tay assets/materials/forest_terrain_material.tres
## (shader forest_terrain: cỏ / đất / lá khô / rêu theo bản đồ trộn, vách phủ texture đá).
## Ô wall_top* được ghi thêm vertex color để shader vẽ viền cỏ ở mép trên vách.
## Chỉ forest_main dùng thư viện này; jungle / forest_region vẫn dùng forest_library gốc.
## Chạy lại sau khi sửa forest_library: godot --headless --path . --script res://tools/build_forest_ground_library.gd
## Chỉnh thông số trong forest_terrain_material.tres thì không cần chạy lại (các ô dùng chung vật liệu này).

const SRC := "res://assets/meshlib/forest_library.meshlib"
const DST := "res://assets/meshlib/forest_ground_library.meshlib"
const MAT := "res://assets/materials/forest_terrain_material.tres"


func _init() -> void:
	var src: MeshLibrary = load(SRC)
	var lib: MeshLibrary = src.duplicate(true)
	var mat: Material = load(MAT)
	var n := 0
	for id in lib.get_item_list():
		var mesh: Mesh = lib.get_item_mesh(id)
		if mesh == null:
			continue
		mesh = mesh.duplicate(true)
		if lib.get_item_name(id).begins_with("wall_top"):
			mesh = _mark_wall_top(mesh)
		for s in mesh.get_surface_count():
			mesh.surface_set_material(s, mat)
		lib.set_item_mesh(id, mesh)
		n += 1
	var err := ResourceSaver.save(lib, DST)
	print("forest_ground_library: %d ô, lưu %s (err=%d)" % [n, DST, err])
	quit()


## Ô vách trên cùng: ghi vertex color (1, độ cao trong ô 0..1, 0) để shader vẽ viền cỏ ở mép trên
func _mark_wall_top(mesh: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	var aabb := mesh.get_aabb()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var cols := PackedColorArray()
		cols.resize(verts.size())
		for i in verts.size():
			cols[i] = Color(1.0, (verts[i].y - aabb.position.y) / maxf(aabb.size.y, 0.001), 0.0)
		arrays[Mesh.ARRAY_COLOR] = cols
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.resource_name = mesh.resource_name
	return out
