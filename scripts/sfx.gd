class_name Sfx
extends RefCounted

## Cổng gọi nhanh phát SFX tới autoload `AudioManager` mà không tham chiếu tĩnh tới autoload
## (giữ các test chạy bằng `--script` biên dịch được bình thường và không phát âm trong Editor `@tool`).


static func _mgr() -> Node:
	if Engine.is_editor_hint():
		return null
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null or ml.root == null:
		return null
	return ml.root.get_node_or_null("AudioManager")


static func play(id: StringName, volume_db: float = 0.0, pitch_jitter: float = 0.06, pitch_base: float = 1.0) -> void:
	var m := _mgr()
	if m != null and m.has_method("play_sfx"):
		m.call("play_sfx", id, volume_db, pitch_jitter, pitch_base)


static func play_3d(id: StringName, pos: Vector3, volume_db: float = 0.0, pitch_jitter: float = 0.08, pitch_base: float = 1.0) -> void:
	var m := _mgr()
	if m != null and m.has_method("play_sfx_3d"):
		m.call("play_sfx_3d", id, pos, volume_db, pitch_jitter, pitch_base)


static func start_loop(id: StringName, volume_db: float = -3.0, pitch: float = 1.0) -> void:
	var m := _mgr()
	if m != null and m.has_method("start_loop"):
		m.call("start_loop", id, volume_db, pitch)


static func stop_loop(id: StringName, fade: float = 0.0) -> void:
	var m := _mgr()
	if m != null and m.has_method("stop_loop"):
		m.call("stop_loop", id, fade)
