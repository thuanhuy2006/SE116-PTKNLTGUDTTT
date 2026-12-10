class_name WeaponSkills
extends RefCounted

## Cây kỹ năng vũ khí (12/2026). Mỗi vũ khí một cây: ô "basic" (combo 3 đòn / Súng bắn liên tục) mở sẵn, mọi ô khác
## phải trả nguyên liệu (`GameMaterials`) để mở; ô bên phải chỉ mở được khi các ô `req` (bên trái) đã mở.
## Chưa mở ô chỉ số / Hold+ thì vũ khí yếu hơn (`Foxy3D._apply_skill_stats`) – mở hết cây = sức mạnh đầy đủ (số trong Foxy3D).
##
## Định giá (`tools/material_budget.gd` đo nguyên liệu từng map):
## - 85% giá cây = nguyên liệu của map mà vũ khí đó mới có (Kiếm – Rừng Hổ phách, Quạt – Sa mạc Ngọc sa thạch,
##   Súng – Đầm lầy Vảy đầm), đúng bằng lượng nhặt được ở KHU CHÍNH map đó (đã trừ phần 15% của vũ khí trước).
## - 15% còn lại (ô Hold+) = nguyên liệu của map sau → qua map sau là mở đủ cây.
## - Búa (vũ khí cuối): toàn bộ Đá hỏa tinh, khám phá ~75% map Núi là mở đủ.
##
## Khóa chỉ có hiệu lực khi chơi thật (SceneTree không có script riêng) và KHÔNG ở chế độ Vô tận; autotest (--script)
## mở hết, trừ khi SceneTree có meta "skill_tree_test".
## Lưu: SaveManager mục "skills"/"unlocked" = ["Sword/e", …]. Chơi mới (`GameManager.reset_progress`) xóa.

const SAVE_SECTION := "skills"
const SAVE_KEY := "unlocked"
## Nhóm node được báo khi cây đổi (gọi `_on_weapon_skills_changed()`) – Foxy3D, túi đồ
const LISTENER_GROUP := "weapon_skills_listener"

const WEAPONS := [&"Sword", &"Fan", &"Gun", &"Hammer"]
## Cờ đã nhận vũ khí trong save (Kiếm có sẵn)
const WEAPON_FLAG := {&"Sword": "", &"Fan": "weapon_fan", &"Gun": "weapon_gun", &"Hammer": "weapon_hammer"}
const WEAPON_NAME := {&"Sword": "Kiếm", &"Fan": "Quạt", &"Gun": "Súng", &"Hammer": "Búa"}

## Hệ số khi CHƯA mở ô tương ứng (mở rồi = 1). Foxy3D nhân vào số gốc.
const POWER_LOCKED := 0.75        # Kiếm / Búa / Quạt: sát thương
const FAN_PUSH_LOCKED := 0.7      # Quạt: lực đẩy
const HOLD_LOCKED := 0.5          # Kiếm sóng chém / Quạt gió nặng / Súng Kameha
const HAMMER_TIER_LOCKED := 2     # Búa: tích lực tối đa mức 2 khi chưa mở Hold+
const GUN_FIRE_INTERVAL_LOCKED := 0.20
const GUN_AMMO_LOCKED := 12
const GUN_RELOAD_LOCKED := 1.4

