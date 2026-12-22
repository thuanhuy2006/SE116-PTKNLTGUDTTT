class_name FireflySwarm
extends Node3D

## Đàn đom đóm luôn bay quanh Foxy (map Rừng đêm) – MỘT chỉ số duy nhất: `count` (0..max_count) số con.
##   - Ánh sáng cá nhân: bán kính vùng sáng theo số con (1 con = `radius_min`, đầy đàn = `radius_full`); 0 con = tối.
##   - Trong sương, ngoài vùng sáng của đèn / lồng: cứ `burn_interval` giây một con đom đóm tàn (bay lên, tắt) – nhìn số
##     con quanh Foxy là biết còn bao lâu. Ngoài sương, trong ánh đèn / lồng, hoặc trong sương `harmless` (lối sương
##     hướng dẫn đầu map) thì không tàn.
##   - Thắp đèn lồng tốn `FireflyLamp.cost` con. Lồng đom đóm (FireflyCage) nạp đầy lại.
##   - Sương không có ánh sáng (hết đom đóm / chưa có đàn) – "sương cắn": sau `dark_warn` giây màn tối viền + rung báo,
##     sau `dark_hurt` giây móng vuốt bóng tối cào `dark_damage` máu mỗi `dark_tick` giây tới khi Foxy về chỗ sáng.
##     Không dịch chuyển. Sương có `harmless` (lối sương hướng dẫn đầu map) không cắn.
##   - Đầu map Foxy CHƯA có đàn (`has_swarm` = false): mở lồng đom đóm đầu tiên mới có ánh sáng.
##   - Về checkpoint (rơi vực / nước, hồi sinh) là MẤT đàn – phải mở lồng đom đóm lần nữa.
## Group "fog_clearer": NightFog đọc `fog_clear_points()` để khoét sương quanh Foxy.

signal changed(count: int)

const SAVE_SECTION := "forest_night"
const SAVE_KEY := "has_swarm"

@export var max_count := 8
@export var start_with_swarm := false
## Trong sương không có đèn: bao nhiêu giây thì một con đom đóm tàn (đầy đàn 8 con ≈ 48 s)
@export var burn_interval := 6.0
@export var radius_full := 5.0
@export var radius_min := 2.4
## Sương cắn: báo sau `dark_warn` s, bắt đầu cào sau `dark_hurt` s, mỗi `dark_tick` s mất `dark_damage` máu
@export var dark_warn := 3.0
@export var dark_hurt := 6.0
@export var dark_tick := 2.0
@export var dark_damage := 5

var has_swarm := false
var count := 0
var in_fog := false
## Tương thích code cũ (trước đây có chỉ số năng lượng riêng): 1 khi còn ánh sáng, 0 khi tối
var energy: float:
	get:
		return 1.0 if is_lit() else 0.0

var _pool: MeshInstance3D
var _was_resp := false
var _player: Node3D
var _dots: Array[MeshInstance3D] = []
var _phase: Array[Vector3] = []
var _light: OmniLight3D
var _t := 0.0
var _flash := 0.0
var _burn_t := 0.0
var _dark_t := 0.0
var _hurt_t := 0.0
var _dot_mat: StandardMaterial3D
var _dying: Array = []
var _vignette: TextureRect
var _harmless := false


func _ready() -> void:
	add_to_group("fog_clearer")
	add_to_group("firefly_swarm")
	top_level = true
	has_swarm = start_with_swarm or bool(SaveManager.get_value(SAVE_SECTION, SAVE_KEY, false))
	if has_swarm:
		count = max_count
	_dot_mat = StandardMaterial3D.new()
	_dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dot_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_dot_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_dot_mat.albedo_color = Color(1.0, 0.9, 0.45)
	_dot_mat.albedo_texture = _dot_tex()
	var q := QuadMesh.new()
	q.size = Vector2(0.32, 0.32)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in max_count:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = _dot_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_dots.append(mi)
		_phase.append(Vector3(rng.randf() * TAU, rng.randf_range(0.7, 1.3), rng.randf() * TAU))
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.86, 0.5)
	_light.shadow_enabled = false
	_light.position = Vector3(0, 2.4, 0)
	add_child(_light)
	# quầng sáng trên mặt đất (cộng màu) – đúng bán kính lỗ sương
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.albedo_color = Color(1.0, 0.78, 0.4, 0.32)
	pmat.albedo_texture = _pool_tex()
	pmat.render_priority = 5
	_pool = MeshInstance3D.new()
	_pool.mesh = pm
	_pool.material_override = pmat
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.position.y = 0.06
	add_child(_pool)
	# viền tối báo "sương sắp cắn"
	var cl := CanvasLayer.new()
	cl.layer = 4
	add_child(cl)
	_vignette = TextureRect.new()
	_vignette.texture = _vignette_tex()
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate = Color(1, 1, 1, 0)
	cl.add_child(_vignette)


