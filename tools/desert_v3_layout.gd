class_name DesertV3Layout
extends RefCounted

## Bố cục map Sa Mạc V3 (288m × 224m) dạng DỮ LIỆU thuần túy.
## Dùng cho DesertV3Builder và DesertV3Decor để tạo ForestTerrain, nước, bậc thang, kiến trúc và rải đồ.
## TỌA ĐỘ: mét thế giới (x: Tây → Đông, z: Bắc → Nam), tâm (0, 0) ở giữa map.
## Độ cao h theo ô (2m): mặt đất y = 2h + 1.0.

const OX := -144.0
const OZ := -112.0
const VW := 144
const VD := 112
const CELL := 2.0
const FS := 0.5
const FINE := 4
const FW := 577 # VW * FINE + 1 = 144 * 4 + 1
const FD := 449 # VD * FINE + 1 = 112 * 4 + 1
const BASE_LEVEL := -2
const VOID_Y := -4.0

const SPAWN := Vector3(-92.0, 3.0, 48.0)
const GRAND_GATE_POS := Vector3(92.0, 7.0, -4.0)
const PYRAMID_POS := Vector3(114.0, 7.0, -4.0)

## Hố câu đố Quiz 1 và Quiz 2
const QUIZ1_PIT := Rect2(61.0, -41.0, 26.0, 26.0) # tâm (74, -28), x in [61, 87], z in [-41, -15]
const QUIZ1_PIT_Y := 5.8
const QUIZ1_STAIR := [70.0, -15.0, 78.0, -11.0, "S", 5.8, 7.0]

const QUIZ2_PIT := Rect2(61.0, 7.0, 26.0, 26.0) # tâm (74, 20), x in [61, 87], z in [7, 33]
const QUIZ2_PIT_Y := 5.8
const QUIZ2_STAIR := [70.0, 3.0, 78.0, 7.0, "N", 5.8, 7.0]

const THEM_KIM_TU_THAP := Rect2(56.0, -46.0, 78.0, 84.0)
const THEM_Y := 7.0

## Vùng bí mật vũ khí (Metroidvania weapon-gated) cho Task 5
const SECRETS := {
	"Secret01_HammerCliffGrotto": Vector3(-58.0, 5.0, 72.0),
	"Secret02_FanBuriedOasisVault": Vector3(-2.0, 3.0, 24.0),
	"Secret03_GunLakeTargetIsland": Vector3(-26.0, 11.0, -78.0),
	"Secret04_HammerAndFanRuinsCrypt": Vector3(40.0, 7.0, -30.0),
}

## Đa giác đất liền / viền sa mạc (bao quanh toàn bộ vùng chơi, ngoài viền là vực)
const LAND := [
	[-136, 104], [-120, 108], [-70, 106], [-20, 108], [30, 106], [80, 108], [132, 104],
	[140, 80], [142, 40], [140, 0], [142, -40], [140, -80], [136, -104],
	[110, -108], [60, -106], [10, -108], [-40, -106], [-90, -108], [-134, -104],
	[-142, -80], [-140, -40], [-142, 0], [-140, 40], [-142, 80]
]

