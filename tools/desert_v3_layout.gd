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
	["ThungLungLang_Arena07", 1, -90, 16, 12, 10, 108],
	["LangPlaza", 1, -78, 36, 12, 10, 102],
	["AoLang", 0, -94, 38.5, 10, 8, 103],
	["SpawnCourtyard", 1, -92, 50, 9, 6, 104],
	["BoSongNam_North", 1, -46, 40, 16, 9, 109],
	["SuonNuiNam", 2, -44, 68, 20, 14, 105],
	["BoSongNam_Arena", 1, -24, 64, 13, 11, 110],
	["Secret01_Alcove", 2, -57, 68.5, 8, 9, 106],
	["SuonDongLang", 2, -40, 24, 16, 9, 107],

	# 2. Central Crossroads, U-Loop Dunes & Watchtower Mesa (h = 2..4)
	["Crossroads", 2, -20, 22, 16, 12, 201],
	["ConCatULoop", 2, -16, 18, 16, 11, 202],
	["ConCat_WestMid", 3, -42, 16.5, 7, 2.5, 207],
	["ConCat_PuzzleTerrace", 2, -42, 25.5, 8.5, 6.4, 206],
	["ConCat_WestHighRidge", 4, -42, 12, 8, 5, 208],
	["ConCat_SpineDivide", 4, -34, 14, 3.2, 7.5, 209],
	["ConCat_RidgeLink", 4, -32, 6, 8, 4, 210],
	["SongBacMidBank", 2, -6, -10, 18, 28, 205],
	["DoiCatCao", 3, -22, 13, 11, 4, 203],
	["ThapCanhCo", 4, -22, 2, 10, 6, 204],

	# 3. Southeast Oasis & Bandit Camp (h = 0..1)
	["OcDaoTrungTam", 1, 18, 42, 26, 20, 301],
	["HoOcDao_NE_Meadow", 1, 28, 21, 10, 9, 305],
	["OasisRuins_MidLanding", 2, 42, 18.5, 7, 5, 306],
	["HoOcDao", 0, 18, 42, 16, 12, 302],
	["TraiCuopOcDao", 1, 45, 56, 16, 14, 303],
	["Secret02_Alcove", 1, -1.5, 27.5, 7, 9, 304],

	# 4. Canyon & Northern Highlands (h = 2..7)
	["HemNuiCat_1", 2, -52, -8, 12, 10, 401],
	["HemNuiCat_2", 2, -40, -16, 14, 10, 402],
	["HemNuiCat_3", 2, -26, -22, 12, 10, 403],
	["HemNuiCat_4_Arena02", 2, -24, -10, 11, 10, 415],
	["CanyonWalls_S", 4, -50, 2, 12, 6, 404],
	["CanyonWalls_N", 4, -39, -30, 14, 6, 405],
	["KhuVucKhoa", 3, -90, -56, 20, 17, 406],
	["SuonNuiBac", 3, -44, -48, 16, 12, 407],
	["SuonNuiBac_Dam", 3, -34, -48, 11, 7, 416],
	["HoThuongNguon", 3, -26, -64, 24, 20, 408],
	["HoThuongNguon_Arena11", 3, -45, -70, 11, 10, 417],
	["HoNui_Bed", 2, -26, -64, 10, 8, 409],
	["Secret03_Island", 3, -25.5, -77.5, 7, 7, 410],
	["SongBacUpperBank", 3, -18, -46, 16, 16, 414],
	["TempleApproach_Landing", 4, 4, -38, 14, 4, 418],
	["ThacNuocDen_Terrace", 5, -3.5, -50, 7.0, 8.0, 419],
	["NuiDen", 5, 14, -51, 16, 7, 411],
	["DenCoSaThach", 6, 14, -65, 14, 10, 412],
	["DinhVongCanh", 7, 14, -88, 16, 11, 413],

	# 5. East Ruins Plateau, Pyramid Terrace & Khu 17 Quang Truong Cap Truot (h = 2..3)
	["CaoNguyenTanTich", 3, 42, -4, 18, 18, 501],
	["Secret04_Crypt", 3, 40, -30.5, 8, 9, 502],
	["ThemKimTuThap_Center", 3, 92, -4, 44, 34, 503],
	["ThemKimTuThap_East", 3, 118, -4, 24, 24, 507],
	["ThemKimTuThap_Quiz1Wing", 3, 74, -26, 21, 20, 505],
	["ThemKimTuThap_Quiz2Wing", 3, 74, 18, 21, 20, 506],
	["PyramidAvenue", 3, 76, -4, 24, 8, 504],
	["ZiplineReturnRidge", 2, 82, 46, 18, 7, 509],
	["QuangTruongCapTruot", 2, 110, 45, 14, 12, 508],
]

