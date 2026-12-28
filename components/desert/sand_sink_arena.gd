@tool
class_name SandSinkArena
extends Node3D

## Khu 1 – bãi đánh quái tự lún (map Sa mạc làm lại, 12/2026). Gốc node = tâm bãi, ngang mặt đất.
## `arena` (ArenaEncounter) xong hết đợt → lặng 0,6 s → đất rung, cát xoáy loang từ giữa ra hết bãi (`radii` phủ kín chỗ đi lại) → cát
## quanh bãi trôi vào hố, cuốn theo Foxy đứng trong `pull_reach` m tính từ mép hố → chìm xuống lòng giếng cổ → rơi xuống phố ngầm (`target`).
## Không thoát được, không mất máu. Foxy đã chạy ra xa hơn thì hố chỉ mở sẵn, tự đi vào là rơi.
## Địa hình bên dưới đã khoét sẵn thành phễu + lòng giếng; mặt bãi lúc đánh là tấm cát `Lid` (cùng ảnh cát với địa hình) +
## thân va chạm phẳng `Floor`. Node trong `sinkers` (xương rồng) đứng trên bãi, chìm theo cát lúc sập.

@export var arena: NodePath
@export var target: NodePath
## Dải bão cạnh bãi: Foxy còn ở trong đó thì chờ gió thổi ra rồi mới lún / sập (không thì người chơi không thấy gì)
@export var storm: NodePath
@export var radii := Vector2(12.4, 9.6)
@export var depth := 3.2
@export var shaft_radius := 2.0
## Foxy lượn quanh hố bao nhiêu vòng trước khi lọt xuống giếng (âm = ngược chiều)
@export var orbit := -0.45
@export var pull_reach := 7.0
@export var shaft_depth := 7.0
@export var sinkers: Array[NodePath] = []

const RIM_SCENE := preload("res://entities/objects/desert/ancient_well_rim.tscn")

## tấm cát rộng hơn hố một chút để mép luôn gối lên địa hình
const LID := 1.08

var opened := false
var _mat: ShaderMaterial
var _floor: StaticBody3D
var _rim: Node3D
var _lid: MeshInstance3D
var _foxy: Foxy3D
var _sinking := false
var _grow := 0.05
var _open := 0.0


func _ready() -> void:
	_build()
	if Engine.is_editor_hint():
		return
	SandTravel.busy = false
	var a := get_node_or_null(arena)
	if a == null:
		return
	if bool(a.get("done")):
		_show_open()
	else:
		a.connect("cleared", _on_cleared, CONNECT_ONE_SHOT)
		a.connect("wave_started", _on_wave)


func _build() -> void:
	for c in get_children():
		if c.has_meta(&"gen"):
			c.free()
	_lid = MeshInstance3D.new()
	_lid.name = "Lid"
	_lid.set_meta(&"gen", true)
	_lid.mesh = SandPit.disc_mesh()
	_mat = SandPit.sand_material({"radii": radii * LID, "depth": depth, "open": 0.0, "grow": 0.05, "swirl_speed": 1.1, "shade": 0.5, "road": 0.0,
			"paving_tex": SandPit.TERRAIN_MAT.get_shader_parameter("paving_tex"),
			"paving_tint": SandPit.TERRAIN_MAT.get_shader_parameter("paving_tint")})
	_lid.material_override = _mat
	_lid.position.y = 0.015
	_lid.add_to_group("xray_ignore")
	_lid.add_to_group("no_highlight")
	_lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lid)
	_floor = StaticBody3D.new()
	_floor.name = "Floor"
	_floor.set_meta(&"gen", true)
	_floor.collision_mask = 0
	var cs := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for i in 32:
		var t := TAU * i / 32.0
		for y in [0.0, -1.0]:
			pts.append(Vector3(cos(t) * radii.x * 1.03, y, sin(t) * radii.y * 1.03))
	hull.points = pts
	cs.shape = hull
	_floor.add_child(cs)
	add_child(_floor)
	_rim = RIM_SCENE.instantiate()
	_rim.name = "Rim"
	_rim.set_meta(&"gen", true)
	_rim.position.y = -depth + 0.25
	_rim.scale = Vector3.ONE * (shaft_radius / 2.0)
	_rim.visible = false
	SandPit._dress_rim(_rim, Color.BLACK)
	add_child(_rim)


