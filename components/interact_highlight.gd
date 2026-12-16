class_name InteractHighlight
extends Node

## Đánh dấu vật tương tác được (group `tail_hittable`, hoặc `highlightable` cho vật tương tác không cần chém)
## (12/2026 – góp ý playtest: viền xanh lơ trông như lỗi hiển thị, hình thoi lạc quẻ với phong cách game):
##   - Ở xa (trong `ambient_radius`): ĐỐM SÁNG CỦA SYLPH – vài đốm sáng màu theo map bay vòng quanh vật, kéo vệt sáng
##     mờ (Rừng tím nhiễm, Sa mạc vàng cam, Đầm lầy xanh ngọc, Núi đỏ cam) → biết "chỗ này làm được gì đó".
##   - Lại gần (trong `radius`): đốm sáng thu thành vòng nhỏ trên đầu vật + huy hiệu tròn viền màu map có ICON VŨ KHÍ
##     cần dùng (Kiếm / Quạt / Súng / Búa). Chưa có vũ khí đó → icon mờ xám + ổ khóa ("quay lại sau").
##   - Vật cần SÚNG thường ở xa / bên kia vực (đối trọng cầu kéo, chuông xích…) → huy hiệu hiện từ `ranged_radius`.
## Gắn làm con của Foxy (Foxy3D tự thêm trong `_ready`). Cứ `scan_interval` giây quét vật quanh Foxy.
## Vật có thể khai báo:
##   - `can_highlight() -> bool`: false thì không đánh dấu (đã chém đứt, đã mở, gai sắt không chém được…)
##   - `highlight_point(from) -> Vector3`: điểm đo khoảng cách (vật dài / treo cao)
##   - `highlight_root() -> Node`: chỉ tính phần hình này khi đặt đốm sáng
##   - `interact_weapon() -> StringName`: vũ khí cần dùng (&"Sword" / &"Fan" / &"Gun" / &"Hammer"; &"" = không cần)
##     Không khai báo thì đoán: biến `required_weapon` / `weapon`, WeaponObstacle.kind, group `wind_pushable` (Quạt),
##     chỉ trong `gun_target` (Súng); còn lại = mọi vũ khí (không hiện icon).
##   - `show_ambient() -> bool`: false thì không hiện đốm sáng ở xa (chỉ hiện khi lại gần)
## Không có `can_highlight()` thì tự đoán theo biến thường gặp: `_done`, `is_cut`, `is_open` = true → bỏ qua.
## Bỏ qua quái, sóc. Đốm sáng / huy hiệu vẽ đè (không bị cây che).

## Vật dài có `highlight_point` (mành dây leo, thước nước) có thể vươn xa gốc node từng này mét
const FAR_MARGIN := 16.0
const ICONS := {
	&"Sword": "res://assets/ui/icon-sword.svg",
	&"Fan": "res://assets/ui/icon-fan.svg",
	&"Gun": "res://assets/ui/icon-gun.svg",
	&"Hammer": "res://assets/ui/icon-hammer.svg",
}
## Từ map nào (thứ tự map) thì chắc chắn đã có vũ khí – đang ở map đó trở đi coi như đã có (cờ SaveManager có thể chưa
## đặt: Búa chưa có cờ lưu riêng vì boss Đầm lầy chưa làm, vào map Núi là đã cầm Búa)
const NAMES_OK := [&"Sword", &"Fan", &"Gun", &"Hammer"]
const WEAPON_MAP_ORDER := {&"Sword": 0, &"Fan": 1, &"Gun": 2, &"Hammer": 3}
const MAP_ORDER := {"forest": 0, "desert": 1, "swamp": 2, "mountain": 3}
## Màu đốm sáng theo map
const MAP_COLORS := {
	"forest": Color(0.85, 0.45, 1.0),
	"desert": Color(1.0, 0.68, 0.22),
	"swamp": Color(0.3, 0.95, 0.82),
	"mountain": Color(1.0, 0.45, 0.2),
}
const DEFAULT_COLOR := Color(1.0, 0.82, 0.32)

