@tool
extends RefCounted

## Tiếng của quái (12/2026): bảng tiếng theo từng loài + vài hàm tĩnh. `ForestEnemy` gọi ở các chỗ chung (trúng đòn,
## phát hiện Foxy, báo đòn, được thanh tẩy), nên quái mới chỉ cần thêm MỘT dòng vào `VOICE`.
## Ít file, dùng lại nhiều: mỗi loài đổi cao độ + âm lượng của vài chục tiếng gốc (các hằng số dưới đây).
## Nạp bằng `preload` (không `class_name`) để test chạy bằng `--script` biên dịch được.

const FLESH := &"enemy_hit_flesh"
const SHELL := &"enemy_hit_shell"
const STONE := &"enemy_hit_stone"
const SLIME := &"enemy_hit_slime"
const ARMOR := &"hit_armor"
const ALERT := &"enemy_alert"
const WINDUP := &"enemy_windup"
const PURIFY := &"enemy_purify"
const BEAST := &"voice_beast"
const SQUEAK := &"voice_squeak"
const CHITTER := &"voice_chitter"
const HISS := &"voice_hiss"
const HOWL := &"voice_howl"
const GHOST := &"voice_ghost"
const GROAN := &"voice_stone"
const BUZZ := &"wing_buzz"
const FLAP := &"wing_flap"
const BITE := &"enemy_bite"
const SWIPE := &"sword_swing"
const CHARGE := &"enemy_charge"
const ROLL := &"enemy_roll"
const SAND := &"sand_burst"
const SCREECH := &"voice_screech"
const PUNCH := &"ground_punch"
const SQUELCH := &"slime_squelch"
const ZAP := &"electric_zap"
const POWER := &"magic_charge"
const CRYSTAL := &"crystal_shatter"
const FIRE := &"fire_breath"
const MIST := &"mist_vanish"
const SIZZLE := &"poison_sizzle"
const ROAR_ELDERROOT := &"roar_elderroot"
const ROAR_MOTH := &"roar_moth"
const CROAK := &"voice_croak"
const SUPERNOVA := &"supernova_charge"

