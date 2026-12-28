class_name NightFog
extends Node3D

## Sương dày ban đêm phủ vùng `rect` (x0, z0, x1, z1 – mét thế giới) ở độ cao `floor_y`.
## Ban ngày tan dần. Khoét lỗ sáng quanh Foxy (bán kính `player_radius`) và quanh mọi node thuộc group
## "fog_clearer" có hàm `fog_clear_points() -> Array[Vector4]` (x, z, bán kính, độ trong; độ trong + 1 = ánh trăng, sương quanh lỗ ánh bạc) – ví dụ đàn đom đóm.
## Hai lớp mặt phẳng (thấp dày, cao mỏng) để nhìn từ camera nghiêng vẫn có chiều sâu.

const SHADER := preload("res://assets/shaders/night_fog.gdshader")
## Bản sương cuộn 1 lớp (Rừng đêm: `tall` hoặc `custom_layers`); sương mỏng của map cũ vẫn dùng SHADER
const SHADER_ROLL := preload("res://assets/shaders/night_fog_v2.gdshader")
const ROLL_HEIGHT := 8.0      # mặt phẳng sương cao hơn ngọn cây
const ROLL_EDGE := 4.0        # = `edge` trong shader
const ROLL_PAD := 3.0         # = `north_pad`
const MAX_HOLES := 64
const EDGE := 3.0      # = `edge` trong shader

@export var rect := Vector4(0, 0, 20, 20)
@export var floor_y := 1.0
@export var density := 0.92
## Màu sương (mặc định như shader – map Rừng đêm dùng xanh lam tối)
@export var fog_color := Color(0.5, 0.56, 0.7)
## Sương đặc như bóng tối (0..1) + thêm lớp cao che cả tán cây – map Rừng đêm: không có ánh sáng thì không thấy đường
@export_range(0.0, 1.0) var solid := 0.0
@export var tall := false
## Vùng sương hướng dẫn (map Rừng đêm): không "cắn" khi Foxy đi trong đó không có ánh sáng
@export var harmless := false
## Sương quanh nguồn sáng (đom đóm, đèn) ánh màu ấm – a = độ mạnh (0 = tắt)
@export var light_tint := Color(1.0, 0.8, 0.45, 0.0)
## Lỗ quanh Foxy (0 = sương phủ kín cả Foxy – chỉ có đom đóm / vật phát sáng soi đường)
@export var player_radius := 3.2
@export var fade_speed := 1.2
## Góc chúc camera (độ) – để lỗ sương nằm đúng trên đầu Foxy khi nhìn nghiêng
@export var camera_pitch_deg := 50.0

## Sương lúc có lúc không (trận Bướm đêm): `level` 0..1 nhân vào độ dày, `dynamic` để đèn / đom đóm hỏi theo từng lúc
var level := 1.0
var dynamic := false
## Tự đặt lớp sương [[độ cao, độ đặc, lệch nhiễu], …] thay cho bộ mặc định – ít lớp hơn thì nhẹ hơn
var custom_layers: Array = []

var _mats: Array[ShaderMaterial] = []
var _layers: Array = []        # [độ cao, độ đặc, lệch nhiễu]
var _fade := 0.0
var _player: Node3D
var _rolling := false
var _trail := Vector3.INF      # chỗ Foxy vừa đi qua: sương khép lại chậm sau lưng


func _ready() -> void:
	add_to_group("night_fog")
	if tall or not custom_layers.is_empty():
		_build_rolling()
		return
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 3
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	var size := Vector2(rect.z - rect.x, rect.w - rect.y)
	var center := Vector3((rect.x + rect.z) / 2.0, 0, (rect.y + rect.w) / 2.0)
	# Lớp thấp ở 2,4 m: cao hơn vách bụi mê cung và cả đầu Foxy (che kín khi không có đom đóm)
	var layers := [[2.4, density, 0.0], [3.6, density * 0.6, 0.37]]
	if tall:
		layers = [[2.2, density, 0.0], [5.0, density, 0.37], [9.0, density, 0.71]]
	if not custom_layers.is_empty():
		layers = custom_layers
	_layers = layers
	for i in layers.size():
		var mi := MeshInstance3D.new()
		mi.name = "FogLayer%d" % i
		var pm := PlaneMesh.new()
		pm.size = size
		pm.subdivide_width = 0
		pm.subdivide_depth = 0
		mi.mesh = pm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("noise_tex", tex)
		m.set_shader_parameter("rect", rect)
		m.set_shader_parameter("density", layers[i][1])
		m.set_shader_parameter("fog_color", fog_color)
		m.set_shader_parameter("solid", solid)
		m.set_shader_parameter("light_tint", light_tint)
		m.set_shader_parameter("noise_offset", layers[i][2])
		m.set_shader_parameter("hole_shift_z", (layers[i][0] - 0.8) / tan(deg_to_rad(camera_pitch_deg)))
		m.render_priority = 10 + i
		mi.material_override = m
		mi.top_level = true
		add_child(mi)
		mi.global_position = center + Vector3(0, floor_y + layers[i][0], 0)
		_mats.append(m)
	_fade = level if DayNight.is_night else 0.0
	_apply_fade()


