class_name ArenaEncounter
extends Area3D

## Trận đánh đấu trường (GDD 6.5 – Đoạn 5 Cao trào): Foxy bước vào vùng (CollisionShape3D con – đặt ở LÕI bãi,
## cách cổng vào vài mét, để không kích hoạt khi mới đứng ở rìa) thì sau `close_delay` giây (Foxy vẫn trong vùng)
## các cổng `lock_gates` đóng lại và quái xuất hiện theo từng đợt. Mỗi đợt là một node con tên "Wave…"
## chứa các ForestEnemy (`start_active = false`). Hạ hết đợt này → `wave_delay` giây sau đợt kế tiếp ra.
## Hết các đợt: mở lại `lock_gates`, mở thêm `reward_gates` (đường tắt, cổng boss), phát `cleared`.
## Foxy chết / rơi vực lúc đang đánh (Level gọi `on_player_respawned` qua group "arena"): trận TẠM DỪNG – mở
## `lock_gates`, quái còn sống của đợt hiện tại ẩn đi, về chỗ cũ, hồi đầy máu; Foxy bước vào lõi bãi lần nữa thì
## đóng cổng và đánh tiếp đúng đợt đó (quái đã hạ không sống lại).
## Đợt chỉ còn quái đang ẨN NẤP (Rắn cát ngụy trang, Bọ cạp vùi cát, Dơi treo trần – không thấy / không đánh trúng):
## sau `WAKE_HIDDEN_AFTER` s chúng tự chui ra đánh (`ForestEnemy.wake_ambush`) – không thì người chơi tưởng đã hạ hết mà
## cổng / rương vẫn khóa.

signal started
signal wave_started(index: int)
signal cleared

@export var lock_gates: Array[NodePath] = []
@export var reward_gates: Array[NodePath] = []
@export var wave_delay := 1.2
@export var title := "Đấu trường"
## Dòng HUD lúc thắng
@export var clear_text := "%s đã được thanh tẩy! Đường tắt và cổng mới đã mở."
## Trễ trước khi khóa cổng + thả quái; hết trễ mà Foxy đã ra khỏi vùng thì hủy (chờ lần bước vào sau)
@export var close_delay := 0.7
## Bãi MỞ (không có `lock_gates`): Foxy cách tâm bãi quá số mét này (mặt phẳng XZ) là đã bỏ dở trận – xem `player_engaged()`
@export var engage_range := 28.0

## Đợt đã có quái bị hạ mà chỉ còn quái ẩn → chờ chừng này giây rồi gọi chúng ra
const WAKE_HIDDEN_AFTER := 1.5
## Đợt toàn quái phục kích chưa con nào bị hạ: cho người chơi thời gian tự sập bẫy
const WAKE_HIDDEN_FRESH := 8.0

## Cách quái xuất hiện: hàm nhận (ForestEnemy) thay cho `spawn_in` – vd trồi từ dưới cát (`SandStormAmbush.rise`). Trống = như thường
var spawner := Callable()
var running := false
var done := false
## Nguồn cho rương khóa / cổng (đã thắng)
var is_on: bool:
	get:
		return done
var wave := -1
var suspended := false
var _waves: Array[Node] = []
var _hidden_t := 0.0
var _kill_wave := -1


func _ready() -> void:
	add_to_group("arena")
	collision_layer = 0
	collision_mask = 1 | 2
	monitorable = false
	for c in get_children():
		if c.name.begins_with("Wave"):
			var has_enemy := false
			for e in c.get_children():
				if e is ForestEnemy:
					has_enemy = true
					_apply_arena_radii(e as ForestEnemy)
			if has_enemy:
				_waves.append(c)
				c.child_entered_tree.connect(_on_wave_child_entered.bind(c))
	body_entered.connect(_on_enter)
	if SaveManager.is_cleared(self):
		done = true
		_restore_cleared.call_deferred()


