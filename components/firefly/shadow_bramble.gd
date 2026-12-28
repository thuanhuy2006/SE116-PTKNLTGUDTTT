class_name ShadowBramble
extends StaticBody3D

## Gai bóng tối (map Rừng đêm): BỨC TƯỜNG GAI đan nhau cao ~4,8 m (va chạm cao `WALL_H` – không nhảy qua được) chắn ngang lối đi, rãnh thân
## rỉ sáng tím; ngọn nhô khỏi sương. Mesh: `tools/build_bramble.gd`. KHÔNG chém được và KHÔNG nối với đèn nào.
## Luật duy nhất: ánh đèn lồng đã thắp (FireflyLamp.burns, bán kính `burn_radius` > vùng sáng nhìn thấy) với tới hết bề rộng gai
## thì gai cháy tan vĩnh viễn, lối mở. Đom đóm từ đèn bay vào từng khóm rồi khóm đó bén lửa – thấy rõ đèn nào mở cổng nào.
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
const CHARRED := 0.55
const WALL_H := 12.0

const C_GLOW := Color(0.62, 0.22, 0.85)
const C_EMBER := Color(1.0, 0.5, 0.15)
const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")
const SHADER := preload("res://assets/shaders/shadow_bramble.gdshader")
const BRIARS: Array[ArrayMesh] = [
	preload("res://assets/models/forest_night/bramble/briar_a.res"),
	preload("res://assets/models/forest_night/bramble/briar_b.res"),
	preload("res://assets/models/forest_night/bramble/briar_c.res")]

@export var width := 10.0
## Gai cháy xong nhả ra bấy nhiêu Hổ phách, bay về phía Foxy
@export var amber := 0

var is_open := false
var _shape: CollisionShape3D
var _check := 0.0
var _t := 0.0
var _hit := 0.0
var _quiet := 0.0
var _player: Node3D
## Mỗi đoạn: {node, x, wither 0..1, lit, delay, mat, size}
## Đom đóm từ đèn bay vào gai: [{n, t, from, to}]
var _sparks: Array = []
var _spark_mat: StandardMaterial3D
var _after := 0.0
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
	add_to_group("xray_ignore")
	add_to_group("fog_clearer")
	if SaveManager.is_cleared(self):
		_open(false)


func _build() -> void:
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width + 1.6, WALL_H, 1.6)
	_shape.shape = bs
	_shape.position.y = WALL_H * 0.5
	add_child(_shape)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(position.x * 13.0 + position.z * 7.0)) + 3
	var offs := segment_offsets(width)
	var seg_w := width / offs.size()
	for i in offs.size():
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		var mi := MeshInstance3D.new()
		mi.name = "Briar%d" % i
		mi.mesh = BRIARS[(i + rng.randi_range(0, 1)) % BRIARS.size()]
		mi.material_override = mat
		mi.position = Vector3(offs[i], 0, (0.22 if i % 2 == 0 else -0.22))
		mi.rotation.y = (PI if rng.randf() < 0.5 else 0.0) + rng.randf_range(-0.2, 0.2)
		var size := Vector3(seg_w / 2.0 * 1.08, rng.randf_range(0.88, 1.08), 1.0)
		mi.scale = size
		add_child(mi)
		_segs.append({"node": mi, "x": offs[i], "z": mi.position.z, "wither": 0.0, "lit": false, "delay": 0.0, "mat": mat, "size": size})


