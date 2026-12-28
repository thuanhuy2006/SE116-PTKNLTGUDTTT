class_name WeaponSkills
extends RefCounted

## Cây kỹ năng vũ khí (12/2026). Mỗi vũ khí một cây: ô "basic" (combo 3 đòn / Súng bắn liên tục) mở sẵn, mọi ô khác
## phải trả nguyên liệu (`GameMaterials`) để mở; ô bên phải chỉ mở được khi các ô `req` (bên trái) đã mở.
## Chỉ khóa 4 kỹ năng: E, Hold, Chém lướt, R (Foxy3D.skill_ok) – không có ô chỉ số, vũ khí luôn đủ sức mạnh.
##
## Định giá (`tools/material_budget.gd` đo nguyên liệu từng map):
## - Cả cây của một vũ khí chỉ dùng MỘT loại nguyên liệu – của map mà vũ khí đó mới có (Kiếm – Hổ phách rừng,
##   Quạt – Ngọc sa thạch, Súng – Vảy đầm).
## - 12/2026 bản 3: hoàn thành HẾT nội dung map của vũ khí (cả khu ẩn, boss 40) ≈ 90% giá cả cây; map SAU có thêm ≈ 30%
##   (quái cũ đặt sang + rương đổi loại) → tổng ≈ 120%. Kiếm 229 (Rừng 206 · Sa mạc 51 + quái rừng ở Đầm lầy 18),
##   Quạt 189 (Sa mạc 170 · Đầm lầy 57), Súng 174 (Đầm lầy 157 · Núi 52).
## - Búa (vũ khí cuối, không còn map sau): 220 Đá hỏa tinh, cả map Núi cho ≈ 264 (120%).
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
## Nhận vũ khí ở đâu (hiện khi vũ khí còn khóa – HUD, cây kỹ năng)
const WEAPON_SOURCE := {&"Fan": "hạ boss Rừng rậm", &"Gun": "hạ boss Sa mạc", &"Hammer": "hoàn thành Đầm lầy"}
## Bản debug, mở thẳng một màn (F6 – không qua Bản đồ thế giới): vũ khí có theo map (Rừng: Kiếm · Sa mạc: + Quạt ·
## Đầm lầy: + Súng · Núi: + Búa) để thử màn mà không cần save
const MAP_WEAPONS := {"forest": 1, "desert": 2, "swamp": 3, "mountain": 4}