const GLOW_SHADER := """
shader_type spatial;
render_mode blend_mix, unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 col : source_color = vec4(1.0);
uniform float core = 0.2;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float halo = exp(-d * d * 7.0);
	float c = smoothstep(core, core * 0.4, d);
	ALBEDO = mix(col.rgb, vec3(1.0), c);
	ALPHA = clamp(halo * 0.85 + c, 0.0, 1.0) * col.a;
}
"""

@export var radius := 3.5
@export var max_height_diff := 4.0
@export var scan_interval := 0.15
@export var fade_speed := 5.0
## Tầm hiện đốm sáng ở xa (m) – 0 = tắt
@export var ambient_radius := 22.0
## Tầm hiện huy hiệu cho vật cần Súng (bắn từ xa, thường không tới gần được)
@export var ranged_radius := 16.0
## Số vật tối đa hiện đốm sáng ở xa cùng lúc (gần nhất trước – giữ nhẹ cho Web / Mobile)
@export var max_ambient := 8
@export var motes_per_item := 3
## Vật cách nhau dưới chừng này (m) gộp thành một cụm khi ở xa: cả cụm chỉ một vòng đốm sáng (12/2026 – chống rối mắt)
@export var cluster_dist := 5.0
## Foxy đang đứng cạnh một vật (hiện huy hiệu) → đốm sáng các vật khác mờ còn chừng này
@export var focus_dim := 0.3
## Màu đốm sáng (để trống = theo map)
@export var marker_color := Color(0, 0, 0, 0)

## node → { "s": độ hiện huy hiệu gần, "a": độ hiện đốm sáng, "on": trong tầm huy hiệu, "melee": trong tầm chém,
##          "amb": trong tầm xa, "m": Node3D đốm sáng, "g": hình dạng vật {c, r, top}, "w": vũ khí cần }
var _items := {}
var _scan_t := 0.0
var _player: Node3D
var _t := 0.0
var _color := DEFAULT_COLOR

static var _tex_lock: Texture2D
static var _icon_cache := {}
static var _badge_cache := {}
static var _glow_shader: Shader
static var _mat_cache := {}


func _ready() -> void:
	_player = get_parent() as Node3D
	_color = marker_color if marker_color.a > 0.0 else _map_color()


func _map_color() -> Color:
	var cs := get_tree().current_scene if is_inside_tree() else null
	if cs != null:
		for key in MAP_COLORS:
			if cs.scene_file_path.contains("/levels/%s/" % key):
				return MAP_COLORS[key]
	return DEFAULT_COLOR


func _exit_tree() -> void:
	for n in _items.keys():
		_free_marker(_items[n])
	_items.clear()


func _process(delta: float) -> void:
	if not is_instance_valid(_player):
		return
	_t += delta
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = scan_interval
		_scan()
	for n in _items.keys():
		var it: Dictionary = _items[n]
		if not is_instance_valid(n):
			_free_marker(it)
			_items.erase(n)
			continue
		it.s = move_toward(it.s, 1.0 if it.on else 0.0, fade_speed * delta)
		it.a = move_toward(it.a, 1.0 if (it.amb or it.on) else 0.0, delta * 2.5)
		# độ hiện của đốm sáng: thành viên cụm (không phải đại diện) tắt, đang tập trung vật khác thì mờ bớt
		var mk_t := 1.0
		if it.hide and not it.on:
			mk_t = 0.0
		elif it.dim:
			mk_t = focus_dim
		it.mk = move_toward(it.mk, mk_t, delta * 2.5)
		_update_marker(n, it)
		if it.s <= 0.0 and not it.on and it.a <= 0.0 and not it.amb:
			_free_marker(it)
			_items.erase(n)


