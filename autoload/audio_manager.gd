extends Node

## Âm lượng nhạc nền và hiệu ứng âm thanh (GDD 8.3 – Cài đặt).
## Tự tạo 2 bus "Music" và "SFX" (gửi về Master) nếu project chưa có.
## AudioStreamPlayer phát nhạc nền đặt bus = "Music", tiếng hiệu ứng đặt bus = "SFX".

signal volume_changed(bus_name: StringName, value: float)

const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"

## Âm lượng 0..1 (0 = tắt tiếng).
var music_volume := 0.8
var sfx_volume := 0.8


func _ready() -> void:
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	music_volume = SaveManager.get_value("settings", "music_volume", music_volume)
	sfx_volume = SaveManager.get_value("settings", "sfx_volume", sfx_volume)
	_apply(MUSIC_BUS, music_volume)
	_apply(SFX_BUS, sfx_volume)


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_apply(MUSIC_BUS, music_volume)
	SaveManager.set_value("settings", "music_volume", music_volume)
	volume_changed.emit(MUSIC_BUS, music_volume)


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_apply(SFX_BUS, sfx_volume)
	SaveManager.set_value("settings", "sfx_volume", sfx_volume)
	volume_changed.emit(SFX_BUS, sfx_volume)


func _ensure_bus(bus_name: StringName) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, &"Master")


func _apply(bus_name: StringName, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, value <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(value, 0.001)))
