extends Node3D

## CÂY TRĂNG (map Rừng đêm) – phần thưởng của trận Bướm đêm, đồng thời MỞ ĐƯỜNG sang nửa sau. Node đặt ngay gốc cây (cổ thụ trụi lá là con "Tree").
##   Lúc đánh: cây khô đen đứng ngay sau cổng gai `gate` phía bắc sân (đóng sẵn), Hồ Trăng tối om là phông nền sau lưng cây.
##   Hạ bướm → MỘT cảnh lia camera ~6 giây, người chơi không phải làm gì thêm (bản trước bắt Foxy ra thắp một ngọn đèn – thừa một bước):
##     bướm tan thành bụi sáng bay vào cây → hoa nở lan từ thân ra đầu cành, mặt hồ sau cây bừng sáng → gió cuốn cánh hoa thổi tới cổng, gai héo
##     → rễ cây bên trái rẽ ra (`veil`), cánh hoa rải dài theo lối mòn vừa lộ (`lane`), đi hết lối là sang nửa sau (`portal`) → ánh sáng từ tán cây bay về Foxy, vùng sáng rộng ra vĩnh viễn (`FireflySwarm.receive_moon`).
##   KHÔNG hiện chữ – trận chỉ có đúng một thông báo "Đã hạ Bướm Đêm!" (moth_arena.gd).
## Thân cây LIỀN, không có hốc: chui vào hốc cây phát sáng là hình ảnh dành riêng cho Cổ thụ Mẹ trước boss.
## Đã nở thì lưu lại (SaveManager) – vào lại là cảnh đã xong. Hình: tools/moon_tree_builder.gd.

signal bloomed

const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")
const BLOSSOMS := preload("res://assets/models/forest_night/moon_tree/blossoms.res")
const ATLAS := preload("res://assets/models/forest_night/moon_tree/blossom_atlas.png")
const TRUNK := preload("res://assets/models/forest_night/moon_tree/trunk.res")
const ROOT_VEIL := preload("res://components/firefly/root_veil.gd")
const PETAL_LANE := preload("res://components/firefly/petal_lane.gd")
const PETAL := preload("res://assets/models/forest_night/moon_tree/petal.png")
const BLOSSOM_SHADER := preload("res://assets/shaders/moon_blossom.gdshader")
const PETAL_SHADER := preload("res://assets/shaders/moon_petals.gdshader")
const LAKE_SHADER := preload("res://assets/shaders/moon_lake.gdshader")
const C_MOON := Color(1.0, 0.95, 0.82)
const C_DUST := Color(1.0, 0.85, 0.45)
const C_DEAD := Color(0.6, 0.57, 0.7)
const C_ALIVE := Color(1.6, 1.45, 1.55)
## Vỏ cây tự sáng nhẹ: lúc khô vẫn đọc ra dáng cây trong đêm, lúc sống thì ấm lên (điện thoại không có đèn điểm)
const E_DEAD := Color(0.022, 0.024, 0.045)
const E_ALIVE := Color(0.11, 0.085, 0.11)
## Cánh hoa rơi mãi quanh cây · cánh hoa theo luồng gió rồi nằm lại (cả hai chung 1 lượt vẽ)
const FALL_N := 45
const GUST_N := 60

@export var arena: NodePath
@export var portal: NodePath
@export var gate: NodePath
@export var veil: NodePath
@export var lane: NodePath
## Mặt hồ sau lưng cây: tâm và cỡ (x, z) so với gốc cây
@export var lake_at := Vector2(0, -14.5)
@export var lake_size := Vector2(47, 15)
## Mặt nước thấp hơn mặt đất bấy nhiêu mét
@export var water_drop := 0.6
@export var camera_zoom := 2.0

## Diễn biến (giây tính từ lúc camera bắt đầu lia): bụi tới cây, gió nổi, gió tới cổng, ánh sáng bay về Foxy
const DUST_TIME := 1.9
const GUST_AT := 0.9
const GATE_AT := 0.8
const LANE_AT := 0.25
const GIFT_AT := 1.5
const GIFT_TIME := 1.5
const CAM_HOLD := 4.8
## Camera nhìn lệch về phía lối mòn để thấy cả cây, cổng gai và rễ rẽ ra
const CAM_AT := Vector3(-3.0, 0, 3.0)

