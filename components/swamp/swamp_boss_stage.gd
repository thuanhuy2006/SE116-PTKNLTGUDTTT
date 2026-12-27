class_name SwampBossStage
extends Node3D

## Sân đấu boss Đầm lầy (màn `levels/swamp/swamp_boss.tscn`), dựng lúc `_ready` (không lưu vào scene):
##  - HANG Ổ quanh gốc (pha 1): nền bùn rêu tròn bán kính `den_radius`, vách đá dựng vòng quanh (hở lối vào phía nam –
##    hành lang tới SpawnPoint), vũng bùn bóng, nấm phát quang, rễ đước rủ, đom đóm. Va chạm: sàn + vòng tường.
##  - SÔNG NGẦM ở `river_center` (pha 2): mặt nước chảy (shader), vách hang hai bờ + đước trôi ngược (bè đứng yên – cảnh
##    hai bờ và khúc gỗ trôi về +Z nên trông như bè xuôi dòng về bắc), BÈ (`SwampRaft`) + 4 KHIÊN gỗ không phá được
##    (group "raft_shield", layer `SHIELD_LAYER` – đạn phun của boss dò riêng layer này; group "bullet_pass_through" – đạn
##    Súng của Foxy bay qua).
## API cho boss: `raft_center()`, `collapse_den()` (rung + đá rơi lúc chuyển pha), `start_river()`.

const SHIELD_LAYER := 1 << 9
const ROCKS := ["res://assets/models/jungle/rock/rock_a_mesh.tres", "res://assets/models/jungle/rock/rock_b_mesh.tres",
		"res://assets/models/jungle/rock/rock_c_mesh.tres", "res://assets/models/jungle/rock/pillar_a_mesh.tres",
		"res://assets/models/jungle/rock/pillar_b_mesh.tres", "res://assets/models/jungle/rock/pillar_c_mesh.tres"]
const MANGROVES := ["res://assets/models/swamp/mangrove/mangrove_s.tscn", "res://assets/models/swamp/mangrove/mangrove_m.tscn"]
const WATER_SHADER := """
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
uniform vec4 deep : source_color = vec4(0.03, 0.045, 0.06, 1.0);
uniform vec4 shallow : source_color = vec4(0.08, 0.1, 0.1, 1.0);
uniform vec4 foam : source_color = vec4(0.55, 0.58, 0.55, 1.0);
uniform float flow = 3.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = wp.xz * vec2(0.35, 0.12) - vec2(0.0, TIME * flow * 0.12);
	float a = n(p) * 0.6 + n(p * 2.3 + 7.0) * 0.4;
	float streak = smoothstep(0.62, 0.8, n(vec2(wp.x * 0.9, wp.z * 0.08 - TIME * flow * 0.08)));
	float edge = smoothstep(13.0, 16.5, abs(wp.x - NODE_POSITION_WORLD.x));
	ALBEDO = mix(deep.rgb, shallow.rgb, a * 0.8) + foam.rgb * (streak * 0.12 + edge * 0.18);
	ROUGHNESS = 0.3;
	METALLIC = 0.0;
	SPECULAR = 0.35;
	NORMAL_MAP = normalize(vec3(n(p * 3.0) - 0.5, n(p * 3.0 + 3.1) - 0.5, 4.0)) * 0.5 + 0.5;
}
"""

const OUTER_GROUND_SHADER := """
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float hole_r = 24.0;
uniform vec4 tint : source_color = vec4(0.42, 0.37, 0.3, 1.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (length(wp.xz) < hole_r) { discard; }
	// tối dần ra xa hang – mép nền chìm vào bóng tối
	float fade = 1.0 - smoothstep(30.0, 70.0, length(wp.xz));
	ALBEDO = texture(tex, wp.xz * 0.16).rgb * tint.rgb * (0.25 + 0.75 * fade);
	ROUGHNESS = 0.9;
}
"""

@export var den_radius := 22.0
@export var entrance_length := 14.0
## Sông ngầm nằm ngay DƯỚI hang ổ: lúc chuyển pha nền hang sụp, Foxy rơi thẳng xuống bè (không cắt cảnh)
@export var river_center := Vector3(0, -32, 0)
@export var river_speed := 5.0
@export var drift_span := 80.0