func _restore_cleared() -> void:
	for p in lock_gates:
		var g := get_node_or_null(p)
		if g and g.has_method("open"):
			g.call("open", false)
	for p in reward_gates:
		var g := get_node_or_null(p)
		if g:
			if g.has_method("unlock"):
				g.call("unlock")
			elif g.has_method("open"):
				g.call("open", false)
	cleared.emit()


func _on_enter(b: Node3D) -> void:
	if done or not b.is_in_group("player"):
		return
	if suspended:
		_resume()
	elif not running:
		start()


func start() -> void:
	running = true
	if close_delay > 0.0:
		await get_tree().create_timer(close_delay).timeout
		if not _player_inside():
			running = false
			return
	for p in lock_gates:
		var g := get_node_or_null(p)
		if g and g.has_method("close"):
			g.close()
	if not lock_gates.is_empty():
		Sfx.play(&"wave_horn", -2.0, 0.02)
	get_tree().call_group("hud", "flash_message", "%s – hạ hết quái để mở đường!" % title, 2.2)
	started.emit()
	_next_wave()


func _next_wave() -> void:
	if suspended:
		return
	while true:
		wave += 1
		if wave >= _waves.size():
			_finish()
			return
		var to_spawn: Array[ForestEnemy] = []
		for e in _waves[wave].get_children():
			if e is ForestEnemy and not (e as ForestEnemy).is_dead():
				to_spawn.append(e as ForestEnemy)
		if to_spawn.is_empty():
			continue
		wave_started.emit(wave)
		if _waves.size() > 1:
			get_tree().call_group("hud", "flash_message", "Đợt %d / %d" % [wave + 1, _waves.size()], 1.4)
		for fe in to_spawn:
			_ensure_enemy_died_connected(fe)
			# meta "spawn_delay" (giây): ra muộn hơn các con khác trong đợt
			var late: float = fe.get_meta("spawn_delay", 0.0)
			if late > 0.0:
				_spawn_late(fe, wave, late)
			else:
				_spawn(fe)
		return


func _spawn(fe: ForestEnemy) -> void:
	if spawner.is_valid():
		spawner.call(fe)
	else:
		fe.spawn_in()


func _spawn_late(fe: ForestEnemy, w: int, sec: float) -> void:
	await get_tree().create_timer(sec, false).timeout
	if is_instance_valid(fe) and running and wave == w and not fe.active and not fe.is_dead():
		fe.spawn_in()


func _physics_process(delta: float) -> void:
	if not running or wave < 0 or wave >= _waves.size():
		_hidden_t = 0.0
		return
	var hidden: Array[ForestEnemy] = []
	for e in _waves[wave].get_children():
		var fe := e as ForestEnemy
		if fe == null or fe.is_dead() or fe.is_queued_for_deletion():
			continue
		if not fe.is_ambush_hidden():
			_hidden_t = 0.0
			return
		hidden.append(fe)
	if hidden.is_empty() or player_distance() > engage_range:
		_hidden_t = 0.0
		return
	_hidden_t += delta
	if _hidden_t >= (WAKE_HIDDEN_AFTER if _kill_wave == wave else WAKE_HIDDEN_FRESH):
		_hidden_t = 0.0
		for fe in hidden:
			fe.wake_ambush()


func _note_kill(_e: ForestEnemy) -> void:
	_kill_wave = wave


func _on_enemy_died(_e: ForestEnemy) -> void:
	if remaining() == 0:
		var w := wave
		await get_tree().create_timer(wave_delay).timeout
		if remaining() == 0 and w == wave:
			_next_wave()


## Foxy vừa hồi sinh (chết / rơi vực) – đang đánh thì tạm dừng trận, mở cổng để quay lại được
func on_player_respawned() -> void:
	if not running or suspended:
		return
	suspended = true
	running = false     # HUD thôi đếm quái trong lúc tạm dừng
	for p in lock_gates:
		var g := get_node_or_null(p)
		if g and g.has_method("open"):
			g.call("open", false)
	if wave >= 0 and wave < _waves.size():
		for e in _waves[wave].get_children():
			if e is ForestEnemy and not (e as ForestEnemy).is_dead():
				var fe := e as ForestEnemy
				fe.set_active(false)
				fe.velocity = Vector3.ZERO
				fe.global_position = fe.home
				fe.hp = fe.max_hp