## Mỗi ô: id, tên, mô tả ngắn (dưới ô vuông), mô tả, giá {loại: số}, ô cần mở trước, vị trí trên lưới (cột, hàng – UI vẽ theo).
## Bố cục: basic → E → R ; basic → Chém lướt → ô chỉ số … ; Chém lướt → Hold → Hold+.
## Ô cha luôn nằm giữa (theo hàng) các ô con của nó; R cùng hàng E, cột cuối cùng cột Hold+.
const TREES := {
	&"Sword": [
		{"id": "basic", "name": "Combo kiếm", "short": "Chuỗi chém 3 nhát", "desc": "Chuỗi chém 3 nhát. Chưa mở Lưỡi bén thì chỉ đạt 75% sát thương.", "cost": {}, "req": [], "pos": Vector2(0, 1.5)},
		{"id": "e", "name": "Bão kiếm (E)", "short": "Vòng bão kiếm quanh mình", "desc": "Mở chiêu E: vòng bão kiếm quét quanh Foxy.", "cost": {"amber": 19}, "req": ["basic"], "pos": Vector2(1, 0)},
		{"id": "ult", "name": "Tàu ma (R)", "short": "2 tàu ma càn quét", "desc": "Mở chiêu cuối: gọi 2 tàu ma càn quét rồi kết liễu.", "cost": {"amber": 58}, "req": ["e"], "pos": Vector2(3, 0)},
		{"id": "dash", "name": "Chém lướt", "short": "Lướt rồi lao chém", "desc": "Bấm chém trong lúc lướt để lao chém.", "cost": {"amber": 14}, "req": ["basic"], "pos": Vector2(1, 3)},
		{"id": "power", "name": "Lưỡi bén", "short": "Sát thương 75% → 100%", "desc": "Sát thương kiếm từ 75% lên 100%.", "cost": {"amber": 33}, "req": ["dash"], "pos": Vector2(2, 2)},
		{"id": "hold", "name": "Sóng chém (Hold)", "short": "Giữ chuột: sóng chém", "desc": "Giữ chuột trái để tụ lực rồi phóng sóng chém. Chỉ đạt 50% sức mạnh tới khi mở Sóng chém+.", "cost": {"amber": 24}, "req": ["dash"], "pos": Vector2(2, 4)},
		{"id": "hold_plus", "name": "Sóng chém+", "short": "Sóng chém đủ sức", "desc": "Sóng chém đạt đủ sức mạnh. Cần Ngọc sa thạch của Sa mạc.", "cost": {"sand_gem": 26}, "req": ["hold"], "pos": Vector2(3, 4)},
	],
	&"Fan": [
		{"id": "basic", "name": "Combo quạt", "short": "Chuỗi quạt 3 nhát", "desc": "Chuỗi quạt 3 nhát, thổi đẩy quái và phản đạn. Chưa mở Lưỡi gió / Gió mạnh thì sát thương 75%, lực đẩy 70%.", "cost": {}, "req": [], "pos": Vector2(0, 1.5)},
		{"id": "e", "name": "Lốc xoáy (E)", "short": "Lốc hút, nhấc bổng quái", "desc": "Mở chiêu E: lốc xoáy hút và nhấc bổng quái.", "cost": {"sand_gem": 19}, "req": ["basic"], "pos": Vector2(1, 0)},
		{"id": "ult", "name": "Rồng Gió (R)", "short": "Rồng Gió cuốn quái", "desc": "Mở chiêu cuối: Rồng Gió cuốn quái rồi nổ tung.", "cost": {"sand_gem": 55}, "req": ["e"], "pos": Vector2(3, 0)},
		{"id": "dash", "name": "Chém lướt", "short": "Lướt rồi lao quạt", "desc": "Bấm quạt trong lúc lướt để lao quạt.", "cost": {"sand_gem": 13}, "req": ["basic"], "pos": Vector2(1, 3)},
		{"id": "blade", "name": "Lưỡi gió", "short": "Sát thương 75% → 100%", "desc": "Sát thương quạt từ 75% lên 100%.", "cost": {"sand_gem": 21}, "req": ["dash"], "pos": Vector2(2, 2)},
		{"id": "gust", "name": "Gió mạnh", "short": "Lực đẩy 70% → 100%", "desc": "Lực đẩy của quạt từ 70% lên 100% (quái văng xa hơn, đập vách mạnh hơn).", "cost": {"sand_gem": 21}, "req": ["blade"], "pos": Vector2(3, 2)},
		{"id": "hold", "name": "Gió nặng (Hold)", "short": "Giữ chuột: gió nặng", "desc": "Giữ chuột trái để tụ một luồng gió nặng. Chỉ đạt 50% sức mạnh tới khi mở Gió nặng+.", "cost": {"sand_gem": 21}, "req": ["dash"], "pos": Vector2(2, 4)},
		{"id": "hold_plus", "name": "Gió nặng+", "short": "Gió nặng đủ sức", "desc": "Gió nặng đạt đủ sức mạnh. Cần Vảy đầm của Đầm lầy.", "cost": {"swamp_scale": 26}, "req": ["hold"], "pos": Vector2(3, 4)},
	],
	&"Gun": [
		{"id": "basic", "name": "Bắn liên tục", "short": "Giữ chuột bắn liên tục", "desc": "Giữ chuột trái để bắn liên tục. Chưa nâng cấp: 0,20 s/viên, băng 12 viên, nạp đạn 1,4 s.", "cost": {}, "req": [], "pos": Vector2(0, 1.25)},
		{"id": "e", "name": "Đạn đại bác (E)", "short": "Bật / tắt đạn nổ lan", "desc": "Nhấn nhanh E để bật / tắt đạn đại bác nổ lan.", "cost": {"swamp_scale": 9}, "req": ["basic"], "pos": Vector2(1, 0)},
		{"id": "ult", "name": "Phân thân (R)", "short": "Phân thân + Kameha", "desc": "Mở chiêu cuối: phân thân cùng bắn rồi xả Kameha lớn.", "cost": {"swamp_scale": 30}, "req": ["e"], "pos": Vector2(3, 0)},
		{"id": "dash", "name": "Lướt bắn", "short": "Lướt rồi bắn", "desc": "Bấm bắn trong lúc lướt để lướt bắn.", "cost": {"swamp_scale": 6}, "req": ["basic"], "pos": Vector2(1, 2.5)},
		{"id": "trigger", "name": "Cò nhẹ", "short": "0,20 → 0,13 s/viên", "desc": "Tốc bắn từ 0,20 lên 0,13 s/viên.", "cost": {"swamp_scale": 23}, "req": ["dash"], "pos": Vector2(2, 1)},
		{"id": "mag", "name": "Băng đạn lớn", "short": "Băng 12 → 20 viên", "desc": "Băng đạn từ 12 lên 20 viên.", "cost": {"swamp_scale": 23}, "req": ["dash"], "pos": Vector2(2, 2)},
		{"id": "reload", "name": "Nạp nhanh", "short": "Nạp 1,4 → 0,85 s", "desc": "Thời gian nạp đạn từ 1,4 xuống 0,85 s.", "cost": {"swamp_scale": 23}, "req": ["dash"], "pos": Vector2(2, 3)},
		{"id": "hold", "name": "Kameha (Hold)", "short": "Giữ E: tia Kameha", "desc": "Giữ E để tụ tia Kameha. Chỉ đạt 50% sức mạnh tới khi mở Kameha+.", "cost": {"swamp_scale": 12}, "req": ["dash"], "pos": Vector2(2, 4)},
		{"id": "hold_plus", "name": "Kameha+", "short": "Kameha đủ sức", "desc": "Tia Kameha đạt đủ sức mạnh. Cần Đá hỏa tinh của Núi đá.", "cost": {"fire_stone": 22}, "req": ["hold"], "pos": Vector2(3, 4)},
	],
	&"Hammer": [
		{"id": "basic", "name": "Combo búa", "short": "Chuỗi đập 3 nhát", "desc": "Chuỗi đập 3 nhát, đòn 2 dựng tường đá. Chưa mở Sức nặng thì chỉ đạt 75% sát thương.", "cost": {}, "req": [], "pos": Vector2(0, 1.5)},
		{"id": "e", "name": "Sóng chấn (E)", "short": "Chuỗi nổ chấn động", "desc": "Mở chiêu E: chuỗi nổ chấn động lan về phía trước.", "cost": {"fire_stone": 107}, "req": ["basic"], "pos": Vector2(1, 0)},
		{"id": "ult", "name": "Thần Lôi (R)", "short": "Thức tỉnh Thần Lôi", "desc": "Mở chiêu cuối: thức tỉnh Thần Lôi, đòn búa kèm sét.", "cost": {"fire_stone": 284}, "req": ["e"], "pos": Vector2(3, 0)},
		{"id": "dash", "name": "Chém lướt búa", "short": "Lướt rồi lao đập", "desc": "Bấm đập trong lúc lướt để lao đập.", "cost": {"fire_stone": 71}, "req": ["basic"], "pos": Vector2(1, 3)},
		{"id": "power", "name": "Sức nặng", "short": "Sát thương 75% → 100%", "desc": "Sát thương búa từ 75% lên 100%.", "cost": {"fire_stone": 142}, "req": ["dash"], "pos": Vector2(2, 2)},
		{"id": "hold", "name": "Tích lực (Hold)", "short": "Giữ chuột: tích lực", "desc": "Giữ chuột trái để tích lực rồi đập. Chỉ tích tới mức 2 tới khi mở Tích lực+.", "cost": {"fire_stone": 106}, "req": ["dash"], "pos": Vector2(2, 4)},
		{"id": "hold_plus", "name": "Tích lực+", "short": "Mở tích lực mức 3", "desc": "Mở mức tích lực 3 (đập mạnh nhất).", "cost": {"fire_stone": 142}, "req": ["hold"], "pos": Vector2(3, 4)},
	],
}