## tên file script → [tiếng thân, cao độ, dB, cao độ khi giáp chặn (0 = không có tiếng giáp), dB khi chặn, giọng, cao độ, dB]
const VOICE: Dictionary = {
	# Rừng
	"rabbit": [FLESH, 1.25, -4.0, 0.0, 0.0, SQUEAK, 1.0, -3.0],
	"bee": [SHELL, 1.45, -6.0, 0.0, 0.0, &"", 1.0, 0.0],
	"boar": [FLESH, 0.8, -1.0, 0.0, 0.0, BEAST, 1.0, 0.0],
	"armored_beetle": [SHELL, 0.9, -2.0, 1.0, -1.0, CHITTER, 0.8, -3.0],
	"spider": [SHELL, 1.25, -4.0, 0.0, 0.0, HISS, 1.4, -5.0],
	"shadow_spider": [SHELL, 1.15, -4.0, 0.0, 0.0, HISS, 1.25, -5.0],
	"night_wolf": [FLESH, 0.9, -1.0, 0.0, 0.0, BEAST, 1.25, -2.0],
	"rhino_beetle": [SHELL, 0.7, 0.0, 0.8, -1.0, CHITTER, 0.6, 0.0],
	"beetle_larva": [SHELL, 1.6, -7.0, 0.0, 0.0, CHITTER, 1.6, -7.0],
	"sickle_mantis": [SHELL, 1.1, -3.0, 0.0, 0.0, CHITTER, 1.2, -3.0],
	"spore_puff": [SLIME, 1.2, -5.0, 0.0, 0.0, &"", 1.0, 0.0],
	"thorn_seer": [SLIME, 1.1, -4.0, 0.0, 0.0, &"", 1.0, 0.0],
	"lamp_snuffer": [SLIME, 1.0, -4.0, 0.0, 0.0, &"", 1.0, 0.0],
	"light_eater": [SHELL, 1.35, -5.0, 0.0, 0.0, BUZZ, 0.95, -2.0],
	"bramble_warden": [FLESH, 0.75, -2.0, 1.1, -4.0, &"", 1.0, 0.0],
	# Sa mạc
	"desert_scarab": [SHELL, 1.35, -5.0, 0.0, 0.0, CHITTER, 1.35, -6.0],
	"desert_sand_viper": [FLESH, 1.15, -3.0, 0.0, 0.0, HISS, 1.2, -2.0],
	"desert_ash_adder": [FLESH, 1.1, -3.0, 0.0, 0.0, HISS, 1.0, -3.0],
	"desert_dune_cobra": [FLESH, 0.75, 0.0, 0.0, 0.0, HISS, 0.7, 0.0],
	"desert_scorpion": [SHELL, 1.0, -2.0, 1.2, -3.0, CHITTER, 0.9, -3.0],
	"desert_sandstone_golem": [STONE, 0.8, 0.0, 0.7, 0.0, GROAN, 1.0, 0.0],
	"desert_mirror_mite": [SHELL, 1.2, -3.0, 1.5, -3.0, CHITTER, 1.1, -4.0],
	"desert_sand_lizard": [FLESH, 1.0, -2.0, 0.0, 0.0, BEAST, 1.5, -4.0],
	"desert_vulture": [FLESH, 1.15, -4.0, 0.0, 0.0, SCREECH, 1.0, -2.0],
	"desert_sandstorm_wraith": [STONE, 1.4, -5.0, 0.0, 0.0, GHOST, 0.75, 0.0],
	"desert_storm_wisp": [STONE, 1.6, -8.0, 0.0, 0.0, &"", 1.0, 0.0],
	"desert_sun_jelly": [SLIME, 1.3, -4.0, 0.0, 0.0, &"", 1.0, 0.0],
	"desert_glass_hopper": [SHELL, 1.3, -3.0, 1.4, -4.0, CHITTER, 1.4, -5.0],
	"desert_dune_maw": [FLESH, 0.7, -1.0, 0.0, 0.0, BEAST, 0.75, -2.0],
	"desert_beacon_eye": [STONE, 1.1, -2.0, 0.0, 0.0, &"", 1.0, 0.0],
	"desert_twin_linker": [SHELL, 1.3, -4.0, 0.0, 0.0, &"", 1.0, 0.0],
	"desert_skull_beast": [STONE, 0.9, -1.0, 0.0, 0.0, &"", 1.0, 0.0],   # bị chặn: `_block_fx` có tiếng riêng
	"desert_sand_sphinx": [STONE, 0.9, -1.0, 0.0, 0.0, &"", 1.0, 0.0],   # bị chặn: `_block_fx` có tiếng riêng
	"desert_winged_sphinx": [FLESH, 0.8, 0.0, 1.0, -1.0, &"", 1.0, 0.0],   # tự gọi trong take_hit; bị chặn = Giáp Bão Cát / lúc tụ Quang Pháo
	"tomb_minion": [SHELL, 1.1, -3.0, 1.1, -4.0, CHITTER, 1.1, -4.0],
	# Đầm lầy
	"swamp_leech": [SLIME, 1.3, -4.0, 0.0, 0.0, &"", 1.0, 0.0],
	"swamp_mire_blob": [SLIME, 0.8, -1.0, 0.0, 0.0, CROAK, 0.65, -4.0],
	"swamp_mud_croc": [FLESH, 0.65, 0.0, 0.8, -2.0, BEAST, 0.6, 0.0],
	"swamp_brood_mother": [SLIME, 0.85, -1.0, 0.0, 0.0, CHITTER, 0.65, -2.0],
	"swamp_brood_egg": [SLIME, 1.5, -5.0, 0.0, 0.0, &"", 1.0, 0.0],
	"swamp_poison_frog": [SLIME, 1.0, -2.0, 0.0, 0.0, &"", 1.0, 0.0],
	"swamp_moss_phantom": [SLIME, 0.9, -3.0, 0.0, 0.0, &"", 1.0, 0.0],
	"swamp_mirage_wisp": [SLIME, 1.4, -6.0, 0.0, 0.0, &"", 1.0, 0.0],
	"swamp_lantern_keeper": [FLESH, 1.2, -5.0, 0.0, 0.0, &"", 1.0, 0.0],
	"swamp_bloat_drifter": [SLIME, 1.1, -3.0, 0.0, 0.0, &"", 1.0, 0.0],
	# Núi
	"mountain_bat": [FLESH, 1.35, -5.0, 0.0, 0.0, SQUEAK, 1.35, -4.0],
	"mountain_mole": [FLESH, 1.1, -4.0, 0.0, 0.0, SQUEAK, 0.75, -2.0],
	"mountain_pangolin": [FLESH, 0.95, -2.0, 0.9, -1.0, BEAST, 0.85, -2.0],
	"mountain_crystal_beast": [STONE, 1.3, -2.0, 1.3, -3.0, &"", 1.0, 0.0],
	"mountain_crystal_golem": [STONE, 0.7, 0.0, 0.8, 0.0, GROAN, 1.15, -1.0],
	"mountain_lava_golem": [STONE, 0.7, 0.0, 0.65, 0.0, GROAN, 0.75, 0.0],
	"mountain_prism_tortoise": [FLESH, 0.8, -1.0, 0.75, 0.0, GROAN, 0.9, -2.0],
	"mountain_spike_roller": [STONE, 1.2, -3.0, 1.1, -3.0, &"", 1.0, 0.0],
	"mountain_lodestone_mite": [STONE, 1.1, -3.0, 1.2, -3.0, &"", 1.0, 0.0],
	"mountain_menhir_caller": [STONE, 1.0, -2.0, 0.0, 0.0, GROAN, 1.35, -3.0],
	"mountain_ember_salamander": [FLESH, 0.95, -2.0, 0.0, 0.0, HISS, 0.85, -3.0],
	# Miniboss / boss (chỉ tiếng trúng đòn – tiếng gầm nằm trong script của chúng)
	"night_moth": [FLESH, 0.95, -2.0, 0.0, 0.0, &"", 1.0, 0.0],
	"pharaoh_mummy_boss": [FLESH, 0.7, 0.0, 0.75, 0.0, &"", 1.0, 0.0],
	"sandstone_golem_boss": [STONE, 0.6, 0.0, 0.6, 0.0, &"", 1.0, 0.0],
	"elderroot_boss": [SHELL, 0.6, 0.0, 0.6, 0.0, &"", 1.0, 0.0],
	"mire_sovereign_boss": [FLESH, 0.6, 0.0, 0.7, 0.0, &"", 1.0, 0.0],
	"red_dragon_boss": [FLESH, 0.55, 0.0, 0.6, 0.0, &"", 1.0, 0.0],
}
## Tiếng lúc RA ĐÒN (vào state ATTACK) cho loài chỉ có một kiểu đòn: tên file script → [tiếng, cao độ, dB].
## Loài nhiều kiểu đòn thì gọi `act()` ngay trong script của nó, đúng lúc đòn đó xảy ra.
const ATTACK: Dictionary = {
	"rabbit": [BITE, 1.35, -5.0],
	"bee": [BUZZ, 1.15, -3.0],
	"boar": [CHARGE, 1.0, 0.0],
	"armored_beetle": [CHARGE, 1.25, -4.0],
	"desert_scarab": [CHARGE, 1.5, -7.0],
	"desert_sand_viper": [BITE, 1.1, -2.0],
	"desert_vulture": [FLAP, 1.1, -4.0],
	"mountain_bat": [FLAP, 1.5, -7.0],
	"mountain_pangolin": [ROLL, 0.9, 0.0],
	"mountain_spike_roller": [ROLL, 1.15, -2.0],
	"mountain_ember_salamander": [FIRE, 1.3, -4.0],
	"swamp_mire_blob": [SQUELCH, 0.9, 0.0],
	"desert_twin_linker": [ZAP, 1.2, -2.0],
}
const DEFAULT_ROW: Array = [FLESH, 1.0, -3.0, 0.0, 0.0, &"", 1.0, 0.0]
## Bọc Bùn con (tách ra từ con lớn, cùng script): thanh hơn, nhỏ tiếng hơn
const MIRE_BLOB_SMALL: Array = [SLIME, 1.5, -6.0, 0.0, 0.0, &"", 1.0, 0.0]
## Kêu lúc LAO TỚI thay vì lúc gồng
const CRY_ON_ATTACK: Array[String] = ["rabbit"]
## Theo cỡ quái (SMALL, MEDIUM, LARGE, ELITE): cao độ và dB của tiếng chung – con lớn trầm và rõ hơn
const SIZE_PITCH: Array[float] = [1.2, 1.0, 0.8, 0.8]
const SIZE_DB: Array[float] = [-7.0, -4.5, -2.0, -2.0]
## Súng bắn ~8 viên / s: bớt to để không lấn các tiếng khác
const GUN_DB := -4.0

