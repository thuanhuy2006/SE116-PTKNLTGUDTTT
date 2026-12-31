extends SceneTree

## Tự kiểm tra tiếng của quái (bảng `VOICE` trong entities/enemies/enemy_sfx.gd):
##   godot --headless --fixed-fps 60 --path . --script res://tests/enemy_sfx_autotest.gd
## Mọi loài có dòng trong bảng, cao độ / âm lượng hợp lý, đủ file WAV; dựng từng con thật, đánh / cho báo đòn / hạ rồi xem
## AudioManager được yêu cầu phát đúng tiếng (đọc `_last_play_ms`).

const ES := preload("res://entities/enemies/enemy_sfx.gd")
const DIRS: Array[String] = ["forest", "desert", "swamp", "mountain"]
## Không phải quái có thân đánh được (hiệu ứng, lớp cha, vật)
const SKIP: Array[String] = ["forest_enemy", "forest_mob", "pharaoh_boss_vfx", "skull_beast_daze", "skull_beast_fx", "skull_beast_shot",
	"solar_sand_orb", "tomb_healing_pillar", "winged_sphinx_vfx"]
## Vào trận theo cách riêng (tự có test) – ở đây chỉ kiểm dòng trong bảng
const TABLE_ONLY: Array[String] = ["desert_winged_sphinx", "pharaoh_mummy_boss", "sandstone_golem_boss", "desert_skull_beast", "desert_sand_sphinx", "tomb_minion"]
const IDS: Array[StringName] = [ES.FLESH, ES.SHELL, ES.STONE, ES.SLIME, ES.ARMOR, ES.ALERT, ES.WINDUP, ES.PURIFY, ES.BEAST, ES.SQUEAK,
	ES.CHITTER, ES.HISS, ES.HOWL, ES.GHOST, ES.GROAN, ES.BUZZ, ES.FLAP, ES.BITE, ES.SWIPE, ES.CHARGE, ES.ROLL, ES.SAND,
	ES.SCREECH, ES.PUNCH, ES.SQUELCH, ES.ZAP, ES.POWER, ES.CRYSTAL, ES.FIRE, ES.MIST, ES.SIZZLE, ES.ROAR_ELDERROOT, ES.ROAR_MOTH, ES.CROAK, ES.SUPERNOVA]

var _failed := 0
var _am: Node


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		printerr("  FAIL: ", what)


func played() -> Array:
	return (_am.get("_last_play_ms") as Dictionary).keys()


func reset() -> void:
	(_am.get("_last_play_ms") as Dictionary).clear()


func _run() -> void:
	_am = root.get_node("AudioManager")
	for id in IDS:
		check(ResourceLoader.exists("res://assets/audio/SFX/sfx_%s.wav" % id), "thiếu file sfx_%s.wav" % id)
	for k: String in ES.VOICE:
		var r: Array = ES.VOICE[k]
		check(r.size() == 8, "%s: dòng phải có 8 cột" % k)
		check(r[0] in [ES.FLESH, ES.SHELL, ES.STONE, ES.SLIME], "%s: tiếng thân lạ" % k)
		check(r[5] == &"" or r[5] in IDS, "%s: giọng lạ" % k)
		for p in [r[1], r[6]]:
			check(p >= 0.5 and p <= 1.8, "%s: cao độ %s" % [k, p])
		for d in [r[2], r[4], r[7]]:
			check(d >= -9.0 and d <= 0.0, "%s: âm lượng %s" % [k, d])

	for k: String in ES.ATTACK:
		var a: Array = ES.ATTACK[k]
		check(ES.VOICE.has(k) and a.size() == 3 and a[0] in IDS, "%s: dòng ATTACK sai" % k)
		check(a[1] >= 0.5 and a[1] <= 1.8 and a[2] >= -9.0 and a[2] <= 0.0, "%s: ATTACK cao độ / âm lượng" % k)

	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var n := 0
	for d in DIRS:
		for f in DirAccess.get_files_at("res://entities/enemies/%s" % d):
			if f.get_extension() != "gd" or f.get_basename() in SKIP:
				continue
			var key := f.get_basename()
			check(ES.VOICE.has(key), "%s chưa có dòng trong bảng VOICE" % key)
			if key in TABLE_ONLY:
				continue
			n += 1
			await _one(world, "res://entities/enemies/%s/%s" % [d, f], key)
	await _specials(world)
	if _failed > 0:
		printerr("ENEMY SFX: %d lỗi" % _failed)
		quit(1)
		return
	print("ENEMY SFX: OK – %d loài trong bảng, %d loài đánh thử" % [ES.VOICE.size(), n])
	quit(0)