func _build_rolling() -> void:
	_rolling = true
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.011
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.45
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.generate_mipmaps = true
	tex.noise = noise
	var pm := PlaneMesh.new()
	pm.size = Vector2(rect.z - rect.x, rect.w - rect.y) + Vector2(24, 24)     # nhìn nghiêng: mép sương chiếu lệch ra ngoài rect
	pm.subdivide_width = int(pm.size.x)       # lưới ~1 m: vùng sáng tính ở đỉnh
	pm.subdivide_depth = int(pm.size.y)
	var m := ShaderMaterial.new()
	m.shader = SHADER_ROLL
	m.set_shader_parameter("noise_tex", tex)
	m.set_shader_parameter("rect", rect)
	m.set_shader_parameter("ground_y", floor_y)
	m.set_shader_parameter("density", minf(1.0, density + 0.04))
	m.set_shader_parameter("north_pad", ROLL_PAD)
	m.set_shader_parameter("deep", Color(fog_color.r * 0.45, fog_color.g * 0.48, fog_color.b * 0.58))
	m.set_shader_parameter("mid", fog_color)
	m.set_shader_parameter("crest", fog_color.lerp(Color(0.8, 0.9, 1.0), 0.5))
	m.render_priority = 12
	var mi := MeshInstance3D.new()
	mi.name = "FogLayer0"
	mi.mesh = pm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("xray_ignore")
	mi.add_to_group("no_highlight")
	mi.top_level = true
	add_child(mi)
	mi.global_position = Vector3((rect.x + rect.z) / 2.0, floor_y + ROLL_HEIGHT, (rect.y + rect.w) / 2.0)
	_mats.append(m)
	_fade = level if DayNight.is_night else 0.0
	_apply_fade()


## Sương tràn ra khắp vùng từ điểm `from` trong `sec` giây (hiện đủ dày ngay, chỉ mép là chạy)
func spill(from: Vector3, sec: float) -> void:
	level = 1.0
	_fade = 1.0
	_apply_fade()
	var far := Vector2(rect.z - rect.x, rect.w - rect.y).length() + 6.0
	for m in _mats:
		m.set_shader_parameter("spread_c", Vector2(from.x, from.z))
	var tw := create_tween()
	tw.tween_method(func(r: float) -> void:
		for m in _mats:
			m.set_shader_parameter("spread", r), 1.0, far, sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		for m in _mats:
			m.set_shader_parameter("spread", 9999.0))


func _process(delta: float) -> void:
	var target := level if DayNight.is_night else 0.0
	if not is_equal_approx(_fade, target):
		_fade = move_toward(_fade, target, fade_speed * delta)
		_apply_fade()
	if _fade <= 0.001:
		return
	var holes: Array[Vector4] = []
	if _player == null or not is_instance_valid(_player):
		var ps := get_tree().get_nodes_in_group("player")
		_player = ps[0] if ps.size() > 0 else null
	if _player and player_radius > 0.0:
		holes.append(Vector4(_player.global_position.x, _player.global_position.z, player_radius, 0.95))
	for n in get_tree().get_nodes_in_group("fog_clearer"):
		if n.has_method("fog_clear_points"):
			for h: Vector4 in n.fog_clear_points():
				if holes.size() >= MAX_HOLES:
					break
				# chỉ lấy lỗ chạm vùng sương này (map nhiều vùng sương, nhiều đèn – không để tràn MAX_HOLES)
				if h.x + h.z < rect.x or h.x - h.z > rect.z or h.y + h.z < rect.y or h.y - h.z > rect.w:
					continue
				holes.append(h)
	if _rolling and _player:
		var pp := _player.global_position
		_trail = pp if _trail == Vector3.INF or _trail.distance_to(pp) > 12.0 else _trail.lerp(pp, 1.0 - exp(-1.8 * delta))
		var sw := get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm
		if sw and sw.is_lit() and holes.size() < MAX_HOLES:
			holes.append(Vector4(_trail.x, _trail.z, sw.radius() * 0.7, 0.8 + (1.0 if sw.moon_light else 0.0)))
	var arr := PackedVector4Array()
	arr.resize(MAX_HOLES)
	for i in holes.size():
		arr[i] = holes[i]
	for m in _mats:
		m.set_shader_parameter("holes", arr)
		m.set_shader_parameter("hole_count", holes.size())


func _apply_fade() -> void:
	for m in _mats:
		m.set_shader_parameter("fade", _fade)
	for c in get_children():
		if c is MeshInstance3D:
			c.visible = _fade > 0.001


## Sương NHÌN THẤY dày tới đâu ở điểm mặt đất p (0 = trong, 1 = kín; không tính lỗ sáng). Khác với "nằm trong `rect`":
## mép vùng sương mỏng dần 3 m, và các lớp treo cao nhìn từ camera nghiêng bị lệch về phía bắc – dải sát mép nam trông như
## không có sương. Luật chơi (đom đóm tàn, mất tỉnh táo) phải theo con số này chứ không theo `rect`.
func thickness_at(p: Vector3) -> float:
	if _rolling:
		var ed := minf(minf(p.x - rect.x, rect.z - p.x), minf(p.z - rect.y + ROLL_PAD, rect.w - p.z))
		return smoothstep(0.0, ROLL_EDGE, ed) * _fade
	var open := 1.0
	for l: Array in _layers:
		var z: float = p.z + (l[0] - 0.8) / tan(deg_to_rad(camera_pitch_deg))
		var e := minf(minf(p.x - rect.x, rect.z - p.x), minf(z - rect.y, rect.w - z))
		open *= 1.0 - l[1] * smoothstep(0.0, EDGE, e)
	return (1.0 - open) * _fade


## Điểm (x, z) có đang bị sương che không (dùng cho test / AI)
func is_foggy() -> bool:
	return _fade > 0.5
