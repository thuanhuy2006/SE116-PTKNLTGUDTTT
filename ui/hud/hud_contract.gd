class_name HudContract
extends RefCounted

## Bảng hợp đồng nguồn → setter của HUD (plan §"HudContract"; ADR 0002: không EventBus toàn cục).
## Một "nguồn" là bất kỳ Object nào khai báo một phần signal chuẩn dưới đây; không import,
## không kế thừa, không đoán kiểu. bind() nối phần khai báo ĐÚNG arity vào setter tương ứng
## của HUD; thiếu signal hoặc sai số tham số thì bỏ qua im lặng, không lỗi.
## Nối lại cùng nguồn không nhân đôi (is_connected); không có unbind trong giao này —
## máy chủ có thể source.disconnect(...) trực tiếp (TODO ghi nhận việc xem lại).

const SOURCE_SIGNALS := {
	&"player_health_changed": { "method": &"set_player_health", "args": 2 },
	&"ultimate_charge_changed": { "method": &"set_ultimate_charge", "args": 2 },
	&"weapon_resource_changed": { "method": &"set_weapon_resource", "args": 2 },
	&"active_weapon_changed": { "method": &"set_active_weapon", "args": 1 },
	&"day_phase_changed": { "method": &"set_day_phase", "args": 1 },
	&"boss_health_changed": { "method": &"set_boss_health", "args": 2 },
	&"boss_active_changed": { "method": &"set_boss_active", "args": 1 },
}


## Nối mọi signal có sẵn của `source` vào setter tương ứng của `hud`; trả về số đã nối.
static func bind(hud: Node, source: Object) -> int:
	var count := 0
	for signal_name: StringName in SOURCE_SIGNALS:
		var info: Dictionary = SOURCE_SIGNALS[signal_name]
		if not source.has_signal(signal_name):
			continue
		if not _arity_matches(source, signal_name, int(info["args"])):
			continue
		var callable := Callable(hud, info["method"])
		if source.is_connected(signal_name, callable):
			continue
		source.connect(signal_name, callable)
		count += 1
	return count


## Arity kiểm qua get_signal_list: signal khai báo phải có đúng số tham số kỳ vọng.
static func _arity_matches(source: Object, signal_name: StringName, expected: int) -> bool:
	for sig in source.get_signal_list():
		if sig["name"] == String(signal_name):
			return (sig["args"] as Array).size() == expected
	return false
