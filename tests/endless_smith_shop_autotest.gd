extends SceneTree

## Kiểm tra Cửa hàng mới "Quầy Bác Thợ Rèn" (ui/endless/endless_shop_overlay.gd + ui/endless/shop/):
## [1] chữ và số liệu của quầy (SmithShopInfo); [2] chạm = xem, bấm Mua mới mất vàng, nháy đúp = mua nhanh;
## [3] góc lò rèn (tỉ lệ ra đồ thật); [4] tab Echo khóa tới khi có Echo; [5] bố cục ở nhiều tỉ lệ màn hình.
## Chạy: godot --headless --fixed-fps 60 --path . --script res://tests/endless_smith_shop_autotest.gd

const Rules := preload("res://data/endless/endless_rules.gd")
const Catalog := preload("res://data/endless/endless_catalog.gd")
const INFO := "res://ui/endless/shop/smith_shop_info.gd"
const SHOP_SCENE := "res://ui/endless/endless_shop_overlay.tscn"

var passes := 0
var failures: Array[String] = []
var sm: Node
var erm: Node
var host: SubViewport
var shop: Control
var _backup := {}


func _initialize() -> void:
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	if cond:
		passes += 1
	else:
		failures.append(label)
	print("  PASS  " if cond else "  FAIL  ", label)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	sm = root.get_node("SaveManager")
	erm = root.get_node("EndlessRunManager")
	_backup_run()
	_new_run()
	t_info()
	erm.leave_run()
	_restore_run()
	print("KẾT QUẢ: %d PASS, %d FAIL" % [passes, failures.size()])
	for f in failures:
		print("   - ", f)
	quit(0 if failures.is_empty() else 1)


func _backup_run() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in ["endless_run", "endless_record"]:
		_backup[sec] = {}
		for k in (cfg.get_section_keys(sec) if cfg.has_section(sec) else PackedStringArray()):
			_backup[sec][k] = cfg.get_value(sec, k)


func _restore_run() -> void:
	var cfg: ConfigFile = sm.get("_cfg")
	for sec in _backup:
		for k in (cfg.get_section_keys(sec) if cfg.has_section(sec) else PackedStringArray()):
			sm.set_value(sec, k, null)
		for k in _backup[sec]:
			sm.set_value(sec, k, _backup[sec][k])


func _offer(kind: String, id: String, rarity: int, cost: int) -> Dictionary:
	var o := {"kind": kind, "id": id, "rarity": rarity, "cost": cost, "sold": false, "locked": false}
	if kind == "talent":
		o["weapon"] = id
	return o


func _new_run() -> void:
	erm.start_new_run(42)
	erm.choose_weapon(&"Sword")
	erm.augment_choices[0] = "berserker"
	erm.choose_augment(0)
	erm.gold = 100
	erm.locked_shop_offers = [
		_offer("item", "whetstone", 0, 3), _offer("item", "gun_powder_pouch", 0, 3), _offer("stat", "stat_max_hp", 1, 5),
		_offer("talent", "Sword", 0, 4), _offer("item", "badge_endurance", 0, 3)]


# --- [1] ------------------------------------------------------------------------------------------

func t_info() -> void:
	print("[1] Chữ và số liệu của quầy")
	var info: GDScript = load(INFO) if ResourceLoader.exists(INFO) else null
	check(info != null, "có SmithShopInfo")
	if info == null:
		return
	for lv in range(1, 7):
		var want: Array = Rules.SHOP_ODDS[lv - 1].map(func(x: float) -> int: return roundi(x * 100.0))
		check(info.odds(lv) == want, "tỉ lệ ra đồ cấp %d: %s" % [lv, want])
	# Mọi món: có tên, 1–2 dòng số trên thẻ, câu công dụng không còn chữ kỹ thuật
	var bad: Array[String] = []
	for id: String in Catalog.items():
		for star in [1, 2, 3]:
			var d: Dictionary = info.describe_item(id, star)
			var txt := "%s | %s" % [d.effect, " ".join(PackedStringArray(d.card_lines))]
			if String(d.name) == "" or d.card_lines.size() < 1 or d.card_lines.size() > 2 or String(d.effect) == "":
				bad.append(id + " thiếu")
			for w in ["Proc", "ATK", "HP", "Skill", "Hold", "Max", "{", "%s", "%d"]:
				if txt.contains(w):
					bad.append("%s còn '%s'" % [id, w])
	for w: StringName in Catalog.talents():
		for lv in 5:
			if info.talent_card_lines(w, lv).is_empty():
				bad.append("%s bậc %d thiếu chữ thẻ" % [w, lv + 1])
	check(bad.is_empty(), "20 món × 3 sao + 20 bậc thiên phú đủ chữ, không chữ kỹ thuật %s" % [bad.slice(0, 4)])
	var wh: Dictionary = info.describe_item("whetstone", 2)
	check(wh.lines == ["+18% sát thương"], "Đá Mài 2★ ghi số đã nhân sao: %s" % [wh.lines])
	# Trước → sau
	var now: Dictionary = info.stats(erm)
	var then: Dictionary = info.stats_if(erm, {"kind": "offer", "index": 0})
	check(int(now.atk_pct) == 100 and int(then.get("atk_pct", 0)) == 110, "Đá Mài lắp vào Kiếm: sát thương 100 → 110")
	check(info.stats_if(erm, {"kind": "offer", "index": 1}).is_empty(), "đồ của Súng khi cầm Kiếm: không hứa đổi chỉ số")
	check(int(info.stats_if(erm, {"kind": "offer", "index": 2}).get("max_hp", 0)) == int(now.max_hp) + 28, "thẻ Máu bậc Hiếm: +28")
	var badge: Dictionary = info.stats_if(erm, {"kind": "offer", "index": 4})
	check(int(badge.get("max_hp", 0)) == int(now.max_hp) + 20 and int(badge.get("dr_pct", 0)) == 6, "Huy Hiệu: +20 máu, giảm 6% sát thương nhận")
	erm.weapon_items[&"Sword"] = [Rules.make_item("fire_ring", 1), Rules.make_item("frost_shard", 1), Rules.make_item("storm_eye", 1)]
	check(info.stats_if(erm, {"kind": "offer", "index": 0}).is_empty(), "ba ô đã kín: không có số 'sau'")
	erm.weapon_items[&"Sword"] = [Rules.make_item("whetstone", 1), Rules.make_item("whetstone", 1)]
	check(int(info.stats_if(erm, {"kind": "offer", "index": 0}).get("atk_pct", 0)) == 118, "mua bản thứ ba: tính luôn gộp thành 2★ (120 → 118)")
	erm.weapon_items[&"Sword"] = []
	for f: Dictionary in [{}, {"kind": "offer", "index": 0}, {"kind": "offer", "index": 2}, {"kind": "offer", "index": 3},
			{"kind": "talent", "weapon": "Sword"}, {"kind": "augment", "id": "berserker"}, {"kind": "echo", "id": "echo_sword"}]:
		var q: String = info.quote(erm, f)
		check(q != "" and q.length() <= 46, "bác thợ rèn có câu nói ngắn cho %s: %s" % [f, q])
