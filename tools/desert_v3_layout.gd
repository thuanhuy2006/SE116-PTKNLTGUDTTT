class_name DesertV3Layout
extends RefCounted

## Bố cục map Sa Mạc V3 (368m × 224m) dạng DỮ LIỆU thuần túy.
## Dùng cho DesertV3Builder và DesertV3Decor để tạo ForestTerrain, nước, bậc thang, kiến trúc và rải đồ.
## TỌA ĐỘ: mét thế giới (x: Tây → Đông, z: Bắc → Nam), tâm X mở rộng về Đông để đặt Đại Kim Tự Tháp 3x.
## Độ cao h theo ô (2m): mặt đất y = 2h + 1.0.

const OX := -144.0
const OZ := -112.0
const VW := 184
const VD := 112
const CELL := 2.0
const FS := 0.5
const FINE := 4
const FW := 737 # VW * FINE + 1 = 184 * 4 + 1
const FD := 449 # VD * FINE + 1 = 112 * 4 + 1
const BASE_LEVEL := -2
const VOID_Y := -4.0

const SPAWN := Vector3(-107.5, 3.0, 33.0)  # 12/2026: cuối lối đất bờ Tây Bắc Ao Làng (chỗ cũ (-92; 48) nay sát hồ + nhà)
const GRAND_GATE_POS := Vector3(92.0, 7.0, -4.0)
const PYRAMID_POS := Vector3(156.0, 7.0, -4.0)

## Hố câu đố Quiz 1 và Quiz 2
const QUIZ1_PIT := Rect2(61.0, -41.0, 26.0, 26.0) # tâm (74, -28), x in [61, 87], z in [-41, -15]
const QUIZ1_PIT_Y := 5.8
const QUIZ1_STAIR := [70.0, -15.0, 78.0, -11.0, "S", 5.8, 7.0]

const QUIZ2_PIT := Rect2(61.0, 7.0, 26.0, 26.0) # tâm (74, 20), x in [61, 87], z in [7, 33]
const QUIZ2_PIT_Y := 5.8
const QUIZ2_STAIR := [70.0, 3.0, 78.0, 7.0, "N", 5.8, 7.0]

const THEM_KIM_TU_THAP := Rect2(56.0, -46.0, 148.0, 81.0)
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
	[-136, 104], [-120, 108], [-70, 106], [-20, 108], [30, 106], [80, 108], [130, 106], [175, 108], [212, 104],
	[218, 80], [220, 40], [218, 0], [220, -40], [218, -80], [214, -104],
	[175, -108], [110, -106], [60, -108], [10, -108], [-40, -106], [-90, -108], [-134, -104],
	[-142, -80], [-140, -40], [-142, 0], [-140, 40], [-142, 80]
]

## Khu vực chính: [tên, h, tâm x, tâm z, bán kính x, bán kính z, seed gồ ghề]
const ZONES := [
	# 1. Southwest Village & South Bluff (h = 0..2)
	["ThungLungLang", 1, -80, 36, 21, 20, 101],
	["ThungLungLang_Arena07", 1, -90, 16, 12, 10, 108],
	["ThungLungLang_West", 1, -110, 30, 12, 16, 113],
	["ThungLungLang_North", 1, -86, 17, 22, 9, 114],
	["ThungLungLang_SouthBank", 1, -84, 51, 17, 7, 115],
	["LangPlaza", 1, -78, 36, 12, 10, 102],
	["AoLang", 0, -94, 38.5, 10, 8, 103],
	["SpawnCourtyard", 1, -92, 50, 9, 6, 104],
	["BoSongNam_North", 1, -40, 41, 22, 9, 109],
	["BoSongNam_StairApproach", 1, -24, 41, 8, 5, 111],
	["BoSongNam_Arena", 1, -24, 67, 13, 11, 110],
	["BoSongNam_WestMeadow", 1, -37, 67, 11, 10, 105],
	["Secret01_Landing", 2, -48.5, 70.0, 5.5, 7.5, 112],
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
	["OcDaoTrungTam", 1, 26, 47, 36, 28, 301],
	["Secret02_Meadow", 1, 1.0, 26.0, 13.0, 12.0, 307],
	["HoOcDao_NE_Meadow", 1, 26, 20, 12, 10, 305],
	["RuinsApproach_Shelf", 2, 16, 5, 7, 7, 308],
	["HoOcDao", 0, 26, 47, 23, 18, 302],
	["TraiCuopOcDao", 1, 64, 56, 20, 16, 303],
	["Secret02_Alcove", 1, -5.5, 27.2, 9.8, 9.0, 304],

	# 4. Vùng Trũng Tây Bắc (h = 0) & Cao nguyên phía Bắc (h = 2..7)
	["VungTrungTayBac_SE", 0, -36, -16, 18, 12, 401],
	["VungTrungTayBac_SW_FanZone", 0, -68, -22, 22, 16, 402],
	["VungTrungTayBac_Center", 0, -64, -42, 26, 18, 403],
	["VungTrungTayBac_NW_GunAqueduct", 0, -84, -56, 22, 18, 406],
	["VungTrungTayBac_EastGateShelf", 2, -18, -16, 8, 8, 415],
	["CanyonWalls_S", 4, -50, 2, 16, 6, 404],
	["CanyonWalls_SW", 4, -82, 2, 20, 8, 405],
	["CanyonWalls_NW_Village", 4, -108, 2, 14, 7, 416],
	["HoThuongNguon", 3, -26, -64, 24, 20, 408],
	["VungTrungTayBac_NE_Exit", 0, -46, -54, 18, 14, 407],
	["HoNui_Bed", 2, -26, -64, 10, 8, 409],
	["Secret03_Island", 3, -25.5, -77.5, 7, 7, 410],
	["Secret03_Landing", 3, -25.0, -70.8, 5.5, 2.5, 410],
	["SongBacUpperBank", 3, -18, -46, 16, 16, 414],
	["TempleApproach_MidShelf", 2, 10, -15, 13, 12, 421],
	["TempleApproach_Landing", 4, 3.5, -38.5, 17, 6.0, 418],
	["ThacNuocDen_Terrace", 5, 7.0, -51.5, 6.0, 7.5, 419],
	["NuiDen", 5, 14, -50, 16, 8, 411],
	["DenCoSaThach", 6, 14, -68.5, 19, 12, 412],

	# 5. East Ruins Plateau, Pyramid Terrace & Khu 17 Quang Truong Cap Truot (h = 2..3)
	["CaoNguyenTanTich", 3, 42, -4, 18, 18, 501],
	["Secret04_Crypt", 3, 40, -30.5, 8, 9, 502],
	["ThemKimTuThap_Center", 3, 92, -4, 44, 34, 503],
	["ThemKimTuThap_East", 3, 156, -4, 52, 42, 507],
	["ThemKimTuThap_Quiz1Wing", 3, 74, -26, 21, 20, 505],
	["ThemKimTuThap_Quiz2Wing", 3, 74, 18, 21, 20, 506],
	["PyramidAvenue", 3, 84, -4, 32, 10, 504],
	["ZiplineReturnRidge", 2, 90, 46, 12, 7, 509],
	["QuangTruongCapTruot", 2, 110, 45, 14, 12, 508],
]

