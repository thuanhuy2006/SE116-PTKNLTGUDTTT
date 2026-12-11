class_name ForestV2Gameplay
extends RefCounted

## Quái + câu đố cho map rừng mới (forest_v2) – dùng lại các câu đố / helper của map rừng cũ (ForestMainBuilder).
## ForestV2Builder gọi `build()` sau khi dựng địa hình, cây, nước, cầu.
## Mạch chơi: ① Bìa rừng → ② Bãi hoa ong → Ngã ba (hub) → ③ Thung lũng (3 củ rễ) → lối rễ về Ngã ba
## → cổng rễ bắc mở → ④ Rừng trăng → cầu treo → ⑤ Đấu trường → bãi Cổ thụ Mẹ (hốc cây = đường hầm sang màn boss).
## Tọa độ: mét thế giới (giống forest_v2_layout.gd). Mỗi vị trí được kiểm tra nằm trên ô đi được – lệch thì in cảnh báo.


var b: ForestV2Builder
var gp: Node3D
var warnings := 0
var _hive: Node3D
var _vine_puzzle: Node3D
var _root_net: Node3D
var _s1: Node3D
var _s2: Node3D


func _init(builder: ForestV2Builder) -> void:
	b = builder


func build() -> void:
	gp = b._gp
	_checkpoints()
	_zone1()
	_zone2()
	_nga_ba()
	_squirrels()
	_zone3()
	_nga_ba_gate()
	_zone4()
	_bridge()
	_zone5()
	_smith_and_boss()
	_hidden_areas()
	_infection_tint()
	if warnings > 0:
		push_warning("ForestV2Gameplay: %d vị trí không nằm trên ô đi được (xem cảnh báo ở trên)" % warnings)


## Vật tương tác được của map Rừng nhuộm tím "bị nhiễm" (12/2026) – cổng sóc cắn (Gate_NgaBa, Gate_Cave) giữ nguyên
func _infection_tint() -> void:
	var tint := InfectionTint.new()
	tint.name = "InfectionTint"
	b._add(gp, tint)
	var paths: Array[NodePath] = []
	for p in ["Z1_BiaRung/VineWall_Z1", "Z1_BiaRung/Log4", "Z3_ThungLung/RootNetwork_NgaBaNorth", "Z3_ThungLung/RootKnot1",
			"Z3_ThungLung/RootKnot2", "Z3_ThungLung/RootKnot3", "NgaBa/Gate_North", "HiddenAreas/LeafPile_H1_Quat"]:
		if gp.get_node_or_null(p) != null:
			paths.append(NodePath("../" + p))
	tint.targets = paths


# =====================================================================
# Tiện ích
# =====================================================================

## Kiểm tra (x, z) nằm trên đỉnh mịn đi được (đất / bậc); in cảnh báo nếu không
func _ok(x: float, z: float, what: String) -> void:
	var i := clampi(roundi((x + b.V_OX) / b.FS), 0, b._fw - 1)
	var j := clampi(roundi((z + b.V_OZ) / b.FS), 0, b._fd - 1)
	var k: int = b._fk[j * b._fw + i]
	if k != ForestMainBuilder.K_GROUND and k != ForestMainBuilder.K_STAIR:
		warnings += 1
		push_warning("ForestV2Gameplay: %s tại (%.1f, %.1f) không nằm trên ô đi được (kind %d)" % [what, x, z, k])


func _enemy(parent: Node, script_path: String, x: float, z: float, yaw := 0.0, active := true) -> Node3D:
	_ok(x, z, script_path.get_file())
	return b._enemy(parent, script_path, x, z, yaw, active)