func _scan() -> void:
	if not is_instance_valid(_player):
		return
	if is_inside_tree() and get_tree().current_scene != null and marker_color.a <= 0.0:
		_color = _map_color()
	var from := _player.global_position
	for n in _items.keys():
		if not is_instance_valid(n):
			continue
		_items[n].on = false
		_items[n].melee = false
		_items[n].amb = false
	var amb_list: Array = []
	var all: Array = get_tree().get_nodes_in_group("tail_hittable") + get_tree().get_nodes_in_group("highlightable")
	var far := maxf(maxf(ambient_radius, radius), ranged_radius) + FAR_MARGIN
	var far2 := far * far
	for n in all:
		# vật ở xa hẳn: loại ngay bằng 1 phép đo (map có ~70 vật, đa số ở xa – 12/2026: lượt quét 1,2 ms trên điện thoại)
		if is_instance_valid(n) and n is Node3D and (n as Node3D).global_position.distance_squared_to(from) > far2:
			continue
		var w := interact_weapon_of(n)
		# vật to (tảng đá, cột…): tính tầm từ MÉP khối hình chứ không phải tâm
		var extra: float = float(_items[n].g.r) * 0.6 if _items.has(n) else 0.0
		var melee := _eligible(n, from, radius + extra)
		var near := melee or (w == &"Gun" and _eligible(n, from, ranged_radius, max_height_diff * 2.5))
		var amb := ambient_radius > 0.0 and _ambient_ok(n) and _eligible(n, from, ambient_radius, max_height_diff * 2.5)
		if not near and not amb:
			continue
		if not _items.has(n):
			_items[n] = {"s": 0.0, "a": 0.0, "on": false, "melee": false, "amb": false, "m": null, "g": _geometry(n), "w": w,
				"hide": false, "dim": false, "mk": 1.0, "cc": Vector3.INF, "cr": 0.0}
		_items[n].on = near
		_items[n].melee = melee
		if amb and not near:
			amb_list.append([(n as Node3D).global_position.distance_squared_to(from), n])
		elif amb:
			_items[n].amb = true
	amb_list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for i in mini(amb_list.size(), max_ambient):
		_items[amb_list[i][1]].amb = true
	_cluster()


## Gộp cụm (vật ở xa cách nhau < `cluster_dist`): vật gần Foxy nhất làm đại diện – đốm sáng bay quanh cả cụm, vật còn
## lại tắt đốm sáng tới khi Foxy lại gần (huy hiệu riêng từng vật). Có vật đang hiện huy hiệu → các vật khác mờ bớt.
func _cluster() -> void:
	var from := _player.global_position
	var any_near := false
	var far: Array = []
	for n in _items.keys():
		if not is_instance_valid(n):
			continue
		var it: Dictionary = _items[n]
		it.hide = false
		it.cc = Vector3.INF
		if it.on:
			any_near = true
		elif it.amb:
			far.append([(n as Node3D).global_position.distance_squared_to(from), n])
	for n in _items.keys():
		if is_instance_valid(n):
			_items[n].dim = any_near and not _items[n].on
	far.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var leaders: Array = []   # [node, [tâm các vật trong cụm]]
	for e in far:
		var n: Node3D = e[1]
		var c := n.global_position + (_items[n].g.c as Vector3)
		var joined := false
		for L in leaders:
			var lc: Vector3 = L[1][0]
			if Vector2(c.x - lc.x, c.z - lc.z).length() <= cluster_dist:
				(L[1] as Array).append(c)
				_items[n].hide = true
				joined = true
				break
		if not joined:
			leaders.append([n, [c]])
	for L in leaders:
		var pts: Array = L[1]
		if pts.size() < 2:
			continue
		var sum := Vector3.ZERO
		for p in pts:
			sum += p
		var cc := sum / float(pts.size())
		var cr := float(_items[L[0]].g.r)
		for p in pts:
			cr = maxf(cr, Vector2(p.x - cc.x, p.z - cc.z).length() + 0.8)
		_items[L[0]].cc = cc
		_items[L[0]].cr = minf(cr, cluster_dist)


## Đốm sáng ở xa: chỉ cho vật có script riêng (bỏ bia trò bắn bia, mảnh lẻ…) và không tự tắt bằng show_ambient()
func _ambient_ok(n: Variant) -> bool:
	if not is_instance_valid(n) or not (n is Node):
		return false
	var sc: Script = (n as Node).get_script()
	if sc == null or sc.resource_path == "":
		return false
	return not ((n as Node).has_method("show_ambient") and not bool((n as Node).call("show_ambient")))