## Đảo giữa hồ (rasterize SAU LAKES để không bị K_WATER đè mất):
## [tên, h, tâm x, tâm z, bán kính x, bán kính z, seed]
const ISLANDS := [
	["AoLangIsland", 1, -94.5, 38.5, 3.0, 2.6, 701],
	["OasisCenterIsland", 1, 18.0, 42.0, 5.6, 5.0, 702],
]

## Gờ núi cát viền ngoài (K_TREE height seeds) bao bọc Khu vực khóa Tây Bắc
const RIDGE_BLOBS := [
	[-118, -58, 18, 28, 7, 601], # Tường núi Tây Khu Vực Khóa (h=7 -> y=15.0m)
	[-90, -86, 26, 16, 7, 602],  # Tường núi Bắc Khu Vực Khóa (h=7 -> y=15.0m)
	[-106, -24, 20, 14, 7, 603], # Tường núi Nam Khu Vực Khóa (chừa cổ họng (-68, -32))
	[-66, -74, 14, 16, 7, 604],  # Vách nối Hồ Núi - Khu Vực Khóa (chừa Arena11 (-45,-70))
]

## Hẻm núi khóa NWLockedZone (vách 3 mặt + 2 cánh cổ họng h=7 khóa cliff_lock)
const NW_LOCKED_CANYON := {
	"id": "NWLockedZone",
	"floor_center": Vector2(-90.0, -56.0),
	"inner_rx": 18.0,
	"inner_rz": 16.0,
	"wall_thick": 5.0,
	"h_floor": 3,
	"h_wall": 7,
	"mouth_center": Vector2(-68.0, -32.0),
	"mouth_dir": Vector2(0.70710678, 0.70710678),
	"mouth_width": 5.2,
	"throat_start": Vector2(-78.0, -42.0),
	"throat_end": Vector2(-62.0, -26.0),
}

## Vách đá chữ U 3 mặt bao bọc 4 Secret Zones (h_wall >= h_floor + 4, chỉ 1 cửa hẹp 4.8..5.0m)
const ENCLOSURES := [
	{
		"id": "Secret01_HammerCliffGrotto",
		"floor_center": Vector2(-57.0, 68.5),
		"inner_rx": 8.0,
		"inner_rz": 6.0,
		"wall_thick": 4.0,
		"h_floor": 2,
		"h_wall": 6,
		"mouth_dir": "E",
		"mouth_center": Vector2(-49.0, 68.5),
		"mouth_width": 4.8,
	},
	{
		"id": "Secret02_FanBuriedOasisVault",
		"floor_center": Vector2(-1.5, 27.5),
		"inner_rx": 8.0,
		"inner_rz": 5.5,
		"wall_thick": 3.0,
		"h_floor": 1,
		"h_wall": 5,
		"mouth_dir": "E",
		"mouth_center": Vector2(6.5, 27.5),
		"mouth_width": 4.8,
	},
	{
		"id": "Secret03_GunLakeTargetIsland",
		"floor_center": Vector2(-25.5, -77.5),
		"inner_rx": 3.5,
		"inner_rz": 4.0,
		"wall_thick": 4.0,
		"h_floor": 3,
		"h_wall": 7,
		"mouth_dir": "S",
		"mouth_center": Vector2(-26.0, -73.0),
		"mouth_width": 4.8,
	},
	{
		"id": "Secret04_HammerAndFanRuinsCrypt",
		"floor_center": Vector2(40.0, -30.5),
		"inner_rx": 4.5,
		"inner_rz": 6.0,
		"wall_thick": 4.0,
		"h_floor": 3,
		"h_wall": 7,
		"mouth_dir": "S",
		"mouth_center": Vector2(40.0, -24.0),
		"mouth_width": 5.0,
	},
]

