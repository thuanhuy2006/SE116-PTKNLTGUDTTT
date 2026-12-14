@tool
class_name FloatingProp
extends AnimatableBody3D

## Vật nổi theo mực nước chung (`SwampWaterLevel`): mặt trên luôn cao hơn mặt nước `deck` m; nước rút thấp hơn đáy
## (`floor_y` – dò địa hình dưới vật) thì nằm trên bùn. Foxy đứng lên được (AnimatableBody – nâng / hạ người đứng trên).
## `kind`: "raft" bè gỗ 4 × 4 m (mặt bè ngang mặt bậc đất khi nổi – builder đặt `deck` 0,55) · "lily" lá sen khổng lồ Ø 3,2 m
## · "log" khúc gỗ lớn dài 6 m · "crate" thùng gỗ 3,6 × 3,6 m (bậc nhảy nổi).
## · "boat" thuyền gỗ 9 × 3,6 m: mạn 0,7 m hai bên chừa lối lên giữa thân, mũi và đuôi để trống (xác thuyền / phà).
## Chạy theo tuyến `route` (các điểm x, z – không dùng cùng ray):
##   - `route_mode` "loop": trôi liên tục dọc tuyến (`route_speed` m/s, bắt đầu cách đầu tuyến `route_offset` m), tới cuối
##     thì chìm dần rồi trồi lại ở đầu tuyến (gỗ trôi sông); chỉ trôi khi đang nổi – mắc cạn thì nằm im.
##   - `route_mode` "ferry": phà – Foxy đứng lên (đang nổi) `ferry_wait` giây → chạy sang đầu kia tuyến rồi dừng; đứng lên
##     lại thì chạy về. Hướng vật giữ nguyên (không xoay theo tuyến – người đứng trên không bị quay).
##   - `route_mode` "pingpong": trôi qua lại mãi giữa 2 đầu tuyến (lá sen ③ → ④): tốc độ trung bình `route_speed`, chậm dần
##     khi tới đầu tuyến, đứng `pingpong_pause` s rồi QUAY ĐẦU (không chìm); `route_offset` = lệch pha (s).
## `route_source` (node có `is_on`, ví dụ `RopePost`): chưa bật thì tuyến chưa chạy – gỗ trôi còn ẩn (bè gỗ ùn chưa vỡ:
## khi vỡ, từng khúc lần lượt trồi lên ở đầu tuyến cách nhau `route_offset / route_speed` giây), phà còn bị buộc.
## Vật đứng yên (`route_mode` "none", ví dụ phao lòng hố ③) có `route_source`: ẩn (không va chạm) tới khi nguồn bật rồi trồi lên.
## Phà: `call_to(at_end)` – chuông ở bến gọi phà chạy về (không cần người đứng trên). Foxy hồi sinh (Level gọi
## `on_player_respawned` qua group "arena") mà không đứng trên phà → phà tự chạy về bến gần điểm hồi sinh nhất.
## `min_float_y`: mặt nước phải cao ít nhất mức này vật mới nổi lên (thấp hơn thì nằm trên đáy dù có nước – xác thuyền
## kẹt bùn chỉ nổi khi nước Cao). Đang không nổi mà chìm dưới nước thì hình nghiêng nhẹ (`wreck_tilt`).
## Vật có ray (`rail_end` khác 0 – khúc gỗ, thùng): đang nổi, trúng gió Quạt (`apply_wind_impulse`) → trôi dọc ray tới `rail_end`
## (hoặc ngược về chỗ cũ nếu gió thổi ngược); mắc cạn thì không đẩy được. Group `wind_pushable` + `no_gun_auto_aim`.

@export_enum("raft", "lily", "log", "crate", "boat", "pontoon") var kind := "raft":
	set(v):
		kind = v
		_rebuild()
