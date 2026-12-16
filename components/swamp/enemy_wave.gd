class_name EnemyWave
extends Node3D

## Một đợt quái của đảo: quái con (ForestEnemy, `start_active` = false) hiện ra khi điều kiện `trigger` đúng:
## - "near": Foxy vào trong `radius` m quanh node · "level": hồ `ctrl` đang ở mực `level` (đã đổi xong)
## - "source": node `source` bật (`is_on`) · "hp_below": máu node `source` (quái) ≤ `ratio` × máu tối đa
## Quái có meta `emerge_from` (Vector3) và hàm `emerge` (Đỉa) thì trồi từ nước lên. `is_on` = đã ra và bị hạ hết
## Quái ra LẦN LƯỢT (theo thứ tự node con): `first_batch` con ngay, sau đó cứ `spawn_gap` s thêm 1 con, tối đa
## `max_alive` con đang đánh cùng lúc – hạ bớt mới ra tiếp (nhịp đánh cảm nhận được, không ùa ra một lần).
## (nguồn cho cửa ra / phà). Foxy hồi sinh (group `arena`) giữa đợt → quái còn sống ẩn về chỗ cũ, hồi máu; điều kiện
## đúng lại thì ra lại. "level" + `level_or_below`: hồ ở mực `level` HOẶC THẤP HƠN (đợt ra lúc hạ nước – Foxy chết sau khi
## đã hạ tiếp thì đợt vẫn ra lại được, không kẹt cửa).
## Quái kẹt: quái đã ra mà chìm dưới mặt nước quá `STUCK_DEPTH` m (rơi xuống hố / lạch nước, không tự lên được) hoặc
## rơi thấp hơn chỗ cũ quá `STUCK_FALL` m liên tục `STUCK_TIME` s → đưa về chỗ cũ (khói bụi), đánh tiếp.

signal started
signal cleared

@export_enum("near", "level", "source", "hp_below") var trigger := "near"
@export var radius := 14.0
@export var ctrl: NodePath
@export var level := 0
@export var source: NodePath
@export var ratio := 0.5
## Tên hiện trên HUD lúc đợt đang đánh ("<title> – còn N quái")
@export var title := "Quái kéo tới"
@export var first_batch := 2
@export var max_alive := 3
@export var spawn_gap := 1.8
@export var level_or_below := false
## "source": tên thuộc tính bool của nút nguồn (mặc định `is_on`; ví dụ `chasing` của FloodRun – quái bay chỉ quấy khi
## đang chạy lũ)
@export var source_prop := "is_on"

const STUCK_DEPTH := 0.8
const STUCK_FALL := 6.0
const STUCK_TIME := 2.0

var running := false
var done := false
var is_on: bool:
	get:
		return done
var _homes := {}
var _queue: Array = []
var _released: Array = []
var _gap_t := 0.0
var _stuck := {}


func _ready() -> void:
	add_to_group("arena")
	for e in _enemies():
		_homes[e] = e.global_position
		if e.has_signal("died"):
			e.connect("died", func(_x: Node) -> void: _check_done.call_deferred())
	if _enemies().is_empty():
		done = true
	elif _was_cleared(self):
		# đã hạ hết ở lượt chơi trước của map này (chơi tiếp từ checkpoint) – quái không ra lại
		done = true
		for e in _enemies():
			e.queue_free()
	child_entered_tree.connect(_on_child_added)


## Quái sinh ra GIỮA trận làm con của đợt (Bọc Bùn tách đôi…) được nhận vào đợt: tính vào "còn N quái", chết thì
## kiểm tra xong đợt, kẹt dưới nước thì được đưa về, Foxy hồi sinh thì về chỗ cũ như quái khác.
func _on_child_added(c: Node) -> void:
	if c.has_method("set_active") and not _homes.has(c):
		_adopt.call_deferred(c)


func _adopt(c: Node) -> void:
	if not is_instance_valid(c) or _homes.has(c) or c.get_parent() != self:
		return
	var h: Variant = c.get("home")
	_homes[c] = h if (h is Vector3 and (h as Vector3) != Vector3.ZERO) else (c as Node3D).global_position
	if c.has_signal("died"):
		c.connect("died", func(_x: Node) -> void: _check_done.call_deferred())
	if running:
		_released.append(c)


