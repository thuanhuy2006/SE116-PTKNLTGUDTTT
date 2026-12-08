class_name SquirrelThief
extends Node3D

## Sóc trộm – thử thách phụ "đuổi bắt" (không phải quái: không tấn công, không làm Foxy mất máu).
## Mỗi node là MỘT lần gặp (S1 cướp, S2 rượt, S3 bắt). Lần sau chỉ hiện khi lần trước (`requires`) đã xong.
##
## - Chờ ở điểm đầu `route`; Foxy tới gần (`trigger_radius`) thì bỏ chạy theo `route` (điểm thế giới, chạy vòng lặp).
##   Đoạn chênh cao > 0,8 m hoặc `jump_all` thì sóc nhảy vòng cung (sóc không cần bậc thang).
## - Tới mỗi điểm mốc: dừng trêu `taunt_time` giây ("Chít chít!") – lúc này chém trúng được.
##   Đang nhảy giữa không trung cũng chém trúng được (nhảy chém). Đang chạy thì né mất.
## - Tự cân khoảng cách: Foxy xa > `slow_distance` thì chạy chậm, xa > `wait_distance` thì ngồi chờ;
##   Foxy áp sát < 3 m thì tăng tốc một đoạn. Bỏ xa > `lost_distance` quá 4 s thì sóc quay về mốc trước đó trêu tiếp.
## - Mỗi nhát trúng: lộn nhào, rơi `amber_per_hit` Hổ phách. Đủ `hits_required`:
##   + lần thường: chạy hết vòng rồi biến mất (lần sau xuất hiện ở khu khác);
##   + lần cuối (`final_encounter`): kiệt sức ngồi bệt, rồi dẫn Foxy về tổ `nest` → thưởng `nest_amber` + bình máu,
##     sau đó về ngồi ở trại (`camp_spot`).
## - `night_only`: chỉ xuất hiện ban đêm (S3 trong sương); trời sáng thì trốn, giữ số nhát đã trúng.
## - Mũi tên ở mép màn hình chỉ hướng sóc khi sóc đang chạy mà ra khỏi khung hình.
## - `throw_target` (tùy chọn): sóc ngậm một món đồ (nụ hoa, màu `carry_color`) thay cho Hổ phách. Trúng đủ nhát thì ném món đồ
##   theo đường vòng cung lên node đó (gọi `receive_item(from)` của node) rồi mới bỏ chạy như thường.

signal started
signal hit_taken(hits: int)
signal finished

enum State { HIDDEN, WAIT, RUN, TAUNT, TUMBLE, FLEE, EXHAUSTED, LEAD, DONE, CARRY }

@export var route: PackedVector3Array = PackedVector3Array()
@export var requires: NodePath
@export var hits_required := 1
@export var amber_per_hit := 5
@export var final_encounter := false
@export var nest := Vector3.ZERO
@export var nest_amber := 20
@export var camp_spot := Vector3.ZERO
@export var night_only := false
@export var jump_all := false
@export var trigger_radius := 7.0
@export var run_speed := 7.0
@export var slow_speed := 3.5
@export var sprint_speed := 8.5
@export var taunt_time := 1.6
@export var slow_distance := 12.0
@export var wait_distance := 17.0
@export var lost_distance := 25.0
@export_multiline var intro_text := "Sóc trộm cướp Hổ phách rồi chạy mất! Đuổi theo!"
## Ném món đồ đang ngậm lên node này khi bị bắt đủ nhát (node có hàm receive_item(from: Vector3), ví dụ BeehiveTrap)
@export var throw_target: NodePath
@export_multiline var throw_text := "Sóc ném món đồ lên tổ ong!"
## Câu báo khi sóc bắt đầu mang món đồ chạy về tổ ong
@export_multiline var carry_text := "Sóc ngậm món đồ chạy về phía tổ ong! Bám theo nó."
## Màu món đồ sóc ngậm khi có `throw_target` (ví dụ nụ hoa xanh)
@export var carry_color := Color(0.4, 0.55, 1.0)