@export var ctrl: NodePath
@export var terrain: NodePath
@export var deck := 0.32
@export var rail_end := Vector3.ZERO
@export var drift_time := 3.2
@export var route := PackedVector2Array()
@export_enum("none", "loop", "ferry", "pingpong") var route_mode := "none"
@export var pingpong_pause := 0.6
@export var route_speed := 2.0
@export var route_offset := 0.0
@export var ferry_wait := 0.8
## Khúc gỗ trôi: hướng thân theo tuyến
@export var align_to_route := true
@export var route_source: NodePath
## Thêm nguồn: tuyến chỉ chạy khi MỌI nguồn bật (bánh lái + dây neo + đợt quái…)
@export var route_sources: Array[NodePath] = []
@export var min_float_y := -99.0
## Phao bị xích xuống đáy: nước cao hơn mức này thì phao bị kéo chìm (mặt phao = `max_float_y` + `deck` dưới mặt nước)
@export var max_float_y := 99.0
## Lá sen tự do: đạn Súng trúng (vùng `ShotProxy` → `push_from_shot`) đẩy trôi theo hướng bắn; không trôi lên chỗ cạn; trôi vào vòng lau neo
## (group `lily_anchor`) thì mắc lại luôn. `free_bounds`: hình chữ nhật (x, z, rộng, sâu) giới hạn vùng trôi.
@export var pushable := false
@export var free_bounds := Rect2()
@export var push_speed := 5.5
@export var wreck_tilt := 0.0
## Không nổi (nằm đáy): lún xuống bùn thêm chừng này (xác thuyền – mặt sàn gần ngang mặt bùn, đi bộ vào được)
@export var wreck_sink := 0.0
## Ván mục (> 0): Foxy đứng trên quá chừng này giây (khi đang nổi) → ván sụp chìm, hết va chạm `rot_down` s rồi nổi lại
@export var rot_time := 0.0
@export var rot_down := 3.5

signal ferry_arrived(at_end: bool)

var floor_y := -99.0
var _t := 0.0
var _rail_t := 0.0
var _rail_start := Vector3.ZERO
var _drifting := false
var _vis: Node3D
var _cs: CollisionShape3D
var _cum: PackedFloat32Array = PackedFloat32Array()
var _rlen := 0.0
var _dist := 0.0
var _ferry_dir := 1.0
var _ferry_moving := false
var _ride_t := 0.0
var _base_rot := 0.0
var _released := true
var _vel := Vector2.ZERO
var anchored := false
## Vị trí (x, z) của lá sen tự do – AnimatableBody đồng bộ vật lý: đặt `position` giữa chừng không giữ được
var _fpos := Vector2.ZERO
var _yc := -999.0
var _appear_delay := 0.0
var _pp_t := 0.0
var _rot_t := 0.0
var _rot_sink := 0.0
var _rot_wait := 0.0
## Ván đang chao (cá sấu húc – `jolt`)
var _jolt := 0.0
## Phà đang chạy (cho test / HUD)
var moving: bool:
	get:
		return _ferry_moving


func _ready() -> void:
	sync_to_physics = true
	collision_layer = 1
	collision_mask = 0
	add_to_group("bullet_pass_through")
	if (kind == "log" or kind == "crate") and not Engine.is_editor_hint():
		add_to_group("wind_pushable")
		add_to_group("no_gun_auto_aim")
	_rail_start = position
	_fpos = Vector2(position.x, position.z)
	_base_rot = rotation.y
	_rebuild()
	_init_route()
	if not Engine.is_editor_hint() and route_mode == "ferry":
		add_to_group("arena")
	if pushable and not Engine.is_editor_hint():
		var a := Area3D.new()
		a.name = "ShotProxy"
		a.set_script(preload("res://components/swamp/shot_proxy.gd"))
		a.collision_layer = 8
		a.collision_mask = 0
		a.monitoring = false
		var ac := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 1.4
		cy.height = 2.6
		ac.shape = cy
		ac.position.y = 1.2
		a.add_child(ac)
		add_child(a)
	if not Engine.is_editor_hint() and not route_source.is_empty():
		_released = false
		if route_mode == "loop" or route_mode == "pingpong" or route_mode == "none":
			_set_shown(false)
	if not Engine.is_editor_hint():
		_probe_floor.call_deferred()


## Đạn Súng trúng vùng nhận đạn (ShotProxy) của lá sen tự do → đẩy theo hướng từ Foxy tới chỗ trúng
func push_from_shot(impact: Vector3) -> void:
	if not pushable or anchored:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var d := Vector2(impact.x - (p.global_position.x if p else impact.x), impact.z - (p.global_position.z if p else impact.z))
	if d.length() < 0.01:
		return
	_vel = d.normalized() * push_speed


func _step_free(delta: float, wy: float) -> void:
	if anchored:
		return
	if _vel.length() < 0.05:
		_vel = Vector2.ZERO
		return
	var t := get_node_or_null(terrain)
	var nxt := _fpos + _vel * delta
	var ahead := nxt + _vel.normalized() * 1.6
	var ok := free_bounds.size == Vector2.ZERO or free_bounds.has_point(nxt)
	if ok and t and t.has_method("height_at"):
		ok = float(t.call("height_at", ahead.x, ahead.y)) < wy - 0.4
	if not ok:
		_vel = -_vel * 0.25
		return
	_fpos = nxt
	_vel = _vel.move_toward(Vector2.ZERO, 2.2 * delta)
	_probe_floor()
	for a in get_tree().get_nodes_in_group("lily_anchor"):
		var an := a as Node3D
		if an.get("occupant") != null:
			continue
		var d := Vector2(an.global_position.x, an.global_position.z) - _fpos
		if d.length() < float(an.get("radius")):
			anchored = true
			_vel = Vector2.ZERO
			an.set("occupant", self)
			var tw := create_tween()
			tw.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			tw.tween_property(self, "_fpos", Vector2(an.global_position.x, an.global_position.z), 0.4)
			if an.has_method("on_anchor"):
				an.call("on_anchor", self)
			break


