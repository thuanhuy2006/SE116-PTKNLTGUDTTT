class_name SandPitLesson
extends Node3D

## Giới thiệu cát lún ở đầu khu 2 (27/12/2026, bản 2 theo góp ý). KHÔNG chặn đường, không chữ:
## Foxy vừa lên khỏi giếng → MỘT con quái trồi lên ở bên kia hố, thấy Foxy thì lao thẳng tới, chạy vào hố cát → vùng vẫy, lún, bị nuốt.
## Người chơi thấy "cát này nuốt quái". Tự tay đẩy quái xuống là phần của Bãi xương ngay sau đó (3 hố), không có câu nhắc nào.
## Foxy ra tận nơi đánh con này trước khi nó xuống hố thì nó thành quái thường.
## Gốc node = tâm hố của bài học.

enum Step { WAIT, RISE, SPOT, RUN, SINK, DONE }

const SCARAB := preload("res://entities/enemies/desert/desert_scarab.gd")

@export var pit: NodePath
## Foxy lại gần hố chừng này thì bắt đầu
@export var start_radius := 12.0
@export var run_speed := 5.6
@export var sink_time := 1.7
## Foxy đứng vững, điều khiển được chừng này giây rồi quái mới ra
@export var start_delay := 0.6

var step := Step.WAIT
var _pit: SandPit
var _foe: ForestEnemy
var _t := 0.0


func _ready() -> void:
	_pit = get_node_or_null(pit) as SandPit
	if _pit == null or SaveManager.is_cleared(self):
		_finish()


func _finish() -> void:
	step = Step.DONE
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	var f := SandTravel.foxy_of(get_tree())
	if f == null:
		return
	_t += delta
	if step in [Step.SPOT, Step.RUN, Step.SINK]:
		_play_foe(f, delta)
		return
	if SandTravel.busy or f.cinematic_lock:
		_t = 0.0
		return
	if step == Step.WAIT:
		var d := f.global_position - global_position
		if not f.is_on_floor() or Vector2(d.x, d.z).length() > start_radius or absf(d.y) > 3.0:
			_t = 0.0
		elif _t > start_delay:
			SaveManager.mark_cleared(self)
			_appear(f)


# ------------------------------------------------------------------ một con quái lao qua hố
func _appear(f: Foxy3D) -> void:
	step = Step.RISE
	_foe = SCARAB.new() as ForestEnemy
	_foe.start_active = false
	_foe.position = to_local(_far_side(f))
	add_child(_foe)
	_foe.leash_radius = 30.0
	_foe.set_meta(&"walks_in", true)       # hố đừng đẩy nó ra như quái tự đi
	_zoom(f, 1.18, 0.6)                    # thấy trọn Foxy, hố và con quái
	await SandStormAmbush.rise_from_sand(self, _foe, global_position.y, 0.6)
	if not is_inside_tree() or not is_instance_valid(_foe) or _foe.is_dead():
		return
	_foe.set_physics_process(false)
	_foe.play_once(&"Alert", 0.0)
	_t = 0.0
	step = Step.SPOT


## Chỗ trồi lên: bên kia hố so với Foxy, trên nền phẳng
func _far_side(f: Foxy3D) -> Vector3:
	var away := (global_position - f.global_position) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.5 else Vector3(0.75, 0, -0.65).normalized()
	for turn in [0.0, 0.3, -0.3, 0.6, -0.6, 0.9, -0.9, 1.3, -1.3]:
		var p := global_position + away.rotated(Vector3.UP, turn) * (_pit.radius + 2.2)
		if absf(ForestTerrain.height_any(p.x, p.z) - global_position.y) < 0.35:
			return Vector3(p.x, global_position.y + 0.05, p.z)
	return global_position + away * (_pit.radius + 1.6) + Vector3.UP * 0.05


func _play_foe(f: Foxy3D, delta: float) -> void:
	if not is_instance_valid(_foe) or _foe.is_dead():
		_leave(f)
		return
	var to := (global_position - _foe.global_position) * Vector3(1, 0, 1)
	var r := to.length()
	if step != Step.SINK and (_foe.hp < _foe.max_hp or f.global_position.distance_to(_foe.global_position) < 2.3):
		_foe.hide_alert()                 # Foxy ra đánh trước: thành quái thường
		_foe.remove_meta(&"walks_in")
		_foe.set_physics_process(true)
		_leave(f)
		return
	match step:
		Step.SPOT:
			_foe.face(f.global_position - _foe.global_position)
			_foe.call("_update_facing", delta)
			_foe.show_alert(_t, 0.45 - _t)
			if _t > 0.45:
				_foe.hide_alert()
				_foe.anim.speed_scale = 1.7
				_foe.anim.play(&"Move")
				step = Step.RUN
		Step.RUN:
			_foe.face(to)
			_foe.call("_update_facing", delta)
			_foe.global_position += to / maxf(r, 0.01) * run_speed * delta
			if r < _pit.radius * 0.82:
				_t = 0.0
				step = Step.SINK
				SandFx.puff(self, _foe.global_position, 1.4, 16)
				Sfx.play_3d(&"land", _foe.global_position, 2.0, 0.05, 0.6)
		Step.SINK:
			# vẫn cố chạy về phía Foxy nhưng chân lún dần, bị kéo vào giữa hố
			var before := _t - delta
			var k := clampf(_t / sink_time, 0.0, 1.0)
			_foe.anim.speed_scale = 2.4
			_foe.global_position += to / maxf(r, 0.01) * minf(lerpf(2.0, 0.8, k), r / delta) * delta
			var bowl := _pit.depth * 0.75 * (1.0 - clampf(r / _pit.radius, 0.0, 1.0))
			_foe.visual.position.y = -bowl - _foe.scaled_height() * 0.72 * smoothstep(0.05, 1.0, k)
			_foe.visual.rotation.y = lerp_angle(_foe.visual.rotation.y, atan2(f.global_position.x - _foe.global_position.x, f.global_position.z - _foe.global_position.z), 6.0 * delta) \
					+ sin(_t * 26.0) * 0.06
			_foe.visual.rotation.x = -0.35 * k             # chúi đuôi xuống, ngóc đầu lên
			if floori(before * 4.0) != floori(_t * 4.0):
				SandFx.puff(self, _foe.global_position + Vector3.DOWN * bowl * 0.6, 1.0, 9)
				Sfx.play_3d(&"footstep_grass", _foe.global_position, 4.0, 0.08, 0.6)
			if k >= 1.0:
				_pit.call("_eat", _foe)
				_leave(f, 0.9)


func _leave(f: Foxy3D, wait := 0.0) -> void:
	_finish()
	if wait > 0.0:
		await get_tree().create_timer(wait).timeout
	if is_inside_tree() and is_instance_valid(f):
		_zoom(f, 1.0, 0.7)


func _zoom(f: Foxy3D, k: float, secs: float) -> void:
	if not SandTravel.busy:
		f.set_camera_zoom(k, secs)