## Khu vực chính: [tên, h, tâm x, tâm z, bán kính x, bán kính z, seed gồ ghề]
const ZONES := [
	# 1. Southwest Village & South Bluff (h = 0..2)
	["ThungLungLang", 1, -80, 36, 21, 20, 101],
	["LangPlaza", 1, -78, 36, 12, 10, 102],
	["AoLang", 0, -92, 41, 7, 6, 103],
	["SpawnCourtyard", 1, -92, 49, 8, 7, 104],
	["SuonNuiNam", 2, -48, 68, 24, 16, 105],
	["Secret01_Alcove", 2, -58, 72, 8, 7, 106],
	["SuonDongLang", 2, -38, 28, 18, 12, 107],

	# 2. Central Crossroads, U-Loop Dunes & Watchtower Mesa (h = 2..4)
	["Crossroads", 2, -20, 22, 16, 12, 201],
	["ConCatULoop", 2, -12, 18, 18, 12, 202],
	["SongBacMidBank", 2, -6, -10, 18, 28, 205],
	["DoiCatCao", 3, -22, 13, 12, 4, 203],
	["ThapCanhCo", 4, -22, 2, 10, 6, 204],

	# 3. Southeast Oasis & Bandit Camp (h = 0..1)
	["OcDaoTrungTam", 1, 18, 42, 26, 20, 301],
	["HoOcDao", 0, 18, 42, 16, 12, 302],
	["TraiCuopOcDao", 1, 45, 56, 16, 14, 303],
	["Secret02_Alcove", 1, -2, 24, 8, 7, 304],

	# 4. Canyon & Northern Highlands (h = 2..7)
	["HemNuiCat_1", 2, -52, -8, 12, 10, 401],
	["HemNuiCat_2", 2, -40, -16, 14, 10, 402],
	["HemNuiCat_3", 2, -26, -22, 12, 10, 403],
	["CanyonWalls_S", 4, -40, 2, 22, 8, 404],
	["CanyonWalls_N", 4, -40, -32, 22, 8, 405],
	["KhuVucKhoa", 3, -90, -56, 22, 18, 406],
	["SuonNuiBac", 3, -54, -48, 20, 16, 407],
	["HoThuongNguon", 3, -26, -64, 24, 20, 408],
	["HoNui_Bed", 2, -26, -64, 10, 8, 409],
	["Secret03_Island", 3, -26, -78, 9, 8, 410],
	["SongBacUpperBank", 3, -18, -46, 18, 18, 414],
	["NuiDen", 5, 14, -51, 16, 6, 411],
	["DenCoSaThach", 6, 14, -65, 18, 10, 412],
	["DinhVongCanh", 7, 14, -88, 16, 11, 413],

	# 5. East Ruins Plateau & Pyramid Terrace (h = 3)
	["CaoNguyenTanTich", 3, 42, -4, 18, 18, 501],
	["Secret04_Crypt", 3, 40, -30, 9, 8, 502],
	["ThemKimTuThap_Center", 3, 92, -4, 44, 34, 503],
	["ThemKimTuThap_East", 3, 118, -4, 24, 24, 507],
	["ThemKimTuThap_Quiz1Wing", 3, 74, -26, 21, 20, 505],
	["ThemKimTuThap_Quiz2Wing", 3, 74, 18, 21, 20, 506],
	["PyramidAvenue", 3, 76, -4, 24, 8, 504],
]

## Gờ núi cát viền ngoài (K_TREE height seeds) bao bọc Khu vực khóa Tây Bắc
const RIDGE_BLOBS := [
	[-118, -58, 18, 28, 4, 601], # Tường núi Tây Khu Vực Khóa
	[-90, -86, 26, 16, 4, 602],  # Tường núi Bắc Khu Vực Khóa
	[-106, -24, 20, 14, 4, 603], # Tường núi Nam Khu Vực Khóa (chừa cổ họng (-68, -32))
	[-62, -74, 18, 16, 4, 604],  # Vách nối Hồ Núi - Khu Vực Khóa
]

## Vùng làm phẳng tuyệt đối (không có gợn sóng cồn cát dune wave)
const FLAT_PADS := [
	Rect2(-98.0, 22.0, 40.0, 32.0),   # Làng và Quảng trường
	Rect2(-98.0, 42.0, 14.0, 14.0),   # Sân xuất phát (Spawn)
	Rect2(-28.0, -3.0, 14.0, 10.0),   # Đỉnh Tháp Canh Cổ
	Rect2(34.0, 46.0, 24.0, 20.0),    # Trại cướp Ốc Đảo
	Rect2(-60.0, -26.0, 40.0, 24.0),  # Lòng Hẻm Núi Cát
	Rect2(-98.0, -64.0, 22.0, 20.0),  # Khu Vực Khóa
	Rect2(2.0, -73.0, 24.0, 16.0),    # Đền Cổ Sa Thạch
	Rect2(4.0, -96.0, 20.0, 16.0),    # Đỉnh Vọng Cảnh
	Rect2(28.0, -16.0, 28.0, 26.0),   # Cao Nguyên Tàn Tích
	Rect2(56.0, -46.0, 74.0, 84.0),   # Thềm Kim Tự Tháp (gồm Quiz 1, Quiz 2, Đại lộ, Kim Tự Tháp)
	Rect2(-64.0, 66.0, 14.0, 14.0),   # Secret 01 Alcove
	Rect2(-8.0, 18.0, 14.0, 14.0),    # Secret 02 Alcove
	Rect2(-32.0, -84.0, 14.0, 14.0),  # Secret 03 Island
	Rect2(34.0, -36.0, 14.0, 14.0),   # Secret 04 Crypt
]

