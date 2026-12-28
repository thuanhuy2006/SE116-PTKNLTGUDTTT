class_name FireflyLamp
extends StaticBody3D

## Đèn lồng đom đóm (map Rừng đêm) = TRẠM giữa sương. Luật 24/12/2026: CÒN ÁNH SÁNG LÀ THẮP ĐƯỢC, chỉ cần ĐỨNG GẦN –
## không chém, không bấm, không tốn đom đóm. Foxy đứng trong `light_range` m thì đom đóm bay sang, lửa lớn dần, vệt sáng dưới chân loang ra và
## sương dạt đi trong `light_time` giây; bước ra / hết sáng giữa chừng thì lửa nhỏ lại dần chứ không tắt ngay. Vùng sáng của Foxy VẪN tàn trong lúc thắp.
## Đủ giờ → đèn sáng VĨNH VIỄN:
##   - xua sương bán kính `clear_radius` (group "fog_clearer"); đứng trong đó ánh sáng không tàn mà HỒI DẦN, sương không làm hại;
##   - Gai bóng tối (ShadowBramble) trong `burn_radius` m bị thiêu;
##   - LÀN SÁNG (`corridor`): một đốm sáng chạy một quãng ngắn (~8 m) theo hướng đi rồi tan – gợi hướng, không dẫn tới nơi. Dải này KHÔNG phải chỗ trú.
## Chưa thắp: chìm hẳn trong sương; mốc duy nhất là cây nấm xanh đứng cạnh (GlowPath). Riêng đèn sân Bướm đêm (`violet_off`) không có nấm:
## tắt thì chuyển TÍM MỜ (kính, quầng đất, đốm xuyên sương), sáng thì VÀNG – liếc là biết đèn nào phải thắp lại. KHÔNG vẽ vòng tiến độ dưới đất (đã thử – thiếu tự nhiên).
## Hết ánh sáng mà lại gần: lửa lóe rồi tắt, bốc khói + Foxy nhắc. Quái dập đèn gọi `snuff()`: đèn tắt, đứng lại gần là thắp lại được ngay.
## `is_on` dùng làm nguồn cho RootGate (cổng mở khi đủ đèn).
## Hình: model Fairy Scene Grass Lantern (s191124, CC-BY) – tự canh đáy về gốc, cao `model_height` m.

signal lit_up

const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")
const UNLIT := Color(0.55, 0.42, 0.25)
const LIT := Color(1.0, 0.85, 0.45)
const POOL := Color(1.0, 0.8, 0.45, 0.3)
const EMBER := Color(1.0, 0.55, 0.2, 0.75)
## Đèn `violet_off` lúc tắt: lửa, quầng dưới đất, đốm xuyên sương, kính đèn (nhân với ảnh phát sáng màu vàng của kính nên xanh phải rất cao)
const V_FLAME := Color(0.5, 0.26, 0.95)
const V_POOL := Color(0.42, 0.18, 0.95, 0.5)
const V_EMBER := Color(0.5, 0.2, 1.0, 0.42)
const V_GLASS := Color(0.34, 0.16, 3.0)
const V_BODY := Color(0.5, 0.42, 0.95)
## Đã chỉ cách thắp trong lượt chơi này chưa
static var _told_how := false

const MODEL := "res://assets/models/forest_night/fairy_lantern.glb"

