extends Node

## Âm lượng nhạc nền và hiệu ứng âm thanh (GDD 8.3 – Cài đặt) + pool phát SFX 2D/3D.
## Dựng sẵn ở `default_bus_layout.tres`; `_ensure_bus` chỉ là dự phòng nếu thiếu bus.
## AudioStreamPlayer phát nhạc nền đặt bus = "Music", tiếng hiệu ứng đặt bus = "SFX".

signal volume_changed(bus_name: StringName, value: float)

const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
const SFX_DIR := "res://assets/audio/SFX/"
const BGM_DIR := "res://assets/audio/BGM/"
const BGM_VOLUME_DB := -1.5
## Giảm đều mặt bằng SFX để nhạc nền nghe rõ khi chiến đấu và giữ khoảng trống chống rè / clipping.
const SFX_MASTER_TRIM_DB := -5.5
const BGM_CROSSFADE_SEC := 1.2
const BGM_FOREST_NIGHT := "WAV_Faint Moonlight Glow_Loop.ogg"
const BGM_BY_SCENE: Dictionary = {
	"res://ui/title/title_screen.tscn": "WAV_Project Time_Loop.ogg",
	"res://ui/level_select/level_select.tscn": "WAV_Project Time_Loop.ogg",
	"res://ui/options/options_screen.tscn": "WAV_Project Time_Loop.ogg",
	"res://levels/forest/forest.tscn": "WAV_A Moments Rest_Loop.ogg",
	# hai nửa Rừng đêm cùng một bài nên qua cổng Cây Trăng nhạc không ngắt
	"res://levels/forest/forest_night.tscn": BGM_FOREST_NIGHT,
	"res://levels/forest/forest_night_2.tscn": BGM_FOREST_NIGHT,
	"res://levels/forest/forest_boss.tscn": "Action 1 (Loop).ogg",
	"res://levels/desert/desert.tscn": "JDSherbert - Ambiences Music Pack - Desert Sirocco.ogg",
	"res://levels/desert/desert_remake.tscn": "JDSherbert - Ambiences Music Pack - Desert Sirocco.ogg",  # scene chơi thử map làm lại
	"res://levels/desert/pyramid_boss_room.tscn": "Sultan Madness.ogg",
	"res://levels/swamp/swamp.tscn": "JDSherbert - Ambiences Music Pack - Swamp of Digeridoos.ogg",
	"res://levels/swamp/swamp_boss.tscn": "Action 3 (Loop).ogg",
	# Núi chưa có nhạc riêng: map để ban đêm → nhạc đêm; hang dùng chung bài nên đi qua cửa hang nhạc không ngắt
	"res://levels/mountain/mountain_region.tscn": "WAV_Faint Moonlight Glow_Loop.ogg",
	"res://levels/mountain/mountain_caves.tscn": "WAV_Faint Moonlight Glow_Loop.ogg",
	"res://levels/mountain/mountain_boss.tscn": "Action 3 (Loop).ogg",
	"res://levels/endless/endless_arena.tscn": "Action 1 (Loop).ogg",
}
## Cân bằng âm lượng giữa 8 bài BGM (trước đây lệch tới ~17 dB giữa nhạc Menu/Rừng và Sa mạc/Đầm lầy).
## Khóa theo tên file OGG (bản OGG chuyển từ đúng các file WAV gốc, giữ mức âm lượng).
const BGM_GAIN_DB: Dictionary = {
	"WAV_Project Time_Loop.ogg": 8.5,
	"WAV_Faint Moonlight Glow_Loop.ogg": 6.5,
	"WAV_A Moments Rest_Loop.ogg": 5.0,
	"Action 3 (Loop).ogg": 3.5,
	"Action 1 (Loop).ogg": 3.0,
	"JDSherbert - Ambiences Music Pack - Desert Sirocco.ogg": -5.5,
	"Sultan Madness.ogg": -6.0,
	"JDSherbert - Ambiences Music Pack - Swamp of Digeridoos.ogg": -8.0,
}
## Tiếng nền của map (12/2026), chạy nhỏ dưới nhạc, đi theo thanh âm lượng SFX: scene → [file trong BGM_DIR, dB, cao độ].
## File OGG lặp liền mạch (không có chỗ nối). Scene không có trong bảng thì không có tiếng nền.
const AMB_BY_SCENE: Dictionary = {
	"res://levels/forest/forest_night.tscn": ["amb_forest_night.ogg", -7.0, 1.0],
	"res://levels/forest/forest_night_2.tscn": ["amb_forest_night.ogg", -7.0, 1.0],
	"res://levels/desert/desert.tscn": ["amb_desert.ogg", -8.0, 1.0],
	"res://levels/desert/desert_remake.tscn": ["amb_desert.ogg", -8.0, 1.0],
	"res://levels/desert/pyramid_boss_room.tscn": ["amb_cave.ogg", -8.0, 0.85],
	"res://levels/swamp/swamp.tscn": ["amb_swamp.ogg", -8.0, 1.0],
	"res://levels/mountain/mountain_region.tscn": ["amb_desert.ogg", -7.0, 0.8],
	"res://levels/mountain/mountain_caves.tscn": ["amb_cave.ogg", -7.0, 1.0],
}
const POOL_SIZE_2D := 14
const POOL_SIZE_3D := 14
const MIN_GAP_MS := 28
## Khoảng giãn tối thiểu riêng cho âm nhặt đồ để tránh chồng nhiều tiếng cùng lúc khi nam châm hút cả cụm vật phẩm.
const MIN_GAP_BY_SFX: Dictionary = {
	&"pickup_material": 80,
	&"pickup_heal": 80,
	# Tiếng quái: một nhát chém trúng cả bầy / cả đàn cùng thấy Foxy chỉ kêu một, hai tiếng
	&"enemy_hit_flesh": 70,
	&"enemy_hit_shell": 70,
	&"enemy_hit_stone": 70,
	&"enemy_hit_slime": 70,
	&"hit_armor": 70,
	&"enemy_alert": 250,
	&"enemy_windup": 120,
	&"enemy_purify": 90,
	&"voice_beast": 250,
	&"voice_squeak": 180,
	&"voice_chitter": 220,
	&"voice_hiss": 250,
	&"voice_ghost": 300,
	&"voice_stone": 250,
	&"wing_buzz": 200,
	&"wing_flap": 90,
	&"enemy_bite": 70,
	&"sword_swing": 60,
	&"enemy_charge": 150,
	&"enemy_roll": 150,
	&"sand_burst": 80,
	&"voice_screech": 200,
	&"ground_punch": 120,
	&"slime_squelch": 90,
	&"electric_zap": 150,
	&"magic_charge": 200,
	&"crystal_shatter": 90,
	&"fire_breath": 300,
	&"mist_vanish": 90,
	&"poison_sizzle": 120,
	&"roar_elderroot": 400,
	&"roar_moth": 400,
	&"voice_croak": 200,
	&"roar_pharaoh": 300,
	&"roar_gator": 300,
	&"roar_dragon": 300,
	&"stone_door": 300,
	&"anvil_ring": 120,
	&"wave_horn": 1000,
	&"jingle_victory": 1000,
	&"jingle_defeat": 1000,
}

