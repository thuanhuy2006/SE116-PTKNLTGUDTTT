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
@export var looping: Array[StringName] = [&"idle", &"run"]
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
			anim_player.play(new_clip, default_blend, _current_speed)


## Phát clip theo tên logic. `blend < 0` = dùng `default_blend`.
## Trả về false nếu model không có clip đó.
func play(logical: StringName, blend: float = -1.0, speed: float = 1.0, restart: bool = false) -> bool:
	if not has_clip(logical):
		return false
	var clip_name: StringName = get_clip_name(logical)
	if logical == current and not restart and anim_player.current_animation == clip_name:
		return true
	current = logical
	_current_speed = speed
	var b := default_blend if blend < 0.0 else blend
	anim_player.play(clip_name, b, speed)
	# Phát lại cùng clip: tua về đầu thay vì stop() (stop() đưa model về tư thế mặc định 1 khung → giật)
	if restart:
		anim_player.seek(0.0, true)
	return true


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
	if not current_weapon.is_empty() and weapon_overrides.has(current_weapon):
		var ov: Dictionary = weapon_overrides[current_weapon]
		for logical: StringName in ov:
			if ov[logical] == clip_name:
				finished.emit(logical)
				return
	for logical: StringName in clips:
		if clips[logical] == clip_name:
			finished.emit(logical)
			return
