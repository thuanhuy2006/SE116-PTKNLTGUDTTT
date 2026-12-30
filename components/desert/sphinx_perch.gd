@tool
class_name SphinxPerch
extends Node3D

## Nhân Sư đứng canh trên bệ (khu hầm cuối, 30/12/2026): chưa đánh được, chỉ quạt sóng cát xuôi nam qua các khoảng trống giữa mái nhà, đúng
## clip và hình sóng của trận Nhân Sư. Mỗi nhịp: giương cánh + bụi nổi dọc làn (báo trước) → đập cánh → sóng chạy qua. Đứng trên mái luôn an toàn;
## đang nhảy qua khoảng trống mà sóng tới thì bị hất xuống cát (`sea.take`), không mất máu.
## `gone_x`: Foxy đi quá mốc x này thì nó cất cánh bay lên, không trở lại (chờ ở Sân Kim Tự Tháp).

signal waved

const MODEL := preload("res://assets/models/enemies/desert/winged_sphinx/winged_sphinx.glb")
const VFX := preload("res://entities/enemies/desert/winged_sphinx_vfx.gd")
const WAVE := preload("res://assets/shaders/desert_sand_wave.gdshader")
const RELEASE := 0.84                # clip Attack_WingSandWave: đập cánh
const CLIP := 1.84

## Các làn sóng: x thế giới, chậm bao nhiêu giây sau cú đập cánh
@export var lanes: PackedVector2Array
@export var z_from := 12.0
@export var z_to := 36.0
@export var period := 3.4
@export var speed := 11.0
@export var sea: NodePath
@export var gone_x := 9999.0
## Foxy cách bệ trong khoảng này (theo x) thì mới quạt
@export var wake := 24.0
@export var model_scale := 1.22

var gone := false
var flaps := 0
var _t := 0.6
var _fired := false
var _model: Node3D
var _anim: AnimationPlayer
var _waves: Array[Dictionary] = []      # node, lane x, z
var _dust: Array[Node3D] = []


## Ngọn sóng: lưỡi cát cuộn về phía trước (+Z), rộng 3,4 m, cao ~1,7 m, kéo theo bụi. Cao hơn sóng trong trận Nhân Sư: nhảy bừa thì vẫn dính
static var _mesh: ArrayMesh
static var _wave_mat: ShaderMaterial

static func _wave() -> Node3D:
	if _mesh == null:
		const P: Array[Vector2] = [Vector2(-2.2, 0.0), Vector2(-1.5, 0.28), Vector2(-0.9, 0.72), Vector2(-0.35, 1.22), Vector2(0.15, 1.58), Vector2(0.62, 1.70),
				Vector2(0.95, 1.52), Vector2(0.98, 1.22), Vector2(0.74, 0.92), Vector2(0.52, 0.5), Vector2(0.55, 0.0)]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const NX := 14
		for i in NX + 1:
			var u := float(i) / NX
			var c := 1.0 - pow(absf(u * 2.0 - 1.0), 2.6)              # hai đầu thấp và lùi lại
			for k in P.size():
				st.set_uv(Vector2(u, float(k) / (P.size() - 1)))
				st.add_vertex(Vector3((u - 0.5) * 3.6, P[k].y * (0.25 + 0.75 * c), P[k].x - 0.9 * (1.0 - c)))
		for i in NX:
			for k in P.size() - 1:
				var a := i * P.size() + k
				for t in [a, a + P.size(), a + 1, a + 1, a + P.size(), a + P.size() + 1]:
					st.add_index(t)
		st.generate_normals()
		_mesh = st.commit()
		_wave_mat = SandPit.sand_material({"sand_tint": Color(1.0, 0.82, 0.70)}, WAVE)
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.material_override = _wave_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	for q in [[10, 0.5, 1.6, Vector3(0, 0.5, 0.2)], [12, 0.7, 1.0, Vector3(0, 0.1, -0.8)]]:
		var d := SandFx.dust(n, q[0], {"loop": true, "period": q[1], "radius": Vector2(0.3, 1.3), "alpha": 0.6, "rise": Vector2(0.0, 0.8), "puff": Vector2(0.6, 1.5) * float(q[2]),
				"drift": Vector3(0, 0, -3.4)})
		d.position = q[3]
	return n


static func warm_materials() -> Array[Material]:
	_wave().free()
	return [_wave_mat]


