class_name FireflyLamp
extends StaticBody3D

## Đèn lồng đom đóm (map Rừng đêm) = TRẠM giữa sương. Chém / bấm tương tác cạnh đèn: góp đom đóm vào các HỐC trên đầu đèn;
## đủ `cost` hốc thì đèn sáng VĨNH VIỄN:
##   - xua sương bán kính `clear_radius` (group "fog_clearer"); đứng trong đó đom đóm không tàn, sương không cắn và đàn HỒI
##     DẦN tới đầy (FireflySwarm._refill) – bỏ ra vài con để có một trạm nạp;
##   - Gai bóng tối (ShadowBramble) nằm trong vùng sáng thì tan;
##   - LÀN SÁNG (`corridor`): một đốm sáng chạy dọc đường chính tới mục tiêu kế tiếp, vén sương vài giây rồi sương khép lại,
##     nấm dọc đó loé lên 2 giây (GlowPath.flash_at) – muốn thấy đường phía trước thì phải thắp đèn. Dải này KHÔNG phải chỗ trú.
## GÓP DẦN: thiếu thì góp được bao nhiêu góp bấy nhiêu (đàn luôn giữ lại 1 con), hốc đã góp giữ nguyên, hốc trống nhấp
## nháy + Foxy nói còn thiếu mấy con. Lần nào bấm cũng thấy kết quả.
## Quái dập đèn gọi `snuff()`: đèn tắt, các hốc trống lại.
## `is_on` dùng làm nguồn cho RootGate (cổng mở khi đủ đèn).
## Hình: model Fairy Scene Grass Lantern (s191124, CC-BY) – tự canh đáy về gốc, cao `model_height` m.

signal lit_up

const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")
const SOCKET_EMPTY := Color(1.0, 0.86, 0.6)
const SOCKET_FULL := Color(1.0, 0.74, 0.18)
const SOCKET_DENY := Color(1.0, 0.32, 0.25)
## Đã nhắc "đèn cần N đom đóm" trong lượt chơi này chưa
static var _told_cost := false

const MODEL := "res://assets/models/forest_night/fairy_lantern.glb"

@export var cost := 4
@export var clear_radius := 7.0
@export var model_height := 1.7
@export var start_lit := false
## Làn sáng: các điểm thế giới từ đèn dọc đường chính tới mục tiêu kế tiếp (builder dựng)
@export var corridor: PackedVector3Array = PackedVector3Array()
@export var corridor_speed := 12.0
@export var corridor_radius := 3.5

var is_on := false
var _visual: Node3D
var _light: OmniLight3D
var _flame: MeshInstance3D
var _flame_mat: StandardMaterial3D
var _player: Node3D
var _t := 0.0
var _pool: MeshInstance3D
var _sockets: Array[MeshInstance3D] = []
var _socket_mats: Array[StandardMaterial3D] = []
var _flyers: Array = []
var _lighting := false
var _filled := 0
var _dot_mat: StandardMaterial3D
var _deny := 0.0
var _fog_state := -1
var _wave_fog: FogWave
## Bán kính xua sương đang loang (0..1) – lúc vừa thắp sương tan dần ra
var _grow := 1.0
var _cum := PackedFloat32Array()
## Quãng làn sáng đã mở (m), −1 = chưa chạy
var _revealed := -1.0
## Giây còn lại sương khép dần sau khi làn sáng chạy xong
var _linger := 0.0
const LINGER := 3.0
const WAVE_TAIL := 16.0
## Vừa góp xong: bỏ qua mấy nhát chém thừa của cùng một combo
var _quiet := 0.0
var _wave: Node3D
var _wave_light: OmniLight3D
## Mắt Dập Đèn đang hút đèn (0..1): đèn chập chờn, tối dần
var threat := 0.0


func _ready() -> void:
	add_to_group("fog_clearer")
	add_to_group("firefly_light")
	_build()
	if Engine.is_editor_hint():
		return
	_cum.resize(corridor.size())
	var acc := 0.0
	for i in corridor.size():
		if i > 0:
			acc += corridor[i].distance_to(corridor[i - 1])
		_cum[i] = acc
	if start_lit or SaveManager.is_cleared(self):
		_set_lit(true, false)
		_revealed = _length()
	else:
		add_to_group("tail_hittable")
		_set_lit(false, false)