## Đường mòn kết nối 5 khu vực: [tên, h, bề rộng (m), [tọa độ...], kiểu splat ("dirt"|"paving")]
const PATHS := [
	["P_Spawn", 1, 6.0, [[-92, 48], [-86, 44], [-78, 36]], "paving"],
	["P_VillageEast_Low", 1, 6.0, [[-78, 36], [-60, 36]], "dirt"],
	["P_VillageEast_High", 2, 6.0, [[-54, 36], [-42, 30], [-20, 22], [2, 10]], "dirt"],
	["P_SouthFlank", 1, 5.0, [[-78, 36], [-66, 47], [-62, 58]], "dirt"],
	["P_SouthFlank_High", 2, 5.0, [[-58, 64], [-48, 68]], "dirt"],
	["P_EastBandit", 1, 5.0, [[18, 42], [34, 50], [45, 56]], "dirt"],
	["P_CrossroadsOasis_High", 2, 5.5, [[2, 10], [12, 14], [18, 18]], "dirt"],
	["P_CrossroadsOasis_Low", 1, 5.5, [[18, 24], [22, 34]], "dirt"],
	["P_CrossroadsCanyon", 2, 6.0, [[-20, 22], [-22, 20], [-28, 12], [-28, -6], [-24, -22]], "dirt"],
	["P_Canyon", 2, 5.5, [[-24, -22], [-32, -20], [-40, -16], [-48, -12], [-60, -14]], "dirt"],
	["P_CanyonNW", 3, 5.0, [[-62, -20], [-68, -26], [-68, -32], [-76, -42], [-90, -56]], "dirt"],
	["P_WatchtowerAscent_Mid", 3, 5.0, [[-22, 16], [-22, 11]], "dirt"],
	["P_WatchtowerAscent_High", 4, 5.0, [[-22, 7], [-22, 4]], "dirt"],
	["P_CrossroadsRuins_Low", 2, 6.0, [[-20, 22], [-6, 12], [2, 10], [18, 4]], "dirt"],
	["P_CrossroadsRuins_High", 3, 6.0, [[24, 4], [42, -4]], "dirt"],
	["P_OasisRuins_Low", 1, 6.0, [[28, 38], [38, 26], [42, 20]], "dirt"],
	["P_OasisRuins_High", 3, 6.0, [[42, 12], [42, -4]], "dirt"],
	["P_CrossroadsTemple_Low", 2, 6.0, [[2, 10], [2, -14]], "dirt"],
	["P_CrossroadsTemple_Mid", 3, 6.0, [[2, -20], [8, -32], [14, -40]], "dirt"],
	["P_CrossroadsTemple_High", 5, 6.0, [[14, -48], [14, -54]], "paving"],
	["P_TempleToWatchtower", 6, 6.0, [[14, -58], [14, -72]], "paving"],
	["P_OverlookAscent", 7, 5.0, [[14, -78], [14, -88]], "dirt"],
	["P_WatchtowerToLocked_Low", 3, 4.5, [[-26, -78], [-22, -84]], "dirt"],
	["P_WatchtowerToLocked_High", 7, 4.5, [[-14, -84], [4, -88]], "dirt"],
	["P_RuinsToTerrace", 3, 7.0, [[42, -4], [56, -4], [74, -4], [92, -4], [98, -4]], "paving"],
	["P_AvenueQuiz1", 3, 6.0, [[74, -4], [74, -11], [74, -15], [74, -28]], "paving"],
	["P_AvenueQuiz2", 3, 6.0, [[74, -4], [74, 3], [74, 7], [74, 20]], "paving"],
]