## Đứng trong bán kính này (m) bấy nhiêu giây thì đèn sáng
@export var light_range := 2.6
@export var light_time := 1.5
@export var clear_radius := 5.0
## Che chở rộng hơn phần nhìn thấy bấy nhiêu mét: đứng ở mép sáng không bị trừ oan
const SHELTER_EXTRA := 1.0
## Ánh đèn thiêu được Gai bóng tối trong bán kính này (rộng hơn vùng sáng: lửa lan dọc bụi gai)
@export var burn_radius := 7.0
@export var model_height := 1.7
@export var start_lit := false
## Đèn của trận đấu (Hồ Trăng): không lưu trạng thái – đánh lại thì trận tự đặt đèn về như lúc đầu
@export var no_save := false
## Tắt thì chuyển tím mờ, thấy được cả qua sương (đèn sân Bướm đêm – không có nấm đứng cạnh làm mốc)
@export var violet_off := false
## Đèn còn bị gai quấn (LampThorns) cho tới khi node này `is_on` (đấu trường) – trống = không khóa
@export var locked_by: NodePath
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
var _ember: MeshInstance3D      # quầng lửa lúc đang thắp, vẽ sau sương
var _ember_mat: StandardMaterial3D
var _pool_mat: StandardMaterial3D
var _body_mat: StandardMaterial3D      # vỏ + kính đèn, bản riêng của đèn `violet_off`
var _sputter := 0.0
var _flyers: Array = []
## 0..1: đã truyền được bao nhiêu ánh sáng
var progress := 0.0
var _channel := false
var _gifted := false
var _spawn_t := 0.0
var _no_light_t := 0.0
var _held_t := 0.25
var _dot_mat: StandardMaterial3D
## Bán kính xua sương đang loang (0..1) – lúc vừa thắp sương tan dần ra
var _grow := 1.0
var _cum := PackedFloat32Array()
## Quãng làn sáng đã mở (m), −1 = chưa chạy
var _revealed := -1.0
## Giây còn lại sương khép dần sau khi làn sáng chạy xong
var _linger := 0.0
const LINGER := 3.0
## Lúc đang thắp: ánh đèn loang tới bán kính này (m) và đẩy sương ra theo
const CHANNEL_CLEAR := 3.4
const WAVE_TAIL := 16.0
var _wave: Node3D
var _wave_light: OmniLight3D
## Mắt Dập Đèn đang hút đèn (0..1): đèn chập chờn, tối dần
var threat := 0.0
## Có kẻ đang ôm đèn (MothShade): đứng cạnh cũng không thắp được cho tới khi nó bị đuổi đi
var held_by: Node
## Foxy cố thắp lúc đèn đang bị ôm (mỗi ~1,2 s một lần) – kẻ ôm đèn đáp lại
signal refused


func _ready() -> void:
	add_to_group("fog_clearer")
	add_to_group("firefly_light")
	add_to_group("firefly_lamp")
	add_to_group("bullet_pass_through")   # bắn được kẻ đang ôm đèn từ phía bên kia
	_build()
	if Engine.is_editor_hint():
		return
	_cum.resize(corridor.size())
	var acc := 0.0
	for i in corridor.size():
		if i > 0:
			acc += corridor[i].distance_to(corridor[i - 1])
		_cum[i] = acc
	if start_lit or (not no_save and SaveManager.is_cleared(self)):
		_set_lit(true, false)
		_revealed = _length()
	else:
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
		if violet_off:
			for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
				var src := mi.mesh.surface_get_material(0) as StandardMaterial3D
				if src and src.emission_enabled:      # thân đèn: ảnh phát sáng = phần kính
					_body_mat = src.duplicate()
					mi.set_surface_override_material(0, _body_mat)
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
	pmat.albedo_color = POOL
	pmat.albedo_texture = FireflySwarm._soft_tex()
	pmat.render_priority = 4
	_pool = MeshInstance3D.new()
	_pool.mesh = pm
	_pool.material_override = pmat
	_pool_mat = pmat
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.position.y = 0.05
	_pool.scale = Vector3(clear_radius, 1.0, clear_radius)
	add_child(_pool)
	var eq := QuadMesh.new()
	eq.size = Vector2.ONE * 1.5
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	em.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	em.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	em.albedo_texture = FireflySwarm._dot_tex()
	em.albedo_color = EMBER
	em.render_priority = 20
	em.no_depth_test = true      # mái đèn không che mất quầng lửa khi nhìn từ trên xuống
	_ember = MeshInstance3D.new()
	_ember.name = "Ember"
	_ember.mesh = eq
	_ember.material_override = em
	_ember_mat = em
	_ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ember.position = _flame.position
	add_child(_ember)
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
	_ember.visible = false
	if v:
		_light.light_color = Color(1.0, 0.8, 0.45)
		_light.omni_range = clear_radius * 1.4
		_light.light_energy = 2.6
		_pool.visible = true
		_pool.scale = Vector3(clear_radius, 1.0, clear_radius)
		_pool_mat.albedo_color = POOL
		_flame_mat.albedo_color = LIT
		_flame.scale = Vector3.ONE
		_tint_body(0.0)
	else:
		_draw_progress(0.0, 1.0)
	if fx:
		var tw := create_tween()
		_light.light_energy = 4.0
		tw.tween_property(_light, "light_energy", 2.6, 0.8)