func _checkpoint(n: int, x: float, z: float) -> void:
	_ok(x, z, "checkpoint")
	var cp: Node3D = (load(ForestMainBuilder.CHECKPOINT_MODEL) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	cp.name = "Checkpoint%02d" % n
	cp.position = b._p(x, z)
	b._add(gp, cp)


## Cổng bụi gai (RootGate) cắt ngang lối đi: tâm (x, z), bề rộng w, góc `yaw` của hướng ĐI QUA cổng
func _gate(parent: Node, n: String, x: float, z: float, w: float, yaw: float, sources: Array) -> Node3D:
	var side := Vector3(cos(yaw), 0, -sin(yaw)) * (w * 0.5)
	var c := b._p(x, z)
	return b._gate_line(parent, n, c - side, c + side, sources, true, true)


## Đá kê giữa suối: mặt đá ngang mặt bờ (+0,1 m), va chạm trụ tròn
func _stepping_stone(parent: Node, x: float, z: float) -> void:
	var top := b._y(0) + 0.1
	var body := StaticBody3D.new()
	body.name = "SteppingStone_%d_%d" % [int(x), int(z)]
	body.position = Vector3(x, top, z)
	b._add(parent, body)
	var cs := CylinderShape3D.new()
	cs.radius = 1.0
	cs.height = 3.0
	b._collider(body, cs, Vector3(0, -1.5, 0))
	var mesh: Mesh = load("res://assets/models/jungle/rock/rock_b_mesh.tres")
	var mi := b._mesh("Rock", mesh, null, Vector3(0, -0.15, 0))
	var aabb := mesh.get_aabb()
	var sc := 2.1 / maxf(aabb.size.x, aabb.size.z)
	mi.scale = Vector3(sc, sc * 0.8, sc)
	mi.position.y = -aabb.end.y * sc * 0.8 + 0.02
	b._add(body, mi)


# =====================================================================
# Checkpoint – xuất phát, Ngã ba, Thung lũng (sau bậc xuống)
# =====================================================================

func _checkpoints() -> void:
	_checkpoint(1, 6, 147)
	_checkpoint(2, 99, 79)
	_checkpoint(3, 121, 99)


# =====================================================================
# ① Bìa rừng – làm quen: chém thỏ, mành dây leo chắn lối lên bãi hoa ong
# =====================================================================

func _zone1() -> void:
	var g := b._group(gp, "Z1_BiaRung")
	b._note(28, 106, "① BÌA RỪNG – làm quen · 3 Thỏ · mành dây leo")
	b._hint(g, 20, 130, "Thỏ lao tới thì chém liền 3 nhát (chuột trái ×3) – nhát thứ ba đẩy lùi nó.")
	_enemy(g, ForestMainBuilder.S_RABBIT, 26, 124)
	_enemy(g, ForestMainBuilder.S_RABBIT, 37, 118)
	_enemy(g, ForestMainBuilder.S_RABBIT, 44, 117)
	_ok(13, 117, "log")
	b._log(g, 13, 117, 1.2)
	# Mành dây leo chắn lối lên bậc sang bãi hoa ong – chém 1 nhát là đứt
	_ok(34.2, 108, "vine wall")
	var wall := StaticBody3D.new()
	wall.name = "VineWall_Z1"
	wall.set_script(load("res://components/puzzle/vine_wall.gd"))
	wall.set("width", 8.4)
	wall.position = b._p(34.2, 108)
	b._add(g, wall)
	# Đá kê qua suối (lối từ bãi xuất phát lên Bìa rừng) – dạy nhảy
	for st in [[10.8, 130.0], [11.2, 133.6]]:
		_stepping_stone(g, st[0], st[1])
	_ok(2, 151, "amber")
	b._amber(g, 2, 151, "Góc bãi xuất phát", 5)


# =====================================================================
# ② Bãi hoa ong – sóc trộm nụ hoa → tổ ong (3 đợt ong) → 3 cọc dây leo hoa → cổng sang Ngã ba
# =====================================================================

func _zone2() -> void:
	var g := b._group(gp, "Z2_BaiHoaOng")
	b._note(30, 96, "② BÃI HOA ONG – 3 Ong + 2 Thỏ · sóc trộm nụ hoa → tổ ong → 3 cọc dây leo → cổng sang Ngã ba")
	b._hint(g, 36, 96, "Ong bay cao – nhảy lên rồi chém (Space rồi chuột trái). Thấy bóng đỏ dưới đất thì né (chuột phải).")
	for i in 3:
		var a := i * TAU / 3.0
		_enemy(g, ForestMainBuilder.S_BEE, 30 + cos(a) * 1.5, 91 + sin(a) * 1.5)
	_enemy(g, ForestMainBuilder.S_RABBIT, 48, 86)
	_enemy(g, ForestMainBuilder.S_RABBIT, 26, 92)
	# 3 cọc dây leo hoa: chém theo thứ tự hàng bụi hoa (trái → phải = vàng, hồng, xanh); cọc xanh khép nụ (sóc trộm)
	var colors := ["yellow", "pink", "blue"]
	var spots := [[46, 80], [38, 84], [36, 90]]
	var posts: Array = []
	for i in 3:
		_ok(spots[i][0], spots[i][1], "vine post")
		var post := StaticBody3D.new()
		post.name = "VinePost%d" % (i + 1)
		post.set_script(load("res://components/puzzle/flower_vine_post.gd"))
		post.set("flower", colors[i])
		post.position = b._p(spots[i][0], spots[i][1])
		b._add(g, post)
		posts.append(post)
	posts[2].set("bloomed", false)
	posts[2].set("closed_text", "Dây leo khép nụ – thiếu nụ hoa.")
	var puzzle := Node3D.new()
	puzzle.name = "VinePuzzle"
	puzzle.set_script(load("res://components/puzzle/vine_puzzle.gd"))
	puzzle.position = b._p(42, 85)
	b._add(g, puzzle)
	var paths: Array[NodePath] = []
	for p: Node in posts:
		paths.append(puzzle.get_path_to(p))
	puzzle.set("posts", paths)
	_vine_puzzle = puzzle
	# Hàng bụi hoa nở rộ mép bắc bãi, trái → phải = thứ tự chém
	for i in 3:
		var fx: float = 32.0 + i * 4.0
		_ok(fx, 72, "flower order")
		var f: Node3D = (load("res://assets/models/jungle/flower/flower_bush_%s_bloom.tscn" % colors[i]) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
		f.name = "FlowerOrder%d" % (i + 1)
		f.position = b._p(fx, 72)
		f.scale = Vector3.ONE * 1.6
		b._add(g, f)
	# Tổ ong treo trên cây khô đứng riêng giữa bãi (HIVE_X, HIVE_Z) – sóc ném nụ hoa lên đây
	var hive := Node3D.new()
	hive.name = "BeehiveTrap"
	hive.set_script(load("res://components/puzzle/beehive_trap.gd"))
	hive.position = b._p(HIVE_X, HIVE_Z) + Vector3(0, 2.7, 0)
	b._add(g, hive)
	_hive_tree(g, HIVE_X, HIVE_Z - 1.7)
	hive.set("target", hive.get_path_to(posts[2]))
	hive.set("ground_drop", 2.7)
	hive.set("item_color", Color(0.4, 0.55, 1.0))
	hive.set("picked_text", "Đã lấy lại nụ hoa!")
	_hive = hive
	# Cổng bụi gai trên lối sang Ngã ba – mở khi giải xong 3 cọc dây leo
	# Đặt ngay chỗ bãi thắt lại thành lối (x 58) để đứng trong bãi đã thấy lối bị chặn
	_gate(g, "Gate_NgaBa", 58, 79.2, 8.6, PI / 2, [puzzle])


## Tổ ong treo trên cây khô đứng riêng giữa bãi (không bị tán cây che khi nhìn từ camera)
const HIVE_X := 21.0
const HIVE_Z := 89.0


## Cây khô treo tổ ong: thân cây khô (flora/dead_oak) ở phía bắc tổ 1,7 m + cành chìa ra tới điểm treo; va chạm thân
func _hive_tree(g: Node3D, x: float, z: float) -> void:
	_ok(x, z, "hive tree")
	var base := b._p(x, z)
	var body := StaticBody3D.new()
	body.name = "HiveTree"
	body.position = base
	b._add(g, body)
	var cs := CylinderShape3D.new()
	cs.radius = 0.4
	cs.height = 4.0
	b._collider(body, cs, Vector3(0, 2.0, 0))
	var oak: Node3D = (load("res://assets/models/jungle/flora/dead_oak.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	oak.name = "DeadOak"
	oak.scale = Vector3.ONE * 0.95
	oak.rotation.y = 0.6
	b._add(body, oak)
	# cành ngang chìa về phía nam tới chỗ treo tổ (tổ ở +1,7 m Z, cao 2,7 m)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.42, 0.34, 0.26)
	bark.albedo_texture = load("res://assets/textures/tree_bark_painted.png")
	var branch := MeshInstance3D.new()
	branch.name = "Branch"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.07
	cyl.bottom_radius = 0.16
	cyl.height = 2.3
	cyl.radial_segments = 7
	branch.mesh = cyl
	branch.material_override = bark
	var from := Vector3(0, 3.4, 0)
	var to := Vector3(0, 2.95, 2.0)
	branch.position = (from + to) * 0.5
	branch.rotation.x = atan2(to.z - from.z, to.y - from.y)
	b._add(body, branch)


# =====================================================================
# Ngã ba – hub: lửa trại, không có quái; cổng rễ bắc (lên Rừng trăng) mở khi đứt hết củ rễ ở Thung lũng
# =====================================================================

func _nga_ba() -> void:
	var g := b._group(gp, "NgaBa")
	b._note(95, 84, "NGÃ BA – hub: lửa trại · không có quái · cổng rễ bắc lên Rừng trăng")
	_ok(93, 75, "campfire")
	b._campfire(g, 93, 75)


func _nga_ba_gate() -> void:
	var g := gp.get_node("NgaBa")
	_gate(g, "Gate_North", 90.6, 60.5, 10.0, PI, [_root_net])
	b._note(91, 58, "Cổng rễ bắc – héo khi đứt 3 củ rễ ở Thung lũng")


# =====================================================================
# ③ Thung lũng – Lợn rừng, Bọ giáp; 3 củ rễ nuôi bụi gai cổng bắc Ngã ba (gân rễ chạy dọc lối rễ về Ngã ba);
# củ rễ thứ 3 trong hang đông, cửa hang chặn bụi gai – mở bằng khúc gỗ treo đè công tắc nặng
# =====================================================================

const Z3_KNOTS := [Vector2(128, 104), Vector2(157, 116), Vector2(178.5, 96.5)]
const Z3_KNOT_YAW := [0.2, -0.35, 0.5]
## Gân rễ từ mỗi củ về điểm gom (162, 106 – chân lối rễ)
const Z3_BRANCHES := [
	[Vector2(128, 104), Vector2(134, 106.5), Vector2(140, 108), Vector2(148, 107), Vector2(156, 106.5), Vector2(162, 106)],
	[Vector2(157, 116), Vector2(159, 112), Vector2(161, 108.5), Vector2(162, 106)],
	[Vector2(178.5, 96.5), Vector2(174, 95.2), Vector2(169, 97.4), Vector2(164, 100.8), Vector2(162, 106)],
]
## Thân rễ: dọc lối rễ (bậc lên, cầu qua sông) về cổng bắc Ngã ba
const Z3_TRUNK := [Vector2(162, 106), Vector2(162, 98), Vector2(162, 90), Vector2(158, 83), Vector2(152, 80),
	Vector2(140, 78.5), Vector2(126, 74.5), Vector2(114, 70.5), Vector2(104, 68), Vector2(96, 66), Vector2(92, 63),
	Vector2(90.6, 61.6), Vector2(90.6, 60.5)]   # cắm vào gốc bụi gai Gate_North


func _zone3() -> void:
	var g := b._group(gp, "Z3_ThungLung")
	b._note(140, 92, "③ THUNG LŨNG – Lợn ×2, Bọ giáp, Thỏ ×4 · 3 củ rễ → cổng bắc Ngã ba · cứu sóc → sóc mở cửa hang đông")
	b._hint(g, 125, 98, "Lợn rừng gồng lên (vệt đỏ) thì né sang bên – để nó đâm vào cây sẽ choáng 2 giây!")
	# Bờ tây (giới thiệu Lợn rừng: 1 con + 2 Thỏ)
	_enemy(g, ForestMainBuilder.S_BOAR, 132, 112, PI / 2)
	_enemy(g, ForestMainBuilder.S_SPORE_PUFF, 124, 108)
	_enemy(g, ForestMainBuilder.S_SICKLE_MANTIS, 138, 101)   # Bọ Ngựa Liềm: ném 2 liềm vòng về – né xong là lúc tay không
	# Bờ đông (qua cầu): Lợn rừng lẻ + bầy quái vây sóc (Bọ giáp + 2 Thỏ)
	b._hint(g, 157, 102, "Bọ giáp có mai cứng phía trước – để nó húc hụt rồi vòng ra sau lưng mà chém.")
	_enemy(g, ForestMainBuilder.S_BOAR, 158, 124, 0.0)
	var guards: Array = [
		_enemy(g, ForestMainBuilder.S_BEETLE, 163, 108.5, 0.0),
		_enemy(g, ForestMainBuilder.S_RABBIT, 159, 111),
		_enemy(g, ForestMainBuilder.S_RABBIT, 165.5, 113),
	]
	# Bộ rễ: 3 củ rễ → gân rễ khô dần về cổng bắc Ngã ba
	var net := Node3D.new()
	net.name = "RootNetwork_NgaBaNorth"
	net.set_script(load("res://components/puzzle/root_network.gd"))
	net.position = b._p(162, 106)
	b._add(g, net)
	net.set("water_y", -20.0)
	net.set("all_text", "Đứt hết củ rễ – bộ rễ đang héo dần về phía Ngã ba…")
	net.set("done_text", "Bụi gai ở cổng bắc Ngã ba đã héo rũ – lối lên Rừng trăng mở!")
	var kp: Array[NodePath] = []
	for i in Z3_KNOTS.size():
		var v: Vector2 = Z3_KNOTS[i]
		_ok(v.x, v.y, "root knot")
		var k := StaticBody3D.new()
		k.name = "RootKnot%d" % (i + 1)
		k.set_script(load("res://components/puzzle/root_knot.gd"))
		k.position = b._p(v.x, v.y)
		k.rotation.y = Z3_KNOT_YAW[i]
		k.set("shape_seed", i + 1)
		k.set("size", 1.05 if i == 2 else 1.3)
		b._add(g, k)
		kp.append(net.get_path_to(k))
	net.set("knots", kp)
	var br: Array[PackedVector2Array] = []
	# Mỗi gân bắt đầu từ chân vòm củ rễ (chân phía gần hướng gân đi ra), không phải từ tâm vòm
	for i in Z3_BRANCHES.size():
		var bb: Array = Z3_BRANCHES[i].duplicate()
		var c: Vector2 = Z3_KNOTS[i]
		var yaw: float = Z3_KNOT_YAW[i]
		var sz: float = 1.05 if i == 2 else 1.3
		var ax := Vector2(cos(yaw), -sin(yaw))
		var leg_a := c + ax * 1.4 * sz
		var leg_b := c - ax * 1.35 * sz
		var nxt: Vector2 = bb[1]
		bb[0] = leg_a if leg_a.distance_to(nxt) < leg_b.distance_to(nxt) else leg_b
		br.append(PackedVector2Array(bb))
	net.set("branches", br)
	net.set("trunk", PackedVector2Array(Z3_TRUNK))
	# Gân rễ bện thừng như map cũ nhưng mảnh hơn và lún nửa xuống đất (đỡ vướng lối đi)
	net.set("trunk_radius", 0.32)
	net.set("branch_radius", 0.23)
	net.set("sink", 0.18)
	_root_net = net
	# Sóc lần 2 bị bầy quái vây ở bờ đông – hạ hết thì sóc dẫn đường tới cửa hang đông, gặm đứt bụi gai
	var sq_pts := [[162, 112], [164.5, 106], [168, 102.6], [171.6, 100.6]]
	for pt in sq_pts:
		_ok(pt[0], pt[1], "squirrel S2")
	var sq: Node3D = load("res://entities/npc/squirrel/squirrel_rescue.gd").new()
	sq.name = "Squirrel_S2_Rescue"
	var route := PackedVector3Array()
	for pt in sq_pts:
		route.append(b._p(pt[0], pt[1]))
	sq.position = route[0]
	var sg := gp.get_node("Squirrel")
	b._add(sg, sq)
	sq.set("route", route)
	sq.set("requires", sq.get_path_to(_s1))
	var gpaths: Array[NodePath] = []
	for e: Node in guards:
		gpaths.append(sq.get_path_to(e))
	sq.set("guards", gpaths)
	_s2 = sq
	_gate(g, "Gate_Cave", 173.2, 99.6, 6.0, atan2(8.0, -4.0), [sq])
	_ok(180, 98.5, "chest")
	b._chest(g, 180, 98.5, "Rương hang đông", 10)
	b._note(176, 92, "Hang đông – củ rễ 3 + rương · cửa hang: sóc được cứu gặm đứt bụi gai")
	b._note(162, 116, "S2 · Sóc bị quái vây – hạ Bọ giáp + 2 Thỏ để cứu")


# =====================================================================
# Sóc chỉ xuất hiện 2 lần: S1 trộm nụ hoa ở bãi hoa ong (ném lên tổ ong); S2 bị quái vây ở Thung lũng (xem _zone3)
# =====================================================================

func _squirrels() -> void:
	var g := b._group(gp, "Squirrel")
	var s1_pts := [[36, 90], [44, 86], [49, 84], [44, 78], [34, 80], [28, 88], [24.5, 88.5], [22.4, 88.2]]
	for p in s1_pts:
		_ok(p[0], p[1], "squirrel S1")
	_s1 = b._squirrel(g, "Squirrel_S1", s1_pts, null, 1, false)
	_s1.set("intro_text", "Sóc trộm ngắt mất nụ hoa của cọc dây leo số 3 rồi chạy! Đuổi theo – chém lúc nó dừng lại trêu!")
	_s1.set("throw_target", _s1.get_path_to(_hive))
	_s1.set("carry_color", Color(0.4, 0.55, 1.0))
	_s1.set("carry_text", "Sóc ngậm nụ hoa chạy về phía tổ ong ở góc bãi! Bám theo xem nó giấu ở đâu.")
	_s1.set("throw_text", "Sóc nhét nụ hoa vào tổ ong! Chém tổ ong để lấy lại.")
	b._note(42, 96, "S1 · Sóc cướp nụ hoa (1 nhát)")


# =====================================================================
# ④ Rừng trăng – khu ngày đêm (đổi giờ tốn 1 nấc, nạp ở Đền Nhật Nguyệt):
# đền cửa mê cung → (đêm) gai sắt cuộn lại → mê cung trong sương, lồng đom đóm dẫn đường, nhện đêm ở ngõ cụt
# → cửa bắc → hõm (checkpoint, vẫn là đêm) → bãi sói: 2 Sói đêm – hạ cả hai thì trời tự sáng (DayNightZone.force_time)
# và bụi gai chắn lối xuống cầu treo rút hẳn (ThornHedge.open_source)
# =====================================================================

const MAZE_X0 := 22
const MAZE_Z0 := 30
const MAZE_COLS := 6
const MAZE_ROWS := 4
const MAZE_ENTRY_ROW := 2   # cửa vào ở vách ĐÔNG, hàng này (z 42–46, khớp lối P_4Maze)
const MAZE_EXIT_COL := 0    # cửa ra ở vách BẮC, cột này (x 22–26, khớp lối P_MazeNook)
const MAZE_SEED := 4412
const MAZE_FOG_RECT := Vector4(20, 28, 60, 54)
## Khu ngày đêm: x0, z0, x1, z1 (mét)
const Z4_ZONE := Vector4(12, -14, 80, 58)


## Sinh tường mê cung (ô 2 m thành ô cây) – ForestV2Builder gọi ngay sau _parse_v2, trước khi dựng lưới mịn và trồng cây.
## Thuật toán như mê cung forest_main (DFS trên lưới ô lớn 6 m, tường ở ô 2 m cuối mỗi ô lớn), lưu lời giải vào b._maze_path.
static func apply_maze(bb: ForestV2Builder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = MAZE_SEED
	var open := {}
	var seen := {}
	var stack: Array[Vector2i] = [Vector2i(MAZE_COLS - 1, MAZE_ENTRY_ROW)]
	seen[stack[0]] = true
	while not stack.is_empty():
		var cur: Vector2i = stack[-1]
		var nbs: Array[Vector2i] = []
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = cur + d
			if n.x >= 0 and n.y >= 0 and n.x < MAZE_COLS and n.y < MAZE_ROWS and not seen.has(n):
				nbs.append(n)
		if nbs.is_empty():
			stack.pop_back()
			continue
		var nx: Vector2i = nbs[rng.randi_range(0, nbs.size() - 1)]
		open[bb._edge_key(cur, nx)] = true
		seen[nx] = true
		stack.append(nx)
	bb._maze_open = open
	var walls := {}
	for r in MAZE_ROWS:
		for c in MAZE_COLS:
			var x0 := MAZE_X0 + c * 6
			var z0 := MAZE_Z0 + r * 6
			walls[bb._cell(x0 + 5, z0 + 5)] = true
			for k in [1, 3]:
				if c == MAZE_COLS - 1 or not open.has(bb._edge_key(Vector2i(c, r), Vector2i(c + 1, r))):
					if not (c == MAZE_COLS - 1 and r == MAZE_ENTRY_ROW):
						walls[bb._cell(x0 + 5, z0 + k)] = true
				if r == MAZE_ROWS - 1 or not open.has(bb._edge_key(Vector2i(c, r), Vector2i(c, r + 1))):
					walls[bb._cell(x0 + k, z0 + 5)] = true
	for r in MAZE_ROWS:
		for k in [1, 3, 5]:
			walls[bb._cell(MAZE_X0 - 1, MAZE_Z0 + r * 6 + k)] = true
	walls[bb._cell(MAZE_X0 - 1, MAZE_Z0 - 1)] = true
	for c in MAZE_COLS:
		for k in [1, 3, 5]:
			if not (c == MAZE_EXIT_COL and k != 5):
				walls[bb._cell(MAZE_X0 + c * 6 + k, MAZE_Z0 - 1)] = true
	for w in walls:
		if bb._kind.has(w):
			bb._kind[w] = ForestMainBuilder.K_TREE
			bb._h[w] = 4
			bb._maze_cells[w] = true
	# Lời giải: BFS từ cửa vào tới ô cửa ra
	var start := Vector2i(MAZE_COLS - 1, MAZE_ENTRY_ROW)
	var goal := Vector2i(MAZE_EXIT_COL, 0)
	var prev := {start: start}
	var q: Array[Vector2i] = [start]
	while not q.is_empty():
		var cur: Vector2i = q.pop_front()
		if cur == goal:
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = cur + d
			if open.has(bb._edge_key(cur, n)) and not prev.has(n):
				prev[n] = cur
				q.append(n)
	var cur2 := goal
	bb._maze_path.clear()
	bb._maze_path.append(cur2)
	while cur2 != start:
		cur2 = prev[cur2]
		bb._maze_path.push_front(cur2)


func _maze_center(m: Vector2i) -> Vector2:
	return Vector2(MAZE_X0 + m.x * 6 + 2, MAZE_Z0 + m.y * 6 + 2)


## Lời giải mê cung thành điểm thế giới: ngoài cửa đông → tâm các ô lớn → cửa bắc → ra ngoài
func _maze_world_path() -> PackedVector3Array:
	var pts := PackedVector3Array()
	pts.append(b._p(MAZE_X0 + MAZE_COLS * 6 + 3, MAZE_Z0 + MAZE_ENTRY_ROW * 6 + 2))
	for m in b._maze_path:
		var c := _maze_center(m)
		pts.append(b._p(c.x, c.y))
	pts.append(b._p(MAZE_X0 + MAZE_EXIT_COL * 6 + 2, MAZE_Z0 - 3))
	return pts


## Ngõ cụt (ô lớn chỉ 1 cạnh mở, không phải ô vào / ra), xa đường giải trước
func _maze_dead_ends() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var start := Vector2i(MAZE_COLS - 1, MAZE_ENTRY_ROW)
	var goal := Vector2i(MAZE_EXIT_COL, 0)
	for r in MAZE_ROWS:
		for c in MAZE_COLS:
			var m := Vector2i(c, r)
			if m == start or m == goal:
				continue
			var deg := 0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if b._maze_open.has(b._edge_key(m, m + d)):
					deg += 1
			if deg == 1:
				out.append(m)
	var far := func(m: Vector2i) -> int:
		var best := 99
		for p: Vector2i in b._maze_path:
			best = mini(best, absi(p.x - m.x) + absi(p.y - m.y))
		return best
	out.sort_custom(func(a: Vector2i, c: Vector2i) -> bool:
		var fa: int = far.call(a)
		var fc: int = far.call(c)
		return fa > fc or (fa == fc and (a.y < c.y or (a.y == c.y and a.x < c.x))))
	return out


func _zone4() -> void:
	var g := b._group(gp, "Z4_RungTrang")
	b._note(68, 36, "④ RỪNG TRĂNG – khu ngày đêm · đền cửa mê cung (1 nấc) → đêm qua mê cung sương → 2 Sói đêm → trời sáng")
	var zone := b._area("DayNightZone", ForestMainBuilder.S_ZONE, Vector3(Z4_ZONE.z - Z4_ZONE.x, 24, Z4_ZONE.w - Z4_ZONE.y))
	zone.position = Vector3((Z4_ZONE.x + Z4_ZONE.z) * 0.5, b._y(4) + 6.0, (Z4_ZONE.y + Z4_ZONE.w) * 0.5)
	zone.set("zone_name", "Rừng trăng")
	zone.set("use_charges", true)
	zone.set("max_charges", 1)
	var locks: Array[Vector4] = [MAZE_FOG_RECT]
	zone.set("lock_rects", locks)
	b._add(g, zone)
	# Cửa Rừng trăng: giới thiệu Nhện rừng (1 con) + 2 Thỏ trên lối lên
	b._hint(g, 74, 41, ForestMainBuilder.SPIDER_HINT)
	_enemy(g, ForestMainBuilder.S_SPIDER, 64, 40, PI)
	_enemy(g, ForestMainBuilder.S_THORN_SEER, 80, 45)
	_enemy(g, ForestMainBuilder.S_RABBIT, 84, 47)
	# Đền nạp trước cửa mê cung
	_ok(70, 47, "shrine")
	b._shrine(g, "Shrine_MazeEntry", b._p(70, 47), 0.0)
	# Gai sắt ở cửa vào (vách đông) và cửa ra (vách bắc): ngày chắn, đêm cuộn lại, không chém được
	var ent_z := MAZE_Z0 + MAZE_ENTRY_ROW * 6 + 2.0
	var gate_in := ThornHedge.make("ThornGate_MazeIn", b._p(MAZE_X0 + MAZE_COLS * 6 - 1, ent_z), 4.6, PI / 2, 2.6, 1.6)
	gate_in.set("cuttable", false)
	b._add(g, gate_in)
	var gate_out := ThornHedge.make("ThornGate_MazeOut", b._p(MAZE_X0 + MAZE_EXIT_COL * 6 + 2, MAZE_Z0 - 1), 4.6, 0.0, 2.6, 1.6)
	gate_out.set("cuttable", false)
	b._add(g, gate_out)
	# Sương đêm phủ kín mê cung – chỉ đàn đom đóm soi đường
	var fog: Node3D = load(ForestMainBuilder.S_FOG).new()
	fog.name = "NightFog"
	fog.set("rect", MAZE_FOG_RECT)
	fog.set("floor_y", b._y(4))
	fog.set("player_radius", 0.0)
	fog.set("density", 1.4)
	b._add(g, fog)
	var path := _maze_world_path()
	var lan_in: Node3D = load(ForestMainBuilder.S_LANTERN).new()
	lan_in.name = "FireflyLantern_Entry"
	# Mép nam lối vào mê cung (ngoài tán cây, camera nhìn thấy rõ)
	_ok(62.5, 47.5, "lantern")
	lan_in.position = b._p(62.5, 47.5)
	lan_in.set("path", path)
	b._add(g, lan_in)
	var mid := b._maze_path.size() / 2
	var mc := _maze_center(b._maze_path[mid])
	var lan_mid: Node3D = load(ForestMainBuilder.S_LANTERN).new()
	lan_mid.name = "FireflyLantern_Mid"
	lan_mid.position = b._p(mc.x - 1.3, mc.y - 1.3)
	var mid_path := PackedVector3Array()
	for i in range(mid + 1, path.size()):
		mid_path.append(path[i])
	lan_mid.set("path", mid_path)
	b._add(g, lan_mid)
	var back := PackedVector3Array()
	for i in range(path.size() - 1, -1, -1):
		back.append(path[i])
	var lan_out: Node3D = load(ForestMainBuilder.S_LANTERN).new()
	lan_out.name = "FireflyLantern_Exit"
	lan_out.position = b._p(21, 26)
	lan_out.set("path", back)
	b._add(g, lan_out)
	# Ngõ cụt: 2 nhện đêm, Hổ phách
	var dead := _maze_dead_ends()
	var spiders := Node3D.new()
	spiders.name = "MazeSpiders"
	spiders.set_script(load(ForestMainBuilder.S_NIGHT))
	b._add(g, spiders)
	for i in dead.size():
		var c := _maze_center(dead[i])
		if i < 2:
			_enemy(spiders, ForestMainBuilder.S_SPIDER, c.x, c.y, 0.0, false)
		elif i < 5:
			_ok(c.x, c.y, "amber")
			b._amber(g, c.x, c.y, "Ngõ cụt mê cung", 3)
	b._note(40, 28, "Mê cung 6 × 4 – sương đêm, 3 lồng đom đóm, 2 nhện đêm ở ngõ cụt")
	# Bãi sói: ra khỏi mê cung vẫn là đêm → 2 Sói đêm. Hạ cả hai thì trời tự sáng, bụi gai chắn lối xuống cầu rút hẳn
	var wolves := Node3D.new()
	wolves.name = "NightWolves"
	wolves.set_script(load(ForestMainBuilder.S_NIGHT))
	b._add(g, wolves)
	var w1 := _enemy(wolves, ForestMainBuilder.S_WOLF, 52, 2, 0.0, false)
	var w2 := _enemy(wolves, ForestMainBuilder.S_WOLF, 60, -2, 0.0, false)
	var clear := Node3D.new()
	clear.name = "WolfClear"
	clear.set_script(load(ForestMainBuilder.S_CLEAR))
	clear.position = b._p(62, -6)
	b._add(g, clear)
	var wp: Array[NodePath] = [clear.get_path_to(w1), clear.get_path_to(w2)]
	clear.set("enemies", wp)
	clear.set("zone", clear.get_path_to(zone))
	# vùng sau mê cung (hõm + bãi sói): sói còn sống thì không cho gọi trời sáng (tránh kẹt khi hết năng lượng đổi giờ)
	clear.set("guard_rect", Vector4(12, -14, 68, 29))
	var thorn := ThornHedge.make("ThornGate_WolfBridge", b._p(66, -6.8), 9.0, atan2(10.0, -8.0), 2.8, 1.6)
	b._add(g, thorn)
	thorn.set("open_source", thorn.get_path_to(clear))
	_ok(58, 4, "chest")
	b._chest(g, 58, 4, "Rương bãi sói", 10)
	b._note(52, -10, "Bãi sói – 2 Sói đêm; hạ cả hai → trời sáng, bụi gai đầu lối xuống cầu rút")
	_checkpoint(4, 73, 44)
	_checkpoint(5, 28, 21)


# =====================================================================
# Cầu treo qua vực (tầng 4), khúc gỗ lăn từ phía đấu trường
# =====================================================================

const BRIDGE_X0 := 75.5
const BRIDGE_X1 := 118.0
const BRIDGE_Z := -14.0


func _bridge() -> void:
	var g := b._group(gp, "RopeBridge")
	b._note(96, -20, "Cầu treo qua vực – khúc gỗ lăn")
	var bridge: Node3D = (load(ForestMainBuilder.ROPE_BRIDGE_SCENE) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	bridge.name = "AncientRopeBridge"
	bridge.position = Vector3(BRIDGE_X0, b._y(4), BRIDGE_Z)
	bridge.set("span_length", BRIDGE_X1 - BRIDGE_X0)
	bridge.set("deck_width", 3.4)
	bridge.set("sag", 0.35)
	bridge.set("tower_height", 3.6)
	bridge.set("random_seed", 2611)
	b._add(g, bridge)
	var logs: Node3D = load(ForestMainBuilder.S_ROLLING).new()
	logs.name = "RollingLogs_Bridge"
	logs.position = Vector3(BRIDGE_X1 - 1.0, b._y(4), BRIDGE_Z)
	logs.set("direction", Vector3(-1, 0, 0))
	logs.set("distance", BRIDGE_X1 - BRIDGE_X0)
	logs.set("drop", 0.0)
	logs.set("width", 2.8)
	logs.set("interval", 5.0)
	logs.set("speed", 5.0)
	b._add(g, logs)
	_checkpoint(6, 123, -9)


# =====================================================================
# ⑤ Đấu trường – 3 đợt (giới thiệu → trộn), khóa lối vào khi đánh; thắng thì mở lối lên bãi thợ rèn
# =====================================================================

func _zone5() -> void:
	var g := b._group(gp, "Z5_DauTruong")
	b._note(150, 34, "⑤ ĐẤU TRƯỜNG – 3 đợt: Thỏ + Ong → Lợn + Thỏ + Nhện → Bọ giáp + Lợn + Ong")
	var gate_in: Node3D = load(ForestMainBuilder.S_HEDGEGATE).new()
	gate_in.name = "Gate_Entry"
	gate_in.position = b._p(135.5, 3.5)
	gate_in.rotation.y = PI / 4
	gate_in.set("width", 9.0)
	gate_in.set("start_open", true)
	b._add(g, gate_in)
	var gate_out: Node3D = load(ForestMainBuilder.S_HEDGEGATE).new()
	gate_out.name = "Gate_Smith"
	gate_out.position = b._p(158.8, -1.5)
	gate_out.set("width", 9.0)
	gate_out.set("label_text", "Lối lên bãi thợ rèn – mở khi thắng đấu trường")
	b._add(g, gate_out)
	# Vùng kích hoạt chỉ ở lõi bãi (cổng vào ở 135,5; 3,5 – phải đi vào ~8 m mới bắt đầu)
	var arena := b._area("Arena", ForestMainBuilder.S_ARENA, Vector3(22, 8, 16))
	arena.position = b._p(151, 15, 3.0)
	arena.set("title", "Đấu trường")
	b._add(g, arena)
	# Cổng trên lối mép đông (P_ArenaTower → khu ẩn H2): mở sẵn, đóng khi đang đánh – không chạy ra khỏi đấu trường giữa trận
	_ok(168.5, 23.5, "gate east")
	var gate_east: Node3D = load(ForestMainBuilder.S_HEDGEGATE).new()
	gate_east.name = "Gate_East"
	gate_east.position = b._p(168.5, 23.5)
	gate_east.rotation.y = atan2(8.0, 5.0)    # vuông góc hướng lối (8, 5)
	gate_east.set("width", 4.5)
	gate_east.set("start_open", true)
	b._add(g, gate_east)
	_signal_routes(g)
	var lock: Array[NodePath] = [arena.get_path_to(gate_in), arena.get_path_to(gate_east)]
	var reward: Array[NodePath] = [arena.get_path_to(gate_out)]   # Gate_Smith là cửa duy nhất tới bãi Cổ thụ Mẹ (đã bỏ bụi rào Gate_Boss trên lối)
	arena.set("lock_gates", lock)
	arena.set("reward_gates", reward)
	var w1 := b._group(arena, "Wave1")
	for p in [[140, 12], [160, 20], [144, 24]]:
		_enemy(w1, ForestMainBuilder.S_RABBIT, p[0], p[1], 0.0, false)
	for i in 3:
		var a := i * TAU / 3.0
		_enemy(w1, ForestMainBuilder.S_BEE, 150 + cos(a) * 1.5, 14 + sin(a) * 1.5, 0.0, false)
	var w2 := b._group(arena, "Wave2")
	_enemy(w2, ForestMainBuilder.S_BOAR, 138, 16, 0.0, false)
	_enemy(w2, ForestMainBuilder.S_BOAR, 163, 18, PI, false)
	_enemy(w2, ForestMainBuilder.S_SPORE_PUFF, 145, 26, 0.0, false)
	_enemy(w2, ForestMainBuilder.S_SPIDER, 152, 8, 0.0, false)
	var w3 := b._group(arena, "Wave3")
	_enemy(w3, ForestMainBuilder.S_BEETLE, 142, 10, 0.0, false)
	_enemy(w3, ForestMainBuilder.S_BRAMBLE_WARDEN, 160, 26, 0.0, false)   # Gác Gai: thế thủ phản đòn
	_enemy(w3, ForestMainBuilder.S_BOAR, 150, 20, 0.0, false)
	for i in 3:
		var a := i * TAU / 3.0
		# con thứ ba là Mắt Gai (bắn từ xa trong lúc Bọ giáp / Lợn áp sát)
		_enemy(w3, ForestMainBuilder.S_BEE if i < 2 else ForestMainBuilder.S_THORN_SEER, 152 + cos(a) * 1.5, 12 + sin(a) * 1.5, 0.0, false)
	# Gốc cây thấp cho Lợn rừng đâm (ngoài 2 cụm cây giữa bãi)
	for t in [[146, 8], [156, 22]]:
		_ok(t[0], t[1], "stump")
		b._stump(g, t[0], t[1])
	b._hint(g, 131, 2, "Đấu trường: bước vào là lối sau lưng khép lại – hạ hết 3 đợt quái để mở lối lên bãi thợ rèn.")
	_ok(160, 26, "chest")
	b._chest(g, 160, 26, "Rương đấu trường", 15)


# =====================================================================
# Bãi Cổ thụ Mẹ (lửa trại, thợ rèn, checkpoint) → hốc cây = đường hầm sang màn boss
# =====================================================================

## Phân biệt lối chính / lối phụ sau đấu trường (không dùng chữ):
## lối chính lên bãi thợ rèn (rộng 6 m) có cột đèn lồng ấm hai bên cổng + dọc lối; lối mép đông sang khu ẩn H2
## hẹp 3 m, tối, um tùm: 2 trụ đá rêu đổ nát ở đầu lối + hàng rào gỗ đổ ven lối.
func _signal_routes(g: Node3D) -> void:
	var lamps := b._group(g, "MainRouteLanterns")
	for pnt in [[155.6, 0.5], [161.4, 0.5], [157.4, -5.0], [162.6, -5.0], [157.4, -9.5], [162.6, -9.5]]:
		_ok(pnt[0], pnt[1], "main route lantern")
		_lantern_post(lamps, pnt[0], pnt[1], pnt[0] < 159.5)
	var trail := b._group(g, "H2TrailOvergrown")
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.5, 0.47)
	var moss := StandardMaterial3D.new()
	moss.albedo_color = Color(0.28, 0.42, 0.2)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.27, 0.18)
	# trụ đá đổ nát hai bên đầu lối (lệch vuông góc hướng lối (8, 5))
	var perp := Vector2(-5, 8).normalized()
	var c0 := Vector2(170.6, 24.6)
	for i in 2:
		var sgn := -1.0 if i == 0 else 1.0
		var q := c0 + perp * sgn * 1.75
		var h := 1.0 if sgn > 0.0 else 2.2   # trụ phía nam thấp (không che Foxy)
		var pil := b._mesh("Pillar%d" % i, b._box(Vector3(0.7, h, 0.7)), stone, b._p(q.x, q.y) + Vector3(0, h * 0.5, 0))
		pil.rotation = Vector3(0.08 * sgn, 0.4, 0.1 * sgn)
		b._add(trail, pil)
		b._add(trail, b._mesh("Moss%d" % i, b._box(Vector3(0.78, 0.12, 0.78)), moss, b._p(q.x, q.y) + Vector3(0, h + 0.02, 0)))
	# mảnh xà đá rơi nằm cạnh trụ
	var lint := b._mesh("FallenLintel", b._box(Vector3(2.0, 0.45, 0.55)), stone, b._p(c0.x + 1.2, c0.y + 2.6) + Vector3(0, 0.2, 0))
	lint.rotation.y = 0.9
	b._add(trail, lint)
	# hàng rào gỗ đổ ven lối
	for f in [[175.5, 28.6, 0.3], [180.0, 25.9, -0.2], [185.0, 29.2, 0.15]]:
		var fp := b._p(f[0], f[1])
		var fence := Node3D.new()
		fence.name = "FallenFence"
		fence.position = fp
		fence.rotation = Vector3(0, f[2], 0.5)
		b._add(trail, fence)
		for x in [-0.9, 0.9]:
			b._add(fence, b._mesh("Post", b._box(Vector3(0.14, 0.9, 0.14)), wood, Vector3(x, 0.45, 0)))
		for y in [0.3, 0.7]:
			b._add(fence, b._mesh("Rail", b._box(Vector3(2.1, 0.1, 0.07)), wood, Vector3(0, y, 0)))


## Cột đèn lồng + cờ đuôi nheo đỏ cam (ban ngày nhìn rõ hơn đèn); `left` = đặt ở mép tây lối → tay đèn chĩa vào lối
func _lantern_post(parent: Node3D, x: float, z: float, left := true) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.32, 0.22, 0.14)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.8, 0.45)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.65, 0.25)
	glow.emission_energy_multiplier = 3.5
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.25, 0.25, 0.27)
	var post := Node3D.new()
	post.name = "LanternPost"
	post.position = b._p(x, z)
	post.rotation.y = 0.0 if left else PI
	b._add(parent, post)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.85, 0.3, 0.15)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var flag := MeshInstance3D.new()
	flag.name = "Pennant"
	var pm := PrismMesh.new()
	pm.size = Vector3(0.5, 0.9, 0.04)
	flag.mesh = pm
	flag.material_override = cloth
	flag.rotation.z = PI
	flag.position = Vector3(0, 2.0, 0.12)
	b._add(post, flag)
	b._add(post, b._mesh("Pole", b._box(Vector3(0.18, 2.3, 0.18)), wood, Vector3(0, 1.15, 0)))
	b._add(post, b._mesh("Arm", b._box(Vector3(0.6, 0.1, 0.1)), wood, Vector3(0.25, 2.2, 0)))
	b._add(post, b._mesh("Cage", b._box(Vector3(0.32, 0.4, 0.32)), iron, Vector3(0.48, 1.9, 0)))
	b._add(post, b._mesh("Flame", b._box(Vector3(0.24, 0.3, 0.24)), glow, Vector3(0.48, 1.9, 0)))
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1.0, 0.7, 0.35)
	light.light_energy = 1.1
	light.omni_range = 5.0
	light.position = Vector3(0.48, 1.9, 0)
	b._add(post, light)


