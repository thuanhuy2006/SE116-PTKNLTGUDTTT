class_name MountainLayout
extends RefCounted

## Bố cục Map 4 v6 — Dãy Núi Leo Tầng Mở Rộng (260m x 368m, y = 3m -> 75m, đỉnh 102m):
## - Khung 260m x 368m (`OX=-130, OZ=-184, FW=521, FD=737`).
## - Tầng 1 thêm tuyến khai đá & Arena01B_MineApproach trước cửa Mỏ 1 (cổng `Mine1Gate` – mở khi xong Ấn 1).
## - Tầng 3: Xưởng Đá Bàn Lề là bãi đánh quái (đã bỏ lối vòng / `Bridge_QuarryToCrystal` sang Sân Hang Pha Lê).
## - Tầng 5: trụ bazan qua Sông Dung Nham Thượng – chỉ trồi lên khi Ấn 2 khóa (dẫn tới Mỏ Dung Nham, lối vào luôn mở).
## - 3 Ấn Ký ngoài trời: Ấn 1 hốc Cổ thụ (Tầng 1 Bãi Khai Đá Đông, mở cổng Mỏ 1), Ấn 2 tro núi lửa (Tầng 5 Đông,
##   trụ bazan trồi), Ấn 3 Tiền Sảnh Đỉnh giữa xưởng rèn đổ nát; mỗi ấn thắp 1 đĩa trên vách phong ấn Cổng Đại Lò Rèn,
##   đủ 3 ấn vách hạ, cổng mở.
## Công thức độ cao mặt đất: y = 2h + 1.0.

const OX := -130.0
const OZ := -184.0
const VW := 130
const VD := 184
const CELL := 2.0
const FS := 0.5
const FINE := 4
const FW := 521 # VW * FINE + 1
const FD := 737 # VD * FINE + 1
const BASE_LEVEL := -2
const VOID_Y := -4.0

const SPAWN := Vector3(10.0, 3.0, 159.0)   # lệch về Đông: vừa vào map đã thấy bậc lên lối Hầm Thợ Rèn (x 17,5)
## Đại Lò Rèn (mặt tiền quay Nam ở z gốc + 6,9; chiếu nghỉ cao 2,4 m rồi bậc thang xuống tới z gốc + 15).
const CITADEL_POS := Vector3(70.0, 75.0, -167.0)