## Đảo giữa hồ (rasterize SAU LAKES để không bị K_WATER đè mất):
## [tên, h, tâm x, tâm z, bán kính x, bán kính z, seed]
const ISLANDS := [
	["OasisCenterIsland", 1, 25.5, 48.0, 6.5, 6.4, 702],
]

## Gờ núi cát viền ngoài (K_TREE height seeds) bao bọc Vùng Trũng Tây Bắc (h=5 ~ 11m)
const RIDGE_BLOBS := [
	[-118, -56, 16, 30, 5, 601],
	[-88, -84, 28, 14, 5, 602],
	[-112, -22, 16, 18, 5, 603],
	[-58, -82, 18, 12, 5, 604],
]

## Hằng số cũ của NWLockedZone (không còn dùng trong is_in_enclosure_interior / builder; giữ lại để tương thích ngược)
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
		"wall_thick": 3.5,
		"h_floor": 2,
		"h_wall": 4,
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
	{
		"id": "AqueductNorthCave",
		"floor_center": Vector2(-86.0, -76.5),
		"inner_rx": 4.8,
		"inner_rz": 4.5,
		"wall_thick": 3.4,
		"h_floor": 0,
		"h_wall": 5,
		"mouth_dir": "S",
		"mouth_center": Vector2(-86.0, -70.5),
		"mouth_width": 4.6,
	},
]