## Bù âm lượng (dB) theo từng SFX để cân bằng các file WAV có mức RMS / độ to cảm nhận thấp hơn mặt bằng chung
## (đặc biệt là bộ WAV stereo mới thay cho Búa, Quạt, Kiếm, Súng, Checkpoint, Rương).
const SFX_GAIN_DB: Dictionary = {
	# Búa (WAV giàu tần số trầm <100 Hz, độ to cảm nhận ban đầu thấp nhất trong cả bộ SFX)
	&"hammer_swing": 6.0,
	&"hammer_slam": 6.0,
	&"hammer_charge_tier": 5.5,
	&"hammer_knockup_slam": 5.5,
	&"hammer_shockwave": 5.5,
	# Quạt (WAV gió stereo tự nhiên, cân đều nhát phất và làn gió)
	&"fan_swing": 1.5,
	&"fan_wind_wave": 5.0,
	&"fan_tornado": 5.0,
	# Kiếm (WAV stereo RMS thấp -22..-25 dB)
	&"sword_slash_1": 6.0,
	&"sword_slash_2": 5.5,
	&"sword_slash_3": 5.5,
	&"sword_charge_ready": 4.5,
	&"sword_getsuga": 5.5,
	&"sword_ascend_whoosh": 3.5,
	&"sword_storm_loop": 6.0,
	&"sword_storm_explode": 3.0,
	# Súng (2 file WAV stereo mới thay nhỏ hơn gun_cannonball / gun_kameha_beam)
	&"gun_shot": 4.0,
	&"gun_reload": 5.5,
	# Bộ Thần Lôi (Ultimate Búa)
	&"thunder_strike": 4.0,
	&"thunder_awaken": 3.0,
	&"thunder_crackle": 1.5,
	# Tương tác & phản hồi cân bằng với mặt bằng chung
	&"checkpoint": 4.5,
	&"chest_open": 4.5,
	&"stamina_empty": 5.0,
	&"jump": 2.5,
	&"land": 2.0,
	&"ui_click": 2.5,
	&"lever_gate": 2.5,
	&"stone_break": 3.5,
	&"wood_break": 2.5,
	# Tiếng quái (bộ ElevenLabs 12/2026): va chạm rất ngắn nên nghe nhỏ hơn mức đỉnh của file
	&"enemy_hit_flesh": 5.0,
	&"enemy_hit_shell": 7.0,
	&"enemy_hit_stone": 2.0,
	&"enemy_hit_slime": 6.0,
	&"hit_armor": 8.5,
	&"enemy_alert": 0.5,
	&"enemy_windup": 6.5,
	&"enemy_purify": 0.5,
	&"voice_chitter": 3.0,
	&"voice_stone": 0.5,
	&"wing_flap": 0.5,
	&"enemy_bite": 7.0,
	&"enemy_charge": 1.0,
	&"enemy_roll": 8.0,
	&"ground_punch": 0.5,
	&"slime_squelch": 3.5,
	&"crystal_shatter": 4.5,
	&"fire_breath": 0.5,
	&"anvil_ring": 0.5,
}