func is_floating() -> bool:
	var c := _ctrl()
	if c == null:
		return false
	var wy := float(c.call("water_y"))
	return wy >= min_float_y and wy > floor_y + deck + 0.05


func _init_route() -> void:
	_cum = PackedFloat32Array()
	_rlen = 0.0
	if route.size() < 2 or route_mode == "none":
		return
	_cum.append(0.0)
	for i in range(1, route.size()):
		_rlen += route[i - 1].distance_to(route[i])
		_cum.append(_rlen)
	_dist = clampf(route_offset, 0.0, _rlen) if route_mode == "loop" else 0.0
	if route_mode == "pingpong":
		_dist = pingpong_dist(0.0)
	var p := route_point(_dist)
	position.x = p.x
	position.z = p.y
	if route_mode == "loop" and align_to_route:
		rotation.y = _route_yaw(_dist)


## Lá sen qua lại: quãng đã đi trên tuyến ở thời điểm `t` (s kể từ khi thả) – đứng ở đầu, trôi (êm dần hai đầu), đứng ở
## cuối, trôi về
func pingpong_dist(t: float) -> float:
	var move := _rlen / maxf(route_speed, 0.01)
	var cyc := 2.0 * (move + pingpong_pause)
	var u := fposmod(t + route_offset, cyc)
	var s := 0.0
	if u < pingpong_pause:
		s = 0.0
	elif u < pingpong_pause + move:
		s = smoothstep(0.0, 1.0, (u - pingpong_pause) / move)
	elif u < 2.0 * pingpong_pause + move:
		s = 1.0
	else:
		s = 1.0 - smoothstep(0.0, 1.0, (u - 2.0 * pingpong_pause - move) / move)
	return s * _rlen


## Điểm trên tuyến cách đầu tuyến `d` m
func route_point(d: float) -> Vector2:
	if _cum.size() < 2:
		return Vector2(position.x, position.z)
	d = clampf(d, 0.0, _rlen)
	for i in range(1, _cum.size()):
		if d <= _cum[i] or i == _cum.size() - 1:
			var seg := maxf(_cum[i] - _cum[i - 1], 0.001)
			return route[i - 1].lerp(route[i], clampf((d - _cum[i - 1]) / seg, 0.0, 1.0))
	return route[route.size() - 1]


func _route_yaw(d: float) -> float:
	var a := route_point(maxf(d - 0.5, 0.0))
	var b := route_point(minf(d + 0.5, _rlen))
	var v := b - a
	if v.length() < 0.001:
		return rotation.y
	return atan2(-v.y, v.x)   # trục x cục bộ (chiều dài khúc gỗ) theo hướng trôi


## Foxy đang đứng trên vật này
func has_rider() -> bool:
	var p := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if p == null or not p.visible or not p.is_on_floor():
		return false
	for i in p.get_slide_collision_count():
		if p.get_slide_collision(i).get_collider() == self:
			return true
	return false


## Phà đang đậu ở đầu cuối tuyến
func at_route_end() -> bool:
	return _dist >= _rlen - 0.01


func _source_on() -> bool:
	for s in route_sources:
		var m := get_node_or_null(s)
		if m != null and not bool(m.get("is_on")):
			return false
	if route_source.is_empty():
		return true
	var n := get_node_or_null(route_source)
	return n == null or bool(n.get("is_on"))


## Bộ điều khiển mực nước: `ctrl` gán sẵn, không thì hồ chứa vật (bản đồ hồ)
func _ctrl() -> Node:
	if not ctrl.is_empty():
		return get_node_or_null(ctrl)
	var lm := SwampLakeMap.find(get_tree())
	return lm.ctrl_at(global_position) if lm else null


func _set_shown(on: bool) -> void:
	visible = on
	for ch in get_children():
		if ch is CollisionShape3D:
			(ch as CollisionShape3D).disabled = not on