static var _rows: Dictionary = {}


static func key_of(e: Node) -> String:
	var s := e.get_script() as Script
	return s.resource_path.get_file().get_basename() if s != null else ""


static func row(e: Node) -> Array:
	var s := e.get_script() as Script
	if not _rows.has(s):
		_rows[s] = VOICE.get(key_of(e), DEFAULT_ROW)
	var r: Array = _rows[s]
	if _size(e) == 0 and is_same(r, VOICE["swamp_mire_blob"]):
		return MIRE_BLOB_SMALL
	return r


## Trúng đòn. `blocked`: giáp / khiên chặn (mất ít máu hoặc không mất)
static func hit(e: Node3D, blocked := false) -> void:
	var r := row(e)
	var extra := GUN_DB if _by_gun(e) else 0.0
	if blocked and float(r[3]) > 0.0:
		Sfx.play_3d(ARMOR, e.global_position, float(r[4]) + extra, 0.06, float(r[3]))
	else:
		Sfx.play_3d(r[0], e.global_position, float(r[2]) + extra - (4.0 if blocked else 0.0), 0.08, float(r[1]))


## Khiên (Sứa Khiên) đỡ hết đòn
static func shield_hit(e: Node3D) -> void:
	Sfx.play_3d(ARMOR, e.global_position, -4.0, 0.06, 1.6)