var speed := 5.0   # đọc bởi SwampRaft (group "swamp_drift") cho bọt / vệt sóng
var _rng := RandomNumberGenerator.new()
const TILE := 2.6
const TILE_H := 1.2
var _tiles: MultiMeshInstance3D
var _tile_rest: Array[Transform3D] = []
var _floor_shape: CollisionShape3D
var _floor_props: Array[Node3D] = []
var _collapse_at := Vector3.ZERO
var _collapse_t := -1.0
var _tile_fall: Array = []   # [delay, spin axis, spin speed, drift]
var _cracks: Array[MeshInstance3D] = []
var _raft_tilt_tw: Tween
const RIPPLE_SPEED := 16.0
var _drifting: Array[Node3D] = []
var _raft: Node3D
var _river_on := true
var _river_shown := false   # nền đã nứt → sông phải hiện
var _den: Node3D
var _river: Node3D
var _den_far: Array[Node3D] = []   # vách / đước nửa bắc hang: không bao giờ che camera → gộp được
var _rock_mat: StandardMaterial3D
var _gm: Node = null


func _ready() -> void:
	_rng.seed = 7351
	_gm = get_tree().root.get_node_or_null("GameManager")
	add_to_group("swamp_drift")
	speed = river_speed
	_rock_mat = StandardMaterial3D.new()
	_rock_mat.albedo_texture = load("res://assets/textures/swamp/swamp_rock.jpg")
	_rock_mat.albedo_color = Color(0.52, 0.5, 0.45)
	_rock_mat.uv1_triplanar = true
	_rock_mat.uv1_scale = Vector3.ONE * 0.35
	_rock_mat.roughness = 0.95
	_build_den()
	_build_river()
	_batch_scenery()


func raft_center() -> Vector3:
	return river_center


## Bè đã chở Foxy trên sông: hang ở tít trên cao, ngoài khung hình → thôi vẽ (kể cả bóng)
func start_river() -> void:
	_river_on = true
	_river.visible = true
	_den.visible = false


func _process(delta: float) -> void:
	if _collapse_t >= 0.0:
		_update_collapse(delta)
	# pha 1 không thấy sông (nằm dưới nền hang) – ẩn đi, nhưng chỉ sau khi màn tải đóng: lúc đó vật liệu của nó đã vẽ trước
	if not _river_shown and _river.visible:
		if not (is_instance_valid(_gm) and bool(_gm.call(&"is_loading_open"))):
			_river.visible = false
	if not _river_on or not _river.visible:
		return
	var half := drift_span * 0.5
	for n in _drifting:
		var z := n.position.z + river_speed * delta
		if z > river_center.z + half:
			z -= drift_span
		n.position.z = z


# ------------------------------------------------------------------ HANG Ổ

