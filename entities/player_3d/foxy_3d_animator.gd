class_name Foxy3DAnimator
extends Node

## Lớp trung gian giữa state và AnimationPlayer của model đã import (Foxy.glb).
## State chỉ gọi tên logic (`idle`, `run`, `attack_1`...); bảng `clips` ánh xạ sang tên clip thật.
## Đổi model / tên clip thì chỉ sửa bảng này, không phải sửa state.
## Không phát lại clip đang phát (trừ khi `restart = true`), nên gọi `play()` mỗi frame cũng an toàn.

## Phát khi một clip không lặp chạy hết (tên logic)
signal finished(logical_name: StringName)

const DEFAULT_EXTRA_LIBRARY_PATH := "res://entities/player_3d/foxy_extra_anims.tres"

## AnimationPlayer nằm trong model đã import
@export var animation_player_path: NodePath = ^"../VisualRoot/Model/AnimationPlayer"
## Tên logic → tên clip thật trong Foxy.glb (đã kiểm tra danh sách clip của file)
@export var clips: Dictionary[StringName, StringName] = {
	&"idle": &"Idle",
	&"run": &"Run",
	&"jump": &"Jump",
	&"fall": &"Fall",
	&"dash": &"Dash",
	&"attack_dash": &"Attack_Dash",
	&"hold": &"Hold",
	&"knockup": &"Knockup",
	&"block": &"Block",
	&"attack_1": &"Attack_sword1",
	&"attack_2": &"Attack_sword2",
	&"attack_3": &"Attack_sword3",
	&"skill_e": &"Skill_e_sword1",
	&"skill_e_1": &"Skill_e_sword1",
	&"skill_e_2": &"Skill_e_sword2",
	&"hurt": &"Hurt",
	&"dead": &"Dead",
}
## Clip cần lặp. Foxy.glb xuất mọi clip ở chế độ không lặp nên bật lặp lúc chạy.
@export var looping: Array[StringName] = [&"idle", &"run", &"gun_run_shoot"]
## Bảng ghi đè clip theo từng loại vũ khí (ví dụ &"Hammer", &"Fan").
## Chỉ cần khai báo các clip muốn khác; clip nào không có trong bảng sẽ tự động dùng clip chung trong `clips`.
@export var weapon_overrides: Dictionary[StringName, Dictionary] = {
	&"Hammer": {
		&"idle": &"Idle_hammer",
		&"run": &"Run_hammer",
		&"jump": &"Jump_hammer",
		&"fall": &"Fall_hammer",
		&"dash": &"Dash_hammer",
		&"attack_dash": &"Hammer_dash",
		&"hold": &"Hold_hammer",
		&"knockup": &"Knockup_hammer",
		&"hurt": &"Hurt_hammer",
		&"skill_e": &"Skill_e_hammer",
		&"attack_1": &"Attack_hammer1",
		&"attack_2": &"Attack_hammer2",
	},
	&"Fan": {
		&"idle": &"Idle_fan",
		&"run": &"Run_fan",
		&"jump": &"Jump_fan",
		&"fall": &"Fall_fan",
		&"dash": &"Dash_fan",
		&"hold": &"Hold_fan",
		&"knockup": &"Knockup_fan",
		&"hurt": &"Hurt_fan",
		&"skill_e": &"Skill_e_fan",
		&"attack_1": &"Attack_fan1",
		&"attack_2": &"Attack_fan2",
		&"attack_3": &"Attack_fan3",
	},
	&"Gun": {
		&"idle": &"Idle_gun",
		&"run": &"Run_gun",
		&"jump": &"Jump_gun",
		&"fall": &"Fall_gun",
		&"dash": &"Dash_gun",
		&"attack_dash": &"Gun_dash",
		&"hold": &"Hold_gun",
		&"knockup": &"Knockup_gun",
		&"hurt": &"Hurt_gun",
		&"attack_1": &"Attack_gun1",
		&"attack_2": &"Attack_gun2",
		&"attack_3": &"Attack_gun3",
		&"gun_shoot": &"Idle_Gun_Atk",
		&"gun_run_shoot": &"Run_Gun_Atk",
		&"gun_reload": &"Gun_Reload",
	},
}
## Thư viện animation bổ sung cho vũ khí (nếu có thư viện rời)
@export var extra_libraries: Array[AnimationLibrary] = []
## Thời gian trộn mặc định khi chuyển clip (giây)
@export var default_blend: float = 0.12

