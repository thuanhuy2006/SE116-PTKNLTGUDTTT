class_name MountainLayout
extends RefCounted

## Bố cục Map 4 v3: Mặt cắt Nam -> Núi Giữa -> Thung Lũng Sông Xanh & Thác -> Dãy Núi Cao Phía Bắc.
## - Chân núi Nam (h=1..3, y=3..7m) -> Núi Giữa (h=5..6, y=11..13m) -> Thung Lũng Sông & Hang Dưới (h=2, y=5m)
## - Cầu gỗ-đá Desert (desert_log_bridge) bắc ngang khe vực & sông nối Tây <-> Núi Giữa <-> Núi Bắc & Đông
## - Dãy Núi Cao Phía Bắc (playable h=10..11, y=21..23m; chóp & vách cao h=28..38, y=57..77m) với 3 cửa hang lớn đục thẳng vào vách & Đỉnh Lò Rèn (y=29m).
## Công thức độ cao mặt đất: y = 2h + 1.0.

const OX := -144.0
const OZ := -112.0
const VW := 184
const VD := 112
const CELL := 2.0
const FS := 0.5
const FINE := 4
const FW := 737 # VW * FINE + 1
const FD := 449 # VD * FINE + 1
const BASE_LEVEL := -2
const VOID_Y := -4.0

const SPAWN := Vector3(-104.0, 3.0, 56.0)
const GRAND_GATE_POS := Vector3(123.0, 25.0, -26.0)
const CITADEL_POS := Vector3(189.0, 29.0, -61.0)
const BOSS_PORTAL_POS := Vector3(188.0, 29.0, -40.0)

## Đa giác đất liền bao quanh toàn bộ vùng núi
const LAND := [
	[-136, 98], [-115, 102], [-70, 102], [-25, 98], [20, 96], [68, 92], [118, 78], [166, 64], [204, 34],
	[220, -10], [222, -68], [208, -98], [156, -104], [96, -104], [32, -104], [-34, -104], [-96, -102], [-134, -92],
	[-140, -56], [-138, -12], [-140, 34], [-138, 72]
]

