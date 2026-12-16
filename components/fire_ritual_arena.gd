class_name FireRitualArena
extends ArenaEncounter

## Nghi thức Đài Lửa Gió (thử thách phụ Lòng chảo Tây Bắc): "lửa gọi quái".
## - `braziers`: các WindFlameBrazier xếp theo thứ tự truyền lửa; đài [0] cháy sẵn (start_lit), mỗi đài có
##   prerequisite = đài trước, linked_target = đài sau (dựng trong builder), `persist = false`.
## - Mỗi lần lửa bén sang đài thứ i (i ≥ 1) → đợt quái "Wave<i>" lao vào; trong lúc còn quái, đài vừa cháy KHÔNG
##   truyền lửa tiếp được (relay_lock_message). Hạ hết đợt → đài bùng lửa, thổi tiếp được. Thắp đủ → thắng
##   (`is_on`, mở `reward_gates` – rương thưởng), lưu SaveManager; vào lại màn thì mọi đài cháy sẵn.
## - Không tự bắt đầu khi bước vào vùng: vùng (CollisionShape3D con) chỉ dùng để biết Foxy còn trong bãi và để
##   đánh tiếp sau khi Foxy chết / rơi vực (như ArenaEncounter).

@export var braziers: Array[NodePath] = []
@export var lock_message := "Lửa chưa thể truyền tiếp – hãy hạ hết quái đang lao tới!"
## Nguồn mở nghi thức (node có `is_on`, vd câu đố ray nâng Cầu Sông Bắc – 12/2026). Có giá trị: đài nguồn
## [0] dựng tắt (start_lit = false, prerequisite = nguồn này) và tự bùng cháy khi nguồn bật – nghi thức phụ không
## lẫn với việc chính trên đường đi.
@export var source_unlock: NodePath

var _lit_index := 0


func _ready() -> void:
	super._ready()
	for i in braziers.size():
		var b := _brazier(i)
		if b == null:
			continue
		if b.has_signal(&"lit") and not b.is_connected(&"lit", _on_brazier_lit):
			b.connect(&"lit", _on_brazier_lit.bind(i))
	if done:
		_light_all.call_deferred()
	set_process(not done and not source_unlock.is_empty())


func _process(_delta: float) -> void:
	var src := get_node_or_null(source_unlock)
	if src == null or not bool(src.get(&"is_on")):
		return
	set_process(false)
	var b0 := _brazier(0)
	if b0 and not bool(b0.get(&"is_on")) and b0.has_method(&"ignite"):
		b0.call(&"ignite")


func _brazier(i: int) -> Node:
	return get_node_or_null(braziers[i]) if i >= 0 and i < braziers.size() else null


func _light_all() -> void:
	for i in braziers.size():
		var b := _brazier(i)
		if b and not bool(b.get("is_on")) and b.has_method("ignite"):
			b.call("ignite")
		if b:
			b.set("relay_lock_message", "")


func _on_enter(b: Node3D) -> void:
	if done or not b.is_in_group("player"):
		return
	if suspended:
		_resume()


func _on_brazier_lit(_brazier_node: Node, i: int) -> void:
	if done or i <= 0:
		return
	_lit_index = i
	var w := i - 1
	if w >= _waves.size():
		return
	var b := _brazier(i)
	if b:
		b.set("relay_lock_message", lock_message)
	running = true
	suspended = false
	wave = w
	if wave == 0:
		started.emit()
	wave_started.emit(wave)
	get_tree().call_group("hud", "flash_message", "%s – lửa bén, quái kéo tới! (%d / %d)" % [title, i, braziers.size() - 1], 2.2)
	for e in _waves[wave].get_children():
		if e is ForestEnemy:
			var fe := e as ForestEnemy
			_ensure_enemy_died_connected(fe)
			fe.spawn_in()
	# chơi tiếp từ checkpoint: đợt này đã hạ hết từ lượt trước (quái không quay lại) → đài truyền lửa tiếp được ngay
	if remaining() == 0:
		_wave_cleared()


func _on_enemy_died(_e: ForestEnemy) -> void:
	if remaining() > 0 or suspended:
		return
	var w := wave
	await get_tree().create_timer(wave_delay).timeout
	if remaining() == 0 and w == wave and running:
		_wave_cleared()


func _wave_cleared() -> void:
	var b := _brazier(_lit_index)
	if b:
		b.set("relay_lock_message", "")
	running = false
	if _lit_index >= braziers.size() - 1:
		_finish()
		return
	get_tree().call_group("hud", "flash_message", "Lửa bùng lên – dùng Quạt thổi sang đài kế tiếp!", 2.4)
	var nb := _brazier(_lit_index + 1) as Node3D
	if nb:
		CameraFocus.show(self, nb.global_position, 1.2)


func _resume() -> void:
	suspended = false
	running = true
	get_tree().call_group("hud", "flash_message", "%s – đánh tiếp!" % title, 1.8)
	if remaining() == 0:
		_wave_cleared()
		return
	for e in _waves[wave].get_children():
		if e is ForestEnemy and not (e as ForestEnemy).is_dead():
			var fe := e as ForestEnemy
			_ensure_enemy_died_connected(fe)
			_apply_arena_radii(fe)
			fe.spawn_in()


func _finish() -> void:
	running = false
	done = true
	SaveManager.mark_cleared(self)
	for p in reward_gates:
		var g := get_node_or_null(p)
		if g:
			if g.has_method("unlock"):
				g.call("unlock")
			elif g.has_method("open"):
				g.call("open", true)
	get_tree().call_group("hud", "flash_message", "%s hoàn tất – rương thưởng đã mở khóa!" % title, 3.0)
	cleared.emit()