## Có ánh sáng không: phải có đàn và còn ít nhất 1 con
func is_lit() -> bool:
	return has_swarm and count > 0


## Bán kính vùng sáng theo số con: 1 con = `radius_min`, đầy đàn = `radius_full`
func radius() -> float:
	if not is_lit():
		return 0.0
	return lerpf(radius_min, radius_full, float(count - 1) / maxf(max_count - 1, 1))


func fog_clear_points() -> Array[Vector4]:
	if _player == null:
		return []
	if not is_lit():
		# không có ánh sáng: chỉ một khe mờ quanh Foxy để còn thấy mình (không thấy đường)
		return [Vector4(_player.global_position.x, _player.global_position.z, 1.4, 0.6)]
	return [Vector4(_player.global_position.x, _player.global_position.z, radius(), 0.95)]


## Thắp đèn: tốn `n` con. Không đủ thì đàn nháy đỏ, trả false.
func spend(n: int) -> bool:
	if count < n:
		_flash = 1.0
		return false
	count -= n
	changed.emit(count)
	return true


## Mất / được trả một số con (quái ăn ánh sáng cắn trúng / bị hạ) – `from` là chỗ đom đóm bay ra / bay về
func take(n: int, to: Vector3) -> int:
	var k := mini(n, count)
	if k <= 0:
		return 0
	count -= k
	for i in k:
		_spawn_dying(_player.global_position + Vector3(0, 1.3, 0), to)
	changed.emit(count)
	return k


func give(n: int) -> void:
	if not has_swarm or n <= 0:
		return
	count = mini(max_count, count + n)
	_flash = 0.0
	changed.emit(count)


## Mở lồng đom đóm đầu tiên: nhận đàn (lưu lại)
func obtain() -> void:
	if not has_swarm:
		has_swarm = true
		SaveManager.set_value(SAVE_SECTION, SAVE_KEY, true)
	refill_full()


## Mất đàn (về checkpoint): không còn ánh sáng tới khi mở lồng đom đóm mới
func lose() -> void:
	has_swarm = false
	count = 0
	SaveManager.set_value(SAVE_SECTION, SAVE_KEY, null)
	changed.emit(count)


func refill_full() -> void:
	var was := count < max_count
	count = max_count
	_burn_t = 0.0
	if was:
		changed.emit(count)


func is_full() -> bool:
	return has_swarm and count >= max_count


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 2.0)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
		if _player == null:
			return
	var p := _player.global_position
	global_position = p
	# vừa hồi sinh ở checkpoint xong → mất đàn đom đóm
	var lvl := get_tree().current_scene
	var resp: bool = lvl != null and lvl.get("is_respawning") == true
	if _was_resp and not resp:
		lose()
		_dark_t = 0.0
	_was_resp = resp
	in_fog = _in_fog(p)
	var sheltered := _near_lit_light(p) != null
	# đom đóm tàn dần trong sương (không tàn trong ánh đèn / lồng, không tàn trong lối sương hướng dẫn)
	if is_lit() and in_fog and not sheltered and not _harmless:
		_burn_t += delta
		if _burn_t >= burn_interval:
			_burn_t = 0.0
			count -= 1
			_spawn_dying(p + Vector3(0, 1.4, 0), p + Vector3(randf_range(-0.6, 0.6), 3.2, randf_range(-0.6, 0.6)))
			changed.emit(count)
	# sương cắn khi không có ánh sáng
	var dark := in_fog and not sheltered and not is_lit() and not _harmless and not resp
	_dark_t = _dark_t + delta if dark else 0.0
	if _dark_t >= dark_hurt:
		_hurt_t -= delta
		if _hurt_t <= 0.0:
			_hurt_t = dark_tick
			_claw()
	else:
		_hurt_t = 0.0
	var warn := clampf((_dark_t - dark_warn * 0.5) / maxf(dark_hurt - dark_warn * 0.5, 0.1), 0.0, 1.0)
	var pulse := 0.85 + 0.15 * sin(_t * 6.0) if _dark_t >= dark_warn else 1.0
	_vignette.modulate.a = move_toward(_vignette.modulate.a, warn * pulse, delta * 2.0)
	_animate(delta)
	_update_dying(delta)