## Âm lượng 0..1 (0 = tắt tiếng).
var music_volume := 0.8
var sfx_volume := 0.8

var _sfx_cache: Dictionary = {}
var _bgm_cache: Dictionary = {}
var _last_play_ms: Dictionary = {}
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _next_2d := 0
var _next_3d := 0
var _loops: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_active := 0
var _bgm_file := ""
var _bgm_tween: Tween
var _last_scene_path := ""
var _bgm_ducked := false
var _amb: AudioStreamPlayer
var _amb_scene := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	_ensure_bus_limiter(&"Master")
	_ensure_bus_limiter(SFX_BUS)
	music_volume = SaveManager.get_value("settings", "music_volume", music_volume)
	sfx_volume = SaveManager.get_value("settings", "sfx_volume", sfx_volume)
	_apply(MUSIC_BUS, music_volume)
	_apply(SFX_BUS, sfx_volume)
	_init_pools()
	_init_bgm_players()
	_hook_existing_and_future_buttons()
	_hook_day_night()


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	var path := scene.scene_file_path if scene != null else ""
	if path != _last_scene_path:
		var gm := get_node_or_null("/root/GameManager")
		if gm != null and bool(gm.call("is_loading_open")) and _on_mobile():
			return   # điện thoại: nhạc màn mới giải nén + phát khi màn tải đã đóng (không kéo dài màn tải)
		_last_scene_path = path
		_sync_scene_bgm()
		_sync_scene_amb()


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


## Tạm tắt nhạc nền khi phát cutscene có âm thanh riêng (giữ nguyên `music_volume` của người chơi).
func set_bgm_ducked(ducked: bool) -> void:
	if _bgm_ducked == ducked:
		return
	_bgm_ducked = ducked
	if is_instance_valid(_amb):
		_amb.stream_paused = ducked
	_apply(MUSIC_BUS, music_volume)


## Phát SFX 2D (UI, hành động người chơi, fanfare) qua bus SFX.
func play_sfx(id: StringName, volume_db: float = 0.0, pitch_jitter: float = 0.06, pitch_base: float = 1.0) -> void:
	if not _can_play(id):
		return
	var stream := _load_sfx(id)
	if stream == null or _pool_2d.is_empty():
		return
	var p := _acquire_2d()
	p.stream = stream
	p.volume_db = _effective_sfx_db(id, volume_db)
	p.pitch_scale = _rand_pitch(pitch_base, pitch_jitter)
	p.play()