## Bậc thang sa mạc: [x0, z0, x1, z1, hướng đi lên "N"|"S"|"E"|"W", h_thấp, h_cao]
const STAIRS := [
	[-60, 33, -54, 39, "E", 1, 2],       # Làng (h=1) -> Lối đông Ngã tư (h=2)
	[-64, 58, -56, 64, "S", 1, 2],       # Làng phía nam cầu (h=1) -> Sườn Núi Nam (h=2)
	[15, 18, 21, 24, "N", 1, 2],         # Ốc đảo (h=1) -> Ngã tư (h=2)
	[-25, 16, -19, 20, "N", 2, 3],       # Cồn cát U-Loop (h=2) -> Đồi Cát Cao (h=3)
	[-25, 7, -19, 11, "N", 3, 4],        # Đồi Cát Cao (h=3) -> Tháp Canh Cổ (h=4)
	[-64, -20, -58, -14, "N", 2, 3],     # Hẻm núi (h=2) -> Khu vực khóa (h=3)
	[18, 1, 24, 7, "E", 2, 3],           # Ngã tư (h=2) -> Cao nguyên tàn tích (h=3)
	[39, 12, 45, 20, "N", 1, 3],         # Ốc đảo (h=1) -> Cao nguyên tàn tích (h=3)
	[-1, -20, 5, -14, "N", 2, 3],        # Ngã tư (h=2) -> Lối giữa đền (h=3)
	[11, -48, 17, -40, "N", 3, 5],       # Lối giữa đền (h=3) -> Tiền sảnh Núi Đền (h=5)
	[11, -58, 17, -54, "N", 5, 6],       # Tiền sảnh Núi Đền (h=5) -> Đền Cổ Sa Thạch (h=6)
	[11, -78, 17, -72, "N", 6, 7],       # Đền Cổ Sa Thạch (h=6) -> Đỉnh Vọng Cảnh (h=7)
	[-22, -87, -14, -81, "E", 3, 7],     # Hồ Thượng Nguồn (h=3) -> Đỉnh Vọng Cảnh (h=7)
	[70, -15, 78, -11, "S", 5.8, 7.0],   # Lối xuống Hố Quiz 1 (từ y=7.0 xuống y=5.8)
	[70, 3, 78, 7, "N", 5.8, 7.0],       # Lối xuống Hố Quiz 2 (từ y=7.0 xuống y=5.8)
]

## Hệ thống nước (FlowWater suối / sông / thác): [tên, bed, bank, width, pts]
const WATERS := [
	["SongNam", 0, 1, 4.4, [[-92, 42], [-80, 51], [-64, 52], [-45, 51], [-26, 48], [-12, 47], [0, 45], [10, 43], [18, 42]]],
	["SongBac_T3", 2, 3, 4.4, [[-24, -60], [-19, -48], [-14, -36]]],
	["SongBac_T2", 1, 2, 4.4, [[-14, -36], [-9, -22], [-4, -8], [1, 4], [6, 16]]],
	["SongBac_T1", 0, 1, 4.4, [[6, 16], [10, 24], [14, 32], [18, 38]]],
]

## Hồ nước: [tên, bed, bank, poly_pts]
const LAKES := [
	["AoLang", 0, 1, [[-99, 38], [-92, 35], [-85, 38], [-85, 44], [-92, 46], [-99, 44]]],
	["HoOcDao", 0, 1, [[2, 36], [18, 30], [32, 34], [34, 44], [28, 52], [14, 52], [2, 46]]],
	["HoNui", 2, 3, [[-36, -64], [-28, -56], [-16, -58], [-16, -68], [-26, -72], [-36, -68]]],
]