## 3 Ấn Ký ngoài trời (toạ độ XZ; y dò địa hình bằng `MountainBuilder.p_at`). Bản 2 (06/12): dời Ấn 1 / Ấn 2.
## Ấn 1: Cổ thụ dưới chân đồi phía Bắc Bãi Khai Đá Đông (Tầng 1), hốc quay Nam (+Z), dây leo (Kiếm) che cọc A trong
## hốc; xong → cổng Mỏ 1 mở. Thiết kế đề xuất (12; 74,5) nhưng chỗ đó là sườn đồi (y ≈ 19 m, bãi phẳng 13 m chỉ từ
## z ≈ 76) – cọc A trong hốc sẽ treo lơ lửng 6 m. Dời về (11,5; 76,5): gốc cây đúng mép bãi phẳng, lưng tựa đồi;
## tâm cụm cọc (11,75; 80,3) cách tâm đấu trường Arena01B (22; 82) 10,4 m (> bán kính lõi 9,8 m).
const SEAL1_TREE := Vector2(11.5, 76.5)
const SEAL1_TREE_YAW_DEG := 0.0
## Cổng đá (cổng rune) chắn họng dốc lên Sân Cửa Mỏ 1, thay tảng đá nứt cũ. Họng khe rộng ~3,6 m ở đáy (x 21,7..25,3),
## cổng rộng 7,4 m (cánh cửa phủ x 21,05..25,95, cao 4,3 m > tầm nhảy ~3 m) → kín khe, không cần phóng to.
const MINE1_GATE_POS := Vector2(23.5, 68.5)
## Ấn 2: tro núi lửa (Quạt) vùi cọc A, ở chỗ Ấn 1 cũ (Tầng 5 Đông, cửa ra Hang Pha Lê) = tâm 3 cọc `Seal1_Stake_*`
## của bản cũ (62,31; −96,07) làm tròn 0,5 m; xong → trụ bazan trồi qua Sông Dung Nham Thượng.
const SEAL2_CENTER := Vector2(62.5, -96.0)
## Ấn 3: chuông xích chụp cọc A, Tiền Sảnh Đỉnh. Dời từ (5, −149) về (4, −148,5): cột phải giá chuông cũ
## (x 7, z −151,5) cắm vào vách đá.
const SEAL3_CENTER := Vector2(4.0, -148.5)
## Bãi đất tự nhiên (12/2026): bãi giữa thiên nhiên tô đất nện lẫn sỏi, mép loang không đều – không lát đá.
## [cx, cz, rx, rz, seed, tên]. Sân có công trình (trạm thợ rèn, đấu trường đỉnh, Đại Lò Rèn, thềm cửa hang
## Pha Lê / Mỏ Dung Nham) và Cánh Đồng Thiên Thạch vẫn lát đá (`_mark_splat_blob`).
const NATURAL_CLEARINGS := [
	[22.0, 82.0, 10.0, 8.0, 207, "Bãi Khai Đá Đông"],
	[24.0, 60.0, 8.0, 6.0, 206, "Sân Cửa Hang 1"],
	[-18.0, -2.0, 11.0, 8.0, 301, "Cao Nguyên Giữa Núi"],
	[40.0, -5.0, 11.0, 8.0, 304, "Xưởng Đá"],
	[-14.0, -44.0, 7.0, 5.0, 309, "Thềm Cửa Hang Pha Lê"],
]
## Mảng đá lát vỡ quanh cơ quan / checkpoint trong bãi đất tự nhiên: [x, z, bán kính, seed] – đá lát báo
## "chỗ này có cơ quan". Cụm 3 cọc Ấn 1: tâm cụm = gốc Cổ thụ + (0,25; 3,8).
const STONE_PADS := [
	[SEAL1_TREE.x + 0.25, SEAL1_TREE.y + 3.8, 4.2, 811],
	[13.0, 87.0, 2.6, 812],     # Checkpoint_LowerQuarry
	[-18.0, 0.0, 2.8, 813],     # Checkpoint_MidMountain
]
## Đồ trang trí xưởng rèn cổ đổ nát quanh sân Ấn 3: [kind, x, z, yaw_deg, scale] (`MountainForgeRuinProp`).
## Vật cao (cờ, cột xích, giá vũ khí, lò than) ở dải chân vách Bắc (z ≤ −152,5; nền 69 m chỉ rộng x −4..4,5 ở
## z −152,5 và x −2..4 ở z −153 – gốc vật đặt đúng trên nền, lưng lấn vào vách), vật thấp quanh sân.
## Cách tâm cụm cọc ≥ 4,2 m, cách đường đi từ cửa hang (−12; −144) tới tâm cụm ≥ 1,5 m.
const FORGE_RUINS := [
	["weapon_rack", -3.2, -152.5, 0.0, 1.0],
	["banner", -1.6, -152.9, 0.0, 1.0],
	["cold_hearth", 0.0, -152.8, 0.0, 0.85],
	["chain_post", 1.6, -152.9, 0.0, 1.0],
	["bellows", -4.6, -150.4, 15.0, 1.0],
	["anvil", -7.0, -149.6, -20.0, 1.0],
	["slag_trough", -10.0, -148.6, 90.0, 0.9],
	["anvil", -7.0, -137.5, 35.0, 0.9],
	["slag_trough", 1.0, -136.6, 10.0, 1.0],
	["bellows", -9.6, -139.2, -60.0, 0.9],
]
## Chân Cổng Đại Lò Rèn (trên chiếu nghỉ đầu bậc thang; cổng là một phần của scene `caldera_forge_citadel`).
const FORGE_GATE_POS := CITADEL_POS + Vector3(0.0, 2.4, 6.9)
## Gờ đá giữa sông dung nham và góc Tây Đại Lò Rèn: hạ từ lưỡi đá mỏng cao 18 m xuống bờ đá thấp
## [x0, x1, z bắc, z nam, y đỉnh]; phía bắc `z bắc` dốc dần lên vách sau.
const FORGE_WEST_RIM := [48.5, 55.0, -167.0, -155.0, 76.6]
## Nền dưới sảnh lò sau cổng (x, z, rộng, sâu): hạ sườn núi nằm trong lòng toà lò xuống mặt sân, không đâm ngang sảnh
const FORGE_HALL_RECT := Rect2(62.8, -176.4, 14.4, 12.4)

## Đa giác đất liền dãy núi Nam -> Bắc (260m x 368m)
const LAND := [
	[-78, 174], [-34, 178], [22, 178], [76, 172],
	[98, 138], [114, 84], [122, 20], [122, -52], [120, -126], [114, -172],
	[78, -180], [16, -180], [-52, -178], [-98, -166],
	[-114, -120], [-120, -52], [-118, 20], [-108, 88], [-90, 142]
]