func _smith_and_boss() -> void:
	var g := b._group(gp, "Smith_Boss")
	b._note(156, -24, "Bãi Cổ thụ Mẹ – lửa trại · thợ rèn · checkpoint · hốc cây = đường hầm sang màn boss")
	_ok(160, -30, "campfire")
	b._campfire(g, 160, -30)
	_ok(150, -32, "blacksmith")
	b._blacksmith(g, b._p(150, -32))
	_checkpoint(7, 156, -30)
	# checkpoint trước boss: được lưu lại (thoát game / crash giữa trận boss → vào lại màn bắt đầu ở đây)
	gp.get_node("Checkpoint07").add_to_group(Level.RESUME_GROUP, true)
	# Hốc Cổ thụ Mẹ (landmark ×2 tại 156, -42, hốc quay về nam) = đường hầm một chiều sang màn boss: đi vào sâu trong
	# hốc → sang levels/forest/forest_boss.tscn, đứng ở SpawnPoint bên đó (không có đường về, map rừng được giải phóng;
	# chết trong màn boss thì chơi lại map rừng từ đầu)
	_ok(156, -36, "tunnel mouth")
	var tunnel := RegionPortal.new()
	tunnel.name = "TreeTunnel_ToBoss"
	tunnel.show_visual = false
	tunnel.radius = 1.3
	tunnel.position = b._p(156, -39.2)
	tunnel.target_scene = "res://levels/forest/forest_boss.tscn"
	tunnel.target_portal = "SpawnPoint"
	tunnel.one_way = true
	tunnel.tunnel_size = Vector2(3.4, 6.0)
	tunnel.announce_distance = 18.0   # bước vào bãi Cổ thụ Mẹ lần đầu → camera lia tới hốc cây
	b._add(g, tunnel)


