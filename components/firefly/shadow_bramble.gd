class_name ShadowBramble
extends StaticBody3D

## Gai bóng tối (map Rừng đêm): bụi gai đen tím chắn ngang lối đi trong sương. KHÔNG chém được – chỉ co rút vĩnh viễn khi
## nằm trong vùng sáng của ĐÈN LỒNG đã thắp (FireflyLamp). Đàn đom đóm của Foxy lại gần thì gai run rẩy, co nhẹ
## (gợi ý "gai sợ ánh sáng – cần ánh sáng mạnh hơn") nhưng không mở.
## `lamps`: nếu có, cần MỌI đèn trong danh sách đã thắp (câu đố nhiều đèn); để trống thì bất kỳ đèn đã thắp nào
## soi tới tâm bụi gai là mở. Bụi gai chạy theo trục X cục bộ, dài `width` m.
## NHÌN LÀ BIẾT CẦN BAO NHIÊU ĐÈN (không cần chữ): trên bụi gai có một "ấn" tròn cho mỗi đèn trong `lamps` – tím mờ
## khi đèn chưa thắp, vàng khi đã thắp. Từ mỗi ấn có một dòng đốm sáng chảy tới đèn của nó (tím: chảy từ gai về phía
## đèn – "đi tới đây"; vàng: chảy từ đèn về gai). Ấn và dòng đốm thấy xuyên sương, hiện khi Foxy ở gần gai hoặc đèn.

signal cleared

@export var width := 10.0
@export var lamps: Array[NodePath] = []

var is_open := false
var _visual: Node3D
var _shape: CollisionShape3D
var _check := 0.0
var _t := 0.0
var _player: Node3D
var _shiver := 0.0
var _lamp_nodes: Array[Node3D] = []
var _seals: Array[MeshInstance3D] = []
var _seal_mats: Array[StandardMaterial3D] = []
var _streams: Array = []          # mỗi đèn: [Array[MeshInstance3D] đốm, StandardMaterial3D]
var _show := 0.0

const SEAL_OFF := Color(0.62, 0.3, 0.95, 0.7)
const SEAL_ON := Color(1.0, 0.85, 0.45, 1.0)


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		return
	if SaveManager.is_cleared(self):
		_open(false)
		return
	_build_seals.call_deferred()


## Ấn trên bụi gai + dòng đốm sáng tới từng đèn cần thắp
func _build_seals() -> void:
	for p in lamps:
		var l := get_node_or_null(p) as Node3D
		if l:
			_lamp_nodes.append(l)
	var n := _lamp_nodes.size()
	if n == 0:
		return
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var dq := QuadMesh.new()
	dq.size = Vector2(0.42, 0.42)
	for i in n:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.no_depth_test = true
		m.render_priority = 30
		m.albedo_texture = FireflySwarm._dot_tex()
		m.albedo_color = SEAL_OFF
		var s := MeshInstance3D.new()
		s.mesh = q
		s.material_override = m
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.position = Vector3((i - (n - 1) * 0.5) * 1.1, 3.3, 0)
		add_child(s)
		_seals.append(s)
		_seal_mats.append(m)
		# dòng đốm sáng tới đèn
		var dm := m.duplicate() as StandardMaterial3D
		var dots: Array[MeshInstance3D] = []
		var dist := s.global_position.distance_to(_lamp_nodes[i].global_position)
		for k in clampi(int(dist / 0.8), 6, 60):
			var d := MeshInstance3D.new()
			d.mesh = dq
			d.material_override = dm
			d.top_level = true
			d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(d)
			dots.append(d)
		_streams.append([dots, dm])