## Vùng làm phẳng tuyệt đối (không có gợn sóng cồn cát dune wave)
const FLAT_PADS := [
	Rect2(-101.0, 20.0, 44.0, 30.0),  # Làng và Quảng trường (rộng sạch cho nhà + giếng + cổng)
	Rect2(-100.0, 7.0, 20.0, 18.0),   # Arena 07 Thung Lũng Làng Bắc
	Rect2(-98.0, 45.0, 14.0, 11.0),   # Sân xuất phát (Spawn)
	Rect2(-57.0, 33.0, 18.0, 17.0),   # Arena 01 Bờ Sông Nam Bắc
	Rect2(-38.0, 56.0, 25.0, 22.0),   # Arena 08 Bờ Sông Nam & đường sang chân cầu thang Secret 01
	Rect2(-63.5, 16.0, 52.5, 25.0),   # Cồn Cát Puzzle Terrace (rộng sạch cho Sokoban + Reset + Hint)
	Rect2(-32.5, -5.5, 20.5, 15.0),   # Đỉnh Tháp Canh Cổ (đỡ trọn Mirror + Obelisk + Totem + Watchtower tới z=9.5)
	Rect2(6.0, 0.0, 55.0, 38.0),      # Làm phẳng toàn bộ vùng thác Sông Bắc -> Ốc Đảo Bắc & chân cầu thang Tàn Tích
	Rect2(-5.0, -26.5, 29.0, 32.5), # Khu tram dung chan Bo Dong Song Bac (h=2)
	Rect2(50.0, 42.0, 28.0, 28.0),    # Trại cướp Ốc Đảo mới ở phía Đông hồ (Arena 03 + 3 lều + lửa trại)
	Rect2(-104.0, -70.0, 78.0, 62.0), # Vung Trung Tay Bac
	Rect2(-99.0, -84.0, 29.0, 18.0),  # Hang Phia Bac mang nuoc & san tiep can cua hang
	Rect2(-13.5, -56.5, 6.5, 9.5),   # Đường phẳng h=3 (7.0m) nối đầu cầu Sông Bắc Trên vào chân cầu thang Đông
	Rect2(2.0, -58.5, 24.0, 15.5),    # Đỉnh cầu thang Đông & Tiền Sảnh Đền Cổ (Arena 04 + Chest_TempleApproach h=5)
	Rect2(-12.0, -43.5, 31.0, 9.0),   # Chiếu nghỉ h=4 mở rộng sang trái (Arena 12 + Lối lên Đền)
	Rect2(-2.5, -80.5, 33.0, 21.5),   # Đền Cổ Sa Thạch mở rộng cho Đền Pylon lớn & hành lang 2 cánh (h=6)
	Rect2(28.0, -17.0, 29.0, 30.0),   # Cao Nguyên Tàn Tích (Arena 05 + Ruins plaza + Dials + Nhà đổ)
	Rect2(56.0, -46.0, 148.0, 80.5),  # Thềm Kim Tự Tháp 3x (gồm Quiz 1, Quiz 2, Đại lộ, Kim Tự Tháp; tách khỏi Quảng trường z>=36.5)
	Rect2(98.0, 35.5, 24.0, 19.5),    # Khu 17 Quảng Trường Cáp Trượt (Arena 14, r~11m)
	Rect2(-72.0, 60.0, 28.0, 20.0),   # Secret 01 Alcove + thềm trước cửa mở rộng
	Rect2(-30.5, 16.5, 16.0, 14.5),  # Thềm Ngã Tư Crossroads & 2 trụ bên trái cầu thang
	Rect2(-16.0, 17.5, 21.5, 22.0),   # Secret 02 Arena mở rộng (Tây+Bắc) + cổng Nam + SE + vành đai phẳng
	Rect2(-29.5, -82.0, 10.0, 12.5),  # Secret 03 Island + khô hóa bến trước Gate_S03 & GunTarget_S03
	Rect2(34.5, -37.0, 11.0, 13.0),   # Secret 04 Crypt
]

## 10 Đấu trường (Arenas): [id, x, z, radius, h]
const ARENAS := [
	["Arena01_SouthValleyPatrol", -48.0, 43.0, 7.5, 1],
	["Arena02_VungTrungTayBac", -52.0, -34.0, 9.5, 0],
	["Arena03_OasisBanditCamp", 64.0, 55.0, 9.0, 1],
	["Arena04_TempleCourtyard", 14.0, -49.5, 7.8, 5],
	["Arena05_RuinsPlateau", 42.0, -4.0, 8.5, 3],
	["Arena07_AoLangNorth", -97.5, 27.2, 6.8, 1],
	["Arena08_BoSongNam", -24.0, 66.0, 8.0, 1],
	["Arena09_HoOcDaoMeadow", 28.0, 21.0, 7.5, 1],
	["Arena12_ThacNuocDen", -1.0, -38.5, 6.5, 4],
	["Arena14_QuangTruongCapTruot", 110.0, 44.0, 9.0, 2],
]