# =====================================================================
# Khu ẩn – cần vũ khí map sau, thấy từ lần đầu đi qua, quay lại sau (GDD 5.4)
# H1 (Quạt): đống lá khô lấp khe mép tây Bãi hoa ong → bãi kín có rương + Hổ phách
# H2 (Súng): mỏm đá giữa hồ Thung lũng (cao 4 m so với bờ) – bắn mắt công tắc ở chân vách mỏm → 3 nụ hoa súng
# ven bờ tây trồi lên và nở thành bậc (LilyStep)
# =====================================================================

## H1 – bãi lá phục kích: [x, z, script, đợt]
const H1_AMBUSH := [
	[-2.0, 78.0, "rabbit", 0], [-10.0, 92.0, "spore", 0], [-12.0, 78.0, "spider", 0],
	[-6.0, 94.0, "beetle", 1], [0.0, 90.0, "rabbit", 1], [-13.0, 88.0, "rabbit", 1], [-3.0, 74.0, "spider", 1],
]


func _hidden_areas() -> void:
	var g := b._group(gp, "HiddenAreas")
	# H1 – Quạt
	var pile: Node3D = load(ForestMainBuilder.S_OBSTACLE).new()
	pile.name = "LeafPile_H1_Quat"
	pile.position = b._p(8.5, 84)
	pile.rotation.y = PI / 2
	pile.set("kind", 1)
	# Cao 3,4 m (hình 3,1 m) – hơn tầm nhảy ~3 m của Foxy nên không nhảy qua được
	pile.set("size", Vector3(5.0, 3.4, 3.0))
	pile.set("model", load("res://assets/models/jungle/leaf_pile/leaf_pile.tscn"))
	b._add(g, pile)
	# Biểu tượng "cần Quạt" cạnh đống lá (phía Bãi hoa ong): bóng Quạt mờ xanh lơ + ổ khóa; thổi bay đống lá thì tan
	_ok(12.0, 80.2, "fan hint")
	var fan_hint := WeaponHint.new()
	fan_hint.name = "WeaponHint_H1_Quat"
	fan_hint.position = b._p(12.0, 80.2)
	fan_hint.weapon_scene = load("res://assets/models/weapon/fan/fan.tscn")
	fan_hint.model_rotation = Vector3(90, 0, 0)   # quạt xòe dựng đứng, quay mặt về camera
	fan_hint.model_scale = 1.2
	fan_hint.model_offset = Vector3(0, -0.1, 0)
	b._add(g, fan_hint)
	fan_hint.source = fan_hint.get_path_to(pile)
	_h1_ambush(g)
	_h2_tower(g)


