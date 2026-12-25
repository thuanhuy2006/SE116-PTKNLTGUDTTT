extends Node3D

## PHÒNG THỬ QUÁI (Enemy Lab, 12/2026) – scene riêng `levels/test/enemy_lab.tscn` để thử từng loại quái + phản ứng vũ khí
## sau khi đổi cơ chế. Mở scene trong editor rồi F6 (Run Current Scene). Không nằm trong luồng game, không ghi tiến trình
## (chỉ vũ khí đang cầm vẫn lưu như mọi màn).
## - Sàn phẳng 70 × 70 m, tường đá (thử đập vách), 3 bẫy môi trường EnemyHazard (gai Rừng / xương rồng / cọc Đầm lầy),
##   hồ nước phía Đông (Đỉa trồi từ hồ, Ếch phun độc ngồi trên khúc gỗ giữa hồ).
## - Bảng bên trái (Tab ẩn / hiện): bấm tên quái → gọi ra trước mặt Foxy (số lượng 1 / 3 / 5). Mỗi lần gọi hiện ghi chú
##   cách thử (vai trò, lời giải vũ khí). Nút: xóa quái, Foxy bất tử, đầy Nộ + Năng lượng, quái đứng yên, ngày / đêm.
## Phím vũ khí như trong game: 1 Kiếm · 2 Quạt · 3 Súng · 4 Búa.

const HAZARD := preload("res://components/enemy/enemy_hazard.gd")
const POOL_MIN := Vector2(22.0, -6.0)
const POOL_MAX := Vector2(32.0, 6.0)
const FROG_PERCH := Vector3(27.0, 0.0, 0.0)

## [tên hiển thị, script, ghi chú thử]
## Đội hình mẫu (vai trò trộn): [tên, ghi chú, [[nhãn quái trong ENEMIES, số con, hàng]]] – hàng 0 trước (gần Foxy) … 2 sau
const SQUADS := [
	["Đội Rừng", "Bọ giáp HỘ VỆ chắn trước Nhện (TẦM XA, áp sát thì nhảy lùi) + Nấm Hồi phía sau + bầy Thỏ ĐÁNH RỒI CHẠY.",
		[["Bọ giáp", 1, 0], ["Thỏ", 3, 0], ["Nhện", 1, 1], ["Nấm Hồi", 1, 2]]],
	["Đội Sa mạc", "Golem HỘ VỆ (giáp chia ô, ném đá – Quạt phản) + Thằn lằn tầm xa + Sứa Khiên + bầy Bọ hung VÂY BẦY (lần lượt lao).",
		[["Golem", 1, 0], ["Bọ hung", 5, 0], ["Thằn lằn", 1, 1], ["Sứa Khiên", 1, 2]]],
	["Đội Đầm lầy", "2 Bọc Bùn được Đèn Hồn nối dây hồi máu + tăng tốc; Bọ giáp chắn; Đỉa trồi từ hồ.",
		[["Bọc Bùn", 2, 0], ["Bọ giáp", 1, 0], ["Đèn Hồn", 1, 2], ["Đỉa (từ hồ)", 3, 0]]],
	["Đội Núi", "Golem pha lê HỘ VỆ (bắn Súng vào giáp → đạn dội ngược) + Tê tê lăn + Thú pha lê đứng sau bắn gai + bầy Dơi treo.",
		[["Golem pha lê", 1, 0], ["Tê tê", 1, 0], ["Thú pha lê", 1, 2], ["Dơi", 3, 1]]],
]

## Vũ khí Foxy có khi khám phá map lần đầu (Quạt: sau boss Rừng, Súng: sau Pharaoh, Búa: sau boss Đầm lầy) –
## khắc chế BẮT BUỘC của quái map đó chỉ dùng các vũ khí này; vũ khí nhận sau chỉ là cách đánh nhanh hơn khi quay lại.
const REGION_WEAPONS := {
	"Rừng": "Kiếm", "Sa mạc": "Kiếm · Quạt", "Đầm lầy": "Kiếm · Quạt · Súng", "Núi": "đủ 4 vũ khí",
}