## Các bãi chính ngoài trời: [tên, h, tâm x, tâm z, bán kính x, bán kính z, seed]
const ZONES := [
	# Tầng 0: Trạm Khởi Đầu Chân Núi Nam (h=1..2, y=3..5m)
	["TramThoRen_Hub", 1, 0, 152, 24, 17, 101],
	["Secret01_Approach", 2, 32, 150, 7.0, 3.2, 104],

	# Tầng 1: Cao Nguyên Thông Xanh, Tuyến Thác & Bãi Khai Đá Đông (h=3..7, y=7..15m)
	["LowerSwitchback_West", 3, -26, 118, 10, 7.5, 106],
	["CaoNguyenThongXanh", 6, -16, 88, 15, 12.5, 201],
	["LowerRiver_WestBank", 6, -44, 78, 7.5, 6.5, 202],
	["Waterfall_Overlook", 6, -45.5, 58, 9.5, 6.5, 203],
	["LowerBridge_EastBank", 6, 8, 84, 7.5, 6.5, 205],
	["EastQuarry_Approach", 6, 22, 82, 13.5, 10.5, 207],
	["SanCuaMo1", 7, 24, 59.5, 9.2, 6.2, 206],

	# Tầng 3: Cao Nguyên Giữa Núi, Xưởng Đá & Cầu Vòng Pha Lê (h=14..18, y=29..37m)
	["CaoNguyenGiuaNui", 14, -18, -2, 17.5, 12.5, 301],
	["MidBridge_WestLip", 14, 3, -5, 5.5, 5.5, 302],
	["MidBridge_EastLip", 14, 22, -5, 5.5, 5.5, 303],
	["XuongDaBanLe", 15, 40, -5, 16.5, 12.5, 304],
	["Secret02_Landing", 15, 60, -5, 6.5, 6.0, 305],
	["Secret02_Island", 15, 78, -5, 8.5, 8.0, 306],
	["PocketMidCliff_Approach", 15, -44, -14, 7.5, 6.0, 307],
	["SanHangPhaLe", 17, -14, -36, 14.5, 8.5, 308],
	["CuaHangPhaLe_Landing", 18, -14, -45.5, 6.5, 4.5, 309],

	# Tầng 5: Sông Dung Nham Parkour & Cánh Đồng Thiên Thạch (h=25..29, y=51..59m)
	["AlpineExit_Terrace", 25, 53, -96, 11, 8, 501],
	["LavaParkour_EastBank", 27, 52, -112, 8.5, 7.5, 506],
	["PocketVolcano_Approach", 27, 61, -112, 6.0, 5.5, 507],
	["CanhDongThienThach", 27, 12, -112, 16, 12, 502],
	["MagmaMine_Approach", 29, -30, -120, 10.5, 7.5, 505],

	# Tầng 7: Đỉnh Núi, Tiền Sảnh (xưởng rèn đổ nát, Ấn 3), Đại Lò Rèn & Cổng Đại Lò Rèn (h=34..37, y=69..75m)
	["TienSanhLoRen", 34, -2, -144, 13, 9.0, 601],
	["DauTruongLoRen", 35, 26, -146, 14, 12.5, 602],
	["ForgeBridge_EastLanding", 35, 54, -146, 5.5, 6.0, 603],
	["NenDaiLoRen", 37, 70, -154, 17, 14.5, 604],
	["VucDungNham_Thuong", 27, 86, -116, 16, 14, 605],
	["VucDungNham_Trung", 27, 90, -76, 14, 16, 606],
	["VucDungNham_HaLuu", 15, 94, -10, 14, 26, 607],
]

const ENCLOSURES := []

## Sườn & Vai Núi giữa các tầng
const MID_RIDGES := [
	[-50, 132, 20, 18, 10, 801],
	[48, 118, 20, 20, 11, 802],
	[-78, 86, 20, 24, 15, 803],
	[78, 64, 20, 26, 17, 804],
	[-86, 16, 20, 28, 22, 805],
	[88, 20, 20, 24, 21, 806],
]

## 3 Băng Vách Núi Ngang ĐẶC NGUYÊN KHỐI (chắn giữa các tầng ngoài trời, buộc đi qua Hang) & Đỉnh Núi (~49..102m)
const RIDGE_BLOBS := [
	# Băng Vách 1 (z ≈ +22..+50, h=21..24) — chắn giữa Tầng 1 và Tầng 3
	[-76, 36, 26, 15, 21, 701],
	[-36, 34, 20, 13, 22, 702],
	[18, 36, 30, 15, 23, 715],
	[0, 22, 20, 11, 22, 716],
	[72, 38, 26, 15, 23, 703],
	[-16, 48, 11, 8, 16, 709],

	# Vai Núi Tầng 3
	[-88, -28, 22, 24, 27, 704],
	[88, -34, 20, 24, 25, 705],

	# Băng Vách 2 (z ≈ -56..-90, h=33..38) — chắn giữa Tầng 3 và Tầng 5
	[-82, -68, 24, 22, 34, 706],
	[-26, -62, 32, 13, 34, 717],
	[14, -80, 22, 13, 36, 718],
	[52, -62, 28, 16, 33, 707],
	[-16, -80, 18, 13, 35, 708],

	# Băng Vách 3 & Chóp Đỉnh Núi (z ≈ -132..-176, h=42..50)
	[-86, -134, 24, 24, 42, 710],
	[-42, -146, 22, 13, 43, 719],
	[-58, -160, 32, 16, 46, 711],
	[0, -166, 36, 14, 48, 712],
	[72, -170, 36, 12, 50, 713],
	[106, -138, 14, 24, 44, 714],
]

## 4 Cầu Gỗ-Đá (`desert_log_bridge.tscn`) — bỏ Bridge_QuarryToCrystal (đường tắt ngắn), giữ 4 cầu chính
const BRIDGES := [
	["Bridge_LowerCreek", -25.5, 83.0, -40.5, 79.0, 4.0, 6],
	["Bridge_LowerGorge", -5.5, 86.0, 7.5, 84.0, 4.2, 6],
	["Bridge_MidPlateau", 5.0, -5.0, 20.0, -5.0, 4.4, 14],
	["Bridge_ForgeChasm", 38.0, -146.0, 53.0, -146.0, 4.6, 35],
]

