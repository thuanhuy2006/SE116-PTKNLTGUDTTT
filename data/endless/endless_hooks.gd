extends RefCounted

## Điểm hỏi nhanh cho các hook Endless trong script dùng chung (Boss, Trụ Hồi Máu, Cầu Cát…).
## Tra autoload EndlessRunManager qua cây (không dùng định danh toàn cục) để script gọi nó vẫn biên dịch được
## khi chạy test bằng --script. Mọi hàm trả về false / no-op khi không có run Endless đang chạy.


static func manager() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null or ml.root == null:
		return null
	return ml.root.get_node_or_null("EndlessRunManager")


static func is_active() -> bool:
	var erm := manager()
	return erm != null and bool(erm.get("is_active"))


static func has_weapon(weapon: StringName) -> bool:
	var erm := manager()
	return erm != null and bool(erm.get("is_active")) and bool(erm.call("has_weapon", weapon))


## Trong Vô Tận cơ chế Boss không đòi riêng vũ khí nào: Trụ Hồi Máu / Cầu Cát của Pharaoh nhận mọi vũ khí
## (Quạt vẫn nhanh hơn: gió / đòn nặng tính 2). Cốt truyện: chỉ Quạt như gốc.
static func any_weapon() -> bool:
	return is_active()


## Bỏ chữ "Dùng QUẠT …" trong lời nhắc của Pharaoh khi đang chơi Vô Tận.
static func boss_prompt(text: String) -> String:
	if not any_weapon():
		return text
	return text.replace("Dùng QUẠT thổi tan", "Phá").replace("dùng QUẠT thổi tan", "phá") \
		.replace("Dùng QUẠT phản lại", "Đánh bật").replace("Dùng QUẠT phản", "Đánh bật") \
		.replace("Dùng QUẠT", "Đánh").replace("QUẠT", "vũ khí")