func _eligible(n: Variant, from: Vector3, r := -1.0, dy := -1.0) -> bool:
	if not is_instance_valid(n) or not (n is Node3D):
		return false
	var node := n as Node3D
	if node.is_queued_for_deletion() or node == _player or not node.is_visible_in_tree():
		return false
	# rương có hiệu ứng riêng (nắp "thở" + ánh vàng từ khe – TreasureChest) → không cần đốm sáng
	if node.is_in_group("enemy") or node.is_in_group("squirrel") or node.is_in_group("chest") or _is_enemy_thing(node):
		return false
	if node.has_method("can_highlight"):
		if not bool(node.call("can_highlight")):
			return false
	else:
		for prop in ["_done", "is_cut", "is_open"]:
			if node.get(prop) == true:
				return false
	var p: Vector3 = node.call("highlight_point", from) if node.has_method("highlight_point") else node.global_position
	if absf(p.y - from.y) > (max_height_diff if dy < 0.0 else dy):
		return false
	return Vector2(p.x - from.x, p.z - from.z).length() <= (radius if r < 0.0 else r)


## Vật do quái / boss tạo ra (cột đá của Kẻ gọi cột, cầu ánh dương, trụ hồi máu, hoa hạt giống của boss…): là đòn
## đánh của quái chứ không phải câu đố → không hiện đốm sáng / huy hiệu (12/2026 – góp ý playtest)
static var _enemy_thing_cache := {}

static func _is_enemy_thing(node: Node) -> bool:
	var sc: Script = node.get_script()
	if sc != null:
		var key := sc.get_instance_id()
		if not _enemy_thing_cache.has(key):
			var hit := false
			var cur: Script = sc
			while cur != null and not hit:
				var rp := cur.resource_path
				hit = rp.begins_with("res://entities/enemies/") or rp.begins_with("res://entities/bosses/")
				cur = cur.get_base_script()
			_enemy_thing_cache[key] = hit
		if _enemy_thing_cache[key]:
			return true
	var caller: Variant = node.get("caller")
	if caller is Node and is_instance_valid(caller) and ((caller as Node).is_in_group("enemy") or (caller as Node).is_in_group("boss")):
		return true
	var p := node.get_parent()
	for i in 4:
		if p == null:
			break
		if p.is_in_group("enemy") or p.is_in_group("boss"):
			return true
		p = p.get_parent()
	return false


# ------------------------------------------------------------------ vũ khí cần dùng

## Vũ khí cần để tương tác với `n` (&"" = không cần vũ khí)
static func interact_weapon_of(n: Variant) -> StringName:
	if not is_instance_valid(n) or not (n is Node):
		return &""
	var node := n as Node
	if node.has_method("interact_weapon"):
		return StringName(node.call("interact_weapon"))
	var rw: Variant = node.get("required_weapon")
	if rw is StringName or rw is String:
		return StringName(rw)
	var wv: Variant = node.get("weapon")
	if (wv is StringName or wv is String) and NAMES_OK.has(StringName(wv)):
		return StringName(wv)
	if node is WeaponObstacle:
		match int(node.get("kind")):
			WeaponObstacle.Kind.BOULDER:
				return &"Hammer"
			WeaponObstacle.Kind.LEAF_PILE:
				return &"Fan"
			WeaponObstacle.Kind.EYE_SWITCH:
				return &"Gun"
	if node.is_in_group("wind_pushable"):
		return &"Fan"
	if node.is_in_group("gun_target") and not node.is_in_group("tail_hittable"):
		return &"Gun"
	# vật nhận đòn của mọi vũ khí (rương, chuông, cần gạt…) → không hiện icon vũ khí (chỉ đốm sáng). Icon vũ khí luôn
	# có nghĩa "chỉ vũ khí này mới tác dụng" (WeaponGate)
	return &""


