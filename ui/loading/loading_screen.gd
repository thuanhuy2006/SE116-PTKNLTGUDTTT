class_name LoadingScreen
extends CanvasLayer

## Màn tải: tranh nền (assets/ui/loading/loading_bg.webp) + "ĐANG TẢI... N%" + thanh tải viền vàng có dấu chân cáo.
## Hiện khi: vào màn từ Bản đồ thế giới (`change_scene` – nạp màn chạy nền), đi qua cổng giữa map ↔ màn boss / hang
## (RegionTravel), và trong lúc vẽ trước shader (Level._warmup → ShaderWarmup) – kể cả chết rồi chơi lại.
##
## Nhiều bên dùng chung một màn: `open()` giữ (+1), `release()` thả (−1); thả hết → thanh chạy nốt tới 100% rồi mờ dần
## và tự xóa. Mỗi bên báo tiến độ tuyệt đối 0..1 bằng `report()` (chỉ tăng, không lùi): nạp scene 0 → LOAD_SHARE,
## vẽ trước shader phần còn lại. Chạy cả khi game tạm dừng; nuốt mọi phím / chuột lúc đang hiện.
##
##   var ls := LoadingScreen.open(self, 0.3)   # 0 = hiện ngay
##   await ls.wait_opened()
##   ls.report(0.5)
##   ls.release()

const LAYER := 110
const BG_PATH := "res://assets/ui/loading/loading_bg.webp"
const FONT_PATH := "res://assets/fonts/utm_trajan_pro_bold.ttf"
const LEAF_PATH := "res://assets/ui/title_menu/fx_leaf.png"
const MOTE_PATH := "res://assets/ui/title_menu/fx_mote.png"
const TEXT := "ĐANG TẢI..."
## Phần thanh dành cho nạp scene (phần còn lại cho vẽ trước shader)
const LOAD_SHARE := 0.3
const FADE_OUT := 0.3
const BarScript := preload("res://ui/loading/loading_bar.gd")
const TEXT_SHADER := preload("res://ui/loading/loading_text.gdshader")
const FONT_SIZE := 26

signal opened
signal closed

static var _inst: LoadingScreen
## Mốc thời gian lần vào màn gần nhất ([[ms, nhãn], …] – PerfBench in ra để tách thời gian tải); `change_scene` xóa lại
static var trace: Array = []


static func mark(label: String) -> void:
	trace.append([Time.get_ticks_msec(), label])

var _hold := 0
var _target := 0.0
var _shown := 0.0
var _closing := false
var _full_t := 0.0
var _fading := false
var _root: Control
var _bg: TextureRect
var _label: Label
var _bar: Control
var _tween: Tween
var _zoom_t := 0.0


## Màn tải đang hiện (null nếu không có)
static func current() -> LoadingScreen:
	if _inst != null and is_instance_valid(_inst) and not _inst.is_queued_for_deletion():
		return _inst
	return null


static func is_open() -> bool:
	return current() != null


## Mở (hoặc giữ thêm màn đang mở). `fade` giây hiện dần, 0 = hiện ngay (dùng khi màn chơi phía sau chưa được thấy).
static func open(from: Node, fade := 0.3) -> LoadingScreen:
	var ls := current()
	if ls == null:
		ls = LoadingScreen.new()
		ls.name = "LoadingScreen"
		from.get_tree().root.add_child(ls)
		_inst = ls
		ls._root.modulate.a = 0.0
	ls._hold += 1
	ls._show(fade)
	return ls