## Đuốc trang trí ngoài trời: [mẫu, x, z, góc quay]. Mẫu = đuôi tên scene `entities/objects/mountain/mountain_torch_<mẫu>.tscn`:
## post (cọc gỗ 2,4 m) · tripod (giá sắt) · pillar (cột bazan 2 đuốc) · stake (cắm đất 1,3 m – đặt được ở mép NAM, không che Foxy).
## Đấu trường chỉ đặt sát mép. Cây / đồ trang trí rải trúng chỗ đuốc thì tự bỏ.
const TORCHES := [
	# Trạm Thợ Rèn, dốc Chân Núi (z ≥ 92)
	["post", 25.0, 148.0, 0], ["tripod", 8.6, 138.6, 0], ["post", 28.0, 148.0, 0], ["stake", 24.0, 152.1, 0],
	["stake", 30.0, 152.1, 0], ["stake", 17.0, 153.3, 0], ["post", -1.0, 132.8, 148], ["stake", -13.6, 131.9, 176],
	["post", -17.7, 120.0, 205], ["post", -28.7, 114.5, 234], ["post", -18.9, 103.8, 262], ["post", -21.3, 94.0, 290],
	# Cao Nguyên Thông Xanh, thềm thác, Bãi Khai Đá Đông, sân Mỏ 1
	["stake", -7.0, 90.0, 0], ["stake", -20.4, 89.0, 0], ["stake", 9.8, 87.8, 0], ["stake", -43.4, 82.8, 0],
	["pillar", -7.2, 82.0, 0], ["tripod", 32.8, 80.5, 0], ["pillar", -22.4, 79.8, 0], ["post", 19.4, 75.6, 0],
	["post", 27.0, 75.4, 0], ["post", 17.6, 60.5, 0], ["post", 30.4, 60.5, 70], ["post", -47.0, 54.4, 0],
	# Cao Nguyên Giữa Núi, Xưởng Đá, sân Hang Pha Lê
	["stake", -8.4, 7.2, 0], ["stake", -30.5, 5.5, 154], ["stake", 33.5, 5.5, 308], ["stake", 47.7, 5.1, 231],
	["post", -25.6, 2.2, 0], ["post", -13.6, 2.2, 0], ["stake", 21.6, -0.6, 120], ["stake", 3.4, -1.4, 0],
	["post", -32.1, -7.8, 0], ["pillar", 3.4, -8.8, 0], ["pillar", 21.4, -9.4, 0], ["post", 58.0, -9.6, 0],
	["post", -37.7, -11.7, 222], ["post", -25.6, -12.3, 77], ["post", 49.9, -13.9, 154], ["post", 31.2, -14.5, 0],
	["post", 40.0, -16.6, 77], ["post", -44.5, -17.8, 0], ["post", -18.2, -20.1, 185], ["stake", -29.8, -23.9, 195],
	["stake", -17.2, -30.1, 205], ["tripod", -19.0, -40.2, 0], ["tripod", -9.4, -41.8, 0],
	# Sông Dung Nham Thượng, Cánh Đồng Thiên Thạch, cửa Mỏ Dung Nham
	["tripod", 49.0, -92.4, 0], ["stake", 2.4, -103.5, 25], ["stake", 21.6, -103.5, 308], ["post", 47.0, -107.4, 0],
	["stake", 60.6, -108.2, 60], ["stake", -19.6, -112.8, 195], ["post", 60.6, -115.9, 0], ["post", -1.5, -116.7, 0],
	["post", 24.9, -117.6, 231], ["post", -8.9, -118.3, 222], ["post", -34.0, -121.6, 0], ["post", -26.0, -121.6, 0],
	["post", 5.7, -122.1, 77], ["post", 17.1, -122.5, 154],
	# Đỉnh: Tiền Sảnh, đấu trường, nền Đại Lò Rèn
	["stake", 31.4, -135.6, 154], ["stake", 19.6, -136.0, 231], ["tripod", 66.0, -139.6, 0], ["stake", 36.4, -141.4, 0],
	["stake", 54.6, -141.8, 120], ["pillar", 36.6, -150.4, 0], ["pillar", 54.6, -150.4, 0], ["tripod", 16.1, -153.4, 0],
	["tripod", 23.5, -155.8, 0], ["tripod", 32.0, -156.2, 77],
]

