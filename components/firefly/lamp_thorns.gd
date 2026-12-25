class_name LampThorns
extends StaticBody3D

## Bụi gai BA LỚP quấn kín đèn bãi đánh P6 (map Rừng đêm) – và cũng tham chiến. Gắn với đấu trường `source` (ArenaEncounter):
##   - xong mỗi đợt quái một lớp gai (từ ngoài vào) héo rụng → nhìn bụi gai là biết còn mấy đợt; thắng thì trống hẳn, đom đóm bị nhốt
##     trong gai bay vào lấp đủ hốc của `lamp` (`FireflyLamp.gift`) – chém một nhát là sáng, khỏi chạy về lồng;
##   - trong đợt có `lash_every` > 0 cứ bấy nhiêu giây phóng một đường RỄ TRỒI (ThornLash) về phía Foxy.
## Foxy gục giữa trận: đấu trường tạm dừng → rễ thôi đánh, các lớp đã rụng vẫn rụng.

const SUPPORT_FX := preload("res://entities/enemies/support_fx.gd")
## Lớp ngoài → trong: [số dây, bán kính, cỡ dây]
const LAYERS := [[9, 1.75, 0.78], [7, 1.15, 0.62], [4, 0.65, 0.5]]

@export var source: NodePath
@export var lamp: NodePath
## Giây giữa hai lần rễ trồi theo từng đợt; 0 = đợt đó không có
@export var lash_every: Array[float] = [0.0, 4.2, 3.0]
@export var lash_first := 2.4

var is_open := false
var layers_left := 3
var lash: ThornLash
var _shape: CollisionShape3D
var _layers: Array = []
var _layer_mats: Array = []
var _src: Node
var _born := 0
var _wait := 0.0
var _swell := 0.0


func _ready() -> void:
	add_to_group("xray_ignore")
	_born = Engine.get_process_frames()
	_src = get_node_or_null(source)
	_shape = CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.height = 3.0
	_shape.shape = cy
	_shape.position.y = 1.5
	add_child(_shape)
	for q: Array in LAYERS:
		var vm := MothGate.color_material()
		var eye := MothGate.glow_material(Color.WHITE)
		var list: Array[Node3D] = []
		for i in int(q[0]):
			var v := MeshInstance3D.new()
			v.mesh = MothGate.VINES[(i + list.size()) % 3]
			v.set_surface_override_material(0, vm)
			v.set_surface_override_material(1, eye)
			v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var a := TAU * i / float(q[0]) + float(q[1])
			v.position = Vector3(sin(a), 0, cos(a)) * float(q[1]) * 0.85
			v.rotation.y = a
			v.scale = Vector3.ONE * float(q[2])
			add_child(v)
			list.append(v)
		_layers.append(list)
		_layer_mats.append([vm, eye])
	_fit_shape()
	lash = ThornLash.new()
	add_child(lash)
	if _src and _src.has_signal("wave_started"):
		_src.connect("wave_started", _on_wave)


func _fit_shape() -> void:
	(_shape.shape as CylinderShape3D).radius = float(LAYERS[3 - layers_left][1]) + 0.35 if layers_left > 0 else 0.1


func _on_wave(i: int) -> void:
	_wait = lash_first
	while layers_left > maxi(3 - i, 1):
		_peel()


## Lớp ngoài cùng còn lại héo rụng
func _peel() -> void:
	var k := 3 - layers_left
	layers_left -= 1
	_fit_shape.call_deferred()
	var list: Array = _layers[k]
	var eye: StandardMaterial3D = _layer_mats[k][1]
	var vm: StandardMaterial3D = _layer_mats[k][0]
	Sfx.play_3d(&"wood_break", global_position, 1.0, 0.04, 0.85)
	var tw := create_tween().set_parallel()
	tw.tween_property(eye, "albedo_color", Color(0.2, 0.17, 0.24), 0.35)
	tw.tween_property(vm, "albedo_color", Color(0.5, 0.45, 0.4), 0.35)
	for v: Node3D in list:
		SUPPORT_FX.burst(self, v.global_position + Vector3.UP * 1.2, MothGate.C_OPEN, 4, 3.0, 0.28)
		var out := Vector3(v.position.x, 0, v.position.z).normalized() * 0.9
		tw.tween_property(v, "position", v.position + out - Vector3(0, 0.5, 0), 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD).set_delay(0.25)
		tw.tween_property(v, "scale:y", 0.01, 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD).set_delay(0.25)
	tw.chain().tween_callback(func() -> void:
		for v: Node3D in list:
			v.hide())


func _physics_process(delta: float) -> void:
	if is_open or _src == null:
		return
	if _src.get("is_on"):
		_open()
		return
	var fighting: bool = _src.get("running") and int(_src.call("remaining")) > 0
	if not fighting:
		if lash.busy and not _src.get("running"):
			lash.cancel()
		_wait = maxf(_wait, 1.0)
		_set_swell(0.0)
		return
	var w := int(_src.get("wave"))
	var every: float = lash_every[w] if w >= 0 and w < lash_every.size() else 0.0
	if every <= 0.0 or lash.busy:
		_set_swell(move_toward(_swell, 0.0, delta * 3.0))
		return
	_wait -= delta
	# bụi gai phồng lên ngay trước lúc phóng rễ
	_set_swell(clampf(1.0 - _wait / 0.5, 0.0, 1.0))
	if _wait <= 0.0:
		var p := get_tree().get_first_node_in_group("player") as Node3D
		_wait = every
		if p:
			var d := p.global_position - global_position
			d.y = 0.0
			lash.strike(global_position + d.normalized() * minf(float(LAYERS[3 - layers_left][1]), d.length() * 0.5), p.global_position)


func _set_swell(v: float) -> void:
	if is_equal_approx(v, _swell):
		return
	_swell = v
	for k in range(3 - layers_left, 3):
		(_layer_mats[k][1] as StandardMaterial3D).albedo_color = Color.WHITE * (1.0 + 1.3 * v)
		for n: Node3D in _layers[k]:
			n.scale.y = float(LAYERS[k][2]) * (1.0 + 0.2 * v)


func _open() -> void:
	is_open = true
	set_physics_process(false)
	_shape.set_deferred("disabled", true)
	lash.cancel()
	var l := get_node_or_null(lamp)
	if Engine.get_process_frames() <= _born + 30:
		# vào lại màn, trận đã xong
		layers_left = 0
		for list: Array in _layers:
			for v: Node3D in list:
				v.hide()
		if l:
			l.call("gift", global_position, true)
		return
	while layers_left > 0:
		_peel()
	if l:
		l.call("gift", global_position)