func _update_seals(delta: float) -> void:
	if _seals.is_empty():
		return
	# hiện khi Foxy ở gần gai hoặc gần một trong các đèn
	var want := 0.0
	if _player:
		var pp := _player.global_position
		if pp.distance_to(global_position) < 20.0:
			want = 1.0
		for l in _lamp_nodes:
			if pp.distance_to(l.global_position) < 10.0:
				want = 1.0
	_show = move_toward(_show, want, delta * 1.5)
	for i in _seals.size():
		var lamp := _lamp_nodes[i]
		var on: bool = lamp.get("is_on") == true
		var c := SEAL_ON if on else SEAL_OFF
		var pulse := 1.0 if on else 0.75 + 0.25 * sin(_t * 3.0 + i)
		_seal_mats[i].albedo_color = Color(c.r, c.g, c.b, c.a * maxf(_show, 0.35) * pulse)
		_seals[i].scale = Vector3.ONE * (1.25 if on else 1.0)
		var dots: Array = _streams[i][0]
		var dm: StandardMaterial3D = _streams[i][1]
		dm.albedo_color = Color(c.r, c.g, c.b, (0.9 if on else 0.8) * _show)
		var a := _seals[i].global_position
		var b := lamp.global_position + Vector3.UP * 1.4
		var cnt := dots.size()
		for k in cnt:
			# tím: chảy gai → đèn; vàng: chảy đèn → gai
			var u := fposmod(float(k) / cnt + _t * 0.08 * (-1.0 if on else 1.0), 1.0)
			var p := a.lerp(b, u) + Vector3.UP * (sin(u * PI) * 1.2)
			(dots[k] as Node3D).global_position = p
			(dots[k] as Node3D).visible = _show > 0.02
			(dots[k] as Node3D).scale = Vector3.ONE * (0.6 + 0.4 * sin(u * PI))


func _build() -> void:
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, 3.0, 1.6)
	_shape.shape = bs
	_shape.position.y = 1.5
	add_child(_shape)
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.17, 0.08, 0.22)
	dark.roughness = 0.8
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.62, 0.22, 0.85)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(position.x * 13.0 + position.z * 7.0)) + 3
	var n := int(width * 1.6)
	for i in n:
		var x := lerpf(-width * 0.5, width * 0.5, (i + rng.randf()) / n)
		var h := rng.randf_range(1.4, 2.8)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = rng.randf_range(0.18, 0.32)
		cone.height = h
		cone.radial_segments = 5
		cone.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = dark if rng.randf() > 0.4 else glow
		mi.position = Vector3(x, h * 0.45, rng.randf_range(-0.6, 0.6))
		mi.rotation = Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))
		_visual.add_child(mi)
	# thân dây gai bò ngang
	for k in 2:
		var vine := CylinderMesh.new()
		vine.top_radius = 0.16
		vine.bottom_radius = 0.16
		vine.height = width
		vine.radial_segments = 6
		var v := MeshInstance3D.new()
		v.mesh = vine
		v.material_override = dark
		v.rotation = Vector3(0, 0, PI * 0.5)
		v.position = Vector3(0, 0.35 + k * 0.7, -0.2 + k * 0.4)
		_visual.add_child(v)


func _process(delta: float) -> void:
	if is_open or Engine.is_editor_hint():
		return
	_t += delta
	_update_seals(delta)
	_check -= delta
	if _check <= 0.0:
		_check = 0.25
		if _condition():
			SaveManager.mark_cleared(self)
			_open(true)
			return
	# run rẩy khi đàn đom đóm tới gần
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var near := 0.0
	if _player:
		var swarm := get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm
		if swarm and swarm.is_lit():
			var lp := to_local(_player.global_position)
			var d := Vector2(maxf(absf(lp.x) - width * 0.5, 0.0), lp.z).length()
			near = clampf(1.0 - (d - 1.0) / swarm.radius(), 0.0, 1.0)
	_shiver = move_toward(_shiver, near, delta * 3.0)
	_visual.scale = Vector3(1.0, 1.0 - 0.15 * _shiver, 1.0 - 0.1 * _shiver)
	_visual.position.x = sin(_t * 40.0) * 0.04 * _shiver


func _condition() -> bool:
	if not lamps.is_empty():
		for p in lamps:
			var l := get_node_or_null(p)
			if l == null or l.get("is_on") != true:
				return false
		return true
	for l in get_tree().get_nodes_in_group("firefly_light"):
		if l is FireflyLamp and (l as FireflyLamp).lights_point(global_position):
			return true
	return false


func _open(anim: bool) -> void:
	is_open = true
	_shape.set_deferred("disabled", true)
	for s in _seals:
		s.visible = false
	for st in _streams:
		for d in st[0]:
			(d as Node3D).visible = false
	if anim:
		var tw := create_tween()
		tw.tween_property(_visual, "scale", Vector3(1.15, 1.25, 1.15), 0.15)
		tw.tween_property(_visual, "scale", Vector3(0.8, 0.02, 0.8), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void: _visual.visible = false)
		get_tree().call_group("firefly_guide", "on_step")
	else:
		_visual.visible = false
	cleared.emit()