var done := false
var _gate: MothGate
var _blossom_mat: ShaderMaterial
var _petal_mat: ShaderMaterial
var _lake_mat: ShaderMaterial
var _bark: StandardMaterial3D
var _light: OmniLight3D
var _dust: MultiMeshInstance3D
var _dust_from := Vector3.ZERO
var _dust_to := Vector3.ZERO
var _dust_follow: Node3D      # bụi bay tới người này (Foxy) thay cho điểm cố định
var _dust_t := -1.0
var _dust_time := 1.0
var _player: Node3D


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		return
	done = SaveManager.is_cleared(self)
	_setup.call_deferred()


func _setup() -> void:
	_gate = get_node_or_null(gate) as MothGate
	var ar := get_node_or_null(arena)
	# thoát game đúng lúc đang diễn: bướm đã hạ thì vào lại coi như cây đã nở
	if ar and bool(ar.get("done")):
		done = true
	var p := get_node_or_null(portal) as RegionPortal
	if p:
		p.set_enabled(done)
	if done:
		_finish_look()
		var sw := get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm
		if sw:
			sw.keep_moon()
	elif ar:
		ar.connect("defeated", _on_moth_down.bind(ar))


# =====================================================================
# Diễn biến
# =====================================================================

func _on_moth_down(ar: Node) -> void:
	if done:
		return
	done = true
	SaveManager.mark_cleared(self)
	var from: Vector3 = ar.get("boss").global_position + Vector3.UP * 1.6
	await _wait(1.5)      # bướm ngất, thân tan thành bụi sáng
	_player = get_tree().get_first_node_in_group("player") as Node3D
	_look(CAM_AT, CAM_HOLD)
	_send_dust(from, global_position + Vector3.UP * 4.0, DUST_TIME)
	Sfx.play(&"day_night_switch", -4.0, 0.02, 1.25)
	await _wait(DUST_TIME)
	_bloom()


## Bụi sáng vừa chui vào thân: hoa nở → gió cánh hoa → gai ở cổng héo → rễ rẽ ra, lộ lối mòn → ánh sáng về với Foxy
func _bloom() -> void:
	Sfx.play(&"weapon_unlock", 0.0, 0.0, 0.8)
	Sfx.play_3d(&"heartbeat", global_position, 4.0, 0.0, 0.8)
	SUPPORT_FX.burst(self, global_position + Vector3.UP * 4.0, C_MOON, 50, 7.0, 0.36)
	var tw := create_tween().set_parallel()
	tw.tween_property(_bark, "albedo_color", C_ALIVE, 0.8)
	tw.tween_property(_bark, "emission", E_ALIVE, 0.8)
	tw.tween_property(_light, "light_energy", 5.0, 0.5)
	tw.tween_property(_light, "light_energy", 2.8, 1.6).set_delay(1.2)
	tw.tween_method(_set_bloom, 0.0, 1.0, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	(get_node("LakeGlow") as Node3D).visible = true
	tw.tween_method(_uniform.bind(_lake_mat, &"glow"), 0.0, 1.0, 1.4).set_delay(0.4)
	tw.tween_method(_uniform.bind(_lake_mat, &"front"), 0.0, 34.0, 2.2).set_delay(0.4)
	await _wait(GUST_AT)
	Sfx.play_3d(&"fan_tornado", global_position, -2.0, 0.02, 1.3)
	Sfx.play(&"bell_chime", 2.0, 0.0, 0.9)
	create_tween().tween_method(_uniform.bind(_petal_mat, &"gust"), 0.0, 1.0, 2.2)
	create_tween().tween_method(_uniform.bind(_petal_mat, &"show"), 0.0, 1.0, 1.0)
	await _wait(GATE_AT)
	if _gate:
		_gate.open()
	await _wait(LANE_AT)
	var v := get_node_or_null(veil)
	if v:
		v.call("part")
	var l := get_node_or_null(lane)
	if l:
		l.call("reveal")
	_open_portal()
	await _wait(GIFT_AT)
	_dust_follow = _player
	_send_dust(global_position + Vector3.UP * 6.0, global_position, GIFT_TIME)
	await _wait(GIFT_TIME * 0.9)
	var sw := get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm
	if sw:
		sw.receive_moon()
	if is_instance_valid(_player):
		SUPPORT_FX.ground_pulse(self, _player.global_position + Vector3.UP * 0.1, 5.2, C_MOON)
	Sfx.play(&"checkpoint", 0.0, 0.0, 1.2)
	bloomed.emit()


## Trạng thái đã nở (vào lại màn)
func _finish_look() -> void:
	_set_bloom(1.0)
	_bark.albedo_color = C_ALIVE
	_bark.emission = E_ALIVE
	_light.light_energy = 2.8
	(get_node("LakeGlow") as Node3D).visible = true
	_lake_mat.set_shader_parameter("glow", 1.0)
	_lake_mat.set_shader_parameter("front", 34.0)
	_petal_mat.set_shader_parameter("gust", 1.0)
	_petal_mat.set_shader_parameter("show", 1.0)
	if _gate:
		_gate.open_now()
	var v := get_node_or_null(veil)
	if v:
		v.call("open_now")
	var l := get_node_or_null(lane)
	if l:
		l.call("show_now")
	_open_portal()


func _open_portal() -> void:
	var p := get_node_or_null(portal) as RegionPortal
	if p:
		p.set_enabled(true)


func _set_bloom(k: float) -> void:
	_blossom_mat.set_shader_parameter("bloom", k)
	(get_node("Blossoms") as Node3D).visible = k > 0.0
	(get_node("Petals") as Node3D).visible = k > 0.0


static func _uniform(v: float, mat: ShaderMaterial, key: StringName) -> void:
	mat.set_shader_parameter(key, v)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, false).timeout