var state: State = State.HIDDEN
var hits := 0
var _idx := 0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _seg_t := 0.0
var _seg_len := 1.0
var _jumping := false
var _state_t := 0.0
var _sprint := 0.0
var _lost := 0.0
var _player: Node3D
var _req: Node
var _vis: Node3D
var _body: Node3D
var _tail: Node3D
var _amber_gem: Node3D
var _say: Label3D
var _area: Area3D
var _arrow_layer: CanvasLayer
var _arrow: Polygon2D
var _intro_done := false
## Mang đồ về tổ ong: 0 nhảy tới gốc cây, 1 leo thân, 2 bò ra cành, 3 nhét đồ + trêu
var _carry_phase := 0
var _carry_tgt: Node3D


func _ready() -> void:
	add_to_group("squirrel")
	_req = get_node_or_null(requires)
	_build_visual()
	_build_area()
	_build_arrow()
	visible = false
	_area.monitorable = false
	if route.size() > 0:
		global_position = route[0]
	if SaveManager.is_cleared(self):
		_restore_cleared_state()


func _restore_cleared_state() -> void:
	_set_state(State.DONE)
	_area.monitorable = false
	_amber_gem.visible = false
	if final_encounter and camp_spot != Vector3.ZERO:
		visible = true
		global_position = camp_spot
	else:
		visible = false
	var tgt := get_node_or_null(throw_target) as Node3D
	if tgt and tgt.has_method("receive_item") and not SaveManager.is_cleared(tgt):
		tgt.call_deferred("receive_item", global_position)
	finished.emit.call_deferred()


func is_finished() -> bool:
	return state == State.DONE


func is_hittable() -> bool:
	return state in [State.WAIT, State.TAUNT] or (state == State.RUN and _jumping)


# ---------------------------------------------------------------------
# Vòng trạng thái
# ---------------------------------------------------------------------

func _process(delta: float) -> void:
	_state_t += delta
	if _player == null or not is_instance_valid(_player):
		var ps := get_tree().get_nodes_in_group("player")
		_player = ps[0] if ps.size() > 0 else null
	var pd := _player_dist()
	match state:
		State.HIDDEN:
			if _can_appear():
				_appear()
		State.WAIT:
			_idle_anim(delta)
			if night_only and not DayNight.is_night:
				_hide_for_day()
			elif pd < trigger_radius:
				if not _intro_done:
					_intro_done = true
					get_tree().call_group("hud", "flash_message", intro_text, 2.5)
					started.emit()
				_say_text("Chít chít!")
				_next_segment()
		State.RUN, State.FLEE:
			if night_only and not DayNight.is_night and state == State.RUN:
				_hide_for_day()
				return
			_run(delta, pd)
		State.TAUNT:
			_taunt_anim(delta)
			if night_only and not DayNight.is_night:
				_hide_for_day()
			elif _state_t >= taunt_time and pd < wait_distance:
				_next_segment()
		State.TUMBLE:
			_vis.rotation.x = minf(_state_t / 0.6, 1.0) * TAU
			if _state_t >= 0.7:
				_vis.rotation.x = 0.0
				_after_tumble()
		State.EXHAUSTED:
			_vis.position.y = -0.15
			_body.rotation.z = sin(_state_t * 3.0) * 0.08
			if _state_t >= 1.8:
				_vis.position.y = 0.0
				_say_text("Theo tớ…")
				_set_state(State.LEAD)
				_begin_segment(global_position, nest)
		State.LEAD:
			if pd < 8.0 or _seg_t > 0.0:
				_advance(delta, slow_speed)
			if _seg_t >= 1.0:
				_reward_at_nest()
		State.DONE:
			_idle_anim(delta)
		State.CARRY:
			_carry(delta, pd)
	_update_arrow()


func _can_appear() -> bool:
	if _req != null and not bool(_req.call("is_finished")):
		return false
	if night_only and not DayNight.is_night:
		return false
	return route.size() >= 2


func _appear() -> void:
	visible = true
	_area.monitorable = true
	_idx = 0
	global_position = route[0]
	_set_state(State.WAIT)


func _hide_for_day() -> void:
	visible = false
	_area.monitorable = false
	_idx = 0
	global_position = route[0]
	_jumping = false
	_set_state(State.HIDDEN)


func _set_state(s: State) -> void:
	state = s
	_state_t = 0.0


func _player_dist() -> float:
	if _player == null:
		return 999.0
	var a := global_position
	var b := _player.global_position
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


func _next_segment() -> void:
	var from := route[_idx]
	_idx = (_idx + 1) % route.size()
	_begin_segment(global_position if state == State.WAIT else from, route[_idx])
	if state != State.FLEE:
		_set_state(State.RUN)