## Đường mòn kết nối các khu vực: [tên, h, bề rộng (m), [tọa độ...], kiểu splat ("dirt"|"paving")]
## Quy tắc: Đường hoang dã / nối khu dùng đất & đường mòn ("dirt"); lối dẫn vào khu công trình/kiến trúc dùng gạch ("paving") + cầu thang.
const PATHS := [
	# P_Spawn (lát đá từ điểm xuất phát cũ (-92; 48) tới quảng trường) đã bỏ 12/2026 – điểm xuất phát nay ở cuối P_VillageWestLoop
	["P_VillageNorthStreet", 1, 4.6, [[-78, 36], [-78.5, 26], [-85, 21.5], [-96, 21.5], [-105, 22]], "dirt"],
	["P_VillageWestLoop", 1, 4.4, [[-105, 22], [-107.5, 29], [-108.5, 34.5]], "dirt"],
	["P_VillageSouthLane", 1, 4.4, [[-89, 47.5], [-85, 48.5], [-78, 46.5], [-78, 39]], "dirt"],
	["P_VillageEast_Low", 1, 5.5, [[-78, 36], [-63.5, 36], [-58.5, 36]], "paving"],
	["P_VillageSouthRiver_North", 1, 5.0, [[-58.5, 36.0], [-48.0, 41.0], [-36.0, 41.5], [-24.0, 41.5], [-24.0, 42.4]], "dirt"],
	["P_ConCat_ToCrossroads", 2, 5.2, [[-42, 26], [-30, 24], [-22.5, 22.8]], "dirt"],
	["P_SongNam_ToCrossroads_Low", 1, 5.0, [[-24, 42.4], [-24, 37]], "dirt"],
	["P_SongNam_ToCrossroads_High", 2, 5.0, [[-24, 31], [-23.2, 26.5], [-22.5, 22.8]], "dirt"],
	["P_SouthRiver_South", 1, 5.0, [[-24, 61.6], [-24, 66], [-31, 69.5], [-39, 70]], "dirt"],
	["P_Secret01_Mouth", 2, 5.0, [[-45, 70], [-60, 70]], "dirt"],
	["P_SongNamNorth_Oasis", 1, 5.0, [[-24, 44.2], [-12, 41.5], [-1.5, 38.5], [2.0, 35.0]], "dirt"],
	["P_NorthOasis_Pier", 1, 4.5, [[2.0, 35.0], [6.5, 34.5], [8.5, 35.5]], "dirt"],
	["P_EastBandit", 1, 5.0, [[28, 21], [42, 26], [52, 36], [55, 46], [64, 55]], "dirt"],
	["P_OasisRuins_StairApproach", 1, 6.5, [[28, 21], [36.0, 23.0], [42.5, 23.0], [42.5, 20.5]], "dirt"],
	# P_Crossroads_BridgeWest (Ngã Tư → cầu đá lối tắt Sông Bắc) đã bỏ 12/2026 – cầu lối tắt không còn
	["P_Secret02_SouthApproach", 1, 5.0, [[-1.5, 38.5], [-5.75, 38.0], [-5.75, 34.2]], "dirt"],
	# 12/2026: tuyến chính đi qua đền Tháp Canh (cổng phong ấn ở mép Bắc z -4.8) rồi xuống bậc phía Bắc
	["P_TempleSunGate", 4, 4.6, [[-22.5, 5.5], [-22.0, 0.0], [-22.0, -4.6]], "paving"],
	["P_CrossroadsCanyon", 2, 5.2, [[-22.0, -13.2], [-21.5, -17.5], [-24.2, -17.5]], "dirt"],
	["P_Basin_UpperExit", 3, 5.0, [[-30.5, -45.0], [-28.0, -44.3]], "dirt"],
	["P_UpperRiverEast", 3, 4.8, [[-10.0, -51.7], [-8.6, -51.7], [-7.0, -51.5]], "dirt"],
	["P_HoNui_EastShore", 3, 4.2, [[-11.0, -51.5], [-13.5, -56.5], [-15.8, -60.5]], "dirt"],
	["P_WatchtowerAscent_Approach", 2, 5.0, [[-22.5, 22.8], [-22.5, 21]], "dirt"],
	["P_WatchtowerAscent_High", 4, 5.5, [[-22.5, 9.5], [-22.5, 5.5]], "paving"],
	["P_CrossroadsRuins_Low", 2, 5.5, [[5.2, -5.4], [10.0, -4.2], [18.0, -3.5]], "dirt"],
	["P_CrossroadsRuins_High", 3, 6.0, [[24.0, -3.5], [33.0, -4.0], [42.0, -4.0]], "paving"],
	["P_OasisRuins_High", 3, 5.5, [[42.5, 10.0], [42.5, 4.0], [42.0, -4.0]], "paving"],
	["P_CrossroadsTemple_Low", 2, 5.2, [[8.0, -4.2], [6.5, -12.5], [9.5, -19.5], [14.0, -25.5]], "dirt"],
	["P_CrossroadsTemple_Landing", 4, 5.5, [[14.0, -35.5], [14.0, -39.5]], "dirt"],
	["P_TempleLandingToFalls", 4, 5.0, [[14, -38.5], [-5, -38.5]], "dirt"],
	["P_CrossroadsTemple_High", 5, 6.0, [[14, -44], [14, -55.5]], "paving"],
	["P_TempleFallsTerrace", 5, 5.5, [[14, -50], [2.5, -51.5]], "dirt"],
	["P_TempleToWatchtower", 6, 5.0, [[14, -58.5], [2.5, -60.5], [2.5, -66.0]], "paving"],
	["P_RuinsToSecret04", 3, 5.0, [[42, -4], [40, -14], [40, -24]], "paving"],
	["P_RuinsToTerrace", 3, 7.5, [[42, -4], [56, -4], [74, -4], [92, -4], [118, -4]], "paving"],
	["P_AvenueQuiz1", 3, 6.0, [[74, -4], [74, -11]], "paving"],
	["P_AvenueQuiz2", 3, 6.0, [[74, -4], [74, 3]], "paving"],
	["P_ZiplineReturn_High", 2, 5.5, [[110, 44], [98, 46], [84, 46]], "dirt"],
	["P_ZiplineReturn_Low", 1, 5.5, [[78, 46], [64, 46], [55, 46]], "dirt"],
	["P_ZiplineReturn_Camp", 1, 5.0, [[64, 46], [64, 55]], "dirt"],
]