## 10 Cổng Hang Chuyển Scene Hai Chiều (`MountainCavePortal` <-> `res://levels/mountain/mountain_caves.tscn`)
const EXTERIOR_CAVE_PORTALS := [
	["Portal_Mine1_South", 24.0, 54.5, 0.0, "CavePortal_Mine1_South", "Vào Hầm Mỏ Đá Cổ...", Color(1.0, 0.82, 0.52, 1.0), 180.0],
	["Portal_Mine1_North", -20.0, 7.5, 180.0, "CavePortal_Mine1_North", "Quay lại Hầm Mỏ Đá Cổ...", Color(1.0, 0.82, 0.52, 1.0), 0.0],
	["Portal_Crystal2_South", -14.0, -46.5, 0.0, "CavePortal_Crystal2_South", "Bước vào Hang Pha Lê...", Color(0.45, 0.92, 1.0, 1.0), 180.0],
	["Portal_Crystal2_East", 45.5, -96.0, 90.0, "CavePortal_Crystal2_East", "Quay lại Lõi Cộng Hưởng...", Color(0.45, 0.92, 1.0, 1.0), -90.0],
	["Portal_Magma3_South", -30.0, -125.0, 0.0, "CavePortal_Magma3_South", "Tiến vào Hầm Mỏ Dung Nham...", Color(1.0, 0.52, 0.20, 1.0), 180.0],
	["Portal_Magma3_East", -12.0, -144.0, 90.0, "CavePortal_Magma3_East", "Quay lại Hầm Mỏ Dung Nham...", Color(1.0, 0.52, 0.20, 1.0), -90.0],
	["Portal_Secret01", 37.5, 150.0, -90.0, "CavePortal_Secret01", "Vào Hầm Thợ Rèn Bí Ẩn...", Color(1.0, 0.78, 0.38, 1.0), 90.0],
	["Portal_PocketWaterfall", -52.0, 58.0, 90.0, "CavePortal_PocketWaterfall", "Vào Hang Thác Nước...", Color(0.48, 0.95, 0.98, 1.0), -90.0],
	["Portal_PocketMidCliff", -48.5, -14.0, 90.0, "CavePortal_PocketMidCliff", "Vào Hang Vách Giữa...", Color(0.55, 0.88, 1.0, 1.0), -90.0],
	["Portal_PocketVolcano", 64.5, -112.0, -90.0, "CavePortal_PocketVolcano", "Vào Hang Sườn Núi Lửa...", Color(1.0, 0.50, 0.22, 1.0), 90.0],
]

## Vòm Cửa Hang Đá Cổ [x, z, rot_y_deg] (khớp 1-1 với 10 EXTERIOR_CAVE_PORTALS)
const CAVE_ARCHES := [
	[24.0, 54.5, 180.0],
	[-20.0, 7.5, 0.0],
	[-14.0, -46.5, 180.0],
	[45.5, -96.0, -90.0],
	[-30.0, -125.0, 180.0],
	[-12.0, -144.0, -90.0],
	[37.5, 150.0, 90.0],
	[-52.0, 58.0, -90.0],
	[-48.5, -14.0, -90.0],
	[64.5, -112.0, 90.0],
]

## Sông Núi Xanh tầng thấp
const FRESH_RIVERS := [
	["SongNuiXanh", 4, 6, 8.0, [[-5.73, 63.4], [-2.5, 72.0], [1.0, 84.0], [5.0, 98.0], [18.0, 113.0], [46.0, 123.0], [82.0, 128.0], [104.0, 131.0]]],
]

## Thác Nước
const WATERFALLS := [
	["ThacNuiBac", -6.0, 62.0, 5.4, 16, 6, Vector2(0.18, 0.98)],
]

const HILLTOP_LAKE := ["HoDinhThac", -16.0, 46.0, 7.6, 6.6, 36.85]

const WATERFALL_FEED_STREAM := [
	Vector3(-11.0, 36.84, 47.5),
	Vector3(-8.5, 36.40, 50.5),
	Vector3(-7.0, 35.10, 54.5),
	Vector3(-6.4, 33.40, 58.0),
	Vector3(-6.0, 32.72, 62.0),
]

## Khe núi tự nhiên (0 hố chữ nhật K_VOID)
const GORGES := [
	["Gorge_LowerTopple", 8.5, 3, [[-64.0, 66.0], [-42.0, 65.0], [-33.0, 73.0], [-32.0, 86.0], [-36.0, 98.0]]],
	["Gorge_MidPlateau", 9.0, 8, [[12.0, -48.0], [12.0, -24.0], [12.5, -5.0], [14.5, 12.0]]],
	["Gorge_LowerTopple_Wide", 15.0, 3, [[-58.0, 67.5], [-40.0, 67.5]]],  # đoạn cột đổ: rộng 15 m – xa hơn tầm bay của Quạt
	["Gorge_SE_Secret02", 15.0, 8, [[66.0, -24.0], [68.0, -5.0], [70.0, 14.0]]],
]

## Hố lấp sương (hai bên Xưởng Đá Bàn Lề ở Tầng 3, khe cột đổ ở Tầng 1) – đáy không có lối lên:
## [tên, x0, z0, x1, z1, y miệng hố, y đáy – chỗ thấp hơn mặt sương bị khoét xuống tới đây]. Khung phủ
## cả hố, lấn vào vách; trong khung, chỗ đi được luôn cao ≥ miệng hố. Cây / trang trí dưới hố bị bỏ, biển sương
## (`GorgeMist`) thấp hơn miệng hố `MIST_DROP`, vùng rơi về checkpoint thấp hơn miệng hố `MIST_FALL`.
const MIST_PITS := [
	["MistPit_MidPlateau", -3.0, -60.0, 31.0, 19.0, 29.0, 17.0],
	["MistPit_Secret02", 44.0, -42.0, 81.0, 23.0, 31.0, 17.0],
	["MistPit_LowerTopple", -74.0, 55.0, -19.0, 97.0, 13.0, 3.0],
]
## Sống đá đắp ngang miệng khe để khe thành hố kín: [x0, z0, x1, z1, y đỉnh] – đỉnh cao hơn tầm nhảy từ cả hai phía
const PIT_RIDGES := [
	[-51.0, 98.0, -30.5, 98.0, 18.0],     # cổ khe cột đổ, ngăn với Chân Núi
]
const MIST_DROP := 2.0
const MIST_FALL := 2.5

