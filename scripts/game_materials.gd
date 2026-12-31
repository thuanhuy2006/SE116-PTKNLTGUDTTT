class_name GameMaterials
extends RefCounted

## Nguyên liệu nâng cấp – mỗi map một loại (GDD 3.7): Hổ phách rừng (Rừng rậm) · Ngọc sa thạch (Sa mạc) · Vảy đầm (Đầm lầy)
## · Đá hỏa tinh (Núi đá). Dùng để mở Cây kỹ năng vũ khí (`WeaponSkills`).
## - Quái: mỗi LOẠI quái rơi cố định 1 loại nguyên liệu theo vùng gốc của nó (thư mục script `entities/enemies/<vùng>/`),
##   sang map khác vẫn rơi đúng loại đó (Ong / Golem ở Đầm lầy vẫn rơi Hổ phách / Ngọc sa thạch). Số lượng: `DROPS`.
## - Rương / phần thưởng đặt trong map: rơi nguyên liệu của MAP đó (`kind_for_scene` – theo thư mục `levels/<map>/`).
## - Tổng giữ qua các màn: Hổ phách vẫn ở `AmberPickup.total` + SaveManager "progress/amber" (code cũ dùng nhiều chỗ);
##   loại khác ở `counts` + "progress/mat_<id>".
## Không tham chiếu tĩnh tới autoload / AmberPickup (AmberPickup gọi SaveManager trực tiếp → test chạy bằng --script
## không biên dịch được script nào phụ thuộc tĩnh vào nó).

const AMBER := "amber"
const SAND_GEM := "sand_gem"
const SWAMP_SCALE := "swamp_scale"
const FIRE_STONE := "fire_stone"
const KINDS := [AMBER, SAND_GEM, SWAMP_SCALE, FIRE_STONE]

const PICKUP_SCRIPT := "res://components/pickups/amber_pickup.gd"

## Tên hiển thị / màu (viên rơi + túi đồ)
const INFO := {
	AMBER: {"name": "Hổ phách rừng", "color": Color(1.0, 0.68, 0.18), "glow": Color(1.0, 0.55, 0.1)},
	SAND_GEM: {"name": "Ngọc sa thạch", "color": Color(0.32, 0.78, 0.72), "glow": Color(0.25, 0.85, 0.7)},
	SWAMP_SCALE: {"name": "Vảy đầm", "color": Color(0.45, 0.62, 0.3), "glow": Color(0.55, 0.8, 0.35)},
	FIRE_STONE: {"name": "Đá hỏa tinh", "color": Color(0.85, 0.3, 0.16), "glow": Color(1.0, 0.45, 0.12)},
}

## Vùng gốc của quái (thư mục script) → nguyên liệu
const REGION_KIND := {"forest": AMBER, "desert": SAND_GEM, "swamp": SWAMP_SCALE, "mountain": FIRE_STONE}

## Số nguyên liệu mỗi loại quái rơi (tên file script). Quái thường 1–2, quái khỏe 2–5, tinh anh 6–8; boss: mỗi boss 40 (thưởng sau trận);
## quái do quái khác gọi ra (ấu trùng, hồn bão, lính lăng mộ) 0 – không farm vô hạn được. Không có trong bảng → 1.
const DROPS := {
	# Rừng rậm – Hổ phách rừng
	"rabbit": 1, "bee": 1, "spider": 1, "boar": 2, "armored_beetle": 3, "night_wolf": 6, "rhino_beetle": 8,
	"beetle_larva": 0, "spore_puff": 2, "thorn_seer": 1, "sickle_mantis": 2, "bramble_warden": 3,
	# Sa mạc – Ngọc sa thạch (12/2026: giảm để tổng nguyên liệu khu chính Sa mạc ~175 như các map khác)
	"desert_scarab": 1, "desert_vulture": 1, "desert_sand_viper": 1, "desert_ash_adder": 1, "desert_sand_lizard": 1,
	"desert_scorpion": 1, "desert_sandstone_golem": 2, "desert_sandstorm_wraith": 3, "desert_dune_cobra": 3,
	"desert_glass_hopper": 1, "desert_sun_jelly": 1, "desert_mirror_mite": 1, "desert_dune_maw": 1,
	"desert_beacon_eye": 1, "desert_twin_linker": 1, "desert_skull_beast": 3, "desert_sand_sphinx": 3,
	"desert_storm_wisp": 0, "tomb_minion": 0, "sandstone_golem_boss": 25, "pharaoh_mummy_boss": 0,
	# Đầm lầy – Vảy đầm
	"swamp_leech": 1, "swamp_poison_frog": 2, "swamp_mud_croc": 5, "swamp_mire_blob": 3, "swamp_lantern_keeper": 3,
	"swamp_bloat_drifter": 1, "swamp_moss_phantom": 2, "swamp_brood_mother": 3, "swamp_mirage_wisp": 2,
	"swamp_brood_egg": 0,
	# Núi đá – Đá hỏa tinh (12/2026: giảm – cả map Núi ≈ 264 = 120% cây Búa)
	"mountain_prism_tortoise": 2, "mountain_spike_roller": 1, "mountain_lodestone_mite": 1,
	"mountain_menhir_caller": 2, "mountain_ember_salamander": 1,
	"mountain_bat": 1, "mountain_mole": 1, "mountain_pangolin": 1, "mountain_crystal_beast": 1,
	"mountain_crystal_golem": 2, "mountain_lava_golem": 4,
}