## Đổi scene có màn tải: hiện màn tải → nạp scene chạy nền (thanh 0 → LOAD_SHARE) → đổi scene → thả.
## Màn mới là Level thì Level giữ màn tải tiếp trong lúc vẽ trước shader.
static func change_scene(tree: SceneTree, path: String) -> void:
	trace.clear()
	mark("bắt đầu")
	var ls := open(tree.root, 0.15)
	await ls.wait_opened()
	mark("màn tải hiện")
	var packed := await ls.load_packed(path, 0.0, LOAD_SHARE)
	mark("nạp scene")
	if packed == null:
		ls.release()
		tree.change_scene_to_file(path)
		return
	if tree.change_scene_to_packed(packed) != OK:
		push_error("LoadingScreen: không đổi được sang %s" % path)
		ls.release()
		return
	mark("tạo node")
	await tree.scene_changed
	mark("vào cây")
	await tree.process_frame   # để Level._warmup (gọi deferred trong _ready) kịp giữ màn tải
	ls.release()


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _ready() -> void:
	get_viewport().size_changed.connect(_layout_fx)
	_layout_fx()


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var black := ColorRect.new()
	black.color = Color(0.03, 0.02, 0.02)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(black)
	_bg = TextureRect.new()
	_bg.name = "Background"
	_bg.texture = load(BG_PATH) as Texture2D
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bg)
	_add_fx()
	# viền tối nhẹ dưới đáy cho chữ / thanh nổi lên
	var shade := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0.05, 0.02, 0.0, 0.5))
	gt.gradient = g
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.anchor_left = 0.0
	shade.anchor_right = 1.0
	shade.anchor_top = 0.74
	shade.anchor_bottom = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	_label = Label.new()
	_label.name = "Percent"
	var ls := LabelSettings.new()
	ls.font = load(FONT_PATH) as Font
	ls.font_size = FONT_SIZE
	ls.font_color = Color(1.0, 0.86, 0.5)
	ls.outline_size = 8
	ls.outline_color = Color(0.22, 0.11, 0.03)
	ls.shadow_size = 6
	ls.shadow_color = Color(0, 0, 0, 0.55)
	ls.shadow_offset = Vector2(1, 3)
	_label.label_settings = ls
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.anchor_left = 0.2
	_label.anchor_right = 0.8
	_label.anchor_top = 0.815
	_label.anchor_bottom = 0.875
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = TEXT_SHADER
	_label.material = sm
	_label.resized.connect(_fit_text_gradient)
	_root.add_child(_label)
	_bar = BarScript.new()
	_bar.name = "Bar"
	_bar.anchor_left = 0.23
	_bar.anchor_right = 0.77
	_bar.anchor_top = 0.885
	_bar.anchor_bottom = 0.95
	_root.add_child(_bar)
	_update_text()


## Dải chuyển sắc của chữ: từ đỉnh chữ hoa tới chân chữ (chữ căn giữa theo chiều dọc của Label)
func _fit_text_gradient() -> void:
	var f := _label.label_settings.font
	var sm := _label.material as ShaderMaterial
	if f == null or sm == null:
		return
	var top := (_label.size.y - f.get_height(FONT_SIZE)) * 0.5
	var base := top + f.get_ascent(FONT_SIZE)
	sm.set_shader_parameter("y_top", base - FONT_SIZE * 0.74)
	sm.set_shader_parameter("y_bottom", base)


func _add_fx() -> void:
	var leaf := load(LEAF_PATH) as Texture2D
	if leaf:
		var p := CPUParticles2D.new()
		p.name = "Leaves"
		p.texture = leaf
		p.amount = 10
		p.lifetime = 9.0
		p.preprocess = 6.0
		p.randomness = 0.35
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.direction = Vector2(1, 0.45)
		p.spread = 22.0
		p.gravity = Vector2(6, 14)
		p.initial_velocity_min = 40.0
		p.initial_velocity_max = 80.0
		p.angular_velocity_min = -75.0
		p.angular_velocity_max = 75.0
		p.angle_max = 360.0
		p.scale_amount_min = 0.35
		p.scale_amount_max = 0.7
		p.color_ramp = _fade_ramp(Color(0.75, 0.95, 0.5))
		_root.add_child(p)
	var mote := load(MOTE_PATH) as Texture2D
	if mote:
		var m := CPUParticles2D.new()
		m.name = "Motes"
		var add := CanvasItemMaterial.new()
		add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		m.material = add
		m.texture = mote
		m.amount = 26
		m.lifetime = 6.5
		m.preprocess = 5.0
		m.randomness = 0.4
		m.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		m.direction = Vector2(0.5, -0.85)
		m.spread = 45.0
		m.gravity = Vector2(4, -5)
		m.initial_velocity_min = 10.0
		m.initial_velocity_max = 26.0
		m.scale_amount_min = 0.15
		m.scale_amount_max = 0.42
		m.color_ramp = _fade_ramp(Color(1.0, 0.85, 0.5))
		_root.add_child(m)


static func _fade_ramp(c: Color) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 0.8, 1.0])
	g.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.9), Color(c, 0.75), Color(c, 0.0)])
	return g


## Đặt vùng lá rơi (góc trên trái – tán cây trong tranh) và bụi sáng (nửa dưới) theo cỡ màn hình
func _layout_fx() -> void:
	var vs := get_viewport().get_visible_rect().size
	var leaves := _root.get_node_or_null("Leaves") as CPUParticles2D
	if leaves:
		leaves.position = Vector2(vs.x * 0.14, vs.y * 0.2)
		leaves.emission_rect_extents = Vector2(vs.x * 0.16, vs.y * 0.18)
	var motes := _root.get_node_or_null("Motes") as CPUParticles2D
	if motes:
		motes.position = Vector2(vs.x * 0.55, vs.y * 0.68)
		motes.emission_rect_extents = Vector2(vs.x * 0.45, vs.y * 0.28)
	if _bg:
		_bg.pivot_offset = vs * 0.5