## Thác nước FlowWaterfall: [tên, x, z, width, h_top_bank, h_bot_bank]
const FALLS := [
	["Fall_SongBac_1", -14.0, -36.0, 4.6, 3, 2], # từ bank 3 (y=6.72m) xuống bank 2 (y=4.72m)
	["Fall_SongBac_2", 6.0, 16.0, 4.6, 2, 1],    # từ bank 2 (y=4.72m) xuống bank 1 (y=2.72m)
]

## Cầu gỗ / Cầu treo: [tên, x0, z0, x1, z1, width, h_bank]
const BRIDGES := [
	["Bridge_Village_South", -66.0, 47.0, -62.0, 57.0, 3.4, 1],
	["Bridge_SongBac_Crossroads", -7.0, 1.0, 5.0, 5.0, 3.6, 2],
	["Bridge_SongBac_North", -14.0, -23.0, -4.0, -19.0, 3.6, 2],
]

## Vùng cấm rải chướng ngại vật cứng (Decor không được cắm đá/cây chắn đường)
const WALK_CLEAR_CIRCLES := [
	[-92.0, 48.0, 8.0],   # Spawn courtyard
	[-78.0, 36.0, 14.0],  # Village plaza
	[-83.0, 44.0, 6.0],   # Village SW house
	[-73.0, 44.0, 6.0],   # Village SE house
	[-62.0, 36.0, 7.0],   # Village gate tower
	[-20.0, 22.0, 10.0],  # Crossroads
	[-22.0, 4.0, 9.0],    # Watchtower mesa
	[45.0, 56.0, 12.0],   # Bandit camp
	[-40.0, -16.0, 7.0],  # Canyon arch path
	[14.0, -64.0, 14.0],  # Temple courtyard
	[14.0, -88.0, 10.0],  # Overlook summit
	[42.0, -4.0, 14.0],   # Ruins center
	[74.0, -28.0, 16.0],  # Quiz 1 Pit
	[74.0, 20.0, 16.0],   # Quiz 2 Pit
	[60.0, -4.0, 8.0],    # Pyramid Avenue west
	[76.0, -4.0, 8.0],    # Pyramid Avenue mid
	[92.0, -4.0, 8.0],    # Grand Gate area
	[100.0, -4.0, 10.0],  # Pyramid west ramp
	[114.0, -4.0, 18.0],  # Pyramid summit
	[-58.0, 72.0, 7.0],   # Secret 01
	[-2.0, 24.0, 7.0],    # Secret 02
	[-26.0, -78.0, 7.0],  # Secret 03
	[40.0, -30.0, 7.0],   # Secret 04
]

## Kiến trúc chính đặt sẵn trong builder
const BUILDINGS := [
	# Làng Sa Mạc (h = 1, y = 3.0m)
	{"scene": "res://entities/objects/desert/desert_house_1f.tscn", "pos": Vector3(-84, 3.0, 29), "rot_y": deg_to_rad(15.0)},
	{"scene": "res://entities/objects/desert/desert_house_2f.tscn", "pos": Vector3(-83, 3.0, 44), "rot_y": deg_to_rad(80.0)},
	{"scene": "res://entities/objects/desert/desert_bazaar_shop.tscn", "pos": Vector3(-74, 3.0, 27), "rot_y": 0.0},
	{"scene": "res://entities/objects/desert/desert_house_1f.tscn", "pos": Vector3(-66, 3.0, 28), "rot_y": deg_to_rad(-20.0)},
	{"scene": "res://entities/objects/desert/desert_house_2f.tscn", "pos": Vector3(-73, 3.0, 44), "rot_y": deg_to_rad(165.0)},
	{"scene": "res://entities/objects/desert/desert_dry_well.tscn", "pos": Vector3(-75, 3.0, 36), "rot_y": 0.0},
	{"scene": "res://entities/objects/desert/desert_gate_tower.tscn", "pos": Vector3(-62, 3.0, 36), "rot_y": deg_to_rad(90.0)},

	# Trại cướp Ốc Đảo (h = 1, y = 3.0m)
	{"scene": "res://entities/objects/desert/torn_tent_large.tscn", "pos": Vector3(48, 3.0, 61), "rot_y": deg_to_rad(-140.0)},
	{"scene": "res://entities/objects/desert/torn_tent_small.tscn", "pos": Vector3(37, 3.0, 59), "rot_y": deg_to_rad(45.0)},
	{"scene": "res://entities/objects/desert/torn_tent_small.tscn", "pos": Vector3(52, 3.0, 55), "rot_y": deg_to_rad(-60.0)},
	{"scene": "res://entities/objects/desert/desert_extinguished_campfire.tscn", "pos": Vector3(45, 3.0, 58), "rot_y": 0.0},

	# Tháp Canh Cổ
	{"scene": "res://entities/objects/desert/ancient_watchtower.tscn", "pos": Vector3(-22, 9.0, 4), "rot_y": 0.0},

	# Cổng vòm Hẻm Núi Cát
	{"scene": "res://entities/objects/desert/sandstone_arch.tscn", "pos": Vector3(-40, 5.0, -16), "rot_y": 0.4},

	# Đền Cổ Sa Thạch
	{"scene": "res://entities/objects/desert/sandstone_temple.tscn", "pos": Vector3(14, 13.0, -64), "rot_y": 0.0},

	# Đại Kim Tự Tháp
	{"scene": "res://entities/objects/desert/pyramid_stepped_shell.tscn", "pos": Vector3(114, 7.0, -4), "rot_y": 0.0},
]