## Phát SFX trong không gian 3D (quái, va chạm, cổng, vật thể giải đố) qua bus SFX.
func play_sfx_3d(id: StringName, pos: Vector3, volume_db: float = 0.0, pitch_jitter: float = 0.08, pitch_base: float = 1.0) -> void:
	if not _can_play(id):
		return
	var stream := _load_sfx(id)
	if stream == null or _pool_3d.is_empty():
		return
	var p := _acquire_3d()
	var eff_db := _effective_sfx_db(id, volume_db)
	p.global_position = pos
	p.stream = stream
	p.volume_db = eff_db
	# Khóa trần max_db bằng đúng eff_db để suy hao khoảng cách 3D chỉ giảm âm khi ở xa, không bao giờ khuếch đại vượt ngưỡng gây rè.
	p.max_db = eff_db
	p.pitch_scale = _rand_pitch(pitch_base, pitch_jitter)
	p.play()


## Bật SFX lặp liên tục theo tên `id` (bão kiếm, tụ Kameha, nước lũ...).
func start_loop(id: StringName, volume_db: float = -3.0, pitch: float = 1.0) -> void:
	var eff_db := _effective_sfx_db(id, volume_db)
	if _loops.has(id):
		var existing := _loops[id] as AudioStreamPlayer
		if is_instance_valid(existing):
			existing.volume_db = eff_db
			existing.pitch_scale = pitch
			if not existing.playing:
				existing.play()
			return
	var stream := _load_sfx(id)
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.bus = SFX_BUS
	p.stream = stream
	p.volume_db = eff_db
	p.pitch_scale = pitch
	add_child(p)
	_loops[id] = p
	p.finished.connect(func() -> void:
		if _loops.get(id) == p and is_instance_valid(p):
			p.play()
	)
	p.play()


## Tắt SFX đang lặp theo tên `id`. `fade` > 0: nhỏ dần trong bấy nhiêu giây (web tắt ngay – xem play_bgm).
func stop_loop(id: StringName, fade: float = 0.0) -> void:
	if not _loops.has(id):
		return
	var p := _loops[id] as AudioStreamPlayer
	_loops.erase(id)
	_fade_free(p, fade)


func _fade_free(p: AudioStreamPlayer, sec: float) -> void:
	if not is_instance_valid(p):
		return
	if sec <= 0.05 or OS.has_feature("web"):
		p.stop()
		p.queue_free()
		return
	var tw := create_tween()
	tw.tween_property(p, "volume_db", -50.0, sec)
	tw.tween_callback(p.queue_free)


## Tiếng nền theo màn (`AMB_BY_SCENE`): đổi màn thì tiếng cũ nhỏ dần, tiếng mới vào; hai màn cùng tiếng (hai nửa Rừng đêm)
## thì chạy tiếp không ngắt. Điện thoại vào trễ vài giây – lúc vừa vào màn còn đang giải nén nhạc.
func _sync_scene_amb() -> void:
	var path := _last_scene_path
	var row: Array = AMB_BY_SCENE.get(path, [])
	var old: Array = AMB_BY_SCENE.get(_amb_scene, [])
	if is_instance_valid(_amb) and row == old:
		_amb_scene = path
		return
	_fade_free(_amb, 1.0)
	_amb = null
	_amb_scene = path
	if row.is_empty():
		return
	if _on_mobile():
		await get_tree().create_timer(5.0, true, false, true).timeout
		if _last_scene_path != path or is_instance_valid(_amb):
			return
	var stream := _load_bgm(String(row[0]))
	if stream == null:
		return
	_amb = AudioStreamPlayer.new()
	_amb.name = "Ambience"
	_amb.bus = SFX_BUS
	_amb.stream = stream
	_amb.volume_db = float(row[1])
	_amb.pitch_scale = float(row[2])
	add_child(_amb)
	_amb.play()
	_amb.stream_paused = _bgm_ducked


## Phát nhạc nền từ `res://assets/audio/BGM/` có crossfade mượt.
func play_bgm(filename: String, fade_sec: float = BGM_CROSSFADE_SEC) -> void:
	if filename == _bgm_file and not _bgm_players.is_empty() and _bgm_players[_bgm_active].playing:
		return
	var stream := _load_bgm(filename)
	if stream == null or _bgm_players.size() < 2:
		return
	var prev_idx := _bgm_active
	var next_idx := 1 - _bgm_active
	_bgm_active = next_idx
	_bgm_file = filename
	var old_p := _bgm_players[prev_idx]
	var new_p := _bgm_players[next_idx]
	new_p.stream = stream
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	var target_db := _effective_bgm_db(filename)
	# Bản Web Sample mode chỉnh gain theo từng khung hình dễ tạo tiếng lạo xạo khi fade từ -40 dB lúc mới vào bài.
	if fade_sec <= 0.05 or (not old_p.playing and OS.has_feature("web")):
		old_p.stop()
		new_p.volume_db = target_db
		new_p.play()
		return
	new_p.volume_db = -40.0
	new_p.play()
	_bgm_tween = create_tween().set_parallel(true)
	_bgm_tween.tween_property(new_p, "volume_db", target_db, fade_sec)
	if old_p.playing:
		_bgm_tween.tween_property(old_p, "volume_db", -40.0, fade_sec)
		_bgm_tween.chain().tween_callback(old_p.stop)