var anim_player: AnimationPlayer
## Tên logic của clip đang phát
var current: StringName = &""
## Tên vũ khí hiện tại để tra cứu ghi đè clip
var current_weapon: StringName = &""
var _current_speed: float = 1.0
var _hold_end: bool = false
var _holding_end_pose: bool = false


func _ready() -> void:
	anim_player = get_node_or_null(animation_player_path) as AnimationPlayer
	if anim_player == null:
		push_error("Foxy3DAnimator: không tìm thấy AnimationPlayer tại %s" % animation_player_path)
		return

	if ResourceLoader.exists(DEFAULT_EXTRA_LIBRARY_PATH):
		var default_extra := load(DEFAULT_EXTRA_LIBRARY_PATH) as AnimationLibrary
		if default_extra != null:
			_register_library(default_extra)

	for lib: AnimationLibrary in extra_libraries:
		_register_library(lib)

	_build_procedural_gun_clips()

	for logical: StringName in clips:
		if not has_clip(logical):
			push_warning("Foxy3DAnimator: model thiếu clip '%s' (dùng cho '%s')" % [get_clip_name(logical), logical])
	
	# Bật lặp cho các clip cần lặp (cả clip mặc định lẫn clip của từng loại vũ khí)
	for logical: StringName in looping:
		if clips.has(logical) and anim_player.has_animation(clips[logical]):
			anim_player.get_animation(clips[logical]).loop_mode = Animation.LOOP_LINEAR
		for weapon in weapon_overrides:
			var ov: Dictionary = weapon_overrides[weapon]
			if ov.has(logical) and anim_player.has_animation(ov[logical]):
				anim_player.get_animation(ov[logical]).loop_mode = Animation.LOOP_LINEAR
	anim_player.animation_finished.connect(_on_animation_finished)


func _register_library(lib: AnimationLibrary) -> void:
	if anim_player == null or lib == null:
		return
	var default_lib := anim_player.get_animation_library(&"")
	if default_lib == null:
		return
	for anim_name: StringName in lib.get_animation_list():
		if not default_lib.has_animation(anim_name):
			default_lib.add_animation(anim_name, lib.get_animation(anim_name))


## Lấy tên clip thật trong AnimationPlayer tương ứng với tên logic và vũ khí hiện tại
func get_clip_name(logical: StringName) -> StringName:
	if not current_weapon.is_empty() and weapon_overrides.has(current_weapon):
		var ov: Dictionary = weapon_overrides[current_weapon]
		if ov.has(logical):
			return ov[logical]
	if clips.has(logical):
		return clips[logical]
	return &""


func has_clip(logical: StringName) -> bool:
	var clip_name := get_clip_name(logical)
	return anim_player != null and not clip_name.is_empty() and anim_player.has_animation(clip_name)


## Đổi vũ khí hiện tại. Nếu đang ở clip lặp (như idle / run), chuyển mượt sang clip tương ứng của vũ khí mới.
func set_weapon(weapon_name: StringName) -> void:
	if current_weapon == weapon_name:
		return
	current_weapon = weapon_name
	if not current.is_empty() and has_clip(current):
		var new_clip := get_clip_name(current)
		if anim_player != null and anim_player.current_animation != new_clip:
			if _holding_end_pose and anim_player.has_animation(new_clip):
				var last_t := maxf(anim_player.get_animation(new_clip).length - 0.001, 0.0)
				anim_player.play(new_clip, 0.0, 0.0)
				anim_player.seek(last_t, true)
			else:
				anim_player.play(new_clip, default_blend, _current_speed)


## Phát clip theo tên logic. `blend < 0` = dùng `default_blend`.
## `hold_end = true`: chạy hết clip rồi giữ nguyên tư thế frame cuối thay vì ngắt `current_animation`.
## Trả về false nếu model không có clip đó.
func play(logical: StringName, blend: float = -1.0, speed: float = 1.0, restart: bool = false, hold_end: bool = false) -> bool:
	if not has_clip(logical):
		return false
	var clip_name: StringName = get_clip_name(logical)
	if logical == current and not restart and anim_player.current_animation == clip_name:
		_hold_end = hold_end
		if not _holding_end_pose and not is_equal_approx(_current_speed, speed):
			_current_speed = speed
			var b_upd := default_blend if blend < 0.0 else blend
			anim_player.play(clip_name, b_upd, speed)
		return true
	current = logical
	_current_speed = speed
	_hold_end = hold_end
	_holding_end_pose = false
	var b := default_blend if blend < 0.0 else blend
	anim_player.play(clip_name, b, speed)
	# Phát lại cùng clip: tua về đầu thay vì stop() (stop() đưa model về tư thế mặc định 1 khung → giật)
	if restart:
		anim_player.seek(0.0, true)
	return true