const ENEMIES := {
	"Rừng": [
		["Thỏ", "res://entities/enemies/forest/rabbit.gd", "Xung kích nhỏ. Quạt đẩy văng, Búa hất tung."],
		["Ong", "res://entities/enemies/forest/bee.gd", "Bay theo bầy. Quạt thổi rơi xuống đất."],
		["Nhện", "res://entities/enemies/forest/spider.gd", "TẦM XA: giữ khoảng cách, áp sát thì nhảy lùi. Phẩy Quạt trúng cục tơ → tơ bay ngược về nhện (PHẢN!)."],
		["Nấm Hồi", "res://entities/enemies/forest/spore_puff.gd", "HỖ TRỢ: tỏa sương xanh ngọc mỏng quanh mình và đi về giữa bầy – quái trong sương hồi 4 máu/s. Quạt thổi tan sương 6 s; muốn dừng hẳn phải hạ nấm. Một mình thì nổ bào tử như Nấm Phình cũ."],
		["Mắt Gai", "res://entities/enemies/forest/thorn_seer.gd", "Tầm xa lơ lửng."],
		["Bọ giáp", "res://entities/enemies/forest/armored_beetle.gd", "Mai chắn phía trước – vòng ra sau / dùng Búa."],
		["Lợn rừng", "res://entities/enemies/forest/boar.gd", "Lao húc – né rồi đập vào lưng; đẩy vào bẫy."],
		["Sói đêm", "res://entities/enemies/forest/night_wolf.gd", "Tinh anh, đi cặp (chọn số lượng 3). VỜN QUANH Foxy ~6,5 m (mỗi con một phía) 2–3,5 s rồi gồng VỒ 1 cú (vệt đỏ – lướt ngang né), vồ xong NHẢY LÙI ra vòng; mỗi lúc chỉ 1 con vồ. Định kỳ đứng TRU (vòng cam) gọi 2 thỏ, tối đa 3. Hạ 1 con → con kia NỔI ĐIÊN (3 cú vồ ×0,7, vờn ngắn hơn, thôi tru)."],
		["Bọ sừng", "res://entities/enemies/forest/rhino_beetle.gd", "Tinh anh. BAY LƯỢN GIỮ KHOẢNG CÁCH ~7,5 m, không đuổi theo. GỌI ẤU TRÙNG là đòn chính: 4 con / 6,5 s (tối đa 7) – ấu trùng sống 5 s thì phồng lên nháy đỏ rồi TỰ NỔ (vòng đỏ = tầm nổ). BAY BỔ NHÀO (vòng đỏ chỗ Foxy) mỗi 6 s rồi bay lại ra xa. Áp sát (< 4 m) thì HÚC hất ra – húc vào vách / cây thì choáng."],
	],
	"Sa mạc": [
		["Bọ hung", "res://entities/enemies/desert/desert_scarab.gd", "Bầy nhỏ – Quạt dọn bầy."],
		["Rắn cát", "res://entities/enemies/desert/desert_sand_viper.gd", "PHỤC KÍCH ngụy trang: để ý mắt lóe trên cát. Quạt → lộ màu (đánh lén trước), Súng → tỉnh dậy, Búa → choáng. Lại gần thì bị mổ phủ đầu."],
		["Rắn tro", "res://entities/enemies/desert/desert_ash_adder.gd", "Tầm xa, phun nọc thành vũng độc – phẩy Quạt phản nọc về rắn."],
		["Kền kền", "res://entities/enemies/desert/desert_vulture.gd", "Bay lượn rồi bổ nhào."],
		["Sứa Khiên", "res://entities/enemies/desert/desert_sun_jelly.gd", "HỖ TRỢ: tia vàng → khiên bong bóng cho quái to nhất (không bị đẩy / choáng, đỡ 40–80 sát thương). Hạ sứa → mọi khiên vỡ. Một mình thì gọi cột nắng."],
		["Bọ Nhảy", "res://entities/enemies/desert/desert_glass_hopper.gd", "Nhảy đè."],
		["Thằn lằn", "res://entities/enemies/desert/desert_sand_lizard.gd", "Tầm xa, phun cầu cát – phẩy Quạt phản lại."],
		["Bọ cạp", "res://entities/enemies/desert/desert_scorpion.gd", "PHỤC KÍCH dưới cát: gò cát trườn theo Foxy. Quạt thổi gò → lộ + choáng 1,2 s; Búa đập → lật ngửa choáng 2 s; Súng bắn gò → trồi sớm nhưng NỔI GIẬN."],
		["Golem", "res://entities/enemies/desert/desert_sandstone_golem.gd", "Lớn, có giáp (Búa mài giáp ×3). Xa thì NÉM ĐÁ (vòng đỏ) – phẩy Quạt phản đá về → VỠ 1/3 GIÁP."],
		["Linh thể bão", "res://entities/enemies/desert/desert_sandstorm_wraith.gd", "Tinh anh (bật ĐÊM nếu không hiện). TƯỜNG BÃO (gió cát xoáy) CHẶN mọi sát thương – phẩy Quạt → TAN BÃO 4 s; bão cũng tự tan 5 s / chu kỳ: lúc hở khiên nó ĐỨNG CHAO ĐẢO tại chỗ (không né, không gọi lốc, không dịch chuyển) – lúc dồn đòn cho mọi vũ khí. Giữ khoảng cách, GỌI LỐC CÁT (vòng đỏ quanh Foxy) đuổi theo Foxy – Quạt phẩy tan lốc. Còn bão mà bị áp sát thì DỊCH CHUYỂN (hồi 9 s)."],
		["Hổ mang", "res://entities/enemies/desert/desert_dune_cobra.gd", "Tinh anh. PHUN NỌC là đòn chính (2 lần phun / 1 lần độn thổ): cục nọc trúng → mất máu (không bị giật) + TRÚNG ĐỘC 4 s (−3 máu / s; bọt tím + vòng tím quanh Foxy, viền màn hình). Đứng trong vũng độc cũng trúng độc. Quạt phản nọc. Sát người thì QUẬT ĐUÔI (vòng đỏ = đúng tầm đuôi). Dưới 50% máu LỘT DA: bộ da mồi nhử, đánh trúng là tan biến; con thật độn thổ – Quạt thổi gò → lộ + choáng."],
	],
	"Đầm lầy": [
		["Đỉa (từ hồ)", "res://entities/enemies/swamp/swamp_leech.gd", "PHỤC KÍCH: trồi từ hồ (vòng gợn nước). Búa đập lúc đang trồi → văng xuống nước, chết luôn."],
		["Đèn Hồn", "res://entities/enemies/swamp/swamp_lantern_keeper.gd", "HỖ TRỢ: dây linh hồn xanh hồi máu + tăng tốc 2 quái. Dây chỉ đứt khi Đèn Hồn chết (hoặc quái chạy quá xa)."],
		["Bọc Bùn", "res://entities/enemies/swamp/swamp_mire_blob.gd", "Tách đôi khi chết."],
		["Ếch phun độc", "res://entities/enemies/swamp/swamp_poison_frog.gd", "PHỤC KÍCH dưới nước (khúc gỗ giữa hồ): chỉ Súng hạ được lúc nổi. Quạt thổi mặt hồ → ép nổi lên, choáng rồi lặn (lỡ lượt phun)."],
		["Cá sấu (vùi bùn)", "res://entities/enemies/swamp/swamp_mud_croc.gd", "PHỤC KÍCH vùi bùn: bắn gò bùn 3 lần → nổi giận trồi lên; Búa đập gò → bị hất lên, choáng."],
		["Cá sấu (luôn nổi)", "res://entities/enemies/swamp/swamp_mud_croc.gd", "Kiểu trong map Đầm lầy: quật đuôi (sát người) / lao cắn (vệt đỏ, cắn xong nằm sõng ×1,3) / phun bùn (vòng đỏ chỗ Foxy, trúng thì chậm)."],
	],
	"Núi": [
		["Dơi", "res://entities/enemies/mountain/mountain_bat.gd", "PHỤC KÍCH treo trần (bóng tròn dưới đất): lại gần → cả bầy thả xuống. Búa đập chỗ bóng → rơi choáng. Quạt thổi rơi như Ong."],
		["Chuột chũi", "res://entities/enemies/mountain/mountain_mole.gd", "PHỤC KÍCH dưới đất (gò nâu): trồi lên để lại HỐ ĐẤT làm chậm 6 s. Búa đập gò → ép trồi + choáng."],
		["Tê tê", "res://entities/enemies/mountain/mountain_pangolin.gd", "HỘ VỆ: vảy trước giảm 70%. Cuộn tròn LĂN theo vạch đỏ, dội tường 2 lần, xong thì chóng mặt (×1,5). Đánh mạnh → cuộn thủ ×0,3 – Búa đập lúc cuộn → LẬT NGỬA ×2 3 s. Lăn vào tường đá Búa → choáng 2 s."],
		["Thú pha lê", "res://entities/enemies/mountain/mountain_crystal_beast.gd", "TẦM XA đứng yên: luân phiên dải GAI mọc theo vạch và mảnh tinh thể (Quạt phản được). Lăng kính: Súng bắn trước mặt chỉ ×0,2 – vòng ra sau bắn tinh thể lưng ×2."],
		["Golem pha lê", "res://entities/enemies/mountain/mountain_crystal_golem.gd", "Lớn, giáp. GIÁP PHẢN XẠ: Súng bắn vào giáp → không sát thương, mảnh dội ngược về Foxy (Quạt phản lại được); trừ điểm yếu sau lưng. Hết giáp → ĐỔ QUỴ 3 s rồi đánh nhanh hơn."],
		["Golem dung nham", "res://entities/enemies/mountain/mountain_lava_golem.gd", "Tinh anh, giáp 120 TỰ HỒI sau 4 s không bị đánh (đánh trúng lúc hồi → ngắt). Xa > 5 m → ném dung nham vòng cung thành vũng lửa (Quạt phản được). Dưới 50% máu lộ LÕI NÓNG trước ngực (×2)."],
	],
}