## Các khu vực chính: [tên, h, tâm x, tâm z, bán kính x, bán kính z, seed gồ ghề]
const ZONES := [
	# 1. Chân núi phía Nam (h = 1..3, y = 3..7m)
	["TramThoRen_Hub", 1, -96, 56, 24, 20, 101],
	["TramThoRen_NorthLanding", 1, -90, 36, 10, 6, 102],
	["TramThoRen_EastLanding", 1, -68, 56, 10, 8, 103],
	["Secret01_Approach", 2, -62, 70, 9, 7, 104],
	["Secret01_Vault", 2, -62, 86, 10, 11, 105],
	["WestClimb_MidLanding", 2, -90, 26, 9, 4, 106],

	["HemCauSap", 2, -42, 56, 20, 14, 301],
	["HemCauSap_EastLip", 2, -24, 56, 6, 8, 302],
	["XuongDa_WestLip", 2, -10, 56, 8, 8, 303],
	["XuongDaBanLe", 3, 16, 54, 22, 15, 304],
	["Secret02_Landing", 3, 46, 54, 8, 8, 305],
	["Secret02_Island", 3, 62, 54, 8, 8, 306],
	["MidSE_Switchback", 5, 12, 32, 12, 8, 307],

	# 2. Núi Giữa - Cao Nguyên Trung Tâm (h = 4..6, y = 9..13m)
	["MoDaBacThang", 4, -86, 10, 20, 13, 201],
	["MoDa_ChasmSouthLip", 4, -88, -8, 10, 4, 202],
	["WestBridge_Lip", 5, -67, 14, 7, 7, 203],
	["NuiGiua_WestLip", 5, -47, 14, 7, 8, 204],
	["NuiGiua_CentralMesa", 6, -20, 14, 20, 12, 205],
	["NuiGiua_NorthStep", 4, -6, 1, 6, 4, 206],
	["EastBridge_Landing", 6, 18, 8, 8, 9, 207],

	# 3. Thung Lũng Sông Xanh Ở Giữa (h = 2, y = 5.0m; lòng sông h = 0, y = 1.0m)
	["ThungLung_WestFloor", 2, -56, -4, 11, 9, 410],
	["ThungLung_MidFloor", 2, -14, -11, 22, 11, 411],
	["ThungLung_NorthBank", 2, -5, -26, 17, 9, 412],
	["ThungLung_EastStepA", 4, 11, -20, 4, 6, 413],
	["ThungLung_EastStepB", 6, 20, -20, 4, 6, 414],
	["RiverGorgeCave_Floor", 2, -6, -44, 10, 9, 415],
	["RiverGorgeCave_DeepFloor", 2, -24, -44, 9.5, 8.5, 416],

	# 4. Dãy Núi Cao Phía Bắc & Tây Bắc (bãi chân dốc h = 4..8, sườn & hang cao h = 10..11, y = 21..23m; vách & đỉnh cao 57..77m)
	["MoDa_ChasmNorthLip", 4, -86, -26, 10, 4.5, 208],
	["NW_Switchback1", 6, -105, -29.5, 6, 5, 216],
	["NW_Switchback2", 8, -104, -45, 6.5, 5.5, 217],
	["SanNuiBac_West", 6, -31.5, -25, 7.5, 7, 209],
	["NorthClimb_Mid", 8, -49, -32, 6.5, 11, 218],
	["SanHangPhaLe", 10, -75, -45, 17.5, 10, 210],
	["HangPhaLe_Floor", 10, -82, -68, 15, 13, 211],
	["HangPhaLe_VaultFloor", 10, -82, -84, 10, 7, 220],
	["ResonanceCore_Floor", 11, -44, -67, 18, 13, 212],
	["Secret03_CrystalNiche", 11, -46, -85.5, 7.5, 6.5, 213],
	["CoreExit_Balcony", 11, -14, -62, 13, 9, 214],
	["NorthHigh_Link", 11, 12, -55, 16, 9, 215],
	["NorthEast_Step", 9, 24, -36, 7, 5, 219],

	# 5. Cao Nguyên Phía Đông & Cánh Đồng Thiên Thạch (h = 7..9, y = 15..19m)
	["CaoNguyenHoiTu", 7, 26, -12, 15, 14, 401],
	["CaoNguyenTrungDong", 7, 48, -14, 22, 18, 402],
	["CanhDongThienThach", 9, 86, -16, 18, 20, 501],
	["EastCliffCave_Floor", 9, 84, -48, 12, 10, 502],
	["EastCliffCave_DeepFloor", 9, 66, -66, 10.5, 9, 503],

	# 6. Đỉnh Núi Lửa & Đại Lò Rèn Nham Thạch (h = 11..14, y = 23..29m) & Hẻm Dung Nham Phía Nam (h = 4..9, y = 9..19m)
	["MidSummit_Landing", 11, 110, -26, 8, 11, 601],
	["TienSanhLoRen", 12, 122, -26, 9, 12, 602],
	["DauTruongLoRen", 12, 144, -32, 18, 18, 603],
	["ForgeBridge_EastLanding", 12, 174, -36, 4, 6, 607],
	["NenDaiLoRen", 14, 194, -44, 18, 18, 604],
	["VucDungNham_Dong", 9, 210, -28, 12, 16, 608],
	["VucDungNham_Thuong", 9, 166, -4, 18, 12, 605],
	["ThungLungDungNham_Nam", 4, 134, 40, 20, 22, 606],
]

