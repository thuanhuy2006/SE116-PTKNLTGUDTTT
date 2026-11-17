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
	"Secret01_HammerCliffGrotto": Vector3(-60.0, 5.0, 70.0),
	"Secret02_FanBuriedOasisVault": Vector3(-4.5, 3.0, 28.0),
	"Secret03_GunLakeTargetIsland": Vector3(-26.0, 11.0, -78.0),
	"Secret04_HammerAndFanRuinsCrypt": Vector3(40.0, 7.0, -30.5),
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
	["BoSongNam_North", 1, -40, 41, 22, 9, 109],
	["BoSongNam_StairApproach", 1, -24, 41, 8, 5, 111],
	["BoSongNam_Arena", 1, -24, 64, 13, 11, 110],
	["BoSongNam_WestMeadow", 1, -37, 67, 11, 10, 105],
	["Secret01_Landing", 2, -48.5, 70.0, 4.5, 4.5, 112],
	["Secret01_Alcove", 2, -60, 70.0, 8, 8, 106],
	["SuonDongLang", 2, -39, 25, 13, 8, 107],

	# 2. Central Crossroads, U-Loop Dunes & Watchtower Mesa (h = 2..4)
	["Crossroads", 2, -22.5, 23.0, 8.5, 9.5, 201],
	["ConCatULoop", 2, -26.5, 18.0, 9.0, 9.5, 202],
	["ConCat_PuzzleTerrace", 2, -42, 25.5, 9.5, 7.5, 206],
	["SongBacMidBank", 2, -6, -12, 16, 23, 205],
	["WatchtowerSlope_Shelf", 3, -22, 13.0, 8.5, 4.5, 203],
	["ThapCanhCo", 4, -22, 2, 11, 7.5, 204],

	# 3. Southeast Oasis & Bandit Camp (h = 0..1)
	["OcDaoTrungTam", 1, 18, 42, 26, 20, 301],
	["Secret02_Meadow", 1, 1.0, 26.0, 13.0, 12.0, 307],
	["HoOcDao_NE_Meadow", 1, 26, 20, 12, 10, 305],
	["OasisRuins_MidLanding", 2, 42, 18.5, 7, 5, 306],
	["RuinsApproach_Shelf", 2, 16, 5, 7, 7, 308],
	["HoOcDao", 0, 18, 42, 16, 12, 302],
	["TraiCuopOcDao", 1, 46, 56, 19, 16, 303],
	["Secret02_Alcove", 1, -5.5, 27.2, 9.8, 9.0, 304],

	# 4. Canyon & Northern Highlands (h = 2..7)
	["HemNuiCat_1", 2, -52, -8, 12, 10, 401],
	["HemNuiCat_2", 2, -40, -16, 14, 10, 402],
	["HemNuiCat_3", 2, -26, -22, 12, 10, 403],
	["HemNuiCat_4_Arena02", 2, -24, -10, 11, 10, 415],
	["CanyonWalls_S", 4, -50, 2, 12, 6, 404],
	["CanyonWalls_N", 4, -39, -30, 14, 6, 405],
	["KhuVucKhoa", 3, -90, -56, 20, 17, 406],
	["CanyonNW_Landing", 3, -59, -20, 8, 6, 420],
	["SuonNuiBac", 3, -44, -48, 16, 12, 407],
	["SuonNuiBac_Dam", 3, -34, -48, 11, 7, 416],
	["HoThuongNguon", 3, -26, -64, 24, 20, 408],
	["HoThuongNguon_Arena11", 3, -45, -70, 11, 10, 417],
	["HoNui_Bed", 2, -26, -64, 10, 8, 409],
	["Secret03_Island", 3, -25.5, -77.5, 7, 7, 410],
	["SongBacUpperBank", 3, -18, -46, 16, 16, 414],
	["TempleApproach_MidShelf", 3, 10, -26, 10, 7, 421],
	["TempleApproach_Landing", 4, 5, -38.5, 16, 5.5, 418],
	["ThacNuocDen_Terrace", 5, -3.5, -51, 9.0, 9.0, 419],
	["NuiDen", 5, 14, -50, 16, 8, 411],
	["DenCoSaThach", 6, 14, -68, 17, 11, 412],
	["DinhVongCanh", 7, 14, -90, 14, 10, 413],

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