## Vỏ đèn: 1 = tím mờ, 0 = như model gốc
func _tint_body(violet: float) -> void:
	if _body_mat:
		_body_mat.albedo_color = Color.WHITE.lerp(V_BODY, violet)
		_body_mat.emission = Color.WHITE.lerp(V_GLASS, violet)


## Vùng sáng của RIÊNG đèn (đã thắp) có phủ tới điểm p không (không tính dải đường làn sáng)
func covers(p: Vector3) -> bool:
	return is_on and Vector2(p.x - global_position.x, p.z - global_position.z).length() <= shelter_radius()


## Ranh giới chỗ an toàn (m) – quái tránh đèn đều đo theo số này, đừng dùng `clear_radius` trực tiếp
func shelter_radius() -> float:
	return clear_radius + SHELTER_EXTRA


## Gai bóng tối ở p có bị ánh đèn này thiêu không
func burns(p: Vector3) -> bool:
	return is_on and Vector2(p.x - global_position.x, p.z - global_position.z).length() <= burn_radius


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
	elif progress > 0.0:
		out.append(Vector4(global_position.x, global_position.z, lerpf(1.0, CHANNEL_CLEAR, progress), smoothstep(0.0, 0.25, progress)))
	# làn sáng đang chạy: vén sương một đoạn phía sau đầu sáng, xong thì khép dần
	if _wave != null or _linger > 0.0:
		var k := 1.0 if _wave != null else _linger / LINGER
		var d := maxf(3.0, _revealed - WAVE_TAIL)
		while d <= _revealed:
			var p := _point_at(d)
			out.append(Vector4(p.x, p.z, corridor_radius + 0.8, k))
			d += 3.0
	return out


## Quái dập đèn: đèn tắt hẳn (lại gần là thắp lại được); dải đường đã mở vẫn giữ
func snuff() -> void:
	if not is_on:
		return
	_set_lit(false, false)
	progress = 0.0
	_gifted = false
	var list: Array = (SaveManager.get_value("progress_world", "cleared_nodes", []) as Array).duplicate()
	var k := SaveManager.node_key(self)
	if list.has(k):
		list.erase(k)
		SaveManager.set_value("progress_world", "cleared_nodes", list)
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector3(1.1, 0.85, 1.1), 0.1)
	tw.tween_property(_visual, "scale", Vector3.ONE, 0.25)


## Đặt đèn sáng ngay (trận Bướm đêm mở màn / chơi lại), không tốn đom đóm
func force_lit() -> void:
	held_by = null
	for f in _flyers:
		(f.n as Node).queue_free()
	_flyers.clear()
	_channel = false
	threat = 0.0
	progress = 1.0
	_grow = 1.0
	_set_lit(true, false)


## Foxy đang đứng thắp đèn này
func is_lighting() -> bool:
	return _channel


func _locked() -> bool:
	if locked_by.is_empty():
		return false
	var n := get_node_or_null(locked_by)
	return n != null and not n.get("is_on")


func _process(delta: float) -> void:
	_t += delta
	_sputter = maxf(0.0, _sputter - delta * 1.8)
	if _wave == null:
		_linger = maxf(0.0, _linger - delta)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	_update_flyers(delta)
	if _wave:
		_update_wave(delta)
	if is_on:
		_channel = false
		_flame.scale = Vector3.ONE * (1.0 + 0.08 * sin(_t * 7.0)) * (1.0 - 0.5 * threat)
		if threat > 0.0:
			_light.light_energy = 2.6 * (1.0 - 0.7 * threat) * (0.6 + 0.4 * absf(sin(_t * 23.0)))
		else:
			_light.light_energy = move_toward(_light.light_energy, 2.6, delta * 4.0)
		return
	if not Engine.is_editor_hint():
		_update_light_up(delta)


