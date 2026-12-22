class_name ShadowBramble
extends StaticBody3D

## Gai bóng tối (map Rừng đêm): bụi gai đen tím chắn ngang lối đi. KHÔNG chém được và KHÔNG nối với đèn nào.
## Luật duy nhất: VÙNG SÁNG của các đèn lồng đã thắp (FireflyLamp.covers) phủ kín bề rộng gai thì gai tan vĩnh viễn, lối mở.
## Chém / bắn vào gai: không ăn thua – gai rung, dội kêu "cạch", tóe tím và Foxy nói phải dùng ánh sáng (`on_tail_hit`). Không sáng viền
## tương tác. Đèn phải đặt cách gai ≥ 4 m: gần hơn thì một nhát chém vào gai quét trúng cả đèn, người chơi tưởng chém gai để mở.
## Bụi gai chia thành từng đoạn ~`SEGMENT` m dọc trục X cục bộ:
##   - Đoạn nào vào vùng sáng thì run, cháy đen, co thành gốc cháy (sáng lan từ đèn ra: đoạn gần đèn héo trước) – nhìn là
##     biết còn thiếu ánh sáng ở phần nào, không cần dấu hay đường nối.
##   - Còn đoạn chưa được soi thì cả bụi vẫn chắn; đèn bị dập trước khi phủ kín → đoạn đó mọc lại.
##   - Mọi đoạn đều được soi → rụng thành tro, hết va chạm, lưu lại.
## Đàn đom đóm của Foxy lại gần thì gai chỉ run nhẹ (gợi ý "gai sợ ánh sáng").
## Đặt đèn: tâm mọi đoạn phải trong bán kính sáng của ít nhất một đèn – ForestNightGameplay._bramble cảnh báo nếu thiếu.

signal cleared

const SEGMENT := 2.0
## Ánh sáng lan từ đèn tới gai (m/s) và thời gian một đoạn héo / mọc lại (s)
const LIGHT_SPEED := 9.0
const WITHER_TIME := 1.1
const REGROW_TIME := 1.6
## Đoạn đã héo mà cổng chưa mở: còn lại gốc cháy cao chừng này so với lúc sống (vẫn nhìn ra là đang chắn)
const CHARRED := 0.5

const C_THORN := Color(0.17, 0.08, 0.22)
const C_GLOW := Color(0.62, 0.22, 0.85)
const C_CHAR := Color(0.035, 0.03, 0.03)
const C_EMBER := Color(1.0, 0.5, 0.15)
const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")

@export var width := 10.0

var is_open := false
var _shape: CollisionShape3D
var _check := 0.0
var _t := 0.0
var _hit := 0.0
var _quiet := 0.0
var _player: Node3D
## Mỗi đoạn: {node, x, wither 0..1, lit, delay, dark, glow (vật liệu)}
var _segs: Array[Dictionary] = []


## Tâm các đoạn gai theo trục X cục bộ
static func segment_offsets(w: float) -> PackedFloat32Array:
	var n := maxi(1, roundi(w / SEGMENT))
	var out := PackedFloat32Array()
	for i in n:
		out.append((i + 0.5) * w / n - w * 0.5)
	return out


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		return
	add_to_group("tail_hittable")
	add_to_group("no_gun_auto_aim")
	if SaveManager.is_cleared(self):
		_open(false)


func _build() -> void:
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, 3.0, 1.6)
	_shape.shape = bs
	_shape.position.y = 1.5
	add_child(_shape)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(position.x * 13.0 + position.z * 7.0)) + 3
	var offs := segment_offsets(width)
	var seg_w := width / offs.size()
	for x0 in offs:
		var seg := Node3D.new()
		seg.position.x = x0
		add_child(seg)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = C_THORN
		dark.roughness = 0.8
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = C_GLOW
		for i in 4:
			var h := rng.randf_range(1.6, 2.9)
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = rng.randf_range(0.2, 0.34)
			cone.height = h
			cone.radial_segments = 5
			cone.rings = 1
			var mi := MeshInstance3D.new()
			mi.mesh = cone
			mi.material_override = dark if i > 0 else glow
			mi.position = Vector3(lerpf(-0.5, 0.5, (i + rng.randf()) / 4.0) * seg_w, h * 0.45, rng.randf_range(-0.6, 0.6))
			mi.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))
			seg.add_child(mi)
		for k in 2:   # thân dây gai bò ngang
			var vine := CylinderMesh.new()
			vine.top_radius = 0.16
			vine.bottom_radius = 0.16
			vine.height = seg_w + 0.1
			vine.radial_segments = 6
			vine.rings = 1
			var v := MeshInstance3D.new()
			v.mesh = vine
			v.material_override = dark
			v.rotation = Vector3(0, 0, PI * 0.5)
			v.position = Vector3(0, 0.35 + k * 0.7, -0.2 + k * 0.4)
			seg.add_child(v)
		MeshMerge.merge(seg)
		_segs.append({"node": seg, "x": x0, "wither": 0.0, "lit": false, "delay": 0.0, "dark": dark, "glow": glow})