## Hệ thống hang khoét sâu vào Dãy Núi Cao Phía Bắc & Tây Nam (có CaveRoofFader tự mờ mái)
const ENCLOSURES := [
	{
		"id": "HangPhaLe",
		"floor_center": Vector2(-82.0, -68.0),
		"inner_rx": 12.0,
		"inner_rz": 11.0,
		"wall_thick": 5.0,
		"h_floor": 10,
		"h_wall": 24,
		"mouths": [
			{"dir": "S", "center": Vector2(-82.0, -56.5), "width": 6.6},
			{"dir": "E", "center": Vector2(-70.0, -67.0), "width": 5.4},
			{"dir": "N", "center": Vector2(-82.0, -78.5), "width": 5.2},
		],
	},
	{
		"id": "HangPhaLe_Vault",
		"floor_center": Vector2(-82.0, -84.0),
		"inner_rx": 8.5,
		"inner_rz": 6.0,
		"wall_thick": 4.5,
		"h_floor": 10,
		"h_wall": 24,
		"mouths": [
			{"dir": "S", "center": Vector2(-82.0, -77.5), "width": 5.2},
		],
	},
	{
		"id": "ResonanceCore",
		"floor_center": Vector2(-44.0, -67.0),
		"inner_rx": 16.0,
		"inner_rz": 11.0,
		"wall_thick": 5.0,
		"h_floor": 11,
		"h_wall": 26,
		"mouths": [
			{"dir": "W", "center": Vector2(-60.0, -67.0), "width": 5.4},
			{"dir": "E", "center": Vector2(-28.0, -64.5), "width": 6.4},
			{"dir": "N", "center": Vector2(-46.0, -77.5), "width": 5.0},
		],
	},
	{
		"id": "Secret03_HammerAndSwordCrystalNiche",
		"floor_center": Vector2(-46.0, -85.5),
		"inner_rx": 6.5,
		"inner_rz": 6.0,
		"wall_thick": 4.2,
		"h_floor": 11,
		"h_wall": 26,
		"mouths": [
			{"dir": "S", "center": Vector2(-46.0, -78.5), "width": 5.0},
		],
	},
	{
		"id": "RiverGorgeCave",
		"floor_center": Vector2(-6.0, -44.0),
		"inner_rx": 9.0,
		"inner_rz": 8.0,
		"wall_thick": 4.5,
		"h_floor": 2,
		"h_wall": 17,
		"mouths": [
			{"dir": "S", "center": Vector2(-6.0, -35.5), "width": 5.8},
			{"dir": "W", "center": Vector2(-15.0, -44.0), "width": 5.4},
		],
	},
	{
		"id": "RiverGorgeCave_Deep",
		"floor_center": Vector2(-24.0, -44.0),
		"inner_rx": 8.5,
		"inner_rz": 7.5,
		"wall_thick": 4.5,
		"h_floor": 2,
		"h_wall": 17,
		"mouths": [
			{"dir": "E", "center": Vector2(-15.5, -44.0), "width": 5.4},
		],
	},
	{
		"id": "Secret01_HammerAndFanForgeVault",
		"floor_center": Vector2(-62.0, 86.0),
		"inner_rx": 8.0,
		"inner_rz": 9.5,
		"wall_thick": 4.0,
		"h_floor": 2,
		"h_wall": 6,
		"mouths": [
			{"dir": "N", "center": Vector2(-62.0, 76.5), "width": 5.6},
		],
	},
	{
		"id": "EastCliffCave",
		"floor_center": Vector2(84.0, -48.0),
		"inner_rx": 9.5,
		"inner_rz": 8.5,
		"wall_thick": 4.5,
		"h_floor": 9,
		"h_wall": 26,
		"mouths": [
			{"dir": "S", "center": Vector2(84.0, -39.0), "width": 5.8},
			{"dir": "N", "center": Vector2(84.0, -56.5), "width": 5.6},
		],
	},
	{
		"id": "EastCliffCave_Deep",
		"floor_center": Vector2(66.0, -66.0),
		"inner_rx": 9.5,
		"inner_rz": 8.0,
		"wall_thick": 4.5,
		"h_floor": 9,
		"h_wall": 26,
		"mouths": [
			{"dir": "E", "center": Vector2(75.5, -66.0), "width": 5.6},
		],
	},
]

## Dãy chóp núi cao rìa Bắc (h = 28..38 -> cao 57m..77m!) + bậc vai núi (45..51m) + vách thác đổ (31m)
const RIDGE_BLOBS := [
	[-128, -56, 14, 28, 28, 701],
	[-106, -90, 28, 16, 30, 702],
	[-44, -95, 36, 15, 32, 703],
	[22, -92, 38, 16, 34, 704],
	[92, -88, 38, 18, 36, 705],
	[168, -86, 40, 18, 38, 706],
	[-114, -76, 16, 12, 22, 711],
	[28, -74, 26, 12, 23, 712],
	[118, -68, 28, 14, 25, 713],
	[10, -36, 9, 7, 15, 709], # Vách đá cao trên đầu Thác Núi Bắc (y=31m)
	[206, -78, 16, 22, 36, 707], # Vai miệng Núi Lửa Đông Bắc
	[208, 6, 14, 18, 18, 714],  # Vách núi lửa phía Đông hẻm trên
	[168, 32, 16, 18, 14, 715],  # Vách Đông hẻm dung nham hạ lưu
	[108, 36, 18, 16, 12, 716],  # Vách Tây chắn vùng xanh Đông Nam với thung lũng dung nham
]