func _begin_segment(a: Vector3, b: Vector3) -> void:
	_from = a
	_to = b
	_seg_t = 0.0
	_seg_len = maxf(Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z)), 0.3)
	_jumping = jump_all or absf(b.y - a.y) > 0.8 or _seg_len > 9.0
	var d := b - a
	d.y = 0.0
	if d.length_squared() > 0.01:
		_vis.rotation.y = atan2(d.x, d.z)


func _run(delta: float, pd: float) -> void:
	var spd := run_speed
	if state == State.FLEE:
		spd = sprint_speed
	else:
		if pd < 3.0 and _sprint <= 0.0:
			_sprint = 1.5
		if _sprint > 0.0:
			_sprint -= delta
			spd = sprint_speed
		elif pd > wait_distance:
			spd = 0.0
		elif pd > slow_distance:
			spd = slow_speed
		# Bị bỏ xa quá lâu: quay về mốc trước đó
		if pd > lost_distance:
			_lost += delta
			if _lost >= 4.0:
				_lost = 0.0
				var back := (_idx - 1 + route.size()) % route.size()
				global_position = route[back]
				_idx = back
				_jumping = false
				_set_state(State.TAUNT)
				return
		else:
			_lost = 0.0
	if spd <= 0.0 and not _jumping:
		_taunt_anim(delta)
		return
	_advance(delta, maxf(spd, slow_speed) if _jumping else spd)
	_run_anim(delta)
	if _seg_t >= 1.0:
		_jumping = false
		if state == State.FLEE:
			if _idx == 0:
				_finish_encounter()
			else:
				_next_segment()
		else:
			_set_state(State.TAUNT)
			_say_text(["Chít chít!", "Hí hí!", "Bắt tớ đi!", "Chậm quá!"][randi() % 4])


func _advance(delta: float, spd: float) -> void:
	_seg_t = minf(_seg_t + spd * delta / _seg_len, 1.0)
	var p := _from.lerp(_to, _seg_t)
	if _jumping:
		p.y += sin(_seg_t * PI) * (1.6 + _seg_len * 0.12)
	global_position = p


# ---------------------------------------------------------------------
# Trúng đòn
# ---------------------------------------------------------------------

func on_tail_hit(_from_pos: Vector3, _from_echo: bool) -> void:
	if not visible:
		return
	if not is_hittable():
		if state == State.RUN:
			_say_text("Hụt rồi!")
		return
	hits += 1
	hit_taken.emit(hits)
	Sfx.play_3d(&"hit_enemy", global_position, -1.0, 0.08, 1.35)
	_jumping = false
	var scene_root := get_tree().current_scene if get_tree().current_scene else get_parent()
	var drop := global_position
	drop.y = _ground_y_below(drop)
	AmberPickup.spawn(scene_root, drop + Vector3(0, 0.3, 0), amber_per_hit)
	_say_text("Á á!")
	_set_state(State.TUMBLE)
	if _player:
		var away := global_position - _player.global_position
		away.y = 0.0
		if away.length_squared() > 0.01:
			global_position += away.normalized() * 0.8


func _after_tumble() -> void:
	if hits >= hits_required:
		var tgt := get_node_or_null(throw_target) as Node3D
		if tgt and _amber_gem.visible:
			if tgt.has_method("climb_base") and tgt.has_method("perch_point"):
				_start_carry(tgt)
				return
			_throw_item(tgt)
		if final_encounter:
			_say_text("Hết sức rồi…")
			_amber_gem.visible = false
			_set_state(State.EXHAUSTED)
		else:
			_say_text("Không bắt được tớ đâu!")
			_set_state(State.FLEE)
			_next_segment()
	else:
		_next_segment()


## Ném món đồ đang ngậm theo đường vòng cung tới `tgt`
func _throw_item(tgt: Node3D) -> void:
	_amber_gem.visible = false
	Sfx.play_3d(&"jump", global_position, -0.5, 0.06, 1.30)
	_say_text("Ném nè!")
	get_tree().call_group("hud", "flash_message", throw_text, 2.5)
	var item := MeshInstance3D.new()
	item.mesh = _amber_gem.mesh
	item.material_override = _amber_gem.material_override
	item.top_level = true
	add_child(item)
	var a := _amber_gem.global_position
	var b := tgt.global_position
	if tgt.has_method("item_point"):
		b = tgt.call("item_point")
	item.global_position = a
	var t := create_tween()
	t.tween_method(func(k: float) -> void:
		var p := a.lerp(b, k)
		p.y += sin(k * PI) * (2.5 + a.distance_to(b) * 0.15)
		item.global_position = p, 0.0, 1.0, 1.1)
	t.tween_callback(func() -> void:
		item.queue_free()
		if tgt.has_method("receive_item"):
			tgt.call("receive_item", a))