## Dừng nhạc nền hiện tại có fade-out.
func stop_bgm(fade_sec: float = 0.8) -> void:
	_bgm_file = ""
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	if _bgm_players.is_empty():
		return
	var active_p := _bgm_players[_bgm_active]
	if not active_p.playing:
		return
	if fade_sec <= 0.05:
		active_p.stop()
		return
	_bgm_tween = create_tween()
	_bgm_tween.tween_property(active_p, "volume_db", -40.0, fade_sec)
	_bgm_tween.tween_callback(active_p.stop)


func _init_bgm_players() -> void:
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = MUSIC_BUS
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		p.volume_db = BGM_VOLUME_DB
		add_child(p)
		_bgm_players.append(p)
		var idx := i
		p.finished.connect(func() -> void:
			if _bgm_active == idx and _bgm_file != "" and is_instance_valid(p):
				p.play()
		)


## Bản export phân biệt HOA / thường trong đường dẫn (Windows / editor thì không): thư mục trên máy dev từng là
## `sfx` trong khi code + git dùng `SFX` → bản export mất hết SFX. Thử đúng tên trước, rồi biến thể chữ thường / HOA.
func _find_audio(dir: String, file: String) -> String:
	var base := dir.trim_suffix("/").get_base_dir()
	var leaf := dir.trim_suffix("/").get_file()
	for d: String in [dir, "%s/%s/" % [base, leaf.to_lower()], "%s/%s/" % [base, leaf.to_upper()]]:
		var p := "%s%s" % [d, file]
		if ResourceLoader.exists(p):
			return p
	return ""


func _load_bgm(filename: String) -> AudioStream:
	if _bgm_cache.has(filename):
		return _bgm_cache[filename] as AudioStream
	var path := _find_audio(BGM_DIR, filename)
	if path == "":
		push_warning("AudioManager: không tìm thấy BGM '%s' (%s)" % [filename, BGM_DIR])
		_bgm_cache[filename] = null
		return null
	var res := load(path) as AudioStream
	_bgm_cache[filename] = res
	return res


func _hook_day_night() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var dn := tree.root.get_node_or_null("DayNight")
	if dn != null and dn.has_signal("time_changed"):
		dn.connect("time_changed", func(_is_night: bool) -> void:
			_sync_scene_bgm()
		)


func _sync_scene_bgm() -> void:
	if not BGM_BY_SCENE.has(_last_scene_path):
		return
	var filename := String(BGM_BY_SCENE[_last_scene_path])
	if _last_scene_path == "res://levels/forest/forest.tscn":
		var dn := get_tree().root.get_node_or_null("DayNight")
		if dn != null and bool(dn.get("is_night")):
			filename = BGM_FOREST_NIGHT
	play_bgm(filename)


func _effective_bgm_db(filename: String) -> float:
	return BGM_VOLUME_DB + float(BGM_GAIN_DB.get(filename, 0.0))


func _init_pools() -> void:
	for _i in POOL_SIZE_2D:
		var p := AudioStreamPlayer.new()
		p.bus = SFX_BUS
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_pool_2d.append(p)
	for _i in POOL_SIZE_3D:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = SFX_BUS
		# Camera top-down cách Foxy ~21 m (0, 16.2, 12.9), sàn boss lùi xa ×1,35 → ~28 m. unit_size 28 để âm 3D quanh
		# người chơi (kể cả ở sàn boss) không bị suy hao; tắt lọc cắt tiếng cao theo khoảng cách (mặc định Godot −24 dB) –
		# khoảng cách camera top-down không phải khoảng cách thật, lọc làm tiếng gió / nổ / boss bị đục và nhỏ hẳn.
		p3.unit_size = 28.0
		p3.max_distance = 70.0
		p3.attenuation_filter_db = 0.0
		p3.max_db = 0.0
		add_child(p3)
		_pool_3d.append(p3)