## Phà: chạy về đầu cuối (`at_end` = true) / đầu tuyến. Trả về true nếu bắt đầu chạy.
func call_to(at_end: bool) -> bool:
	if route_mode != "ferry" or _ferry_moving or not _source_on() or not is_floating():
		return false
	if at_end == at_route_end() or (not at_end and _dist <= 0.01):
		return false
	_ferry_dir = 1.0 if at_end else -1.0
	_ferry_moving = true
	_ride_t = 0.0
	return true


## Level: Foxy vừa hồi sinh → phà không có người về bến gần điểm hồi sinh (đang chạy giữa tuyến – Foxy rơi xuống
## nước – thì quay đầu ngay về bến đó)
func on_player_respawned() -> void:
	if route_mode != "ferry" or _rlen <= 0.0:
		return
	var lv := _level()
	if lv == null:
		return
	var rp: Vector3 = lv.get("respawn_position")
	var a := route_point(0.0)
	var b := route_point(_rlen)
	var want_end := Vector2(rp.x, rp.z).distance_to(b) < Vector2(rp.x, rp.z).distance_to(a)
	if _ferry_moving:
		_ferry_dir = 1.0 if want_end else -1.0
		_ride_t = 0.0
		return
	call_to(want_end)


func _level() -> Node:
	var n: Node = self
	while n:
		if "respawn_position" in n:
			return n
		n = n.get_parent()
	return null


## Gió Quạt: khúc gỗ trôi dọc ray theo hướng gió
func apply_wind_impulse(vel: Vector3) -> void:
	if rail_end == Vector3.ZERO or _drifting or not is_floating():
		return
	var dir := Vector3(rail_end.x - _rail_start.x, 0, rail_end.z - _rail_start.z).normalized()
	var w := Vector3(vel.x, 0, vel.z)
	if w.length() < 0.01:
		return
	var toward := 1.0 if w.normalized().dot(dir) >= 0.0 else 0.0
	if is_equal_approx(toward, _rail_t):
		return
	_drifting = true
	var tw := create_tween()
	tw.tween_property(self, "_rail_t", toward, drift_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_drifting = false
		_probe_floor())


const FarCheck := preload("res://components/perf/far_check.gd")
## Xa Foxy và chỗ camera nhìn hơn `FAR_RADIUS` m → cập nhật mỗi `FAR_STEP` bước vật lý (cộng dồn thời gian, nhịp
## trôi / nhấp nhô vẫn đúng). Mỗi lần dời là một lần Jolt cập nhật thân di động + đổi vị trí các mesh con – 19 vật
## nổi của Đầm lầy nhấp nhô mỗi bước là phần lớn bước vật lý trên điện thoại.
const FAR_RADIUS := 45.0
const FAR_STEP := 6
var _far_acc := 0.0
var _far_n := 0


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _vel.length_squared() < 0.0001 and FarCheck.is_far(self, global_position, FAR_RADIUS):
		_far_acc += delta
		_far_n += 1
		if _far_n < FAR_STEP:
			return
		delta = _far_acc
	_far_acc = 0.0
	_far_n = 0
	_step(delta)


func _step(delta: float) -> void:
	_t += delta
	var c := _ctrl()
	var wy: float = c.call("water_y") if c else 0.0
	if pushable:
		_step_free(delta, wy)
	var can_float := wy >= min_float_y
	var ew := minf(wy, max_float_y)
	var floating := can_float and ew > floor_y + deck * 0.5
	var y := (maxf(ew, floor_y) if can_float else floor_y) + deck
	if not floating:
		y -= wreck_sink
	if floating:
		y += sin(_t * 1.4 + position.x) * 0.03
	if route_mode != "none" and _rlen > 0.0:
		_step_route(delta, floating)
		y += _sink_offset()
	if rot_time > 0.0:
		_step_rot(delta, floating)
		y -= _rot_sink
	# vật đứng yên (phao) có `route_source`: ẩn tới khi nguồn bật rồi trồi lên từ dưới nước
	if not _released and route_mode == "none":
		if _source_on():
			_released = true
			_yc = y - 1.2
			_set_shown(true)
	var p := position
	if rail_end != Vector3.ZERO:
		p.x = lerpf(_rail_start.x, rail_end.x, _rail_t)
		p.z = lerpf(_rail_start.z, rail_end.z, _rail_t)
		if _drifting:
			_probe_floor()
	elif route_mode != "none" and _rlen > 0.0:
		var rp := route_point(_dist)
		p.x = rp.x
		p.z = rp.y
	elif pushable:
		p.x = _fpos.x
		p.z = _fpos.y
	# sang hồ khác mực nước (qua cửa đập) → lên / xuống từ từ như âu thuyền
	if absf(y - _yc) > 0.3 and absf(y - _yc) < 6.0:
		_yc = move_toward(_yc, y, 2.5 * delta)
	else:
		_yc = y
	p.y = _yc
	position = p
	if kind == "pontoon" and _vis:
		var ch := _vis.get_node_or_null("Chain") as Node3D
		if ch:
			var len := maxf(y - 0.5 - floor_y, 0.1)
			ch.scale = Vector3(1, len, 1)
			ch.position = Vector3(1.5, -0.5 - len * 0.5, 0)
	if _vis:
		if floating:
			_vis.rotation.z = sin(_t * 0.9 + position.z) * 0.02 + sin(_t * 18.0) * 0.14 * _jolt
			_vis.rotation.x = sin(_t * 15.0) * 0.08 * _jolt
			_jolt = maxf(_jolt - delta * 1.4, 0.0)
		else:
			var under := wy > floor_y + deck * 0.5
			_vis.rotation.z = wreck_tilt if under or not can_float else 0.0
			_vis.rotation.x = wreck_tilt * 0.4 if under or not can_float else 0.0