func _ready() -> void:
	for c in get_children():
		if c.has_meta(&"gen"):
			c.free()
	_model = MODEL.instantiate()
	_model.name = "NhanSu"
	_model.set_meta(&"gen", true)
	_model.scale = Vector3.ONE * model_scale
	add_child(_model)
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		m.add_to_group("no_highlight")
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	var wall := StaticBody3D.new()                 # không cho nhảy lên bệ
	wall.set_meta(&"gen", true)
	wall.collision_mask = 0
	wall.add_to_group("bullet_pass_through")
	var cs := CollisionShape3D.new()
	cs.shape = BoxShape3D.new()
	(cs.shape as BoxShape3D).size = Vector3(4.6, 9.0, 4.4)
	cs.position.y = 4.5
	wall.add_child(cs)
	add_child(wall)
	_anim.get_animation(&"Idle").loop_mode = Animation.LOOP_LINEAR
	_anim.play(&"Idle")
	set_physics_process(not Engine.is_editor_hint())


## Thời gian (giây, tính từ giờ) tới lúc sóng kế tiếp chạm z ở làn `i`; dùng cho bot thử
func next_hit(i: int, z: float) -> float:
	var travel := lanes[i].y + (z - z_from) / speed
	for w in _waves:
		if absf(w.x - lanes[i].x) < 0.1 and w.z < z + 1.3:
			return maxf((z - w.z) / speed + w.wait, 0.0)
	var left := RELEASE - _t if _t < RELEASE else period - _t + RELEASE
	return left + travel


func _physics_process(delta: float) -> void:
	var f := SandTravel.foxy_of(get_tree())
	if f == null or gone:
		return
	if f.global_position.x > gone_x:
		_leave()
		return
	_move_waves(f, delta)
	if absf(f.global_position.x - global_position.x) > wake or f.global_position.x < 230.0:
		return
	_t += delta
	if not _fired and _t >= RELEASE:
		_fired = true
		_flap()
	if _t >= period:
		_t = 0.0
		_fired = false
		_anim.play(&"Attack_WingSandWave", 0.15)
		Sfx.play_3d(&"fan_tornado", global_position, -6.0, 0.05, 0.85)
		for l in lanes:                       # báo trước: bụi nổi dọc làn
			for k in 3:
				SandFx.puff(get_parent(), Vector3(l.x, 0.5, lerpf(z_from + 2.0, z_to - 4.0, k / 2.0)), 1.1, 7)
	elif _t > CLIP and _anim.current_animation != &"Idle":
		_anim.play(&"Idle", 0.25)


func _start_x(x: float) -> float:
	return lerpf(x, global_position.x, 0.22)


func _flap() -> void:
	flaps += 1
	waved.emit()
	Sfx.play_3d(&"fan_wind_wave", global_position, 0.0, 0.05, 0.9)
	VFX.spawn_wing_gust_burst(get_parent(), global_position, Vector3.BACK, false)
	for l in lanes:
		var n := _wave()
		n.visible = false
		for m in n.find_children("*", "GeometryInstance3D", true, false):
			m.add_to_group("xray_ignore")
		get_parent().add_child(n)
		n.global_position = Vector3(_start_x(l.x), 0.15, z_from)
		_waves.append({"node": n, "x": l.x, "z": z_from, "wait": l.y, "puff": 0.0})


func _move_waves(f: Foxy3D, delta: float) -> void:
	for w: Dictionary in _waves.duplicate():
		if w.wait > 0.0:
			w.wait -= delta
			continue
		var n: Node3D = w.node
		n.visible = true
		w.z += speed * delta
		# tỏa từ trước ngực Nhân Sư ra đúng làn của nó
		var x := lerpf(_start_x(w.x), w.x, smoothstep(z_from, z_from + 2.6, w.z))
		if absf(x - n.global_position.x) > 0.001:
			n.rotation.y = atan2(x - n.global_position.x, speed * delta)
		else:
			n.rotation.y = 0.0
		n.global_position = Vector3(x, 0.15, w.z)
		w.puff -= delta
		if w.puff <= 0.0:
			w.puff = 0.22
			SandFx.puff(get_parent(), Vector3(x, 0.8, w.z - 0.8), 1.2, 8)
		if w.z > z_to:
			_waves.erase(w)
			n.queue_free()
			continue
		var d := f.global_position - Vector3(w.x, 0, w.z)
		if not f.is_on_floor() and absf(d.x) < 1.5 and absf(d.z) < 1.25 and d.y < 5.2 and not SandTravel.busy and not f.cinematic_lock:
			var s := get_node_or_null(sea) as SandSea
			if s:
				Sfx.play(&"player_hurt", -4.0, 0.03, 1.0)
				f.trigger_screen_shake(0.22, 0.3)
				s.take(f, Vector3(0, 0, 4.0))


## Cất cánh bay khỏi khu
func _leave() -> void:
	gone = true
	for w: Dictionary in _waves:
		w.node.queue_free()
	_waves.clear()
	_anim.play(&"Attack_Pounce", 0.1)
	Sfx.play_3d(&"fan_tornado", global_position, -2.0, 0.03, 0.8)
	var tw := create_tween()
	tw.tween_property(_model, "position", Vector3(0, 16, -8), 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: _model.visible = false)