func _build_den() -> void:
	var den := Node3D.new()
	den.name = "Den"
	add_child(den)
	_den = den
	# nền bùn rêu: hang tròn = các mảng đá (MultiMesh) sụp được lúc chuyển pha; hành lang vào = nền liền
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = load("res://assets/textures/swamp/swamp_mud_moss.png")
	fm.albedo_color = Color(0.6, 0.53, 0.42)
	fm.uv1_triplanar = true
	fm.uv1_world_triplanar = true
	fm.uv1_scale = Vector3.ONE * 0.16
	fm.roughness = 0.85
	var gap0 := sin(deg_to_rad(15.0)) * den_radius
	var tiles: Array[Transform3D] = []
	var n := int(ceil((den_radius + 2.5) / TILE))
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			var c := Vector3(ix * TILE, -TILE_H * 0.5, iz * TILE)
			if Vector2(c.x, c.z).length() > den_radius + 2.5:
				continue
			if c.z > den_radius - 1.5 and absf(c.x) < gap0 + 2.0:
				continue
			tiles.append(Transform3D(Basis.IDENTITY.rotated(Vector3.UP, _rng.randf_range(-0.02, 0.02)), c))
	_tiles = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(TILE + 0.02, TILE_H, TILE + 0.02)
	mm.mesh = bm
	mm.instance_count = tiles.size()
	for i in tiles.size():
		mm.set_instance_transform(i, tiles[i])
	_tiles.multimesh = mm
	_tiles.material_override = fm
	den.add_child(_tiles)
	_tile_rest = tiles
	var corridor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(gap0 * 2.0 + 8.0, entrance_length + 4.0)
	corridor.mesh = pm
	corridor.material_override = fm
	corridor.position = Vector3(0, 0, den_radius + entrance_length * 0.5)
	den.add_child(corridor)
	# nền ngoài hang (sau vách đá, quanh hành lang): che kín lòng sông ngầm bên dưới – trừ vòng nền sụp được
	var outer := MeshInstance3D.new()
	var om := PlaneMesh.new()
	om.size = Vector2(260.0, 260.0)
	outer.mesh = om
	var osm := ShaderMaterial.new()
	var osh := Shader.new()
	osh.code = OUTER_GROUND_SHADER
	osm.shader = osh
	osm.set_shader_parameter("tex", load("res://assets/textures/swamp/swamp_mud_moss.png"))
	osm.set_shader_parameter("hole_r", den_radius + 2.4)
	outer.material_override = osm
	outer.position = Vector3(0, -0.03, 0)
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	den.add_child(outer)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	den.add_child(floor_body)
	_floor_shape = CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(den_radius * 2.0 + 6.0, 1.0, den_radius * 2.0 + 6.0)
	_floor_shape.shape = fb
	_floor_shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(_floor_shape)
	_box(floor_body, Vector3(gap0 * 2.0 + 8.0, 1.0, entrance_length + 4.0), Vector3(0, -0.5, den_radius + entrance_length * 0.5 + 0.5))
	# vòng tường (hở lối vào phía nam, góc ±14°)
	var walls := StaticBody3D.new()
	walls.collision_layer = 1
	den.add_child(walls)
	var seg := 40
	for i in seg:
		var a := TAU * (float(i) + 0.5) / seg
		if absf(wrapf(a, -PI, PI)) < deg_to_rad(15.0):
			continue
		var p := Vector3(sin(a), 0, cos(a)) * (den_radius + 0.6)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(TAU * (den_radius + 0.6) / seg + 0.5, 8.0, 1.2)
		cs.shape = bs
		cs.position = p + Vector3.UP * 4.0
		cs.rotation.y = a
		walls.add_child(cs)
	# hành lang vào: 2 vách + vách cuối sau SpawnPoint
	var gap := sin(deg_to_rad(15.0)) * den_radius
	for sx in [-1.0, 1.0]:
		_box(walls, Vector3(1.2, 8.0, entrance_length + 2.0), Vector3(sx * (gap + 0.6), 4.0, den_radius + entrance_length * 0.5 - 1.0))
	_box(walls, Vector3(gap * 2.0 + 2.4, 8.0, 1.2), Vector3(0, 4.0, den_radius + entrance_length + 0.6))
	# vách đá nhìn thấy
	for i in 54:
		var a := TAU * float(i) / 54.0 + _rng.randf_range(-0.04, 0.04)
		if absf(wrapf(a, -PI, PI)) < deg_to_rad(13.0):
			continue
		var r := den_radius + _rng.randf_range(1.2, 3.4)
		# nửa phía nam (phía camera) thấp hơn để không che sân đấu
		var south := clampf(cos(a), 0.0, 1.0)
		_rock(den, Vector3(sin(a) * r, -0.4 - south * 1.5, cos(a) * r), _rng.randf_range(7.0, 12.0) * (1.0 - south * 0.45), i % 3 == 0 and south < 0.3)
		if cos(a) < 0.1:
			_den_far.append(den.get_child(-1) as Node3D)
	for z in range(int(den_radius) + 1, int(den_radius + entrance_length) + 3, 2):
		for sx in [-1.0, 1.0]:
			_rock(den, Vector3(sx * (gap + _rng.randf_range(1.8, 2.8)), -0.9, float(z)), _rng.randf_range(4.0, 6.0), false)
	_rock(den, Vector3(0, -0.4, den_radius + entrance_length + 2.5), 11.0, false)
	# nấm phát quang + đèn
	for i in 9:
		var a := TAU * float(i) / 9.0 + 0.3
		if absf(wrapf(a, -PI, PI)) < deg_to_rad(20.0):
			continue
		var base := Vector3(sin(a), 0, cos(a)) * (den_radius - 1.2)
		var holder := Node3D.new()
		holder.position = base
		den.add_child(holder)
		_mushrooms(holder, Vector3.ZERO)
		MeshMerge.merge(holder)
		_floor_props.append(holder)
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI * 0.25
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.42)
		l.light_energy = 1.4
		l.omni_range = 14.0
		l.position = Vector3(sin(a), 0, cos(a)) * (den_radius - 2.0) + Vector3.UP * 2.0
		den.add_child(l)
	# đước rủ quanh vách (ngoài vòng)
	for i in 14:
		var a := TAU * float(i) / 14.0
		if absf(wrapf(a, -PI, PI)) < deg_to_rad(18.0):
			continue
		_mangrove(den, Vector3(sin(a), 0, cos(a)) * (den_radius + 4.5), _rng.randf_range(1.2, 1.8))
		if cos(a) < 0.1:
			_den_far.append(den.get_child(-1) as Node3D)
	_fireflies(den, Vector3(0, 2.5, 0), Vector3(den_radius, 2.0, den_radius))