## Cầu gỗ-đá map desert_region_v3 (`desert_log_bridge.tscn`): [tên, x0, z0, x1, z1, bề_rộng, h_bờ]
const BRIDGES := [
	["Bridge_WestToMid", -64.0, 14.0, -50.0, 14.0, 4.2, 5],
	["Bridge_MidToNorth", -28.0, 1.0, -28.0, -17.0, 4.4, 6],
	["Bridge_MidToEast", -2.0, 8.0, 14.0, 8.0, 4.2, 6],
	["Bridge_RiverFloor", -20.0, -8.0, -20.0, -20.0, 3.8, 2],
	["Bridge_ForgeChasm", 159.0, -36.0, 173.0, -36.0, 4.6, 12],
]

## Vòm Cửa Hang Đá Cổ [x, z, rot_y_deg] (5 cửa hang: 3 trên Dãy Núi Bắc, 1 hang dưới thung lũng, 1 hang phụ Tây Nam)
const CAVE_ARCHES := [
	[-82.0, -56.0, 180.0], # Cửa Hang Pha Lê chính (Núi Bắc Tây)
	[-27.5, -64.5, -90.0], # Cửa ra phía Đông của Hang Lõi Cộng Hưởng
	[-6.0, -35.2, 180.0],  # Cửa Hang Thung Lũng Sông dưới vách Núi Bắc!
	[-62.0, 75.0, 0.0],    # Cửa Hang Phụ Tây Nam Secret 01
	[84.0, -38.8, 180.0],  # Cửa Hang Vách Đông
]

## Sông Núi Xanh chảy sâu dưới hẻm vực giữa Núi Giữa & Dãy Núi Bắc: [tên, h_bed, h_bank, bề_rộng, pts]
const FRESH_RIVERS := [
	["SongNuiXanh", 0, 2, 8.5, [[7.2, -29.9], [4, -27], [-4, -20], [-20, -14], [-34, -10], [-52, -4], [-57, 14], [-60, 32]]],
]

## Thác Nước đổ từ vách Dãy Núi Bắc xuống hồ sông dưới đáy thung lũng: [tên, x, z, bề_rộng, h_top, h_bot, hướng]
const WATERFALLS := [
	["ThacNuiBac", 8.0, -30.6, 5.6, 15, 2, Vector2(-0.75, 0.66)],
]

## Hồ nước nhỏ trên đỉnh vách hang RiverGorgeCave cấp nước cho Thác Núi Bắc: [tên, cx, cz, rx, rz, y_mặt_nước]
const HILLTOP_LAKE := ["HoDinhThac", -6.0, -44.0, 8.4, 7.4, 34.85]

## Suối tràn cong đổ từ mép Đông Nam hồ đỉnh xuống thẳng đỉnh Thác Núi Bắc: mảng Vector3(x, y, z)
const WATERFALL_FEED_STREAM := [
	Vector3(0.0, 34.84, -42.0),
	Vector3(3.8, 34.82, -40.8),
	Vector3(7.6, 34.25, -39.0),
	Vector3(10.6, 32.55, -36.2),
	Vector3(10.6, 30.95, -32.9),
	Vector3(8.0, 30.75, -30.6),
]