var _player: Node3D
var _gameplay: Node3D
var _spawned: Array[Node3D] = []
var _count := 1
var _frozen := false
var _panel: Control
var _note: Label
var _status: Label


func _ready() -> void:
	# phòng thử: mở sẵn mọi vũ khí + mọi kỹ năng (Cây kỹ năng) – không cần tiến trình cốt truyện
	get_tree().set_meta(WeaponSkills.SANDBOX_META, true)
	_gameplay = Node3D.new()
	_gameplay.name = "Gameplay"
	add_child(_gameplay)
	_build_world()
	_build_ui()
	_player = get_tree().get_first_node_in_group("player") as Node3D
	if _player == null:
		_player = get_parent().get_node_or_null("Player") as Node3D


func _process(_delta: float) -> void:
	_spawned.assign(_spawned.filter(func(e) -> bool: return is_instance_valid(e) and not e.is_queued_for_deletion()))
	if _status:
		var dn := get_node_or_null("/root/DayNight")
		var night := dn != null and bool(dn.get("is_night"))
		var w := String(_player.get("current_weapon")) if _player else "?"
		_status.text = "Quái: %d · Vũ khí: %s · %s" % [_spawned.size(), w, "Đêm" if night else "Ngày"]


func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_TAB:
		_panel.visible = not _panel.visible
		get_viewport().set_input_as_handled()