## Bậc thang sa mạc: [x0, z0, x1, z1, hướng đi lên "N"|"S"|"E"|"W", h_thấp, h_cao]
const STAIRS := [
	[-45, 67, -39, 73, "W", 1, 2],       # Bờ Sông Nam (h=1) -> Thềm nhỏ Secret 01 (h=2)
	[-27, 32, -21, 38, "N", 1, 2],       # Bờ Bắc Sông Nam (h=1) -> Ngã Tư Crossroads (h=2)
	[-25.5, 9.5, -19.5, 21.0, "N", 2, 4],# Ngã Tư (h=2) -> Tháp Canh Cổ (h=4) — gộp dài 11.5m
	[-24.3, -13.2, -19.7, -5.4, "S", 2, 4],  # Sau cổng phong ấn mặt trời: đền Tháp Canh (h=4) -> xuống thềm Bắc (h=2)
	[-32.5, -20.5, -24.2, -14.5, "E", 0, 2],    # Loi vao Vung Trung Tay Bac (h=0 <- h=2, dịch Tây Bắc tránh đè thang dọc)
	[-43.0, -48.0, -30.5, -42.0, "E", 0, 3],    # Loi ra Vung Trung Tay Bac (h=0) -> Ho Nui (h=3, dịch Tây tạo chiếu nghỉ trước cầu)
	[18.0, -6.5, 24.0, -0.5, "E", 2, 3], # Ngã tư (h=2) -> Cao nguyên tàn tích (h=3)
	[39.5, 10.0, 45.5, 21.0, "N", 1, 3], # Ốc Đảo Bắc (h=1) -> Cao nguyên tàn tích (h=3)
	[11.0, -35.5, 17.0, -25.5, "N", 2, 4], # Lối giữa đền (h=2) -> Chiếu nghỉ h=4
	[11, -44, 17, -39.5, "N", 4, 5],     # Chiếu nghỉ (h=4) -> Tiền sảnh Núi Đền (h=5)
	[-7.0, -54.0, 2.5, -49.0, "E", 3, 5],  # Cầu Sông Bắc Trên -> Đường phẳng -> Thềm Đền (h=5, lùi vào trong)
	[11, -59.5, 17, -55.5, "N", 5, 6],   # Tiền sảnh Núi Đền (h=5) -> Đền Cổ Sa Thạch (h=6)
	[78, 43, 84, 49, "E", 1, 2],         # Đường về Ốc Đảo (h=1) -> Quảng Trường Cáp Trượt (h=2)
	[70, -15, 78, -11, "S", 5.8, 7.0],   # Lối xuống Hố Quiz 1 (từ y=7.0 xuống y=5.8)
	[70, 3, 78, 7, "N", 5.8, 7.0],       # Lối xuống Hố Quiz 2 (từ y=7.0 xuống y=5.8)
]

## Hệ thống nước (FlowWater suối / sông / thác): [tên, bed, bank, width, pts]
## Sông Nam rộng 16 m, Sông Bắc 15,5 m (12/2026): cầm Quạt (chạy ×1,3, chạy nhanh sau lướt ×1,1) lướt đất → nhảy →
## lướt trên không bay tới ~13,7 m – sông là ranh giới tiến trình, không được nhảy qua (trước đây 10,5–10,8 m)
const WATERS := [
	["SongNam", 0, 1, 16.0, [[-103, 42], [-104, 58.5], [-92, 63.0], [-77, 62.0], [-64, 54.5], [-45, 55.0], [-24, 52.0], [-12, 50.0], [-1, 49.5], [7, 48.5]]],
	["SongBac_T3", 2, 3, 15.5, [[-24, -60], [-19, -48], [-14, -36]]],
	["SongBac_AqueductFeed", 2, 3, 3.0, [[-32.0, -61.0], [-37.5, -60.0], [-42.2, -60.0]]],
	["SongBac_T2", 1, 2, 15.5, [[-14, -36], [-9, -22], [-4, -8], [2, 3], [6.0, 11.5]]],
	["SongBac_T1", 0, 1, 15.5, [[6.0, 11.5], [8.2, 16.2], [10.0, 22.0], [12.2, 28.0], [14.5, 33.5]]],
]

## Hồ nước: [tên, bed, bank, poly_pts]
const LAKES := [
	# 12/2026: mở rộng về phía Tây tới mép Sông Nam (đầu sông rộng 16 m ở (-103, 42) → x -111..-95) – hồ liền với sông
	["AoLang", 0, 1, [[-103, 35], [-94, 31.5], [-87, 35], [-87, 42.5], [-93, 45.5], [-101, 46.5], [-111, 45.5], [-111.5, 41.5], [-108, 38.5]]],
	["HoOcDao", 0, 1, [
		[10.5, 36.5], [13.5, 32.2], [20.0, 30.0], [34.0, 31.0],
		[45.5, 36.5], [48.0, 47.5], [44.0, 60.0], [31.0, 64.0],
		[16.0, 62.5], [6.5, 54.0], [4.6, 46.0], [4.6, 40.5]
	]],
	["HoNui", 2, 3, [[-36, -64], [-32, -69.0], [-21, -69.0], [-17.5, -68], [-17.5, -58], [-28, -56]]],
]

