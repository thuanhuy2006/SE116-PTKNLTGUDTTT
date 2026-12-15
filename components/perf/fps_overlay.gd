class_name FpsOverlay
extends CanvasLayer

## Ô hiện FPS góc trên-giữa để đọc số trên máy thật (PROCESS.md A5). Bật bằng `?fps=1` trên URL bản web hoặc tham số
## dòng lệnh `-- fps`; GameManager thêm vào /root lúc khởi động. Hiện: FPS trung bình 0,5 s, khung chậm nhất (ms),
## số draw call, độ phân giải render 3D, bộ nhớ video (MB). Không nhận chuột / chạm.

const UPDATE := 0.5

var _label: Label
var _acc := 0.0
var _frames := 0
var _worst := 0.0
var _last := 0


static func wanted() -> bool:
	if OS.get_cmdline_user_args().has("fps"):
		return true
	if OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('fps') || ''", true)
		return str(v) == "1"
	return false


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.anchor_left = 0.5
	_label.anchor_right = 0.5
	_label.offset_left = -330
	_label.offset_right = 330
	_label.offset_top = 4
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(0.75, 1.0, 0.6))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("outline_size", 5)
	add_child(_label)


func _process(_delta: float) -> void:
	# Đồng hồ thật. KHÔNG tính từ delta / time_scale: khựng đòn đặt time_scale 0,035–0,1 ở bước vật lý, lúc delta của khung đó
	# đã tính xong → một khung 33 ms bị chia thành 400–900 ms, ô này từng báo 1–13 FPS mỗi lần trúng đòn dù game chạy 30.
	var now := Time.get_ticks_usec()
	var dt := (now - _last) / 1e6 if _last > 0 else 0.0
	_last = now
	_acc += dt
	_frames += 1
	_worst = maxf(_worst, dt)
	if _acc < UPDATE:
		return
	var fps := _frames / _acc
	# độ phân giải 3D THẬT = pixel cửa sổ × tỉ lệ render (không phải canvas 648 dòng)
	var root := get_tree().root
	var res := Vector2(root.size) * root.scaling_3d_scale
	var draws := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var vram := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var proc := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var phys := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_label.text = "%d FPS · chậm nhất %.0f ms · script %.0f ms · vật lý %.0f ms · %d draw · 3D %dx%d · VRAM %.0f MB" % [
		roundi(fps), _worst * 1000.0, proc, phys, int(draws), int(res.x), int(res.y), vram]
	_acc = 0.0
	_frames = 0
	_worst = 0.0
