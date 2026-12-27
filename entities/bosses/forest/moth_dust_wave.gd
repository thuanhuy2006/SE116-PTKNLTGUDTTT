class_name MothDustWave
extends Node3D

## Làn sóng phấn từ đòn quạt của Bướm đêm: chạy trên đất từ chân bướm ra `range_m` mét, nhìn thấy được để né (lướt ngang, hoặc
## lướt xuyên qua đầu sóng). Trúng: mất máu + vùng sáng co lại một phần tư (MothArena.foxy_struck).
## Chạy hết tầm thì phấn ĐỌNG lại `linger` giây: đứng trong đó cứ `drain_every` giây vùng sáng co thêm một nấc.

const SHADER := preload("res://assets/shaders/moth_dust.gdshader")
const EnemyFx := preload("res://entities/enemies/enemy_fx.gd")
const START := 1.0

var arena: Node
var range_m := 9.0
var speed := 10.5
var half_deg := 36.0
var damage := 10
var dim_part := 0.25
var linger := 3.0
var drain_every := 0.8

## Sóng lớn pha sương (MothPhantom): dài, hẹp hơn, vẽ nổi trên sương và xé sương dọc đường đi (group "fog_clearer")
var big := false
const BIG_RANGE := 27.0
const BIG_HALF := 19.0

var _front := START
var _t := 0.0
var _rest := -1.0
var _drain := 0.4
var _done := false
var _player: Node3D
var _floor_mat: ShaderMaterial
var _crest: MeshInstance3D
var _crest_mat: ShaderMaterial
static var _meshes := {}
static var _noise: Texture2D


## Dựng sẵn ảnh nhiễu + lưới lúc vào màn (MothArena gọi) – khỏi khựng ở nhát quạt đầu tiên
static func prewarm() -> void:
	_noise_tex()
	_mesh(9.0, deg_to_rad(36.0))
	_mesh(0.0, deg_to_rad(36.0) * 0.94)
	_mesh(BIG_RANGE, deg_to_rad(BIG_HALF))
	_mesh(0.0, deg_to_rad(BIG_HALF) * 0.94)


static func _noise_tex() -> Texture2D:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.seed = 5
		n.frequency = 0.03
		n.fractal_octaves = 3
		var img := n.get_seamless_image(128, 128)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise


static func warm_materials() -> Array[Material]:
	return [_material(false), _material(true)]


static func _material(crest: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("noise_tex", _noise_tex())
	m.set_shader_parameter("crest_mode", 1.0 if crest else 0.0)
	m.render_priority = 6 if crest else 5
	return m


## Nan quạt trên đất bán kính `r`, hoặc gờ đứng bán kính 1 cao 1 (r = 0). Trục giữa = +Z. Dựng một lần rồi dùng lại
static func _mesh(r: float, half: float) -> ArrayMesh:
	var key := "%.2f|%.3f" % [r, half]
	if _meshes.has(key):
		return _meshes[key]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var n := 20
	for i in n + 1:
		var u := float(i) / n
		var a := lerpf(-half, half, u)
		var d := Vector3(sin(a), 0, cos(a))
		if r > 0.0:
			v.append(d * 0.6)
			v.append(d * r)
		else:
			v.append(d)
			v.append(d + Vector3.UP)
		uv.append(Vector2(u, 0))
		uv.append(Vector2(u, 1))
		if i < n:
			var k := i * 2
			idx.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_meshes[key] = m
	return m


func _ready() -> void:
	add_to_group("moth_dust")
	if big:
		add_to_group("fog_clearer")
		range_m = BIG_RANGE
		half_deg = BIG_HALF
		speed = 12.5
		linger = 1.0
		drain_every = 99.0
		_drain = 99.0
	var half := deg_to_rad(half_deg)
	_floor_mat = _material(false)
	_crest_mat = _material(true)
	for m in [_floor_mat, _crest_mat]:
		m.set_shader_parameter("half_angle", half)
	if big:
		_floor_mat.render_priority = 13
		_floor_mat.set_shader_parameter("rest_amount", 0.22)   # ít phấn đọng: màn sương đã rối sẵn
		_crest_mat.render_priority = 14
	var fl := _mi(_mesh(range_m, half), _floor_mat)
	fl.position.y = 0.09
	_crest = _mi(_mesh(0.0, half * 0.94), _crest_mat)
	_apply()


func _mi(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("no_highlight")
	mi.add_to_group("xray_ignore")
	add_child(mi)
	return mi


func _apply() -> void:
	_floor_mat.set_shader_parameter("front", _front)
	_crest.scale = Vector3(_front, 2.6 if big else 1.5, _front)


func _physics_process(delta: float) -> void:
	_t += delta
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	if _rest < 0.0:
		var prev := _front
		_front = minf(range_m, _front + speed * delta)
		var tail := clampf((range_m - _front) / 1.5, 0.0, 1.0)
		_floor_mat.set_shader_parameter("wave", tail)
		_crest_mat.set_shader_parameter("wave", tail)
		_apply()
		if not _done and _player:
			_sweep(prev)
		if _front >= range_m:
			_rest = linger
			_crest.visible = false
		return
	_rest -= delta
	_floor_mat.set_shader_parameter("fade", clampf(_rest / 0.8, 0.0, 1.0))
	if _rest <= 0.0:
		queue_free()
		return
	if _rest > 0.5 and _player and _inside(_player.global_position):
		_drain -= delta
		if _drain <= 0.0:
			_drain = drain_every
			var sw := get_tree().get_first_node_in_group("firefly_swarm") as FireflySwarm
			if sw:
				sw.dim(0.125, _player.global_position + Vector3(0, 0.2, 0))


## NightFog hỏi: các lỗ sương dọc luồng đã quét, khép dần khi sóng đi qua
func fog_clear_points() -> Array[Vector4]:
	var out: Array[Vector4] = []
	if not big:
		return out
	var d := 2.0
	while d < _front + 1.0:
		var age := (_front - d) / speed + (linger - _rest if _rest >= 0.0 else 0.0)
		var k := clampf(1.0 - (age - 0.6) / 1.4, 0.0, 1.0)
		if k > 0.02:
			var p := global_transform * Vector3(0, 0, d)
			out.append(Vector4(p.x, p.z, d * tan(deg_to_rad(half_deg)) + 2.0, k))
		d += 3.5
	return out


## Đầu sóng còn đang chạy
func running() -> bool:
	return _rest < 0.0


func _local(p: Vector3) -> Vector3:
	var l := to_local(p)
	l.y = 0.0
	return l


func _inside(p: Vector3) -> bool:
	var l := _local(p)
	var r := l.length()
	return r > 1.0 and r < _front and absf(atan2(l.x, l.z)) < deg_to_rad(half_deg * 0.9) and absf(p.y - global_position.y) < 1.6


func _sweep(prev: float) -> void:
	var l := _local(_player.global_position)
	var r := l.length()
	if r < prev - 0.7 or r > _front + 0.25:
		return
	if r > 0.5 and absf(atan2(l.x, l.z)) > deg_to_rad(half_deg):
		return
	if absf(_player.global_position.y - global_position.y) > 2.2:
		return
	if EnemyFx.player_state(_player) in ["dash", "attack_dash"]:
		return   # đang lướt: xuyên qua đầu sóng
	_done = true
	if arena:
		arena.call("foxy_struck", global_position, damage, dim_part, 0.0)
