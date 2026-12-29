class_name RootGate
extends Node3D

## Cổng rễ cây chặn lối. Mở khi điều kiện của các nguồn (`sources`) thỏa mãn.
## Nguồn là node có thuộc tính `is_on` (PressureSwitch, BellPuzzle, WaterWheel...).
## - require_all: cần TẤT CẢ nguồn bật (tắt = chỉ cần 1 nguồn).
## - invert: mở khi nguồn TẮT (ví dụ công tắc đang bị Nhím đè thì cổng đóng).
## - time_rule: chỉ mở được vào ban ngày / ban đêm (ANY = không quan tâm).
## Cấu trúc: node con "Bars" (hình ảnh, hạ xuống khi mở) và "Body" (StaticBody3D chặn đường).

enum TimeRule { ANY, DAY_ONLY, NIGHT_ONLY }

@export var sources: Array[NodePath] = []
@export var require_all := true
@export var invert := false
@export var time_rule: TimeRule = TimeRule.ANY
## Mở rồi thì không đóng lại nữa
@export var stay_open := false
@export var open_depth := 3.2
@export var open_upward: bool = false
## Lần đầu cổng mở (do câu đố) thì lia camera tới cho người chơi thấy (CameraFocus). Cổng theo giờ thì không.
@export var announce := true
## Dòng HUD hiện cùng lúc lia camera khi cổng mở lần đầu (trống = không hiện)
@export var open_message := ""
## Tiếng lúc cổng mở (cổng Sa mạc là cửa đá: "stone_door" – đặt trong desert_root_gate.tscn)
@export var open_sfx: StringName = &"lever_gate"

var is_open := false
var _locked_open := false
var _announced := false
var _age := 0.0
@onready var _bars: Node3D = $Bars
@onready var _body: StaticBody3D = $Body
var _tween: Tween


func _physics_process(delta: float) -> void:
	_age += delta
	var want := _condition()
	if _locked_open:
		want = true
	if want and stay_open:
		_locked_open = true
	if want != is_open:
		_set_open(want)


func _condition() -> bool:
	if sources.is_empty() and time_rule == TimeRule.ANY:
		return false
	var states: Array[bool] = []
	for p in sources:
		var n := get_node_or_null(p)
		states.append(n != null and n.get("is_on") == true)
	var ok := true
	if not states.is_empty():
		ok = states.all(func(s): return s) if require_all else states.any(func(s): return s)
	if invert:
		ok = not ok
	match time_rule:
		TimeRule.DAY_ONLY:
			var dn: Node = get_node_or_null("/root/DayNight") if is_inside_tree() else null
			var is_night := bool(dn.get("is_night")) if dn != null else false
			ok = ok and not is_night
		TimeRule.NIGHT_ONLY:
			var dn: Node = get_node_or_null("/root/DayNight") if is_inside_tree() else null
			var is_night := bool(dn.get("is_night")) if dn != null else false
			ok = ok and is_night
	return ok


func _set_open(open: bool) -> void:
	is_open = open
	if open and _age > 1.0:   # lúc vừa vào màn (đã giải từ trước) thì im
		Sfx.play_3d(open_sfx, global_position, -2.0 if open_sfx == &"stone_door" else -0.5, 0.05)
	# Mở lúc vừa vào màn (điều kiện đã thỏa sẵn) thì không lia
	if open and announce and not _announced and _age > 1.0 and time_rule == TimeRule.ANY:
		_announced = true
		CameraFocus.show(self, global_position)
		if open_message != "":
			get_tree().call_group("hud", "flash_message", open_message, 3.0)
	for c in _body.get_children():
		if c is CollisionShape3D:
			c.set_deferred("disabled", open)
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_QUAD)
	var target_y := (open_depth if open_upward else -open_depth) if open else 0.0
	_tween.tween_property(_bars, "position:y", target_y, 0.45)


## Mở cổng bằng mã lệnh / cơ chế giải đố bên ngoài
func open(_announce: bool = false) -> void:
	if _locked_open and is_open:
		return
	_locked_open = true
	if not is_open:
		_set_open(true)


## Đóng cổng lại
func close(_announce: bool = false) -> void:
	if not _locked_open and not is_open:
		return
	_locked_open = false
	if is_open:
		_set_open(false)