## Bãi lá phục kích H1 (không khóa lối vào): vào lõi bãi → các đống lá nhỏ bung ra quái (2 đợt, đợt 2 có Bọ giáp –
## Quạt thổi nó xoay lưng); hạ hết → rương hết phong ấn
func _h1_ambush(g: Node3D) -> void:
	var arena := b._area("Arena_H1", ForestMainBuilder.S_ARENA, Vector3(15, 6, 18))
	arena.position = b._p(-6, 85, 2.0)
	arena.set("title", "Bãi lá phục kích")
	arena.set("close_delay", 0.6)
	b._add(g, arena)
	var waves := [b._group(arena, "Wave1"), b._group(arena, "Wave2")]
	var scripts := {"rabbit": ForestMainBuilder.S_RABBIT, "spider": ForestMainBuilder.S_SPIDER, "beetle": ForestMainBuilder.S_BEETLE,
		"spore": ForestMainBuilder.S_SPORE_PUFF}
	for a in H1_AMBUSH:
		var e := _enemy(waves[a[3]], scripts[a[2]], a[0], a[1], atan2(-6.0 - a[0], 84.0 - a[1]), false)
		var amb := Node3D.new()
		amb.name = "AmbushPile_%d_%d" % [int(a[0]), int(a[1])]
		amb.set_script(load("res://components/puzzle/ambush_pile.gd"))
		amb.position = b._p(a[0], a[1])
		amb.rotation.y = a[0] * 1.7 + a[1] * 0.9
		amb.set("wave", a[3])
		amb.set("pile_scale", 0.36 if a[2] == "beetle" else 0.28)
		b._add(g, amb)
		amb.set("arena", amb.get_path_to(arena))
	# Rương phong ấn ở cuối bãi – mở khi thắng
	_ok(-14, 85, "chest")
	var chest: Node3D = load(ForestMainBuilder.S_CHEST).new()
	chest.name = "Chest_H1"
	chest.position = b._p(-14, 85)
	chest.rotation.y = PI / 2
	chest.set("chest_tier", "silver")
	chest.set("amber", 20)
	chest.set("label_text", "Rương khu ẩn H1 (Quạt)")
	b._add(g, chest)
	var src: Array[NodePath] = [chest.get_path_to(arena)]
	chest.set("unlock_sources", src)
	chest.set("locked_hint", "Rương bị phong ấn – hạ hết bầy quái phục kích!")
	b._note(-6, 93, "H1 – đống lá (Quạt) → bãi lá phục kích (không khóa lối): 2 đợt (Thỏ, Nhện → Bọ giáp, Thỏ, Nhện) → rương bạc 20")