## Boss giáng xuống: vết nứt tối lan ra từ `at` (mọc dài dần trong 0,5 s) + bụi bốc lên dọc vết nứt
func crack_floor(at: Vector3) -> void:
	_show_river()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.04, 0.03, 0.02)
	m.roughness = 1.0
	for i in 12:
		# mỗi vết nứt = 3–5 đoạn gấp khúc, mảnh dần ra ngoài, mọc dài lần lượt
		var a := TAU * float(i) / 12.0 + _rng.randf_range(-0.2, 0.2)
		var p := Vector3(at.x, 0.03, at.z)
		var w := _rng.randf_range(0.35, 0.5)
		var t0 := _rng.randf_range(0.0, 0.12)
		for k in _rng.randi_range(3, 5):
			a += _rng.randf_range(-0.5, 0.5)
			var length := _rng.randf_range(2.0, 4.5)
			var dir := Vector3(sin(a), 0, cos(a))
			var crack := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(w, 0.05, 1.0)
			crack.mesh = bm
			crack.material_override = m
			add_child(crack)
			crack.global_position = p
			crack.rotation.y = a
			crack.scale = Vector3(1, 1, 0.01)
			_cracks.append(crack)
			var tw := crack.create_tween().set_parallel(true)
			tw.tween_property(crack, "scale:z", length + w, 0.16).set_delay(t0)
			tw.tween_property(crack, "global_position", p + dir * length * 0.5, 0.16).set_delay(t0)
			t0 += 0.13
			p += dir * length
			w *= 0.72
			if (p - Vector3(at.x, 0.03, at.z)).length() > den_radius - 1.0:
				break
		_dust_puff(p + Vector3.UP * 0.1, 6)
	_dust_puff(Vector3(at.x, 0.1, at.z), 30)


## Nền hang sụp: tắt va chạm nền, từng mảng rơi xuống lòng sông theo sóng lan từ `at` ra ngoài (RIPPLE_SPEED m/s) –
## trả về thời gian tới khi mảng xa nhất bắt đầu rơi
func collapse_den(at: Vector3) -> float:
	if _tiles == null:
		return 0.0
	_show_river()
	_collapse_at = at
	_collapse_t = 0.0
	_floor_shape.disabled = true
	_tile_fall.clear()
	var far := 0.0
	for tr in _tile_rest:
		var d := Vector2(tr.origin.x - at.x, tr.origin.z - at.z).length()
		far = maxf(far, d)
		var axis := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-1, 1)).normalized()
		_tile_fall.append([d / RIPPLE_SPEED + _rng.randf_range(0.0, 0.18), axis, _rng.randf_range(1.0, 3.0)])
	for c in _cracks:
		if is_instance_valid(c):
			c.queue_free()
	_cracks.clear()
	set_process(true)
	return far / RIPPLE_SPEED


func _show_river() -> void:
	_river_shown = true
	_river.visible = true


## Mảng nền dưới chỗ `pos` bắt đầu rơi sau bao lâu kể từ lúc sụp
func drop_delay(at: Vector3, pos: Vector3) -> float:
	return Vector2(pos.x - at.x, pos.z - at.z).length() / RIPPLE_SPEED + 0.1


## Bè chòng chành khi boss bám / trèo lên (cộng thêm vào nhịp bập bềnh của bè)
func tilt_raft(rot: Vector3, time: float) -> void:
	if _raft == null:
		return
	if _raft_tilt_tw != null and _raft_tilt_tw.is_valid():
		_raft_tilt_tw.kill()
	_raft_tilt_tw = create_tween()
	_raft_tilt_tw.tween_property(_raft, "extra_tilt", rot, time).set_trans(Tween.TRANS_SINE)


