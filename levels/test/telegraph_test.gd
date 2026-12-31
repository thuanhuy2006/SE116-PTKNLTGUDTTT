extends "res://levels/test/enemy_lab.gd"

## CẢNH THỬ BÁO ĐÒN HAI NHỊP (31/12/2026) – mở `telegraph_test.tscn` rồi F6. 6 loài đang thử đứng sẵn 6 góc, lại gần thì nó đánh;
## hạ xong 3 s tự ra con mới. Foxy không gục (máu thấp thì tự đầy lại), quái không rơi nguyên liệu (không đụng tiến trình lưu).
## Bảng bên phải (Tab ẩn / hiện): gọi thêm 1 / 3 / 5 con, đổi qua lại kiểu báo đòn cũ – mới, đếm số lần trúng đòn.

const RESPAWN := 3.0
## [nhãn trong ENEMIES, chỗ đứng, thời gian gồng kiểu cũ]
const STATIONS := [
	["Thỏ", Vector3(-20, 0.05, -13), 0.61], ["Bọ giáp", Vector3(0, 0.05, -14), 0.94], ["Nhện", Vector3(20, 0.05, -13), 0.88],
	["Bọ hung", Vector3(-20, 0.05, 13), 0.61], ["Bọ cạp", Vector3(0, 0.05, 14), 0.81], ["Sứa Khiên", Vector3(20, 0.05, 13), 1.2],
]

var old_style := false
var hits := 0
var _station_enemy: Array = [null, null, null, null, null, null]
var _station_wait: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _last_hp := 100
var _hits_label: Label


func _ready() -> void:
	super()
	var h := _player.get_node("Health")
	h.connect("changed", _on_hp_changed)


func _process(delta: float) -> void:
	super(delta)
	for i in STATIONS.size():
		var e: Variant = _station_enemy[i]
		if is_instance_valid(e) and not (e as ForestEnemy).is_dead():
			continue
		_station_wait[i] -= delta
		if _station_wait[i] <= 0.0:
			_station_wait[i] = RESPAWN
			_spawn_station(i)


func _on_hp_changed(current: int, max_hp: int) -> void:
	if current < _last_hp:
		hits += 1
		_hits_label.text = "Số lần trúng đòn: %d" % hits
	_last_hp = current
	if current > 0 and current <= max_hp * 0.35:
		_player.get_node("Health").call_deferred("heal_full")


func _spawn_station(i: int) -> void:
	var row := _find_enemy(STATIONS[i][0])
	var e := (load(row[1]) as Script).new() as ForestEnemy
	e.position = STATIONS[i][1]
	_setup(e)
	_station_enemy[i] = e


func spawn(label: String, path: String, note: String) -> Array[Node3D]:
	var script: Script = load(path)
	var out: Array[Node3D] = []
	for i in _count:
		var e := script.new() as ForestEnemy
		e.position = _spawn_pos(i)
		_setup(e)
		out.append(e)
	_note.text = "%s: %s" % [label, note]
	return out


func _setup(e: ForestEnemy) -> void:
	e.drops_material = false
	_gameplay.add_child(e)
	_spawned.append(e)
	_apply_style(e)


## Kiểu cũ: khóa hướng 0,15 s cuối, không có nhịp khựng, thời gian gồng như trước khi chỉnh
func _apply_style(e: ForestEnemy) -> void:
	var st := e.type_stats()
	e.two_beat = not old_style
	var ring := e.get_node_or_null("AlertSign/AlertRing") as Node3D
	if ring:
		ring.visible = not old_style
	e.windup_aim_lock = 0.15 if old_style else st.lock_time
	e.windup_time = st.real_windup()
	if old_style:
		for s in STATIONS:
			if _find_enemy(s[0])[1] == e.get_script().resource_path:
				e.windup_time = s[2]
	if "lead_factor" in e:
		e.set("lead_factor", 0.7 if old_style else 0.5)


func _reset() -> void:
	_clear()
	_station_enemy.fill(null)
	_station_wait.fill(0.2)
	hits = 0
	_hits_label.text = "Số lần trúng đòn: 0"


func _build_world() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(35), 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	we.environment = env
	add_child(we)
	var ground := Color(0.36, 0.43, 0.27)
	_box(Vector3(0, -0.5, 0), Vector3(66, 1, 50), ground)
	for s in STATIONS:
		var at: Vector3 = s[1]
		_box(Vector3(at.x, 0.005, at.z), Vector3(5, 0.01, 5), ground.darkened(0.15), false)
		_sign(at + Vector3(0, 0.4, -4.0), s[0])
	for w in [[Vector3(0, 1, 25), Vector3(66, 2, 1)], [Vector3(0, 1, -25), Vector3(66, 2, 1)],
			[Vector3(33, 1, 0), Vector3(1, 2, 50)], [Vector3(-33, 1, 0), Vector3(1, 2, 50)]]:
		_box(w[0], w[1], Color(0.45, 0.42, 0.38))


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.offset_right = -10.0
	layer.add_child(_panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(240, 0)
	_panel.add_child(box)
	var title := Label.new()
	title.text = "THỬ BÁO ĐÒN  (Tab: ẩn / hiện)"
	box.add_child(title)
	_hits_label = Label.new()
	_hits_label.text = "Số lần trúng đòn: 0"
	box.add_child(_hits_label)
	_toggle(box, "Dùng kiểu báo đòn CŨ", func(on: bool) -> void:
		old_style = on
		for e in _spawned:
			if is_instance_valid(e):
				_apply_style(e as ForestEnemy))
	_button(box, "Đặt lại từ đầu", _reset)
	var cnt := HBoxContainer.new()
	box.add_child(cnt)
	var cl := Label.new()
	cl.text = "Gọi thêm mỗi lần:"
	cnt.add_child(cl)
	var group := ButtonGroup.new()
	for n in [1, 3, 5]:
		var b := Button.new()
		b.text = str(n)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = n == 1
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: _count = n)
		cnt.add_child(b)
	var grid := GridContainer.new()
	grid.columns = 2
	box.add_child(grid)
	for s in STATIONS:
		var r := _find_enemy(s[0])
		var b := Button.new()
		b.text = r[0]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(118, 0)
		b.pressed.connect(func() -> void: spawn(r[0], r[1], "gọi %d con." % _count))
		grid.add_child(b)
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(236, 0)
	_note.modulate = Color(1.0, 0.92, 0.6)
	_note.text = "Lại gần từng con để nó đánh. Vòng vàng quanh dấu \"!\" khép kín là quái ra đòn."
	box.add_child(_note)
	_status = Label.new()
	box.add_child(_status)
