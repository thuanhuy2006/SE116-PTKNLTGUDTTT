class_name SquirrelRescue
extends SquirrelThief

## Sóc bị quái vây – lần gặp thứ hai (sau sóc trộm nụ hoa ở bãi hoa ong). Không đuổi bắt, không chém được.
## - Hiện khi lần trước (`requires`) đã xong. Ngồi co rúm ở `route[0]`, run lẩy bẩy, chốc chốc giật nảy như bị đánh
##   ("Cứu!", "Á!") – quái trong `guards` đứng vây quanh.
## - Hạ hết `guards` → sóc cảm ơn, chạy theo `route` (route[0] → … → điểm cuối sát cổng) rồi gặm cổng `gnaw_time` giây
##   → `is_on = true` (nguồn cho RootGate: bụi gai chìm) → sóc chui qua cổng, biến mất.
## - Mũi tên mép màn hình chỉ hướng sóc khi đang dẫn đường.

## Quái vây sóc – hạ hết thì sóc được cứu
@export var guards: Array[NodePath] = []
@export var gnaw_time := 1.6
@export_multiline var rescue_text := "Sóc bị bầy quái vây đánh! Hạ hết chúng để cứu nó."
@export_multiline var freed_text := "Sóc được cứu – nó chạy về phía hang đông, bám theo!"
@export_multiline var open_text := "Sóc gặm đứt bụi gai cửa hang – lối vào mở!"

## Nguồn cho RootGate
var is_on := false
var _phase := 0   # 0 ẩn · 1 bị vây · 2 cảm ơn · 3 dẫn đường · 4 gặm cổng · 5 xong
var _flinch_t := 0.0
var _seen := false


func is_hittable() -> bool:
	return false


func on_tail_hit(_from_pos: Vector3, _from_echo: bool) -> void:
	if visible and _phase == 1:
		_say_text("Không phải tớ!")


func is_finished() -> bool:
	return _phase == 5


func _restore_cleared_state() -> void:
	is_on = true
	_phase = 5
	visible = false
	_area.monitorable = false
	if _arrow:
		_arrow.visible = false
	finished.emit.call_deferred()


func _process(delta: float) -> void:
	_state_t += delta
	if _player == null or not is_instance_valid(_player):
		var ps := get_tree().get_nodes_in_group("player")
		_player = ps[0] if ps.size() > 0 else null
	var pd := _player_dist()
	match _phase:
		0:
			if (_req == null or bool(_req.call("is_finished"))) and route.size() >= 2:
				visible = true
				global_position = route[0]
				_amber_gem.visible = false
				_phase = 1
				_state_t = 0.0
		1:
			_cower(delta)
			if not _seen and pd < 14.0:
				_seen = true
				get_tree().call_group("hud", "flash_message", rescue_text, 3.0)
			if _guards_cleared():
				_phase = 2
				_state_t = 0.0
				_body.rotation.z = 0.0
				Sfx.play_3d(&"pickup_heal", global_position, -0.5, 0.04, 1.15)
				_say_text("Cảm ơn! Theo tớ!")
				get_tree().call_group("hud", "flash_message", freed_text, 2.5)
		2:
			_taunt_anim(delta)
			if _state_t >= 1.4:
				_phase = 3
				_idx = 0
				_lead_next()
		3:
			# Dẫn đường: Foxy xa > 12 m thì đứng chờ
			if pd > 12.0 and _seg_t < 1.0:
				_idle_anim(delta)
			else:
				_advance(delta, run_speed * 0.8)
				_run_anim(delta)
			if _seg_t >= 1.0:
				if _idx >= route.size() - 1:
					_phase = 4
					_state_t = 0.0
					_say_text("Rắc rắc…")
				else:
					_lead_next()
		4:
			_gnaw(delta)
			if _state_t >= gnaw_time:
				is_on = true
				SaveManager.mark_cleared(self)
				Sfx.play_3d(&"object_cut", global_position, -0.5, 0.06, 1.10)
				Sfx.play_3d(&"checkpoint", global_position, -1.0, 0.03, 1.12)
				get_tree().call_group("hud", "flash_message", open_text, 2.5)
				_say_text("Xong rồi!")
				_phase = 5
				_state_t = 0.0
				var t := create_tween()
				t.tween_interval(1.2)
				t.tween_property(self, "scale", Vector3.ONE * 0.01, 0.4)
				t.tween_callback(func() -> void:
					visible = false
					finished.emit())
		5:
			pass
	_update_arrow_rescue()


func _lead_next() -> void:
	_begin_segment(global_position, route[_idx + 1])
	_idx += 1


func _guards_cleared() -> bool:
	for p in guards:
		var e := get_node_or_null(p)
		if e != null and is_instance_valid(e) and not (e.has_method("is_dead") and e.call("is_dead")):
			return false
	return true


## Co rúm run rẩy, thỉnh thoảng giật nảy như bị quái đánh
func _cower(delta: float) -> void:
	_body.position.y = -0.08 + absf(sin(_state_t * 30.0)) * 0.02
	_body.rotation.z = sin(_state_t * 40.0) * 0.05
	_tail.rotation.z = lerpf(_tail.rotation.z, 0.5, 4.0 * delta)
	_flinch_t -= delta
	if _flinch_t <= 0.0:
		_flinch_t = randf_range(1.4, 2.4)
		_say_text(["Cứu!", "Á!", "Cứu với!", "Chít!"][randi() % 4])
		var tw := create_tween()
		tw.tween_property(_vis, "position:y", 0.35, 0.08)
		tw.tween_property(_vis, "position:y", 0.0, 0.18)
	# Quay mặt về phía Foxy khi Foxy tới gần
	if _player and _player_dist() < 10.0:
		var d := _player.global_position - global_position
		_vis.rotation.y = lerp_angle(_vis.rotation.y, atan2(d.x, d.z), 4.0 * delta)


func _gnaw(_delta: float) -> void:
	_body.position.y = absf(sin(_state_t * 22.0)) * 0.06
	_body.rotation.x = 0.25 + sin(_state_t * 22.0) * 0.08
	_tail.rotation.z = sin(_state_t * 10.0) * 0.3


func _update_arrow_rescue() -> void:
	var leading := visible and _phase in [2, 3, 4]
	if not leading:
		_arrow.visible = false
		return
	# Dùng lại mũi tên của SquirrelThief (chỉ hiện khi sóc ra khỏi khung hình)
	var saved := state
	state = State.RUN
	_update_arrow()
	state = saved