# =====================================================================
# H2 (Súng) – Tháp canh cao nguyên: lối mép đông đấu trường → vực ~10 m; bên kia là khung cầu kéo dựng đứng +
# đối trọng (thấy từ bên này). Bắn đối trọng → cầu đổ xuống → cao nguyên ~30 × 28 m: trường bắn phía tây (bệ gỗ,
# 12 bia luôn dựng – cọc / gốc cây / tảng đá / sau rào / trượt dây / treo đung đưa, 25 s) → cửa song sắt chân tháp
# canh (góc đông bắc) mở → 3 dốc trong tháp lên sân thượng (không quái) → rương vàng 30 + bia đá kể chuyện
# =====================================================================

const H2_HINGE := Vector2(191.0, 13.3)     # bản lề cầu kéo (mép bắc vực)
const H2_BRIDGE_LEN := 11.2
const H2_TOWER := Vector3(196.0, -5.0, 7.2)  # tâm x, tâm z, chiều cao tháp (m) – tháp rỗng 8 × 8 m, cửa vách nam
const H2_STAND := Vector2(182.5, 5.5)        # bệ gỗ trường bắn (mặt bia quay về đây)
## Bia: [x, z, kiểu] – kiểu theo ShootingGallery: 0 cọc · 1 gốc cây · 2 tảng đá · 3 sau rào · 4 trượt dây · 5 treo đung đưa
const H2_TARGETS := [
	[178.0, -1.0, 0], [181.5, -0.5, 3], [184.5, -1.5, 1], [188.0, -0.5, 0],     # gần 6–7 m
	[182.5, -3.5, 4],                                                          # trượt dây gần (9 m)
	[176.5, -4.5, 5], [189.0, -4.0, 5],                                        # treo hai bên
	[177.5, -7.0, 2], [180.5, -6.5, 3], [184.5, -7.5, 1], [188.0, -6.5, 2],    # xa 12–13 m
	[182.5, -9.5, 4],                                                          # trượt dây xa (15 m)
]