## Bao nhiêu phần gai đang được đèn soi (0..1)
func covered_ratio() -> float:
	var n := 0
	for s in _segs:
		if s.lit:
			n += 1
	return float(n) / maxf(_segs.size(), 1.0)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_update_sparks(delta)
	if is_open:
		_after = maxf(0.0, _after - delta)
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
		var src: Node3D = null
		for l in lamps:
			if l is FireflyLamp and (l as FireflyLamp).burns(p):
				var dd := p.distance_to((l as Node3D).global_position)
				if dd < best:
					best = dd
					src = l
		var lit := best < INF
		if lit and not s.lit:
			s.delay = best / LIGHT_SPEED
			_send_sparks(src.global_position + Vector3.UP * 1.1, p, s.delay)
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
	node.position.z += float(s.z)
	var e := w * w * (3.0 - 2.0 * w)
	node.scale = (s.size as Vector3) * Vector3(1.0 - 0.08 * e, lerpf(1.0 - 0.06 * near, CHARRED, smoothstep(0.55, 1.0, w)), 1.0 - 0.2 * e)
	var m: ShaderMaterial = s.mat
	m.set_shader_parameter("wither", w)
	m.set_shader_parameter("hit", _hit)
	m.set_shader_parameter("near", near)


## Vài đốm sáng bay từ đèn vào khóm gai, tới nơi thì khóm bén lửa
func _send_sparks(from: Vector3, to: Vector3, time: float) -> void:
	if _spark_mat == null:
		_spark_mat = StandardMaterial3D.new()
		_spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_spark_mat.albedo_texture = FireflySwarm._dot_tex()
		_spark_mat.albedo_color = Color(1.0, 0.85, 0.45)
		_spark_mat.render_priority = 22
	for i in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = FireflyLamp._fly_mesh()
		mi.material_override = _spark_mat
		mi.top_level = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = from
		_sparks.append({"n": mi, "t": -0.12 * i, "k": 1.0 / maxf(time, 0.25), "from": from, "to": to + Vector3(randf_range(-0.7, 0.7), randf_range(0.8, 2.4), 0)})


func _update_sparks(delta: float) -> void:
	for f in _sparks.duplicate():
		f.t += delta * f.k
		var e := clampf(f.t, 0.0, 1.0)
		var mi: MeshInstance3D = f.n
		mi.global_position = (f.from as Vector3).lerp(f.to, e) + Vector3.UP * sin(e * PI) * 1.2
		if f.t >= 1.0:
			mi.queue_free()
			_sparks.erase(f)


## Gai đang cháy đẩy sương ra quanh nó: thấy rõ cổng tan, dù đèn ở cách xa; cháy xong vài giây thì sương khép lại
func fog_clear_points() -> Array[Vector4]:
	var out: Array[Vector4] = []
	var k := _after / 4.0 if is_open else 1.0
	if is_open and _after <= 0.0:
		return out
	for i in range(0, _segs.size(), 2):
		var s := _segs[i]
		var w: float = minf(s.wither * 3.0, 1.0) * k
		if w > 0.02:
			var p := to_global(Vector3(s.x, 0, 0))
			out.append(Vector4(p.x, p.z, 2.8, w))
	return out


func _ember(s: Dictionary, count: int) -> void:
	SUPPORT_FX.burst(get_parent(), (s.node as Node3D).global_position + Vector3.UP * 1.4, C_EMBER, count, 3.5, 0.2)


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
	_after = 4.0 if anim else 0.0
	remove_from_group("tail_hittable")
	_shape.set_deferred("disabled", true)
	for s in _segs:
		var node: Node3D = s.node
		if not anim:
			node.visible = false
			continue
		_ember(s, 14)
		var tw := create_tween()
		tw.tween_property(node, "scale", Vector3(0.9, 0.02, 0.6), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(node.hide)
	if anim:
		Sfx.play_3d(&"plank_creak_break", global_position, 2.0, 0.06, 0.8)
		get_tree().call_group("firefly_guide", "on_step")
		_pay()
	cleared.emit()


## Hổ phách bật ra dọc bụi gai (mỗi viên 1), tự bay về Foxy
func _pay() -> void:
	var root := get_tree().current_scene if get_tree().current_scene else get_parent()
	for i in amber:
		var x := (float(i) + 0.5) / amber * width * 0.7 - width * 0.35
		GameMaterials.spawn(root, to_global(Vector3(x, 1.2, 0.0)), GameMaterials.AMBER, 1, true)