# ------------------------------------------------------------------ thế giới
func _build_world() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(35), 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	we.environment = env
	add_child(we)

	var ground := Color(0.55, 0.6, 0.42)
	# sàn chính + 3 dải quanh hồ (hồ = lỗ trên sàn)
	_box(Vector3(-6.5, -0.5, 0), Vector3(57, 1, 70), ground)                         # x -35..22
	_box(Vector3(28.5, -0.5, 20.5), Vector3(13, 1, 29), ground)                     # bắc hồ
	_box(Vector3(28.5, -0.5, -20.5), Vector3(13, 1, 29), ground)                    # nam hồ
	_box(Vector3(33.5, -0.5, 0), Vector3(3, 1, 12), ground)                          # đông hồ
	_box(Vector3(27, -2.5, 0), Vector3(10, 1, 12), Color(0.3, 0.27, 0.2))           # đáy hồ
	var water := MeshInstance3D.new()
	var wm := PlaneMesh.new()
	wm.size = Vector2(POOL_MAX.x - POOL_MIN.x, POOL_MAX.y - POOL_MIN.y)
	water.mesh = wm
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.2, 0.45, 0.55, 0.75)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.material_override = wmat
	water.position = Vector3(27, -0.35, 0)
	add_child(water)
	# khúc gỗ cho Ếch
	_box(FROG_PERCH + Vector3(0, -0.3, 0), Vector3(2.2, 0.4, 1.0), Color(0.4, 0.28, 0.16), false)
	# vạch lưới cho dễ ước lượng khoảng cách
	for i in range(-30, 21, 5):
		_box(Vector3(i, 0.005, 0), Vector3(0.05, 0.01, 70), ground.darkened(0.15), false)
		_box(Vector3(-6.5, 0.005, i), Vector3(57, 0.01, 0.05), ground.darkened(0.15), false)
	# tường bao
	for w in [[Vector3(0, 1, 35.5), Vector3(72, 2, 1)], [Vector3(0, 1, -35.5), Vector3(72, 2, 1)],
			[Vector3(35.5, 1, 0), Vector3(1, 2, 72)], [Vector3(-35.5, 1, 0), Vector3(1, 2, 72)]]:
		_box(w[0], w[1], Color(0.45, 0.42, 0.38))
	# tường đá thử đập vách
	_box(Vector3(-12, 1.25, -8), Vector3(5, 2.5, 1), Color(0.5, 0.47, 0.42))
	_box(Vector3(-16, 1.25, 4), Vector3(1, 2.5, 6), Color(0.5, 0.47, 0.42))
	_sign(Vector3(-14, 3.2, -2), "Tường đá – đẩy quái vào để đập vách")
	# bẫy môi trường
	for i in 3:
		var h: Node3D = HAZARD.new()
		h.name = "Hazard%d" % i
		h.set("style", i)
		h.position = Vector3(-6 + i * 6, 0, 12)
		_gameplay.add_child(h)
	_sign(Vector3(0, 2.4, 12), "Bẫy (gai · xương rồng · cọc) – quái bị Quạt / Búa đẩy văng vào thì dính")
	_sign(Vector3(27, 2.4, -7.5), "Hồ – Đỉa trồi lên · Ếch trên khúc gỗ")