## Vùng đi được có vách phía nam phải cắt thấp để camera (cách Foxy 12,9 m về phía nam, cao 16,2 m) không chui vào núi:
## [x0, z0, x1, z1, y thấp nhất, y cao nhất của chỗ đi được]. Xem `MountainBuilder._cut_south_cliffs`.
const SOUTH_CUTS := [
	# Tầng 3: Cao Nguyên Giữa, Xưởng Đá Bàn Lề, hai bờ sông dung nham
	[-34.0, -12.0, 110.0, 16.5, 28.0, 34.0],
	# Tầng 0–1: sân Hầm Thợ Rèn (Secret01), khúc cua dốc Chân Núi, thềm Hang Thác, sân cửa Mỏ 1
	[26.0, 144.0, 42.0, 156.0, 4.5, 6.0],
	[-44.0, 106.0, -14.0, 130.0, 5.0, 10.0],
	[-56.0, 52.0, -34.0, 62.5, 12.5, 14.0],
	[14.0, 52.0, 34.0, 66.0, 14.4, 15.6],
	# Tầng 3: sân Hang Vách Giữa
	[-52.0, -20.0, -36.0, -8.0, 30.0, 32.0],
	# Tầng 5: Cánh Đồng Thiên Thạch + dốc lên Mỏ Dung Nham, bờ đông sông dung nham
	[-34.0, -126.0, 28.0, -100.0, 54.0, 60.0],
	[42.0, -126.0, 104.0, -58.0, 50.0, 56.5],
	# Tầng 7: Tiền Sảnh Đỉnh
	[-16.0, -152.0, 10.0, -132.0, 68.5, 70.0],
]

## Dải đá chắn lối phải giữ cao khi cắt vách nam (không nhảy / đi vòng qua cổng, tảng đá): [x0, z0, x1, z1, độ cao tối thiểu]
const SOUTH_KEEPS: Array = [
	[0.0, 68.0, 62.0, 71.0, 19.3],       # hai bên cổng Mỏ 1 (`Mine1Gate`)
	[34.5, 152.5, 37.5, 160.0, 9.8],     # phía nam tảng đá nứt Secret01
	[22.0, -132.0, 47.0, -121.5, 99.0],   # khối đá đỡ thác dung nham `ThacDungNham_KheDrop` (giữ nguyên)
]

## Sống núi nối khối đá sau cửa hang quay bắc vào sườn núi phía nam đã cắt thấp (không thì khối đá trơ như cái hộp):
## [x tim, z đầu (sau vòm), z cuối, độ cao đầu, độ cao ở z đầu + 3,5 m, dốc tiếp theo (m / m), nửa rộng đầu, nửa rộng cuối]
const SOUTH_SPURS: Array = [
	[-20.0, 9.5, 30.0, 35.4, 38.4, 0.45, 6.2, 10.5],     # cửa ra Mỏ 1 ở Cao Nguyên Giữa
]

## Đường đi phẳng ngoài trời & thềm trước cửa hang
const PATHS := [
	["Path_Hub_Base", 1, 5.5, [[0, 160], [0, 148], [-6, 138]], "trail"],
	["Path_Hub_Secret01", 2, 5.0, [[22, 150], [37.5, 150]], "paving"],
	["Path_Lower_Plateau", 6, 5.4, [[-16, 88], [-7, 86], [-4, 86]], "trail"],
	["Path_Lower_ToCreek", 6, 4.8, [[-18, 86], [-27, 83]], "trail"],
	["Path_Lower_ToppleRim", 6, 4.8, [[-39, 79], [-43, 74]], "trail"],
	["Path_Waterfall_Pocket", 6, 4.8, [[-44, 60], [-45.5, 58], [-52.0, 58]], "trail"],
	["Path_Lower_EastQuarry", 6, 5.4, [[6, 84], [14, 83], [22, 82]], "trail"],
	["Path_Mine1_Entry", 7, 5.2, [[24, 62], [24, 54.5]], "paving"],
	["Path_MidPlateau_Main", 14, 5.6, [[-20, 7.5], [-18, -3], [-4, -5], [6, -5]], "trail"],
	["Path_Mid_EastQuarry", 15, 5.4, [[30, -5], [40, -5], [60, -5]], "trail"],
	["Path_Crystal_Mouth", 17, 5.4, [[-14, -36], [-14, -40]], "trail"],
	["Path_ResCore_Exit", 25, 5.4, [[45.5, -96], [53, -96]], "paving"],
	["Path_Alpine_EastBank", 27, 5.4, [[52, -112], [44, -112]], "trail"],
	["Path_Alpine_Pocket", 27, 4.8, [[58, -112], [64.5, -112]], "trail"],
	["Path_Alpine_Meteor", 27, 5.8, [[23, -112], [12, -112], [-2, -112]], "trail"],
	["Path_MagmaMine_Entry", 29, 5.2, [[-30, -120], [-30, -125]], "paving"],
	["Path_Summit_Forecourt", 34, 6.0, [[-12, -144], [6, -144]], "paving"],
	["Path_Summit_Climax", 35, 6.2, [[16, -145], [26, -146], [39, -146]], "paving"],
	["Path_Summit_Citadel", 37, 6.6, [[62, -146], [70, -146], [70, -154]], "paving"],
]