func _spawn(world: Node3D, path: String) -> ForestEnemy:
	var e := (load(path) as GDScript).new() as ForestEnemy
	world.add_child(e)
	e.set_physics_process(false)
	return e


func _one(world: Node3D, path: String, key: String) -> void:
	var e := _spawn(world, path)
	await process_frame
	if key == "swamp_poison_frog":
		e.set("under", false)
	var r: Array = ES.row(e)
	e.max_hp = 100000.0
	e.hp = 100000.0
	reset()
	e.take_hit(10.0, Vector3.FORWARD)
	var got := played()
	check(r[0] in got or (float(r[3]) > 0.0 and ES.ARMOR in got), "%s: trúng đòn không có tiếng (%s)" % [key, got])
	# còn khiên của Sứa Khiên → tiếng khiên, không phải tiếng thân
	# (bão của Linh thể chặn sạch sát thương trước khi tới khiên)
	if e.state != ForestEnemy.State.DEAD and e.damage_multiplier(Vector3.FORWARD) > 0.0:
		e.shield_hp = 500.0
		reset()
		e.take_hit(10.0, Vector3.FORWARD)
		check(ES.ARMOR in played() and not r[0] in played(), "%s: khiên đỡ đòn sai tiếng (%s)" % [key, played()])
		e.shield_hp = 0.0
	e.state = ForestEnemy.State.CHASE
	reset()
	e._set_state(ForestEnemy.State.WINDUP)
	var boss := e.is_in_group("boss")
	check((ES.WINDUP in played()) != boss, "%s: báo đòn (%s)" % [key, played()])
	if not boss and r[5] != &"" and not key in ES.CRY_ON_ATTACK:
		check(r[5] in played(), "%s: báo đòn không kêu" % key)
	reset()
	e._set_state(ForestEnemy.State.ATTACK)
	if key in ES.CRY_ON_ATTACK:
		check(r[5] in played(), "%s: lao tới không kêu" % key)
	if ES.ATTACK.has(key):
		check(ES.ATTACK[key][0] in played(), "%s: ra đòn không có tiếng (%s)" % [key, played()])
	if not boss and key != "swamp_brood_egg":
		e.hp = 0.1
		reset()
		e._die(Vector3.FORWARD)
		check(ES.PURIFY in played(), "%s: thanh tẩy không có tiếng (%s)" % [key, played()])
	if is_instance_valid(e):
		e.queue_free()
	for c in world.get_children():
		c.queue_free()
	await process_frame