## Vùng làm phẳng tuyệt đối (không có gợn sóng cồn cát dune wave)
const FLAT_PADS := [
	Rect2(-98.0, 22.0, 40.0, 32.0),   # Làng và Quảng trường
	Rect2(-100.0, 7.0, 20.0, 18.0),   # Arena 07 Thung Lũng Làng Bắc
	Rect2(-98.0, 45.0, 14.0, 11.0),   # Sân xuất phát (Spawn)
	Rect2(-57.0, 33.0, 18.0, 17.0),   # Arena 01 Bờ Sông Nam Bắc
	Rect2(-35.0, 54.0, 22.0, 20.0),   # Arena 08 Bờ Sông Nam
	Rect2(-48.0, 20.0, 12.0, 10.0),   # Cồn Cát Puzzle Terrace (~12x10m)
	Rect2(-28.0, -3.0, 14.0, 10.0),   # Đỉnh Tháp Canh Cổ
	Rect2(19.0, 13.0, 18.0, 16.0),    # Arena 09 Bờ Đông Bắc Hồ Ốc Đảo
	Rect2(36.0, 15.0, 12.0, 7.0),     # Chiếu nghỉ cầu thang Ốc Đảo -> Tàn Tích
	Rect2(34.0, 46.0, 24.0, 20.0),    # Trại cướp Ốc Đảo (Arena 03)
	Rect2(-60.0, -26.0, 44.0, 24.0),  # Lòng Hẻm Núi Cát (gồm Arena 02)
	Rect2(-102.0, -66.0, 24.0, 20.0), # Khu Vực Khóa
	Rect2(-55.0, -57.0, 31.0, 17.0),  # Sườn Núi Bắc & Đập Núi Bắc (Arena 10 + Dam Puzzle)
	Rect2(-54.0, -78.0, 18.0, 16.0),  # Arena 11 Hồ Thượng Nguồn
	Rect2(-11.0, -58.0, 14.0, 16.0),  # Thác Nước Đền Terrace (Arena 12)
	Rect2(4.0, -58.0, 20.0, 15.0),    # Tiền Sảnh Đền Cổ (Arena 04)
	Rect2(-2.0, -41.0, 20.0, 6.0),    # Chiếu nghỉ h=4 Lối lên Đền & Thác Nước
	Rect2(2.0, -73.0, 24.0, 16.0),    # Đền Cổ Sa Thạch
	Rect2(4.0, -96.0, 20.0, 16.0),    # Đỉnh Vọng Cảnh (Arena 13)
	Rect2(28.0, -16.0, 28.0, 26.0),   # Cao Nguyên Tàn Tích (Arena 05 + plaza)
	Rect2(56.0, -46.0, 74.0, 84.0),   # Thềm Kim Tự Tháp (gồm Quiz 1, Quiz 2, Đại lộ, Kim Tự Tháp)
	Rect2(98.0, 35.0, 24.0, 20.0),    # Khu 17 Quảng Trường Cáp Trượt (Arena 14, r~11m)
	Rect2(-65.0, 62.5, 16.0, 12.0),   # Secret 01 Alcove
	Rect2(-9.5, 22.0, 16.0, 11.0),    # Secret 02 Alcove
	Rect2(-29.5, -82.0, 8.0, 9.5),    # Secret 03 Island
	Rect2(35.0, -37.0, 10.0, 13.0),   # Secret 04 Crypt
]

## 14 Đấu trường (Arenas): [id, x, z, radius, h]
const ARENAS := [
	["Arena01_SouthValleyPatrol", -48.0, 42.0, 7.5, 1],
	["Arena02_DunesCanyonAmbush", -24.0, -10.0, 8.5, 2],
	["Arena03_OasisBanditCamp", 44.0, 54.0, 9.0, 1],
	["Arena04_TempleCourtyard", 14.0, -50.0, 7.8, 5],
	["Arena05_RuinsPlateau", 42.0, -4.0, 8.5, 3],
	["Arena06_PyramidSummitBoss", 114.0, -4.0, 8.5, 7],
	["Arena07_ThungLungLang", -90.0, 16.0, 8.0, 1],
	["Arena08_BoSongNam", -24.0, 64.0, 8.5, 1],
	["Arena09_HoOcDaoMeadow", 28.0, 21.0, 7.5, 1],
	["Arena10_DapNuiBac", -46.0, -48.0, 8.0, 3],
	["Arena11_HoThuongNguon", -45.0, -70.0, 7.5, 3],
	["Arena12_ThacNuocDen", -4.0, -50.0, 7.5, 5],
	["Arena13_DinhVongCanh", 14.0, -88.0, 7.5, 7],
	["Arena14_QuangTruongCapTruot", 110.0, 44.0, 9.0, 2],
]

