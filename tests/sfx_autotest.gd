extends SceneTree

## Tự kiểm tra tích hợp bộ SFX và AudioManager / Sfx (chạy headless):
## `godot --headless --path . --script res://tests/sfx_autotest.gd`

const SFX_IDS: Array[StringName] = [
	&"footstep_grass", &"footstep_stone", &"footstep_water", &"jump", &"land",
	&"dash", &"stamina_empty", &"weapon_switch", &"player_hurt", &"player_fall_damage", &"player_death",
	&"sword_slash_1", &"sword_slash_2", &"sword_slash_3", &"sword_charge_ready",
	&"sword_getsuga", &"sword_ascend_whoosh", &"sword_storm_loop", &"sword_storm_explode",
	&"fan_swing", &"fan_wind_wave", &"fan_tornado",
	&"gun_shot", &"gun_reload", &"gun_enhance_toggle", &"gun_cannonball",
	&"gun_kameha_charge", &"gun_kameha_beam",
	&"hammer_swing", &"hammer_slam", &"hammer_charge_tier", &"hammer_knockup_slam", &"hammer_shockwave",
	&"ult_cannon_fire", &"ult_big_explosion",
	&"armor_break", &"stone_break", &"wood_break", &"enemy_spit", &"boss_roar",
	&"object_cut", &"water_splash", &"plank_creak_break", &"lever_gate",
	&"day_night_switch", &"checkpoint", &"chest_open",
	&"pickup_material", &"pickup_heal", &"weapon_unlock",
	&"ui_click", &"ui_hover",
	# tiếng quái (kiểm kỹ ở tests/enemy_sfx_autotest.gd)
	&"enemy_hit_flesh", &"enemy_hit_shell", &"enemy_hit_stone", &"enemy_hit_slime", &"hit_armor",
	&"enemy_alert", &"enemy_windup", &"enemy_purify",
	&"voice_beast", &"voice_squeak", &"voice_chitter", &"voice_hiss", &"voice_howl", &"voice_ghost", &"voice_stone",
	&"wing_buzz", &"wing_flap", &"enemy_bite", &"sword_swing", &"enemy_charge", &"enemy_roll", &"sand_burst",
	&"voice_screech", &"ground_punch", &"slime_squelch", &"electric_zap", &"magic_charge", &"crystal_shatter",
	&"fire_breath", &"mist_vanish", &"poison_sizzle", &"roar_elderroot", &"roar_moth",
	&"voice_croak", &"roar_pharaoh", &"roar_gator", &"roar_dragon", &"supernova_charge", &"stone_door", &"anvil_ring",
	&"flood_rush", &"footstep_sand", &"ult_ready", &"wave_horn", &"jingle_victory", &"jingle_defeat",
]