## Foxy đứng gần mà còn ánh sáng → truyền dần; ra xa / hết sáng thì tụt dần (chậm hơn lúc đầy)
func _update_light_up(delta: float) -> void:
	if _locked():
		_channel = false
		return
	var dist := INF
	if _player:
		var d := _player.global_position - global_position
		dist = Vector2(d.x, d.z).length() if absf(d.y) < 3.0 else INF
	var near := dist <= light_range
	var swarm := get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm
	var fuel := _gifted or (swarm != null and swarm.is_lit())
	var busy: bool = _player == null or _player.get("cinematic_lock") == true or _dead()
	if dist < 7.0 and fuel and not _told_how and not busy and held_by == null:
		_told_how = true
		_say("Lại gần đèn đi – đom đóm sẽ tự thắp nó lên.")
	var held := held_by != null and is_instance_valid(held_by)
	if held and near and not busy:
		_held_t -= delta
		if _held_t <= 0.0:
			_held_t = 1.2
			_sputter = 1.0
			Sfx.play_3d(&"weapon_block", global_position, -8.0, 0.05, 0.8)
			refused.emit()
	else:
		_held_t = 0.25
	var was := _channel
	_channel = near and fuel and not busy and not held
	if _channel:
		if not was and progress < 0.05:
			Sfx.play_3d(&"gun_kameha_charge", global_position, -10.0, 0.03, 1.5)
		progress = minf(1.0, progress + delta / maxf(light_time, 0.05))
		_spawn_t -= delta
		if _spawn_t <= 0.0:
			_spawn_t = 0.13
			_send_firefly(_player.global_position + Vector3(0, 1.3, 0))
		if progress >= 1.0:
			_finish_light()
			return
	else:
		progress = maxf(0.0, progress - delta / maxf(light_time * 2.5, 0.05))
	# hết ánh sáng mà cứ đứng cạnh đèn: báo lý do
	_no_light_t = _no_light_t + delta if near and not fuel and not busy and not held else 0.0
	if _no_light_t > 0.4:
		_no_light_t = -5.0
		_sputter = 1.0
		_smoke()
		Sfx.play_3d(&"weapon_block", global_position, -6.0, 0.05, 0.8)
		_say("Tớ hết ánh sáng rồi… phải tìm lồng đom đóm hoặc một ngọn đèn đang sáng!")
	var flick := 1.0 + (0.1 + 0.14 * progress) * sin(_t * 17.0) * sin(_t * 6.3) + 1.3 * _sputter * absf(sin(_sputter * 14.0))
	_draw_progress(progress, flick)


## Tiến độ = chính ngọn đèn: lửa bùng dần, vệt sáng dưới chân loang rộng, sương dạt ra (không có vòng / thanh nào trên đất)
func _draw_progress(p: float, flick: float) -> void:
	var cold := 1.0 - smoothstep(0.0, 0.45, p) if violet_off else 0.0      # 1 = tắt hẳn (tím), 0 = lửa ấm
	var breath := 0.5 + 0.5 * sin(_t * 1.9)
	_flame_mat.albedo_color = UNLIT.lerp(LIT, maxf(p, _sputter * 0.6)).lerp(V_FLAME, cold)
	_flame.scale = Vector3.ONE * (0.7 + 0.9 * p) * flick
	# đèn thường chưa thắp thì không lộ ra trong sương: cây nấm cạnh đèn mới là mốc
	_ember.visible = p > 0.01 or violet_off
	_ember.scale = Vector3.ONE * lerpf((0.6 + 0.12 * sin(_t * 1.9) + 2.4 * p) * lerpf(1.0, flick, 0.5), 1.7 + 0.25 * breath, cold)
	_ember_mat.albedo_color = EMBER.lerp(V_EMBER, cold)
	# le lói để nhận ra chỗ thắp
	_light.light_color = Color(1.0, 0.8, 0.45).lerp(V_FLAME, cold)
	_light.omni_range = lerpf(3.0, clear_radius * 0.8, p)
	_light.light_energy = (0.6 + 2.4 * p) * flick
	_pool.visible = p > 0.01 or violet_off
	var r := lerpf(lerpf(0.8, CHANNEL_CLEAR + 0.8, p), 2.4, cold)
	_pool.scale = Vector3(r, 1.0, r)
	var warm := Color(POOL, 0.95 * smoothstep(0.0, 0.6, p) * lerpf(1.0, flick, 0.6))
	_pool_mat.albedo_color = warm.lerp(Color(V_POOL, V_POOL.a * (0.75 + 0.25 * breath)), cold)
	_tint_body(cold)


## Hết ánh sáng mà cố thắp: lửa lóe lên rồi tắt ngấm, bốc một làn khói nhỏ
func _smoke() -> void:
	var c := CPUParticles3D.new()
	c.one_shot = true
	c.explosiveness = 0.5
	c.amount = 9
	c.lifetime = 1.3
	c.direction = Vector3.UP
	c.spread = 18.0
	c.gravity = Vector3(0.3, 0.5, 0)
	c.initial_velocity_min = 0.5
	c.initial_velocity_max = 1.0
	c.scale_amount_min = 0.5
	c.scale_amount_max = 1.1
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	q.material = _smoke_mat()
	c.mesh = q
	c.position = _flame.position + Vector3.UP * 0.3
	add_child(c)
	c.emitting = true
	get_tree().create_timer(2.0, false).timeout.connect(c.queue_free)


