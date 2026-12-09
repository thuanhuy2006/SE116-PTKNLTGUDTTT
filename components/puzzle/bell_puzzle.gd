class_name BellPuzzle
extends Node3D

## Câu đố chuông: rung đúng thứ tự `bells` trong vòng `window` giây (tính từ chuông đầu).
## Giải xong thì `is_on = true` mãi (dùng làm nguồn cho RootGate).

signal solved

@export var bells: Array[NodePath] = []
@export var window := 4.0

var is_on := false
var _progress := 0
var _timer := 0.0
var _bells: Array[Bell] = []


func _ready() -> void:
	for p in bells:
		var b := get_node(p) as Bell
		_bells.append(b)
		b.rung.connect(_on_rung)
	if SaveManager.is_cleared(self):
		is_on = true
		_progress = _bells.size()
		solved.emit.call_deferred()


func _physics_process(delta: float) -> void:
	if _progress > 0 and not is_on:
		_timer += delta
		if _timer > window:
			_fail()


func _on_rung(b: Bell) -> void:
	if is_on:
		return
	var idx := _bells.find(b)
	if idx == _progress:
		if _progress == 0:
			_timer = 0.0
		_progress += 1
		if _progress == _bells.size():
			is_on = true
			SaveManager.mark_cleared(self)
			for x in _bells:
				x.flash(Color(0.4, 1.0, 0.5))
			solved.emit()
	elif idx == 0:
		_progress = 1
		_timer = 0.0
	else:
		_fail()


func _fail() -> void:
	_progress = 0
	_timer = 0.0
	for x in _bells:
		x.flash(Color(1.0, 0.2, 0.2))