static var _unlocked := {}
static var _loaded := false


## Ảnh kỹ năng thật: "Weapon/id" → đường dẫn Texture2D (vd "Sword/e": "res://assets/ui/skills/sword_e.png").
## Ô chưa có ảnh thì UI vẽ tạm hình nguyên liệu của ô đó (giá) – ô Cơ bản lấy nguyên liệu chính của vũ khí.
const ICONS := {}
const WEAPON_MATERIAL := {&"Sword": "amber", &"Fan": "sand_gem", &"Gun": "swamp_scale", &"Hammer": "fire_stone"}


# ---------- tra cứu ----------

static func nodes(weapon: StringName) -> Array:
	return TREES.get(weapon, [])


## Ảnh kỹ năng (null = chưa có, dùng hình nguyên liệu tạm)
static func icon_texture(weapon: StringName, id: String) -> Texture2D:
	var path := str(ICONS.get("%s/%s" % [weapon, id], ""))
	if path != "" and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


## Nguyên liệu dùng làm hình tạm của ô
static func placeholder_material(weapon: StringName, id: String) -> String:
	var cost: Dictionary = node(weapon, id).get("cost", {})
	for k in cost:
		return str(k)
	return str(WEAPON_MATERIAL.get(weapon, "amber"))


static func node(weapon: StringName, id: String) -> Dictionary:
	for n in nodes(weapon):
		if n["id"] == id:
			return n
	return {}