func _resume() -> void:
	suspended = false
	running = true
	if close_delay > 0.0:
		await get_tree().create_timer(close_delay).timeout
		if not _player_inside():
			suspended = true
			running = false
			return
	for p in lock_gates:
		var g := get_node_or_null(p)
		if g and g.has_method("close"):
			g.close()
	get_tree().call_group("hud", "flash_message", "%s – đánh tiếp!" % title, 1.8)
	if remaining() == 0:
		_next_wave()
		return
	for e in _waves[wave].get_children():
		if e is ForestEnemy and not (e as ForestEnemy).is_dead():
			var fe := e as ForestEnemy
			_ensure_enemy_died_connected(fe)
			_apply_arena_radii(fe)
			_spawn(fe)


func _apply_arena_radii(fe: ForestEnemy) -> void:
	if not is_instance_valid(fe) or fe.is_dead():
		return
	fe.detect_radius = 40.0
	fe.leash_radius = 60.0


func _ensure_enemy_died_connected(fe: ForestEnemy) -> void:
	if not fe.died.is_connected(_on_enemy_died):
		fe.died.connect(_on_enemy_died, CONNECT_ONE_SHOT)
	if not fe.died.is_connected(_note_kill):
		fe.died.connect(_note_kill, CONNECT_ONE_SHOT)


func _on_wave_child_entered(node: Node, wave_node: Node) -> void:
	if not (node is ForestEnemy):
		return
	if done or (not running and not suspended) or wave < 0 or wave >= _waves.size() or _waves[wave] != wave_node:
		return
	var fe := node as ForestEnemy
	_ensure_enemy_died_connected(fe)
	_apply_arena_radii.call_deferred(fe)


func _player_inside() -> bool:
	for b in get_overlapping_bodies():
		if b.is_in_group("player"):
			return true
	return false


## Khoảng cách XZ từ Foxy tới tâm bãi (không có Foxy → 0)
func player_distance() -> float:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return 0.0
	return Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()


## Foxy có đang thật sự đánh trận này không. Bãi khóa cổng: cứ `running` là đang đánh. Bãi mở: Foxy đi bộ / qua cổng
## hang ra ngoài được mà trận vẫn `running` (quái còn đó, quay lại đánh tiếp) → chỉ tính khi còn ở gần bãi.
## HUD (bộ đếm quái) và DialogueManager (hoãn lời thoại) hỏi hàm này.
func player_engaged() -> bool:
	return running and (not lock_gates.is_empty() or player_distance() <= engage_range)


## Số quái còn sống trong đợt hiện tại
func remaining() -> int:
	if wave < 0 or wave >= _waves.size():
		return 0
	var n := 0
	for e in _waves[wave].get_children():
		if e is ForestEnemy and not (e as ForestEnemy).is_dead():
			n += 1
	return n


func _finish() -> void:
	running = false
	done = true
	SaveManager.mark_cleared(self)
	Sfx.play(&"jingle_victory", -5.0, 0.0, 1.2)
	# Cổng khóa đấu trường (ngay cạnh) mở không lia; cổng thưởng (lối tắt, cổng boss) lia camera tới
	for p in lock_gates:
		var g := get_node_or_null(p)
		if g and g.has_method("open"):
			g.call("open", false)
	for p in reward_gates:
		var g := get_node_or_null(p)
		if g:
			if g.has_method("unlock"):
				g.call("unlock")
			elif g.has_method("open"):
				g.call("open", true)
	get_tree().call_group("hud", "flash_message", clear_text % title if clear_text.contains("%s") else clear_text, 3.0)
	cleared.emit()