func _box(pos: Vector3, size: Vector3, col: Color, solid := true) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.95
	mi.material_override = m
	if not solid:
		mi.position = pos
		add_child(mi)
		return
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	sb.add_child(mi)
	add_child(sb)


func _sign(pos: Vector3, text: String) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 40
	l.outline_size = 8
	l.pixel_size = 0.008
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	add_child(l)


# ------------------------------------------------------------------ bảng điều khiển
func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_panel = PanelContainer.new()
	_panel.position = Vector2(10, 10)
	_panel.custom_minimum_size = Vector2(300, 0)
	layer.add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 620)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var title := Label.new()
	title.text = "PHÒNG THỬ QUÁI  (Tab: ẩn / hiện)"
	box.add_child(title)
	_status = Label.new()
	box.add_child(_status)
	# số lượng
	var cnt := HBoxContainer.new()
	box.add_child(cnt)
	var cl := Label.new()
	cl.text = "Số lượng:"
	cnt.add_child(cl)
	var group := ButtonGroup.new()
	for n in [1, 3, 5]:
		var b := Button.new()
		b.text = str(n)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = n == 1
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: _count = n)
		cnt.add_child(b)
	# tiện ích
	_button(box, "Xóa hết quái", _clear)
	_toggle(box, "Foxy bất tử", func(on: bool) -> void:
		var h := _player.get_node_or_null("Health") if _player else null
		if h:
			h.set("immune", on))
	_button(box, "Đầy Nộ + Năng lượng", func() -> void:
		if _player:
			_player.call("set_ultimate_charge", float(_player.get("ultimate_charge_max")))
			_player.call("set_passive", int(_player.get("max_passive"))))
	_toggle(box, "Quái đứng yên (không đuổi)", func(on: bool) -> void:
		_frozen = on
		for e in _spawned:
			_apply_frozen(e))
	_button(box, "Đổi Ngày / Đêm", func() -> void:
		var dn := get_node_or_null("/root/DayNight")
		if dn and dn.has_method("toggle"):
			dn.call("toggle"))
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(280, 0)
	_note.modulate = Color(1.0, 0.92, 0.6)
	_note.text = "Bấm tên quái để gọi ra trước mặt Foxy."
	box.add_child(_note)
	var sq := Label.new()
	sq.text = "— Đội hình mẫu —"
	box.add_child(sq)
	for squad in SQUADS:
		var sd: Array = squad
		_button(box, sd[0], func() -> void: spawn_squad(sd))
	for region in ENEMIES:
		var h := Label.new()
		h.text = "— %s (lần đầu: %s) —" % [region, REGION_WEAPONS.get(region, "?")]
		box.add_child(h)
		var grid := GridContainer.new()
		grid.columns = 2
		box.add_child(grid)
		for row in ENEMIES[region]:
			var r: Array = row
			var b := Button.new()
			b.text = r[0]
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(138, 0)
			b.pressed.connect(func() -> void: spawn(r[0], r[1], r[2]))
			grid.add_child(b)


func _button(parent: Control, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)


func _toggle(parent: Control, text: String, cb: Callable) -> void:
	var b := CheckButton.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.toggled.connect(cb)
	parent.add_child(b)


