class_name WeaponSkills
extends RefCounted

## Cây kỹ năng vũ khí (12/2026). Mỗi vũ khí một cây: ô "basic" (combo 3 đòn / Súng bắn liên tục) mở sẵn, mọi ô khác
## phải trả nguyên liệu (`GameMaterials`) để mở; ô bên phải chỉ mở được khi các ô `req` (bên trái) đã mở.
## Chỉ khóa 4 kỹ năng: E, Hold, Chém lướt, R (Foxy3D.skill_ok) – không có ô chỉ số, vũ khí luôn đủ sức mạnh.
##
## Định giá (`tools/material_budget.gd` đo nguyên liệu từng map):
## - 85% giá cây = nguyên liệu của map mà vũ khí đó mới có (Kiếm – Rừng Hổ phách, Quạt – Sa mạc Ngọc sa thạch,
##   Súng – Đầm lầy Vảy đầm), đúng bằng lượng nhặt được ở KHU CHÍNH map đó (đã trừ phần 15% của vũ khí trước).
## - 15% còn lại (ô Chém lướt) = nguyên liệu của map sau → qua map sau là mở đủ cây.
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

## Mỗi ô: id, tên, mô tả ngắn (dưới ô vuông), mô tả, giá {loại: số}, ô cần mở trước, vị trí trên lưới (cột, hàng – UI vẽ theo).
## Bố cục (12/2026 bản 2 – chỉ khóa 4 kỹ năng, không còn ô chỉ số): basic → E và Hold (CÙNG CỘT 1, E trên – Hold dưới);
## E → R ; Hold → Chém lướt (cùng cột 2). Ô cha nằm giữa các ô con. UI có thêm bố cục dọc (`SkillTreePage.vertical_layout`:
## cột ↔ hàng – E và Hold cùng HÀNG 2).
## Giá: E + Hold + R = nguyên liệu khu chính map mà vũ khí mới có (85%); Chém lướt (15%) trả bằng nguyên liệu map sau.
const TREES := {
	&"Sword": [
		{"id": "basic", "name": "Combo kiếm", "short": "Chuỗi chém 3 nhát", "desc": "Chuỗi chém 3 nhát.", "cost": {}, "req": [], "pos": Vector2(0, 2)},
		{"id": "e", "name": "Bão kiếm (E)", "short": "Vòng bão kiếm quanh mình", "desc": "Mở chiêu E: vòng bão kiếm quét quanh Foxy.", "cost": {"amber": 30}, "req": ["basic"], "pos": Vector2(1, 0.5)},
		{"id": "hold", "name": "Sóng chém (Hold)", "short": "Giữ chuột: sóng chém", "desc": "Giữ chuột trái để tụ lực rồi phóng sóng chém.", "cost": {"amber": 38}, "req": ["basic"], "pos": Vector2(1, 3.5)},
		{"id": "ult", "name": "Tàu ma (R)", "short": "2 tàu ma càn quét", "desc": "Mở chiêu cuối: gọi 2 tàu ma càn quét rồi kết liễu.", "cost": {"amber": 80}, "req": ["e"], "pos": Vector2(2, 0.5)},
		{"id": "dash", "name": "Chém lướt", "short": "Lướt rồi lao chém", "desc": "Bấm chém trong lúc lướt để lao chém. Cần Ngọc sa thạch của Sa mạc.", "cost": {"sand_gem": 26}, "req": ["hold"], "pos": Vector2(2, 3.5)},
	],
	&"Fan": [
		{"id": "basic", "name": "Combo quạt", "short": "Chuỗi quạt 3 nhát", "desc": "Chuỗi quạt 3 nhát, thổi đẩy quái và phản đạn.", "cost": {}, "req": [], "pos": Vector2(0, 2)},
		{"id": "e", "name": "Lốc xoáy (E)", "short": "Lốc hút, nhấc bổng quái", "desc": "Mở chiêu E: lốc xoáy hút và nhấc bổng quái.", "cost": {"sand_gem": 30}, "req": ["basic"], "pos": Vector2(1, 0.5)},
		{"id": "hold", "name": "Gió nặng (Hold)", "short": "Giữ chuột: gió nặng", "desc": "Giữ chuột trái để tụ một luồng gió nặng.", "cost": {"sand_gem": 38}, "req": ["basic"], "pos": Vector2(1, 3.5)},
		{"id": "ult", "name": "Rồng Gió (R)", "short": "Rồng Gió cuốn quái", "desc": "Mở chiêu cuối: Rồng Gió cuốn quái rồi nổ tung.", "cost": {"sand_gem": 82}, "req": ["e"], "pos": Vector2(2, 0.5)},
		{"id": "dash", "name": "Lướt gió", "short": "Lướt bung vòng gió", "desc": "Mỗi cú lướt bung liên tiếp các vòng gió hất quái ra hai bên đường lướt. Cần Vảy đầm của Đầm lầy.", "cost": {"swamp_scale": 26}, "req": ["hold"], "pos": Vector2(2, 3.5)},
	],
	&"Gun": [
		{"id": "basic", "name": "Bắn liên tục", "short": "Giữ chuột bắn liên tục", "desc": "Giữ chuột trái để bắn liên tục.", "cost": {}, "req": [], "pos": Vector2(0, 2)},
		{"id": "e", "name": "Đạn đại bác (E)", "short": "Bật / tắt đạn nổ lan", "desc": "Nhấn nhanh E để bật / tắt đạn đại bác nổ lan.", "cost": {"swamp_scale": 26}, "req": ["basic"], "pos": Vector2(1, 0.5)},
		{"id": "hold", "name": "Kameha (Hold)", "short": "Giữ E: tia Kameha", "desc": "Giữ E để tụ tia Kameha.", "cost": {"swamp_scale": 32}, "req": ["basic"], "pos": Vector2(1, 3.5)},
		{"id": "ult", "name": "Phân thân (R)", "short": "Phân thân + Kameha", "desc": "Mở chiêu cuối: phân thân cùng bắn rồi xả Kameha lớn.", "cost": {"swamp_scale": 68}, "req": ["e"], "pos": Vector2(2, 0.5)},
		{"id": "dash", "name": "Lướt bắn", "short": "Lướt rồi bắn", "desc": "Bấm bắn trong lúc lướt để lướt bắn. Cần Đá hỏa tinh của Núi đá.", "cost": {"fire_stone": 22}, "req": ["hold"], "pos": Vector2(2, 3.5)},
	],
	&"Hammer": [
		{"id": "basic", "name": "Combo búa", "short": "Chuỗi đập 2 nhát", "desc": "Chuỗi đập 2 nhát: quét vòng rồi đập đất, đòn 2 dựng tường đá.", "cost": {}, "req": [], "pos": Vector2(0, 2)},
		{"id": "e", "name": "Sóng chấn (E)", "short": "Chuỗi nổ chấn động", "desc": "Mở chiêu E: chuỗi nổ chấn động lan về phía trước.", "cost": {"fire_stone": 170}, "req": ["basic"], "pos": Vector2(1, 0.5)},
		{"id": "hold", "name": "Tích lực (Hold)", "short": "Giữ chuột: tích lực", "desc": "Giữ chuột trái để tích lực rồi đập.", "cost": {"fire_stone": 213}, "req": ["basic"], "pos": Vector2(1, 3.5)},
		{"id": "ult", "name": "Thần Lôi (R)", "short": "Thức tỉnh Thần Lôi", "desc": "Mở chiêu cuối: thức tỉnh Thần Lôi, đòn búa kèm sét.", "cost": {"fire_stone": 327}, "req": ["e"], "pos": Vector2(2, 0.5)},
		{"id": "dash", "name": "Chém lướt búa", "short": "Lướt rồi lao đập", "desc": "Bấm đập trong lúc lướt để lao đập.", "cost": {"fire_stone": 142}, "req": ["hold"], "pos": Vector2(2, 3.5)},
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