## Đường mòn đất ("trail") & Đá lát ("paving"): [tên, h, bề rộng, điểm, "trail"|"paving"]
const PATHS := [
	["Path_Hub_NW", 1, 5.5, [[-104, 56], [-96, 52], [-90, 36]], "trail"],
	["Path_Hub_SE", 1, 5.5, [[-92, 56], [-76, 56], [-66, 56]], "trail"],
	["Path_Hub_Secret01", 2, 4.4, [[-62, 66], [-62, 74]], "trail"],
	["Path_NW_Quarry", 4, 5.5, [[-86, 18], [-86, 10], [-88, -8]], "trail"],
	["Path_NW_ToWestBridge", 4, 5.0, [[-82, 12], [-74, 14]], "trail"],
	["Path_NuiGiua_Cross", 6, 5.5, [[-38, 14], [-28, 14], [-28, 3]], "trail"],
	["Path_NuiGiua_ToEast", 6, 5.2, [[-28, 14], [-14, 12], [-3, 8]], "trail"],
	["Path_NuiGiua_ToValley", 6, 4.8, [[-18, 12], [-10, 10], [-6, 8]], "trail"],
	["Path_Valley_WestToCave", 2, 4.8, [[-20, -6], [-12, -5], [-6, -2]], "trail"],
	["Path_Valley_NorthCave", 2, 5.0, [[-20, -21], [-12, -26], [-6, -34]], "trail"],
	["Path_Valley_ToEastStair", 2, 4.8, [[-6, -24], [3, -20], [8, -20]], "trail"],
	["Path_NorthBridge_Low", 6, 5.0, [[-28, -19], [-31, -25], [-37, -25]], "trail"],
	["Path_NorthClimb_Mid", 8, 5.0, [[-45, -25], [-49, -32], [-52, -41]], "trail"],
	["Path_NorthUpper_ToCave", 10, 5.5, [[-61, -42], [-72, -45], [-82, -55]], "trail"],
	["Path_Core_Balcony", 11, 5.2, [[-26, -64.5], [-12, -62], [12, -55], [23, -49]], "trail"],
	["Path_NorthEast_Drop", 7, 5.0, [[24, -24], [26, -16]], "trail"],
	["Path_SE_Canyon", 2, 5.5, [[-60, 56], [-42, 56], [-24, 56]], "trail"],
	["Path_SE_Quarry", 3, 5.5, [[-2, 56], [16, 54], [24, 48]], "trail"],
	["Path_SE_Switchback", 5, 5.0, [[12, 32], [8, 22], [3, 22]], "trail"],
	["Path_Convergence_East", 7, 6.0, [[20, -14], [36, -14], [52, -14], [63, -16]], "trail"],
	["Path_LavaEast_Meteor", 9, 6.0, [[70, -16], [84, -16], [97, -24]], "trail"],
	["Path_EastCave_Approach", 9, 4.8, [[84, -22], [84, -37]], "trail"],
	["Path_CalderaApproach", 12, 6.5, [[119, -26], [134, -28], [146, -32], [159, -36]], "paving"],
	["Path_CitadelSummit", 14, 7.0, [[182, -36], [188, -40], [195, -46]], "paving"],
]