# ------------------------------------------------------------------ gọi quái
## Gọi cả đội 10 m trước mặt Foxy, xếp theo hàng (0 trước … 2 sau)
func spawn_squad(sd: Array) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var origin := _player.global_position if _player else Vector3.ZERO
	var fwd := Vector3.FORWARD
	if _player and _player.has_method("forward"):
		fwd = _player.call("forward")
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	var side := fwd.cross(Vector3.UP)
	var keep_count := _count
	for item in sd[2]:
		var it: Array = item
		var row := _find_enemy(it[0])
		if row.is_empty():
			continue
		_count = int(it[1])
		var got := spawn(row[0], row[1], row[2])
		for i in got.size():
			var e := got[i]
			if row[0].begins_with("Đỉa"):
				continue
			var p := origin + fwd * (9.0 + float(it[2]) * 3.0) + side * (float(i) - float(got.size() - 1) * 0.5) * 1.8
			p.x = clampf(p.x, -33.0, 33.0)
			p.z = clampf(p.z, -33.0, 33.0)
			if p.x > POOL_MIN.x - 1.0 and p.z > POOL_MIN.y - 1.0 and p.z < POOL_MAX.y + 1.0 and p.x < POOL_MAX.x + 1.0:
				p.x = POOL_MIN.x - 2.0
			p.y = 0.05
			e.global_position = p
			e.set("home", p)
		out.append_array(got)
	_count = keep_count
	if _note:
		_note.text = "%s: %s" % [sd[0], sd[1]]
	return out


func _find_enemy(label: String) -> Array:
	for region in ENEMIES:
		for r in ENEMIES[region]:
			if r[0] == label:
				return r
	return []


func spawn(label: String, path: String, note: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if _note:
		_note.text = "%s: %s" % [label, note]
	var script: Script = load(path)
	if script == null:
		return out
	for i in _count:
		var e := script.new() as Node3D
		if e == null:
			continue
		e.name = "%s_%d" % [label.replace(" ", ""), Time.get_ticks_msec() % 100000 + i]
		var pos := _spawn_pos(i)
		if label.begins_with("Ếch"):
			pos = FROG_PERCH + Vector3((i - (_count - 1) * 0.5) * 0.9, 0, 0)
			e.set("first_dive", 2.0)
		if label.begins_with("Cá sấu"):
			e.set("always_up", label.contains("luôn nổi"))
		e.position = pos
		e.rotation.y = _face_player_yaw(pos)
		_gameplay.add_child(e)
		if label.begins_with("Đỉa"):
			var z := clampf((_player.global_position.z if _player else 0.0) + (i - (_count - 1) * 0.5) * 2.0, POOL_MIN.y + 1.0, POOL_MAX.y - 1.0)
			e.call("emerge", Vector3(POOL_MIN.x + 2.5, -0.6, z), Vector3(POOL_MIN.x - 1.5, 0.05, z))
		_spawned.append(e)
		_apply_frozen(e)
		out.append(e)
	return out


func _spawn_pos(i: int) -> Vector3:
	var origin := _player.global_position if _player else Vector3.ZERO
	var fwd := Vector3.FORWARD
	if _player and _player.has_method("forward"):
		fwd = _player.call("forward")
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.01 else Vector3.FORWARD
	var side := fwd.cross(Vector3.UP)
	var p := origin + fwd * 7.0 + side * (i - (_count - 1) * 0.5) * 2.2
	p.x = clampf(p.x, -33.0, 33.0)
	p.z = clampf(p.z, -33.0, 33.0)
	# không gọi xuống hồ
	if p.x > POOL_MIN.x - 1.0 and p.x < POOL_MAX.x + 1.0 and p.z > POOL_MIN.y - 1.0 and p.z < POOL_MAX.y + 1.0:
		p.x = POOL_MIN.x - 2.0
	p.y = 0.05
	return p


func _face_player_yaw(pos: Vector3) -> float:
	if _player == null:
		return 0.0
	var d := _player.global_position - pos
	return atan2(d.x, d.z)


func _apply_frozen(e: Node3D) -> void:
	if not is_instance_valid(e) or not ("detect_radius" in e):
		return
	if not e.has_meta(&"lab_detect"):
		e.set_meta(&"lab_detect", e.get("detect_radius"))
	e.set("detect_radius", 0.1 if _frozen else float(e.get_meta(&"lab_detect")))
	if "patrol_radius" in e and _frozen:
		e.set("patrol_radius", 0.0)


func _clear() -> void:
	for e in _spawned:
		if is_instance_valid(e):
			e.queue_free()
	_spawned.clear()
	for n in get_tree().get_nodes_in_group("enemy"):
		if n is Node3D and _gameplay.is_ancestor_of(n):
			n.queue_free()


func _exit_tree() -> void:
	if get_tree() and get_tree().has_meta(WeaponSkills.SANDBOX_META):
		get_tree().remove_meta(WeaponSkills.SANDBOX_META)