## Độ sâu mặt cát hiện tại tại (x, z) cục bộ – cùng công thức với shader
func surface_y(x: float, z: float) -> float:
	var rho := Vector2(x / (radii.x * LID), z / (radii.y * LID)).length() / maxf(_grow, 0.05)
	var bowl := 1.0 - smoothstep(0.0, 1.0, rho)
	return -depth * _open * (bowl * 0.55 + bowl * bowl * 0.45)


func _set_open(grow: float, open: float, shaft := 0.0) -> void:
	_grow = grow
	_open = open
	_mat.set_shader_parameter("grow", grow)
	_mat.set_shader_parameter("open", open)
	_mat.set_shader_parameter("shaft_radius", shaft_radius if shaft > 0.0 else 0.0)
	_mat.set_shader_parameter("shaft_depth", shaft_depth * shaft)


func _show_open() -> void:
	opened = true
	_set_open(1.0, 1.0, 1.0)
	_mat.set_shader_parameter("swirl_speed", 0.25)
	_floor.queue_free()
	_rim.visible = true
	for p in sinkers:
		var n := get_node_or_null(p) as Node3D
		if n:
			n.visible = false
			n.process_mode = Node.PROCESS_MODE_DISABLED


## Hết đợt đầu: giữa bãi trũng nhẹ, cát xoáy lờ đờ – báo trước, chưa hút Foxy
func _on_wave(i: int) -> void:
	if i != 1:
		return
	await _until_out_of_storm()
	if opened or _sinking or not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		_set_open(0.34, 0.05 * k)
		_mat.set_shader_parameter("stir", 0.85 * k), 0.0, 1.0, 1.6).set_trans(Tween.TRANS_SINE)
	SandFx.puff(self, global_position, 2.4, 20)
	Sfx.play_3d(&"hammer_shockwave", global_position, -4.0, 0.05, 0.6)


func _until_out_of_storm() -> void:
	var z := get_node_or_null(storm) as SandStormZone
	var t := 0.0
	while z != null and is_inside_tree() and t < 8.0:
		var f := SandTravel.foxy_of(get_tree())
		if f == null or not (z.blowing or z.depth_in(f.global_position) > 0.0):
			return
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