## Cầu thang: [x0, z0, x1, z1, hướng lên, h_thấp, h_cao] (mọi bậc Δh <= 2)
const STAIRS := [
	# Hub (h=1) -> Chiếu nghỉ leo Tây (h=2) -> Mỏ Đá Tây Bắc (h=4)
	[-94.0, 29.0, -86.0, 34.0, "N", 1, 2],
	[-94.0, 19.0, -86.0, 24.0, "N", 2, 4],
	# Hub (h=1) -> Hang Secret 01 (h=2)
	[-65.0, 62.0, -59.0, 67.0, "S", 1, 2],
	# Hub (h=1) -> Hẻm Cầu Sập Đông Nam (h=2)
	[-66.0, 52.0, -60.0, 60.0, "E", 1, 2],
	# Nhánh Tây (h=4) <-> Đầu Cầu Tây->Giữa (h=5) <-> Núi Giữa (h=6)
	[-74.0, 10.0, -68.0, 18.0, "E", 4, 5],
	[-46.0, 10.0, -40.0, 18.0, "E", 5, 6],
	# Xưởng Đá SE (h=3) -> Sườn Chữ Z (h=5) -> Núi Giữa (h=6)
	[8.0, 36.0, 16.0, 43.0, "N", 3, 5],
	[-3.0, 18.0, 4.0, 26.0, "W", 5, 6],
	# Cầu thang 2 nhịp TỪ NÚI GIỮA (h=6) XUỐNG THUNG LŨNG SÔNG XANH (h=2)
	[-10.0, 3.0, -3.0, 9.0, "S", 4, 6],
	[-10.0, -5.0, -3.0, 0.0, "S", 2, 4],
	# Cầu thang TỪ ĐÁY THUNG LŨNG SÔNG (h=2) LÊN CAO NGUYÊN HỘI TỤ (h=7) theo 3 nhịp mượt
	[8.0, -24.0, 13.0, -16.0, "E", 2, 4],
	[14.5, -24.0, 19.5, -16.0, "E", 4, 6],
	[21.0, -24.0, 26.0, -16.0, "E", 6, 7],
	# Đầu Đông Cầu Giữa->Đông (h=6) -> Cao Nguyên Hội Tụ (h=7)
	[16.0, -3.0, 23.0, 3.0, "N", 6, 7],
	# Bờ Bắc Vực NW (h=4) -> Zic-zac 3 nhịp lên Sân Hang Pha Lê (h=10, y=21m)
	[-101.0, -30.5, -95.0, -24.5, "W", 4, 6],
	[-108.5, -40.5, -101.5, -34.5, "N", 6, 8],
	[-98.0, -49.0, -92.0, -41.0, "E", 8, 10],
	# Đầu Bắc Cầu Giữa->Bắc (h=6) -> 2 nhịp lên Sân Hang Pha Lê (h=10, y=21m)
	[-44.0, -29.0, -38.0, -21.0, "W", 6, 8],
	[-59.5, -46.0, -53.5, -38.0, "W", 8, 10],
	# Hầm Ngầm Ẩn Lòng Núi: Hang Pha Lê (h=10) -> Lõi Cộng Hưởng (h=11)
	[-67.0, -69.5, -61.0, -64.5, "E", 10, 11],
	# Lối ra Lõi Cộng Hưởng trên cao (h=11) -> 2 nhịp xuống Cao Nguyên Hội Tụ (h=7)
	[20.0, -47.0, 27.0, -41.0, "N", 9, 11],
	[20.0, -32.0, 27.0, -26.0, "N", 7, 9],
	# Bờ Đông Cầu Bàn Lề SE (h=2) -> Xưởng Đá Bàn Lề (h=3)
	[-6.0, 52.0, 0.0, 60.0, "E", 2, 3],
	# Bờ Đông Sông Dung Nham (h=7) -> Cánh Đồng Thiên Thạch (h=9)
	[63.0, -20.0, 70.0, -12.0, "E", 7, 9],
	# Cánh Đồng Thiên Thạch (h=9) -> Thềm Đỉnh Giữa (h=11) -> Tiền Sảnh (h=12) -> Đại Lò Rèn (h=14)
	[98.0, -29.0, 105.0, -21.0, "E", 9, 11],
	[113.0, -30.0, 119.0, -22.0, "E", 11, 12],
	[175.5, -40.0, 181.5, -32.0, "E", 12, 14],
]

## Khe vực khoét sâu xuống h = -1: [x0, z0, x1, z1, h_bed]
const CHASMS := [
	# Khe vực Tây Bắc cần Topple Pillar (z in [-23.2, -13.0], rộng 10.2m)
	[-104.0, -23.2, -74.0, -13.0, -1],
	# Khe vực Đông Nam cần Hinged Ramp (x in [-21.5, -13.5], rộng 8.0m)
	[-21.5, 44.0, -13.5, 68.0, -1],
	# Khe vực Secret 02 phía Đông Xưởng Đá (x in [49.0, 57.0])
	[49.0, 44.0, 57.0, 64.0, -1],
	# Khe vực Đông giữa Núi Giữa (-2) & Cao Nguyên Đông (+14) bên dưới Bridge_MidToEast
	[1.5, 1.0, 10.5, 16.0, -1],
]

## Các sông Dung Nham phía Đông Bắc & Đông Nam: [tên, h_bed, h_bank, bề_rộng, pts] -> mặt dung nham ở _y(h_bank) - 0.6
const LAVA_RIVERS := [
	["SongDungNham_KheLoRen", 7, 9, 8.0, [[166, -72], [166, -46], [166, -30], [166, -10]]],
	["SongDungNham_Thuong", 7, 9, 10.5, [[212, -36], [202, -20], [186, -14], [172, -8], [160, -2], [154, 4]]],
	["SongDungNham_DongNam", 2, 4, 12.5, [[138, 22], [132, 38], [124, 54], [116, 66]]],
]

