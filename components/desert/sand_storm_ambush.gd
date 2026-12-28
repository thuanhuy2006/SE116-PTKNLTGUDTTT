class_name SandStormAmbush
extends Node3D

## Khu 1 (12/2026): bãi trống, đường chạy thẳng vào bão. Foxy vào bão rồi ra (bị thổi ra hay tự quay ra) → cơn gió quét theo qua bãi,
## CUỐN Foxy về giữa bãi (`land`), lật lớp cát mặt → cát đùn thành ụ, rung → quái trồi lên (`arena`, ArenaEncounter). Chỉ một lần.
## Nhờ luôn đứng ở `land` nên con quái đầu có chỗ trồi cố định sát gò `lesson_rock` (người dùng chê kiểu lặn xuống trồi lại chỗ khác).
## Trong lúc đánh: bão gầm mạnh hơn, bước vào là bị thổi ra ngay (`storm.fierce`); quái bị giữ trong bãi (`radii`) – không vào bão,
## không đuổi ra đường. Hạ hết thì `SandSinkArena` lo phần sập.
## Gốc node = tâm bãi, ngang mặt đất.

@export var storm: NodePath
@export var arena: NodePath
## Vật cản của bài học Quạt: con quái đầu tiên trồi lên sát nó, phía quay về `land` (trống = bỏ bài học)
@export var lesson_rock: NodePath
## Các vật cản trong bãi: hai con còn lại của đợt 1 trồi sát mỗi con một cái; quái đợt 1 bị quạt gần vật nào thì được dắt vào vật đó
@export var rocks: Array[NodePath] = []
## Chỗ cơn gió thả Foxy xuống, tính từ tâm bãi
@export var land := Vector2.ZERO
@export var radii := Vector2(12.4, 9.6)
## Phải ở trong bão ít nhất chừng này giây mới tính
@export var min_time := 0.9
## Quái trồi lên cách Foxy ít nhất bấy nhiêu mét
@export var min_gap := 5.5
@export var mound_time := 0.9

const LESSON_GAP := 0.45       # khe giữa thân con đầu và vật cản (m)
const LESSON_HOLD := 7.0       # hướng dẫn xong, đứng rũ cát chờ tối đa
const CARRY := 1.15            # gió cuốn Foxy về giữa bãi mất bấy nhiêu giây
const FIRST_MOUND := 0.75       # con đầu trồi nhanh hơn: xong đúng lúc Foxy đáp xuống
const LOCK_WAIT := 1.5         # đáp rồi mà hướng dẫn chưa mở được thì khóa điều khiển chờ tối đa bấy nhiêu giây
const PAIR_HOLD := Vector2(1.3, 4.0)   # hai con sau trồi xong đứng rũ cát sát vật cản: tối thiểu / tối đa bấy nhiêu giây (Foxy ở xa thì chờ lâu hơn)
const GUIDE_RANGE := 5.2       # tầm nhát Quạt tự hút tới – xa hơn thì chưa mở hướng dẫn

var triggered := false
var _lesson_done := false
var _lesson_foe: ForestEnemy
var _mark: Node3D
var _arrow: Node3D
var _slam := {}                # quái → cửa sổ đẩy ở khung trước (nhận ra nhát quạt mới)
var _carrying := false
var _held := false             # đang khóa điều khiển chờ con quái đầu trồi xong
var _storm: SandStormZone
var _arena: ArenaEncounter


func _ready() -> void:
	_storm = get_node_or_null(storm) as SandStormZone
	_arena = get_node_or_null(arena) as ArenaEncounter
	if _arena == null:
		return
	_arena.spawner = rise
	if not _arena.done:
		_arena.set_deferred("monitoring", false)      # bước vào bãi không gọi quái – chỉ bão mới gọi
	_arena.cleared.connect(func() -> void: triggered = true)
	if _storm:
		# bị thổi: cuốn thẳng từ trong bão về giữa bãi, một mạch
		_storm.blow_started.connect(func(secs: float) -> void:
			if secs >= min_time and not triggered and _arena and not _arena.done:
				_storm.hand_over()
				trigger())
		_storm.left.connect(func(secs: float) -> void:
			if secs >= min_time:
				trigger())