static func _key(weapon: StringName, id: String) -> String:
	return "%s/%s" % [weapon, id]


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func _save_manager() -> Node:
	var t := _tree()
	return t.root.get_node_or_null("SaveManager") if t else null


## Khóa có hiệu lực không: chơi thật (không phải autotest --script) và không ở chế độ Vô tận
static func enforced() -> bool:
	var t := _tree()
	if t == null:
		return false
	if t.get_script() != null and not t.has_meta("skill_tree_test"):
		return false
	var erm := t.root.get_node_or_null("EndlessRunManager")
	if erm != null and bool(erm.get("is_active")):
		return false
	return true


## Cây kỹ năng đã mở chưa: cần Bí kíp Hộ Vệ (Bác Thợ Rèn trao sau khi cứu sóc – SaveManager progress/skill_book).
## Khóa không áp dụng (autotest, Vô tận) thì luôn mở.
static func tree_available() -> bool:
	if not enforced():
		return true
	var sm := _save_manager()
	return sm != null and sm.call("get_value", "progress", "skill_book", false) == true


## Đã nhận vũ khí chưa (Kiếm có sẵn)
static func has_weapon(weapon: StringName) -> bool:
	var flag: String = WEAPON_FLAG.get(weapon, "")
	if flag == "":
		return true
	var sm := _save_manager()
	return sm != null and bool(sm.call("get_value", "progress", flag, false))