## Mỗi ô: id, tên, mô tả ngắn (dưới ô vuông), mô tả, giá {loại: số}, ô cần mở trước, vị trí trên lưới (cột, hàng – UI vẽ theo).
## Bố cục (12/2026 bản 2 – chỉ khóa 4 kỹ năng, không còn ô chỉ số): basic → E và Hold (CÙNG CỘT 1, E trên – Hold dưới);
## E → R ; Hold → Chém lướt (cùng cột 2). Ô cha nằm giữa các ô con. UI có thêm bố cục dọc (`SkillTreePage.vertical_layout`:
## cột ↔ hàng – E và Hold cùng HÀNG 2).
## Giá: cả cây một loại nguyên liệu; 80% có ở khu chính map của vũ khí, 20% từ quái cũ đặt ở map sau.
const TREES := {
	&"Sword": [
		{"id": "basic", "name": "Tam Liên Trảm", "short": "Chuỗi chém 3 nhát", "desc": "Foxy thực hiện tối đa 3 đòn chém liên tiếp.", "cost": {}, "req": [], "pos": Vector2(0, 2)},
		{"id": "e", "name": "Vạn Kiếm Quy Tông", "short": "Vòng bão kiếm quanh mình", "desc": "Foxy tiêu hao 6 điểm năng lượng, triệu hồi trận pháp bão kiếm xoay quanh người, rồi lệnh cho bão kiếm bay lên, giáng xuống khu vực xung quanh và phát nổ.\n[b]Nhấn giữ[/b]\nFoxy duy trì trận pháp bão kiếm để liên tục chém kẻ địch xung quanh, mỗi giây tiêu hao thêm 5 điểm năng lượng. Khi thả phím hoặc cạn năng lượng, bão kiếm bay lên, giáng xuống rồi phát nổ.", "cost": {"amber": 40}, "req": ["basic"], "pos": Vector2(1, 0.5)},
		{"id": "hold", "name": "Thập Tự Phá Lãng", "short": "Giữ chuột: sóng chém", "desc": "Foxy tập trung tụ lực, sau đó tiêu hao 8 điểm năng lượng để chém hất tung kẻ địch phía trước và phóng ra một luồng sóng chém thập tự xuyên qua mọi kẻ địch trên đường bay. Nếu thả phím trước khi tụ lực hoàn tất, chiêu thức bị hủy và không tiêu hao năng lượng.", "cost": {"amber": 50}, "req": ["basic"], "pos": Vector2(1, 3.5)},
		{"id": "ult", "name": "Huyễn Hạm Oanh Kích", "short": "2 tàu ảo ảnh nã pháo", "desc": "Chỉ có thể thi triển khi nộ khí đầy. Foxy hồi tưởng về những chuyến hải trình đã qua, triệu hồi hai ảo ảnh tàu hải tặc nã pháo vào khu vực mục tiêu. Sau đó Foxy cưỡi chiếc tàu thứ ba lao thẳng xuống, gây lượng lớn sát thương cho kẻ địch trong phạm vi.", "cost": {"amber": 105}, "req": ["e"], "pos": Vector2(2, 0.5)},
		{"id": "dash", "name": "Tật Phong Trảm", "short": "Lướt rồi lao chém", "desc": "Khi đang lướt, Foxy tận dụng quán tính lao tới, chém một nhát kèm luồng kiếm khí ngắn gây sát thương mạnh hơn lên kẻ địch trên đường đi.", "cost": {"amber": 34}, "req": ["hold"], "pos": Vector2(2, 3.5)},
	],
	&"Fan": [
		{"id": "basic", "name": "Thanh Phong Phiến Vũ", "short": "Chuỗi quạt 3 nhát", "desc": "Foxy thực hiện tối đa 3 đòn quạt liên tiếp và có thể đánh bật đạn của chúng ngược trở lại.", "cost": {}, "req": [], "pos": Vector2(0, 2)},
		{"id": "e", "name": "Liệt Phong Toàn Quyển", "short": "Lốc hút, nhấc bổng quái", "desc": "Foxy tiêu hao 6 điểm năng lượng, vung quạt phóng ra một cơn lốc xoáy hướng về kẻ địch gần nhất. Cơn lốc hút kẻ địch xung quanh vào tâm, nhấc bổng mục tiêu cỡ nhỏ và vừa lên không trung, đồng thời liên tục gây sát thương trong thời gian tồn tại.", "cost": {"sand_gem": 33}, "req": ["basic"], "pos": Vector2(1, 0.5)},
		{"id": "hold", "name": "Hồi Phong Phá Trận", "short": "Giữ chuột: gió nặng", "desc": "Foxy tập trung tụ lực, sau đó tiêu hao 8 điểm năng lượng để xoay người bung ra vòng gió đẩy lùi kẻ địch xung quanh, rồi quạt mạnh tạo luồng cuồng phong càn quét và gây choáng ngắn lên kẻ địch phía trước. Nếu thả phím trước khi tụ lực hoàn tất, chiêu thức bị hủy và không tiêu hao năng lượng.", "cost": {"sand_gem": 40}, "req": ["basic"], "pos": Vector2(1, 3.5)},
		{"id": "ult", "name": "Phong Long Giáng Thế", "short": "Rồng Gió cuốn quái", "desc": "Chỉ có thể thi triển khi nộ khí đầy. Foxy đánh thức cơn thịnh nộ của gió trời, triệu hồi Rồng Gió và dẫn dắt nó lướt khắp chiến trường, cuốn kẻ địch vào dòng xoáy quanh đầu rồng. Sau đó Rồng Gió vút lên tầng không rồi lao thẳng xuống, giải phóng một vụ nổ gió càn quét toàn bộ khu vực.", "cost": {"sand_gem": 88}, "req": ["e"], "pos": Vector2(2, 0.5)},
		{"id": "dash", "name": "Ngự Phong Hành", "short": "Lướt bung vòng gió", "desc": "Khi lướt, Foxy mượn sức gió liên tục bung ra các vòng khí lưu dọc đường đi, hất văng kẻ địch sang hai bên.", "cost": {"sand_gem": 28}, "req": ["hold"], "pos": Vector2(2, 3.5)},
	],
	&"Gun": [
		{"id": "basic", "name": "Liên Hoàn Xạ Kích", "short": "Giữ chuột bắn liên tục", "desc": "Foxy nhấn giữ để khai hỏa liên thanh, có thể vừa di chuyển vừa bắn. Mỗi băng đạn chứa 20 viên, khi cạn sẽ tự động nạp lại.", "cost": {}, "req": [], "pos": Vector2(0, 2)},
		{"id": "e", "name": "Bạo Liệt Pháo Đạn", "short": "Bật / tắt đạn nổ lan", "desc": "Foxy chuyển khẩu súng sang chế độ đạn đại bác. Đạn đại bác bay theo quỹ đạo vòng cung tới vị trí ngắm rồi phát nổ, gây sát thương diện rộng lên kẻ địch trong phạm vi. Nhấn lần nữa để trở về đạn thường. Mỗi viên đạn đại bác tiêu hao 1 điểm năng lượng và trúng địch không hồi năng lượng; hết năng lượng thì tự trở về đạn thường.", "cost": {"swamp_scale": 30}, "req": ["basic"], "pos": Vector2(1, 0.5)},
		{"id": "hold", "name": "Cực Quang Xung Pháo", "short": "Giữ E: tia Kameha", "desc": "Foxy nhấn giữ phím chiến kỹ để tụ lực, sau đó tiêu hao 10 điểm năng lượng để bắn ra một chùm quang pháo xuyên qua mọi kẻ địch trên đường đi. Khi đang ở chế độ đạn đại bác, uy lực của chùm quang pháo gia tăng vượt trội nhưng tiêu hao 20 điểm năng lượng. Nếu thả phím trước khi tụ lực hoàn tất, chiêu thức bị hủy và không tiêu hao năng lượng.", "cost": {"swamp_scale": 38}, "req": ["basic"], "pos": Vector2(1, 3.5)},
		{"id": "ult", "name": "Tứ Ảnh Cực Quang", "short": "Phân thân + Kameha", "desc": "Chỉ có thể thi triển khi nộ khí đầy. Foxy thoắt ẩn thoắt hiện, triệu hồi bốn phân thân vây quanh mục tiêu để xả đạn dồn dập. Ngay khi các phân thân rút lui, Foxy tụ toàn bộ năng lượng rồi khai hỏa chùm cực quang khổng lồ, quét sạch mọi kẻ địch trên đường đi.", "cost": {"swamp_scale": 80}, "req": ["e"], "pos": Vector2(2, 0.5)},
		{"id": "dash", "name": "Hồi Toàn Tán Xạ", "short": "Lướt rồi bắn", "desc": "Khi đang lướt, Foxy xoay tròn thân mình và trút một loạt đạn tỏa ra mọi hướng, gây sát thương lên kẻ địch xung quanh. Loạt đạn này không làm tiêu hao băng đạn.", "cost": {"swamp_scale": 26}, "req": ["hold"], "pos": Vector2(2, 3.5)},
	],
	&"Hammer": [
		{"id": "basic", "name": "Trọng Chùy Khai Sơn", "short": "Chuỗi đập 2 nhát", "desc": "Foxy thực hiện tối đa 2 đòn búa nặng: quét một vòng rồi nện mạnh xuống đất, làm chậm kẻ địch trúng đòn. Khi có kẻ địch ở gần, đòn nện đất sẽ dựng lên một bức tường đá chắn trước mặt.", "cost": {}, "req": [], "pos": Vector2(0, 2)},
		{"id": "e", "name": "Địa Mạch Chấn Ba", "short": "Chuỗi nổ chấn động", "desc": "Foxy tiêu hao 6 điểm năng lượng, nện búa xuống đất tạo ra chuỗi chấn động lan dần về phía trước, hất tung kẻ địch trên đường đi.", "cost": {"fire_stone": 44}, "req": ["basic"], "pos": Vector2(1, 0.5)},
		{"id": "hold", "name": "Thiên Giáng Liệt Địa", "short": "Giữ chuột: tích lực", "desc": "Foxy tụ lực qua ba cấp độ, hào quang chuyển dần từ xanh sang vàng rồi đỏ. Khi thả phím, Foxy tiêu hao 8 điểm năng lượng, bật nhảy tới vị trí ngắm và giáng búa xuống mặt đất. Cấp tụ lực càng cao, phạm vi và sát thương càng lớn, thời gian làm choáng kẻ địch càng lâu. Nếu thả phím trước khi đạt cấp đầu tiên, chiêu thức bị hủy và không tiêu hao năng lượng.", "cost": {"fire_stone": 55}, "req": ["basic"], "pos": Vector2(1, 3.5)},
		{"id": "ult", "name": "Lôi Thần Giáng Lâm", "short": "Thức tỉnh Thần Lôi", "desc": "Chỉ có thể thi triển khi nộ khí đầy. Foxy hiệu triệu sấm sét từ tầng không, thức tỉnh sức mạnh Lôi Thần giúp miễn nhiễm toàn bộ sát thương nhận vào trong 10 giây. Trong thời gian duy trì, mọi đòn đánh đều gây sát thương gấp đôi kèm theo hiệu ứng sét đánh, đồng thời Chiến kỹ và Trọng kích không tiêu hao năng lượng.", "cost": {"fire_stone": 84}, "req": ["e"], "pos": Vector2(2, 0.5)},
		{"id": "dash", "name": "Xung Phong Liệt Thạch", "short": "Lướt rồi lao đập", "desc": "Khi đang lướt, Foxy lăn người lao tới rồi nện búa xuống đất, gây sát thương lên kẻ địch xung quanh. Khi có kẻ địch ở gần, cú nện sẽ dựng lên một bức tường đá chắn trước mặt.", "cost": {"fire_stone": 37}, "req": ["hold"], "pos": Vector2(2, 3.5)},
	],
}