## Gọi quái ra (cũng dùng cho DebugStart)
func trigger() -> void:
	if triggered or _arena == null or _arena.done:
		return
	triggered = true
	if _storm:
		_storm.fierce = true
	_sweep()
	_carry()
	_arena.set_deferred("monitoring", true)      # quái trồi lên ngay trong lúc Foxy còn đang bị cuốn
	if not _arena.running and not _arena.suspended:
		_arena.start()


## Cơn gió đuổi theo Foxy ra khỏi bão, quét từ mép đông qua hết bãi
func _sweep() -> void:
	get_tree().call_group("sand_wind", "bump", 0.72, 0.8)
	Sfx.play(&"fan_wind_wave", 2.0, 0.0, 0.55)
	var f := SandTravel.foxy_of(get_tree())
	if f:
		f.trigger_screen_shake(0.1, 0.7)
	if _storm:
		_storm.gust_across(global_position + Vector3(radii.x + 5.0, 0, 0), global_position + Vector3(-radii.x - 5.0, 0, 0), 1.3)
	for i in 6:
		var x := lerpf(radii.x, -radii.x * 0.8, i / 5.0)
		var half := radii.y * sqrt(maxf(1.0 - pow(x / radii.x, 2.0), 0.12))
		for j in 3:
			SandFx.puff(self, global_position + Vector3(x + randf_range(-0.8, 0.8), 0.0, lerpf(-half, half, (j + randf_range(0.2, 0.8)) / 3.0)), 2.3, 16)
		await get_tree().create_timer(0.13).timeout


## Làn cát cuốn Foxy bay là là về giữa bãi, trượt một đoạn rồi dừng. Khóa điều khiển từ đây tới đúng lúc hướng dẫn mở
func _carry() -> void:
	var f := SandTravel.foxy_of(get_tree())
	if f == null or f.cinematic_lock or SandTravel.busy:
		return
	_held = true
	_carrying = true
	SandTravel.hold(f, true, CARRY + 1.2)
	var from := f.global_position
	var to := global_position + Vector3(land.x, 0, land.y)
	to.y = from.y if absf(from.y - global_position.y) > 1.0 else global_position.y
	var mid := Vector3(lerpf(from.x, to.x, 0.3), 0, to.z)      # vào giữa đường trước rồi mới xuôi tây: tránh xương rồng ở cửa bão và gò đá
	var wind := (to - from) * Vector3(1, 0, 1)
	var back := -wind.normalized() if wind.length() > 0.5 else Vector3.RIGHT
	f.animator.play(&"fall", 0.08)
	f.face_direction(back, true)
	Sfx.play(&"fan_tornado", -2.0, 0.0, 0.8)
	f.trigger_screen_shake(0.16, 0.6)
	var dur := CARRY * clampf(wind.length() / 14.0, 0.5, 1.2)
	var t := 0.0
	var dust := 0.0
	var landed := false
	while t < dur:
		await get_tree().physics_frame
		if not is_inside_tree() or not is_instance_valid(f):
			return
		var dt := get_physics_process_delta_time()
		t += dt
		var k := clampf(t / dur, 0.0, 1.0)
		var u := 1.0 - pow(1.0 - k, 1.8)
		var p := from.lerp(mid, u).lerp(mid.lerp(to, u), u)
		var hop := clampf(k / 0.62, 0.0, 1.0)                 # bay thấp 62% đầu, sau đó trượt trên cát
		p.y = lerpf(from.y, to.y, u) + 1.1 * sin(PI * hop)
		f.global_position = p
		f.velocity = Vector3.ZERO
		var lean := 0.55 * (1.0 - smoothstep(0.7, 1.0, k))    # ngả người theo chiều gió đẩy
		f.visual_root.rotation.x = -lean
		if hop >= 1.0 and not landed:
			landed = true
			f.animator.play(&"idle", 0.15)
			Sfx.play(&"land", 0.0, 0.05, 0.8)
			SandFx.puff(self, p, 1.5, 20)
		dust -= dt
		if dust <= 0.0:
			dust = 0.07
			SandFx.puff(self, Vector3(p.x, global_position.y, p.z), 0.9, 6)
	f.global_position = to
	SandTravel.reset_look(f)
	SandTravel.hold(f, false)
	f.cinematic_lock = true
	_carrying = false
	var rock := get_node_or_null(lesson_rock) as Node3D
	if rock:
		f.face_direction(rock.global_position - to)
	# phòng khi không có bài học / con quái bị hạ sớm: đừng khóa mãi
	get_tree().create_timer(2.5, false).timeout.connect(_let_go)