## Đường mòn kết nối các khu vực: [tên, h, bề rộng (m), [tọa độ...], kiểu splat ("dirt"|"paving")]
const PATHS := [
	["P_Spawn", 1, 6.0, [[-92, 48], [-86, 44], [-78, 36]], "paving"],
	["P_VillageArena07", 1, 5.0, [[-78, 36], [-82, 25], [-90, 16]], "dirt"],
	["P_VillageEast_Low", 1, 6.0, [[-78, 36], [-60, 36]], "dirt"],
	["P_VillageSouthRiver_North", 1, 5.5, [[-60, 36], [-48, 42], [-34, 42], [-24, 43]], "dirt"],
	["P_VillageEast_High", 2, 6.0, [[-54, 36], [-42, 26], [-30, 24], [-20, 22]], "dirt"],
	["P_ConCat_ULoop", 4, 4.5, [[-42, 12], [-32, 6], [-22, 4]], "dirt"],
	["P_SouthFlank", 1, 5.0, [[-78, 36], [-68, 42], [-64, 46.5]], "dirt"],
	["P_SouthBridge_SouthBank", 1, 5.0, [[-64, 57.0], [-48, 57.5]], "dirt"],
	["P_SouthFlank_High", 2, 5.0, [[-48, 63], [-48, 68], [-36, 63]], "dirt"],
	["P_Secret01_Mouth", 2, 5.5, [[-43, 68.5], [-57, 68.5]], "dirt"],
	["P_SouthRiver_South", 1, 5.0, [[-30, 63], [-24, 60], [-24, 53]], "dirt"],
	["P_SongNamNorth_Oasis", 1, 5.0, [[-24, 43], [-12, 41], [-2, 40], [4, 38], [5.5, 27]], "dirt"],
	["P_NorthOasis_Pier", 1, 5.0, [[5.5, 27], [4.5, 36], [2.5, 42]], "dirt"],
	["P_NorthOasis_EastBank", 1, 5.0, [[17.5, 22], [18, 16]], "dirt"],
	["P_EastBandit", 1, 5.0, [[17.5, 22], [28, 22], [35, 36], [38, 46], [44, 54]], "dirt"],
	["P_OasisRuins_Low", 1, 5.5, [[28, 26], [42, 29], [42, 27]], "dirt"],
	["P_OasisRuins_Mid", 2, 5.5, [[42, 22], [42, 15]], "dirt"],
	["P_OasisRuins_High", 3, 6.0, [[42, 10], [42, -4]], "dirt"],
	["P_Crossroads_BridgeWest", 2, 6.0, [[-20, 22], [-10, 10], [-7, 0]], "dirt"],
	["P_Secret02_Mouth", 1, 5.5, [[12.0, 27.5], [-1.5, 27.5]], "dirt"],
	["P_CrossroadsCanyon", 2, 6.0, [[-20, 22], [-24, 18], [-27, 8], [-27, -6], [-24, -22]], "dirt"],
	["P_Canyon", 2, 5.5, [[-24, -22], [-32, -20], [-40, -16], [-48, -12], [-60, -14]], "dirt"],
	["P_BridgeNorth_West", 2, 5.5, [[-24, -22], [-14, -20]], "dirt"],
	["P_BridgeNorth_East", 2, 5.5, [[-4, -23.6], [-2.5, -16], [2, -14]], "dirt"],
	["P_CanyonNW", 3, 5.0, [[-61, -20], [-64, -28], [-71, -35], [-77, -41], [-90, -56]], "dirt"],
	["P_CanyonToDam", 3, 5.0, [[-61, -20], [-56, -32], [-46, -48], [-32, -48], [-25, -45.6]], "dirt"],
	["P_DamToUpperLake_West", 3, 5.0, [[-46, -48], [-46, -60], [-45, -70], [-36, -54], [-25, -45.6]], "dirt"],
	["P_UpperRiverEast", 3, 4.5, [[-13, -50.4], [-13, -64], [-11.5, -73]], "dirt"],
	["P_WatchtowerAscent_Mid", 3, 5.0, [[-22, 16], [-22, 11]], "dirt"],
	["P_WatchtowerAscent_High", 4, 5.0, [[-22, 7], [-22, 4]], "dirt"],
	["P_CrossroadsRuins_Low", 2, 6.0, [[5, -4], [18, 4]], "dirt"],
	["P_NorthOasis_ToRuinsStair", 2, 5.0, [[18, 11], [18, 4]], "dirt"],
	["P_CrossroadsRuins_High", 3, 6.0, [[24, 4], [42, -4]], "dirt"],
	["P_CrossroadsTemple_Low", 2, 6.0, [[5, -4], [2, -14]], "dirt"],
	["P_CrossroadsTemple_Mid", 3, 6.0, [[2, -20], [10, -26], [14, -30.5]], "dirt"],
	["P_CrossroadsTemple_Landing", 4, 5.5, [[14, -35], [14, -39.5]], "dirt"],
	["P_TempleLandingToFalls", 4, 5.0, [[14, -37.5], [-5, -37.5]], "dirt"],
	["P_CrossroadsTemple_High", 5, 6.0, [[14, -44], [14, -54]], "paving"],
	["P_TempleFallsTerrace", 5, 5.5, [[14, -50], [-5.5, -50]], "paving"],
	["P_TempleToWatchtower", 6, 6.0, [[14, -58], [14, -72]], "paving"],
	["P_OverlookAscent", 7, 5.0, [[14, -78], [14, -88]], "dirt"],
	["P_OverlookNorth_L1", 3, 6.0, [[-14, -56], [-13.5, -72]], "dirt"],
	["P_OverlookNorth_L2", 4, 6.0, [[-13.5, -72], [-13.5, -84]], "dirt"],
	["P_OverlookNorth_L3", 5, 6.0, [[-13.5, -84], [-13.5, -88.5], [-1, -88.5]], "dirt"],
	["P_OverlookNorth_L4", 6, 6.0, [[-1, -88.5], [3, -88.5]], "dirt"],
	["P_OverlookNorth_Top", 7, 6.0, [[3, -88.5], [14, -88]], "dirt"],
	["P_RuinsToSecret04", 3, 5.0, [[42, -4], [40, -14], [40, -24]], "paving"],
	["P_RuinsToTerrace", 3, 7.0, [[42, -4], [56, -4], [74, -4], [92, -4], [98, -4]], "paving"],
	["P_AvenueQuiz1", 3, 6.0, [[74, -4], [74, -11], [74, -15], [74, -28]], "paving"],
	["P_AvenueQuiz2", 3, 6.0, [[74, -4], [74, 3], [74, 7], [74, 20]], "paving"],
	["P_ZiplineReturn_High", 2, 5.5, [[110, 44], [98, 46], [82, 46], [68, 46]], "dirt"],
	["P_ZiplineReturn_Low", 1, 5.5, [[62, 46], [48, 46], [36, 44]], "dirt"],
	["P_ZiplineReturn_Camp", 1, 5.0, [[48, 46], [45, 54]], "dirt"],
]