## Đường dốc liên tục leo núi ngoài trời + Bậc đất cũ mòn
const SLOPED_PATHS := [
	# Tầng 0 (3m) -> Tầng 1 Cao Nguyên Thông Xanh (13m)
	["Slope_Base_ToLowerPlateau", 5.4, [[0.0, 138.0, 3.0], [-26.0, 118.0, 7.0], [-22.0, 102.0, 10.5], [-16.0, 92.0, 13.0]], "worn_steps"],
	# Tầng 1: Bãi Khai Đá Đông (13m) -> Sân Cửa Mỏ 1 (15m)
	["Slope_Lower_ToMine1", 3.8, [[22.0, 74.0, 13.0], [23.5, 68.0, 14.0], [24.0, 62.0, 15.0]], "worn_steps"],
	# Tầng 3: Bờ Đông Cầu Giữa (29m) -> Xưởng Đá Bàn Lề (31m)
	["Slope_Mid_ToQuarry", 5.0, [[20.0, -5.0, 29.0], [26.0, -5.0, 30.0], [31.0, -5.0, 31.0]], "worn_steps"],
	# Tầng 3 -> Cửa Hang Nhỏ Vách Giữa (31m)
	["Slope_Mid_ToPocketCliff", 4.6, [[-34.0, -6.0, 29.0], [-41.0, -10.0, 30.0], [-48.5, -14.0, 31.0]], "trail"],
	# Tầng 3 (29m) -> Sân Hang Pha Lê (35m)
	["Slope_Mid_ToCrystalMouth", 5.4, [[-18.0, -14.0, 29.0], [-27.0, -26.0, 32.0], [-16.0, -36.0, 35.0]], "worn_steps"],
	# Tầng 5: Cửa ra Lõi Cộng Hưởng (51m) -> Bờ Đông Parkour Dung Nham (55m)
	["Slope_Alpine_ToParkour", 5.4, [[54.0, -98.0, 51.0], [56.0, -105.0, 53.0], [52.0, -112.0, 55.0]], "worn_steps"],
	# Cánh Đồng Thiên Thạch (55m) -> Cửa Hang 3 Mỏ Dung Nham (59m)
	["Slope_Meteor_ToMagmaMouth", 5.4, [[-2.0, -112.0, 55.0], [-16.0, -116.0, 57.0], [-30.0, -120.0, 59.0]], "worn_steps"],
]

## Cầu thang đá kiến trúc (`desert_stair.tscn`): 4 điểm công trình chính
const STAIRS := [
	[-17.5, -44.5, -10.5, -39.5, "N", 17, 18], # Sân Hang Pha Lê (35m) -> Thềm Cửa Hang Pha Lê (37m)
	[22.0, -9.0, 27.0, -1.0, "E", 14, 15],     # Cầu Giữa -> Xưởng Đá Bàn Lề (29m -> 31m)
	[9.5, -148.0, 14.5, -140.0, "E", 34, 35],  # Tiền Sảnh Đại Cổng -> Đấu Trường Đỉnh (69m -> 71m)
	[56.0, -150.0, 62.0, -142.0, "E", 35, 37], # Cầu Khe Lò Rèn -> Nền Đại Lò Rèn (71m -> 75m)
	[17.5, 147.5, 22.0, 152.5, "E", 1, 2],     # Sân Trạm Thợ Rèn -> lối Hầm Thợ Rèn (Secret01, khu hướng dẫn Búa)
]

const CHASMS := []

## Sông Dung Nham khởi nguồn từ Đỉnh Lò Rèn đổ thác xuống sườn Đông ngọn núi
## [tên, tầng đáy, tầng bờ, rộng, tim dòng, (bán kính bo đầu dòng)]; tim dòng ghi 4 số = mặt cắt [x trái, z trái, x phải, z phải]
## (nhìn xuôi dòng) – Khe Lò Rèn loe dần thành bàu dung nham rộng bằng thác `ThacDungNham_KheDrop`, thác rộng bằng Sông Thượng.
## Sông Thượng rộng 15 m: quá tầm bay của Quạt (~13,9 m),
## chỉ sang được khi trụ bazan trồi lên (Ấn 2)
const LAVA_RIVERS := [
	["SongDungNham_KheLoRen", 30, 32, 7.8, [
		[49.4, -172.0, 41.6, -172.0], [49.4, -146.0, 41.6, -146.0], [49.2, -139.0, 41.2, -138.4], [48.0, -134.5, 38.6, -135.4],
		[45.6, -131.2, 34.8, -133.0], [43.2, -128.8, 30.8, -131.0], [42.0, -126.4, 28.0, -127.9], [41.8, -123.9, 27.2, -123.9]]],
	["SongDungNham_Thuong", 24, 27, 15.0, [[34.5, -123.6], [34.5, -120.5], [33.0, -114.0], [33.0, -97.0], [40.5, -81.5], [66.0, -79.2], [90.0, -81.5]], 0.0],
	["SongDungNham_Dong", 24, 27, 9.5, [[93.0, -128.0], [92.0, -104.0], [90.0, -83.0], [92.0, -58.0]]],
	["SongDungNham_HaLuu", 13, 15, 11.0, [[94.0, -34.0], [94.0, -6.0], [96.0, 26.0]]],
]