func _let_go() -> void:
	if not _held:
		return
	_held = false
	var f := SandTravel.foxy_of(get_tree()) if is_inside_tree() else null
	if f:
		f.cinematic_lock = false


## Một con trồi lên. Lần đầu ở bãi: con đầu trồi MỘT MÌNH sát vật cản, có hướng dẫn quạt nó đập vào.
## HẠ XONG nó thì hai con kia mới trồi, mỗi con sát một vật cản
func rise(fe: ForestEnemy) -> void:
	if not _lesson_done:
		if fe == _first_foe():
			await _lesson(fe)
			return
		while not _lesson_done:
			await get_tree().physics_frame
			if not is_inside_tree() or not is_instance_valid(fe) or fe.is_dead() or _arena.suspended:
				return                 # tạm dừng trận: lúc đánh tiếp ArenaEncounter gọi lại
		await get_tree().create_timer(randf_range(0.05, 0.45), false).timeout
		if not is_inside_tree() or not is_instance_valid(fe) or fe.is_dead() or fe.active or _arena.suspended:
			return
	if fe.get_parent() == _first_wave() and not rocks.is_empty():
		await _rise_by_rock(fe)
		return
	_keep_gap(fe)
	await rise_from_sand(self, fe, global_position.y, mound_time, func() -> bool: return _arena.suspended)


func _first_wave() -> Node:
	for w in _arena.get_children():
		for q in w.get_children():
			if q is ForestEnemy:
				return w
	return null


## Trồi sát vật cản, ở phía quay về Foxy – Foxy đứng góc nào thì con quái cũng nằm giữa Foxy và vật cản. Đứng rũ cát một lúc cho kịp quạt
func _rise_by_rock(fe: ForestEnemy) -> void:
	var f := SandTravel.foxy_of(get_tree())
	var rock := get_node_or_null(rocks[fe.get_index() % rocks.size()]) as Node3D
	var placed := false
	if f and rock:
		var way := (f.global_position - rock.global_position) * Vector3(1, 0, 1)
		for a: float in [0.0, 0.6, -0.6, 1.1, -1.1, 1.6, -1.6, 2.2, -2.2, PI]:
			if _place(fe, rock, way.normalized().rotated(Vector3.UP, a)) and _norm(fe.global_position) < 0.97 \
					and ((fe.global_position - f.global_position) * Vector3(1, 0, 1)).length() > 2.6:
				placed = true
				break
	if not placed:
		_keep_gap(fe)
	await rise_from_sand(self, fe, global_position.y, mound_time, func() -> bool: return _arena.suspended)
	if not is_instance_valid(fe) or not fe.active or fe.is_dead():
		return
	var hp0 := fe.hp
	var t := 0.0
	while placed and t < PAIR_HOLD.y and is_inside_tree() and is_instance_valid(fe) and fe.active and not fe.is_dead() and fe.hp >= hp0:
		if t > PAIR_HOLD.x and is_instance_valid(f) and f.global_position.distance_to(fe.global_position) < 4.5:
			break
		fe.set_physics_process(false)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	if is_instance_valid(fe) and fe.active:
		fe.set_physics_process(true)