func _show(fade: float) -> void:
	_closing = false
	_full_t = 0.0
	if _tween and _tween.is_valid():
		_tween.kill()
	_fading = false
	visible = true
	if fade <= 0.0 or _root.modulate.a >= 0.999:
		_root.modulate.a = 1.0
		opened.emit()   # ai đang chờ lần hiện dần bị cắt ngang thì chạy tiếp
		return
	_fading = true
	_tween = create_tween().set_ignore_time_scale(true)
	_tween.tween_property(_root, "modulate:a", 1.0, fade * (1.0 - _root.modulate.a))
	_tween.finished.connect(func() -> void:
		_fading = false
		opened.emit())


## Chờ màn tải hiện hẳn (và đã được vẽ ít nhất một khung) trước khi làm việc nặng
func wait_opened() -> void:
	if _fading:
		await opened
	await get_tree().process_frame
	await get_tree().process_frame


## Báo tiến độ tuyệt đối 0..1 (chỉ tăng)
func report(t: float) -> void:
	_target = maxf(_target, clampf(t, 0.0, 1.0))


## Tiến độ đã báo (để bên sau nối tiếp)
func progress() -> float:
	return _target


func release() -> void:
	_hold = maxi(_hold - 1, 0)
	if _hold == 0:
		_closing = true
		_full_t = 0.0


func hold_count() -> int:
	return _hold


## Nạp scene chạy nền, báo tiến độ trong khoảng lo..hi. Không nạp nền được (`can_load_in_background`) thì nạp liền
## một lần – vẫn đúng, chỉ là thanh nhảy cóc. Lỗi → null.
func load_packed(path: String, lo: float, hi: float) -> PackedScene:
	if ResourceLoader.has_cached(path) or not can_load_in_background(get_tree()):
		var res := load(path) as PackedScene
		report(hi)
		return res
	var err := ResourceLoader.load_threaded_request(path, "PackedScene")
	if err != OK:
		var res := load(path) as PackedScene
		report(hi)
		return res
	var arr := []
	while true:
		var st := ResourceLoader.load_threaded_get_status(path, arr)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if arr.size() > 0:
				report(lerpf(lo, hi, float(arr[0])))
			await get_tree().process_frame
			continue
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			report(hi)
			return ResourceLoader.load_threaded_get(path) as PackedScene
		push_error("LoadingScreen: không nạp được %s (trạng thái %d)" % [path, st])
		return null
	return null


## Nạp chạy nền được không. Bản web không có luồng phụ (preset Web `thread_support` = false): nạp liền – tránh chờ mãi
## một việc không có luồng nào chạy. Autotest (--script) cũng nạp liền để giữ nhịp khung hình cũ mà các test dựa vào
## (headless chạy hết tốc lực: nạp nền ~0,6 s thật = 700–900 khung) – trừ khi SceneTree có meta "loading_test".
static func can_load_in_background(tree: SceneTree) -> bool:
	if OS.has_feature("web") and (OS.has_feature("nothreads") or not OS.has_feature("threads")):
		return false
	return tree.get_script() == null or tree.has_meta("loading_test")


func _process(delta: float) -> void:
	# thời gian khung không theo time_scale (khựng đòn đặt 0,08); khung nghẽn lúc biên dịch shader tính tối đa 0,1 s
	var dt := minf(delta / maxf(Engine.time_scale, 0.001), 0.1)
	if _closing:
		_target = 1.0
	var gap := _target - _shown
	if gap > 0.0:
		var speed := gap * (10.0 if _closing else 3.0) + (1.5 if _closing else 0.08)
		_shown = minf(_shown + speed * dt, _target)
	_zoom_t += dt
	if _bg:
		var z := 1.0 + 0.035 * (0.5 - 0.5 * cos(_zoom_t * TAU / 40.0))
		_bg.scale = Vector2(z, z)
	_update_text()
	if _bar:
		_bar.set("value", _shown)
		_bar.call("advance", dt)
	if _closing and not _fading and _shown >= 0.999:
		_full_t += dt
		if _full_t >= 0.05:
			_close()


func _update_text() -> void:
	if _label:
		_label.text = "%s %d%%" % [TEXT, int(round(_shown * 100.0))]


func _close() -> void:
	_fading = true
	_tween = create_tween().set_ignore_time_scale(true)
	_tween.tween_property(_root, "modulate:a", 0.0, FADE_OUT)
	_tween.finished.connect(func() -> void:
		_fading = false
		if _hold > 0:   # có bên mở lại trong lúc đang mờ đi
			_show(0.0)
			return
		mark("màn tải đóng")
		closed.emit()
		if _inst == self:
			_inst = null
		queue_free())


## Nuốt phím / chuột trong lúc màn tải đang hiện (không bấm nhầm nút menu phía sau, không mở Cài đặt)
func _input(event: InputEvent) -> void:
	if visible and _root.modulate.a > 0.01:
		get_viewport().set_input_as_handled()