## Một món đồ lún mất: rung nhẹ, nghiêng, chìm; mặt cát quanh nó xoáy nhỏ
func _sink_prop(n: Node3D, secs: float, down := 3.0) -> void:
	if n == null or n.has_meta(&"sunk"):
		return
	n.set_meta(&"sunk", true)
	var f := SandTravel.foxy_of(get_tree())
	if f:
		f.trigger_screen_shake(0.1, secs * 0.6)
	Sfx.play_3d(&"hammer_shockwave", n.global_position, -4.0, 0.05, 0.6)
	var tw := n.create_tween().set_parallel(true)
	tw.tween_property(n, "position:y", n.position.y - down, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(n, "rotation:y", n.rotation.y + 1.1, secs)
	tw.tween_property(n, "rotation:x", n.rotation.x + randf_range(-0.35, 0.35), secs * 0.8)
	tw.tween_property(n, "rotation:z", n.rotation.z + randf_range(-0.35, 0.35), secs * 0.8)
	for i in 4:
		get_tree().create_timer(secs * 0.22 * i).timeout.connect(func() -> void:
			if is_inside_tree() and is_instance_valid(n):
				SandFx.puff(self, Vector3(n.global_position.x, global_position.y, n.global_position.z), 1.6, 12))
	tw.chain().tween_callback(func() -> void:
		n.visible = false
		n.process_mode = Node.PROCESS_MODE_DISABLED)


func _on_cleared() -> void:
	if opened or _sinking:
		return
	_sinking = true
	_foxy = SandTravel.foxy_of(get_tree())
	await _until_out_of_storm()
	if not is_inside_tree():
		return
	var z := get_node_or_null(storm) as SandStormZone
	if z:
		z.fierce = false
	_collapse()


## Debug (DebugStart / bảng F1): coi như đã hạ hết quái, cho bãi sập luôn
func debug_sink() -> void:
	var a := get_node_or_null(arena)
	if a:
		a.set("done", true)
		a.set("running", false)
	_on_cleared()


## Cả cảnh ~3 s. Xoay nhẹ, nhanh, không chóng mặt: Foxy chỉ lượn hơn nửa vòng quanh hố, mặt nhìn theo hướng đang trôi (không quay tít),
## camera trôi êm về giữa hố rồi ĐỨNG YÊN chứ không chạy vòng theo Foxy.
func _collapse() -> void:
	var f := _foxy
	var tree := get_tree()
	await tree.create_timer(0.6).timeout           # lặng – tưởng đã xong
	if _from_edge(f) > pull_reach:
		_show_from_afar(f)
		return
	# 1) đất rung, vệt xoáy đầu tiên hiện ra giữa bãi
	Sfx.play(&"hammer_shockwave", 2.0, 0.0, 0.5)
	f.trigger_screen_shake(0.12, 0.7)
	f.set_camera_zoom(1.12, 0.7)
	var from := maxf(_grow, 0.1)
	var sag := _open
	var a := create_tween()
	a.tween_method(func(k: float) -> void: _set_open(lerpf(from, 0.5, k), maxf(k * 0.35, sag)), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	for i in 3:
		SandFx.puff(self, global_position, 2.0 + i * 1.8, 16)
		await tree.create_timer(0.2).timeout
	# 2) loang ra khắp bãi: vẫn điều khiển được nhưng bị kéo, càng lúc càng mạnh
	Sfx.play(&"stone_break", 2.0, 0.0, 0.6)
	Sfx.play(&"fan_tornado", 2.0, 0.0, 0.55)
	f.trigger_screen_shake(0.2, 0.7)
	_draw_in()
	_sink_rest()
	var b := create_tween()
	b.tween_method(func(k: float) -> void: _set_open(lerpf(0.5, 1.0, k), lerpf(0.35, 0.62, k)), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	var cam_from := (f.get_node("CameraPivot") as Node3D).global_position
	var cam := f.create_tween()
	cam.tween_method(func(k: float) -> void:
		f.lock_camera_to(cam_from.lerp(global_position + Vector3.DOWN * depth * 0.4, k)), 0.0, 1.0, 1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var t := 0.0
	var vis := f.get_node("VisualRoot") as Node3D
	while t < 0.55:
		var dt := f.get_physics_process_delta_time()
		t += dt
		var d := f.global_position - global_position
		d.y = 0.0
		var dir := -d.normalized()
		f.apply_player_slow(0.45, 0.15)
		f.move_and_collide((dir * lerpf(2.0, 7.0, t / 0.55) + Vector3(dir.z, 0, -dir.x) * 2.0) * dt)
		vis.position.y = -0.35 * t / 0.55 + minf(surface_y(f.global_position.x - global_position.x, f.global_position.z - global_position.z), 0.0)
		await tree.physics_frame
	# 3) hết đường thoát: trôi theo dòng cát vào tâm, lòng giếng cổ mở ra
	SandTravel.busy = true
	SandTravel.hold(f, true, 6.0)
	f.animator.play(&"fall", 0.12)
	f.animator.current = &""
	_floor.queue_free()
	_rim.visible = true
	f.set_camera_zoom(0.95, 1.2)
	var start := f.global_position - global_position
	var ang0 := atan2(start.z, start.x)
	var r0 := Vector2(start.x, start.z).length()
	var dur := clampf(0.75 + r0 * 0.04, 0.85, 1.2)
	var y0 := vis.position.y
	vis.position.y = 0.0
	var c := create_tween()
	c.tween_method(func(k: float) -> void: _set_open(1.0, lerpf(0.62, 1.0, k), smoothstep(0.35, 0.9, k)), 0.0, 1.0, dur * 0.85)
	t = 0.0
	var next_puff := 0.0
	while t < dur:
		var dt := f.get_physics_process_delta_time()
		t += dt
		var k := clampf(t / dur, 0.0, 1.0)
		var r := r0 * (1.0 - pow(k, 1.6)) + 0.05
		var ang := ang0 + orbit * TAU * k * k * minf(r0 / 5.0, 1.0)
		var x := cos(ang) * r
		var z := sin(ang) * r
		var to := global_position + Vector3(x, minf(surface_y(x, z), start.y), z)
		var step := (to - f.global_position) * Vector3(1, 0, 1)
		if step.length() > 0.02 and r > 2.2:
			f.face_direction(step.normalized(), true)
		f.global_position = to
		# ngoài mép hố chỉ lún tới mắt cá, vào trong mới ngập dần
		vis.position.y = lerpf(y0, lerpf(-0.75, -0.3, smoothstep(0.8, 1.1, Vector2(x / radii.x, z / radii.y).length())), smoothstep(0.0, 0.6, k))
		if t > next_puff:
			next_puff = t + 0.14
			SandFx.puff(self, f.global_position + Vector3.UP * 0.2, 1.0, 8)
		await tree.physics_frame
	# 4) lọt xuống lòng giếng
	Sfx.play(&"fan_wind_wave", 2.0, 0.0, 0.5)
	f.trigger_screen_shake(0.16, 0.25)
	SandFx.puff(self, global_position + Vector3.DOWN * depth, 2.2, 30)
	var g := f.create_tween().set_parallel(true)
	SandTravel.motion = g
	g.tween_property(f, "global_position:y", f.global_position.y - 6.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tree.create_timer(0.12).timeout
	opened = true
	_sinking = false
	_mat.set_shader_parameter("swirl_speed", 0.25)
	var to_mark := get_node_or_null(target) as Node3D
	await SandTravel.drop_to(f, to_mark.global_position, to_mark.global_position + Vector3.UP * 0.4)


## Foxy đứng cách mép hố bao xa (m, < 0 = đang ở trong)
func _from_edge(f: Node3D) -> float:
	var d := Vector2(f.global_position.x - global_position.x, f.global_position.z - global_position.z)
	return d.length() * (1.0 - 1.0 / maxf((d / radii).length(), 0.05))


func _sink_rest() -> void:
	for i in sinkers.size():
		_sink_prop(get_node_or_null(sinkers[i]) as Node3D, 0.85 + 0.1 * i, 4.5)


## Bụi cát trôi từ khắp bãi về phía hố – thấy được vì sao Foxy bị kéo
func _draw_in() -> void:
	var g := SandFx.dust(self, 26, {"period": 1.3, "radius": Vector2(radii.x * 0.95, radii.x * 0.35), "rise": Vector2(0.25, -0.2), "puff": Vector2(1.4, 2.4),
			"alpha": 0.55, "swirl": 0.4, "ground": Vector2(-0.6, 0.3)}, 2)
	var tw := g.create_tween()
	tw.tween_interval(2.0)
	tw.tween_method(func(v: float) -> void: (g.material_override as ShaderMaterial).set_shader_parameter("gate", v), 1.0, 0.0, 0.8)
	tw.tween_callback(g.queue_free)


## Con cuối chết lúc Foxy ở ngoài đường: lia camera vào bãi cho thấy hố sập, rồi trả về. Hố nằm mở sẵn
func _show_from_afar(f: Foxy3D) -> void:
	Sfx.play(&"hammer_shockwave", 2.0, 0.0, 0.5)
	f.trigger_screen_shake(0.14, 0.8)
	f.focus_camera_on(global_position + Vector3.DOWN * 0.5, 2.0, _open_alone.bind(f), 0.6)


## Foxy đã chạy xa: hố cứ mở ra, không lôi Foxy về
func _open_alone(f: Foxy3D) -> void:
	Sfx.play(&"stone_break", 2.0, 0.0, 0.6)
	_draw_in()
	_sink_rest()
	_rim.visible = true
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: _set_open(lerpf(0.3, 1.0, minf(k * 1.5, 1.0)), lerpf(0.1, 1.0, k), smoothstep(0.35, 0.9, k)), 0.0, 1.0, 1.5)
	await tw.finished
	_floor.queue_free()
	_mat.set_shader_parameter("swirl_speed", 0.25)
	opened = true
	_sinking = false


## Sau khi đã lún: đi lại vào miệng giếng thì vẫn rơi xuống phố ngầm
func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or not opened or SandTravel.busy:
		return
	var f := SandTravel.foxy_of(get_tree())
	if f == null:
		return
	var d := f.global_position - global_position
	if Vector2(d.x, d.z).length() < shaft_radius * 1.75 and d.y < -depth * 0.6 and d.y > -shaft_depth - 6.0:
		SandTravel.busy = true
		SandTravel.hold(f, true, 3.0)
		# vành đá cản chân: tới sát miệng giếng là trượt qua vành, lọt xuống
		var tw := f.create_tween()
		SandTravel.motion = tw
		tw.tween_property(f, "global_position", global_position + Vector3.DOWN * (depth - 0.6), 0.2)
		tw.tween_property(f, "global_position:y", global_position.y - depth - 5.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		var to := get_node_or_null(target) as Node3D
		SandTravel.drop_to(f, to.global_position, to.global_position + Vector3.UP * 0.4)