func _first_foe() -> ForestEnemy:
	for w in _arena.get_children():
		for q in w.get_children():
			var fe := q as ForestEnemy
			if fe and not fe.is_dead():
				return fe
	return null


## Con đầu trồi lên SÁT gò `lesson_rock`, phía quay về chỗ gió thả Foxy. Trồi xong thì game dừng: Destina hiện ra, khoanh sáng nó + gò đá,
## mũi tên trên cát chỉ hướng. Bấm đánh một nhát Quạt là nó đập vào đá và choáng. Để yên quá `LESSON_HOLD` giây, hoặc bị đánh kiểu khác,
## thì nó đánh trả như thường.
func _lesson(fe: ForestEnemy) -> void:
	var f := SandTravel.foxy_of(get_tree())
	var rock := get_node_or_null(lesson_rock) as Node3D
	if rock == null or f == null or not _place(fe, rock, ((global_position + Vector3(land.x, 0, land.y) - rock.global_position) * Vector3(1, 0, 1)).normalized()):
		_lesson_done = true
		_let_go()
		await rise(fe)
		return
	_lesson_foe = fe
	await rise_from_sand(self, fe, global_position.y, FIRST_MOUND, func() -> bool: return _arena.suspended)
	var hp0 := fe.hp if is_instance_valid(fe) else 0.0
	var dm := get_node_or_null("/root/DialogueManager")
	var can_guide: bool = dm != null and dm.call("is_active")
	var guided := false
	var t := 0.0
	var dust := 0.5
	var hit := false
	while is_inside_tree() and is_instance_valid(fe) and fe.active and not fe.is_dead() and t < LESSON_HOLD:
		fe.set_physics_process(false)
		await get_tree().physics_frame
		if not is_inside_tree() or not is_instance_valid(fe):
			break
		var dt := get_physics_process_delta_time()
		if _carrying:
			continue
		t += dt
		dust -= dt
		if fe.hp < hp0:
			hit = true
			break
		if t > 0.05:
			if can_guide and not guided and _lesson_ready(f, fe, rock):
				f.cinematic_lock = false        # mở khóa đúng khung hình hướng dẫn hiện ra
				guided = _open_guide(dm, f, fe, rock)
				if guided:
					t = 0.05
				else:
					f.cinematic_lock = _held
			if guided or not can_guide or t > LOCK_WAIT:
				_let_go()
		if dust <= 0.0:
			dust = 1.2
			SandFx.puff(self, fe.global_position, 1.1, 8)
	if not is_inside_tree():
		return
	_let_go()
	_drop_arrow()
	if is_instance_valid(fe):
		fe.set_physics_process(true)
	if _arena.suspended:
		_lesson_foe = null
		return
	if hit and is_instance_valid(fe) and not fe.is_dead():
		_guide(fe, rock)
		await _until(func() -> bool: return not is_instance_valid(fe) or fe.is_dead() or fe.is_braced(), 0.9)
		# để người chơi thấy trọn lúc nó choáng và kịp chạy tới đánh
		await _until(func() -> bool: return not is_instance_valid(fe) or fe.is_dead() or not fe.is_braced(), 2.4)
	_lesson_foe = null
	# hạ xong con này thì hai con kia mới ra
	while is_inside_tree() and is_instance_valid(fe) and not fe.is_dead() and not _arena.suspended:
		await get_tree().physics_frame
	if is_inside_tree() and (not is_instance_valid(fe) or fe.is_dead()):
		await get_tree().create_timer(0.5, false).timeout
		_lesson_done = true