## Phát nhanh toàn bộ clip trong `reach_duration` giây rồi giữ nguyên tư thế frame cuối (dùng cho dash / jump / fall).
func play_quick_hold(logical: StringName, reach_duration: float, blend: float = -1.0, restart: bool = true) -> bool:
	var dur := maxf(reach_duration, 0.01)
	var clip_len := get_length(logical, 0.5)
	var speed := clip_len / dur
	var b := default_blend if blend < 0.0 else blend
	b = minf(b, dur * 0.4)
	return play(logical, b, speed, restart, true)


## Phát clip từ mốc `from_ratio` (0..1 của độ dài clip) – dùng để bỏ đoạn đứng yên đầu clip.
## Luôn phát lại (kể cả khi đang phát đúng clip này).
func play_from(logical: StringName, from_ratio: float, blend: float = -1.0, speed: float = 1.0) -> bool:
	if not play(logical, blend, speed, true):
		return false
	var clip_name := get_clip_name(logical)
	anim_player.seek(anim_player.get_animation(clip_name).length * clampf(from_ratio, 0.0, 1.0), true)
	return true


## Độ dài clip (giây, ở tốc độ 1). Không có clip thì trả về `fallback`.
func get_length(logical: StringName, fallback: float = 0.5) -> float:
	if not has_clip(logical):
		return fallback
	var clip_name := get_clip_name(logical)
	return anim_player.get_animation(clip_name).length


func _on_animation_finished(clip_name: StringName) -> void:
	var logical := _find_logical_for_clip(clip_name)
	if logical == &"":
		return
	if _hold_end and logical == current and anim_player != null and anim_player.has_animation(clip_name):
		_holding_end_pose = true
		_current_speed = 0.0
		var last_t := maxf(anim_player.get_animation(clip_name).length - 0.001, 0.0)
		anim_player.play(clip_name, 0.0, 0.0)
		anim_player.seek(last_t, true)
	finished.emit(logical)


func _find_logical_for_clip(clip_name: StringName) -> StringName:
	if not current_weapon.is_empty() and weapon_overrides.has(current_weapon):
		var ov: Dictionary = weapon_overrides[current_weapon]
		for logical: StringName in ov:
			if ov[logical] == clip_name:
				return logical
	for logical: StringName in clips:
		if clips[logical] == clip_name:
			return logical
	return &""


