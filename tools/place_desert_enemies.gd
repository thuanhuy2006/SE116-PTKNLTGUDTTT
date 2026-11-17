extends SceneTree

## Đặt quái Sa mạc (GDD 5.1.4) vào map 2 `levels/desert/desert_region.tscn`.
## Quái nằm trong scene riêng `levels/desert/desert_enemies.tscn` (GHI ĐÈ mỗi lần chạy), được instance một lần
## vào desert_region dưới tên `DesertEnemies` → chạy lại tool không đụng tới scene map (ít xung đột git).
## Vị trí lấy theo các Marker3D trong `CombatArenas` của map; độ cao dò bằng raycast xuống địa hình thật,
## bỏ chỗ bị vật cản (nhà, đá…) chiếm.
##
## Chạy (đóng Godot editor trước):
##   godot --headless --path . --script res://tools/place_desert_enemies.gd
## Muốn sửa bố cục: sửa bảng PLAN bên dưới rồi chạy lại. Đã chỉnh tay desert_enemies.tscn thì đừng chạy lại.

const MAP := "res://levels/desert/desert_region.tscn"
const OUTPUT := "res://levels/desert/desert_enemies.tscn"
const NODE_NAME := "DesertEnemies"
const DIR := "res://entities/enemies/desert/"
const S_NIGHT := "res://components/night_spawner.gd"
const S_BOAR := "res://entities/enemies/forest/boar.gd"

const SCARAB := DIR + "desert_scarab.gd"
const VULTURE := DIR + "desert_vulture.gd"
const SCORPION := DIR + "desert_scorpion.gd"
const LIZARD := DIR + "desert_sand_lizard.gd"
const GOLEM := DIR + "desert_sandstone_golem.gd"
const WRAITH := DIR + "desert_sandstorm_wraith.gd"
const VIPER := DIR + "desert_sand_viper.gd"
const ADDER := DIR + "desert_ash_adder.gd"
const COBRA := DIR + "desert_dune_cobra.gd"

## Bố cục theo nhịp GDD 6.4 (giới thiệu → luyện tập → thử thách → kết hợp), đi từ xuất phát (Ao Làng, tây nam)
## qua làng → cồn cát → tháp canh → ốc đảo (hub) → sông bắc → sườn núi → hồ núi → núi đền → cao nguyên → kim tự tháp.
## Mỗi dòng: [arena marker, ghi chú, [[script, số con, lệch x, lệch z, bán kính đàn], ...], ban_đêm]
## Lệch x / z tính từ marker (m); bán kính đàn = các con xếp vòng quanh tâm đàn.
const PLAN := [
	["Arena01_AoLangShore", "Giới thiệu Bọ hung (đàn nhỏ) – mép đông bãi, cách điểm xuất phát ~12 m", [[SCARAB, 3, 9.0, -4.0, 1.8]], false],
	["Arena02_VillagePlaza", "Luyện tập bầy Bọ hung", [[SCARAB, 6, 0.0, -2.0, 3.0]], false],
	["Arena03_SandDunesMid", "Giới thiệu Kền kền", [[VULTURE, 2, 0.0, -2.0, 3.0]], false],
	["Arena04_WatchtowerCourtyard", "Giới thiệu Thằn lằn phun cát + bầy nhỏ", [[LIZARD, 2, 0.0, -3.0, 6.0], [SCARAB, 3, 0.0, 2.5, 1.8]], false],
	["Arena05_SouthMountainPass", "Giới thiệu Bọ cạp (ẩn dưới cát)", [[SCORPION, 1, 0.0, -2.0, 0.0]], false],
	["Arena06_SouthRiverBank", "Giới thiệu Rắn cát (mổ lao theo vệt đỏ)", [[VIPER, 2, 0.0, -2.0, 4.0]], false],
	["Arena07_OasisWestCamp", "Rìa ốc đảo: Lợn rừng tái xuất (nhắc kỹ năng né map 1)", [[S_BOAR, 1, -6.0, -5.0, 0.0]], false],
	["Arena09_NorthRiverTerrace", "Giới thiệu Rắn tro (phun nọc vòng cung, vũng độc)", [[ADDER, 2, 0.0, -3.0, 4.5]], false],
	["Arena10_NorthRidgePlaza", "Giới thiệu Golem sa thạch (đứng riêng)", [[GOLEM, 1, 0.0, -3.0, 0.0]], false],
	["Arena11_MountainLakeNorth", "Thử thách: Bọ cạp + Thằn lằn + bầy", [[SCORPION, 1, -4.0, 0.0, 0.0], [LIZARD, 1, 5.0, -5.0, 0.0], [VIPER, 1, 4.0, 3.0, 0.0], [SCARAB, 4, -2.0, 4.0, 2.0]], false],
	["Arena12_TempleFallsTerrace", "Kền kền + Golem", [[VULTURE, 2, 0.0, 0.0, 3.5], [GOLEM, 1, 0.0, -5.0, 0.0]], false],
	["Arena13_MountainTemplePlaza", "Núi đền (ban ngày): Thằn lằn trên gờ + bầy", [[LIZARD, 2, 0.0, -9.0, 8.0], [SCARAB, 5, 0.0, 2.0, 2.5]], false],
	["Arena13_MountainTemplePlaza", "Núi đền (BAN ĐÊM): Linh thể bão cát – tinh anh", [[WRAITH, 1, 0.0, -2.0, 0.0]], true],
	["Arena14_LookoutSummit", "Đỉnh vọng cảnh (nhánh phụ, khó): Hổ mang cồn cát – tinh anh ban ngày, canh hạt giống", [[COBRA, 1, 0.0, -3.0, 0.0]], false],
	["Arena15_RuinsPlateau", "Cao trào trước kim tự tháp: kết hợp mọi loại", [[GOLEM, 1, 0.0, -6.0, 0.0], [LIZARD, 2, 0.0, -11.0, 12.0], [VULTURE, 2, 0.0, 0.0, 6.0], [ADDER, 1, -12.0, -4.0, 0.0], [VIPER, 1, 10.0, 2.0, 0.0], [SCARAB, 6, 0.0, 5.0, 3.0]], false],
]