## Bậc thang sa mạc: [x0, z0, x1, z1, hướng đi lên "N"|"S"|"E"|"W", h_thấp, h_cao]
const STAIRS := [
	[-60, 33, -54, 39, "E", 1, 2],       # Làng (h=1) -> Cồn Cát / Ngã tư (h=2)
	[-51, 58, -45, 63, "S", 1, 2],       # Cầu Làng Nam (h=1) -> Sườn Núi Nam (h=2)
	[-36, 60, -30, 66, "W", 1, 2],       # Bờ Sông Nam (h=1) -> Sườn Núi Nam (h=2)
	# (Cửa Secret02 đã xoay sang Đông, mở thông trực tiếp ở h = 1 nên không cần cầu thang bắc)
	[15, 11, 21, 16, "N", 1, 2],         # Cầu Bắc Ốc Đảo (h=1) -> Ngã tư (h=2)
	[-25, 16, -19, 20, "N", 2, 3],       # Cồn cát U-Loop (h=2) -> Đồi Cát Cao (h=3)
	[-25, 7, -19, 11, "N", 3, 4],        # Đồi Cát Cao (h=3) -> Tháp Canh Cổ (h=4)
	[-64, -20, -58, -14, "N", 2, 3],     # Hẻm núi (h=2) -> Khu vực khóa / Đập (h=3)
	[18, 1, 24, 7, "E", 2, 3],           # Ngã tư (h=2) -> Cao nguyên tàn tích (h=3)
	[39, 22, 45, 27, "N", 1, 2],         # Ốc đảo (h=1) -> Chiếu nghỉ Tàn Tích (h=2)
	[39, 10, 45, 15, "N", 2, 3],         # Chiếu nghỉ Tàn Tích (h=2) -> Cao nguyên tàn tích (h=3)
	[-1, -20, 5, -14, "N", 2, 3],        # Ngã tư (h=2) -> Lối giữa đền (h=3)
	[11, -35, 17, -30.5, "N", 3, 4],     # Lối giữa đền (h=3) -> Chiếu nghỉ h=4
	[11, -44, 17, -39.5, "N", 4, 5],     # Chiếu nghỉ (h=4) -> Tiền sảnh Núi Đền (h=5)
	[-8, -42, -2, -37.5, "N", 4, 5],     # Chiếu nghỉ (h=4) -> Thác Nước Đền Terrace (h=5)
	[11, -58, 17, -54, "N", 5, 6],       # Tiền sảnh Núi Đền (h=5) -> Đền Cổ Sa Thạch (h=6)
	[11, -78, 17, -72, "N", 6, 7],       # Đền Cổ Sa Thạch (h=6) -> Đỉnh Vọng Cảnh (h=7)
	[-16, -77, -11, -72, "N", 3, 4],     # Hồ Thượng Nguồn Đông (h=3) -> Thềm Bắc (h=4)
	[-16, -89, -11, -84, "N", 4, 5],     # Thềm Bắc (h=4) -> Thềm Bắc (h=5)
	[-6, -91, -1, -86, "E", 5, 6],       # Thềm Bắc (h=5) -> Sườn Tây Đỉnh (h=6)
	[3, -91, 8, -86, "E", 6, 7],         # Sườn Tây Đỉnh (h=6) -> Đỉnh Vọng Cảnh (h=7)
	[62, 43, 68, 49, "E", 1, 2],         # Đường về Ốc Đảo (h=1) -> Quảng Trường Cáp Trượt (h=2)
	[70, -15, 78, -11, "S", 5.8, 7.0],   # Lối xuống Hố Quiz 1 (từ y=7.0 xuống y=5.8)
	[70, 3, 78, 7, "N", 5.8, 7.0],       # Lối xuống Hố Quiz 2 (từ y=7.0 xuống y=5.8)
]