func _step_route(delta: float, floating: bool) -> void:
	if not _released:
		if not _source_on():
			return
		_released = true
		if route_mode == "pingpong":
			_yc -= 1.2   # lá sen trồi lên từ dưới nước
		if route_mode == "loop":
			# bè gỗ ùn vỡ: khúc gỗ trồi lên ở đầu tuyến lần lượt theo khoảng cách ban đầu
			_appear_delay = _dist / maxf(route_speed, 0.01)
			_dist = 0.0
	if _appear_delay > 0.0:
		_appear_delay -= delta
		if _appear_delay <= 0.0:
			_set_shown(true)
		return
	if (route_mode == "loop" or route_mode == "pingpong") and not visible and _released:
		_set_shown(true)
	if route_mode == "pingpong":
		_pp_t += delta
		_dist = pingpong_dist(_pp_t)
		_probe_floor()
		return
	if route_mode == "loop":
		if not floating:
			return
		_dist += route_speed * delta
		if _dist >= _rlen:
			_dist -= _rlen
		if align_to_route:
			rotation.y = lerp_angle(rotation.y, _route_yaw(_dist), minf(1.0, delta * 3.0))
		_probe_floor()
		if _cs:
			_cs.disabled = _sink_offset() < -0.9
	elif route_mode == "ferry":
		if _ferry_moving:
			_dist += _ferry_dir * route_speed * delta
			if _dist >= _rlen or _dist <= 0.0:
				_dist = clampf(_dist, 0.0, _rlen)
				_ferry_moving = false
				_ferry_dir = -_ferry_dir
				ferry_arrived.emit(_dist >= _rlen - 0.01)
			_probe_floor()
			return
		if floating and has_rider():
			if not _source_on():
				return
			_ride_t += delta
			if _ride_t >= ferry_wait:
				_ride_t = 0.0
				_ferry_moving = true
		else:
			_ride_t = 0.0


## Ván mục: đứng lâu → rung → sụp chìm, hết va chạm; sau `rot_down` s nổi lại
func _step_rot(delta: float, floating: bool) -> void:
	if _rot_wait > 0.0:
		_rot_wait -= delta
		if _rot_wait <= 0.0:
			_rot_t = 0.0
			if _cs:
				_cs.set_deferred("disabled", false)
		_rot_sink = move_toward(_rot_sink, 0.0 if _rot_wait <= 0.0 else 1.6, delta * (1.0 if _rot_wait <= 0.0 else 4.0))
		return
	_rot_sink = move_toward(_rot_sink, 0.0, delta)
	if floating and has_rider():
		_rot_t += delta
		if _vis:
			_vis.position.x = sin(_t * 40.0) * 0.04 * clampf(_rot_t / rot_time, 0.0, 1.0)
		if _rot_t >= rot_time:
			_rot_wait = rot_down
			if _cs:
				_cs.set_deferred("disabled", true)
	else:
		_rot_t = maxf(_rot_t - delta * 0.5, 0.0)
		if _vis:
			_vis.position.x = 0.0


## Cá sấu húc vào ván: ván chao mạnh
func jolt(amount := 1.0) -> void:
	_jolt = maxf(_jolt, amount)


## Gỗ trôi: 3 m cuối tuyến chìm dần, 3 m đầu tuyến trồi lên
func _sink_offset() -> float:
	if route_mode != "loop":
		return 0.0
	var e := minf(_dist, _rlen - _dist)
	if e >= 3.0:
		return 0.0
	return -(1.0 - e / 3.0) * 1.8