## Foxy đã có vũ khí `w` chưa (Kiếm luôn có; Chế độ Vô Tận dùng allowed_weapons; còn lại theo cờ lưu / map đang chơi)
func has_weapon(w: StringName) -> bool:
	if w == &"" or w == &"Sword":
		return true
	if is_instance_valid(_player):
		var allowed: Variant = _player.get("allowed_weapons")
		if allowed is Array and not (allowed as Array).is_empty():
			return (allowed as Array).has(w)
	# 12/2026: theo cờ đã nhận vũ khí (cùng luật đổi vũ khí của Foxy – WeaponSkills)
	if not WeaponSkills.enforced():
		return true
	return WeaponSkills.has_weapon(w)


# ------------------------------------------------------------------ đốm sáng + huy hiệu

## Hình dạng vật (tính một lần lúc bắt đầu đánh dấu): tâm khối hình (so với gốc vật), bán kính vòng bay, độ cao đỉnh
func _geometry(n: Variant) -> Dictionary:
	var node := n as Node3D
	var root: Node = node
	if node.has_method("highlight_root"):
		var hr: Variant = node.call("highlight_root")
		if hr is Node and is_instance_valid(hr):
			root = hr
	# khối hình = gộp AABB các mesh đang hiện; không có mesh nào mới dùng hộp va chạm (cột chống nhảy, vùng cảm biến
	# cao hơn vật nhiều – dùng chúng thì đốm sáng / huy hiệu treo lơ lửng ngoài khung hình)
	var box := AABB()
	var has_box := false
	var col_box := AABB()
	var has_col := false
	var stack: Array[Node] = [root]
	var count := 0
	while not stack.is_empty() and count < 400:
		var c: Node = stack.pop_back()
		count += 1
		for k in c.get_children():
			stack.append(k)
		# bỏ mesh hiệu ứng (quy ước tên "Halo_…": vòng phong ấn, quầng sáng, tia…)
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null and (c as MeshInstance3D).is_visible_in_tree() \
				and not String(c.name).begins_with("Halo_"):
			var ab := (c as MeshInstance3D).global_transform * (c as MeshInstance3D).get_aabb()
			box = ab if not has_box else box.merge(ab)
			has_box = true
		elif c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			var sz: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
			var cb := (c as CollisionShape3D).global_transform * AABB(-sz * 0.5, sz)
			col_box = cb if not has_col else col_box.merge(cb)
			has_col = true
	if not has_box and has_col:
		box = col_box
		has_box = true
	var base := node.global_position
	if not has_box:
		return {"c": Vector3.ZERO, "r": 1.2, "top": 1.6}
	var ctr := box.get_center()
	return {"c": Vector3(ctr.x - base.x, 0.0, ctr.z - base.z),
		"r": clampf(maxf(box.size.x, box.size.z) * 0.45, 1.0, 3.2),
		"top": clampf(box.end.y - base.y, 0.6, 8.0)}


func _make_marker(it: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "InteractMarker"
	root.top_level = true
	add_child(root)
	var motes := Node3D.new()
	motes.name = "Motes"
	root.add_child(motes)
	var mat := _glow_mat(_color)
	var trail_mat := _glow_mat(Color(_color.r, _color.g, _color.b, 0.6))
	for i in motes_per_item:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.6, 1.6)
		q.mesh = qm
		q.material_override = mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		motes.add_child(q)
		var tr := CPUParticles3D.new()
		tr.name = "Trail"
		tr.local_coords = false
		tr.amount = 14
		tr.lifetime = 0.6
		var tq := QuadMesh.new()
		tq.size = Vector2(0.7, 0.7)
		tq.material = trail_mat
		tr.mesh = tq
		tr.gravity = Vector3(0, 0.3, 0)
		tr.initial_velocity_min = 0.0
		tr.initial_velocity_max = 0.1
		tr.scale_amount_min = 0.5
		tr.scale_amount_max = 1.0
		var curve := Curve.new()
		curve.add_point(Vector2(0, 1))
		curve.add_point(Vector2(1, 0))
		tr.scale_amount_curve = curve
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.add_child(tr)
	var badge := Node3D.new()
	badge.name = "Badge"
	root.add_child(badge)
	var w: StringName = it.w
	if ICONS.has(w):
		var bg := _sprite(_badge_tex(_color), 0.0095, 2)
		bg.name = "Bg"
		badge.add_child(bg)
		var icon := _sprite(_icon(w), 0.0078, 3)
		icon.name = "Icon"
		badge.add_child(icon)
		if not has_weapon(w):
			icon.modulate = Color(0.55, 0.55, 0.55, 0.8)
			_ensure_lock()
			var lock := _sprite(_tex_lock, 0.0085, 4)
			lock.name = "Lock"
			lock.position = Vector3(0.4, -0.34, 0.0)
			badge.add_child(lock)
	return root