## Hệ thống nước (FlowWater suối / sông / thác): [tên, bed, bank, width, pts]
const WATERS := [
	["SongNam", 0, 1, 4.4, [[-88, 42], [-80, 51], [-64, 52], [-45, 53], [-24, 48], [-12, 47], [0, 45], [5, 43]]],
	["SongBac_T3", 2, 3, 4.4, [[-24, -60], [-19, -48], [-14, -36]]],
	["SongBac_T2", 1, 2, 4.4, [[-14, -36], [-9, -22], [-4, -8], [2, 4], [8, 16]]],
	["SongBac_T1", 0, 1, 4.4, [[8, 16], [12, 24], [15, 32]]],
]

## Hồ nước: [tên, bed, bank, poly_pts]
const LAKES := [
	["AoLang", 0, 1, [[-103, 36], [-94, 31.5], [-87, 35], [-87, 42.5], [-93, 45.0], [-102, 42]]],
	["HoOcDao", 0, 1, [[5.5, 36], [18, 30], [32, 34], [34, 44], [28, 52], [14, 52], [2, 46], [2, 40.5]]],
	["HoNui", 2, 3, [[-36, -64], [-32, -71], [-21, -71], [-16, -68], [-16, -58], [-28, -56]]],
]

## Thác nước FlowWaterfall: [tên, x, z, width, h_top_bank, h_bot_bank]
const FALLS := [
	["Fall_SongBac_1", -14.0, -36.0, 4.6, 3, 2], # từ bank 3 (y=6.72m) xuống bank 2 (y=4.72m)
	["Fall_SongBac_2", 8.0, 16.0, 4.6, 2, 1],    # từ bank 2 (y=4.72m) xuống bank 1 (y=2.72m)
]