func _acquire_2d() -> AudioStreamPlayer:
	var n := _pool_2d.size()
	for offset in n:
		var idx := (_next_2d + offset) % n
		if not _pool_2d[idx].playing:
			_next_2d = (idx + 1) % n
			return _pool_2d[idx]
	var fallback := _pool_2d[_next_2d]
	_next_2d = (_next_2d + 1) % n
	return fallback


func _acquire_3d() -> AudioStreamPlayer3D:
	var n := _pool_3d.size()
	for offset in n:
		var idx := (_next_3d + offset) % n
		if not _pool_3d[idx].playing:
			_next_3d = (idx + 1) % n
			return _pool_3d[idx]
	var fallback := _pool_3d[_next_3d]
	_next_3d = (_next_3d + 1) % n
	return fallback


func _effective_sfx_db(id: StringName, volume_db: float) -> float:
	return minf(volume_db + SFX_MASTER_TRIM_DB + float(SFX_GAIN_DB.get(id, 0.0)), -1.0)


## Nạp sẵn mọi SFX lúc màn tải còn hiện (Level._warmup, 1 lần / lượt chạy). Không thì lần phát đầu tiên của mỗi tiếng phải đọc
## file – và trên web còn chép cả đoạn âm sang trình duyệt – ngay giữa trận đánh.
## `spread` (điện thoại): nạp dần mỗi khung một ít sau khi vào màn (0,7–1,4 s nếu nạp hết lúc màn tải); SFX phát trước khi
## tới lượt thì nạp ngay lúc phát như cũ.
func prepare_sfx(spread := false) -> void:
	if _sfx_ready:
		return
	_sfx_ready = true
	var t := Time.get_ticks_msec()
	var files: Array[String] = []
	for f: String in ResourceLoader.list_directory(SFX_DIR):
		if f.begins_with("sfx_") and f.get_extension() == "wav":
			files.append(f)
	if spread:
		var gm := get_node_or_null("/root/GameManager")
		while gm != null and bool(gm.call("is_loading_open")):
			await get_tree().process_frame
			if not is_inside_tree():
				return
	for k in files.size():
		if spread and k > 0:
			await get_tree().process_frame
			if not is_inside_tree():
				return
		var s := _load_sfx(StringName(files[k].get_basename().trim_prefix("sfx_")))
		if s != null and OS.has_feature("web") and s.can_be_sampled() and not AudioServer.is_stream_registered_as_sample(s):
			AudioServer.register_stream_as_sample(s)
	print("AudioManager: nạp sẵn %d SFX, %d ms" % [_sfx_cache.size(), Time.get_ticks_msec() - t])


## Nạp sẵn nhạc của màn (map Rừng: cả nhạc đêm). Web phát nhạc bằng mẫu âm: lần phát đầu giải nén CẢ BÀI – làm lúc màn tải,
## không thì đổi ngày đêm lần đầu bị đứng hình.
## `defer_extra` (điện thoại): không giải nén trong màn tải – nhạc chính phát (và giải nén) khi màn tải vừa đóng, nhạc phụ
## (đêm Rừng) ~3 s sau đó. Web giải nén cả bài lúc đăng ký (~0,7 s mỗi bài trên điện thoại thử).
func prepare_bgm(scene_path: String, defer_extra := false) -> void:
	if not BGM_BY_SCENE.has(scene_path):
		return
	var files: Array[String] = [String(BGM_BY_SCENE[scene_path])]
	var extra: Array[String] = []
	if AMB_BY_SCENE.has(scene_path) and not defer_extra:
		files.append(String(AMB_BY_SCENE[scene_path][0]))
	if scene_path == "res://levels/forest/forest.tscn":
		extra.append(BGM_FOREST_NIGHT)
	if defer_extra:
		# nhạc chính cũng không giải nén trong màn tải: _process chờ màn tải đóng mới phát (khựng ~0,7 s lúc đó)
		files.clear()
	else:
		files.append_array(extra)
		extra.clear()
	var t := Time.get_ticks_msec()
	for f in files:
		_register_bgm(f)
	print("AudioManager: nạp sẵn nhạc màn, %d ms" % [Time.get_ticks_msec() - t])
	if not extra.is_empty():
		_register_later(extra)