## Bao nhiêu phần gai đang được đèn soi (0..1)
func covered_ratio() -> float:
	var n := 0
	for s in _segs:
		if s.lit:
			n += 1
	return float(n) / maxf(_segs.size(), 1.0)


func _process(delta: float) -> void:
	if is_open or Engine.is_editor_hint():
		return
	_t += delta
	_hit = maxf(0.0, _hit - delta * 3.0)
	_quiet = maxf(0.0, _quiet - delta)
	_check -= delta
	if _check <= 0.0:
		_check = 0.2
		_scan_lamps()
	var near := _swarm_near()
	var done := true
	for i in _segs.size():
		var s := _segs[i]
		if s.lit:
			s.delay = maxf(0.0, s.delay - delta)
			if s.delay <= 0.0:
				var was: float = s.wither
				s.wither = minf(1.0, was + delta / WITHER_TIME)
				if was <= 0.0:
					_ember(s, 10)
		else:
			s.wither = maxf(0.0, s.wither - delta / REGROW_TIME)
		if s.wither < 1.0:
			done = false
		_pose(s, i, near)
	if done and not _segs.is_empty():
		SaveManager.mark_cleared(self)
		_open(true)


## Đoạn nào nằm trong vùng sáng của đèn đã thắp
func _scan_lamps() -> void:
	var lamps := get_tree().get_nodes_in_group("firefly_light")
	for s in _segs:
		var p: Vector3 = (s.node as Node3D).global_position
		var best := INF
		for l in lamps:
			if l is FireflyLamp and (l as FireflyLamp).covers(p):
				best = minf(best, p.distance_to((l as Node3D).global_position))
		var lit := best < INF
		if lit and not s.lit:
			s.delay = best / LIGHT_SPEED
		s.lit = lit


## 0..1: đàn đom đóm của Foxy đang ở sát gai
func _swarm_near() -> float:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var swarm := get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm
	if _player == null or swarm == null or not swarm.is_lit():
		return 0.0
	var lp := to_local(_player.global_position)
	var d := Vector2(maxf(absf(lp.x) - width * 0.5, 0.0), lp.z).length()
	return clampf(1.0 - (d - 1.0) / swarm.radius(), 0.0, 1.0)


func _pose(s: Dictionary, i: int, near: float) -> void:
	var w: float = s.wither
	var burn := sin(w * PI)                    # đang cháy dở: run mạnh, than hồng
	var shake := 0.05 * near * (1.0 - w) + 0.09 * burn + 0.07 * _hit
	var node: Node3D = s.node
	node.position = Vector3(s.x + sin(_t * 41.0 + i * 1.9) * shake, 0, cos(_t * 37.0 + i) * shake)
	var e := w * w * (3.0 - 2.0 * w)
	node.scale = Vector3(1.0 - 0.12 * e, lerpf(1.0 - 0.08 * near, CHARRED, e), 1.0 - 0.3 * e)
	(s.dark as StandardMaterial3D).albedo_color = C_THORN.lerp(C_CHAR, e)
	(s.glow as StandardMaterial3D).albedo_color = C_GLOW.lerp(C_EMBER, minf(w * 3.0, 1.0)).lerp(C_CHAR, smoothstep(0.6, 1.0, w))


func _ember(s: Dictionary, count: int) -> void:
	SUPPORT_FX.burst(get_parent(), (s.node as Node3D).global_position + Vector3.UP * 0.9, C_EMBER, count, 3.0, 0.16)


## Không phải vật tương tác bằng chém: không sáng viền, không hút nhắm
func can_highlight() -> bool:
	return false


## Chém vào gai: dội lại, nói rõ phải dùng ánh sáng
func on_tail_hit(from: Vector3, _from_echo := false) -> void:
	if is_open or _quiet > 0.0:
		return
	_quiet = 0.35
	_hit = 1.0
	var lp := to_local(from)
	var at := to_global(Vector3(clampf(lp.x, -width * 0.5, width * 0.5), 1.0, 0.9 * signf(lp.z)))
	SUPPORT_FX.burst(get_parent(), at, C_GLOW, 8, 3.0, 0.14)
	Sfx.play_3d(&"weapon_block", at, -2.0, 0.05, 0.7)
	get_tree().call_group("hud", "show_hint", "Chém không đứt! Gai này chỉ sợ ánh sáng – thắp đèn lên.")


func _open(anim: bool) -> void:
	is_open = true
	remove_from_group("tail_hittable")
	_shape.set_deferred("disabled", true)
	for s in _segs:
		var node: Node3D = s.node
		if not anim:
			node.visible = false
			continue
		_ember(s, 14)
		var tw := create_tween()
		tw.tween_property(node, "scale", Vector3(0.9, 0.02, 0.6), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(node.hide)
	if anim:
		Sfx.play_3d(&"plank_creak_break", global_position, 2.0, 0.06, 0.8)
		get_tree().call_group("firefly_guide", "on_step")
	cleared.emit()