const MODIFIED_SCRIPTS: Array[String] = [
	"res://scripts/sfx.gd",
	"res://autoload/audio_manager.gd",
	"res://entities/player_3d/foxy_3d.gd",
	"res://entities/player_3d/sword_storm.gd",
	"res://entities/player_3d/hammer_shockwave_chain.gd",
	"res://entities/player_3d/states/move.gd",
	"res://entities/player_3d/states/jump.gd",
	"res://entities/player_3d/states/fall.gd",
	"res://entities/player_3d/states/dash.gd",
	"res://entities/player_3d/states/attack.gd",
	"res://entities/player_3d/states/attack_dash.gd",
	"res://entities/player_3d/states/hold.gd",
	"res://entities/player_3d/states/skill_e.gd",
	"res://entities/player_3d/states/ultimate.gd",
	"res://entities/player_3d/states/hurt.gd",
	"res://entities/player_3d/states/dead.gd",
	"res://entities/enemies/enemy_sfx.gd",
	"res://entities/enemies/forest/forest_enemy.gd",
	"res://entities/enemies/forest/boar.gd",
	"res://entities/enemies/forest/spider.gd",
	"res://entities/enemies/desert/desert_sandstone_golem.gd",
	"res://entities/enemies/desert/desert_sand_lizard.gd",
	"res://entities/enemies/desert/desert_ash_adder.gd",
	"res://entities/enemies/desert/pharaoh_mummy_boss.gd",
	"res://entities/enemies/desert/sandstone_golem_boss.gd",
	"res://entities/enemies/swamp/swamp_poison_frog.gd",
	"res://entities/bosses/forest/elderroot_boss.gd",
	"res://components/checkpoint.gd",
	"res://components/day_night_zone.gd",
	"res://components/kill_zone.gd",
	"res://components/pickups/amber_pickup.gd",
	"res://components/pickups/health_pickup.gd",
	"res://components/pickups/treasure_chest.gd",
	"res://components/pickups/weapon_pickup.gd",
	"res://components/puzzle/cuttable_vine.gd",
	"res://components/puzzle/choppable_log.gd",
	"res://components/puzzle/vine_wall.gd",
	"res://components/puzzle/root_knot.gd",
	"res://components/puzzle/vine_gate.gd",
	"res://components/puzzle/root_gate.gd",
	"res://components/puzzle/portcullis.gd",
	"res://components/swamp/water_lever.gd",
	"res://components/swamp/dam_gate.gd",
	"res://components/swamp/rotten_plank.gd",
	"res://components/swamp/seal_face.gd",
	"res://components/swamp/swamp_water_level.gd",
	"res://ui/inventory/inventory_ui.gd",
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failed := 0

	# 1. Mọi script đã chỉnh phải biên dịch sạch không lỗi
	for path in MODIFIED_SCRIPTS:
		var res := load(path)
		if res == null:
			push_error("FAIL load script: %s" % path)
			failed += 1

	# 2. Kiểm tra AudioManager & tải được đủ file WAV
	var am := root.get_node_or_null("AudioManager")
	if am == null:
		push_error("FAIL: AudioManager autoload không tồn tại")
		quit(1)
		return

	if not ResourceLoader.exists("res://default_bus_layout.tres") or not (load("res://default_bus_layout.tres") is AudioBusLayout):
		push_error("FAIL: Thiếu hoặc sai kiểu res://default_bus_layout.tres")
		failed += 1

	var master_idx := AudioServer.get_bus_index(&"Master")
	var music_idx := AudioServer.get_bus_index(&"Music")
	var sfx_idx := AudioServer.get_bus_index(&"SFX")
	if master_idx != 0 or music_idx != 1 or sfx_idx != 2:
		push_error("FAIL: Thứ tự bus sai (Master=%d, Music=%d, SFX=%d; cần 0, 1, 2)" % [master_idx, music_idx, sfx_idx])
		failed += 1
	else:
		if AudioServer.get_bus_send(music_idx) != &"Master" or AudioServer.get_bus_send(sfx_idx) != &"Master":
			push_error("FAIL: Bus Music hoặc SFX không gửi về Master")
			failed += 1
		if AudioServer.get_bus_effect_count(master_idx) < 1 or not (AudioServer.get_bus_effect(master_idx, 0) is AudioEffectLimiter):
			push_error("FAIL: Bus Master thiếu AudioEffectLimiter ở slot 0")
			failed += 1
		if AudioServer.get_bus_effect_count(sfx_idx) < 1 or not (AudioServer.get_bus_effect(sfx_idx, 0) is AudioEffectLimiter):
			push_error("FAIL: Bus SFX thiếu AudioEffectLimiter ở slot 0")
			failed += 1
		if AudioServer.is_bus_mute(master_idx):
			push_error("FAIL: Bus Master đang bị tắt tiếng")
			failed += 1
		if float(am.get("music_volume")) > 0.001 and AudioServer.is_bus_mute(music_idx):
			push_error("FAIL: Bus Music bị tắt tiếng dù music_volume > 0")
			failed += 1
		if float(am.get("sfx_volume")) > 0.001 and AudioServer.is_bus_mute(sfx_idx):
			push_error("FAIL: Bus SFX bị tắt tiếng dù sfx_volume > 0")
			failed += 1

	for id in SFX_IDS:
		var stream = am.call("_load_sfx", id)
		if not (stream is AudioStream):
			push_error("FAIL: Không tải được SFX '%s'" % String(id))
			failed += 1

	# 2b. Kiểm tra tải được đủ nhạc nền BGM
	var bgm_files := [
		"WAV_Project Time_Loop.ogg",
		"WAV_A Moments Rest_Loop.ogg",
		"WAV_Faint Moonlight Glow_Loop.ogg",
		"Action 1 (Loop).ogg",
		"JDSherbert - Ambiences Music Pack - Desert Sirocco.ogg",
		"Sultan Madness.ogg",
		"JDSherbert - Ambiences Music Pack - Swamp of Digeridoos.ogg",
		"Action 3 (Loop).ogg",
	]
	for bgm in bgm_files:
		var bstream = am.call("_load_bgm", bgm)
		if not (bstream is AudioStream):
			push_error("FAIL: Không tải được BGM '%s'" % bgm)
			failed += 1
	am.call("play_bgm", "WAV_Project Time_Loop.ogg", 0.0)
	am.call("stop_bgm", 0.0)

	# 3. Kiểm tra phát 2D / 3D / loop qua facade Sfx không lỗi runtime + không vượt ngưỡng rè
	if float(am.call("_effective_sfx_db", &"hammer_shockwave", 3.5)) > -0.5:
		push_error("FAIL: _effective_sfx_db không kẹp ngưỡng tránh clipping")
		failed += 1

	Sfx.play(&"sword_slash_1")
	Sfx.play_3d(&"hammer_shockwave", Vector3.ZERO, 3.5)
	var pool3d: Array = am.get("_pool_3d")
	var last_idx: int = (int(am.get("_next_3d")) - 1 + pool3d.size()) % pool3d.size()
	var last_p3 := pool3d[last_idx] as AudioStreamPlayer3D
	if last_p3 == null or last_p3.max_db > last_p3.volume_db + 0.001:
		push_error("FAIL: AudioStreamPlayer3D max_db (%s) lớn hơn volume_db (%s)" % [str(last_p3.max_db if last_p3 else null), str(last_p3.volume_db if last_p3 else null)])
		failed += 1

	var prev_music_vol := float(am.get("music_volume"))
	am.call("set_bgm_ducked", true)
	if not AudioServer.is_bus_mute(music_idx) or absf(float(am.get("music_volume")) - prev_music_vol) > 0.001:
		push_error("FAIL: set_bgm_ducked(true) không tắt bus Music hoặc làm đổi music_volume")
		failed += 1
	am.call("set_bgm_ducked", false)
	if prev_music_vol > 0.001 and AudioServer.is_bus_mute(music_idx):
		push_error("FAIL: set_bgm_ducked(false) không mở lại bus Music")
		failed += 1

	Sfx.start_loop(&"sword_storm_loop")
	if not am.get("_loops").has(&"sword_storm_loop"):
		push_error("FAIL: start_loop không đăng ký loop")
		failed += 1
	Sfx.stop_loop(&"sword_storm_loop")
	if am.get("_loops").has(&"sword_storm_loop"):
		push_error("FAIL: stop_loop không xóa loop")
		failed += 1

	# Nước lũ: file tự lặp liền mạch, đổi được cao độ, tắt dần
	Sfx.start_loop(&"flood_rush", -5.0, 0.85)
	var fl := am.get("_loops").get(&"flood_rush") as AudioStreamPlayer
	if fl == null or absf(fl.pitch_scale - 0.85) > 0.001 or (fl.stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_FORWARD:
		push_error("FAIL: flood_rush phải lặp liền mạch và nhận cao độ")
		failed += 1
	Sfx.stop_loop(&"flood_rush", 0.2)
	if am.get("_loops").has(&"flood_rush"):
		push_error("FAIL: stop_loop có mờ dần không gỡ loop")
		failed += 1

	# Tiếng nền theo màn: đủ file, đủ scene, tự lặp; hai nửa Rừng đêm chạy tiếp, ra Menu thì tắt
	var amb: Dictionary = am.get("AMB_BY_SCENE")
	for sp: String in amb:
		var st = am.call("_load_bgm", amb[sp][0])
		if not (st is AudioStreamOggVorbis) or not (st as AudioStreamOggVorbis).loop:
			push_error("FAIL: tiếng nền %s thiếu file hoặc không lặp" % sp)
			failed += 1
		if not ResourceLoader.exists(sp):
			push_error("FAIL: tiếng nền trỏ tới scene không có: %s" % sp)
			failed += 1
	am.set("_last_scene_path", "res://levels/forest/forest_night.tscn")
	am.call("_sync_scene_amb")
	var amb1 = am.get("_amb")
	am.set("_last_scene_path", "res://levels/forest/forest_night_2.tscn")
	am.call("_sync_scene_amb")
	if amb1 == null or am.get("_amb") != amb1 or not (amb1 as AudioStreamPlayer).playing:
		push_error("FAIL: tiếng nền Rừng đêm phải chạy liền qua hai nửa map")
		failed += 1
	am.set("_last_scene_path", "res://levels/mountain/mountain_caves.tscn")
	am.call("_sync_scene_amb")
	if am.get("_amb") == amb1 or am.get("_amb") == null:
		push_error("FAIL: vào hang phải đổi tiếng nền")
		failed += 1
	am.set("_last_scene_path", "")
	am.call("_sync_scene_amb")
	if am.get("_amb") != null:
		push_error("FAIL: màn không có tiếng nền phải im")
		failed += 1

	# 3b. Kiểm tra đủ 4 file cutscene Web MP4
	for mp4 in [
		"res://assets/cuscene/Cuscene_Sword_web.mp4",
		"res://assets/cuscene/Cut_Scene_Fan_web.mp4",
		"res://assets/cuscene/Cut_Scene_Gun_web.mp4",
		"res://assets/cuscene/Cut_Scene_Hammer_web.mp4",
	]:
		if not FileAccess.file_exists(mp4) or FileAccess.get_file_as_bytes(mp4).size() <= 0:
			push_error("FAIL: Thiếu hoặc rỗng cutscene Web %s" % mp4)
			failed += 1

	# 4. Kiểm tra gắn nút UI tự động
	var btn := Button.new()
	root.add_child(btn)
	await process_frame
	if not btn.has_meta(&"_sfx_bound"):
		push_error("FAIL: BaseButton mới thêm chưa được gắn SFX tự động")
		failed += 1
	btn.queue_free()

	if failed > 0:
		printerr("SFX AUTOTEST FAILED (%d errors)" % failed)
		quit(1)
		return
	print("SFX AUTOTEST PASSED: %d scripts compiled, %d/%d WAVs loaded, 2D/3D/loop/UI OK." % [MODIFIED_SCRIPTS.size(), SFX_IDS.size(), SFX_IDS.size()])
	quit(0)