func _build() -> void:
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.35
	cyl.height = model_height
	cs.shape = cyl
	cs.position.y = model_height * 0.5
	add_child(cs)
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	if ResourceLoader.exists(MODEL):
		var m: Node3D = (load(MODEL) as PackedScene).instantiate()
		_visual.add_child(m)
		var box := _aabb(m, Transform3D.IDENTITY)
		if box.size.y > 0.01:
			var s := model_height / box.size.y
			m.scale = Vector3.ONE * s
			m.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * s
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.albedo_color = Color(1.0, 0.85, 0.45)
	var sm := SphereMesh.new()
	sm.radius = 0.13
	sm.height = 0.26
	sm.radial_segments = 10
	sm.rings = 6
	_flame = MeshInstance3D.new()
	_flame.mesh = sm
	_flame.material_override = _flame_mat
	_flame.position = Vector3(0, model_height * 0.62, 0)
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flame)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.8, 0.45)
	_light.position = Vector3(0, model_height * 0.75, 0)
	_light.shadow_enabled = false
	add_child(_light)
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.albedo_color = Color(1.0, 0.8, 0.45, 0.26)
	pmat.albedo_texture = FireflySwarm._pool_tex()
	pmat.render_priority = 4
	_pool = MeshInstance3D.new()
	_pool.mesh = pm
	_pool.material_override = pmat
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.position.y = 0.05
	_pool.scale = Vector3(clear_radius, 1.0, clear_radius)
	add_child(_pool)
	# hốc đom đóm (giá thắp) xếp vòng trên đầu đèn
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	for i in cost:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX   # giữ màu vàng trên nền sương sáng
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.no_depth_test = true
		m.albedo_texture = SUPPORT_FX.texture(&"ring")
		m.albedo_color = Color(1.0, 0.85, 0.5, 0.25)
		m.render_priority = 21
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_sockets.append(mi)
		_socket_mats.append(m)
	_dot_mat = StandardMaterial3D.new()
	_dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dot_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_dot_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_dot_mat.albedo_texture = FireflySwarm._dot_tex()
	_dot_mat.albedo_color = Color(1.0, 0.9, 0.5)
	_dot_mat.render_priority = 22


static func _aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	var x := xf * ((n as Node3D).transform if n is Node3D else Transform3D.IDENTITY)
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		out = x * (n as MeshInstance3D).mesh.get_aabb()
		first = false
	for c in n.get_children():
		var b := _aabb(c, x)
		if b.size == Vector3.ZERO:
			continue
		out = b if first else out.merge(b)
		first = false
	return out


func _set_lit(v: bool, fx: bool) -> void:
	is_on = v
	_light.visible = true
	if v:
		_light.omni_range = clear_radius * 1.4
		_light.light_energy = 2.6
		_pool.visible = true
		_flame_mat.albedo_color = Color(1.0, 0.85, 0.45)
		_flame.scale = Vector3.ONE
		for s in _sockets:
			s.visible = false
	else:
		# đèn tắt vẫn le lói (thấy được trong sương) để người chơi nhận ra chỗ thắp
		_light.omni_range = 3.0
		_light.light_energy = 0.6
		_pool.visible = false
		_flame_mat.albedo_color = Color(0.55, 0.42, 0.25)
		_flame.scale = Vector3.ONE * 0.7
	if fx:
		var tw := create_tween()
		_light.light_energy = 4.0
		tw.tween_property(_light, "light_energy", 2.6, 0.8)


## Vùng sáng của RIÊNG đèn (đã thắp) có phủ tới điểm p không – Gai bóng tối dùng (không tính dải đường làn sáng)
func covers(p: Vector3) -> bool:
	return is_on and Vector2(p.x - global_position.x, p.z - global_position.z).length() <= clear_radius


## Điểm p có được đèn che chở không (đom đóm không tàn, sương không cắn)
func lights_point(p: Vector3) -> bool:
	return covers(p)


func _length() -> float:
	return _cum[_cum.size() - 1] if _cum.size() > 0 else 0.0


