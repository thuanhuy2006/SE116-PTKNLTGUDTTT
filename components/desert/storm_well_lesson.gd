class_name StormWellLesson
extends Node3D

## Khu 5 – Miệng giếng (29/12/2026, theo đặc tả bài 6 "bão chặn trên thì đi bên dưới"). Không chặn đường, không khóa điều khiển:
## Foxy vừa đáp xuống bãi → một thùng hàng lăn vào bão rồi bị thổi văng ngược ra (`repeat_time` s lặp lại) → người chơi thấy trước bão
## không băng qua được. Đứng ở bãi `hint_time` s mà chưa xuống giếng → Destina nhắc một câu (`hint_line`). Xuống giếng là xong.
## Gốc node = giữa bãi, ngang mặt đất. Thùng nằm yên thì là vật đặc, đang lăn / bay thì không chạm vào Foxy.

signal thrown_out
signal hinted

enum Step { REST, ROLL_IN, INSIDE, FLY_OUT }

@export var well: NodePath
## Chỗ thùng nằm lúc đầu, chỗ nó lăn tới trong bão, chỗ bị ném ra (tọa độ quanh gốc node)
@export var from := Vector3(-6, 0, -2)
@export var into := Vector3(-5, 0, -14)
@export var out := Vector3(-8, 0, 0)
## Foxy ở trong bán kính này mới diễn, mới tính giờ nhắc
@export var area_radius := 15.0
@export var start_delay := 0.9
@export var repeat_time := 12.0
@export var hint_time := 20.0
@export var hint_line := "desert.well_below"
@export var barrel_radius := 0.5

const ROLL_TIME := 1.35
const INSIDE_TIME := 0.3
const FLY_TIME := 1.05
const FLY_HEIGHT := 3.0

var step := Step.REST
var done := false
var throws := 0
var _t := 0.0
var _stay := 0.0
var _wait := 0.0
var _said := false
var _spin := 0.0
var _puff := 0.0
var _barrel: Node3D
var _body: CollisionShape3D


func _ready() -> void:
	_barrel = get_node_or_null("Thung") as Node3D
	_body = get_node_or_null("Thung/Body/Shape") as CollisionShape3D
	_wait = start_delay
	_place(from, 0.35)
	var w := get_node_or_null(well) as SandPit
	if w:
		w.swallowed_player.connect(func() -> void: done = true)


func _here(f: Foxy3D) -> bool:
	var d := f.global_position - global_position
	return Vector2(d.x, d.z).length() < area_radius and absf(d.y) < 5.0


func _physics_process(delta: float) -> void:
	var f := SandTravel.foxy_of(get_tree())
	if f == null:
		return
	var here := not done and not SandTravel.busy and _here(f)
	if here:
		_stay += delta
	if here and _stay >= hint_time and not _said:
		_said = true
		hinted.emit()
		var dm := get_node_or_null("/root/DialogueManager")
		if dm:
			dm.call("start", hint_line)
	if step != Step.REST:
		_t += delta
		_move(delta)
		return
	if not here:
		return
	if f.is_on_floor():
		_wait -= delta
	if _wait <= 0.0:
		_start(Step.ROLL_IN)
		_body.set_deferred("disabled", true)
		# cơn gió giật sau lưng đẩy thùng lăn đi
		SandFx.puff(get_parent(), _barrel.global_position + Vector3(0, -0.2, 0.7), 1.0, 10)
		Sfx.play_3d(&"fan_swing", _barrel.global_position, 0.0, 0.05, 0.6)


func _start(s: Step) -> void:
	step = s
	_t = 0.0


## Hai điểm đầu của lượt này: lượt đầu lăn từ `from`, những lượt sau từ chỗ bị ném ra
func _home() -> Vector3:
	return from if throws == 0 else out


func _move(delta: float) -> void:
	match step:
		Step.ROLL_IN:
			var k := clampf(_t / ROLL_TIME, 0.0, 1.0)
			var p := _home().lerp(into, k * k * (1.6 - 0.6 * k))      # lấy đà rồi lăn nhanh
			_roll(p, 1.0, delta)
			if k >= 1.0:
				_start(Step.INSIDE)
				Sfx.play_3d(&"fan_wind_wave", _barrel.global_position, 0.0, 0.05, 0.6)
		Step.INSIDE:
			_barrel.position += Vector3(randf_range(-0.05, 0.05), 0.0, randf_range(-0.05, 0.05))
			if _t >= INSIDE_TIME:
				_start(Step.FLY_OUT)
				SandFx.puff(get_parent(), _barrel.global_position, 1.2, 14)
		Step.FLY_OUT:
			var k := clampf(_t / FLY_TIME, 0.0, 1.0)
			# bay vòng qua đầu rồi nảy một nhịp
			var land := 0.68
			var p := into.lerp(out, minf(k / land, 1.0) * 0.86 + 0.14 * smoothstep(land, 1.0, k))
			var up := sin(PI * k / land) * FLY_HEIGHT if k < land else sin(PI * (k - land) / (1.0 - land)) * 0.45
			_spin -= delta * lerpf(15.0, 5.0, k)
			_barrel.position = p + Vector3.UP * (barrel_radius + _ground(p) + maxf(up, 0.0))
			_barrel.rotation = Vector3(_spin, 0.35 + k * 0.9, 0.5 * sin(PI * k))
			if k >= land and _puff <= 0.0:
				_puff = 1.0
				SandFx.puff(get_parent(), _barrel.global_position + Vector3.DOWN * 0.4, 1.1, 14)
				Sfx.play_3d(&"land", _barrel.global_position, 2.0, 0.05, 0.7)
			if k >= 1.0:
				_puff = 0.0
				throws += 1
				_wait = repeat_time
				_start(Step.REST)
				_place(out, 1.25)
				thrown_out.emit()


func _roll(p: Vector3, way: float, delta: float) -> void:
	var before := _barrel.position
	_barrel.position = p + Vector3.UP * (barrel_radius + _ground(p) + 0.05 * absf(sin(_t * 13.0)))
	var gone := Vector2(_barrel.position.x - before.x, _barrel.position.z - before.z).length()
	_spin -= way * gone / barrel_radius
	_barrel.rotation = Vector3(_spin, lerpf(_barrel.rotation.y, 0.1, 1.0 - exp(-6.0 * delta)), 0.0)
	_puff -= gone
	if _puff <= -1.6:
		_puff = 0.0
		SandFx.puff(get_parent(), _barrel.global_position + Vector3.DOWN * 0.4, 0.55, 4)


## Nằm yên: thùng thành vật đặc (Foxy đang đứng đè lên thì thôi, khỏi bị đẩy văng)
func _place(p: Vector3, yaw: float) -> void:
	if _barrel == null:
		return
	_barrel.position = p + Vector3.UP * (barrel_radius * 0.94 + _ground(p))
	_barrel.rotation = Vector3(_spin, yaw, 0.0)
	var f := SandTravel.foxy_of(get_tree()) if is_inside_tree() else null
	_body.set_deferred("disabled", f != null and f.global_position.distance_to(_barrel.global_position) < 1.5)


func _ground(p: Vector3) -> float:
	var g := to_global(p)
	var y := ForestTerrain.height_any(g.x, g.z)
	return 0.0 if is_nan(y) or absf(y - global_position.y) > 3.0 else y - global_position.y
