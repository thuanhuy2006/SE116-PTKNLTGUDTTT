extends SceneTree

## Ánh lửa bản điện thoại (StylizedFire + fire_glow_lite.gdshader): tấm sáng nằm sát mặt đất dưới chậu, không đọc bộ đệm,
## không bị vật đứng cạnh chậu (thùng gỗ…) đánh lừa; lửa phụt không có ánh lửa trên điện thoại; máy tính giữ bản đầy đủ.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/fire_glow_lite_autotest.gd

const BRAZIER_SCENE := "res://entities/objects/desert/wind_flame_brazier.tscn"

var passes := 0
var failures: Array[String] = []


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
		print("  PASS  ", label)
	else:
		failures.append(label)
		print("  FAIL  ", label)


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	_run.call_deferred()


func _box(parent: Node, size: Vector3, pos: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	parent.add_child(b)
	b.global_position = pos
	return b


func _glow_of(fire: Node) -> MeshInstance3D:
	return fire.get_node_or_null("Glow") as MeshInstance3D


func _run() -> void:
	var fire_script: Script = load("res://components/fx/stylized_fire.gd")
	var world := Node3D.new()
	root.add_child(world)
	_box(world, Vector3(40, 1, 40), Vector3(0, -0.5, 0))          # mặt đất y = 0
	_box(world, Vector3(1.2, 2.4, 1.2), Vector3(1.5, 1.2, 0))      # thùng cao 2,4 m sát chậu (đúng chỗ một tia dò)

	# Điện thoại
	fire_script.set("glow_lite_force", 1)
	var brazier := (load(BRAZIER_SCENE) as PackedScene).instantiate() as Node3D
	world.add_child(brazier)
	brazier.global_position = Vector3(0, 0, 0)
	await frames(4)
	var fire := brazier.find_child("FlameCore", true, false)
	var glow := _glow_of(fire)
	check(glow != null, "có tấm ánh lửa")
	if glow != null:
		var sm := glow.material_override as ShaderMaterial
		check(sm != null and sm.shader.resource_path.ends_with("fire_glow_lite.gdshader"), "điện thoại dùng fire_glow_lite (không đọc bộ đệm)")
		check(glow.visible, "dò được mặt đất → hiện")
		check(absf(glow.global_position.y - 0.06) < 0.05, "nằm sát mặt đất (y %.2f), không nằm trên thùng gỗ cạnh chậu" % glow.global_position.y)
		check(absf(glow.global_position.x) < 0.05 and absf(glow.global_position.z) < 0.05, "tâm ngay dưới ngọn lửa")
	# Lửa phụt trên điện thoại: không có khối ánh lửa
	var jet: Node3D = load("res://components/fx/flame_jet.gd").call("spawn", world, Vector3(0, 1, 0), Vector3.RIGHT,
			PackedFloat32Array([5.0, 5.0, 5.0]), 0.4, 5.0, Vector3.ZERO)
	await frames(2)
	var jet_glow := false
	for c in jet.find_children("*", "MeshInstance3D", true, false):
		var m := (c as MeshInstance3D).material_override as ShaderMaterial
		if m != null and m.shader != null and m.shader.resource_path.get_file().begins_with("fire_glow"):
			jet_glow = true
	check(not jet_glow, "lửa phụt trên điện thoại không có ánh lửa đọc bộ đệm")
	brazier.queue_free()

	# Máy tính: bản đầy đủ như cũ
	fire_script.set("glow_lite_force", 0)
	var b2 := (load(BRAZIER_SCENE) as PackedScene).instantiate() as Node3D
	world.add_child(b2)
	await frames(3)
	var g2 := _glow_of(b2.find_child("FlameCore", true, false))
	check(g2 != null and (g2.material_override as ShaderMaterial).shader.resource_path.ends_with("/fire_glow.gdshader"), "máy tính giữ fire_glow bản đầy đủ")
	fire_script.set("glow_lite_force", -1)

	print("=== %d PASS / %d FAIL ===" % [passes, failures.size()])
	for f in failures:
		print("FAIL: ", f)
	quit(1 if failures.size() > 0 else 0)