func _point_at(d: float) -> Vector3:
	if corridor.is_empty():
		return global_position
	d = clampf(d, 0.0, _length())
	for i in corridor.size() - 1:
		if d <= _cum[i + 1]:
			var seg := _cum[i + 1] - _cum[i]
			return corridor[i].lerp(corridor[i + 1], 0.0 if seg <= 0.0 else (d - _cum[i]) / seg)
	return corridor[corridor.size() - 1]


func fog_clear_points() -> Array[Vector4]:
	var out: Array[Vector4] = []
	if is_on:
		out.append(Vector4(global_position.x, global_position.z, clear_radius * _grow, 1.0))
	# làn sáng đang chạy: vén sương một đoạn phía sau đầu sáng, xong thì khép dần
	if _wave != null or _linger > 0.0:
		var k := 1.0 if _wave != null else _linger / LINGER
		var d := maxf(3.0, _revealed - WAVE_TAIL)
		while d <= _revealed:
			var p := _point_at(d)
			out.append(Vector4(p.x, p.z, corridor_radius + 0.8, k))
			d += 3.0
	return out


## Quái dập đèn: đèn tắt hẳn (phải tốn đom đóm thắp lại); dải đường đã mở vẫn giữ
func snuff() -> void:
	if not is_on or _lighting:
		return
	_set_lit(false, false)
	_filled = 0
	for s in _sockets:
		s.visible = true
	add_to_group("tail_hittable")
	var list: Array = (SaveManager.get_value("progress_world", "cleared_nodes", []) as Array).duplicate()
	var k := SaveManager.node_key(self)
	if list.has(k):
		list.erase(k)
		SaveManager.set_value("progress_world", "cleared_nodes", list)
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector3(1.1, 0.85, 1.1), 0.1)
	tw.tween_property(_visual, "scale", Vector3.ONE, 0.25)


func can_highlight() -> bool:
	return not is_on


func interact_weapon() -> StringName:
	return &""


func on_tail_hit(_from: Vector3, _from_echo := false) -> void:
	_try_light()


func _process(delta: float) -> void:
	_t += delta
	_deny = maxf(0.0, _deny - delta * 0.9)
	_quiet = maxf(0.0, _quiet - delta)
	if _wave == null:
		_linger = maxf(0.0, _linger - delta)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _lighting:
		_update_flyers(delta)
	if _wave:
		_update_wave(delta)
	if is_on:
		_flame.scale = Vector3.ONE * (1.0 + 0.08 * sin(_t * 7.0)) * (1.0 - 0.5 * threat)
		if threat > 0.0:
			_light.light_energy = 2.6 * (1.0 - 0.7 * threat) * (0.6 + 0.4 * absf(sin(_t * 23.0)))
		elif not _lighting:
			_light.light_energy = move_toward(_light.light_energy, 2.6, delta * 4.0)
		return
	_update_sockets()
	if Engine.is_editor_hint() or not InputMap.has_action("interact"):
		return
	if Input.is_action_just_pressed("interact"):
		if _player == null or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player and _player.global_position.distance_to(global_position) < 2.6:
			_try_light()


