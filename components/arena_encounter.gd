class_name ArenaEncounter
extends Area3D

## Trận đánh đấu trường (GDD 6.5 – Đoạn 5 Cao trào): Foxy bước vào vùng (CollisionShape3D con) thì
## các cổng `lock_gates` đóng lại và quái xuất hiện theo từng đợt. Mỗi đợt là một node con tên "Wave…"
## chứa các ForestEnemy (`start_active = false`). Hạ hết đợt này → `wave_delay` giây sau đợt kế tiếp ra.
## Hết các đợt: mở lại `lock_gates`, mở thêm `reward_gates` (đường tắt, cổng boss), phát `cleared`.

signal started
signal wave_started(index: int)
signal cleared

@export var lock_gates: Array[NodePath] = []
@export var reward_gates: Array[NodePath] = []
@export var wave_delay := 1.2
@export var title := "Đấu trường"

var running := false
var done := false
var wave := -1
var _waves: Array[Node] = []


func _ready() -> void:
	add_to_group("arena")
	collision_layer = 0
	collision_mask = 1 | 2
	monitorable = false
	for c in get_children():
		if c.name.begins_with("Wave"):
			_waves.append(c)
			for e in c.get_children():
				if e is ForestEnemy:
					(e as ForestEnemy).detect_radius = 40.0
					(e as ForestEnemy).leash_radius = 60.0
	body_entered.connect(_on_enter)


func _on_enter(b: Node3D) -> void:
	if running or done or not b.is_in_group("player"):
		return
	start()


func start() -> void:
	running = true
	for p in lock_gates:
		var g := get_node_or_null(p)
		if g and g.has_method("close"):
			g.close()
	get_tree().call_group("hud", "flash_message", "%s – hạ hết quái để mở đường!" % title, 2.2)
	started.emit()
	_next_wave()


func _next_wave() -> void:
	wave += 1
	if wave >= _waves.size():
		_finish()
		return
	wave_started.emit(wave)
	if _waves.size() > 1:
		get_tree().call_group("hud", "flash_message", "Đợt %d / %d" % [wave + 1, _waves.size()], 1.4)
	for e in _waves[wave].get_children():
		if e is ForestEnemy:
			(e as ForestEnemy).died.connect(_on_enemy_died, CONNECT_ONE_SHOT)
			(e as ForestEnemy).spawn_in()


func _on_enemy_died(_e: ForestEnemy) -> void:
	if remaining() == 0:
		await get_tree().create_timer(wave_delay).timeout
		if remaining() == 0:
			_next_wave()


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
	get_tree().call_group("hud", "flash_message", "%s đã được thanh tẩy! Đường tắt và cổng mới đã mở." % title, 3.0)
	cleared.emit()