func _animate(_delta: float) -> void:
	var r := radius()
	var lit := is_lit()
	# con sắp tàn (nửa sau của chu kỳ tàn) chập chờn – báo sắp mất một con
	var fading := in_fog and _burn_t > burn_interval * 0.6
	for i in _dots.size():
		var d := _dots[i]
		d.visible = i < count and lit
		if not d.visible:
			continue
		var ph := _phase[i]
		var a := ph.x + _t * 0.9 * ph.y
		var rr := lerpf(0.7, 1.4, 0.5 + 0.5 * sin(_t * 0.7 + ph.z))
		d.position = Vector3(cos(a) * rr, 1.3 + 0.45 * sin(_t * 1.7 + ph.z), sin(a) * rr)
		var s := 0.75 + 0.35 * sin(_t * 6.0 + ph.z * 3.0)
		if fading and i == count - 1:
			s *= 0.3 + 0.7 * absf(sin(_t * 14.0))
		d.scale = Vector3.ONE * s
	_light.omni_range = r * 2.0
	_light.light_energy = (1.2 + 1.8 * float(count) / max_count) if lit else 0.0
	_light.light_color = Color(1.0, 0.84, 0.5).lerp(Color(1.0, 0.3, 0.25), _flash)
	_pool.visible = lit
	_pool.scale = Vector3(r, 1.0, r)
	(_pool.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.78, 0.4, 0.32).lerp(Color(1.0, 0.3, 0.25, 0.4), _flash)


## Một con đom đóm rời đàn: bay từ `from` tới `to` rồi tắt
func _spawn_dying(from: Vector3, to: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.36, 0.36)
	mi.mesh = q
	mi.material_override = _dot_mat
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = from
	_dying.append({"n": mi, "t": 0.0, "from": from, "to": to})


func _update_dying(delta: float) -> void:
	for f in _dying.duplicate():
		f.t += delta / 0.9
		var mi: MeshInstance3D = f.n
		var k := minf(f.t, 1.0)
		mi.global_position = (f.from as Vector3).lerp(f.to, k * (2.0 - k))
		mi.scale = Vector3.ONE * (1.0 - k) * (0.6 + 0.4 * absf(sin(f.t * 20.0)))
		if f.t >= 1.0:
			mi.queue_free()
			_dying.erase(f)


## Móng vuốt bóng tối cào Foxy (sương cắn)
func _claw() -> void:
	var ha := _player.get_node_or_null("HurtArea3D")
	var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	if ha and ha.has_method("take_damage"):
		ha.take_damage(dir * 0.2, float(dark_damage))
	else:
		var h := _player.get_node_or_null("Health")
		if h and h.has_method("damage"):
			h.damage(dark_damage, _player.global_position - dir)
	# vệt cào tím đen quanh Foxy
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.3, 0.08, 0.4, 0.9)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var root := Node3D.new()
	root.top_level = true
	add_child(root)
	root.global_position = _player.global_position + Vector3(0, 1.0, 0)
	for i in 3:
		var bm := QuadMesh.new()
		bm.size = Vector2(0.09, 1.3)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = mat
		mi.position = Vector3((i - 1) * 0.28, 0, 0.3)
		mi.rotation.z = 0.5
		root.add_child(mi)
	var tw := root.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tw.tween_callback(root.queue_free)
	_vignette.modulate.a = 1.0


func _in_fog(p: Vector3) -> bool:
	_harmless = false
	var hit := false
	for f in get_tree().get_nodes_in_group("night_fog"):
		var rc: Vector4 = f.get("rect")
		if p.x >= rc.x and p.x <= rc.z and p.z >= rc.y and p.z <= rc.w:
			hit = true
			if f.get("harmless") == true:
				_harmless = true
	return hit


func _near_lit_light(p: Vector3) -> Node3D:
	for n in get_tree().get_nodes_in_group("firefly_light"):
		if n.has_method("lights_point") and n.lights_point(p):
			return n
	return null


static func _vignette_tex() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 0.85, 1.0])
	g.colors = PackedColorArray([Color(0.02, 0.0, 0.05, 0.0), Color(0.04, 0.0, 0.08, 0.0), Color(0.06, 0.0, 0.1, 0.55),
		Color(0.08, 0.0, 0.12, 0.92)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.05, 0.5)
	t.width = 256
	t.height = 256
	return t


static func _pool_tex() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.55))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.7, Color(1, 1, 1, 0.4))
	g.add_point(0.86, Color(1, 1, 1, 0.75))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 128
	t.height = 128
	return t


static func _dot_tex() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.25, Color(1, 1, 1, 0.9))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	return t