## Hốc đom đóm: một hàng vòng tròn trên đầu đèn. Rỗng = vòng trống, đã góp = đốm sáng đầy. Lại gần thì rõ hẳn; mang đủ
## (hoặc góp được một phần) thì đúng bấy nhiêu hốc sáng nhịp; vừa bấm mà thiếu thì các hốc còn trống nháy đỏ.
func _update_sockets() -> void:
	var swarm := get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm
	var dist := _player.global_position.distance_to(global_position) if _player else INF
	var near := clampf((10.0 - dist) / 4.0, 0.0, 1.0)
	# trong sương hốc KHÔNG tự sáng xuyên sương: ánh sáng của đàn phải chạm tới đèn (hết sáng thì đứng sát mới thấy)
	var seen := 1.0
	if _foggy():
		var reach: float = swarm.radius() if swarm and swarm.is_lit() else 1.4
		seen = clampf((reach + 1.6 - dist) / 1.2, 0.0, 1.0)
		near = seen
	if _lighting:
		seen = 1.0
	var can := _can_give(swarm)
	var n := _sockets.size()
	for i in n:
		_sockets[i].visible = seen > 0.01
		var u := i - (n - 1) * 0.5
		_sockets[i].position = Vector3(u * 0.52, model_height + 0.75 - 0.07 * u * u + 0.03 * sin(_t * 2.0 + i), 0)
		var full := i < _filled
		var tex := FireflySwarm._dot_tex() if full else null
		if full != _sockets[i].has_meta("full"):
			_socket_mats[i].albedo_texture = tex if full else SUPPORT_FX.texture(&"ring")
			if full:
				_sockets[i].set_meta("full", true)
			else:
				_sockets[i].remove_meta("full")
		var c := SOCKET_EMPTY
		var a := lerpf(0.25, 0.75, near)
		var s := 1.0
		if full:
			c = SOCKET_FULL
			a = 1.0
			s = 1.45 + 0.08 * sin(_t * 6.0 + i)
		elif _deny > 0.0:
			c = SOCKET_DENY
			a = 0.35 + 0.65 * absf(sin(_deny * 9.0))
			s = 1.0 + 0.35 * _deny
		elif near >= 1.0 and i < _filled + can:
			a = 0.75 + 0.25 * sin(_t * 5.0)
			s = 1.0 + 0.12 * sin(_t * 5.0)
		_socket_mats[i].albedo_color = Color(c.r, c.g, c.b, a * seen)
		_sockets[i].scale = Vector3.ONE * s
	if dist < 4.5 and not _told_cost and not _lighting:
		_told_cost = true
		_say("Đèn cần %d đom đóm mới sáng – mỗi vòng tròn là một con." % cost)


## Đèn đang bị sương che không. Khu sóng sương (FogWave) thì đổi theo từng đợt
func _foggy() -> bool:
	if _fog_state < 0:
		var fogs := get_tree().get_nodes_in_group("night_fog")
		if fogs.is_empty():
			return false
		_fog_state = 0
		for f in fogs:
			var rc: Vector4 = f.get("rect")
			if global_position.x >= rc.x and global_position.x <= rc.z and global_position.z >= rc.y and global_position.z <= rc.w:
				_fog_state = 1
				_wave_fog = f as FogWave
	if _wave_fog:
		return _wave_fog.thickness_at(global_position) > 0.5
	return _fog_state == 1


## Góp được mấy con ngay bây giờ: đủ thì góp hết phần thiếu, không đủ thì giữ lại 1 con soi đường
func _can_give(swarm: FireflySwarm) -> int:
	if swarm == null or not swarm.is_lit():
		return 0
	var need := cost - _filled
	return need if swarm.count >= need else swarm.count - 1


## Foxy nói một câu (HudHost: bong bóng, cùng câu trong 25 s không nhắc lại)
func _say(text: String) -> void:
	get_tree().call_group("hud", "show_hint", text)


func _try_light() -> void:
	if is_on or _lighting or _quiet > 0.0:
		return
	var swarm := get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm
	var n := _can_give(swarm)
	if n <= 0:
		_refuse("Hết đom đóm rồi – quay lại đèn sáng hoặc lồng để nạp.")
		return
	swarm.spend(n)
	# từng con đom đóm bay từ đàn vào hốc
	_lighting = true
	remove_from_group("tail_hittable")
	var origin := (_player.global_position if _player else global_position) + Vector3(0, 1.3, 0)
	for i in n:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.55, 0.55)
		mi.mesh = q
		mi.material_override = _dot_mat
		mi.top_level = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var a := randf() * TAU
		var start := origin + Vector3(cos(a) * 0.9, randf_range(-0.2, 0.4), sin(a) * 0.9)
		mi.global_position = start
		_flyers.append({"n": mi, "t": -0.22 * i, "from": start, "side": Vector3(cos(a + 1.6), 0, sin(a + 1.6)), "slot": _filled + i})


## Thiếu đom đóm: hốc trống nháy đỏ, đèn lắc rõ, tiếng "cạch" và Foxy nói thiếu gì
func _refuse(text: String) -> void:
	_deny = 1.0
	_quiet = 0.9
	Sfx.play_3d(&"weapon_block", global_position, -4.0, 0.05, 0.8)
	_say(text)
	var tw := create_tween()
	for k in [0.16, -0.14, 0.08, 0.0]:
		tw.tween_property(_visual, "rotation:z", k, 0.07)