# =====================================================================
# Helper công cộng (Static methods)
# =====================================================================

static func y_from_h(h: float) -> float:
	return 2.0 * h + 1.0


static func h_from_y(y: float) -> float:
	return (y - 1.0) / 2.0


static func is_in_pit(x: float, z: float) -> int:
	if QUIZ1_PIT.has_point(Vector2(x, z)):
		return 1
	if QUIZ2_PIT.has_point(Vector2(x, z)):
		return 2
	return 0


static func is_in_flat_pad(x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for fp in FLAT_PADS:
		if fp.has_point(p):
			return true
	return false


static func is_in_clear_zone(x: float, z: float, margin: float = 0.0) -> bool:
	var p := Vector2(x, z)
	for c in WALK_CLEAR_CIRCLES:
		var center := Vector2(c[0], c[1])
		if p.distance_to(center) <= c[2] + margin:
			return true
	for s in STAIRS:
		if x >= s[0] - 1.5 - margin and x <= s[2] + 1.5 + margin and z >= s[1] - 1.5 - margin and z <= s[3] + 1.5 + margin:
			return true
	for br in BRIDGES:
		var a := Vector2(br[1], br[2])
		var b := Vector2(br[3], br[4])
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
		if d <= br[5] * 0.5 + 2.0 + margin:
			return true
	return false


static func is_near_path(x: float, z: float, extra_margin: float = 1.0) -> bool:
	var p := Vector2(x, z)
	for path in PATHS:
		var w: float = path[2]
		var pts: Array = path[3]
		for i in pts.size() - 1:
			var a := Vector2(pts[i][0], pts[i][1])
			var b := Vector2(pts[i + 1][0], pts[i + 1][1])
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) <= w * 0.5 + extra_margin:
				return true
	return false


## Ước lượng độ cao trước khi có dữ liệu lưới mịn
static func approx_height_at(x: float, z: float) -> float:
	var pit := is_in_pit(x, z)
	if pit > 0:
		return 5.8
	if THEM_KIM_TU_THAP.has_point(Vector2(x, z)):
		return 7.0
	if Rect2(2.0, -74.0, 24.0, 22.0).has_point(Vector2(x, z)):
		return 13.0
	if Rect2(4.0, -96.0, 20.0, 18.0).has_point(Vector2(x, z)):
		return 15.0
	if Rect2(-28.0, -2.0, 14.0, 14.0).has_point(Vector2(x, z)):
		return 9.0
	if Rect2(-98.0, 22.0, 44.0, 32.0).has_point(Vector2(x, z)):
		return 3.0
	return 5.0
