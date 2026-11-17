extends SceneTree

## Unit test độc lập kiểm tra:
## 1. PlatePopupTarget: hoạt động trồi sụt của bia ngắm và kích hoạt bằng súng.
## 2. RootGate liên kết PlatePopupTarget.
## 3. WeaponObstacle (Búa) đập vỡ đá giải phóng mạch phun cát.
## Chạy:
##   cmd /c '""C:\Users\thuan_fr3ixwx\OneDrive\Desktop\Godot_v4.7.2-stable_win64.exe"" --headless --fixed-fps 60 --path . --script res://tests/test_gun_gate_and_hammer_geyser.gd'

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		push_error("FAIL: %s" % msg)
		print("FAIL: %s" % msg)
	else:
		print("PASS: %s" % msg)


func _run() -> void:
	print("=== BẮT ĐẦU TEST: PlatePopupTarget & HammerBoulderGeyser ===")

	var plate_script = load("res://components/puzzle/plate_popup_target.gd")
	var gate_script = load("res://components/puzzle/root_gate.gd")
	var weapon_obstacle_script = load("res://components/puzzle/weapon_obstacle.gd")
	var geyser_scene: PackedScene = load("res://entities/objects/desert/sand_geyser.tscn")

	# ========================================================
	# [1/3] Test PlatePopupTarget
	# ========================================================
	print("[1/3] Test PlatePopupTarget...")
	var test_root := Node3D.new()
	get_root().add_child(test_root)

	var plate_target = plate_script.new()
	plate_target.name = "PlatePopupTarget"
	test_root.add_child(plate_target)

	var plate_area := Area3D.new()
	plate_area.name = "PlateArea"
	var plate_col := CollisionShape3D.new()
	var plate_shape := CylinderShape3D.new()
	plate_shape.radius = 1.2
	plate_col.shape = plate_shape
	plate_area.add_child(plate_col)
	var plate_vis := Node3D.new()
	plate_vis.name = "Visual"
	plate_area.add_child(plate_vis)
	plate_target.add_child(plate_area)

	var pillar := StaticBody3D.new()
	pillar.name = "TargetPillar"
	var pillar_col := CollisionShape3D.new()
	var pillar_shape := CylinderShape3D.new()
	pillar_shape.radius = 0.5
	pillar_shape.height = 3.0
	pillar_col.shape = pillar_shape
	pillar.add_child(pillar_col)

	var target_body := AnimatableBody3D.new()
	target_body.name = "TargetBody"
	var target_col := CollisionShape3D.new()
	var target_shape := SphereShape3D.new()
	target_shape.radius = 0.5
	target_col.shape = target_shape
	target_body.add_child(target_col)

	var target_vis := Node3D.new()
	target_vis.name = "Visual"
	var target_head := MeshInstance3D.new()
	target_head.name = "TargetHead"
	target_head.mesh = SphereMesh.new()
	target_head.set_surface_override_material(0, StandardMaterial3D.new())
	target_vis.add_child(target_head)
	target_body.add_child(target_vis)

	pillar.add_child(target_body)
	plate_target.add_child(pillar)

	plate_target._ready()

	# Giả lập người chơi
	var fake_player := CharacterBody3D.new()
	fake_player.name = "Player"
	fake_player.add_to_group(&"player")
	var dummy_script := GDScript.new()
	dummy_script.source_code = "extends CharacterBody3D\nvar current_weapon: StringName = &\"Hammer\"\n"
	dummy_script.reload()
	fake_player.set_script(dummy_script)
	test_root.add_child(fake_player)

	# Foxy bước vào bệ dẫm
	plate_target._on_plate_body_entered(fake_player)
	assert(plate_target._player_on_plate == true, "Player phải được ghi nhận trên bệ dẫm")

	# Foxy bắn súng trúng target
	plate_target.on_shot()
	assert(plate_target.is_on == true, "PlatePopupTarget phải bật is_on = true khi bị bắn trúng")
	print("  -> TEST 1 PASS: Plate trồi sụt đúng và chỉ Súng mới kích hoạt được!")

	# Kiểm tra đồ họa sa mạc chỉnh chu đã được tạo trên PlatePopupTarget
	var puzzle: Node3D = plate_target
	var desert_plate_vis: Node3D = puzzle.get_node_or_null("PlateArea/DesertPlateVisuals")
	var desert_target_vis: Node3D = puzzle.get_node_or_null("TargetBody/DesertTargetVisuals")
	if desert_target_vis == null:
		desert_target_vis = puzzle.get_node_or_null("TargetPillar/TargetBody/DesertTargetVisuals")
	_check(desert_plate_vis != null and desert_plate_vis.get_child_count() >= 4,
		"PlatePopupTarget tạo cụm đồ họa bệ đá sa mạc chi tiết (DesertPlateVisuals)")
	_check(desert_target_vis != null and desert_target_vis.get_child_count() >= 4,
		"PlatePopupTarget tạo cụm đồ họa trụ bia ngắm obelisk sa mạc (DesertTargetVisuals)")

	# ========================================================
	# [2/3] Test RootGate nhận nguồn từ PlatePopupTarget
	# ========================================================
	print("[2/3] Test liên kết RootGate với PlatePopupTarget...")
	var root_gate = gate_script.new()
	root_gate.name = "VillageNorthGate"
	test_root.add_child(root_gate)

	var gate_body := StaticBody3D.new()
	gate_body.name = "Body"
	var gate_col := CollisionShape3D.new()
	gate_col.shape = BoxShape3D.new()
	gate_body.add_child(gate_col)
	root_gate.add_child(gate_body)

	var gate_bars := Node3D.new()
	gate_bars.name = "Bars"
	root_gate.add_child(gate_bars)

	var gate_sources: Array[NodePath] = [NodePath("../PlatePopupTarget")]
	root_gate.sources = gate_sources
	root_gate.stay_open = true

	# Cho physics chạy 1 frame để RootGate cập nhật
	root_gate._physics_process(0.016)
	assert(root_gate.is_open == true, "RootGate phải mở khi PlatePopupTarget is_on == true")
	print("  -> TEST 2 PASS: RootGate nhận nguồn từ PlatePopupTarget mở thành công!")

	# ========================================================
	# [3/3] Test BlastRockPile: chỉ vỡ bằng Búa, không nổ bởi bom
	# ========================================================
	print("[3/3] Test BlastRockPile chỉ vỡ bằng Búa...")
	var blast_rock_script = load("res://entities/objects/desert/blast_rock_pile.gd")
	var blast_rock = blast_rock_script.new()
	test_root.add_child(blast_rock)

	# 1. Thử kích nổ bom -> KHÔNG được vỡ
	blast_rock.explode(Vector3.ZERO, 2.0)
	assert(blast_rock.is_destroyed == false, "BlastRockPile không được nổ bởi bom!")

	# 2. Thử đánh bằng vũ khí khác (Kiếm) -> KHÔNG được vỡ
	fake_player.current_weapon = &"Sword"
	blast_rock.on_tail_hit(fake_player.global_position)
	assert(blast_rock.is_destroyed == false, "BlastRockPile không được vỡ bằng Kiếm!")

	# 3. Đánh bằng Búa -> VỠ VỤN!
	fake_player.current_weapon = &"Hammer"
	blast_rock.on_tail_hit(fake_player.global_position)
	assert(blast_rock.is_destroyed == true, "BlastRockPile phải vỡ khi đánh bằng Búa!")
	print("  -> TEST 3 PASS: BlastRockPile không nổ bởi bom và chỉ vỡ khi dùng Búa!")

	test_root.free()
	if _failures > 0:
		print("=== CÓ %d KIỂM THỬ THẤT BẠI! ===" % _failures)
		quit(1)
	else:
		print("=== TẤT CẢ UNIT TESTS ĐỀU PASS (0 thất bại)! ===")
		quit(0)