func _update_flyers(delta: float) -> void:
	for f in _flyers.duplicate():
		f.t += delta / 0.75
		var mi: MeshInstance3D = f.n
		if f.t < 0.0:
			# chờ tới lượt: lượn tại chỗ cạnh Foxy
			mi.global_position = (f.from as Vector3) + Vector3(0, 0.15 * sin(_t * 6.0), 0)
			continue
		var k := minf(f.t, 1.0)
		var from: Vector3 = f.from
		var target := _sockets[f.slot].global_position
		var mid := from.lerp(target, 0.5) + Vector3.UP * 1.6 + (f.side as Vector3) * 1.2
		var e := k * k * (3.0 - 2.0 * k)
		mi.global_position = from.lerp(mid, e).lerp(mid.lerp(target, e), e)
		mi.scale = Vector3.ONE * (1.0 + 0.6 * sin(k * PI))
		if f.t >= 1.0:
			mi.queue_free()
			_flyers.erase(f)
			_filled += 1
			_flame_mat.albedo_color = Color(0.55, 0.42, 0.25).lerp(Color(1.0, 0.85, 0.45), float(_filled) / cost)
			_flame.scale = Vector3.ONE * (0.7 + 0.5 * float(_filled) / cost)
			_light.omni_range = lerpf(3.0, clear_radius * 0.8, float(_filled) / cost)
			_light.light_energy = 0.6 + 2.4 * float(_filled) / cost
			_update_sockets()
	if _flyers.is_empty():
		_lighting = false
		if _filled >= cost:
			_finish_light()
		else:
			add_to_group("tail_hittable")
			_refuse("Còn thiếu %d đom đóm nữa đèn mới sáng." % (cost - _filled))


func _finish_light() -> void:
	remove_from_group("tail_hittable")
	_filled = cost
	SaveManager.mark_cleared(self)
	_set_lit(true, true)
	# bùng sáng: quầng sáng loang từ nhỏ tới đủ bán kính
	_pool.scale = Vector3.ONE * 0.5
	var tw := create_tween().set_parallel()
	tw.tween_property(_pool, "scale", Vector3(clear_radius, 1.0, clear_radius), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_flame, "scale", Vector3.ONE * 1.6, 0.15)
	_grow = 0.15
	tw.tween_property(self, "_grow", 1.0, 0.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(_flame, "scale", Vector3.ONE, 0.4)
	lit_up.emit()
	get_tree().call_group("firefly_guide", "on_step")
	if corridor.size() >= 2 and _revealed < _length():
		_start_wave()


## Làn sáng: đầu sáng (đèn + vài đom đóm) chạy dọc `corridor`, mở dần dải đường
func _start_wave() -> void:
	_revealed = maxf(_revealed, 0.0)
	_wave = Node3D.new()
	_wave.top_level = true
	add_child(_wave)
	_wave.global_position = _point_at(_revealed) + Vector3(0, 1.2, 0)
	_wave_light = OmniLight3D.new()
	_wave_light.light_color = Color(1.0, 0.86, 0.5)
	_wave_light.light_energy = 3.0
	_wave_light.omni_range = 6.0
	_wave_light.shadow_enabled = false
	_wave.add_child(_wave_light)
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	for i in 7:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = _dot_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wave.add_child(mi)


func _update_wave(delta: float) -> void:
	var total := _length()
	_revealed = minf(total, _revealed + corridor_speed * delta)
	var head := _point_at(_revealed)
	_wave.global_position = head + Vector3(0, 1.2, 0)
	var i := 0
	for c in _wave.get_children():
		if c is MeshInstance3D:
			var a := _t * 5.0 + i * 0.9
			(c as Node3D).position = Vector3(cos(a) * 0.6, 0.25 * sin(_t * 7.0 + i), sin(a) * 0.6) - (head - _point_at(_revealed - 1.2 - i * 0.5))
			i += 1
	get_tree().call_group("glow_path", "flash_at", head, corridor_radius + 1.5)
	if _revealed >= total:
		_linger = LINGER
		var w := _wave
		_wave = null
		var tw := w.create_tween()
		tw.tween_property(_wave_light, "light_energy", 0.0, 0.8)
		tw.tween_callback(w.queue_free)