func remaining() -> int:
	var n := 0
	for e in _enemies():
		if not e.call("is_dead"):
			n += 1
	return n


func _enemies() -> Array:
	return get_children().filter(func(c: Node) -> bool: return c.has_method("set_active"))


func _physics_process(delta: float) -> void:
	if done:
		return
	if running:
		_tick_release(delta)
		return
	if _ready_to_start():
		start()


## Số quái đã ra mà chưa bị hạ
func alive_released() -> int:
	return _released.filter(func(e) -> bool: return is_instance_valid(e) and not e.call("is_dead")).size()


func _tick_release(delta: float) -> void:
	_watch_stuck(delta)
	if _queue.is_empty():
		return
	_gap_t -= delta
	if _gap_t <= 0.0 and alive_released() < max_alive:
		_release(_queue.pop_front())
		_gap_t = spawn_gap


## Đưa quái kẹt dưới nước / rơi khỏi bãi về chỗ cũ
func _watch_stuck(delta: float) -> void:
	var lm := SwampLakeMap.find(get_tree())
	for e in _released:
		if not is_instance_valid(e) or e.call("is_dead") or not bool(e.get("active")):
			continue
		var n := e as Node3D
		var home: Vector3 = _homes[e]
		var bad := n.global_position.y < home.y - STUCK_FALL
		if not bad and lm:
			var c := lm.ctrl_at(n.global_position)
			if c and n.global_position.y < float(c.call("water_y")) - STUCK_DEPTH and home.y > float(c.call("water_y")) - STUCK_DEPTH:
				bad = true
		if not bad:
			_stuck.erase(e)
			continue
		_stuck[e] = float(_stuck.get(e, 0.0)) + delta
		if float(_stuck[e]) >= STUCK_TIME:
			_stuck.erase(e)
			rescue(e)


func rescue(e: Node) -> void:
	var n := e as Node3D
	n.global_position = _homes[e]
	if n is CharacterBody3D:
		(n as CharacterBody3D).velocity = Vector3.ZERO
	if e.has_method("_burst"):
		e.call("_burst", Color(0.55, 0.5, 0.4), 10)


func _release(e: Node) -> void:
	_released.append(e)
	if e.has_meta("emerge_from") and e.has_method("emerge"):
		e.call("emerge", e.get_meta("emerge_from"), _homes[e])
	else:
		e.call("set_active", true)


func _ready_to_start() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or not p.visible:
		return false
	match trigger:
		"near":
			return p.global_position.distance_to(global_position) < radius
		"level":
			var c := get_node_or_null(ctrl)
			if c == null or bool(c.get("moving")):
				return false
			return int(c.get("index")) <= level if level_or_below else int(c.get("index")) == level
		"source":
			var s := get_node_or_null(source)
			return s == null or bool(s.get(source_prop))
		"hp_below":
			var s := get_node_or_null(source)
			if s == null:
				return false
			return float(s.get("hp")) <= float(s.get("max_hp")) * ratio and float(s.get("hp")) > 0.0
	return false


func start() -> void:
	running = true
	started.emit()
	_queue = _enemies().filter(func(e: Node) -> bool: return not e.call("is_dead"))
	_released.clear()
	for i in mini(first_batch, _queue.size()):
		_release(_queue.pop_front())
	_gap_t = spawn_gap
	_check_done.call_deferred()


func _check_done() -> void:
	if done or not running:
		return
	for e in _enemies():
		if not e.call("is_dead"):
			return
	done = true
	running = false
	_remember_cleared()
	cleared.emit()


func on_player_respawned() -> void:
	if not running or done:
		return
	running = false
	_queue.clear()
	_released.clear()
	for e in _enemies():
		if e.call("is_dead"):
			continue
		e.call("set_active", false)
		(e as Node3D).global_position = _homes[e]
		e.set("hp", float(e.get("max_hp")))


## SaveManager lúc chạy (không gọi thẳng tên autoload: test `--script` biên dịch trước khi autoload đăng ký)
func _was_cleared(n: Node) -> bool:
	var sm := get_node_or_null("/root/SaveManager")
	return sm != null and bool(sm.call("is_cleared", n))


func _remember_cleared() -> void:
	var sm := get_node_or_null("/root/SaveManager")
	if sm != null:
		sm.call("mark_cleared", self)