func _update_collapse(delta: float) -> void:
	_collapse_t += delta
	var mm := _tiles.multimesh
	var all_gone := true
	for i in _tile_rest.size():
		var f: Array = _tile_fall[i]
		var t := _collapse_t - float(f[0])
		var tr := _tile_rest[i]
		if t <= 0.0:
			# rung nhẹ trước khi sụp
			var jig := Vector3(0, sin(_collapse_t * 60.0 + i) * 0.04, 0) if t > -0.35 else Vector3.ZERO
			mm.set_instance_transform(i, Transform3D(tr.basis, tr.origin + jig))
			all_gone = false
			continue
		if t > 3.0:
			continue
		all_gone = false
		var drop := 0.5 * 40.0 * t * t
		var b := tr.basis.rotated(f[1], float(f[2]) * t)
		mm.set_instance_transform(i, Transform3D(b, tr.origin + Vector3(0, -drop, 0)))
	for p in _floor_props:
		if not is_instance_valid(p):
			continue
		var t2 := _collapse_t - drop_delay(_collapse_at, p.global_position)
		if t2 > 0.0:
			p.position.y = -0.5 * 40.0 * t2 * t2
			if p.position.y < -40.0:
				p.visible = false
	if all_gone:
		_collapse_t = -1.0
		_tiles.visible = false


func _dust_puff(at: Vector3, n: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = n
	p.lifetime = 1.4
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -1.5, 0)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	var sm := SphereMesh.new()
	sm.radial_segments = 12   # cầu mặc định của Godot 4.224 tam giác – nhân số hạt thì rất nặng
	sm.rings = 6
	sm.radius = 0.35
	sm.height = 0.7
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.42, 0.36, 0.28, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = m
	p.mesh = sm
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


# ------------------------------------------------------------------ SÔNG NGẦM