static var _unlocked := {}
static var _loaded := false


## Ảnh kỹ năng thật: "Weapon/id" → đường dẫn Texture2D (20 icon WebP 256×256 đã chốt).
## Ô chưa có ảnh thì UI vẽ tạm hình nguyên liệu của ô đó (giá) – ô Cơ bản lấy nguyên liệu chính của vũ khí.
const ICONS := {
	"Sword/basic": "res://assets/ui/skills/sword_basic.webp",
	"Sword/e": "res://assets/ui/skills/sword_e.webp",
	"Sword/hold": "res://assets/ui/skills/sword_hold.webp",
	"Sword/ult": "res://assets/ui/skills/sword_ult.webp",
	"Sword/dash": "res://assets/ui/skills/sword_dash.webp",
	"Fan/basic": "res://assets/ui/skills/fan_basic.webp",
	"Fan/e": "res://assets/ui/skills/fan_e.webp",
	"Fan/hold": "res://assets/ui/skills/fan_hold.webp",
	"Fan/ult": "res://assets/ui/skills/fan_ult.webp",
	"Fan/dash": "res://assets/ui/skills/fan_dash.webp",
	"Gun/basic": "res://assets/ui/skills/gun_basic.webp",
	"Gun/e": "res://assets/ui/skills/gun_e.webp",
	"Gun/hold": "res://assets/ui/skills/gun_hold.webp",
	"Gun/ult": "res://assets/ui/skills/gun_ult.webp",
	"Gun/dash": "res://assets/ui/skills/gun_dash.webp",
	"Hammer/basic": "res://assets/ui/skills/hammer_basic.webp",
	"Hammer/e": "res://assets/ui/skills/hammer_e.webp",
	"Hammer/hold": "res://assets/ui/skills/hammer_hold.webp",
	"Hammer/ult": "res://assets/ui/skills/hammer_ult.webp",
	"Hammer/dash": "res://assets/ui/skills/hammer_dash.webp",
}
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
## SceneTree có meta này (Enemy Lab) → không khóa vũ khí / kỹ năng
const SANDBOX_META := &"weapons_all_unlocked"