## Thác nước FlowWaterfall: [tên, x, z, width, h_top_bank, h_bot_bank]
const FALLS := [
	["Fall_SongBac_1", -14.0, -36.0, 15.5, 3, 2], # từ bank 3 (y=6.72m) xuống bank 2 (y=4.72m)
	["Fall_SongBac_2", 6.0, 11.5, 15.5, 2, 1],    # từ bank 2 (y=4.72m) xuống bank 1 (y=2.72m)
]

## Cầu gỗ đơn giản (desert_log_bridge): [tên, x0, z0, x1, z1, width, h_bank]
const BRIDGES := [
	["Bridge_SongNam", -24.0, 42.4, -24.0, 61.6, 3.6, 1],
	["Bridge_SongBac_Upper", -28.0, -44.3, -10.0, -51.7, 3.4, 3],
]

## Vách cồn cát chặn lối tắt (12/2026) – ô đất trong hình chữ nhật [x0, z0, x1, z1] (trừ nước) thành cồn cát rìa K_TREE cao
## h=5, nối liền rìa ngoài → tường vô hình tự bao quanh:
##  - đầu Tây Sông Nam: hành lang bờ sông (r + 3,5 m) nối Làng ↔ Bờ Nam vòng qua đầu sông (đi bộ bỏ qua mọi cầu)
##  - phía Nam Hồ Ốc Đảo: Bờ Nam ↔ Trại cướp (Bờ Nam / Ốc Đảo là 2 ngách cụt, không thành tuyến song song sang phía Đông);
##    kiêm bờ nam hồ – đảo giữa hồ (tới từ bến phía Tây) cách bờ Đông ≥ 14 m
##  - bờ Bắc Hồ Ốc Đảo (trước Đồng cỏ Arena09) + mỏm đất cạnh bến phía Tây: đảo giữa hồ / bến phía Tây cách bờ Đông ≥ 13 m
const BARRIERS := [
	[-144.0, 44.0, -108.0, 56.0],
	[9.5, 56.0, 43.5, 112.0],
	[14.0, 27.0, 41.0, 34.0],
	[41.0, 33.0, 45.5, 36.5],
	[11.0, 28.0, 15.0, 35.5],
	[16.0, 23.5, 20.5, 28.0],
]

## Hành lang đại lộ tiền sảnh dẫn vào cửa hầm Kim Tự Tháp Phía Tây: [ptA, ptB, half_width]
const ZIPLINE_CORRIDOR := [Vector2(92.0, -4.0), Vector2(120.0, -4.0), 8.5]