const LAVA_FALLS := [
	["ThacDungNham_NuiLua1", Vector2(93.0, -143.5), Vector2(93.0, -128.0), 4.6, 94.2, 54.4, 3.0, true],
	["ThacDungNham_KheDrop", Vector2(34.5, -124.0), Vector2(34.5, -122.85), 14.8, 64.4, 54.4, 1.5, false],
	["ThacDungNham_DongNam", Vector2(92.0, -58.0), Vector2(94.0, -34.0), 7.2, 54.4, 30.4, 2.4, false],
]

## Chặng Parkour Đá Bazan vượt Sông Dung Nham Thượng (Tầng 5, mặt đá ở y = 55.05m)
const LAVA_STEPPING_STONES := [
	Vector3(36.9, 54.25, -111.5),
	Vector3(33.0, 54.25, -112.6),
	Vector3(29.1, 54.25, -111.6),
]

## Công trình kiến trúc
const BUILDINGS := [
	["mountain_forge_hut", Vector3(-12.0, 3.0, 146.0), 155.0, 1.0],
	["mountain_forge_hut", Vector3(14.0, 3.0, 144.0), -145.0, 1.0],
	["mountain_mining_scaffold", Vector3(-25.0, 13.0, 92.0), 30.0, 1.0],
	["mountain_mining_scaffold", Vector3(28.0, 13.0, 86.0), -40.0, 1.0],
	["mountain_mining_scaffold", Vector3(-26.0, 29.0, -9.0), -15.0, 1.0],
	["mountain_mining_scaffold", Vector3(-23.0, 35.0, -35.0), -25.0, 1.0],
	["mountain_mining_scaffold", Vector3(48.0, 31.0, 1.0), -135.0, 1.0],
]

## Vùng làm phẳng địa hình ngoài trời
static func is_in_flat_pad(x: float, z: float) -> bool:
	var pads := [
		Vector4(0, 152, 22, 15),     # Hub Chân Núi
		Vector4(33, 150, 5.5, 2.2),    # Secret01_Approach
		Vector4(-16, 88, 15, 12),    # Arena01 Cao Nguyên Thông
		Vector4(-45.5, 58, 9, 6),    # Waterfall_Overlook
		Vector4(22, 82, 13, 10),     # Arena01B EastQuarry_Approach
		Vector4(24, 59.5, 8.5, 5.5),   # SanCuaMo1
		Vector4(-18, -2, 17, 12),    # Arena02 Cao Nguyên Giữa Núi
		Vector4(40, -5, 16, 12),     # Arena03 Xưởng Đá
		Vector4(78, -5, 8.5, 8),     # Secret02 Island
		Vector4(-44, -14, 7, 5.5),   # PocketMidCliff_Approach
		Vector4(-14, -36, 14, 8),    # Arena04 SanHangPhaLe
		Vector4(-14, -45.5, 6, 4.5), # CuaHangPhaLe_Landing
		Vector4(53, -96, 11, 8),     # AlpineExit_Terrace
		Vector4(52, -112, 8, 7),     # LavaParkour_EastBank
		Vector4(12, -112, 16, 12),   # Arena05 MeteorRidge
		Vector4(-30, -120, 10, 7),   # MagmaMine_Approach
		Vector4(-2, -144, 13, 9),    # TienSanhLoRen
		Vector4(26, -146, 14, 12.5), # Arena06 DauTruongLoRen
		Vector4(70, -154, 16, 14.5), # NenDaiLoRen & Cổng Đại Lò Rèn
	]
	for p: Vector4 in pads:
		if absf(x - p.x) <= p.z and absf(z - p.y) <= p.w:
			return true
	return false


static func approx_height_at(x: float, z: float) -> float:
	if z < -132.0:
		return 75.0 if x > 52.0 else (71.0 if x > 10.0 else (69.0 if x > -14.0 else 59.0))
	if z < -102.0:
		return 59.0 if x < -14.0 else 55.0
	if z < -80.0:
		return 51.0 if x > 10.0 else 37.0
	if z < -28.0:
		return 37.0 if x < 0.0 else 35.0
	if z < 18.0:
		return 31.0 if x > 24.0 else 29.0
	if z < 52.0:
		return 19.0
	if z < 110.0:
		return 15.0 if (x > 14.0 and z < 70.0) else 13.0
	return 3.0