func _register_bgm(f: String) -> void:
	var s := _load_bgm(f)
	if s != null and OS.has_feature("web") and s.can_be_sampled() and not AudioServer.is_stream_registered_as_sample(s):
		AudioServer.register_stream_as_sample(s)


func _register_later(files: Array[String]) -> void:
	var tree := get_tree()
	var gm := tree.root.get_node_or_null("GameManager")
	while gm != null and bool(gm.call("is_loading_open")):
		await tree.process_frame
	await tree.create_timer(3.0, true, false, true).timeout
	for f in files:
		_register_bgm(f)
		await tree.process_frame


var _sfx_ready := false
var _mobile := -1


func _on_mobile() -> bool:
	if _mobile < 0:
		var sm := get_tree().root.get_node_or_null(^"SettingsManager")
		_mobile = 1 if sm != null and bool(sm.call(&"is_mobile")) else 0
	return _mobile == 1


func _load_sfx(id: StringName) -> AudioStream:
	if _sfx_cache.has(id):
		return _sfx_cache[id] as AudioStream
	var path := _find_audio(SFX_DIR, "sfx_%s.wav" % String(id))
	if path == "":
		push_warning("AudioManager: không tìm thấy SFX '%s' (%s)" % [id, SFX_DIR])
		_sfx_cache[id] = null
		return null
	var res := load(path) as AudioStream
	_sfx_cache[id] = res
	return res


func _can_play(id: StringName) -> bool:
	var now := Time.get_ticks_msec()
	var prev := int(_last_play_ms.get(id, -1000))
	var gap := int(MIN_GAP_BY_SFX.get(id, MIN_GAP_MS))
	if now - prev < gap:
		return false
	_last_play_ms[id] = now
	return true


func _rand_pitch(base: float, jitter: float) -> float:
	if jitter <= 0.0:
		return maxf(0.1, base)
	return maxf(0.1, base + _rng.randf_range(-jitter, jitter))


func _hook_existing_and_future_buttons() -> void:
	var tree := get_tree()
	if tree == null:
		return
	if not tree.node_added.is_connected(_on_tree_node_added):
		tree.node_added.connect(_on_tree_node_added)
	if tree.root != null:
		for b in tree.root.find_children("*", "BaseButton", true, false):
			_bind_button_sfx(b as BaseButton)


func _on_tree_node_added(node: Node) -> void:
	if node is BaseButton:
		_bind_button_sfx(node as BaseButton)


func _bind_button_sfx(btn: BaseButton) -> void:
	if btn == null or btn.has_meta(&"_sfx_bound"):
		return
	btn.set_meta(&"_sfx_bound", true)
	# Gắn vào button_down và gui_input (ui_accept) thay vì pressed để giữ hợp đồng nút thụ động không nối pressed.
	btn.button_down.connect(func() -> void:
		if not btn.disabled:
			play_sfx(&"ui_click", -4.0, 0.04)
	)
	btn.gui_input.connect(func(ev: InputEvent) -> void:
		if not btn.disabled and ev.is_action_pressed(&"ui_accept"):
			play_sfx(&"ui_click", -4.0, 0.04)
	)
	btn.mouse_entered.connect(func() -> void:
		if not btn.disabled:
			play_sfx(&"ui_hover", -9.0, 0.04)
	)


func _ensure_bus(bus_name: StringName) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	# Truyền chỉ số cuối tường minh thay vì mặc định -1: bản Web (Godot 4.3–4.7, Sample playback)
	# có lỗi GodotAudio.Bus.addAt(-1) đẩy bus mới lên đầu mảng và ngắt bus Master khỏi loa.
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, bus_name)
	AudioServer.set_bus_send(idx, &"Master")


## Gắn limiter mềm cho bus (Master / SFX) để khi nhiều âm thanh cộng hưởng hoặc tăng gain không bị rè / clipping.
func _ensure_bus_limiter(bus_name: StringName) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	for i in AudioServer.get_bus_effect_count(idx):
		if AudioServer.get_bus_effect(idx, i) is AudioEffectLimiter:
			return
	var lim := AudioEffectLimiter.new()
	lim.ceiling_db = -0.5
	lim.threshold_db = -1.5
	lim.soft_clip_db = 2.0
	AudioServer.add_bus_effect(idx, lim)


func _apply(bus_name: StringName, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, (bus_name == MUSIC_BUS and _bgm_ducked) or value <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(value, 0.001)))