static func _smoke_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = FireflySwarm._soft_tex()
	m.albedo_color = Color(0.72, 0.74, 0.8, 0.5)
	m.render_priority = 22
	return m


func _dead() -> bool:
	var h := _player.get_node_or_null("Health")
	return h != null and int(h.get("hp")) <= 0


## Một con đom đóm bay từ `from` vào ngọn đèn
func _send_firefly(from: Vector3, delay := 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _fly_mesh()
	mi.material_override = _dot_mat
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var a := randf() * TAU
	var start := from + Vector3(cos(a) * 0.8, randf_range(-0.3, 0.4), sin(a) * 0.8)
	mi.global_position = start
	_flyers.append({"n": mi, "t": -delay, "from": start, "side": Vector3(cos(a + 1.6), 0, sin(a + 1.6))})


static var _fly_quad: QuadMesh
static func _fly_mesh() -> QuadMesh:
	if _fly_quad == null:
		_fly_quad = QuadMesh.new()
		_fly_quad.size = Vector2(0.5, 0.5)
	return _fly_quad


func _update_flyers(delta: float) -> void:
	for f in _flyers.duplicate():
		f.t += delta / 0.5
		var mi: MeshInstance3D = f.n
		var from: Vector3 = f.from
		if f.t < 0.0:
			mi.global_position = from + Vector3(0, 0.15 * sin(_t * 6.0), 0)
			continue
		var k := minf(f.t, 1.0)
		var target := _flame.global_position
		var mid := from.lerp(target, 0.5) + Vector3.UP * 0.9 + (f.side as Vector3) * 0.7
		var e := k * k * (3.0 - 2.0 * k)
		mi.global_position = from.lerp(mid, e).lerp(mid.lerp(target, e), e)
		mi.scale = Vector3.ONE * (1.0 + 0.5 * sin(k * PI)) * (1.0 - 0.5 * e)
		if f.t >= 1.0:
			mi.queue_free()
			_flyers.erase(f)


## Đom đóm bay ra từ gai vừa rụng (LampThorns): chui sẵn vào đèn – Foxy hết ánh sáng cũng thắp được, chỉ cần lại gần.
## `instant`: vào lại màn, đặt sẵn
func gift(from: Vector3, instant := false) -> void:
	if is_on:
		return
	_gifted = true
	if instant:
		return
	for i in 8:
		var a := TAU * i / 8.0
		_send_firefly(from + Vector3(cos(a) * 1.2, 0.7, sin(a) * 1.2), 0.3 + 0.12 * i)


## Foxy nói một câu (HudHost: bong bóng, cùng câu trong 25 s không nhắc lại)
func _say(text: String) -> void:
	get_tree().call_group("hud", "show_hint", text)


func _finish_light() -> void:
	progress = 1.0
	_channel = false
	if not no_save:
		SaveManager.mark_cleared(self)
		Sfx.play_3d(&"checkpoint", global_position, 0.0, 0.02, 1.25)
		SUPPORT_FX.burst(self, global_position + Vector3.UP * 1.3, Color(1.0, 0.85, 0.45), 26, 6.0, 0.3)
		SUPPORT_FX.ground_pulse(self, global_position + Vector3.UP * 0.1, clear_radius, Color(1.0, 0.85, 0.5))
	_set_lit(true, true)
	# bùng sáng: quầng sáng loang từ nhỏ tới đủ bán kính
	_pool.scale = Vector3(CHANNEL_CLEAR, 1.0, CHANNEL_CLEAR)
	var tw := create_tween().set_parallel()
	tw.tween_property(_pool, "scale", Vector3(clear_radius, 1.0, clear_radius), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_flame, "scale", Vector3.ONE * 1.6, 0.15)
	_grow = CHANNEL_CLEAR / clear_radius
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
	if _revealed >= total:
		_linger = LINGER
		var w := _wave
		_wave = null
		var tw := w.create_tween()
		tw.tween_property(_wave_light, "light_energy", 0.0, 0.8)
		tw.tween_callback(w.queue_free)