# ---------------------------------------------------------------------
# Mang món đồ về tổ ong: nhảy từng quãng ~6 m tới gốc cây → leo lên → bò ra cành
# → nhét đồ vào tổ → ngồi trên cành trêu → nhảy xuống bỏ chạy theo đường cũ.
# Foxy ở xa thì sóc đứng chờ (không để mất dấu), không chém được trong lúc này.
# ---------------------------------------------------------------------

func _start_carry(tgt: Node3D) -> void:
	_carry_tgt = tgt
	_carry_phase = 0
	_set_state(State.CARRY)
	_say_text("Giấu đi đâu ta…")
	get_tree().call_group("hud", "flash_message", carry_text, 2.5)
	_next_hop()


func _next_hop() -> void:
	var base: Vector3 = _carry_tgt.call("climb_base")
	var d := Vector2(base.x - global_position.x, base.z - global_position.z)
	var to := base
	if d.length() > 6.5:
		var step := d.normalized() * 6.0
		to = Vector3(global_position.x + step.x, 0.0, global_position.z + step.y)
		to.y = _ground_at(to, maxf(global_position.y, base.y) + 6.0)
	_begin_segment(global_position, to)
	_jumping = true


func _carry(delta: float, pd: float) -> void:
	match _carry_phase:
		0:
			# Chờ Foxy giữa các cú nhảy nếu bị bỏ xa
			if _seg_t <= 0.0 and pd > wait_distance:
				_taunt_anim(delta)
				return
			_advance(delta, run_speed * (0.6 if pd > slow_distance else 1.0))
			_run_anim(delta)
			if _seg_t >= 1.0:
				_jumping = false
				var base: Vector3 = _carry_tgt.call("climb_base")
				if Vector2(base.x - global_position.x, base.z - global_position.z).length() < 0.3:
					# Leo thẳng lên thân cây tới độ cao cành
					_carry_phase = 1
					var perch: Vector3 = _carry_tgt.call("perch_point")
					_climb_to(Vector3(base.x, perch.y, base.z))
					_vis.rotation.x = -1.2
				else:
					_next_hop()
		1, 2:
			_seg_t = minf(_seg_t + 3.2 * delta / _seg_len, 1.0)
			global_position = _from.lerp(_to, _seg_t)
			_run_anim(delta)
			if _seg_t >= 1.0:
				if _carry_phase == 1:
					_carry_phase = 2
					_vis.rotation.x = 0.0
					_climb_to(_carry_tgt.call("perch_point"))
				else:
					_carry_phase = 3
					_state_t = 0.0
					_amber_gem.visible = false
					_say_text("Giấu ở đây nè!")
					if _carry_tgt.has_method("receive_item"):
						_carry_tgt.call("receive_item", global_position)
					get_tree().call_group("hud", "flash_message", throw_text, 3.0)
		3:
			_taunt_anim(delta)
			if _player:
				var d := _player.global_position - global_position
				_vis.rotation.y = atan2(d.x, d.z)
			if _state_t >= 1.2 and _state_t - delta < 1.2:
				_say_text("Lấy được thì lấy!")
			if _state_t >= 2.8:
				# Nhảy khỏi cành, bỏ chạy theo đường cũ
				_say_text("Hí hí!")
				_set_state(State.FLEE)
				_begin_segment(global_position, route[_idx])
				_jumping = true


func _climb_to(p: Vector3) -> void:
	_from = global_position
	_to = p
	_seg_t = 0.0
	_seg_len = maxf(_from.distance_to(_to), 0.3)
	var d := _to - _from
	d.y = 0.0
	if d.length_squared() > 0.01:
		_vis.rotation.y = atan2(d.x, d.z)