func _sprite(tex: Texture2D, px: float, prio: int) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = px
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.shaded = false
	s.double_sided = true
	s.render_priority = prio
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	return s


func _update_marker(n: Node3D, it: Dictionary) -> void:
	var vis_a: float = maxf(it.a, it.s)
	if vis_a <= 0.001:
		if it.m != null and is_instance_valid(it.m):
			(it.m as Node3D).visible = false
		return
	if it.m == null or not is_instance_valid(it.m):
		it.m = _make_marker(it)
	var m := it.m as Node3D
	m.visible = true
	m.global_position = Vector3.ZERO
	var g: Dictionary = it.g
	var base := n.global_position
	var ctr: Vector3 = base + (g.c as Vector3)
	# đại diện cụm: đốm sáng bay quanh cả cụm (ở xa), lại gần thì thu về vật của mình
	var orbit_c := ctr
	var orbit_r := float(g.r)
	if it.cc != Vector3.INF:
		orbit_c = Vector3(it.cc.x, ctr.y, it.cc.z)
		orbit_r = float(it.cr)
	# vật có tia sáng / cột lửa cao (lò gió nguồn, gương trời, trụ phát tia…) → giới hạn độ cao để huy hiệu không ra
	# ngoài khung hình khi Foxy đứng sát
	var top: float = base.y + minf(float(g.top), 3.6)
	var s: float = ease(float(it.s), 0.6)
	var motes := m.get_node("Motes") as Node3D
	var cnt := motes.get_child_count()
	var seed_off := float(n.get_instance_id() % 17)
	var k := ease(vis_a, 0.5) * float(it.mk)
	for i in cnt:
		var q := motes.get_child(i) as Node3D
		var ph := _t * lerpf(0.7, 1.5, s) + i * TAU / cnt + seed_off
		var oc := orbit_c.lerp(ctr, s)
		var rad: float = lerpf(orbit_r, float(g.r) * 0.55, s) + sin(_t * 1.3 + i + seed_off) * 0.25
		var y_far: float = lerpf(base.y + 0.6, top, 0.5 + 0.5 * sin(_t * 0.8 + i * 1.7 + seed_off))
		var y: float = lerpf(y_far, top + 0.4, s) + sin(_t * 3.0 + i) * 0.15
		q.global_position = Vector3(oc.x + cos(ph) * rad, y, oc.z + sin(ph) * rad)
		q.scale = Vector3.ONE * maxf(k, 0.001)
		var tr := q.get_node_or_null("Trail") as CPUParticles3D
		if tr != null:
			tr.emitting = k > 0.5
	var badge := m.get_node("Badge") as Node3D
	badge.visible = s > 0.01 and badge.get_child_count() > 0
	if badge.visible:
		var bob := sin(_t * 2.6 + seed_off) * 0.1
		var bp := Vector3(ctr.x, top + 1.5 + bob, ctr.z)
		if it.w == &"Gun" and not it.melee and is_instance_valid(_player):
			# vật bắn từ xa (bên kia vực): huy hiệu ngang tầm vật, lệch về phía Foxy → luôn nằm trong khung hình
			var to_p := _player.global_position - ctr
			to_p.y = 0.0
			bp = Vector3(ctr.x, base.y + minf(float(g.top), 3.6) * 0.5 + 0.8 + bob, ctr.z) + to_p.normalized() * minf(4.5, to_p.length() * 0.4)
		badge.global_position = bp
		badge.scale = Vector3.ONE * (0.6 + 0.4 * s)
		var locked := not has_weapon(it.w)
		for c in badge.get_children():
			var sp := c as Sprite3D
			sp.modulate.a = s * (0.8 if (sp.name == "Icon" and locked) else 1.0)