## Camera lướt tới cây, lùi xa cho thấy trọn cây + hồ + cổng gai, xong thì về lại Foxy
func _look(at: Vector3, hold: float) -> void:
	if _player == null or not _player.has_method("focus_camera_on") or _player.get("camera_focus_enabled") == false:
		return
	_player.call("set_camera_zoom", camera_zoom, 1.2)
	_player.call("focus_camera_on", global_position + at, hold, Callable(), 1.1)
	await _wait(1.1 + hold)
	if is_instance_valid(_player):
		_player.call("set_camera_zoom", 1.0, 1.1)


func _process(delta: float) -> void:
	if _dust_t >= 0.0:
		_update_dust(delta)
	if not done:
		return
	# hoa nằm giữa camera và Foxy thì rẽ ra
	var cam := get_viewport().get_camera_3d()
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if cam and _player:
		var near := _player.global_position.distance_to(global_position) < 14.0
		_blossom_mat.set_shader_parameter("eye_from", cam.global_position if near else Vector3(0, -999, 0))
		_blossom_mat.set_shader_parameter("eye_to", _player.global_position + Vector3.UP if near else Vector3(0, -998, 0))


# =====================================================================
# Bụi sáng bay: bướm → cây, rồi cây → Foxy (1 MultiMesh)
# =====================================================================

const DUST_N := 46

func _send_dust(from: Vector3, to: Vector3, sec: float) -> void:
	_dust_from = from
	_dust_to = to
	_dust_time = sec
	_dust_t = 0.0
	_dust.visible = true
	_update_dust(0.0)


func _update_dust(delta: float) -> void:
	_dust_t += delta / _dust_time
	if is_instance_valid(_dust_follow):
		_dust_to = _dust_follow.global_position + Vector3.UP * 1.2
	var cam := get_viewport().get_camera_3d()
	var face := cam.global_basis if cam else Basis.IDENTITY
	var side := (_dust_to - _dust_from).cross(Vector3.UP).normalized()
	for i in DUST_N:
		var u := float(i) / DUST_N
		var k := clampf((_dust_t - u * 0.42) / 0.58, 0.0, 1.0)
		var e := k * k * (3.0 - 2.0 * k)
		var a := u * 37.0
		var wob := sin(e * PI)
		var p := _dust_from.lerp(_dust_to, e) + Vector3.UP * wob * (2.2 + 1.6 * sin(a)) + side * wob * 2.6 * cos(a * 1.7)
		p += Vector3(cos(a + _dust_t * 9.0), sin(a * 1.3 + _dust_t * 7.0), sin(a + _dust_t * 8.0)) * 0.35 * (1.0 - e)
		var s := (0.45 + 0.35 * fposmod(a, 1.0)) * smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.9, 1.0, k))
		_dust.multimesh.set_instance_transform(i, Transform3D(face.scaled(Vector3.ONE * maxf(s, 0.001)), p))
	if _dust_t >= 1.0:
		_dust_t = -1.0
		_dust_follow = null
		_dust.visible = false


# =====================================================================
# Dựng hình
# =====================================================================

func _hide_from_fx(mi: GeometryInstance3D) -> void:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("xray_ignore")
	mi.add_to_group("no_highlight")
	mi.visible = false
	add_child(mi)