static func enforced() -> bool:
	var t := _tree()
	if t == null:
		return false
	# phòng thử (Enemy Lab) đặt meta này: mọi vũ khí + mọi kỹ năng mở sẵn
	if t.has_meta(SANDBOX_META):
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
	var tr := _tree()
	if tr != null and tr.has_meta(SANDBOX_META):
		return true
	var flag: String = WEAPON_FLAG.get(weapon, "")
	if flag == "":
		return true
	var sm := _save_manager()
	if sm != null and bool(sm.call("get_value", "progress", flag, false)):
		return true
	return _debug_map_owns(weapon)


## Câu báo khi vũ khí còn khóa: "Chưa có Búa – hoàn thành Đầm lầy để nhận"
static func locked_text(weapon: StringName) -> String:
	var src: String = WEAPON_SOURCE.get(weapon, "")
	var nm: String = WEAPON_NAME.get(weapon, String(weapon))
	return "Chưa có %s" % nm if src == "" else "Chưa có %s – %s để nhận" % [nm, src]


static func _debug_map_owns(weapon: StringName) -> bool:
	if not OS.is_debug_build():
		return false
	var t := _tree()
	if t == null:
		return false
	var gm := t.root.get_node_or_null("GameManager")
	if gm == null or not bool(gm.get("direct_launch")):
		return false
	var cs := t.current_scene
	if cs == null:
		return false
	for key in MAP_WEAPONS:
		if cs.scene_file_path.contains("/levels/%s/" % key):
			return WEAPONS.find(weapon) < int(MAP_WEAPONS[key])
	return false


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
		return [false, locked_text(weapon)]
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
	var t := _tree()
	if t:   # DialogueManager: hướng dẫn bấm chiêu vừa học
		t.call_group("weapon_skill_unlocked", "_on_weapon_skill_unlocked", weapon, id)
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
