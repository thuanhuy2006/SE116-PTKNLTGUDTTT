class_name ForestV2Gameplay
extends RefCounted

## Quái + câu đố cho map rừng mới (forest_v2) – dùng lại các câu đố / helper của map rừng cũ (ForestMainBuilder).
## ForestV2Builder gọi `build()` sau khi dựng địa hình, cây, nước, cầu.
## Mạch chơi: ① Bìa rừng → ② Bãi hoa ong → Ngã ba (hub) → ③ Thung lũng (3 củ rễ) → lối rễ về Ngã ba
## → cổng rễ bắc mở → ④ Rừng trăng → cầu treo → ⑤ Đấu trường → bãi thợ rèn → Boss.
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
	if warnings > 0:
		push_warning("ForestV2Gameplay: %d vị trí không nằm trên ô đi được (xem cảnh báo ở trên)" % warnings)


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
	# Tổ ong treo dưới tán cụm cây giữa bãi (14, 88) – sóc ném nụ hoa lên đây
	var hive := Node3D.new()
	hive.name = "BeehiveTrap"
	hive.set_script(load("res://components/puzzle/beehive_trap.gd"))
	hive.position = b._p(15.5, 91.5) + Vector3(0, 2.7, 0)
	b._add(g, hive)
	hive.set("target", hive.get_path_to(posts[2]))
	hive.set("ground_drop", 2.7)
	hive.set("item_color", Color(0.4, 0.55, 1.0))
	hive.set("picked_text", "Đã lấy lại nụ hoa!")
	_hive = hive
	# Cổng bụi gai trên lối sang Ngã ba – mở khi giải xong 3 cọc dây leo
	_gate(g, "Gate_NgaBa", 70, 76.5, 10.0, PI / 2, [puzzle])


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
	_enemy(g, ForestMainBuilder.S_RABBIT, 124, 108)
	_enemy(g, ForestMainBuilder.S_RABBIT, 138, 101)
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
	var s1_pts := [[36, 90], [44, 86], [49, 84], [44, 78], [34, 80], [28, 88], [21, 91], [17, 92]]
	for p in s1_pts:
		_ok(p[0], p[1], "squirrel S1")
	_s1 = b._squirrel(g, "Squirrel_S1", s1_pts, null, 1, false)
	_s1.set("intro_text", "Sóc trộm ngắt mất nụ hoa của cọc dây leo số 3 rồi chạy! Đuổi theo – chém lúc nó dừng lại trêu!")
	_s1.set("throw_target", _s1.get_path_to(_hive))
	_s1.set("carry_color", Color(0.4, 0.55, 1.0))
	_s1.set("carry_text", "Sóc ngậm nụ hoa chạy về phía tổ ong ở góc bãi! Bám theo xem nó giấu ở đâu.")
	_s1.set("throw_text", "Sóc nhét nụ hoa vào tổ ong! Chém tổ ong để lấy lại.")
	b._note(42, 96, "S1 · Sóc cướp nụ hoa (1 nhát)")