func _mesh(n: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.material_override = mat
	_hide_from_fx(mi)
	return mi


func _multi(n: String, mm: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.name = n
	mi.multimesh = mm
	mi.material_override = mat
	_hide_from_fx(mi)
	return mi


func _build() -> void:
	var tree := get_node_or_null("Tree") as Node3D
	var k := tree.scale.x if tree else 1.0
	# vật liệu vỏ cây riêng (cây khác trong map dùng chung vật liệu gốc)
	var bark := tree.find_child("Bark", true, false) as MeshInstance3D if tree else null
	_bark = (bark.material_override as StandardMaterial3D).duplicate() if bark else StandardMaterial3D.new()
	_bark.albedo_color = C_DEAD
	_bark.emission_enabled = true
	_bark.emission = E_DEAD
	if bark:
		bark.material_override = _bark
		bark.mesh = TRUNK
		var cs := CollisionShape3D.new()      # lấp chỗ hốc trong va chạm của cổ thụ
		var cyl := CylinderShape3D.new()
		cyl.radius = 2.3
		cyl.height = 4.0
		cs.shape = cyl
		cs.position = Vector3(0, 2.0, 0.2)
		tree.add_child(cs)
		var moss := tree.find_child("Moss", true, false) as Node3D
		if moss:
			moss.visible = false
	_blossom_mat = ShaderMaterial.new()
	_blossom_mat.shader = BLOSSOM_SHADER
	_blossom_mat.set_shader_parameter("atlas", ATLAS)
	_blossom_mat.set_shader_parameter("bloom", 0.0)
	_mesh("Blossoms", BLOSSOMS, _blossom_mat).scale = Vector3.ONE * k
	# mặt hồ sau lưng cây
	var pm := PlaneMesh.new()
	pm.size = lake_size + Vector2(4, 4)
	_lake_mat = ShaderMaterial.new()
	_lake_mat.shader = LAKE_SHADER
	_lake_mat.render_priority = 3
	_lake_mat.set_shader_parameter("centre", Vector2(global_position.x, global_position.z))
	_mesh("LakeGlow", pm, _lake_mat).position = Vector3(lake_at.x, -water_drop + 0.05, lake_at.y)
	_light = OmniLight3D.new()
	_light.name = "MoonLight"
	_light.light_color = Color(0.86, 0.9, 1.0)
	_light.light_energy = 0.0
	_light.omni_range = 15.0
	_light.omni_attenuation = 0.8
	_light.shadow_enabled = false
	_light.position = Vector3(0, 6.0, 3.5)
	add_child(_light)
	_build_petals(k)
	_build_dust()


## Cánh hoa: rơi mãi quanh cây + luồng gió thổi tới cổng rồi nằm lại (dày ở hai bên lối, thưa ở giữa)
func _build_petals(k: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 515
	_petal_mat = _petal_material()
	_petal_mat.set_shader_parameter("floor_y", global_position.y + 0.06)
	_petal_mat.set_shader_parameter("canopy", global_position + Vector3(0, 9.0 * k, 0))
	var q := QuadMesh.new()
	q.size = Vector2(0.34, 0.34)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = FALL_N + GUST_N
	for i in FALL_N + GUST_N:
		var at := Vector3(rng.randf_range(-9.0, 7.5), rng.randf_range(7.5, 12.5), rng.randf_range(-5.0, 6.0)) * k
		if i >= FALL_N:
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			at = Vector3(side * (0.4 + 4.6 * sqrt(rng.randf())), 0.06, rng.randf_range(5.5, 14.5))
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.7, 1.15)), at))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 0.0 if i < FALL_N else 1.0))
	mm.custom_aabb = AABB(Vector3(-14, -1, -8), Vector3(32, 14, 34))
	_multi("Petals", mm, _petal_mat)


static func _petal_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PETAL_SHADER
	m.set_shader_parameter("tex", PETAL)
	return m


static func _dust_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = FireflySwarm._dot_tex()
	m.albedo_color = Color(1.0, 0.88, 0.5)
	m.render_priority = 21
	return m


## ShaderWarmup: vật liệu vẽ theo cụm (MultiMesh)
static func warm_instanced_materials() -> Array[Material]:
	return [_petal_material(), _dust_mat()]


func _build_dust() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = DUST_N
	mm.custom_aabb = AABB(Vector3(-400, -20, -400), Vector3(800, 60, 800))
	_dust = _multi("Dust", mm, _dust_mat())
	_dust.top_level = true
	_dust.global_transform = Transform3D.IDENTITY