## Vùng cấm rải chướng ngại vật cứng (Decor không được cắm đá/cây chắn đường)
const WALK_CLEAR_CIRCLES := [
	[-92.0, 48.0, 8.0],   # Spawn courtyard
	[27.0, 48.0, 4.0],    # OasisCenterIsland
	[-78.0, 36.0, 14.0],  # Village plaza
	[-97.5, 27.2, 6.8],   # Arena 07 Ao Lang North
	[-97.0, 14.0, 5.5],   # Village N-NW 1F house
	[-85.0, 14.2, 5.5],   # Village N-Center 2F house
	[-71.0, 23.2, 5.5],   # Village East cliff bazaar shop
	[-88.0, 24.0, 6.0],   # Village North-Center courtyard
	[-114.5, 23.5, 5.5],  # Village W-NW 1F house
	[-115.0, 33.5, 5.5],  # Village W bazaar shop
	[-113.5, 42.5, 5.5],  # Village W-SW 2F house
	[-107.0, 14.5, 5.5],  # Village NW 2F house
	[-72.0, 14.0, 5.5],   # Village NE 1F house
	[-95.0, 54.0, 5.5],   # Village SW north bank 1F house
	[-84.5, 54.5, 5.5],   # Village South north bank 2F house
	[-73.0, 45.5, 6.0],   # Village SE 1F house
	[-63.5, 36.0, 5.8],   # Village gate tower portal & approach
	[-70.0, 39.8, 3.5],   # Village gate checkpoint clearing
	[-48.0, 42.0, 8.5],   # Arena 01 South Valley Patrol
	[-48.5, 25.0, 8.5],   # ConCat Puzzle Terrace West (Rương + Nửa Tây khung Sokoban)
	[-38.0, 25.0, 8.5],   # ConCat Puzzle Terrace East (Nửa Đông khung Sokoban + Reset + Hint)
	[-30.0, 50.8, 6.0],   # SongNam Water Wheel bank
	[-24.0, 66.0, 9.5],   # Arena 08 Bo Song Nam
	[-24.0, 22.0, 9.0],  # Crossroads
	[-22.5, 2.0, 11.0],   # Watchtower mesa
	[-7.0, 1.4, 4.5],    # DrawBridge West landing
	[5.2, -5.4, 4.5],    # DrawBridge East hinge
	[6.8, -7.2, 3.0],    # NorthRiverShortcutSwitch clearing
	[8.5, -12.5, 11.5], # North river stop courtyard (houses + campfire + trees)
	[18.0, -3.5, 5.5], # New East stair foot
	[28.0, 21.0, 8.5],    # Arena 09 Ho Oc Dao NE
	[42.5, 22.0, 6.5],    # North Oasis stair foot landing
	[51.0, 24.0, 6.5],    # North Oasis cliff rim clearing
	[64.0, 55.0, 14.0],   # Bandit camp / Arena 03
	[64.0, 42.5, 5.0],    # BanditVault North rim
	[-36.5, -17.5, 6.5],  # Vung Trung Tay Bac SE stair foot & checkpoint
	[-52.0, -34.0, 11.0], # Arena 02 Vung Trung Tay Bac
	[-73.0, -22.0, 12.0], # Vung Trung Tay Bac SW Fan brazier zone
	[-64.0, -54.0, 18.5], # Aqueduct 2-tier wide network & dead-end spurs
	[-79.0, -58.0, 11.0], # Aqueduct Low West + Corner_CaveTurn + CaveN1..Spout2 + Wheel
	[-86.0, -66.5, 7.5],  # South-facing North Cave approach courtyard & gate
	[-86.0, -76.5, 6.5],  # North Cave interior (Gold Chest)
	[-64.8, -62.5, 8.5],  # Aqueduct northern side branch + SideWheel + Silver Chest
	[-45.0, -45.0, 5.5],  # Vung Trung Tay Bac NE exit stair foot
	[-9.5, -51.2, 5.0],   # Đường phẳng h=3 nối Cầu Sông Bắc Trên -> Chân cầu thang Đông
	[-15.8, -60.5, 3.8],  # Bờ Đông Hồ Núi (điểm nhảy Parkour sang Secret03)
	[-5.5, -38.5, 8.5],   # Chiếu nghỉ h=4 Trái / Arena 12 mới & rương
	[2.5, -51.5, 5.5],    # Đỉnh cầu thang Đông (h=5) trước Tiền Sảnh Đền Cổ
	[15.0, -49.0, 11.5],  # Arena 04 Temple Courtyard & Chest_TempleApproach (h=5 Giữa)
	[14.0, -68.5, 19.0],  # Đền Cổ Sa Thạch lớn & 2 cánh giải đố Kiếm + Búa (h=6)
	[42.0, -4.0, 16.0],   # Ruins center / Arena 05
	[74.0, -28.0, 16.0],  # Quiz 1 Pit
	[74.0, 20.0, 16.0],   # Quiz 2 Pit
	[60.0, -4.0, 8.0],    # Pyramid Avenue west
	[76.0, -4.0, 8.0],    # Pyramid Avenue mid
	[92.0, -4.0, 8.0],    # Grand Gate area
	[105.0, -4.0, 12.5],  # Tiền sảnh Kim Tự Tháp 3x & 2 đài Obelisk
	[104.0, -22.0, 14.5], # Tượng Nhân Sư Bắc (1.5x)
	[104.0, 14.0, 14.5],  # Tượng Nhân Sư Nam (1.5x)
	[156.0, -4.0, 46.5],  # Đế Đại Kim Tự Tháp 3x (76m x 76m + Pylon)
	[110.0, 44.0, 12.0],  # Khu 17 QuangTruongCapTruot / Arena 14
	[-60.0, 70.0, 8.0],   # Secret 01 interior
	[-52.5, 70.0, 5.0],   # Secret 01 gate throat (East)
	[-48.0, 70.0, 5.0],   # Secret 01 landing (giữa cầu thang & cửa đá)
	[-5.75, 27.0, 11.8],  # Secret 02 elongated arena interior & outer wall buffer
	[-5.75, 36.5, 5.0],   # Secret 02 South gate approach & Chest_Crossroads
	[-27.5, 20.5, 3.8],   # Crossroads Checkpoint & HintStone (trái cầu thang)
	[-25.5, -77.5, 7.5],  # Secret 03 interior
	[-26.0, -73.0, 4.5],  # Secret 03 mouth
	[40.0, -30.5, 9.0],   # Secret 04 interior
	[40.0, -24.0, 4.5],   # Secret 04 mouth
]