func _build_procedural_gun_clips() -> void:
	if anim_player == null:
		return
	var default_lib := anim_player.get_animation_library(&"")
	if default_lib == null:
		return
	if not anim_player.has_animation(&"Run_gun") or not anim_player.has_animation(&"Hold_gun"):
		return
	var run_anim := anim_player.get_animation(&"Run_gun")
	var hold_anim := anim_player.get_animation(&"Hold_gun")
	var idle_anim := anim_player.get_animation(&"Idle_gun") if anim_player.has_animation(&"Idle_gun") else hold_anim
	var aim_t := maxf(hold_anim.length - 0.01, 0.0)

	var upper_bones: Dictionary = {
		"Body": true,
		"head": true,
		"ear.l": true,
		"ear.r": true,
		"shoulder.l": true,
		"upperarm.l": true,
		"forearm.l": true,
		"shoulder.r": true,
		"upperarm.r": true,
		"forearm.r": true,
		"WeaponHolder": true,
	}

	var extract_pose := func(anim: Animation, t: float) -> Dictionary:
		var pos_map: Dictionary = {}
		var rot_map: Dictionary = {}
		for idx in range(anim.get_track_count()):
			var path_str := String(anim.track_get_path(idx))
			var colon := path_str.find(":")
			if colon < 0:
				continue
			var bone := path_str.substr(colon + 1)
			var ttype := anim.track_get_type(idx)
			if ttype == Animation.TYPE_POSITION_3D:
				pos_map[bone] = anim.position_track_interpolate(idx, t)
			elif ttype == Animation.TYPE_ROTATION_3D:
				rot_map[bone] = anim.rotation_track_interpolate(idx, t)
		return {"pos": pos_map, "rot": rot_map, "bones": pos_map.keys()}

	var aim_pose: Dictionary = extract_pose.call(hold_anim, aim_t)
	var idle_pose: Dictionary = extract_pose.call(idle_anim, 0.0)

	# Thu thập toàn bộ danh sách xương từ Run_gun & Hold_gun
	var all_bones: Array[String] = []
	for anim_src in [run_anim, hold_anim]:
		for idx in range(anim_src.get_track_count()):
			var p := String(anim_src.track_get_path(idx))
			var c := p.find(":")
			if c >= 0:
				var b := p.substr(c + 1)
				if not all_bones.has(b):
					all_bones.append(b)

	var make_rot := func(deg: Vector3) -> Quaternion:
		return Quaternion.from_euler(Vector3(deg_to_rad(deg.x), deg_to_rad(deg.y), deg_to_rad(deg.z)))

	# 1) Shoot_gun: đứng vững nhắm thẳng mục tiêu + giật nhẹ khi bắn
	if not default_lib.has_animation(&"Shoot_gun"):
		var shoot := Animation.new()
		shoot.length = 0.22
		var key_times := [0.0, 0.04, 0.13, 0.22]
		for bone: String in all_bones:
			var tpath := NodePath("Armature/Skeleton3D:%s" % bone)
			var base_pos: Vector3 = aim_pose["pos"].get(bone, idle_pose["pos"].get(bone, Vector3.ZERO))
			var base_rot: Quaternion = aim_pose["rot"].get(bone, idle_pose["rot"].get(bone, Quaternion.IDENTITY))
			if not upper_bones.has(bone):
				base_pos = idle_pose["pos"].get(bone, base_pos)
				base_rot = idle_pose["rot"].get(bone, base_rot)

			var p_idx := shoot.add_track(Animation.TYPE_POSITION_3D)
			shoot.track_set_path(p_idx, tpath)
			shoot.position_track_insert_key(p_idx, 0.0, base_pos)
			if bone == "WeaponHolder":
				shoot.position_track_insert_key(p_idx, 0.04, base_pos + Vector3(0.0, 0.02, -0.04))
				shoot.position_track_insert_key(p_idx, 0.22, base_pos)

			var r_idx := shoot.add_track(Animation.TYPE_ROTATION_3D)
			shoot.track_set_path(r_idx, tpath)
			for kt in key_times:
				var q := base_rot
				if is_equal_approx(kt, 0.04):
					if bone == "shoulder.r":
						q = base_rot * make_rot.call(Vector3(-8.5, 0.0, 4.0))
					elif bone == "forearm.r":
						q = base_rot * make_rot.call(Vector3(-6.0, 0.0, 0.0))
					elif bone == "WeaponHolder":
						q = base_rot * make_rot.call(Vector3(-10.0, 0.0, 0.0))
					elif bone == "Body":
						q = base_rot * make_rot.call(Vector3(-3.5, 0.0, 0.0))
				shoot.rotation_track_insert_key(r_idx, kt, q)
		default_lib.add_animation(&"Shoot_gun", shoot)

	# 2) Run_shoot_gun: chân chạy bước đều theo Run_gun + thân trên giữ súng hướng thẳng về phía trước
	if not default_lib.has_animation(&"Run_shoot_gun"):
		var run_shoot := Animation.new()
		run_shoot.length = run_anim.length
		run_shoot.loop_mode = Animation.LOOP_LINEAR
		var steps := 24
		for bone: String in all_bones:
			var tpath := NodePath("Armature/Skeleton3D:%s" % bone)
			var p_idx := run_shoot.add_track(Animation.TYPE_POSITION_3D)
			run_shoot.track_set_path(p_idx, tpath)
			var r_idx := run_shoot.add_track(Animation.TYPE_ROTATION_3D)
			run_shoot.track_set_path(r_idx, tpath)

			for s in range(steps + 1):
				var frac := float(s) / float(steps)
				var sample_t := frac * run_anim.length
				if s == steps:
					sample_t = 0.0
				var rp: Dictionary = extract_pose.call(run_anim, sample_t)
				var pos: Vector3 = rp["pos"].get(bone, Vector3.ZERO)
				var rot: Quaternion = rp["rot"].get(bone, Quaternion.IDENTITY)
				if upper_bones.has(bone):
					var aim_pos: Vector3 = aim_pose["pos"].get(bone, pos)
					var aim_rot: Quaternion = aim_pose["rot"].get(bone, rot)
					if bone == "Body":
						# Giữ nhịp nhún Y từ bước chạy, còn hướng thân xoay nhắm mục tiêu
						pos = Vector3(aim_pos.x, pos.y, aim_pos.z)
						rot = aim_rot * make_rot.call(Vector3(3.0 * sin(frac * TAU * 2.0), 0.0, 0.0))
					else:
						pos = aim_pos
						rot = aim_rot
						if bone == "shoulder.r":
							rot = aim_rot * make_rot.call(Vector3(2.0 * sin(frac * TAU * 4.0), 0.0, 0.0))
				run_shoot.position_track_insert_key(p_idx, frac * run_anim.length, pos)
				run_shoot.rotation_track_insert_key(r_idx, frac * run_anim.length, rot)
		default_lib.add_animation(&"Run_shoot_gun", run_shoot)

	# 3) Reload_gun: động tác thay băng đạn đơn giản khi hết 20 viên (~0.85s)
	if not default_lib.has_animation(&"Reload_gun"):
		var reload := Animation.new()
		reload.length = 0.85
		var r_times := [0.0, 0.18, 0.44, 0.66, 0.85]
		for bone: String in all_bones:
			var tpath := NodePath("Armature/Skeleton3D:%s" % bone)
			var base_pos: Vector3 = aim_pose["pos"].get(bone, idle_pose["pos"].get(bone, Vector3.ZERO))
			var base_rot: Quaternion = aim_pose["rot"].get(bone, idle_pose["rot"].get(bone, Quaternion.IDENTITY))
			if not upper_bones.has(bone):
				base_pos = idle_pose["pos"].get(bone, base_pos)
				base_rot = idle_pose["rot"].get(bone, base_rot)

			var p_idx := reload.add_track(Animation.TYPE_POSITION_3D)
			reload.track_set_path(p_idx, tpath)
			reload.position_track_insert_key(p_idx, 0.0, base_pos)
			reload.position_track_insert_key(p_idx, 0.85, base_pos)

			var r_idx := reload.add_track(Animation.TYPE_ROTATION_3D)
			reload.track_set_path(r_idx, tpath)
			for i in range(r_times.size()):
				var kt: float = r_times[i]
				var q := base_rot
				if i == 1:
					if bone == "Body":
						q = base_rot * make_rot.call(Vector3(7.0, -10.0, 0.0))
					elif bone == "head":
						q = base_rot * make_rot.call(Vector3(12.0, 8.0, 0.0))
					elif bone == "shoulder.r":
						q = base_rot * make_rot.call(Vector3(14.0, -18.0, -10.0))
					elif bone == "WeaponHolder":
						q = base_rot * make_rot.call(Vector3(24.0, 12.0, 22.0))
					elif bone == "shoulder.l":
						q = base_rot * make_rot.call(Vector3(18.0, -15.0, -25.0))
					elif bone == "forearm.l":
						q = base_rot * make_rot.call(Vector3(-35.0, 0.0, 0.0))
				elif i == 2:
					if bone == "Body":
						q = base_rot * make_rot.call(Vector3(5.0, -6.0, 0.0))
					elif bone == "head":
						q = base_rot * make_rot.call(Vector3(10.0, 5.0, 0.0))
					elif bone == "shoulder.r":
						q = base_rot * make_rot.call(Vector3(10.0, -12.0, -5.0))
					elif bone == "WeaponHolder":
						q = base_rot * make_rot.call(Vector3(14.0, 8.0, 16.0))
					elif bone == "shoulder.l":
						q = base_rot * make_rot.call(Vector3(-24.0, 32.0, 18.0))
					elif bone == "forearm.l":
						q = base_rot * make_rot.call(Vector3(-52.0, 10.0, 0.0))
				elif i == 3:
					if bone == "shoulder.r":
						q = base_rot * make_rot.call(Vector3(-5.0, 0.0, 0.0))
					elif bone == "WeaponHolder":
						q = base_rot * make_rot.call(Vector3(-8.0, 0.0, 0.0))
					elif bone == "shoulder.l":
						q = base_rot * make_rot.call(Vector3(-8.0, 10.0, 6.0))
				reload.rotation_track_insert_key(r_idx, kt, q)
		default_lib.add_animation(&"Reload_gun", reload)