## Cầu gỗ / Cầu treo: [tên, x0, z0, x1, z1, width, h_bank]
const BRIDGES := [
	["Bridge_Village_South", -64.0, 46.5, -64.0, 57.0, 3.4, 1],
	["Bridge_SongNam", -24.0, 43.0, -24.0, 53.0, 3.6, 1],
	["Bridge_NorthOasis", 6.5, 27.0, 17.5, 22.0, 3.4, 1],
	["Bridge_SongBac_Crossroads", -7.0, 0.0, 5.0, -4.0, 3.6, 2],
	["Bridge_SongBac_North", -14.0, -20.0, -4.0, -23.6, 3.6, 2],
	["Bridge_SongBac_Upper", -25.0, -45.6, -13.0, -50.4, 3.4, 3],
]

## Hành lang cáp trượt Khu 17 (từ Đỉnh Kim Tự Tháp xuống Quảng Trường Cáp Trượt): [ptA, ptB, half_width]
const ZIPLINE_CORRIDOR := [Vector2(114.0, -4.0), Vector2(110.0, 44.0), 4.5]

## Vùng cấm rải chướng ngại vật cứng (Decor không được cắm đá/cây chắn đường)
const WALK_CLEAR_CIRCLES := [
	[-92.0, 48.0, 8.0],   # Spawn courtyard
	[-94.5, 38.5, 3.5],   # AoLangIsland
	[18.0, 42.0, 6.0],    # OasisCenterIsland
	[-78.0, 36.0, 14.0],  # Village plaza
	[-90.0, 16.0, 9.0],   # Arena 07 Village North
	[-94.0, 28.0, 6.0],   # Village W 2F house (relocated)
	[-67.0, 43.0, 6.0],   # Village SE 1F house (relocated)
	[-62.0, 36.0, 7.0],   # Village gate tower
	[-48.0, 42.0, 8.5],   # Arena 01 South Valley Patrol
	[-42.0, 25.0, 7.5],   # ConCat Puzzle Terrace
	[-29.0, 48.5, 6.0],   # SongNam Water Wheel bank
	[-24.0, 64.0, 9.5],   # Arena 08 Bo Song Nam
	[-20.0, 22.0, 10.0],  # Crossroads
	[-22.0, 4.0, 9.0],    # Watchtower mesa
	[28.0, 21.0, 8.5],    # Arena 09 Ho Oc Dao NE
	[44.0, 54.0, 12.0],   # Bandit camp / Arena 03
	[44.0, 41.0, 5.0],    # BanditVault North rim
	[-40.0, -16.0, 7.0],  # Canyon arch path
	[-24.0, -10.0, 9.5],  # Arena 02 Dunes Canyon
	[-46.0, -48.0, 9.0],  # Arena 10 Dap Nui Bac
	[-32.0, -48.0, 8.5],  # SuonNuiBac_Dam puzzle terrace
	[-45.0, -70.0, 8.5],  # Arena 11 Ho Thuong Nguon
	[-4.0, -50.0, 8.5],   # ThacNuocDen_Terrace / Arena 12
	[14.0, -50.0, 8.5],   # Arena 04 Temple Courtyard
	[14.0, -64.0, 14.0],  # Temple courtyard
	[14.0, -88.0, 10.0],  # Overlook summit / Arena 13
	[42.0, -4.0, 14.0],   # Ruins center / Arena 05
	[74.0, -28.0, 16.0],  # Quiz 1 Pit
	[74.0, 20.0, 16.0],   # Quiz 2 Pit
	[60.0, -4.0, 8.0],    # Pyramid Avenue west
	[76.0, -4.0, 8.0],    # Pyramid Avenue mid
	[92.0, -4.0, 8.0],    # Grand Gate area
	[100.0, -4.0, 10.0],  # Pyramid west ramp
	[114.0, -4.0, 18.0],  # Pyramid summit / Arena 06
	[110.0, 44.0, 12.0],  # Khu 17 QuangTruongCapTruot / Arena 14
	[-90.0, -56.0, 12.0], # NWLockedZone Sanctuary
	[-70.0, -34.0, 6.5],  # NWLockedZone Mouth & Gate Throat
	[-57.0, 68.5, 8.0],   # Secret 01 interior
	[-49.0, 68.5, 4.5],   # Secret 01 gate throat (East)
	[-1.5, 27.5, 9.0],    # Secret 02 interior
	[6.5, 27.5, 4.5],     # Secret 02 mouth (East)
	[-25.5, -77.5, 7.5],  # Secret 03 interior
	[-26.0, -73.0, 4.5],  # Secret 03 mouth
	[40.0, -30.5, 8.5],   # Secret 04 interior
	[40.0, -24.0, 4.5],   # Secret 04 mouth
]