## Kiến trúc chính đặt sẵn trong builder
const BUILDINGS := [
	# Làng Sa Mạc (h = 1, y = 3.0m) - 11 căn nhà/chợ bao quanh quảng trường trung tâm, bờ Tây Ao Làng & bờ Bắc sông Nam
	{"scene": "res://entities/objects/desert/desert_house_1f.tscn", "pos": Vector3(-72.0, 3.0, 14.0), "rot_y": deg_to_rad(-25.0), "scale": 0.92},
	{"scene": "res://entities/objects/desert/desert_house_2f.tscn", "pos": Vector3(-85.0, 3.0, 14.2), "rot_y": deg_to_rad(-4.0), "scale": 0.95},
	{"scene": "res://entities/objects/desert/desert_house_1f.tscn", "pos": Vector3(-97.0, 3.0, 14.0), "rot_y": deg_to_rad(12.0), "scale": 0.95},
	{"scene": "res://entities/objects/desert/desert_house_2f.tscn", "pos": Vector3(-107.0, 3.0, 14.5), "rot_y": deg_to_rad(60.0), "scale": 0.92},
	{"scene": "res://entities/objects/desert/desert_house_1f.tscn", "pos": Vector3(-114.5, 3.0, 23.5), "rot_y": deg_to_rad(82.0), "scale": 0.95},
	{"scene": "res://entities/objects/desert/desert_bazaar_shop.tscn", "pos": Vector3(-115.0, 3.0, 33.5), "rot_y": deg_to_rad(95.0), "scale": 0.92},
	{"scene": "res://entities/objects/desert/desert_house_2f.tscn", "pos": Vector3(-97.0, 3.0, 27.0), "rot_y": deg_to_rad(8.0), "scale": 0.92},  # 12/2026: dời từ bờ Tây hồ (-113,5; 42,5 – nay là nước)
	{"scene": "res://entities/objects/desert/desert_bazaar_shop.tscn", "pos": Vector3(-71.0, 3.0, 23.2), "rot_y": deg_to_rad(-82.0), "scale": 0.92},
	{"scene": "res://entities/objects/desert/desert_house_1f.tscn", "pos": Vector3(-73.0, 3.0, 46.0), "rot_y": deg_to_rad(-140.0), "scale": 0.85},
	{"scene": "res://entities/objects/desert/desert_house_1f.tscn", "pos": Vector3(-91.8, 3.0, 50.8), "rot_y": deg_to_rad(165.0), "scale": 0.90},  # 12/2026: lùi khỏi mép sông
	{"scene": "res://entities/objects/desert/desert_house_2f.tscn", "pos": Vector3(-81.5, 3.0, 51.2), "rot_y": deg_to_rad(178.0), "scale": 0.88},  # 12/2026: lùi khỏi mép sông
	{"scene": "res://entities/objects/desert/desert_dry_well.tscn", "pos": Vector3(-75.5, 3.0, 39.2), "rot_y": 0.0},
	{"scene": "res://entities/objects/desert/desert_gate_tower.tscn", "pos": Vector3(-63.5, 3.0, 36.0), "rot_y": deg_to_rad(90.0), "scale": 1.5},

	# Trại cướp Ốc Đảo (h = 1, y = 3.0m) - 3 lều & đống lửa tách khỏi Arena03 & không đè nhau
	{"scene": "res://entities/objects/desert/torn_tent_large.tscn", "pos": Vector3(73.5, 3.0, 64.5), "rot_y": deg_to_rad(-135.0)},
	{"scene": "res://entities/objects/desert/torn_tent_small.tscn", "pos": Vector3(55.5, 3.0, 63.5), "rot_y": deg_to_rad(50.0)},
	{"scene": "res://entities/objects/desert/torn_tent_small.tscn", "pos": Vector3(74.5, 3.0, 53.0), "rot_y": deg_to_rad(-75.0)},
	{"scene": "res://entities/objects/desert/desert_extinguished_campfire.tscn", "pos": Vector3(64.5, 3.0, 61.0), "rot_y": 0.0},

	# Khu Trạm Dừng Chân Bờ Đông Sông Bắc (h = 2, y = 5.0m) - Giãn cách quanh sân lửa trại & né mép sông/đường
	{"scene": "res://entities/objects/desert/desert_house_1f.tscn", "pos": Vector3(15.6, 5.0, -10.0), "rot_y": deg_to_rad(-110.0), "scale": 0.90},
	{"scene": "res://entities/objects/desert/desert_bazaar_shop.tscn", "pos": Vector3(4.2, 5.0, -19.2), "rot_y": deg_to_rad(72.0), "scale": 0.88},
	{"scene": "res://entities/objects/desert/torn_tent_small.tscn", "pos": Vector3(15.5, 5.0, -21.5), "rot_y": deg_to_rad(-140.0)},
	{"scene": "res://entities/objects/desert/desert_extinguished_campfire.tscn", "pos": Vector3(8.5, 5.0, -12.5), "rot_y": 0.4},

	# Đền Cổ Sa Thạch Pylon lớn (y = 13.0m, có sảnh cột Hoa Sen & bệ thờ đi bộ vào được)
	{"scene": "res://entities/objects/desert/sandstone_temple.tscn", "pos": Vector3(14.0, 13.0, -68.5), "rot_y": 0.0},

	# Đại Kim Tự Tháp 3x dốc trơn (cửa hầm phía Tây)
	{"scene": "res://entities/objects/desert/pyramid_stepped_shell.tscn", "pos": Vector3(156.0, 7.0, -4.0), "rot_y": 0.0},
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
	if Rect2(-28.0, -2.0, 14.0, 14.0).has_point(Vector2(x, z)):
		return 9.0
	if Rect2(-98.0, 22.0, 44.0, 32.0).has_point(Vector2(x, z)):
		return 3.0
	return 5.0