# ---------- trạng thái ----------

static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_unlocked.clear()
	var sm := _save_manager()
	if sm == null:
		return
	var arr = sm.call("get_value", SAVE_SECTION, SAVE_KEY, [])
	if arr is Array:
		for k in arr:
			_unlocked[str(k)] = true


## Nạp lại từ save (GameManager._load_progress)
static func load_saved() -> void:
	_loaded = false
	_ensure_loaded()


## Ô đã mở chưa (theo save – không xét `enforced`)
static func owned(weapon: StringName, id: String) -> bool:
	if id == "basic":
		return true
	_ensure_loaded()
	return _unlocked.has(_key(weapon, id))


## Ô có hiệu lực trong trận không: đã mở, hoặc khóa không áp dụng (autotest / Vô tận)
static func is_unlocked(weapon: StringName, id: String) -> bool:
	return not enforced() or owned(weapon, id)


static func count_owned(weapon: StringName) -> int:
	var n := 0
	for nd in nodes(weapon):
		if owned(weapon, nd["id"]):
			n += 1
	return n


## Các ô cần mở trước đều đã mở
static func reqs_met(weapon: StringName, id: String) -> bool:
	for r in node(weapon, id).get("req", []):
		if not owned(weapon, str(r)):
			return false
	return true


static func can_afford(weapon: StringName, id: String) -> bool:
	var cost: Dictionary = node(weapon, id).get("cost", {})
	for k in cost:
		if GameMaterials.count(str(k)) < int(cost[k]):
			return false
	return true


## [mở được không, lý do khi không mở được]
static func check(weapon: StringName, id: String) -> Array:
	if node(weapon, id).is_empty():
		return [false, "Không có kỹ năng này"]
	if not tree_available():
		return [false, "Cần Bí kíp Hộ Vệ"]
	if not has_weapon(weapon):
		return [false, "Chưa có %s" % WEAPON_NAME.get(weapon, "")]
	if owned(weapon, id):
		return [false, "Đã mở"]
	if not reqs_met(weapon, id):
		var names: Array = []
		for r in node(weapon, id).get("req", []):
			if not owned(weapon, str(r)):
				names.append(str(node(weapon, str(r)).get("name", r)))
		return [false, "Cần mở trước: " + ", ".join(names)]
	if not can_afford(weapon, id):
		return [false, "Chưa đủ nguyên liệu"]
	return [true, ""]


## Mở ô: trừ nguyên liệu, lưu, báo các node trong LISTENER_GROUP. Trả về true nếu mở được.
static func unlock(weapon: StringName, id: String) -> bool:
	if not bool(check(weapon, id)[0]):
		return false
	var cost: Dictionary = node(weapon, id).get("cost", {})
	for k in cost:
		GameMaterials.add(str(k), -int(cost[k]))
	_unlocked[_key(weapon, id)] = true
	_save()
	_notify()
	return true


## Đặt thẳng trạng thái một ô (debug / test) – không trừ nguyên liệu
static func set_owned(weapon: StringName, id: String, on: bool) -> void:
	_ensure_loaded()
	if on:
		_unlocked[_key(weapon, id)] = true
	else:
		_unlocked.erase(_key(weapon, id))
	_save()
	_notify()


## Chơi mới: khóa lại hết
static func reset_all() -> void:
	_loaded = true
	_unlocked.clear()
	_save()
	_notify()


static func _save() -> void:
	var sm := _save_manager()
	if sm:
		sm.call("set_value", SAVE_SECTION, SAVE_KEY, _unlocked.keys())


static func _notify() -> void:
	var t := _tree()
	if t:
		t.call_group(LISTENER_GROUP, "_on_weapon_skills_changed")


## Tổng giá cả cây theo loại nguyên liệu (để kiểm tra / hiển thị)
static func total_cost(weapon: StringName) -> Dictionary:
	var d := {}
	for nd in nodes(weapon):
		for k in nd["cost"]:
			d[k] = int(d.get(k, 0)) + int(nd["cost"][k])
	return d
