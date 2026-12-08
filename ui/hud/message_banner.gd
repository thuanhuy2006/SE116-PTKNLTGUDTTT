@tool
class_name MessageBanner
extends Label

## Notification (GLOSSARY): thẻ thông báo ngắn (nền kem bo tròn, chữ sẫm – cùng kiểu khung thoại) phía trên giữa
## màn hình dưới cụm HUD, tự mờ dần sau một khoảng giữ. Xếp hàng / chống chồng chéo: hud_host._queue_notice.
## Parity HUD legacy: giữ alpha đầy trong `duration - 0.4` s rồi mờ về 0 trong
## 0,4 s cuối (legacy đếm ngược `_msg_left` mỗi khung với `alpha = clampf(_msg_left / 0.4)`;
## bản này gói cùng chuỗi vào Tween, không `_process`). Gọi lại giữa chừng: kill tween đang
## chạy, thay text, tính lại toàn bộ timeline. THỤ ĐỘNG tuyệt đối: không group, không autoload,
## không input, không phát signal, không connect — chỉ chạy khi GameHud gọi set_message().

var _tween: Tween


## Đặt text và khởi động chuỗi giữ → mờ. Duration ≤ 0.4 s bỏ qua pha giữ; alpha khởi điểm
## `minf(1.0, duration / 0.4)` sao cho tổng thời gian hiển thị đúng `duration` (parity legacy:
## banner ngắn bắt đầu dưới alpha đầy thay vì chớp đầy rồi tắt ngay).
func set_message(text: String, duration: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	self.text = text
	modulate.a = minf(1.0, duration / 0.4)
	_tween = create_tween()
	_tween.tween_interval(maxf(0.0, duration - 0.4))
	_tween.tween_property(self, "modulate:a", 0.0, minf(duration, 0.4))