func _h2_tower(g: Node3D) -> void:
	var top := b._y(4)
	var h2 := b._group(g, "H2_Tower")
	# Cầu kéo + đối trọng (WeaponObstacle EYE_SWITCH ẩn hình trùng chỗ đối trọng, hộp cao để đạn bay ngang trúng)
	_ok(H2_HINGE.x, H2_HINGE.y - 0.6, "bridge hinge")
	var bridge := DrawBridge.new()
	bridge.name = "DrawBridge_H2"
	bridge.position = Vector3(H2_HINGE.x, top, H2_HINGE.y)
	bridge.rotation.y = PI      # mặt cầu (−Z cục bộ) hướng về phía nam – phía người chơi tới
	bridge.length = H2_BRIDGE_LEN
	bridge.width = 3.4
	b._add(h2, bridge)
	var w := Vector3(H2_HINGE.x, top, H2_HINGE.y + 1.2)
	var weight: Node3D = load(ForestMainBuilder.S_OBSTACLE).new()
	weight.name = "Counterweight_H2_Sung"
	weight.position = Vector3(w.x, top, w.z)
	weight.set("kind", 2)
	weight.set("hidden", true)
	weight.set("size", Vector3(1.4, 3.2, 1.4))
	b._add(h2, weight)
	bridge.source = bridge.get_path_to(weight)
	# Biểu tượng "cần Súng" ở mép vực bên này (cạnh mố cầu): bóng Súng mờ xanh lơ + ổ khóa; bắn đối trọng thì tan
	_ok(193.9, 26.6, "gun hint")
	var hint := WeaponHint.new()
	hint.name = "WeaponHint_H2_Sung"
	hint.position = b._p(193.9, 26.6)
	hint.weapon_scene = load("res://assets/models/weapon/gun/gun.tscn")
	hint.model_rotation = Vector3(0, 0, -75)   # Súng nằm nghiêng quay mặt về camera, nòng hơi chếch lên
	hint.model_scale = 2.6
	hint.model_offset = Vector3(-0.7, 0.2, 0)
	b._add(h2, hint)
	hint.source = hint.get_path_to(weight)
	for c in [Vector2(189.0, 25.0), Vector2(193.0, 25.0), Vector2(191.0, 26.0)]:
		_ok(c.x, c.y, "bridge near abutment")
	_ok(186, 27.5, "tower path")
	b._note(186, 30, "H2 – vực ~10 m; bên kia khung cầu kéo + đối trọng (cần Súng)")
	# Tháp canh rỗng góc đông bắc + cửa song sắt ở cửa vòm vách nam
	for c in [Vector2(-3.5, -3.5), Vector2(3.5, -3.5), Vector2(-3.5, 3.5), Vector2(3.5, 3.5), Vector2(0, 5.0)]:
		_ok(H2_TOWER.x + c.x, H2_TOWER.y + c.y, "tower footprint")
	var tw := Watchtower.new()
	tw.name = "Watchtower"
	tw.position = Vector3(H2_TOWER.x, top, H2_TOWER.y)
	tw.height = H2_TOWER.z
	b._add(h2, tw)
	var door := Portcullis.new()
	door.name = "Portcullis_Tower"
	door.position = Vector3(H2_TOWER.x, top, H2_TOWER.y + 4.0 - 0.3)
	door.width = 2.2
	door.height = 3.0
	b._add(h2, door)
	# Trường bắn: bệ gỗ ở mép nam, bia phía bắc
	_ok(H2_STAND.x, H2_STAND.y, "gallery stand")
	_ok(H2_STAND.x, H2_STAND.y + 2.0, "gallery stand steps")
	var gal := ShootingGallery.new()
	gal.name = "ShootingGallery_H2"
	gal.position = b._p(H2_STAND.x, H2_STAND.y)
	var spots := PackedVector3Array()
	var kinds := PackedInt32Array()
	for t in H2_TARGETS:
		_ok(t[0], t[1], "gallery target")
		spots.append(b._p(t[0], t[1]))
		kinds.append(int(t[2]))
	gal.spots = spots
	gal.kinds = kinds
	b._add(h2, gal)
	var rg: Array[NodePath] = [gal.get_path_to(door)]
	gal.reward_gates = rg
	# Sân thượng (không quái): rương vàng + bia đá kể chuyện
	var roof_y := top + H2_TOWER.z
	var chest: Node3D = load(ForestMainBuilder.S_CHEST).new()
	chest.name = "Chest_H2"
	chest.position = Vector3(H2_TOWER.x + 1.6, roof_y, H2_TOWER.y - 1.6)
	chest.set("chest_tier", "gold")
	chest.set("amber", 30)
	chest.set("heal", true)
	chest.set("label_text", "Rương khu ẩn H2 (Súng)")
	b._add(h2, chest)
	var lore := b._area("Lore_Watchtower", ForestMainBuilder.S_HINT, Vector3(4, 3, 4))
	lore.position = Vector3(H2_TOWER.x + 1.4, roof_y + 1.5, H2_TOWER.y + 1.8)
	lore.set("text", "Bia đá «Người canh tháp»: Xưa kia người giữ rừng đứng trên tháp này canh lửa cho Cổ thụ Mẹ. Đêm vầng sáng lạ rơi xuống, ngọn lửa trên tháp tắt và từ đó không ai thắp lại…")
	b._add(h2, lore)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.42, 0.42, 0.45)
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.5, 0.7, 0.9)
	lm.emission_enabled = true
	lm.emission = Color(0.4, 0.7, 1.0)
	lm.emission_energy_multiplier = 0.9
	b._add(lore, b._mesh("Stone", b._box(Vector3(0.9, 1.3, 0.3)), sm, Vector3(0, -0.85, 0)))
	b._add(lore, b._mesh("Rune", b._box(Vector3(0.55, 0.8, 0.04)), lm, Vector3(0, -0.8, 0.15)))
	b._note(194, -14, "H2 – Tháp canh: bắn đối trọng → cầu kéo hạ → trường bắn (bệ gỗ, 12 bia / 25 s) → cửa song sắt mở → dốc trong tháp → sân thượng: rương vàng 30 + bia đá")