## Dò mặt đất (địa hình `terrain`) ngay dưới vật – đáy mà vật nằm lên khi nước rút
func _probe_floor() -> void:
	var t := get_node_or_null(terrain)
	if t and t.has_method("height_at"):
		var g := global_position
		floor_y = float(t.call("height_at", g.x, g.z))


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for ch in get_children():
		if ch.has_meta("gen"):
			remove_child(ch)
			ch.free()
	_vis = Node3D.new()
	_vis.set_meta("gen", true)
	add_child(_vis)
	var cs := CollisionShape3D.new()
	cs.set_meta("gen", true)
	_cs = cs
	match kind:
		"boat":
			_build_boat(cs)
		"pontoon":
			var bs := BoxShape3D.new()
			bs.size = Vector3(3.4, 0.5, 4.6)
			cs.shape = bs
			cs.position.y = -0.25
			var wood := _bark(Color(0.6, 0.46, 0.3))
			var dark := _bark(Color(0.38, 0.29, 0.2))
			var prng := RandomNumberGenerator.new()
			prng.seed = hash(name)
			if not SwampPlankKit.deck(_vis, Vector3(3.4, 0.14, 4.6), true, prng, true):
				for i in 6:
					var pl := MeshInstance3D.new()
					var pm := BoxMesh.new()
					pm.size = Vector3(3.4, 0.14, 0.72)
					pl.mesh = pm
					pl.material_override = wood
					pl.position = Vector3(0, -0.07, -1.9 + i * 0.76)
					_vis.add_child(pl)
			for sx in [-1.2, 1.2]:
				var barrel := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.42
				cm.bottom_radius = 0.42
				cm.height = 4.4
				barrel.mesh = cm
				barrel.material_override = dark
				barrel.rotation.x = PI * 0.5
				barrel.position = Vector3(sx, -0.5, 0)
				_vis.add_child(barrel)
			# xích xuống đáy (độ dài thể hiện mực nước tối đa phao nổi được)
			var chain := MeshInstance3D.new()
			chain.name = "Chain"
			var chm := StandardMaterial3D.new()
			chm.albedo_color = Color(0.25, 0.25, 0.28)
			chm.metallic = 0.7
			var cb := BoxMesh.new()
			cb.size = Vector3(0.12, 1.0, 0.12)
			chain.mesh = cb
			chain.material_override = chm
			_vis.add_child(chain)
		"lily":
			var cyl := CylinderShape3D.new()
			cyl.radius = 1.6
			cyl.height = 0.3
			cs.shape = cyl
			cs.position.y = -0.15
			var leaf := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 1.65
			cm.bottom_radius = 1.55
			cm.height = 0.12
			cm.radial_segments = 20
			leaf.mesh = cm
			var lm := StandardMaterial3D.new()
			lm.albedo_color = Color(0.36, 0.55, 0.28)
			lm.roughness = 0.8
			leaf.material_override = lm
			leaf.position.y = -0.06
			_vis.add_child(leaf)
			# gân lá + khía
			var vein := StandardMaterial3D.new()
			vein.albedo_color = Color(0.5, 0.68, 0.36)
			for k in 6:
				var v := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.06, 0.02, 1.3)
				v.mesh = bm
				v.material_override = vein
				v.rotation.y = k * PI / 3.0
				v.position = Vector3(sin(k * PI / 3.0), 0, cos(k * PI / 3.0)) * 0.65 + Vector3(0, 0.01, 0)
				_vis.add_child(v)
			var bud := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.22
			sm.height = 0.4
			bud.mesh = sm
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color(0.95, 0.7, 0.85)
			bmat.emission_enabled = true
			bmat.emission = Color(0.9, 0.55, 0.8)
			bmat.emission_energy_multiplier = 0.4
			bud.material_override = bmat
			bud.position = Vector3(0.75, 0.15, -0.4)
			_vis.add_child(bud)
		"crate":
			var bs := BoxShape3D.new()
			bs.size = Vector3(3.6, 0.9, 3.6)
			cs.shape = bs
			cs.position.y = -0.45
			var wood := _bark(Color(0.66, 0.5, 0.33))
			var dark := _bark(Color(0.42, 0.31, 0.2))
			var body := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(3.5, 1.5, 3.5)
			body.mesh = bm
			body.material_override = wood
			body.position.y = -0.75
			_vis.add_child(body)
			# nẹp viền + chéo trên mặt thùng
			for e in [Vector3(1.72, 0, 0), Vector3(-1.72, 0, 0), Vector3(0, 0, 1.72), Vector3(0, 0, -1.72)]:
				var rim := MeshInstance3D.new()
				var rm := BoxMesh.new()
				rm.size = Vector3(0.16 if e.x != 0.0 else 3.62, 0.12, 0.16 if e.z != 0.0 else 3.62)
				rim.mesh = rm
				rim.material_override = dark
				rim.position = e + Vector3(0, 0.02, 0)
				_vis.add_child(rim)
			for sgn in [-1.0, 1.0]:
				var x := MeshInstance3D.new()
				var xm := BoxMesh.new()
				xm.size = Vector3(0.16, 0.06, 4.7)
				x.mesh = xm
				x.material_override = dark
				x.rotation.y = sgn * PI * 0.25
				x.position.y = 0.01
				_vis.add_child(x)
			# dây quấn + phao cũ để nhận ra vật nổi
			var buoy := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.28
			sm.height = 0.56
			buoy.mesh = sm
			var bmat := StandardMaterial3D.new()
			bmat.albedo_color = Color(0.85, 0.42, 0.25)
			buoy.material_override = bmat
			buoy.position = Vector3(1.9, -0.35, 1.2)
			_vis.add_child(buoy)
		"log":
			var bs := BoxShape3D.new()
			bs.size = Vector3(6.0, 0.5, 1.7)
			cs.shape = bs
			cs.position.y = -0.25
			var lg := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.82
			cm.bottom_radius = 0.9
			cm.height = 6.2
			cm.radial_segments = 12
			lg.mesh = cm
			lg.material_override = _bark(Color(0.5, 0.38, 0.27))
			lg.rotation.z = PI * 0.5
			lg.position.y = -0.62
			_vis.add_child(lg)
			for s in [-1, 1]:
				var end := MeshInstance3D.new()
				var em := CylinderMesh.new()
				em.top_radius = 0.78
				em.bottom_radius = 0.78
				em.height = 0.04
				end.mesh = em
				var emat := StandardMaterial3D.new()
				emat.albedo_color = Color(0.78, 0.63, 0.42)
				end.material_override = emat
				end.rotation.z = PI * 0.5
				end.position = Vector3(s * 3.11, -0.62, 0)
				_vis.add_child(end)
			# cành gãy làm điểm nhận biết
			var br := MeshInstance3D.new()
			var bm2 := CylinderMesh.new()
			bm2.top_radius = 0.08
			bm2.bottom_radius = 0.16
			bm2.height = 1.4
			br.mesh = bm2
			br.material_override = _bark(Color(0.42, 0.32, 0.22))
			br.position = Vector3(1.6, 0.35, 0.3)
			br.rotation = Vector3(0.5, 0, -0.4)
			_vis.add_child(br)
		_:
			var bs := BoxShape3D.new()
			bs.size = Vector3(4.0, 0.4, 4.0)
			cs.shape = bs
			cs.position.y = -0.2
			var wood := _bark(Color(0.6, 0.45, 0.3))
			for i in 7:
				var lg := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.28
				cm.bottom_radius = 0.29
				cm.height = 4.1
				cm.radial_segments = 8
				lg.mesh = cm
				lg.material_override = wood
				lg.rotation.x = PI * 0.5
				lg.position = Vector3(-1.71 + i * 0.57, -0.26, 0)
				_vis.add_child(lg)
			var rope := StandardMaterial3D.new()
			rope.albedo_color = Color(0.68, 0.58, 0.4)
			for z in [-1.4, 1.4]:
				var band := MeshInstance3D.new()
				var rc := CylinderMesh.new()
				rc.top_radius = 0.04
				rc.bottom_radius = 0.04
				rc.height = 4.1
				band.mesh = rc
				band.material_override = rope
				band.rotation.z = PI * 0.5
				band.position = Vector3(0, 0.03, z)
				_vis.add_child(band)
			# cọc buộc + đèn nhỏ để nhận ra bè
			var post := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.08
			pm.bottom_radius = 0.1
			pm.height = 1.2
			post.mesh = pm
			post.material_override = wood
			post.position = Vector3(1.7, 0.6, 1.7)
			_vis.add_child(post)
			var lamp := MeshInstance3D.new()
			var lbm := BoxMesh.new()
			lbm.size = Vector3(0.24, 0.3, 0.24)
			lamp.mesh = lbm
			var lmat := StandardMaterial3D.new()
			lmat.albedo_color = Color(1.0, 0.8, 0.45)
			lmat.emission_enabled = true
			lmat.emission = Color(1.0, 0.65, 0.3)
			lmat.emission_energy_multiplier = 1.6
			lamp.material_override = lmat
			lamp.position = Vector3(1.7, 1.3, 1.7)
			_vis.add_child(lamp)
	add_child(cs)