func _specials(world: Node3D) -> void:
	# giáp trước Bọ giáp: chém mặt → tiếng giáp; chém lưng → tiếng vỏ
	var b := _spawn(world, "res://entities/enemies/forest/armored_beetle.gd")
	await process_frame
	b.hp = 9999.0
	reset()
	b.take_hit(10.0, -b.forward())
	check(ES.ARMOR in played() and not ES.SHELL in played(), "Bọ giáp: chém mặt phải ra tiếng giáp (%s)" % [played()])
	reset()
	b.take_hit(10.0, b.forward())
	check(ES.SHELL in played() and not ES.ARMOR in played(), "Bọ giáp: chém lưng phải ra tiếng vỏ (%s)" % [played()])
	# Nhân Sư Hộ Mộ: đánh thường → tiếng thân; đang có Giáp Bão Cát → tiếng giáp
	var ns := _spawn(world, "res://entities/enemies/desert/desert_winged_sphinx.gd")
	await process_frame
	ns.hp = 290.0
	reset()
	ns.take_hit(5.0, Vector3.FORWARD)
	check(ES.FLESH in played(), "Nhân Sư: trúng đòn không có tiếng (%s)" % [played()])
	ns.set("_sand_shroud_active", true)
	reset()
	ns.take_hit(5.0, Vector3.FORWARD)
	check(ES.ARMOR in played(), "Nhân Sư: giáp bão cát đỡ đòn phải ra tiếng giáp (%s)" % [played()])
	# Sói tru
	var w := _spawn(world, "res://entities/enemies/forest/night_wolf.gd")
	await process_frame
	reset()
	w.call("_start_howl")
	check(ES.HOWL in played(), "Sói: tru không có tiếng")
	# Đòn riêng gọi thẳng trong script của loài
	reset()
	w.call("_pounce")
	check(ES.SWIPE in played(), "Sói: vồ không có tiếng vung vuốt")
	var sc := _spawn(world, "res://entities/enemies/desert/desert_scorpion.gd")
	var mo := _spawn(world, "res://entities/enemies/mountain/mountain_mole.gd")
	var cr := _spawn(world, "res://entities/enemies/swamp/swamp_mud_croc.gd")
	var ph := _spawn(world, "res://entities/enemies/swamp/swamp_moss_phantom.gd")
	await process_frame
	for e: ForestEnemy in [sc, mo]:
		reset()
		e.call("_emerge")
		check(ES.SAND in played(), "%s: trồi lên không có tiếng cát" % e.display_name)
	reset()
	cr.call("_emerge")
	check(not ES.SAND in played(), "Cá sấu trồi khỏi bùn thì không có tiếng cát")
	reset()
	ph.call("phase_out", Vector3.FORWARD)
	check(ES.GHOST in played(), "Bóng Rêu: hóa sương không có tiếng")
	# Đợt 3: tiếng gọi thẳng trong script – [script, hàm, tham số, tiếng phải có]
	for c: Array in [
		["mountain/mountain_prism_tortoise", "flip", [], ES.CRYSTAL],
		["mountain/mountain_crystal_golem", "_reflect_shard", [Vector3.FORWARD], ES.CRYSTAL],
		["mountain/mountain_bat", "_drop", [false], ES.SCREECH],
		["mountain/mountain_lodestone_mite", "_windup_start", [], ES.ZAP],
		["desert/desert_beacon_eye", "_windup_start", [], ES.POWER],
		["desert/desert_sun_jelly", "_windup_start", [], ES.POWER],
		["desert/desert_glass_hopper", "flip", [], ES.CRYSTAL],
		["desert/desert_storm_wisp", "_purify_model", [Vector3.FORWARD], ES.MIST],
		["desert/desert_sandstorm_wraith", "_blink_vanish", [], ES.MIST],
		["desert/desert_dune_cobra", "_crumble", [], ES.MIST],
		["forest/rhino_beetle", "_land", [], ES.PUNCH],
		["swamp/swamp_bloat_drifter", "_windup_start", [], ES.SQUELCH],
		["swamp/swamp_brood_egg", "_stomped", [], ES.SQUELCH],
		["swamp/swamp_leech", "_start_latch", [], ES.SQUELCH],
		["swamp/swamp_mire_blob", "_split", [Vector3.FORWARD], ES.SQUELCH],
		["swamp/swamp_mirage_wisp", "_pop", [], ES.MIST],
		["swamp/swamp_poison_frog", "_surface", [], ES.CROAK],
		["swamp/swamp_poison_frog", "_windup_start", [], ES.CROAK],
		["swamp/swamp_mire_blob", "_set_state", [ForestEnemy.State.WINDUP], ES.CROAK],
	]:
		var q := _spawn(world, "res://entities/enemies/%s.gd" % c[0])
		if c[0] == "mountain/mountain_bat":
			q.set("_hanging", true)
		await process_frame
		reset()
		q.callv(c[1], c[2])
		check(c[3] in played(), "%s.%s: thiếu tiếng %s (%s)" % [c[0], c[1], c[3], played()])
		if is_instance_valid(q):
			q.queue_free()
	# Đòn có thời điểm: vào ATTACK rồi chạy `_attack_update` tới lúc trúng
	for c: Array in [["desert/desert_sandstone_golem", ES.PUNCH], ["mountain/mountain_crystal_golem", ES.PUNCH],
			["mountain/mountain_lava_golem", ES.PUNCH], ["mountain/mountain_prism_tortoise", ES.PUNCH],
			["swamp/swamp_lantern_keeper", ES.ZAP]]:
		var q := _spawn(world, "res://entities/enemies/%s.gd" % c[0])
		await process_frame
		q.call("_attack_start")
		q.set("_state_time", 0.2)
		reset()
		q.call("_attack_update", 0.016)
		check(c[1] in played(), "%s: ra đòn thiếu tiếng %s (%s)" % [c[0], c[1], played()])
		q.queue_free()
	# Bọc Bùn con thanh hơn con lớn
	var m := _spawn(world, "res://entities/enemies/swamp/swamp_mire_blob.gd")
	await process_frame
	var big := float(ES.row(m)[1])
	m.size_class = ForestEnemy.SizeClass.SMALL
	check(float(ES.row(m)[1]) > big, "Bọc Bùn con phải thanh hơn con lớn")
	# cả đàn cùng thấy Foxy: chỉ kêu một tiếng
	reset()
	ES.detect(b)
	var t0: int = (_am.get("_last_play_ms") as Dictionary)[ES.ALERT]
	ES.detect(w)
	check((_am.get("_last_play_ms") as Dictionary)[ES.ALERT] == t0, "cả đàn thấy Foxy cùng lúc phải gộp một tiếng")