## 3 thác dung nham cong chuyên dụng (ngang phẳng không vặn xoắn, đẩy rõ khỏi vách núi): [tên, đỉnh, đáy, rộng, y_trên, y_dưới, lip, free_fall]
const LAVA_FALLS := [
	["ThacDungNham_NuiLua1", Vector2(212.0, -43.5), Vector2(212.0, -34.0), 4.5, 48.1, 18.4, 2.2, true],
	["ThacDungNham_NuiLua2", Vector2(166.0, -86.0), Vector2(166.0, -70.5), 5.6, 72.0, 18.4, 2.4, false],
	["ThacDungNham_DongNam", Vector2(154.0, 4.0), Vector2(138.0, 22.0), 7.4, 18.4, 8.4, 2.0, false],
]

## Đã bỏ sông dung nham giữa map nên không cần đá nhảy giữa sông
const LAVA_STEPPING_STONES := []

## Công trình kiến trúc tĩnh đặt trong Buildings
const BUILDINGS := [
	["mountain_forge_hut", Vector3(-110.0, 3.0, 42.0), 155.0, 1.0],
	["mountain_forge_hut", Vector3(-81.0, 3.0, 40.0), -145.0, 1.0],
	["mountain_mining_scaffold", Vector3(-100.0, 9.0, 12.0), 40.0, 1.0],
	["mountain_mining_scaffold", Vector3(-28.0, 13.0, 20.0), -15.0, 1.0], # Tiền đồn trên Núi Giữa
	["mountain_mining_scaffold", Vector3(-76.0, 21.0, -45.0), -25.0, 1.0],
	["mountain_mining_scaffold", Vector3(26.0, 7.0, 62.0), -135.0, 1.0],
	["caldera_forge_citadel", CITADEL_POS, 180.0, 1.0],
]

## Vùng làm phẳng địa hình
static func is_in_flat_pad(x: float, z: float) -> bool:
	var pads := [
		Vector4(-96, 56, 22, 18),   # Hub
		Vector4(-86, 10, 16, 12),   # Arena01
		Vector4(-20, 14, 18, 11),   # Núi Giữa
		Vector4(-14, -14, 20, 12),  # Thung Lũng Sông Xanh
		Vector4(-6, -44, 10, 9),    # Hang Thung Lũng Bắc
		Vector4(-24, -44, 10, 8),   # Hang Thung Lũng Bắc Khoang Sâu
		Vector4(-75, -45, 16, 9),   # Arena02 + Cửa Hang Pha Lê (y=21m)
		Vector4(-82, -68, 14, 13),  # Lõi Hang Pha Lê
		Vector4(-82, -84, 10, 7),   # Điện Kho Báu Hang Pha Lê
		Vector4(-44, -67, 17, 12),  # Lõi Hang Cộng Hưởng
		Vector4(-46, -85, 8, 7),    # Secret03
		Vector4(-62, 86, 9, 10),    # Hang Phụ Tây Nam Secret01
		Vector4(-42, 56, 16, 13),   # Arena03
		Vector4(16, 54, 20, 14),    # Arena04 Xưởng Đá
		Vector4(26, -14, 15, 16),   # Cao Nguyên Hội Tụ
		Vector4(86, -16, 16, 18),   # Arena05 Cánh Đồng Thiên Thạch
		Vector4(84, -48, 11, 10),   # Hang Vách Đông
		Vector4(66, -66, 11, 9),    # Hang Vách Đông Khoang Sâu
		Vector4(144, -32, 15, 16),  # Arena06 Đại Lò Rèn
		Vector4(194, -44, 14, 16),  # Nền Đại Lò Rèn
	]
	for p: Vector4 in pads:
		if absf(x - p.x) <= p.z and absf(z - p.y) <= p.w:
			return true
	return false


static func approx_height_at(x: float, z: float) -> float:
	if x > 180.0 and z < -20.0:
		return 29.0
	if x > 116.0 and z < -5.0:
		return 25.0
	if x > 102.0 and z < -10.0:
		return 23.0
	if x > 68.0 and z < 8.0:
		return 19.0
	if x > 14.0 and z < 0.0:
		return 15.0
	if x >= -38.0 and x <= 10.0 and z >= -52.0 and z <= -2.0:
		return 5.0
	if z < -32.0:
		return 21.0 if x < -58.0 else 23.0
	if x >= -40.0 and x <= 4.0 and z >= 2.0 and z <= 26.0:
		return 13.0
	if z >= 38.0 and x > 0.0:
		return 7.0
	if z >= 36.0 and x < -66.0:
		return 3.0
	if z < 30.0:
		return 9.0
	return 5.0