## Số lượng các loại khác Hổ phách (Hổ phách nằm ở AmberPickup.total)
static var counts := {}


static func info(kind: String) -> Dictionary:
	return INFO.get(kind, INFO[AMBER])


static func display_name(kind: String) -> String:
	return str(info(kind)["name"])


static func _amber() -> Script:
	return load(PICKUP_SCRIPT)


static func _save_manager() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("SaveManager") if ml else null


static func save_key(kind: String) -> String:
	return "amber" if kind == AMBER else "mat_" + kind


static func count(kind: String) -> int:
	if kind == AMBER:
		return int(_amber().get("total"))
	return int(counts.get(kind, 0))


## Đặt số lượng (và lưu)
static func set_count(kind: String, n: int) -> void:
	n = maxi(n, 0)
	if kind == AMBER:
		_amber().set("total", n)
	else:
		counts[kind] = n
	var sm := _save_manager()
	if sm:
		sm.call("set_value", "progress", save_key(kind), n)


static func add(kind: String, n: int) -> int:
	set_count(kind, count(kind) + n)
	return count(kind)


## Mọi loại: {kind: số lượng}
static func snapshot() -> Dictionary:
	var d := {}
	for k in KINDS:
		d[k] = count(k)
	return d


static func restore(d: Dictionary) -> void:
	for k in d:
		set_count(str(k), int(d[k]))


## Nạp từ SaveManager (GameManager._load_progress) – Hổ phách GameManager tự nạp
static func load_saved(sm: Node) -> void:
	counts.clear()
	if sm == null:
		return
	for k in KINDS:
		if k != AMBER:
			counts[k] = int(sm.call("get_value", "progress", save_key(k), 0))


## Chơi mới: về 0 hết
static func reset_all() -> void:
	for k in KINDS:
		set_count(k, 0)


# ---------- rơi nguyên liệu ----------

## Nguyên liệu + số lượng một con quái rơi (theo script của nó)
static func enemy_drop(enemy: Node) -> Array:
	var sc := enemy.get_script() as Script
	var path := sc.resource_path if sc else ""
	var kind := AMBER
	for region in REGION_KIND:
		if path.contains("/enemies/%s/" % region):
			kind = REGION_KIND[region]
	var key := path.get_file().get_basename()
	return [kind, int(DROPS.get(key, 1))]


## Nguyên liệu của map chứa `node` (rương, phần thưởng đặt trong map): theo thư mục `levels/<map>/` của màn gần nhất
static func kind_for_node(node: Node) -> String:
	var n := node
	while n:
		if n.scene_file_path != "" and n.scene_file_path.begins_with("res://levels/"):
			return kind_for_scene(n.scene_file_path)
		n = n.get_parent()
	return AMBER


static func kind_for_scene(path: String) -> String:
	if path.contains("/levels/desert/"):
		return SAND_GEM
	if path.contains("/levels/swamp/"):
		return SWAMP_SCALE
	if path.contains("/levels/mountain/"):
		return FIRE_STONE
	return AMBER


## Thả nguyên liệu tại `pos` (thế giới): chia thành vài viên (tối đa 5 / viên) văng ra; `magnet` – rơi xong tự bay về Foxy
## khi Foxy ở gần (quái chết trên mặt nước / chỗ khó với)
static func spawn(parent: Node, pos: Vector3, kind: String, total_amount: int, magnet := false) -> void:
	if parent == null or total_amount <= 0:
		return
	var script := _amber()
	var left := total_amount
	while left > 0:
		var a := mini(left, 5)
		left -= a
		var p := Area3D.new()
		p.set_script(script)
		p.set("kind", kind)
		p.set("amount", a)
		p.set("pop_out", true)
		p.set("magnet", magnet)
		p.top_level = true
		p.position = pos
		parent.add_child.call_deferred(p)