## Đặt con quái sát vật cản, ở phía `way` (nhìn từ vật cản)
func _place(fe: ForestEnemy, rock: Node3D, way: Vector3) -> bool:
	var up := Vector3.UP * 0.7
	var q := PhysicsRayQueryParameters3D.create(rock.global_position + way * 4.0 + up, rock.global_position + up, 1)
	var skip := ForestTerrain.query_exclude().duplicate()      # bản riêng – mảng gốc dùng chung cả game
	skip.append(fe.get_rid())
	var f := SandTravel.foxy_of(get_tree())
	if f:
		skip.append(f.get_rid())
	q.exclude = skip
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or h["collider"] != rock:
		return false
	var p := (h["position"] as Vector3) + way * (fe.scaled_radius() + LESSON_GAP)
	p.y = fe.global_position.y
	fe.global_position = p
	fe.home = p
	return true


## Foxy đứng trên đất, con quái trong tầm nhát Quạt, vật cản nằm phía sau nó
func _lesson_ready(f: Foxy3D, fe: ForestEnemy, rock: Node3D) -> bool:
	if not is_instance_valid(f) or not f.is_on_floor() or (_storm and _storm.blowing):
		return false
	var a := (fe.global_position - f.global_position) * Vector3(1, 0, 1)
	var b := (rock.global_position - fe.global_position) * Vector3(1, 0, 1)
	return a.length() <= GUIDE_RANGE and a.normalized().dot(b.normalized()) > 0.35


func _open_guide(dm: Node, f: Foxy3D, fe: ForestEnemy, rock: Node3D) -> bool:
	var to := (rock.global_position - fe.global_position) * Vector3(1, 0, 1)
	if _mark == null:
		_mark = Node3D.new()
		add_child(_mark)
	_mark.global_position = fe.global_position + to * 0.3
	if not dm.call("guide_now", &"desert.guide_fan_wall", _mark, to.length() * 0.5 + 1.75):
		return false
	# đang cầm vũ khí khác thì đổi sang Quạt – bài này chỉ Quạt mới đẩy được
	if f.current_weapon != Foxy3D.WEAPON_FAN:
		f.switch_weapon(Foxy3D.WEAPON_FAN)
	f.velocity = Vector3.ZERO
	f.face_direction(((fe.global_position - f.global_position) * Vector3(1, 0, 1)).normalized(), true)
	_draw_arrow(f.global_position, fe.global_position)
	return true


