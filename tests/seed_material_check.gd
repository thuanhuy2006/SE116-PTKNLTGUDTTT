extends Node
## Chạy như scene (không --script để autoload biên dịch bình thường):
## godot --headless --path . res://tests/seed_material_check.tscn
## Hạt mầm đặt sẵn (CollectibleSeed) tự đổi thành gói nguyên liệu (AmberPickup) cùng tên / chỗ; BossArena tái đấu rơi nguyên liệu.

func _ready() -> void:
	var host := Node3D.new()
	add_child(host)
	var sd := CollectibleSeed.make("Seed_Test", Vector3(3, 1, 2))
	host.add_child(sd)
	for i in 4:
		await get_tree().process_frame
	var got := host.get_node_or_null("Seed_Test")
	var ok := got is AmberPickup and int(got.get("amount")) == 8 and (got as Node3D).position.is_equal_approx(Vector3(3, 1, 2)) \
		and get_tree().get_nodes_in_group(&"seed").is_empty()
	print("CHECK seed_becomes_material ", "PASS" if ok else "FAIL", "  ", got)
	var n0 := get_tree().get_nodes_in_group(&"amber_pickup").size()
	AmberPickup.spawn(host, Vector3.ZERO, 20)
	await get_tree().process_frame
	var n1 := get_tree().get_nodes_in_group(&"amber_pickup").size()
	print("CHECK amber_spawn ", "PASS" if n1 > n0 else "FAIL", "  ", n0, " → ", n1)
	print("DONE")
	get_tree().quit()