## Gờ núi cát viền ngoài (K_TREE height seeds) bao bọc Khu vực khóa Tây Bắc (hạ từ h=7 xuống h=5 ~ 11m để không che tầm nhìn camera)
const RIDGE_BLOBS := [
	[-118, -58, 18, 28, 5, 601], # Tường núi Tây Khu Vực Khóa (h=5 -> y=11.0m)
	[-90, -86, 26, 16, 5, 602],  # Tường núi Bắc Khu Vực Khóa (h=5 -> y=11.0m)
	[-106, -24, 20, 14, 5, 603], # Tường núi Nam Khu Vực Khóa (chừa cổ họng (-68, -32))
	[-66, -74, 14, 16, 5, 604],  # Vách nối Hồ Núi - Khu Vực Khóa (chừa Arena11 (-45,-70))
]

## Hẻm núi khóa NWLockedZone (vách 3 mặt + 2 cánh cổ họng h=5 -> 11m khóa cliff_lock, giảm ~1/3 chiều cao núi so với 15m cũ)
const NW_LOCKED_CANYON := {
	"id": "NWLockedZone",
	"floor_center": Vector2(-90.0, -56.0),
	"inner_rx": 18.0,
	"inner_rz": 16.0,
	"wall_thick": 5.0,
	"h_floor": 3,
	"h_wall": 5,
	"mouth_center": Vector2(-60.6, -24.6),
	"mouth_dir": Vector2(0.70710678, 0.70710678),
	"mouth_width": 5.6,
	"throat_start": Vector2(-83.0, -47.0),
	"throat_end": Vector2(-60.0, -24.0),
}