## Ba mũi tên trên cát từ Foxy tới con quái: hướng quạt
func _draw_arrow(from: Vector3, to: Vector3) -> void:
	_drop_arrow()
	var dir := (to - from) * Vector3(1, 0, 1)
	_arrow = Node3D.new()
	_arrow.process_mode = Node.PROCESS_MODE_ALWAYS      # game đang dừng
	add_child(_arrow)
	_arrow.global_position = Vector3(from.x, global_position.y + 0.12, from.z)
	_arrow.rotation.y = atan2(dir.x, dir.z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:                          # chữ V nằm trên đất, mũi nhọn về +Z
		var q := [Vector3(0, 0, 0.42), Vector3(0, 0, -0.04), Vector3(0.6 * s, 0, -0.54), Vector3(0.6 * s, 0, -0.08)]
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(q[k])
	var mesh := st.commit()
	var near := 1.25
	var far := maxf(dir.length() - 0.9, near)
	var n := clampi(1 + int((far - near) / 0.6), 1, 3)      # đứng sát thì ít mũi tên lại, khỏi chồng nhau
	near = maxf(near, far - 2.6)                           # đứng xa thì mũi tên dồn về phía con quái, trong vùng sáng
	for i in n:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(0.86, 1.0, 0.96, 0.15)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.z = lerpf(near, far, (i + 0.5) / n if n < 3 else i / 2.0)
		mi.add_to_group("no_highlight")
		mi.add_to_group("xray_ignore")
		_arrow.add_child(mi)
		# sáng lần lượt từ Foxy tới con quái
		var tw := mi.create_tween().set_loops()
		tw.tween_interval(0.16 * i + 0.01)
		tw.tween_property(m, "albedo_color:a", 0.95, 0.16)
		tw.tween_property(m, "albedo_color:a", 0.25, 0.45)
		tw.tween_interval(0.16 * (n - 1 - i) + 0.1)


func _drop_arrow() -> void:
	if is_instance_valid(_arrow):
		_arrow.queue_free()
	_arrow = null


## Quái đợt 1 vừa bị quạt gần một vật cản: dắt nó vào vật đó, để đứng góc nào quạt cũng choáng
func _guide_near(fe: ForestEnemy) -> void:
	var k := fe.get("_knock") as Vector3
	var flat := Vector3(k.x, 0, k.z)
	if flat.length() < 4.0:
		return
	var best := Vector3.ZERO
	var least := INF
	for p in rocks:
		var rock := get_node_or_null(p) as Node3D
		if rock == null:
			continue
		var to := (rock.global_position - fe.global_position) * Vector3(1, 0, 1)
		var d := to.length()
		if d < least and flat.normalized().dot(to / maxf(d, 0.01)) > (-0.6 if d < 4.2 else 0.5) and d < 6.5:
			least = d
			best = to / maxf(d, 0.01)
	if best != Vector3.ZERO:
		fe.set("_knock", best * flat.length() + Vector3.UP * k.y)


## Nhát quạt đầu tiên: đứng lệch cỡ nào cũng dắt con quái vào vật cản sát sau lưng nó
func _guide(fe: ForestEnemy, rock: Node3D) -> void:
	var k := fe.get("_knock") as Vector3
	var to := ((rock.global_position - fe.global_position) * Vector3(1, 0, 1)).normalized()
	var flat := Vector3(k.x, 0, k.z)
	if flat.length() > 4.0 and flat.normalized().dot(to) > -0.2:
		fe.set("_knock", to * flat.length() + Vector3.UP * k.y)


func _until(cond: Callable, limit: float) -> void:
	var t := 0.0
	while is_inside_tree() and t < limit and not _arena.suspended and not cond.call():
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


## Dùng chung (bài học hố cát khu 2): `stop` trả về true thì thôi không chui ra nữa
static func rise_from_sand(host: Node3D, fe: ForestEnemy, ground_y: float, secs: float, stop := Callable()) -> void:
	var at := fe.global_position
	var mound := MeshInstance3D.new()
	mound.mesh = SandPit.disc_mesh()
	var wide := 1.6 + fe.scaled_radius() * 2.0
	var mat := SandPit.sand_material({"radii": Vector2(wide, wide), "depth": 0.0, "open": 0.0, "grow": 0.2, "bulge": 0.0, "heap": 1.0})
	mound.material_override = mat
	mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mound.add_to_group("xray_ignore")
	mound.add_to_group("no_highlight")
	host.add_child(mound)
	mound.global_position = Vector3(at.x, ground_y + 0.03, at.z)
	Sfx.play_3d(&"hammer_shockwave", at, -10.0, 0.1, 1.3)
	var up := mound.create_tween()
	up.tween_method(func(k: float) -> void:
		mat.set_shader_parameter("grow", lerpf(0.25, 1.0, smoothstep(0.0, 0.7, k)))
		mat.set_shader_parameter("bulge", 0.8 * k * k + 0.07 * k * sin(k * 60.0)), 0.0, 1.0, secs)
	for i in 3:
		host.get_tree().create_timer(secs * (0.1 + 0.3 * i)).timeout.connect(func() -> void:
			if is_instance_valid(host) and host.is_inside_tree():
				SandFx.puff(host, at, wide * 0.7, 10))
	await up.finished
	if not is_instance_valid(host) or not host.is_inside_tree() or not is_instance_valid(fe):
		return
	var down := mound.create_tween()
	down.tween_method(func(v: float) -> void: mat.set_shader_parameter("bulge", v), 0.8, 0.12, 0.5)
	# ụ cát xẹp rồi vùi lại
	down.tween_interval(1.4)
	down.tween_method(func(v: float) -> void: mat.set_shader_parameter("grow", v), 1.0, 0.05, 0.9)
	down.tween_callback(mound.queue_free)
	if fe.is_dead() or (stop.is_valid() and stop.call()):
		return
	fe.set_active(true)
	fe.set_physics_process(false)
	fe.visual.scale = Vector3.ONE * fe.total_scale()
	var base := fe.visual.position.y
	fe.visual.position.y = base - fe.scaled_height() - 0.3
	SandFx.puff(host, at, wide, 22)
	SandFx.spout(host, at, 0.75, 1.5, 0.18)
	Sfx.play_3d(&"land", at, 1.0, 0.1, 0.75)
	var pop := fe.create_tween()
	pop.tween_property(fe.visual, "position:y", base, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await pop.finished
	if is_instance_valid(fe):
		fe.visual.position.y = base
		if fe.active and not fe.is_dead():
			fe.set_physics_process(true)


## Chỗ trồi lên quá sát Foxy thì đổi sang phía đối diện của bãi
func _keep_gap(fe: ForestEnemy) -> void:
	var f := SandTravel.foxy_of(get_tree())
	if f == null:
		return
	var d := fe.global_position - global_position
	for a in [0.0, PI, PI * 0.5, -PI * 0.5, PI * 0.75, -PI * 0.75, PI * 0.25, -PI * 0.25]:
		var q := d.rotated(Vector3.UP, a)
		var n := Vector2(q.x / radii.x, q.z / radii.y).length()
		if n > 0.85:
			q *= 0.85 / n
		var p := global_position + Vector3(q.x, d.y, q.z)
		if Vector2(p.x - f.global_position.x, p.z - f.global_position.z).length() >= min_gap and not _blocked(p):
			fe.global_position = p
			fe.home = p
			return


## Có trụ / tảng đá ở chỗ định trồi lên không
func _blocked(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.9
	q.shape = s
	q.transform.origin = p + Vector3.UP * 1.1
	q.collision_mask = 1
	q.exclude = ForestTerrain.query_exclude()
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Giữ quái trong bãi: đuổi tới mép thì đứng lại chờ, bị Quạt đẩy vào bão thì gió trả về
func _physics_process(delta: float) -> void:
	if _arena == null or not _arena.running:
		return
	var f := SandTravel.foxy_of(get_tree())
	var out := f != null and _norm(f.global_position) > 1.12
	var first := _first_wave()
	for w in _arena.get_children():
		for n in w.get_children():
			var fe := n as ForestEnemy
			if fe == null or fe == _lesson_foe or not fe.active or fe.is_dead():
				continue
			var slam := float(fe.get("_slam_t"))
			if w == first and slam > float(_slam.get(fe, 0.0)):
				_guide_near(fe)
			_slam[fe] = slam
			var k := _norm(fe.global_position)
			# đang bị Quạt đẩy / choáng thì được văng quá mép một chút – cho chạm tới hai cây ở cửa bão
			var pushed := float(fe.get("_slam_t")) > 0.0 or fe.state == ForestEnemy.State.STUN
			if k > (1.16 if pushed else 1.0):
				var d := fe.global_position - global_position
				var inside := global_position + Vector3(d.x / k, d.y, d.z / k)
				fe.global_position = inside if k > 1.2 else fe.global_position.move_toward(inside, 7.0 * delta)
			if out and k > 0.95 and fe.state == ForestEnemy.State.CHASE:
				fe.call("_release_token")
				fe.call("_set_state", ForestEnemy.State.RECOVER)
			elif out and k > 0.9 and fe.state == ForestEnemy.State.RECOVER:
				fe.set("_state_time", 0.0)       # chờ Foxy quay lại


func _norm(p: Vector3) -> float:
	return Vector2((p.x - global_position.x) / radii.x, (p.z - global_position.z) / radii.y).length()
