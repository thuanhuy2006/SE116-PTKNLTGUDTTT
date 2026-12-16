extends SceneTree

## Nước bản nhẹ (điện thoại – FlowWater ghi độ sâu vào màu đỉnh): độ sâu shader nội suy ra phải khớp độ sâu thật
## (mặt nước − địa hình) tại mọi điểm, không thì nước sâu sát vách bị coi là nông → cả dải trắng đục ven bờ.
## Đo tỉ lệ diện tích "bọt sai": chỗ sâu thật hơn `DEEP` m mà lưới báo nông hơn `SHALLOW` m.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/water_lite_depth_autotest.gd

const LEVELS := ["res://levels/forest/forest.tscn", "res://levels/desert/desert.tscn", "res://levels/mountain/mountain_region.tscn"]
const DEEP := 1.2
const SHALLOW := 0.7
const MAX_WRONG := 0.04

var _fails := 0


func check(n: String, ok: bool, extra := "") -> void:
	print("CHECK %s %s %s" % [n, "PASS" if ok else "FAIL", extra])
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	(load("res://autoload/settings_manager.gd") as Script).set("_mobile", 1)
	var lite: Shader = load("res://assets/shaders/flow_water_lite.gdshader")
	var opaque: Shader = load("res://assets/shaders/flow_water_opaque_lite.gdshader")
	for path: String in LEVELS:
		var lv: Node = (load(path) as PackedScene).instantiate()
		root.add_child(lv)
		for i in 3:
			await process_frame
		for w in lv.find_children("*", "FlowWater", true, false):
			var mi := w.get_node_or_null("Water") as MeshInstance3D
			var m := mi.material_override as ShaderMaterial if mi != null else null
			if m == null or (m.shader != lite and m.shader != opaque):
				continue   # dung nham… – không dùng shader nước
			var r := _wrong_ratio(mi)
			check("%s/%s" % [path.get_file().get_basename(), w.name], r.x <= MAX_WRONG, "sai %.1f%% · %d đỉnh" % [r.x * 100.0, int(r.y)])
		lv.queue_free()
		for i in 3:
			await process_frame
	print("WATER LITE DEPTH: %s (%d fail)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	quit(1 if _fails > 0 else 0)


## (tỉ lệ điểm sâu bị báo nông, số đỉnh) – lấy mẫu đều trong từng tam giác, cân theo diện tích
func _wrong_ratio(mi: MeshInstance3D) -> Vector2:
	var arr := mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var xf := mi.global_transform
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var deep := 0.0
	var wrong := 0.0
	for t in range(0, ix.size(), 3):
		var a := v[ix[t]]
		var b := v[ix[t + 1]]
		var d := v[ix[t + 2]]
		var area := (b - a).cross(d - a).length() * 0.5
		var n := clampi(int(ceil(area * 2.0)), 1, 120)
		for i in n:
			var p := rng.randf()
			var q := rng.randf()
			if p + q > 1.0:
				p = 1.0 - p
				q = 1.0 - q
			var w: Vector3 = xf * (a + (b - a) * p + (d - a) * q)
			var g := ForestTerrain.height_any(w.x, w.z)
			if is_nan(g) or w.y - g < DEEP:
				continue
			deep += area / n
			var baked := (c[ix[t]].r * (1.0 - p - q) + c[ix[t + 1]].r * p + c[ix[t + 2]].r * q) * 8.0 - 2.0
			if baked < SHALLOW:
				wrong += area / n
	return Vector2(wrong / maxf(deep, 0.001), v.size())