## Độ cao mặt đất tại (x, z), dò từ độ cao `top` xuống
func _ground_at(p: Vector3, top: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, top - 25.0, p.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else global_position.y


func _finish_encounter() -> void:
	visible = false
	_area.monitorable = false
	_set_state(State.DONE)
	SaveManager.mark_cleared(self)
	finished.emit()


func _reward_at_nest() -> void:
	Sfx.play_3d(&"chest_open", nest, 0.0, 0.04, 1.10)
	var scene_root := get_tree().current_scene if get_tree().current_scene else get_parent()
	AmberPickup.spawn(scene_root, nest + Vector3(0, 0.6, 1.2), nest_amber)
	var h := HealthPickup.new()
	h.top_level = true
	h.position = nest + Vector3(1.2, 0.3, 1.2)
	scene_root.add_child.call_deferred(h)
	get_tree().call_group("hud", "flash_message", "Tổ sóc! Sóc trả lại %d Hổ phách và một bình máu." % nest_amber, 3.0)
	_set_state(State.DONE)
	SaveManager.mark_cleared(self)
	finished.emit()
	# Về ngồi ở trại
	var t := create_tween()
	t.tween_interval(3.0)
	t.tween_callback(func() -> void:
		if camp_spot != Vector3.ZERO:
			global_position = camp_spot
		_area.monitorable = false
		_amber_gem.visible = false)


func _ground_y_below(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 12.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else p.y


# ---------------------------------------------------------------------
# Hình (dựng bằng code: thân xám xanh, đuôi bông rất to, ngậm khối Hổ phách phát sáng)
# ---------------------------------------------------------------------

func _build_visual() -> void:
	_vis = Node3D.new()
	_vis.name = "Visual"
	add_child(_vis)
	_body = Node3D.new()
	_body.name = "Body"
	_vis.add_child(_body)
	var fur := Vis.mat(Color(0.52, 0.58, 0.68))
	var belly := Vis.mat(Color(0.92, 0.88, 0.8))
	var dark := Vis.mat(Color(0.12, 0.12, 0.15))
	var b := Vis.node(_body, "Torso", Vis.sphere(0.32), fur, Vector3(0, 0.38, 0))
	b.scale = Vector3(0.9, 1.05, 1.15)
	Vis.node(_body, "Belly", Vis.sphere(0.22), belly, Vector3(0, 0.33, 0.14)).scale = Vector3(0.9, 1.1, 0.7)
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.72, 0.18)
	_body.add_child(head)
	Vis.node(head, "Skull", Vis.sphere(0.24), fur, Vector3.ZERO)
	Vis.node(head, "Cheeks", Vis.sphere(0.16), belly, Vector3(0, -0.07, 0.13)).scale = Vector3(1.3, 0.8, 0.8)
	for s in [-1.0, 1.0]:
		Vis.node(head, "Ear%d" % int(s), Vis.cyl(0.0, 0.09, 0.26, 5), fur, Vector3(s * 0.13, 0.25, -0.02), Vector3(0, 0, -s * 0.25))
		Vis.node(head, "EarTuft%d" % int(s), Vis.cyl(0.0, 0.04, 0.14, 4), dark, Vector3(s * 0.15, 0.4, -0.02), Vector3(0, 0, -s * 0.25))
		Vis.node(head, "Eye%d" % int(s), Vis.sphere(0.055), dark, Vector3(s * 0.1, 0.05, 0.2))
		Vis.node(_body, "Foot%d" % int(s), Vis.sphere(0.1), fur, Vector3(s * 0.15, 0.08, 0.1)).scale = Vector3(1, 0.6, 1.5)
	Vis.node(head, "Nose", Vis.sphere(0.04), Vis.mat(Color(0.9, 0.5, 0.55)), Vector3(0, -0.02, 0.27))
	var gem_mat := Vis.mat(Color(1.0, 0.68, 0.18), true)
	gem_mat.emission_energy_multiplier = 1.6
	if not throw_target.is_empty():
		gem_mat = Vis.mat(carry_color, true).duplicate() as StandardMaterial3D
		gem_mat.emission_energy_multiplier = 0.8
	_amber_gem = Vis.node(head, "Amber", Vis.sphere(0.13, 0.24), gem_mat, Vector3(0, -0.16, 0.26))
	# Đuôi bông: chuỗi khối cong lên phía sau, to gấp đôi thân
	_tail = Node3D.new()
	_tail.name = "Tail"
	_tail.position = Vector3(0, 0.3, -0.3)
	_body.add_child(_tail)
	var tail_fur := Vis.mat(Color(0.6, 0.66, 0.76))
	var pts := [Vector3(0, 0.05, -0.1), Vector3(0, 0.35, -0.3), Vector3(0, 0.75, -0.3), Vector3(0, 1.05, -0.12), Vector3(0, 1.15, 0.12)]
	var sizes := [0.2, 0.3, 0.34, 0.3, 0.22]
	for i in pts.size():
		Vis.node(_tail, "Puff%d" % i, Vis.sphere(sizes[i]), tail_fur, pts[i])
	Vis.node(_tail, "Tip", Vis.sphere(0.16), belly, Vector3(0, 1.22, 0.28))
	_say = Label3D.new()
	_say.name = "Say"
	_say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_say.font_size = 56
	_say.outline_size = 12
	_say.pixel_size = 0.01
	_say.no_depth_test = true
	_say.position = Vector3(0, 2.0, 0)
	_say.modulate = Color(1, 0.95, 0.7, 0)
	add_child(_say)


func _build_area() -> void:
	add_to_group("tail_hittable")
	_area = Area3D.new()
	_area.name = "HitArea"
	_area.collision_layer = 1
	_area.collision_mask = 0
	_area.monitoring = false
	add_child(_area)
	var cs := CollisionShape3D.new()
	cs.shape = Vis.sphere_shape(1.2)
	cs.position.y = 0.5
	_area.add_child(cs)


func _idle_anim(delta: float) -> void:
	_body.position.y = absf(sin(_state_t * 3.0)) * 0.03
	_tail.rotation.z = sin(_state_t * 2.0) * 0.12
	_body.rotation.z = lerpf(_body.rotation.z, 0.0, 8.0 * delta)


func _run_anim(_delta: float) -> void:
	_body.position.y = absf(sin(_state_t * 16.0)) * 0.12
	_tail.rotation.x = -0.35 + sin(_state_t * 16.0) * 0.15
	_body.rotation.z = 0.0


func _taunt_anim(_delta: float) -> void:
	_body.position.y = absf(sin(_state_t * 9.0)) * 0.18
	_body.rotation.z = sin(_state_t * 7.0) * 0.3
	_tail.rotation.z = sin(_state_t * 12.0) * 0.4


func _say_text(t: String) -> void:
	_say.text = t
	var tw := create_tween()
	tw.tween_property(_say, "modulate:a", 1.0, 0.1)
	tw.tween_interval(1.0)
	tw.tween_property(_say, "modulate:a", 0.0, 0.4)


# ---------------------------------------------------------------------
# Mũi tên mép màn hình
# ---------------------------------------------------------------------

func _build_arrow() -> void:
	_arrow_layer = CanvasLayer.new()
	_arrow_layer.name = "Arrow"
	_arrow_layer.layer = 5
	add_child(_arrow_layer)
	_arrow = Polygon2D.new()
	_arrow.polygon = PackedVector2Array([Vector2(22, 0), Vector2(-12, -14), Vector2(-6, 0), Vector2(-12, 14)])
	_arrow.color = Color(1.0, 0.72, 0.25)
	_arrow.visible = false
	_arrow_layer.add_child(_arrow)


func _update_arrow() -> void:
	var chasing := visible and state in [State.RUN, State.TAUNT, State.TUMBLE, State.FLEE, State.LEAD, State.EXHAUSTED, State.CARRY]
	var cam := get_viewport().get_camera_3d()
	if not chasing or cam == null:
		_arrow.visible = false
		return
	var p := global_position + Vector3.UP * 0.6
	var size := get_viewport().get_visible_rect().size
	if cam.is_position_in_frustum(p):
		var sp := cam.unproject_position(p)
		if Rect2(Vector2.ZERO, size).grow(-30).has_point(sp):
			_arrow.visible = false
			return
	var center := size / 2.0
	var target := cam.unproject_position(p)
	if cam.is_position_behind(p):
		target = center - (target - center)
	var dir := (target - center).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	var k := minf((size.x / 2.0 - 40.0) / maxf(absf(dir.x), 0.001), (size.y / 2.0 - 40.0) / maxf(absf(dir.y), 0.001))
	_arrow.position = center + dir * k
	_arrow.rotation = dir.angle()
	_arrow.visible = true
