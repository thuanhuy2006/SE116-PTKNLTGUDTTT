@tool
class_name MenuNotice
extends Label

## Thông báo ngắn trên menu: giữ alpha đầy trong `seconds - 0.4` giây rồi mờ dần trong
## 0,4 giây cuối, cùng chuỗi tween với ui/hud/message_banner.gd (không `_process`).
## Gọi lại giữa chừng: kill tween đang chạy, thay text, tính lại toàn bộ timeline.
## THỤ ĐỘNG: không autoload, không input, không connect, không phát signal;
## host gọi set_message().

var _tween: Tween


## Đặt text và chạy chuỗi giữ → mờ. `seconds <= 0.4` bỏ pha giữ, alpha khởi điểm
## `minf(1.0, seconds / 0.4)` để tổng thời gian hiển thị đúng `seconds`.
func set_message(text: String, seconds: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	self.text = text
	modulate.a = minf(1.0, seconds / 0.4)
	_tween = create_tween()
	_tween.tween_interval(maxf(0.0, seconds - 0.4))
	_tween.tween_property(self, "modulate:a", 0.0, minf(seconds, 0.4))