## Kiến trúc chính đặt sẵn trong builder
const BUILDINGS := [
	# Làng Sa Mạc (h = 1, y = 3.0m)
	{"scene": "res://entities/objects/desert/desert_house_1f.tscn", "pos": Vector3(-84, 3.0, 29), "rot_y": deg_to_rad(15.0)},
	{"scene": "res://entities/objects/desert/desert_house_2f.tscn", "pos": Vector3(-94, 3.0, 28), "rot_y": deg_to_rad(35.0), "scale": 0.95},
	{"scene": "res://entities/objects/desert/desert_bazaar_shop.tscn", "pos": Vector3(-74, 3.0, 27), "rot_y": 0.0},
	{"scene": "res://entities/objects/desert/desert_house_1f.tscn", "pos": Vector3(-66, 3.0, 28), "rot_y": deg_to_rad(-20.0)},
	{"scene": "res://entities/objects/desert/desert_house_1f.tscn", "pos": Vector3(-67, 3.0, 43), "rot_y": deg_to_rad(120.0), "scale": 0.85},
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
	for isl in ISLANDS:
		var ic := Vector2(float(isl[2]), float(isl[3]))
		var ir := maxf(float(isl[4]), float(isl[5]))
		if p.distance_to(ic) <= ir + margin:
			return true
	var z_a: Vector2 = ZIPLINE_CORRIDOR[0]
	var z_b: Vector2 = ZIPLINE_CORRIDOR[1]
	var z_hw: float = ZIPLINE_CORRIDOR[2]
	if p.distance_to(Geometry2D.get_closest_point_to_segment(p, z_a, z_b)) <= z_hw + margin:
		return true
	for s in STAIRS:
		var min_sx: float = minf(float(s[0]), float(s[2]))
		var max_sx: float = maxf(float(s[0]), float(s[2]))
		var min_sz: float = minf(float(s[1]), float(s[3]))
		var max_sz: float = maxf(float(s[1]), float(s[3]))
		if x >= min_sx - 1.5 - margin and x <= max_sx + 1.5 + margin and z >= min_sz - 1.5 - margin and z <= max_sz + 1.5 + margin:
			return true
	for br in BRIDGES:
		var a := Vector2(br[1], br[2])
		var b := Vector2(br[3], br[4])
		var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
		if d <= br[5] * 0.5 + 2.0 + margin:
			return true
	return false


static func is_in_enclosure_interior(x: float, z: float, margin: float = 0.0) -> bool:
	var p := Vector2(x, z)
	for enc: Dictionary in ENCLOSURES:
		var fc: Vector2 = enc["floor_center"]
		var rx: float = float(enc["inner_rx"]) + margin
		var rz: float = float(enc["inner_rz"]) + margin
		if absf(x - fc.x) <= rx and absf(z - fc.y) <= rz:
			return true
		var mc: Vector2 = enc["mouth_center"]
		var mw: float = float(enc["mouth_width"]) * 0.5 + margin
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, fc, mc)) <= mw:
			return true
	var nw_fc: Vector2 = NW_LOCKED_CANYON["floor_center"]
	var nw_rx: float = float(NW_LOCKED_CANYON["inner_rx"]) + margin
	var nw_rz: float = float(NW_LOCKED_CANYON["inner_rz"]) + margin
	if absf(x - nw_fc.x) <= nw_rx and absf(z - nw_fc.y) <= nw_rz:
		return true
	var t_a: Vector2 = NW_LOCKED_CANYON["throat_start"]
	var t_b: Vector2 = NW_LOCKED_CANYON["throat_end"]
	var t_hw: float = float(NW_LOCKED_CANYON["mouth_width"]) * 0.5 + margin
	if p.distance_to(Geometry2D.get_closest_point_to_segment(p, t_a, t_b)) <= t_hw:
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
	if Rect2(98.0, 35.0, 24.0, 20.0).has_point(Vector2(x, z)):
		return 5.0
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