func _build_river() -> void:
	var rv := Node3D.new()
	rv.name = "River"
	add_child(rv)
	_river = rv
	rv.position = river_center
	var water := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(56.0, drift_span + 40.0)
	pm.subdivide_width = 4
	pm.subdivide_depth = 8
	water.mesh = pm
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = WATER_SHADER
	sm.shader = sh
	sm.set_shader_parameter("flow", river_speed)
	water.material_override = sm
	rv.add_child(water)
	# bè + khiên
	_raft = SwampRaft.new()
	_raft.name = "Raft"
	_raft.set("size", Vector2(22.0, 18.0))
	_raft.set("deck_y", 0.5)
	_raft.set("crates", false)
	rv.add_child(_raft)
	for p in [Vector3(-6.5, 0.5, -6.2), Vector3(0, 0.5, -7.0), Vector3(6.5, 0.5, -6.2), Vector3(0, 0.5, 2.4)]:
		make_shield(rv, p)
	# vách hang hai bờ + đước – trôi về +Z
	for i in 28:
		for sx in [-1.0, 1.0]:
			var z := -drift_span * 0.5 + drift_span * float(i) / 28.0 + _rng.randf_range(-1.0, 1.0)
			var holder := Node3D.new()
			holder.position = Vector3(sx * _rng.randf_range(16.0, 19.5), -0.8, z)
			rv.add_child(holder)
			_rock(holder, Vector3.ZERO, _rng.randf_range(6.0, 10.0), _rng.randf() < 0.35)
			(holder.get_child(0) as MeshInstance3D).material_override = _bank_mat()
			_drifting.append(holder)
	for i in 10:
		for sx in [-1.0, 1.0]:
			var holder := Node3D.new()
			holder.position = Vector3(sx * _rng.randf_range(20.0, 23.0), 0.0, -drift_span * 0.5 + drift_span * (float(i) + 0.5) / 10.0)
			rv.add_child(holder)
			_mangrove(holder, Vector3.ZERO, _rng.randf_range(1.4, 2.0))
			_drifting.append(holder)
	# khúc gỗ / bèo trôi giữa dòng (ngoài bè)
	var logm := StandardMaterial3D.new()
	logm.albedo_texture = load("res://assets/textures/swamp/mangrove_bark.png")
	logm.albedo_color = Color(0.5, 0.42, 0.32)
	for i in 8:
		var holder := Node3D.new()
		var sx := -1.0 if i % 2 == 0 else 1.0
		holder.position = Vector3(sx * _rng.randf_range(12.5, 14.5), 0.05, -drift_span * 0.5 + drift_span * float(i) / 8.0)
		rv.add_child(holder)
		var lg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35
		cm.bottom_radius = 0.42
		cm.height = _rng.randf_range(3.0, 5.0)
		lg.mesh = cm
		lg.material_override = logm
		lg.rotation = Vector3(PI * 0.5, _rng.randf() * TAU, 0)
		holder.add_child(lg)
		_drifting.append(holder)
	# vật trôi sát mạn bè (bèo, lau sậy, mảng bọt) – trôi ngang qua bè liên tục → cảm giác bè đang xuôi dòng
	var pad := StandardMaterial3D.new()
	pad.albedo_color = Color(0.22, 0.36, 0.18)
	pad.roughness = 0.5
	var flower := StandardMaterial3D.new()
	flower.albedo_color = Color(0.95, 0.75, 0.82)
	flower.emission_enabled = true
	flower.emission = Color(0.5, 0.3, 0.35)
	var reed := StandardMaterial3D.new()
	reed.albedo_color = Color(0.45, 0.42, 0.26)
	var foam := StandardMaterial3D.new()
	foam.albedo_texture = load("res://assets/textures/swamp/water_foam.png")
	foam.albedo_color = Color(0.85, 0.9, 0.88, 0.55)
	foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 26:
		var holder := Node3D.new()
		var sx := -1.0 if i % 2 == 0 else 1.0
		var kind := i % 3
		var x := sx * _rng.randf_range(11.8, 15.0) if kind != 2 else _rng.randf_range(-15.0, 15.0)
		holder.position = Vector3(x, 0.04, -drift_span * 0.5 + drift_span * float(i) / 26.0 + _rng.randf_range(-1.0, 1.0))
		rv.add_child(holder)
		_drifting.append(holder)
		match kind:
			0:   # cụm bèo + hoa
				for k in _rng.randi_range(3, 6):
					var d := MeshInstance3D.new()
					var cm := CylinderMesh.new()
					cm.top_radius = _rng.randf_range(0.35, 0.8)
					cm.bottom_radius = cm.top_radius
					cm.height = 0.04
					cm.radial_segments = 12
					d.mesh = cm
					d.material_override = pad
					d.position = Vector3(_rng.randf_range(-1.4, 1.4), 0.0, _rng.randf_range(-1.4, 1.4))
					holder.add_child(d)
				if _rng.randf() < 0.6:
					var f := MeshInstance3D.new()
					var fs := SphereMesh.new()
					fs.radius = 0.16
					fs.height = 0.22
					fs.radial_segments = 16
					fs.rings = 8
					f.mesh = fs
					f.material_override = flower
					f.position = Vector3(0, 0.1, 0)
					holder.add_child(f)
			1:   # khóm lau sậy nổi
				for k in _rng.randi_range(5, 9):
					var r := MeshInstance3D.new()
					var cm2 := CylinderMesh.new()
					cm2.top_radius = 0.02
					cm2.bottom_radius = 0.05
					cm2.height = _rng.randf_range(1.2, 2.4)
					cm2.radial_segments = 6
					cm2.rings = 0
					r.mesh = cm2
					r.material_override = reed
					r.position = Vector3(_rng.randf_range(-0.7, 0.7), cm2.height * 0.5, _rng.randf_range(-0.7, 0.7))
					r.rotation = Vector3(_rng.randf_range(-0.2, 0.2), 0, _rng.randf_range(-0.2, 0.2))
					holder.add_child(r)
			2:   # mảng bọt nước
				var q := MeshInstance3D.new()
				var qm := QuadMesh.new()
				qm.size = Vector2(_rng.randf_range(2.0, 4.5), _rng.randf_range(1.5, 3.0))
				q.mesh = qm
				q.material_override = foam
				q.rotation.x = -PI * 0.5
				q.position.y = 0.03
				holder.add_child(q)
	# vệt bọt li ti chảy theo dòng khắp mặt sông
	var flow := CPUParticles3D.new()
	flow.amount = 90
	flow.lifetime = 5.0
	flow.preprocess = 5.0
	flow.local_coords = false
	flow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	flow.emission_box_extents = Vector3(16.0, 0.0, 2.0)
	flow.direction = Vector3(0, 0, 1)
	flow.spread = 2.0
	flow.gravity = Vector3.ZERO
	flow.initial_velocity_min = river_speed * 0.9
	flow.initial_velocity_max = river_speed * 1.15
	flow.scale_amount_min = 0.6
	flow.scale_amount_max = 1.4
	var fq := QuadMesh.new()
	fq.size = Vector2(0.25, 1.6)
	fq.orientation = PlaneMesh.FACE_Y
	var fqm := StandardMaterial3D.new()
	fqm.albedo_color = Color(0.85, 0.9, 0.9, 0.45)
	fqm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fqm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fq.material = fqm
	flow.mesh = fq
	flow.position = Vector3(0, 0.05, -26.0)
	rv.add_child(flow)
	# ánh sáng hang sông
	for z in [-24.0, -8.0, 8.0]:
		for sx in [-1.0, 1.0]:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.7, 0.4)
			l.light_energy = 1.3
			l.omni_range = 14.0
			l.position = Vector3(sx * 11.0, 3.5, z)
			rv.add_child(l)
	_fireflies(rv, Vector3(0, 3.0, -6.0), Vector3(14.0, 2.5, 20.0))