## Thuyền gỗ: sàn 9 × 3,2 m (mặt sàn = gốc node), mạn cao 0,7 m hai bên + mũi; đuôi (phía +z) để trống – lối trèo vào
func _build_boat(cs: CollisionShape3D) -> void:
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.2, 0.5, 9.0)
	cs.shape = bs
	cs.position.y = -0.25
	var wood := _bark(Color(0.52, 0.4, 0.28))
	var dark := _bark(Color(0.36, 0.27, 0.18))
	# mạn 2 bên, chừa lối lên ở giữa thân (2,4 m) – cập cầu tàu / bờ bên nào cũng bước lên được
	for sx in [-1.0, 1.0]:
		for seg in [Vector2(-4.4, -1.2), Vector2(1.2, 3.8)]:
			var ln: float = seg.y - seg.x
			var cz: float = (seg.x + seg.y) * 0.5
			var side := CollisionShape3D.new()
			side.set_meta("gen", true)
			var sb := BoxShape3D.new()
			sb.size = Vector3(0.3, 0.7, ln)
			side.shape = sb
			side.position = Vector3(sx * 1.75, 0.35, cz)
			add_child(side)
			var sm := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.3, 1.9, ln)
			sm.mesh = bm
			sm.material_override = dark
			sm.position = Vector3(sx * 1.75, -0.25, cz)
			sm.rotation.z = sx * 0.12
			_vis.add_child(sm)
		# mạn dưới chỗ lối lên (thấp, ngang sàn) để thân thuyền vẫn liền
		var low := MeshInstance3D.new()
		var lm2 := BoxMesh.new()
		lm2.size = Vector3(0.3, 1.2, 2.4)
		low.mesh = lm2
		low.material_override = dark
		low.position = Vector3(sx * 1.75, -0.6, 0)
		low.rotation.z = sx * 0.12
		_vis.add_child(low)
	# thân thuyền (dưới sàn) – thu hẹp về mũi
	var hull := MeshInstance3D.new()
	var hm := PrismMesh.new()
	hm.size = Vector3(3.6, 1.3, 9.2)
	hull.mesh = hm
	hull.material_override = dark
	hull.rotation.z = PI
	hull.position.y = -0.9
	_vis.add_child(hull)
	var deckm := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(3.3, 0.2, 9.0)
	deckm.mesh = dm
	deckm.material_override = wood
	deckm.position.y = -0.1
	_vis.add_child(deckm)
	for k in 7:
		var plank := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(3.3, 0.04, 0.08)
		plank.mesh = pm
		plank.material_override = dark
		plank.position = Vector3(0, 0.01, -3.6 + k * 1.2)
		_vis.add_child(plank)
	var prow := MeshInstance3D.new()
	var prm := BoxMesh.new()
	prm.size = Vector3(3.5, 0.5, 0.4)
	prow.mesh = prm
	prow.material_override = dark
	prow.position = Vector3(0, -0.1, -4.6)   # mũi thấp ngang sàn – bước ra mũi lên bờ được
	_vis.add_child(prow)
	# cột buồm gãy + đèn mũi
	var mast := MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.top_radius = 0.09
	mm.bottom_radius = 0.14
	mm.height = 2.6
	mast.mesh = mm
	mast.material_override = dark
	mast.position = Vector3(0.6, 1.2, -1.8)
	mast.rotation.z = -0.35
	_vis.add_child(mast)
	var lamp := MeshInstance3D.new()
	var lbm := BoxMesh.new()
	lbm.size = Vector3(0.26, 0.32, 0.26)
	lamp.mesh = lbm
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(1.0, 0.8, 0.45)
	lmat.emission_enabled = true
	lmat.emission = Color(1.0, 0.65, 0.3)
	lmat.emission_energy_multiplier = 1.6
	lamp.material_override = lmat
	lamp.position = Vector3(-1.4, 1.0, -4.5)
	_vis.add_child(lamp)


## Gỗ mục (texture ván – components/swamp/swamp_plank_kit.gd); chưa bake thì vỏ cây sơn tay như cũ
func _bark(tint: Color) -> StandardMaterial3D:
	if ResourceLoader.exists(SwampPlankKit.DIR + "planks_wood_tile.png"):
		return SwampPlankKit.wood_material(tint, false).duplicate() as StandardMaterial3D
	var m := StandardMaterial3D.new()
	var tex := load("res://assets/textures/tree_bark_painted.png") as Texture2D
	if tex:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.5
	m.albedo_color = tint
	m.roughness = 0.95
	return m
