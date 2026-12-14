extends RefCounted

## QUẠT PHẢN ĐẠN (12/2026): mọi đạn của quái (group "enemy_projectile" – cầu cát Thằn lằn, gai Mắt Gai, nọc Rắn tro /
## Hổ mang, nọc Ếch, tơ Nhện) có hàm `fan_deflect(from)`. Nhát Quạt / làn gió Quạt quét trúng (Foxy3D.ambush_probe kind
## fan gọi `deflect_near`) → đạn đổi màu trắng xanh, có quầng + vệt gió, chữ "PHẢN!", bay ngược về CHÍNH CON QUÁI đã bắn
## (đã chết thì quái gần nhất). Đạn phản trúng quái: mất `max(sát thương đạn × 3, 15)` + choáng `STUN` s; không còn hại Foxy.

const COLOR := Color(0.7, 0.95, 1.0)
const STUN := 0.8
const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")
const DAMAGE_NUMBERS := preload("res://ui/hud/damage_numbers.gd")


static func deflect_near(tree: SceneTree, center: Vector3, radius: float, from: Vector3) -> int:
	if tree == null:
		return 0
	var n := 0
	for p in tree.get_nodes_in_group("enemy_projectile"):
		var pn := p as Node3D
		if pn == null or not is_instance_valid(pn) or not pn.has_method("fan_deflect") or bool(pn.get("deflected")):
			continue
		var d := pn.global_position - center
		if absf(d.y) > 3.2 or Vector2(d.x, d.z).length() > radius + 0.5:
			continue
		pn.call("fan_deflect", from)
		n += 1
	return n


## Đích bay về: quái đã bắn (còn sống) – không thì quái gần nhất trong 14 m; INF = không có (bay tiếp ra xa Foxy)
static func target_for(tree: SceneTree, shooter: Node, at: Vector3) -> Vector3:
	if shooter != null and is_instance_valid(shooter) and shooter is Node3D and not (shooter.has_method("is_dead") and bool(shooter.call("is_dead"))):
		return (shooter as Node3D).global_position + Vector3.UP * 0.7
	var best := Vector3.INF
	var bd := 14.0
	for e in tree.get_nodes_in_group("enemy"):
		var en := e as Node3D
		if en == null or (en.has_method("is_dead") and bool(en.call("is_dead"))):
			continue
		var d := en.global_position.distance_to(at)
		if d < bd:
			bd = d
			best = en.global_position + Vector3.UP * 0.7
	return best


## Đổi diện mạo đạn khi bị phản: quầng trắng xanh + vệt, chữ PHẢN!, tiếng gió
static func mark(node: Node3D) -> void:
	if node == null or not node.is_inside_tree():
		return
	var parts := node.find_children("*", "MeshInstance3D", true, false)   # lấy trước khi gắn quầng – quầng giữ vật liệu riêng
	node.add_child(SUPPORT_FX.glow_orb(COLOR, 0.2, true))
	for c in parts:
		var mi := c as MeshInstance3D
		if mi.material_override is StandardMaterial3D:
			var m := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			m.albedo_color = COLOR
			m.emission_enabled = true
			m.emission = COLOR
			m.emission_energy_multiplier = 1.5
			mi.material_override = m
	var dn := DAMAGE_NUMBERS.of(node.get_tree())
	if dn:
		dn.call("text", node.global_position + Vector3.UP * 0.6, "PHẢN!", COLOR, 22)
	SUPPORT_FX.burst(node.get_parent(), node.global_position, COLOR, 12, 3.0, 0.18)
	Sfx.play_3d(&"fan_swing", node.global_position, 0.0, 0.05, 1.5)


## Đạn phản trúng: quái (ForestEnemy) trong `radius` quanh `pos` mất `dmg` + choáng
static func hit_enemies(tree: SceneTree, pos: Vector3, radius: float, dmg: float) -> int:
	var n := 0
	for e in tree.get_nodes_in_group("enemy"):
		var en := e as Node3D
		if en == null or not en.has_method("take_hit") or (en.has_method("is_dead") and bool(en.call("is_dead"))):
			continue
		var d := en.global_position + Vector3.UP * 0.5 - pos
		if absf(d.y) > 2.0 or Vector2(d.x, d.z).length() > radius:
			continue
		var dir := Vector3(d.x, 0.0, d.z)
		en.call("take_hit", dmg, dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD)
		if en.has_method("_react_stun") and not bool(en.call("is_dead")):
			en.call("_react_stun", STUN)
		n += 1
	if n > 0:
		SUPPORT_FX.burst(tree.current_scene if tree.current_scene else tree.root, pos, COLOR, 18, 4.0, 0.2)
	return n
