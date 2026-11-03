@tool
extends EditorScript

## Tạo tán lá rút gọn cho rừng từ model cây của nhóm (assets/models/jungle/tree/Tree.glb, mesh "Icosphere"):
## giữ lại 1/KEEP_EVERY số lá (mỗi lá là một quad 4 đỉnh), phóng to mỗi lá giữ lại quanh tâm của nó để tán vẫn dày.
## Rừng dùng bản rút gọn để nhẹ máy (model gốc ~7.800 tam giác lá mỗi cây × hơn 2.800 cây).
## Chạy lại script này (File → Run) mỗi khi sửa Tree.glb.

const SOURCE := "res://assets/models/jungle/tree/tree.tscn"
const OUTPUT := "res://assets/models/jungle/tree/tree_canopy_lite.tres"
const KEEP_EVERY := 3
const LEAF_GROW := 1.5


func _run() -> void:
	build(KEEP_EVERY, LEAF_GROW, OUTPUT)


static func build(keep_every: int, grow: float, output: String) -> Error:
	var t: Node3D = load(SOURCE).instantiate()
	var ico := t.get_node("Icosphere") as MeshInstance3D
	var src: Array = ico.mesh.surface_get_arrays(0)
	t.free()
	var v: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV]
	var nv := PackedVector3Array()
	var nn := PackedVector3Array()
	var nuv := PackedVector2Array()
	var idx := PackedInt32Array()
	var quads := v.size() / 4
	for q in quads:
		if (q * 7919) % keep_every != 0:
			continue
		var c := (v[q * 4] + v[q * 4 + 1] + v[q * 4 + 2] + v[q * 4 + 3]) / 4.0
		var base := nv.size()
		for k in 4:
			var i := q * 4 + k
			nv.append(c + (v[i] - c) * grow)
			nn.append(n[i] if n.size() > i else Vector3.UP)
			nuv.append(uv[i])
		# Hai tam giác theo đúng thứ tự của model gốc (0,1,2) và (0,3,1)
		idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 3, base + 1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = nv
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TEX_UV] = nuv
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var err := ResourceSaver.save(mesh, output)
	print("Tán lá rút gọn: %d / %d lá → %s (%s)" % [nv.size() / 4, quads, output, error_string(err)])
	return err