var _bank: StandardMaterial3D
func _bank_mat() -> StandardMaterial3D:
	if _bank == null:
		_bank = _rock_mat.duplicate() as StandardMaterial3D
		_bank.albedo_color = Color(0.36, 0.34, 0.28)
	return _bank


static func make_shield(parent: Node3D, at: Vector3) -> void:
	var b := StaticBody3D.new()
	b.name = "Shield"
	b.collision_layer = 1 | SHIELD_LAYER
	b.collision_mask = 0
	b.add_to_group("raft_shield")
	b.add_to_group("bullet_pass_through")
	b.position = at
	parent.add_child(b)
	_box(b, Vector3(2.8, 1.45, 0.7), Vector3(0, 0.72, 0))
	var bark := StandardMaterial3D.new()
	bark.albedo_texture = load("res://assets/textures/swamp/mangrove_bark.png")
	bark.albedo_color = Color(0.62, 0.5, 0.36)
	bark.uv1_scale = Vector3(1.0, 2.0, 1.0)
	# 3 khúc gỗ nằm chồng + 2 cọc + dây buộc + ván chắn đóng đinh phía trước
	for k in 3:
		var lg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.2
		cm.bottom_radius = 0.22
		cm.height = 2.9
		cm.radial_segments = 10
		lg.mesh = cm
		lg.material_override = bark
		lg.rotation.z = PI * 0.5
		lg.position = Vector3(0, 0.22 + k * 0.4, -0.05 * k)
		b.add_child(lg)
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.72, 0.62, 0.4)
	for sx in [-1.25, 1.25]:
		var post := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.13
		pc.bottom_radius = 0.16
		pc.height = 1.6
		post.mesh = pc
		post.material_override = bark
		post.position = Vector3(sx, 0.8, 0.25)
		b.add_child(post)
		var rope := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.17
		tm.outer_radius = 0.24
		tm.rings = 20
		tm.ring_segments = 8
		rope.mesh = tm
		rope.material_override = rm
		rope.position = Vector3(sx, 0.95, 0.25)
		b.add_child(rope)
	MeshMerge.merge(b)


# ------------------------------------------------------------------ gộp lượt vẽ

const DRIFT_CHUNKS := 5

## Mỗi hòn đá, cây, cụm bèo riêng là một lượt vẽ (pha 2 từng 817 lượt / khung). Vách bắc hang gộp thành MultiMesh; cảnh hai
## bờ sông chia `DRIFT_CHUNKS` đoạn theo chiều trôi, mỗi đoạn trôi nguyên khối: đá / đước = MultiMesh, bèo – sậy – gỗ –
## bọt = 1 mesh mỗi vật liệu.
func _batch_scenery() -> void:
	_batch(_den, _den_far)
	_den_far.clear()
	var step := drift_span / DRIFT_CHUNKS
	var chunks: Array[Node3D] = []
	var items: Array = []
	for i in DRIFT_CHUNKS:
		var c := Node3D.new()
		c.name = "Drift%d" % i
		c.position.z = -drift_span * 0.5 + step * (i + 0.5)
		_river.add_child(c)
		chunks.append(c)
		items.append([] as Array[Node3D])
	for h in _drifting:
		var k := clampi(int((h.position.z + drift_span * 0.5) / step), 0, DRIFT_CHUNKS - 1)
		h.position.z -= chunks[k].position.z
		h.reparent(chunks[k], false)
		items[k].append(h)
	for i in DRIFT_CHUNKS:
		_batch(chunks[i], items[i])
		MeshMerge.merge(chunks[i])   # phần còn lại toàn khối dựng sẵn (trụ, cầu, tấm)
	_drifting = chunks