## Vách đá chữ U 3 mặt bao bọc 4 Secret Zones (h_wall >= h_floor + 4, chỉ 1 cửa hẹp 4.8..5.0m)
const ENCLOSURES := [
	{
		"id": "Secret01_HammerCliffGrotto",
		"floor_center": Vector2(-60.0, 70.0),
		"inner_rx": 7.5,
		"inner_rz": 5.5,
		"wall_thick": 4.0,
		"h_floor": 2,
		"h_wall": 6,
		"mouth_dir": "E",
		"mouth_center": Vector2(-52.5, 70.0),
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
		"inner_rx": 5.5,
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
	Rect2(-101.0, 20.0, 44.0, 30.0),  # Làng và Quảng trường (rộng sạch cho nhà + giếng + cổng)
	Rect2(-100.0, 7.0, 20.0, 18.0),   # Arena 07 Thung Lũng Làng Bắc
	Rect2(-98.0, 45.0, 14.0, 11.0),   # Sân xuất phát (Spawn)
	Rect2(-57.0, 33.0, 18.0, 17.0),   # Arena 01 Bờ Sông Nam Bắc
	Rect2(-38.0, 54.0, 25.0, 22.0),   # Arena 08 Bờ Sông Nam & đường sang chân cầu thang Secret 01
	Rect2(-49.0, 19.5, 16.5, 13.5),   # Cồn Cát Puzzle Terrace (rộng sạch cho Sokoban + Reset + Hint)
	Rect2(-32.5, -5.5, 20.5, 15.0),   # Đỉnh Tháp Canh Cổ (đỡ trọn Mirror + Obelisk + Totem + Watchtower tới z=9.5)
	Rect2(17.0, 13.0, 20.0, 16.0),    # Arena 09 Bờ Đông Bắc Hồ Ốc Đảo
	Rect2(36.0, 15.0, 12.0, 7.0),     # Chiếu nghỉ cầu thang Ốc Đảo -> Tàn Tích
	Rect2(32.0, 44.0, 30.0, 27.0),    # Trại cướp Ốc Đảo (Arena 03 + 3 lều + lửa trại)
	Rect2(-60.0, -26.0, 44.0, 24.0),  # Lòng Hẻm Núi Cát (gồm Arena 02)
	Rect2(-66.0, -25.0, 14.0, 8.0),   # Chiếu nghỉ đỉnh Stair_6 & cửa vào Hẻm Tây Bắc
	Rect2(-102.0, -66.0, 24.0, 20.0), # Khu Vực Khóa
	Rect2(-55.0, -57.0, 31.0, 17.0),  # Sườn Núi Bắc & Đập Núi Bắc (Arena 10 + Dam Puzzle)
	Rect2(-54.0, -78.0, 18.0, 16.0),  # Arena 11 Hồ Thượng Nguồn
	Rect2(-12.0, -59.5, 17.5, 17.5),  # Thác Nước Đền Terrace (Arena 12 + FallsChimeW)
	Rect2(4.0, -57.5, 22.0, 15.0),    # Tiền Sảnh Đền Cổ (Arena 04)
	Rect2(-4.0, -42.5, 23.0, 8.0),    # Chiếu nghỉ h=4 Lối lên Đền & Thác Nước
	Rect2(0.0, -79.0, 30.0, 20.0),    # Đền Cổ Sa Thạch (đủ chỗ Torches + Dial + Mirror + Obelisk + Gate)
	Rect2(4.0, -100.0, 22.0, 18.0),   # Đỉnh Vọng Cảnh (Arena 13)
	Rect2(28.0, -17.0, 29.0, 30.0),   # Cao Nguyên Tàn Tích (Arena 05 + Ruins plaza + Dials + Nhà đổ)
	Rect2(56.0, -46.0, 74.0, 84.0),   # Thềm Kim Tự Tháp (gồm Quiz 1, Quiz 2, Đại lộ, Kim Tự Tháp)
	Rect2(98.0, 35.0, 24.0, 20.0),    # Khu 17 Quảng Trường Cáp Trượt (Arena 14, r~11m)
	Rect2(-67.5, 64.5, 22.5, 11.0),   # Secret 01 Alcove + thềm nhỏ trước cửa
	Rect2(-25.0, 16.5, 10.5, 14.5),  # Thềm Ngã Tư Crossroads & Checkpoint
	Rect2(-16.0, 17.5, 21.5, 22.0),   # Secret 02 Arena mở rộng (Tây+Bắc) + cổng Nam + SE + vành đai phẳng
	Rect2(-29.5, -82.0, 8.0, 9.5),    # Secret 03 Island
	Rect2(34.5, -37.0, 11.0, 13.0),   # Secret 04 Crypt
]

## 14 Đấu trường (Arenas): [id, x, z, radius, h]
const ARENAS := [
	["Arena01_SouthValleyPatrol", -48.0, 43.0, 7.5, 1],
	["Arena02_DunesCanyonAmbush", -24.0, -10.0, 8.5, 2],
	["Arena03_OasisBanditCamp", 44.0, 53.0, 9.0, 1],
	["Arena04_TempleCourtyard", 14.0, -49.5, 7.8, 5],
	["Arena05_RuinsPlateau", 42.0, -4.0, 8.5, 3],
	["Arena06_PyramidSummitBoss", 114.0, -4.0, 8.5, 7],
	["Arena07_ThungLungLang", -90.0, 16.0, 8.0, 1],
	["Arena08_BoSongNam", -24.0, 64.0, 8.5, 1],
	["Arena09_HoOcDaoMeadow", 28.0, 21.0, 7.5, 1],
	["Arena10_DapNuiBac", -46.0, -48.0, 8.0, 3],
	["Arena11_HoThuongNguon", -45.0, -70.0, 7.5, 3],
	["Arena12_ThacNuocDen", -4.0, -50.0, 7.5, 5],
	["Arena13_DinhVongCanh", 14.0, -90.0, 7.5, 7],
	["Arena14_QuangTruongCapTruot", 110.0, 44.0, 9.0, 2],
]

## Đường mòn kết nối các khu vực: [tên, h, bề rộng (m), [tọa độ...], kiểu splat ("dirt"|"paving")]
## Quy tắc: Đường hoang dã / nối khu dùng đất & đường mòn ("dirt"); lối dẫn vào khu công trình/kiến trúc dùng gạch ("paving") + cầu thang.
const PATHS := [
	["P_Spawn", 1, 5.0, [[-92, 48], [-85, 45.5], [-80, 40], [-78, 36]], "paving"],
	["P_VillageArena07", 1, 5.0, [[-78, 36], [-78.5, 25], [-84, 19], [-90, 16]], "dirt"],
	["P_VillageEast_Low", 1, 5.5, [[-78, 36], [-63.5, 36], [-58.5, 36]], "paving"],
	["P_VillageSouthRiver_North", 1, 5.0, [[-58.5, 36.0], [-48.0, 41.0], [-36.0, 41.5], [-24.0, 41.5], [-24.0, 43.8]], "dirt"],
	["P_ConCat_ToCrossroads", 2, 5.5, [[-42, 26], [-30, 24], [-22, 22]], "dirt"],
	["P_SongNam_ToCrossroads_Low", 1, 5.0, [[-24, 43.8], [-24, 37]], "dirt"],
	["P_SongNam_ToCrossroads_High", 2, 5.0, [[-24, 31], [-23, 25], [-22, 22]], "dirt"],
	["P_SouthRiver_South", 1, 5.0, [[-24, 52.8], [-24, 64], [-31, 69.5], [-39, 70]], "dirt"],
	["P_Secret01_Mouth", 2, 5.0, [[-45, 70], [-60, 70]], "dirt"],
	["P_SongNamNorth_Oasis", 1, 5.0, [[-24, 43.8], [-12, 41.5], [-1.5, 38.5], [2.0, 35.0], [8.5, 34.5], [8.5, 28.0], [5.8, 21.6]], "dirt"],
	["P_NorthOasis_Pier", 1, 4.5, [[-1.5, 38.5], [-1.5, 41.5], [2.0, 42.0]], "dirt"],
	["P_NorthOasis_ToArena09", 1, 5.0, [[13.8, 17.6], [22, 19.5], [28, 21]], "dirt"],
	["P_NorthOasis_ToStair3", 1, 5.0, [[13.8, 17.6], [17.5, 17.5], [18, 16]], "dirt"],
	["P_EastBandit", 1, 5.0, [[28, 21], [35, 36], [38, 46], [44, 53]], "dirt"],
	["P_OasisRuins_Low", 1, 5.5, [[28, 21], [42, 29], [42, 27]], "dirt"],
	["P_OasisRuins_Mid", 2, 5.5, [[42, 22], [42, 15]], "dirt"],
	["P_OasisRuins_High", 3, 6.0, [[42, 10], [42, -4]], "paving"],
	["P_Crossroads_BridgeWest", 2, 4.4, [[-22, 22], [-18.5, 20.5], [-16.0, 18.0], [-11.5, 14.0], [-9.2, 8.5], [-8.5, 4], [-5.0, 0]], "dirt"],
	["P_Secret02_SouthApproach", 1, 5.0, [[-1.5, 38.5], [-5.75, 38.0], [-5.75, 34.2]], "dirt"],
	["P_CrossroadsCanyon", 2, 4.4, [[-22, 22], [-18.5, 20.5], [-16.0, 18.0], [-11.5, 14.0], [-10.8, 4.0], [-11.5, -5], [-16, -12], [-24, -14], [-24, -22]], "dirt"],
	["P_Crossroads_SouthExtension", 2, 4.8, [[-22.0, 22.0], [-18.5, 22.5], [-17.0, 25.0], [-17.5, 28.0]], "dirt"],
	["P_Canyon", 2, 5.5, [[-24, -22], [-32, -20], [-40, -16], [-48, -12], [-61, -14]], "dirt"],
	["P_BridgeNorth_West", 2, 5.5, [[-24, -22], [-18, -21], [-13.2, -20.5]], "dirt"],
	["P_BridgeNorth_East", 2, 5.5, [[-4.8, -23.5], [-4.5, -15.5], [-2.5, -13.0], [2, -14]], "dirt"],
	["P_CanyonNW", 3, 5.0, [[-61, -20], [-58.5, -22.5], [-60.6, -24.6], [-81, -45], [-90, -56]], "dirt"],
	["P_CanyonToDam", 3, 5.0, [[-61, -20], [-56, -21.5], [-56, -32], [-46, -48], [-32, -48], [-30.5, -47.8], [-23.1, -46.3]], "dirt"],
	["P_DamToUpperLake_West", 3, 5.0, [[-46, -48], [-46, -60], [-45, -70]], "dirt"],
	["P_UpperRiverEast", 3, 4.5, [[-14.9, -49.7], [-14.2, -57], [-13.5, -65], [-13.5, -72]], "dirt"],
	["P_WatchtowerAscent_Approach", 2, 5.0, [[-22, 22], [-22.5, 21]], "dirt"],
	["P_WatchtowerAscent_High", 4, 5.5, [[-22.5, 9.5], [-22.5, 5.5]], "paving"],
	["P_CrossroadsRuins_Low", 2, 6.0, [[3.0, -4], [18, 4]], "dirt"],
	["P_NorthOasis_ToRuinsStair", 2, 5.0, [[18, 11], [18, 4]], "dirt"],
	["P_CrossroadsRuins_High", 3, 6.0, [[24, 4], [42, -4]], "paving"],
	["P_CrossroadsTemple_Low", 2, 6.0, [[3.0, -4], [2, -14]], "dirt"],
	["P_CrossroadsTemple_Mid", 3, 6.0, [[2, -20], [10, -26], [14, -27.5], [14, -30.5]], "dirt"],
	["P_CrossroadsTemple_Landing", 4, 5.5, [[14, -35], [14, -39.5]], "dirt"],
	["P_TempleLandingToFalls", 4, 5.0, [[14, -37.5], [-5, -37.5]], "dirt"],
	["P_FallsTerrace_Ascent", 5, 5.0, [[-5, -42], [-4, -50]], "dirt"],
	["P_CrossroadsTemple_High", 5, 6.0, [[14, -44], [14, -55.5]], "paving"],
	["P_TempleFallsTerrace", 5, 5.5, [[14, -50], [-4.0, -50]], "dirt"],
	["P_TempleToWatchtower", 6, 5.5, [[14, -58.5], [8.0, -61.5], [6.0, -69], [9.5, -75], [14, -77]], "paving"],
	["P_OverlookAscent", 7, 5.0, [[14, -83], [14, -90]], "dirt"],
	["P_OverlookNorth_L1", 3, 5.5, [[-13.5, -56], [-13.5, -72]], "dirt"],
	["P_OverlookNorth_L2", 4, 5.5, [[-13.5, -77], [-13.5, -81.5]], "dirt"],
	["P_OverlookNorth_L3", 5, 5.5, [[-13.5, -86.5], [-13.5, -90.5], [-8, -90.5]], "dirt"],
	["P_OverlookNorth_L4", 6, 5.5, [[-3, -90.5], [0.5, -90.5]], "dirt"],
	["P_OverlookNorth_Top", 7, 5.5, [[5.5, -90.5], [14, -90]], "dirt"],
	["P_RuinsToSecret04", 3, 5.0, [[42, -4], [40, -14], [40, -24]], "paving"],
	["P_RuinsToTerrace", 3, 7.0, [[42, -4], [56, -4], [74, -4], [92, -4], [98, -4]], "paving"],
	["P_AvenueQuiz1", 3, 6.0, [[74, -4], [74, -11]], "paving"],
	["P_AvenueQuiz2", 3, 6.0, [[74, -4], [74, 3]], "paving"],
	["P_ZiplineReturn_High", 2, 5.5, [[110, 44], [98, 46], [82, 46], [68, 46]], "dirt"],
	["P_ZiplineReturn_Low", 1, 5.5, [[62, 46], [48, 46], [36, 44]], "dirt"],
	["P_ZiplineReturn_Camp", 1, 5.0, [[48, 46], [44, 53]], "dirt"],
]

## Bậc thang sa mạc: [x0, z0, x1, z1, hướng đi lên "N"|"S"|"E"|"W", h_thấp, h_cao]
const STAIRS := [
	[-45, 67, -39, 73, "W", 1, 2],       # Bờ Sông Nam (h=1) -> Thềm nhỏ Secret 01 (h=2)
	[-27, 31, -21, 37, "N", 1, 2],       # Bờ Bắc Sông Nam (h=1) -> Ngã Tư Crossroads (h=2)
	[15, 11, 21, 16, "N", 1, 2],         # Cầu Bắc Ốc Đảo (h=1) -> Ngã tư (h=2)
	[-25.5, 9.5, -19.5, 21.0, "N", 2, 4],# Ngã Tư (h=2) -> Tháp Canh Cổ (h=4) — gộp dài 11.5m
	[-64, -20, -58, -14, "N", 2, 3],     # Hẻm núi (h=2) -> Khu vực khóa / Đập (h=3)
	[18, 1, 24, 7, "E", 2, 3],           # Ngã tư (h=2) -> Cao nguyên tàn tích (h=3)
	[39, 22, 45, 27, "N", 1, 2],         # Ốc đảo (h=1) -> Chiếu nghỉ Tàn Tích (h=2)
	[39, 10, 45, 15, "N", 2, 3],         # Chiếu nghỉ Tàn Tích (h=2) -> Cao nguyên tàn tích (h=3)
	[-1, -20, 5, -14, "N", 2, 3],        # Ngã tư (h=2) -> Lối giữa đền (h=3)
	[11, -35, 17, -30.5, "N", 3, 4],     # Lối giữa đền (h=3) -> Chiếu nghỉ h=4
	[11, -44, 17, -39.5, "N", 4, 5],     # Chiếu nghỉ (h=4) -> Tiền sảnh Núi Đền (h=5)
	[-8, -42, -2, -37.5, "N", 4, 5],     # Chiếu nghỉ (h=4) -> Thác Nước Đền Terrace (h=5)
	[11, -59.5, 17, -55.5, "N", 5, 6],   # Tiền sảnh Núi Đền (h=5) -> Đền Cổ Sa Thạch (h=6)
	[11, -83, 17, -77, "N", 6, 7],       # Đền Cổ Sa Thạch (h=6) -> Đỉnh Vọng Cảnh (h=7)
	[-16, -77, -11, -72, "N", 3, 4],     # Hồ Thượng Nguồn Đông (h=3) -> Thềm Bắc (h=4)
	[-16, -86.5, -11, -81.5, "N", 4, 5], # Thềm Bắc (h=4) -> Thềm Bắc (h=5)
	[-8, -93, -3, -88, "E", 5, 6],       # Thềm Bắc (h=5) -> Sườn Tây Đỉnh (h=6)
	[0.5, -93, 5.5, -88, "E", 6, 7],     # Sườn Tây Đỉnh (h=6) -> Đỉnh Vọng Cảnh (h=7)
	[62, 43, 68, 49, "E", 1, 2],         # Đường về Ốc Đảo (h=1) -> Quảng Trường Cáp Trượt (h=2)
	[70, -15, 78, -11, "S", 5.8, 7.0],   # Lối xuống Hố Quiz 1 (từ y=7.0 xuống y=5.8)
	[70, 3, 78, 7, "N", 5.8, 7.0],       # Lối xuống Hố Quiz 2 (từ y=7.0 xuống y=5.8)
]

## Hệ thống nước (FlowWater suối / sông / thác): [tên, bed, bank, width, pts]
const WATERS := [
	["SongNam", 0, 1, 4.4, [[-101, 41], [-101, 53.5], [-92, 55.5], [-80, 54.5], [-64, 52], [-45, 53], [-24, 48], [-12, 47], [-1, 46.5], [7, 45.5]]],
	["SongBac_T3", 2, 3, 4.4, [[-24, -60], [-19, -48], [-14, -36]]],
	["SongBac_T2", 1, 2, 4.4, [[-14, -36], [-9, -22], [-4, -8], [2, 4], [8, 16]]],
	["SongBac_T1", 0, 1, 4.4, [[8, 16], [12, 24], [15, 32]]],
]

## Hồ nước: [tên, bed, bank, poly_pts]
const LAKES := [
	["AoLang", 0, 1, [[-103, 36], [-94, 31.5], [-87, 35], [-87, 42.5], [-93, 45.0], [-102, 42]]],
	["HoOcDao", 0, 1, [[10.5, 36.5], [18, 30], [32, 34], [34, 44], [28, 52], [14, 52], [4.6, 46], [4.6, 40.5]]],
	["HoNui", 2, 3, [[-36, -64], [-32, -71], [-21, -71], [-17.5, -68], [-17.5, -58], [-28, -56]]],
]

## Thác nước FlowWaterfall: [tên, x, z, width, h_top_bank, h_bot_bank]
const FALLS := [
	["Fall_SongBac_1", -14.0, -36.0, 4.6, 3, 2], # từ bank 3 (y=6.72m) xuống bank 2 (y=4.72m)
	["Fall_SongBac_2", 8.0, 16.0, 4.6, 2, 1],    # từ bank 2 (y=4.72m) xuống bank 1 (y=2.72m)
]

## Cầu gỗ đơn giản (desert_log_bridge): [tên, x0, z0, x1, z1, width, h_bank]
const BRIDGES := [
	["Bridge_SongNam", -24.0, 43.8, -24.0, 52.8, 3.6, 1],
	["Bridge_NorthOasis", 5.8, 21.6, 13.8, 17.6, 3.4, 1],
	["Bridge_SongBac_Crossroads", -5.0, 0.0, 3.0, -4.0, 3.6, 2],
	["Bridge_SongBac_North", -13.2, -20.5, -4.8, -23.5, 3.6, 2],
	["Bridge_SongBac_Upper", -23.1, -46.3, -14.9, -49.7, 3.4, 3],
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
	[-95.0, 27.0, 6.0],   # Village W 2F house
	[-73.0, 45.5, 6.0],   # Village SE 1F house
	[-63.5, 36.0, 5.8],   # Village gate tower portal & approach
	[-70.0, 39.8, 3.5],   # Village gate checkpoint clearing
	[-48.0, 42.0, 8.5],   # Arena 01 South Valley Patrol
	[-42.0, 25.0, 9.0],   # ConCat Puzzle Terrace
	[-30.0, 49.0, 6.0],   # SongNam Water Wheel bank
	[-24.0, 64.0, 9.5],   # Arena 08 Bo Song Nam
	[-24.0, 22.0, 9.0],  # Crossroads
	[-22.5, 2.0, 11.0],   # Watchtower mesa
	[28.0, 21.0, 8.5],    # Arena 09 Ho Oc Dao NE
	[44.0, 53.0, 14.0],   # Bandit camp / Arena 03
	[44.0, 41.5, 5.0],    # BanditVault North rim
	[-40.0, -16.0, 7.0],  # Canyon arch path
	[-24.0, -10.0, 9.5],  # Arena 02 Dunes Canyon
	[-46.0, -48.0, 9.0],  # Arena 10 Dap Nui Bac
	[-32.0, -48.0, 8.5],  # SuonNuiBac_Dam puzzle terrace
	[-45.0, -70.0, 8.5],  # Arena 11 Ho Thuong Nguon
	[-4.0, -50.0, 9.5],   # ThacNuocDen_Terrace / Arena 12
	[14.0, -49.5, 9.0],   # Arena 04 Temple Courtyard
	[14.0, -68.0, 16.0],  # Temple courtyard
	[14.0, -90.0, 10.0],  # Overlook summit / Arena 13
	[42.0, -4.0, 16.0],   # Ruins center / Arena 05
	[74.0, -28.0, 16.0],  # Quiz 1 Pit
	[74.0, 20.0, 16.0],   # Quiz 2 Pit
	[60.0, -4.0, 8.0],    # Pyramid Avenue west
	[76.0, -4.0, 8.0],    # Pyramid Avenue mid
	[92.0, -4.0, 8.0],    # Grand Gate area
	[100.0, -4.0, 10.0],  # Pyramid west ramp
	[114.0, -4.0, 18.0],  # Pyramid summit / Arena 06
	[110.0, 44.0, 12.0],  # Khu 17 QuangTruongCapTruot / Arena 14
	[-90.0, -56.0, 12.0], # NWLockedZone Sanctuary
	[-70.0, -34.0, 10.0], # NWLockedZone Mouth & Gate Throat
	[-60.0, 70.0, 8.0],   # Secret 01 interior
	[-52.5, 70.0, 5.0],   # Secret 01 gate throat (East)
	[-48.0, 70.0, 5.0],   # Secret 01 landing (giữa cầu thang & cửa đá)
	[-5.75, 27.0, 11.8],  # Secret 02 elongated arena interior & outer wall buffer
	[-5.75, 36.5, 5.0],   # Secret 02 South gate approach & Chest_Crossroads
	[-16.0, 18.0, 4.0],   # Crossroads Checkpoint & stair landing
	[-25.5, -77.5, 7.5],  # Secret 03 interior
	[-26.0, -73.0, 4.5],  # Secret 03 mouth
	[40.0, -30.5, 9.0],   # Secret 04 interior
	[40.0, -24.0, 4.5],   # Secret 04 mouth
]

## Kiến trúc chính đặt sẵn trong builder
const BUILDINGS := [
	# Làng Sa Mạc (h = 1, y = 3.0m) - Giãn cách đủ rộng, không chạm giếng / cổng / cầu / thang
	{"scene": "res://entities/objects/desert/desert_house_1f.tscn", "pos": Vector3(-84.5, 3.0, 24.5), "rot_y": deg_to_rad(15.0)},
	{"scene": "res://entities/objects/desert/desert_house_2f.tscn", "pos": Vector3(-95.0, 3.0, 27.0), "rot_y": deg_to_rad(35.0), "scale": 0.95},
	{"scene": "res://entities/objects/desert/desert_bazaar_shop.tscn", "pos": Vector3(-74.0, 3.0, 22.8), "rot_y": 0.0},
	{"scene": "res://entities/objects/desert/desert_house_1f.tscn", "pos": Vector3(-80.5, 3.0, 47.0), "rot_y": deg_to_rad(25.0)},
	{"scene": "res://entities/objects/desert/desert_house_1f.tscn", "pos": Vector3(-73.0, 3.0, 45.5), "rot_y": deg_to_rad(165.0), "scale": 0.85},
	{"scene": "res://entities/objects/desert/desert_dry_well.tscn", "pos": Vector3(-75.5, 3.0, 39.2), "rot_y": 0.0},
	{"scene": "res://entities/objects/desert/desert_gate_tower.tscn", "pos": Vector3(-63.5, 3.0, 36.0), "rot_y": deg_to_rad(90.0), "scale": 1.5},

	# Trại cướp Ốc Đảo (h = 1, y = 3.0m) - 3 lều & đống lửa tách khỏi Arena03 & không đè nhau
	{"scene": "res://entities/objects/desert/torn_tent_large.tscn", "pos": Vector3(53.5, 3.0, 62.5), "rot_y": deg_to_rad(-135.0)},
	{"scene": "res://entities/objects/desert/torn_tent_small.tscn", "pos": Vector3(35.5, 3.0, 61.5), "rot_y": deg_to_rad(50.0)},
	{"scene": "res://entities/objects/desert/torn_tent_small.tscn", "pos": Vector3(54.5, 3.0, 51.0), "rot_y": deg_to_rad(-75.0)},
	{"scene": "res://entities/objects/desert/desert_extinguished_campfire.tscn", "pos": Vector3(44.5, 3.0, 59.0), "rot_y": 0.0},

	# Tháp Canh Cổ (y = 9.0m, tránh tia Mirror->Obelisk tại z = -2.5 và đầu Stair_5 tại z = 9.5)
	{"scene": "res://entities/objects/desert/ancient_watchtower.tscn", "pos": Vector3(-22.5, 9.0, 2.5), "rot_y": 0.0},

	# Cổng vòm Hẻm Núi Cát
	{"scene": "res://entities/objects/desert/sandstone_arch.tscn", "pos": Vector3(-40, 5.0, -16), "rot_y": 0.4},

	# Đền Cổ Sa Thạch (y = 13.0m, thoáng cách Stair_14 & các cơ quan xung quanh)
	{"scene": "res://entities/objects/desert/sandstone_temple.tscn", "pos": Vector3(14.0, 13.0, -68.0), "rot_y": 0.0},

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