var _probe: Node3D
var _root: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var map := load(MAP) as PackedScene
	if map == null:
		push_error("Không nạp được " + MAP)
		quit(1)
		return
	# Bản map chạy thật trong cây để raycast địa hình
	_probe = map.instantiate()
	var old := _probe.get_node_or_null(NODE_NAME)
	if old:
		old.free()
	root.add_child(_probe)
	for i in 4:
		await physics_frame

	_root = Node3D.new()
	_root.name = NODE_NAME
	var count := 0
	var night_count := 0
	for row in PLAN:
		var marker := _probe.get_node_or_null("CombatArenas/" + row[0]) as Node3D
		if marker == null:
			push_warning("Không có marker " + row[0])
			continue
		var night: bool = row[3]
		var group_name: String = row[0].trim_prefix("Arena") + ("_Night" if night else "")
		var grp := Node3D.new()
		if night:
			grp.set_script(load(S_NIGHT))
		grp.name = group_name
		grp.position = marker.global_position
		grp.set_meta("note", row[1])
		_root.add_child(grp)
		grp.owner = _root
		for spec in row[2]:
			var n: int = spec[1]
			var center: Vector3 = marker.global_position + Vector3(spec[2], 0, spec[3])
			var radius: float = spec[4]
			for i in n:
				var a := TAU * i / n + 0.4
				var want := center + (Vector3(cos(a), 0, sin(a)) * radius if n > 1 else Vector3.ZERO)
				var p := _find_spot(want, marker.global_position.y)
				if p == Vector3.INF:
					push_warning("%s: không tìm được chỗ đứng gần %s" % [row[0], want])
					continue
				var scr := load(spec[0]) as Script
				if scr == null or not scr.can_instantiate():
					# Script lỗi: dừng hẳn (không để Godot headless treo)
					push_error("Không tạo được quái từ " + spec[0])
					_probe.queue_free()
					_root.free()
					quit(1)
					return
				var e: Node3D = scr.new()
				e.name = "%s%d" % [String(spec[0]).get_file().get_basename().trim_prefix("desert_").to_pascal_case(), grp.get_child_count() + 1]
				e.position = p - grp.position
				# Quay mặt về phía nam (phía camera / phía Foxy thường tới)
				e.rotation.y = 0.0
				if night:
					e.set("start_active", false)
				grp.add_child(e)
				e.owner = _root
				count += 1
				if night:
					night_count += 1

	var ps := PackedScene.new()
	var err := ps.pack(_root)
	if err == OK:
		err = ResourceSaver.save(ps, OUTPUT)
	print("Đặt %d quái (%d ban đêm) → %s (err=%d)" % [count, night_count, OUTPUT, err])
	_probe.queue_free()
	_root.free()
	if err != OK:
		quit(1)
		return
	err = _link_into_map()
	quit(0 if err == OK else 1)


## Tìm điểm đứng được gần `want`: mặt đất trong ±4 m độ cao của đấu trường, không bị vật cản chiếm.
## Thử vòng xoắn ra xa dần tới 5 m.
func _find_spot(want: Vector3, floor_y: float) -> Vector3:
	var space := _probe.get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 0.6
	for ring in 6:
		var tries := 1 if ring == 0 else 8
		for k in tries:
			var a := TAU * k / tries + ring * 0.5
			var p := want + Vector3(cos(a), 0, sin(a)) * ring * 1.0
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, floor_y + 4.0, p.z), Vector3(p.x, floor_y - 4.0, p.z), 1)
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				continue
			var ground: Vector3 = hit.position
			if (hit.normal as Vector3).y < 0.8:
				continue
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = shape
			sq.collision_mask = 1
			sq.transform = Transform3D(Basis(), ground + Vector3.UP * 0.9)
			if not space.intersect_shape(sq, 1).is_empty():
				continue
			return ground + Vector3.UP * 0.05
	return Vector3.INF


## Thêm instance desert_enemies.tscn vào map (một lần). Đã có thì thôi.
## Chèn 2 dòng vào file .tscn thay vì pack + save lại cả map: lưu bằng --script headless làm rơi các `uid://`.
func _link_into_map() -> int:
	var text := FileAccess.get_file_as_string(MAP)
	if text.contains('[node name="%s"' % NODE_NAME):
		print("%s đã có %s – không sửa map." % [MAP, NODE_NAME])
		return OK
	var ext := '[ext_resource type="PackedScene" path="%s" id="desert_enemies"]\n' % OUTPUT
	# Chèn ngay sau dòng ext_resource cuối (trước dòng trống + sub_resource / node đầu tiên)
	var first_sub := text.find("\n\n[sub_resource")
	if first_sub < 0:
		first_sub = text.find("\n\n[node")
	text = text.insert(first_sub, "\n" + ext.strip_edges())
	text = text.strip_edges(false, true) + '\n\n[node name="%s" parent="." instance=ExtResource("desert_enemies")]\n' % NODE_NAME
	var f := FileAccess.open(MAP, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.close()
	print("Gắn %s vào %s" % [NODE_NAME, MAP])
	return OK