static func detect(e: Node3D) -> void:
	if e.is_in_group("boss"):
		return
	var i := _size(e)
	Sfx.play_3d(ALERT, e.global_position, minf(SIZE_DB[i], -3.0), 0.05, SIZE_PITCH[i] - 0.05)


static func windup(e: Node3D) -> void:
	if e.is_in_group("boss"):
		return
	var i := _size(e)
	Sfx.play_3d(WINDUP, e.global_position, SIZE_DB[i], 0.04, SIZE_PITCH[i])
	if not key_of(e) in CRY_ON_ATTACK:
		cry(e)


static func attack(e: Node3D) -> void:
	var k := key_of(e)
	if k in CRY_ON_ATTACK:
		cry(e)
	if ATTACK.has(k):
		var a: Array = ATTACK[k]
		if is_same(row(e), MIRE_BLOB_SMALL):
			act(e, a[0], a[1] * 1.5, a[2] - 4.0)
		else:
			act(e, a[0], a[1], a[2])


## Tiếng một động tác riêng (táp, vung, cát bung, hóa sương…) tại chỗ quái
static func act(e: Node3D, id: StringName, pitch := 1.0, db := 0.0) -> void:
	Sfx.play_3d(id, e.global_position, db, 0.06, pitch)


static func purify(e: Node3D) -> void:
	if e.is_in_group("boss"):
		return
	var i := _size(e)
	Sfx.play_3d(PURIFY, e.global_position, SIZE_DB[i] + 2.0, 0.05, SIZE_PITCH[i])


## Tiếng kêu riêng của loài (không có thì thôi)
static func cry(e: Node3D) -> void:
	var r := row(e)
	if r[5] != &"":
		Sfx.play_3d(r[5], e.global_position, float(r[7]), 0.07, float(r[6]))


static func _by_gun(e: Node) -> bool:
	var p := e.get("_player") as Node
	return p != null and p.get("current_weapon") == &"Gun"


static func _size(e: Node) -> int:
	return clampi(int(e.get("size_class")), 0, 3) if "size_class" in e else 3