func _free_marker(it: Dictionary) -> void:
	if it.has("m") and it.m != null and is_instance_valid(it.m):
		(it.m as Node).queue_free()
	it.m = null


static func warm_materials() -> Array[Material]:
	return [_glow_mat(DEFAULT_COLOR)]


static func _glow_mat(c: Color) -> ShaderMaterial:
	var key := c.to_html()
	if _mat_cache.has(key):
		return _mat_cache[key]
	if _glow_shader == null:
		_glow_shader = Shader.new()
		_glow_shader.code = GLOW_SHADER
	var m := ShaderMaterial.new()
	m.shader = _glow_shader
	m.set_shader_parameter("col", c)
	_mat_cache[key] = m
	return m


static func _icon(w: StringName) -> Texture2D:
	if _icon_cache.has(w):
		return _icon_cache[w]
	var t: Texture2D = null
	var path: String = ICONS.get(w, "")
	if path != "" and ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_icon_cache[w] = t
	return t


## Nền huy hiệu: tròn tối, viền màu map (vẽ bằng code, lưu theo màu)
static func _badge_tex(col: Color) -> Texture2D:
	var key := col.to_html()
	if _badge_cache.has(key):
		return _badge_cache[key]
	var b := 128
	var bi := Image.create(b, b, false, Image.FORMAT_RGBA8)
	var bc := b * 0.5
	var ring := col.lerp(Color(1, 1, 1), 0.25)
	for y in b:
		for x in b:
			var r := Vector2(x + 0.5 - bc, y + 0.5 - bc).length() / bc
			var px := Color(0, 0, 0, 0)
			if r <= 0.78:
				px = Color(0.11, 0.09, 0.15, 0.9)
			elif r <= 0.9:
				px = Color(ring.r, ring.g, ring.b, 1.0)
			elif r <= 1.0:
				px = Color(col.r, col.g, col.b, (1.0 - r) / 0.1 * 0.6)
			bi.set_pixel(x, y, px)
	bi.generate_mipmaps()
	var t := ImageTexture.create_from_image(bi)
	_badge_cache[key] = t
	return t


## Ổ khóa: thân chữ nhật + quai (vẽ bằng code một lần)
static func _ensure_lock() -> void:
	if _tex_lock != null:
		return
	var l := 64
	var li := Image.create(l, l, false, Image.FORMAT_RGBA8)
	for y in l:
		for x in l:
			var fx := x + 0.5
			var fy := y + 0.5
			var px2 := Color(0, 0, 0, 0)
			var body := fx > 14 and fx < 50 and fy > 28 and fy < 58
			var ring_d := Vector2(fx - 32, fy - 28).length()
			var shackle := fy < 30 and ring_d > 10 and ring_d < 16
			var outline := (fx > 11 and fx < 53 and fy > 25 and fy < 61) or (fy < 31 and ring_d > 7 and ring_d < 19)
			if body:
				px2 = Color(1.0, 0.78, 0.25)
				if Vector2(fx - 32, fy - 40).length() < 4.0 or (absf(fx - 32) < 2.0 and fy > 40 and fy < 50):
					px2 = Color(0.25, 0.16, 0.05)
			elif shackle:
				px2 = Color(0.85, 0.85, 0.88)
			elif outline:
				px2 = Color(0.08, 0.05, 0.02)
			li.set_pixel(x, y, px2)
	li.generate_mipmaps()
	_tex_lock = ImageTexture.create_from_image(li)


## Vật tương tác bằng chém (group `tail_hittable`) đang trong tầm gần – cho hỗ trợ nhắm khi chém (Foxy3D).
## Trả về [[node, điểm nhắm], ...]
func aim_candidates() -> Array:
	var out: Array = []
	var from := _player.global_position if is_instance_valid(_player) else Vector3.ZERO
	for n in _items.keys():
		if not is_instance_valid(n):
			continue
		var it: Dictionary = _items[n]
		if it.on and (n is Node) and (n as Node).is_in_group("tail_hittable"):
			var p: Vector3 = n.call("highlight_point", from) if n.has_method("highlight_point") else (n as Node3D).global_position
			out.append([n, p])
	return out