## Các mesh nạp từ file dưới `nodes` → MultiMesh theo (mesh, vật liệu) dưới `parent`; khối dựng bằng code để nguyên.
func _batch(parent: Node3D, nodes: Array[Node3D]) -> void:
	var groups := {}
	for n in nodes:
		var list: Array[Node] = n.find_children("*", "MeshInstance3D", true, false)
		if n is MeshInstance3D:
			list.append(n)
		for m: MeshInstance3D in list:
			if m.mesh == null or m.mesh is PrimitiveMesh or m.get_child_count() > 0:
				continue
			var mat := m.material_override
			if mat == null and m.mesh.get_surface_count() == 1:
				mat = m.get_surface_override_material(0)
			elif mat == null and range(m.mesh.get_surface_count()).any(func(si: int) -> bool: return m.get_surface_override_material(si) != null):
				continue   # MultiMesh không đặt được vật liệu riêng từng bề mặt
			var key := "%d|%d|%d" % [m.mesh.get_instance_id(), mat.get_instance_id() if mat else 0, m.cast_shadow]
			if not groups.has(key):
				groups[key] = [m.mesh, mat, m.cast_shadow, [] as Array[Transform3D], [] as Array[MeshInstance3D]]
			groups[key][3].append(_to_ancestor(m, parent))
			groups[key][4].append(m)
	for g: Array in groups.values():
		var xfs: Array[Transform3D] = g[3]
		if xfs.size() < 2:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = g[0]
		mm.instance_count = xfs.size()
		for i in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = g[1]
		mi.cast_shadow = g[2]
		parent.add_child(mi)
		for m: MeshInstance3D in g[4]:
			m.free()


static func _to_ancestor(n: Node3D, top: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var a := n
	while a != null and a != top:
		t = a.transform * t
		a = a.get_parent() as Node3D
	return t


# ------------------------------------------------------------------ tiện ích

static func _box(body: Node, sz: Vector3, pos: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)


func _rock(parent: Node3D, at: Vector3, sc: float, pillar: bool) -> void:
	var mi := MeshInstance3D.new()
	var idx := _rng.randi_range(3, 5) if pillar else _rng.randi_range(0, 2)
	mi.mesh = load(ROCKS[idx])
	mi.material_override = _rock_mat
	mi.scale = Vector3(sc, sc * _rng.randf_range(0.9, 1.6), sc)
	mi.rotation.y = _rng.randf() * TAU
	mi.position = at
	parent.add_child(mi)


func _mangrove(parent: Node3D, at: Vector3, sc: float) -> void:
	var ps := load(MANGROVES[_rng.randi_range(0, MANGROVES.size() - 1)]) as PackedScene
	if ps == null:
		return
	var t := ps.instantiate() as Node3D
	t.position = at
	t.scale = Vector3.ONE * sc
	t.rotation.y = _rng.randf() * TAU
	parent.add_child(t)
	for body in t.find_children("*", "CollisionObject3D", true, false):
		(body as CollisionObject3D).collision_layer = 0


var _cap_mat: StandardMaterial3D
var _stem_mat: StandardMaterial3D
func _mushrooms(parent: Node3D, base: Vector3) -> void:
	if _cap_mat == null:
		_cap_mat = StandardMaterial3D.new()
		_cap_mat.albedo_color = Color(0.45, 0.75, 0.85)
		_cap_mat.emission_enabled = true
		_cap_mat.emission = Color(0.35, 0.8, 1.0)
		_cap_mat.emission_energy_multiplier = 1.6
		_stem_mat = StandardMaterial3D.new()
		_stem_mat.albedo_color = Color(0.82, 0.86, 0.74)
	var cap := _cap_mat
	var stem := _stem_mat
	for k in _rng.randi_range(3, 5):
		var off := Vector3(_rng.randf_range(-1.0, 1.0), 0, _rng.randf_range(-1.0, 1.0))
		var hgt := _rng.randf_range(0.35, 0.9)
		var s := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.08
		cm.height = hgt
		cm.radial_segments = 8
		cm.rings = 0
		s.mesh = cm
		s.material_override = stem
		s.position = base + off + Vector3.UP * hgt * 0.5
		parent.add_child(s)
		var c := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = _rng.randf_range(0.2, 0.38)
		sp.height = sp.radius
		sp.is_hemisphere = true
		sp.radial_segments = 20
		sp.rings = 8
		c.mesh = sp
		c.material_override = cap
		c.position = base + off + Vector3.UP * hgt
		parent.add_child(c)


func _fireflies(parent: Node3D, at: Vector3, ext: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = ext
	p.gravity = Vector3.ZERO
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.4
	var sm := SphereMesh.new()
	sm.radial_segments = 6   # cầu mặc định của Godot 4.224 tam giác – nhân số hạt thì rất nặng
	sm.rings = 3
	sm.radius = 0.06
	sm.height = 0.12
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.85, 0.45)
	sm.material = m
	p.mesh = sm
	p.position = at
	parent.add_child(p)
