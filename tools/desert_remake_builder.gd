class_name DesertRemakeBuilder
extends RefCounted

## Dựng scene chơi thử map Sa mạc làm lại (12/2026): khu 1 Đoàn buôn lún → phố ngầm A Cổng thành → khu 2 Bãi xương → khu 3 Vách tầng → khu 4 Hầm dài → khu 5 Miệng giếng.
## Thiết kế: docs/superpowers/specs/2026-12-25-desert-remake-surface-design.md. KHÔNG đụng levels/desert/desert.tscn.
## Chạy tools/build_desert_remake.gd (File → Run, trong editor – cần renderer vì có MultiMesh). GHI ĐÈ các file OUT_*.
## Sửa bố cục: các bảng ở đầu file (AREAS, PATHS, PITS, PROPS…) rồi dựng lại.

const OUT_SCENE := "res://levels/desert/desert_remake.tscn"
const OUT_TERRAIN := "res://levels/desert/desert_remake_terrain.res"
const OUT_TERRAIN_FAR := "res://levels/desert/desert_remake_terrain_far.res"
const OUT_TERRAIN_ROOM := "res://levels/desert/desert_remake_terrain_%s.res"
const OUT_DECOR := "res://levels/desert/desert_remake_decor.scn"
const OBJ := "res://entities/objects/desert/"
const KIT := "res://assets/models/desert/remake_kit/"
const FOE := "res://entities/enemies/desert/"

# ---------------------------------------------------------------- mặt đất (x đông, z nam, mét)
const FS := 0.5
const X0 := -46.0
const X1 := 252.0
const DECOR_X1 := 216.0          # vùng rải cây đá (đổi số này là cây đá cả map xếp lại)
## Khu 2, 3 dời sang đông thành vùng riêng (26/12): khu 1 và khu 2 không nối nhau, mỗi bên một vùng bão. Đông của SEAM là phần đã dời
const DX := 64.0
const SEAM := 86.0
const Z0 := -130.0
const Z1 := 204.0
## [tên, x, z, bán kính x, bán kính z]
const AREAS := [
	["K1_XuatPhat", -16.0, 170.5, 7.0, 5.6],
	["K1", 26.0, 168.0, 12.75, 9.75],
	["K1_Bao", 63.0, 167.0, 22.0, 14.5],     # bãi trống trong bão, cuối khu 1 – ngõ cụt, không nối sang khu 2
	["K2_Bao", 108.0, 167.0, 20.0, 14.5],    # bãi trống trong bão, sau lưng khu 2 – trông như bờ bên kia của cùng cơn bão
	["K2a", 146.0, 168.0, 11.0, 10.0],
	["K2b", 177.0, 162.0, 16.0, 14.0],
	["K3a", 192.0, 137.5, 11.0, 8.5],       # chân vách
	["K3b", 190.0, 119.0, 12.5, 9.5],       # tầng 1 (+4 m)
	["K3c", 187.0, 101.5, 10.5, 8.5],       # đỉnh (+8 m): lốc đưa lên là tới ngay cầu thang đá xuống hầm dài (khu 4)
	["K5", 107.0, 83.4, 10.0, 7.6],         # khu 5 (+12 m): trụ cát cuối hầm đưa lên đây, bên phải đuôi dưới chữ C – cú nhảy đầu là nhảy ngang sang trái
	["K5_Ruong", 66.4, 63.0, 6.2, 4.8],     # khu đất khoét vào vách tây: đặt rương nhánh phụ, sang bằng hai bậc nhỏ rồi nhảy ngược lại
	["K5_Bo", 109.5, 52.6, 9.0, 6.4],       # bờ bên kia, đầu trên bên phải của chữ C: có giếng xuống khu phố ngầm
	["K6_Vao", 217.4, 61.2, 7.0, 6.0],      # khu 6: cầu thang mái đền lên đây, theo đường lát đi một đoạn rồi mới tới sân Nhân Sư
	["K6_Tuong0", 190.0, 43.0, 3.6, 3.8], ["K6_Tuong1", 201.6, 42.8, 3.8, 4.0], ["K6_Tuong2", 170.6, 34.2, 4.0, 3.2],      # đất phẳng dưới các tượng canh
	["K6_Ra", 150.4, 20.6, 6.2, 5.2],       # hết khe núi phía tây sân: khu 7 nối tiếp từ đây (chưa dựng)
]
## Bãi chữ nhật bo góc: [tên, x, z, nửa rộng x, nửa rộng z, bán kính góc]
## Khu 6: sân (mắt bão) + vành bão vây quanh. Lòng chảo phải rộng hơn khung hình lúc camera lùi xa (Nhân Sư đứng trên tường), không thì thấy vách
const BOXES := [["K6", 196.0, 18.5, 28.5, 23.5, 13.0]]
## Khu 6 (31/12): sân đánh Nhân Sư nằm trong mắt bão. Sân trống: chỉ có vòng cột đá đổ ở rìa (bị khối cát hất vào là choáng, như vách phòng tinh anh 1)
const K6 := Vector2(196.0, 28.0)
const EYE_6 := Vector2(14.2, 13.4)
const LANE_6 := 7.5
const STORM_6 := [196.0, 19.0, 78.0, 78.0, WIND]
const SPHINX_6 := Vector2(196.0, 29.6)
const CHEST_6 := Vector2(200.6, 23.2)
## đường lát dẫn từ chỗ lên khỏi hầm tới sân, và đường ra phía tây (nằm trong vành bão, hạ xong Nhân Sư bão tan mới thấy)
const ROAD_6 := [Vector2(219.4, 62.0), Vector2(215.0, 63.2), Vector2(206.0, 63.0), Vector2(194.4, 61.6), Vector2(187.0, 56.2), Vector2(189.6, 49.8), Vector2(196.0, 44.6), Vector2(196.0, 38.0)]
const ROAD_6_OUT := [Vector2(187.0, 30.0), Vector2(177.0, 29.4), Vector2(167.0, 27.0), Vector2(158.6, 23.6), Vector2(150.4, 20.6)]
const GEMS_6 := [Vector2(201.0, 62.6), Vector2(188.6, 57.8), Vector2(191.4, 48.2)]
## [x0, z0, x1, z1, nửa bề rộng]
const PATHS := [
	# khu 5: lòng vực kéo dài lên bắc quá tầm nhìn (bão từ đó đổ về) và xuống nam qua phía tây bãi đáp
	# Bờ đông của vực là vách đá liền từ bãi đáp tới bờ có giếng: không đi tắt được, phải nhảy vòng qua các cột đá (STEPS_5)
	[88.3, -22.0, 86.0, 48.0, 15.5],
	[85.6, 48.0, 84.0, 100.0, 14.2],
	# từ chỗ xuất phát uốn vào bãi đánh quái
	[-14.0, 170.0, -3.0, 166.4, 3.6],
	[-3.0, 166.4, 16.0, 168.0, 3.8],
	[36.0, 168.0, 50.0, 168.0, 6.0],
	[120.0, 168.0, 140.0, 168.0, 6.0],
	[154.0, 167.0, 166.0, 164.5, 4.5],
	[183.0, 153.0, 192.0, 139.0, 4.5],
	# mặt vách giữa các tầng rộng ~15 m
	[191.0, 135.0, 191.0, 121.0, 7.5],
	[189.0, 117.0, 186.5, 103.0, 7.5],
	[218.0, 62.6, 206.0, 63.0, 4.2],
	[206.0, 63.0, 194.4, 61.6, 4.0],
	[194.4, 61.6, 187.0, 56.2, 4.2],
	[187.0, 56.2, 189.6, 49.8, 4.2],
	[189.6, 49.8, 196.0, 44.6, 4.2],
	[196.0, 38.0, 196.0, 45.0, 4.8],
	[176.0, 29.4, 167.0, 27.0, 5.0],
	[167.0, 27.0, 158.6, 23.6, 4.4],
	[158.6, 23.6, 150.4, 20.6, 4.4],
]
## --- khu 7 (02/01/2027): đường lên Kim Tự Tháp. Ba bãi đánh lớn dần, xen chỗ nghỉ và quà:
## bãi đầu (3 quái) → bãi giữa (3, 4) → chỗ nghỉ → sân lớn (5, 6) → trụ cát tự mọc đưa lên thềm → cửa boss.
## Để riêng khỏi AREAS / PATHS: lúc rải cây đá khu 5, khu 6 phải tính như chưa có khu này (`_old7`), không thì cây đá cả hai khu xếp lại
const AREAS_7 := [["K7_Dau", 146.0, 2.0, 11.0, 8.5], ["K7_Giua", 129.0, -28.0, 12.5, 10.5], ["K7_Nghi", 138.0, -47.0, 7.2, 5.2], ["K7", 143.0, -68.0, 15.5, 12.5]]
const BOXES_7 := [["K7_Them", 143.0, -96.0, 14.5, 11.0, 4.0]]
const PATHS_7 := [[150.4, 20.6, 149.0, 6.0, 4.6], [142.6, -4.0, 137.4, -13.0, 4.0], [137.4, -13.0, 133.0, -21.0, 4.0],
	[132.6, -36.0, 137.0, -45.0, 3.8], [139.0, -49.0, 142.0, -59.0, 4.2], [141.0, -78.0, 141.0, -88.0, 8.0]]
const TIER_7 := -83.2                         # mép vách dưới chân thềm Kim Tự Tháp
const RECT_7 := Rect2(100.0, -130.0, 78.0, 162.0)      # vùng mặt đất có đổi vì khu 7
const ROAD_7 := [[Vector2(150.4, 20.6), Vector2(149.6, 12.0), Vector2(147.4, 6.0)], [Vector2(142.4, -5.0), Vector2(137.4, -13.0), Vector2(133.4, -19.6)],
	[Vector2(132.8, -36.4), Vector2(137.4, -46.0), Vector2(141.6, -57.6)], [Vector2(141.0, -86.6), Vector2(143.0, -92.0), Vector2(143.0, -102.0)]]
const PITS_7 := [["Pit_K7_Dau", 139.8, 3.0, 2.3, 1.3], ["Pit_K7_Giua", 125.0, -31.4, 2.6, 1.4], ["Pit_K7_Tay", 136.2, -69.2, 2.6, 1.4], ["Pit_K7_Dong", 151.2, -71.4, 2.5, 1.35]]
const CACTI_7 := [["XuongRong_1", 150.8, -2.0, 1.0, 20.0], ["XuongRong_2", 135.4, -30.0, 1.0, 75.0], ["XuongRong_3", 143.6, -75.4, 1.05, 40.0], ["XuongRong_4", 147.2, -59.8, 1.0, 130.0]]
const LIFT_7 := Vector2(139.0, -79.4)
const LAND_7 := Vector2(140.6, -87.4)
const PYRAMID_7 := Vector2(143.0, -102.2)      # giữa chân mặt trước
## quà, tăng dần theo chặng: [tên, loại rương, x, z, số Ngọc, quay]
const CHESTS_7 := [["Ruong_Dau", "wood", 154.0, 1.6, 4, -30.0], ["Ruong_Giua", "silver", 119.2, -25.6, 8, 40.0], ["Ruong", "gold", 133.4, -92.4, 14, 20.0]]
## bình máu ở mép bãi đánh (trụ hồi sinh đã hồi đầy máu nên chỗ nghỉ không cần)
const POTIONS_7 := [Vector2(138.6, -23.4), Vector2(155.0, -64.6)]
const GEMS_7 := [Vector2(150.0, 15.4), Vector2(148.8, 9.6), Vector2(139.9, -9.0), Vector2(135.4, -16.4), Vector2(134.8, -40.8), Vector2(140.6, -54.0), Vector2(143.0, -94.6)]
## bãi đánh: [tên, tên hiện trên màn hình, x, z, rộng, sâu vùng kích hoạt]
const ARENAS_7 := [["Arena_K7_Dau", "Bãi đầu", 146.0, 2.0, 16.0, 11.0], ["Arena_K7_Giua", "Bãi giữa", 129.0, -28.0, 19.0, 14.0], ["Arena_K7", "Sân Kim Tự Tháp", 143.0, -68.0, 26.0, 18.0]]
## quái: [bãi, đợt, loại, x, z]. Mỗi đợt đông hơn đợt trước: 3 · 3, 4 · 5, 6
const FOES_7 := [[0, 1, "desert_scarab", 146.4, 1.2], [0, 1, "desert_scarab", 143.4, -2.2], [0, 1, "desert_scarab", 148.0, -3.6],
	[1, 1, "desert_sand_viper", 127.4, -25.4], [1, 1, "desert_sand_viper", 131.4, -30.4], [1, 1, "desert_scarab", 129.2, -34.2],
	[1, 2, "desert_sand_viper", 121.4, -28.0], [1, 2, "desert_sand_viper", 136.6, -25.8], [1, 2, "desert_scarab", 129.0, -28.6], [1, 2, "desert_scarab", 131.8, -34.0],
	[2, 1, "desert_sand_viper", 133.6, -64.2], [2, 1, "desert_sand_viper", 152.8, -65.6], [2, 1, "desert_scarab", 143.0, -71.4], [2, 1, "desert_scarab", 146.4, -75.6], [2, 1, "desert_scarab", 139.8, -73.8],
	[2, 2, "desert_sand_viper", 141.0, -73.0], [2, 2, "desert_sand_viper", 132.4, -73.4], [2, 2, "desert_sand_viper", 154.4, -67.6], [2, 2, "desert_scarab", 145.6, -69.0], [2, 2, "desert_scarab", 138.0, -62.6], [2, 2, "desert_scarab", 149.8, -63.2]]
## Vách tầng khu 3: đất phía bắc đường z = … cao thêm TIER_H m (đường hơi lượn). Nhảy ~3 m nên không tới, phải nhờ lốc cát có sẵn ở chân mỗi bậc
const TIERS := [128.4, 110.4]
const TIER_H := 4.0
## Bậc thứ ba, chỉ ở khu 5 (đầu tây map): phía bắc đường z này và phía tây hoành độ TIER_W_X
const TIER_W := 107.0      # đủ xa bãi đáp khu 5 để đứng mép nam không thấy vực thấp hơn
const TIER_W_X := 150.0
const ROAD_5 := [[104.0, 84.4, 97.4, 82.8], [100.8, 52.6, 109.5, 52.6]]      # đường lát khu 5: tới chỗ lấy đà, và từ mép bờ bên kia tới giếng
const SINK := Vector2(26.0, 168.0)          # tâm chỗ sập = tâm bãi đánh khu 1
const SINK_R := Vector2(12.4, 9.6)           # phủ kín chỗ đi lại của bãi – đánh xong đứng đâu cũng bị hút
const SINK_DEPTH := 3.2
const SINK_SHAFT := 2.0                     # bán kính miệng giếng dưới đáy chỗ sập
## hố cát thường: [tên, x, z, bán kính, độ sâu]
const PITS := [
	["Pit_K2a", 149.5, 164.0, 2.4, 1.3],
	["Pit_K2b_TayNam", 169.5, 170.0, 2.5, 1.35],
	["Pit_K2b_Dong", 187.0, 165.5, 2.5, 1.35],
	["Pit_K2b_Bac", 175.5, 157.2, 2.3, 1.25],
]
## cầu thang đá xuống hầm (giữa bậc trên cùng, bậc chạy xuống phía bắc) và chân cầu thang trong phòng ngầm
const STAIRS_4 := Vector2(186.4, 102.0)
const STAIRS_6 := Vector2(219.4, 60.8)         # miệng cầu thang từ hầm mái đền lên, đầu đường vào sân Nhân Sư
const STAIRS_B := Vector2(427.0, 11.9)         # chân cầu thang giữa mép bắc mái đền (cuối hầm): nằm lọt trong khe vách
const ROOM_STAIRS := {"B1": Vector2(295.0, 98.0)}
## chỗ lốc cuối hầm đưa lên: bãi khu 5 [trồi lên, đáp]
const OUT_4 := [Vector2(108.0, 85.6), Vector2(103.6, 83.4)]
const RIM_K2 := Vector2(138.5, 168.0)        # miệng giếng lên từ phố ngầm
const LAND_K2 := Vector2(143.6, 169.2)
const WELL_5 := Vector2(111.5, 52.6)         # giếng khu 5: ở bờ bên kia vực, nhảy xuống là tới khu phố ngầm B
const WELLS := [RIM_K2, WELL_5]
## Vực bão khu 5: đáy vực (độ cao thật), mặt bão nằm dưới chân Foxy ~4 m
const GORGE_Y := 2.6
## Bậc nhảy khu 5: [x, z, cỡ, xoay hình, nhỏ?, cao hơn bờ, nghiêng về nam (độ), nghiêng về tây (độ), dáng đá]. Cao thấp lệch nhau dưới 1 m;
## vài bậc nghiêng xuôi gió như bị bão xô. Sáu bậc chính xếp thành chữ C mở về bên phải: từ bãi đáp nhảy NGANG sang trái qua bậc 1 (đuôi dưới
## chữ C) → bậc 2 → lên phía bắc → bậc 6 (đầu trên chữ C) → nhảy sang phải tới bờ bên kia. Hai bậc cuối nhỏ hơn hẳn: nhánh phụ lấy rương trong lòng chữ C,
## rẽ từ bậc 3 rồi nối lại tuyến chính ở bậc 5
const STEPS_5 := [
	[91.0, 81.6, 1.0, 0.0, false, 0.0, 2.0, 0.0, 0], [83.0, 77.2, 1.08, -20.0, false, 0.5, 6.0, 3.0, 1], [86.6, 69.0, 0.94, 15.0, false, -0.25, 1.0, 0.0, 2],
	[82.8, 60.8, 1.04, 28.0, false, 0.6, 7.0, -3.0, 0], [87.0, 52.8, 0.96, -30.0, false, 0.05, 1.5, 0.0, 2], [94.8, 49.8, 1.0, 20.0, false, 0.4, 7.0, -4.0, 1],
	[75.6, 73.6, 1.0, 0.0, true, 0.3, 5.0, 4.0, 0], [76.6, 66.6, 1.15, 170.0, true, 0.0, 4.0, 3.0, 0]]
## bệ có vải rách / dây thừng vướng ở mép (số thứ tự trong STEPS_5): 2, 4, 5 – bệ khác để trống
const DECO_5 := [1, 3, 4]
## dây thừng cũ căng từ bệ sang vách, có vải rách mắc trên dây – đều ở phía không có đường nhảy: [từ, đến, độ võng, vị trí vải, hạt giống]
const ROPES_5 := [[Vector3(88.7, 11.2, 68.6), Vector3(102.6, 13.4, 64.6), 1.5, [0.34, 0.62, 0.8], 1],
	[Vector3(80.9, 12.0, 59.8), Vector3(70.6, 13.6, 53.6), 1.3, [0.4, 0.68], 2]]
## vải rách mắc ở mép đất, dây thừng bung trên đất: [mẫu, x, z, xoay, cỡ]
const TATTERS_5 := [["tatter_snag", 99.6, 88.4, 10, 1.0],
	["rope_mess", 103.6, 79.6, 25, 1.0], ["rope_mess", 62.6, 65.0, -40, 0.85], ["rope_mess", 114.2, 55.4, 150, 0.9]]
const CHEST_5 := Vector2(64.6, 61.6)        # rương nhánh phụ: trên khu đất bên vách tây (K5_Ruong), xa mép nhảy
## Ngọc dẫn đường: [x, z, cao]
const GEMS_5 := [[91.0, 81.6, 0.7], [86.6, 69.0, 0.7], [87.0, 52.8, 0.7], [75.6, 73.6, 0.7], [111.5, 52.6, 0.1]]
## dải bão: x, z, bề ngang, dài dọc gió, hướng gió (độ, 0 = thổi về nam, âm = lệch tây)
const WIND := -24.8            # cả map một hướng gió: xuống phía tây nam
const STORM_1 := [66.0, 167.0, 38.0, 50.0, WIND]      # cuối khu 1: sâu ~38 m, đi vào được ~4 s rồi bị thổi ra
const STORM_K2 := [107.0, 167.0, 38.0, 50.0, WIND]    # sau lưng khu 2
const CHEST_2 := Vector2(195.8, 134.8)                # rương thưởng Bãi xương: ở chân vách, thẳng phía bắc Checkpoint_3, vừa đi lên là thấy. Cách vách ≥ 5 m kẻo thành bệ nhảy

# ---------------------------------------------------------------- phố ngầm A (cùng scene, đặt lệch sang đông)
const A0 := Vector2(300.0, 168.0)           # tâm phòng
const A_HALF := Vector2(11.5, 7.2)
const A_DROP := Vector2(292.0, 168.6)
const A_WELL := Vector2(305.2, 168.3)
const CHEST_A := Vector2(301.0, 165.6)       # rương đứng cạnh trụ cát, mở xong cát mới phun
const CHEST_B1 := Vector2(361.4, 104.8)
# --- khu hầm cuối B (30/12): thành phố chìm trong cát lún, đi trên mái nhà. Bốn cụm mái nối bằng ba hang ngắn (chỗ nghỉ, có điểm hồi sinh)
const B0 := Vector2(360.0, 20.0)
const B_DROP := Vector2(285.6, 21.2)        # rơi xuống mái đầu tiên
const B_OUT := Vector2(432.8, 18.6)         # trụ cát cuối khu, trên mái đền
const ROOF_Y := 2.6                         # mái cao hơn mặt cát đủ để thấy cửa sổ, cửa vòm: nhìn là ra nhà
const ROOF_HIGH := 6.9                      # nhảy từ mái thấp không tới, phải nhờ trụ cát
const B_SAND := Color(1.18, 0.82, 0.66)
## lòng hầm: mỗi khoang ghép từ vài mảng, góc vuông lẫn góc tròn, xoay lệch nhau [tâm x, tâm z, nửa rộng, nửa sâu, bo góc, xoay (độ)]
const SEAS_B := [[285.4, 20.4, 8.8, 9.4, 1.6, 8.0], [297.6, 13.6, 9.8, 9.8, 4.5, -11.0], [298.8, 27.2, 9.0, 9.6, 1.2, 7.0], [289.6, 27.6, 7.4, 8.0, 7.0, 0.0],
	[327.6, 27.0, 9.8, 12.8, 3.0, -8.0], [339.4, 21.4, 12.4, 13.0, 1.2, 6.0], [343.4, 10.6, 9.6, 9.0, 5.0, -9.0],
	[372.6, 12.4, 9.4, 11.0, 1.4, 6.0], [375.4, 25.4, 11.2, 9.8, 5.5, -6.0], [389.4, 21.2, 9.8, 11.6, 1.4, 10.0],
	[427.6, 19.6, 13.6, 13.4, 2.0, -7.0], [420.4, 25.8, 9.4, 9.2, 5.5, 12.0], [434.6, 12.6, 8.6, 8.4, 7.0, 0.0]]
## mỏm đá nhô ra từ vách [x, z, bán kính]
const SPURS_B := [Vector3(291.6, 3.4, 2.8), Vector3(280.8, 32.0, 3.2), Vector3(331.6, 6.4, 3.2), Vector3(350.2, 29.4, 2.8), Vector3(334.6, 37.6, 2.8),
	Vector3(382.4, 7.6, 3.0), Vector3(382.0, 35.4, 2.8), Vector3(400.0, 11.0, 3.0), Vector3(441.0, 24.6, 2.6), Vector3(416.4, 7.0, 3.2), Vector3(429.6, 35.0, 2.6),
	Vector3(422.6, 7.4, 3.5), Vector3(431.2, 7.6, 2.5)]
## khối đất đặc ngay sau hai vách cát tràn: vách cát là một phần của vách hầm, không phải tấm đá đứng một mình
const SOLID_B := [Rect2(327.0, -8.0, 9.4, 16.8), Rect2(377.6, -8.0, 30.0, 16.4),
	Rect2(423.6, -8.0, 6.8, 16.6)]        # khối đá sau cầu thang ở mép bắc mái đền, hai mỏm tròn trong SPURS_B ôm hai bên
## sườn đất ôm mép ngoài dòng cát cạnh hai mái cao [x, z đầu bắc, z đầu nam, nửa bề rộng]: cao hơn dòng cát ở phía trong, thoải dần ra tới chân.
## Trước đây chỗ này là một lưỡi đá mỏng cao 9 m, đứng trên mái cao nhìn xuống thành mấy tấm dựng đứng giữa khoảng đen
const FLANKS_B := [Vector4(336.9, 4.0, 12.6, 1.5), Vector4(375.7, 4.0, 12.6, 1.3)]
## ba hang uốn cong, hai đầu lệch nhau: dãy [x, z, bán kính]
const CAVES_B := [[Vector3(308.8, 23.0, 2.7), Vector3(312.6, 27.4, 3.6), Vector3(317.2, 25.4, 2.8)],
	[Vector3(354.8, 18.0, 2.9), Vector3(359.0, 22.8, 3.7), Vector3(363.8, 20.6, 2.8)],
	[Vector3(399.8, 21.4, 3.1), Vector3(404.2, 27.0, 4.6), Vector3(410.0, 24.2, 3.3)]]
## mái nhà: [tên, mẫu, tâm x, tâm z, rộng, sâu, cao, xoay (độ)]
const ROOFS_B := [
	["Mai_1", "roof_l", 285.6, 20.4, 8.0, 7.6, ROOF_Y, 5.0], ["Mai_2", "roof_l2", 296.6, 13.0, 7.8, 7.0, ROOF_Y, -7.0], ["Mai_3", "roof_m", 298.0, 25.4, 7.6, 7.2, ROOF_Y, 6.0],
	["Mai_4", "roof_l", 327.2, 24.8, 7.0, 7.4, ROOF_Y, -5.0], ["Mai_5", "roof_m", 338.4, 22.8, 6.8, 7.6, ROOF_Y, 4.0],
	["MaiCao_1", "roof_high", 343.0, 9.0, 8.4, 7.0, ROOF_HIGH, -4.0], ["MaiGo_1", "roof_crack_high", 346.8, 17.8, 4.3, 4.6, ROOF_HIGH, 8.0],
	["MaiPhu", "roof_s", 327.8, 35.2, 5.4, 4.9, ROOF_Y, 12.0],
	["Mai_6", "roof_l2", 373.4, 21.6, 6.8, 8.4, ROOF_Y, -4.0], ["MaiCao_2", "roof_high", 370.5, 8.0, 7.0, 6.0, ROOF_HIGH, 5.0],
	["Mai_7", "roof_s", 382.6, 23.0, 4.3, 4.9, ROOF_Y, 7.0], ["MaiGo_2", "roof_crack", 390.8, 20.6, 4.3, 4.9, ROOF_Y, -6.0],
	["MaiDen", "roof_temple", 427.0, 20.0, 19.0, 19.0, ROOF_Y, 3.0],
]
## vách cát tràn: [tên, mẫu vách, x, z chân vách, các dòng [x, rộng, nhô nam, chậm (s)] – x, rộng, nhô phải khớp fall_cliff_* trong bộ dựng Blender, nhịp (s), khối chắn x]
const FALLS_B := [["CatTran_1", "fall_cliff_2", 332.8, 14.9, [Vector4(0.0, 1.0, 0.0, 0.0)], 4.0, Vector2(-6.2, 5.0)],
	["CatTran_2", "fall_cliff_3", 386.7, 14.7, [Vector4(-8.1, 1.05, -1.2, 0.0), Vector4(0.0, 0.76, 0.6, 1.0), Vector4(8.1, 1.0, -0.4, 2.0)], 4.0, Vector2(-11.6, 15.0)]]
const CHESTS_B := [["RuongPhu_1", 329.2, 36.3, -20.0], ["RuongPhu_2", 371.7, 7.6, 0.0]]
## trụ cát trên tháp đá cụt giữa hai nhà: [tên, x, z, xoay (độ), chỗ đáp trên mái cao]
const LIFTS_B := [["Loc_1", 340.4, 16.0, 6.0, 341.8, 10.6], ["Loc_2", 371.6, 14.3, -5.0, 369.6, 9.6]]
const FOES_B := [["desert_scarab", 299.6, 26.6], ["desert_scarab", 343.6, 7.4], ["desert_sand_viper", 345.4, 10.0],
	["desert_scarab", 374.8, 21.4], ["desert_scarab", 373.4, 24.4]]
## hai đợt trên mái đền: [đợt, quái, x, z]
const FOES_B4 := [[1, "desert_sand_viper", 424.4, 19.6], [1, "desert_scarab", 427.8, 14.6], [1, "desert_scarab", 423.4, 26.0],
	[2, "desert_sand_viper", 431.0, 15.0], [2, "desert_scarab", 426.4, 21.6], [2, "desert_sand_viper", 433.0, 26.4]]
## các phòng ngầm: [tên, tâm, nửa cỡ, chỗ rơi, miệng gió]. B1–B3: đường ngầm ngắn của khu 4
const ROOMS := [
	["A", A0, A_HALF, A_DROP, A_WELL],
	["B1", Vector2(328.0, 88.0), Vector2(31.0, 17.0), Vector2(295.0, 99.4), Vector2(361.2, 101.0)],
	["B", B0, Vector2(84.0, 19.0), B_DROP, B_OUT],
]
## Hầm dài khu 4 (B1): các phòng và hành lang nối liền [x, z, nửa rộng x, nửa rộng z]
const BOXY := ["A"]                    # phòng một khối (còn lại là hầm nhiều phòng nối nhau – TUNNEL)
const TUNNEL := [
	[298.0, 100.0, 5.5, 4.8],        # sảnh chân cầu thang
	[308.5, 101.0, 6.5, 2.1],
	[320.0, 101.0, 7.0, 5.0],        # phòng 1: học hất quái vào cột
	[324.0, 91.0, 2.3, 6.5],
	[331.0, 80.0, 10.0, 6.5],        # phòng cột: luyện lại, ba con
	[316.0, 79.0, 6.5, 1.9],         # nhánh phụ…
	[307.5, 79.0, 4.0, 3.4],         # …ngách có rương
	[343.5, 78.0, 4.0, 2.1],
	[352.0, 78.6, 5.6, 4.8],         # phòng nghỉ: bếp lửa, bình máu, điểm hồi sinh, không quái
	[352.6, 88.0, 2.2, 7.5],
	[353.6, 101.5, 10.2, 7.4],       # phòng cuối: tinh anh, rương cạnh miệng gió
]
## Quái thường trong hầm (quạt vào cột / tường là choáng). Con đầu đứng thẳng hàng giữa lối vào và cột: quạt một nhát là trúng cột.
const FOES_B1 := [
	["desert_scarab", 319.6, 101.6], ["desert_scarab", 322.8, 99.0],
	["desert_scarab", 328.8, 79.0], ["desert_scarab", 335.6, 77.6], ["desert_sand_viper", 336.0, 82.0],
]
## Tinh anh cuối hầm (Thú đội sọ): phải quạt phản khối cát của nó cho choáng rồi mới đánh được. Sân trống, không cần vật để đập vào
const ELITE_B1 := Vector2(352.6, 101.4)
const A_SAND := Color(0.80, 0.74, 0.70)      # cát phố ngầm tối hơn mặt đất

## [scene, x, z, góc (độ), cỡ, chìm (m), nghiêng x (độ), nghiêng z (độ)] – đồ đạc có va chạm sẵn
const PROPS_1 := [
	["desert_signpost", -9.0, 166.2, 10, 1.1, 0.1, 0, -4],
	["desert_waymarker_banner", 11.4, 163.4, 20, 1.1, 0.0, 0, 3],
	# hàng cờ gãy ven đường chạy vào bão…
	["desert_waymarker_banner", 43.6, 164.2, -10, 1.1, 0.1, 0, -5],
	["desert_waymarker_banner", 53.0, 171.4, 8, 1.1, 0.35, 0, -14],
	["desert_cart_barrel", 60.4, 164.2, 100, 1.1, 0.75, 8, 18],
	["desert_waymarker_banner", 67.0, 171.6, -14, 1.1, 0.5, 0, -20],
	# …rồi chui ra ở phía khu 2
	["desert_waymarker_banner", 104.0, 164.4, 6, 1.1, 0.5, 0, -18],
	["desert_waymarker_banner", 114.0, 171.6, -12, 1.1, 0.35, 0, -12],
	["desert_waymarker_banner", 124.6, 164.2, 10, 1.1, 0.1, 0, -5],
	["ruin_pillar", 128.6, 173.0, 0, 1.0, 1.2, 0, 14],
]
## Vật cản khu 1 để Quạt đẩy quái đập vào: [tên, x, z, cỡ, góc, gò?]. Hai gò nằm đúng chỗ đánh, chìm theo cát khi bãi sập; hai cây đứng ở cửa bão.
## Go_1 nằm xuôi gió so với con quái làm mẫu (gió cả map thổi xuống tây nam)
const CACTI_1 := [["Go_1", 31.2, 170.2, 1.0, 150.0, true], ["Go_2", 20.6, 164.6, 1.0, 20.0, true],
		["XuongRong_1", 38.8, 162.6, 1.0, 200.0, false], ["XuongRong_2", 38.8, 173.6, 0.95, 60.0, false]]
const PROPS_2 := [
	["giant_ribcage", 176.4, 152.6, 3, 0.86, 0.1, 0, 0],
	["giant_skull", 165.8, 154.6, 28, 0.92, 0.2, 0, 0],
	["giant_bones_loose", 142.6, 161.4, 30, 1.0, 0.0, 0, 0],
	["giant_bones_loose", 183.4, 172.4, 115, 0.95, 0.0, 0, 0],
	["arena_horned_skull", 154.4, 173.6, 25, 1.7, 0.1, 0, 0],
	["desert_skull", 161.9, 169.3, 40, 1.1, 0.05, 0, 0],
	["ruin_pillar", 135.4, 162.8, 0, 1.0, 0.3, 0, 5],
	["ruin_pillar", 142.4, 159.6, 40, 1.0, 1.5, 0, -10],
	["ruin_pillar", 134.6, 173.2, 15, 1.0, 1.9, 9, 0],
	["desert_hieroglyph_stele", 147.0, 158.9, 0, 1.0, 0.15, 0, 0],
	["dead_tree", 155.6, 160.4, 0, 1.15, 0.05, 0, 0],
	["dead_tree", 190.4, 158.6, 70, 1.25, 0.05, 0, 0],
	
	["sandstone_boulder", 192.0, 161.0, 40, 1.1, 0.2, 0, 0],
	["sandstone_boulder", 180.4, 149.0, 10, 1.3, 0.2, 0, 0],
	["pyramid_skeleton", 181.0, 169.6, 200, 1.05, 0.0, 0, 0],
	["desert_waymarker_banner", 182.6, 147.6, 12, 1.1, 0.1, 0, 6],
]
## Khu 3 – đồ nặng để cách chân vách ≥ 5 m kẻo thành bệ nhảy lên
const PROPS_3 := [
	["desert_cart_empty", 200.0, 139.4, -30, 1.1, 0.35, 0, -8],
	["ruin_pillar", 182.6, 137.6, 0, 1.0, 0.3, 0, 5],
	["sandstone_boulder", 185.4, 143.4, 40, 0.9, 0.2, 0, 0],
	["pyramid_skeleton", 198.6, 121.4, 60, 1.05, 0.0, 0, 0],
	["ruin_pillar", 180.8, 118.0, 20, 1.0, 1.4, 0, -10],
	["ancient_watchtower", 193.8, 95.6, 0, 1.0, 0.1, 0, 0],
	["desert_extinguished_campfire", 181.0, 100.6, 0, 0.95, 0.0, 0, 0],
]
const PROPS_4 := [
	["desert_ruined_crates", 180.4, 97.4, 205, 0.95, 0.15, 4, -8],
	["pyramid_torch", 183.6, 100.6, 0, 1.0, 0.0, 0, 0],
	["pyramid_torch", 189.2, 100.6, 0, 1.0, 0.0, 0, 0],
	# khu 5: xe chở thùng gãy bánh dừng ở mép vực, hai cờ đánh dấu chỗ lấy đà và bờ bên kia, cây khô
	["desert_cart_barrel", 111.4, 79.6, 60, 1.1, 0.35, 4, 12],
	["desert_waymarker_banner", 100.1, 80.1, -8, 1.1, 0.0, 0, -4],      # chỗ lấy đà
	["desert_waymarker_banner", 102.2, 50.2, 10, 1.1, 0.0, 0, -4],      # bờ bên kia
	["dead_tree", 114.4, 85.2, 40, 1.15, 0.05, 0, 0],
]
## khu 6: sân đền tròn cũ của Nhân Sư. Điểm nhấn = cổng đền sụp ngay sau lưng nó (phía bắc, luôn trong khung hình lúc đánh); hai tượng canh lối
## vào; hàng cột vòng quanh còn bốn cây đứng (bắc cao, nam gãy thấp khỏi che Foxy), hai cây đã đổ ra ngoài. Cột chỉ là cảnh
const PROPS_6 := [
	["court_floor", 196.0, 29.6, 0, 1.0, 0.0, 0, 0],
	["court_gate", 196.0, 20.4, 0, 1.0, 0.0, 0, 0],
	["court_column_a", 184.5, 25.2, 10, 1.0, 0.0, 0, 2], ["court_column_a", 207.5, 25.2, 60, 1.0, 0.0, -2, 0],
	["court_column_b", 185.9, 36.2, 20, 1.0, 0.0, 0, 0], ["court_column_b", 206.1, 36.2, 120, 1.0, 0.0, 0, 0],
	["court_column_fallen", 183.4, 20.6, 170, 1.0, 0.1, 0, 0], ["court_column_fallen", 208.4, 30.2, -20, 1.0, 0.1, 0, 0],
	["statue_plinth", 190.6, 42.6, 8, 1.0, 0.0, 0, 0], ["pyramid_sphinx", 190.6, 42.6, 188, 0.26, -0.93, 0, 0],
	["statue_plinth", 201.4, 42.6, -8, 1.0, 0.0, 0, 0], ["pyramid_sphinx", 201.4, 42.6, 172, 0.26, -0.93, 0, 0],
	["desert_waymarker_banner", 188.6, 46.8, 8, 1.1, 0.0, 0, 4], ["desert_waymarker_banner", 200.4, 47.0, -10, 1.1, 0.0, 0, -5],
	# đường vào: cột cũ và tượng dựng ở mép bắc, phía nam chỉ có đồ thấp
	["court_column_b", 211.7, 58.3, 70, 0.92, -0.05, 0, 5], ["court_column_a", 202.6, 59.5, 30, 0.92, -0.05, 3, 0],
	["desert_waymarker_banner", 222.7, 60.4, 0, 1.1, 0.0, 0, 5], ["desert_hieroglyph_stele", 207.0, 58.4, 6, 1.0, -0.1, 0, -4],
	# đường ra: hai hàng cột dẫn tới khe núi, hai tượng canh miệng khe
	["court_column_a", 178.4, 25.2, 15, 1.0, 0.0, 0, 3], ["court_column_b", 178.8, 33.6, 80, 1.0, 0.0, 0, 0],
	["statue_plinth", 169.6, 21.6, 82, 1.0, 0.0, 0, 0], ["pyramid_sphinx", 169.6, 21.6, 82, 0.26, -0.93, 0, 0],
	["statue_plinth", 170.6, 33.8, 98, 1.0, 0.0, 0, 0], ["pyramid_sphinx", 170.6, 33.8, 98, 0.26, -0.93, 0, 0],
	["desert_waymarker_banner", 173.6, 24.6, 60, 1.15, 0.0, 0, 4], ["desert_waymarker_banner", 174.2, 33.6, 60, 1.15, 0.0, 0, -4],
	["desert_waymarker_banner", 160.6, 20.4, 60, 1.1, 0.0, 0, 5],
	["desert_anubis_statue", 210.4, 17.4, -30, 1.15, 0.5, 0, 6],
	["sandstone_boulder", 175.4, 41.0, 20, 1.1, 0.3, 0, 0], ["sandstone_boulder", 212.4, 34.6, 80, 1.0, 0.3, 0, 0],
]
## Khu 7: mặt tiền Kim Tự Tháp là điểm nhấn. Trên thềm có hai tượng canh và cờ dẫn vào cửa; quanh bãi chỉ vài món ở rìa, lòng bãi để trống cho đánh
const PROPS_7 := [
	["pyramid_front", 143.0, -102.2, 0, 1.0, 0.0, 0, 0],
	["statue_plinth", 136.6, -97.4, 0, 1.0, 0.0, 0, 0], ["pyramid_sphinx", 136.6, -97.4, 180, 0.26, -0.93, 0, 0],
	["statue_plinth", 149.4, -97.4, 0, 1.0, 0.0, 0, 0], ["pyramid_sphinx", 149.4, -97.4, 180, 0.26, -0.93, 0, 0],
	["pyramid_torch", 140.3, -99.6, 0, 1.0, 0.0, 0, 0], ["pyramid_torch", 145.7, -99.6, 0, 1.0, 0.0, 0, 0],
	["desert_waymarker_banner", 137.6, -86.8, 10, 1.1, 0.0, 0, 4], ["desert_waymarker_banner", 145.6, -87.0, -8, 1.1, 0.0, 0, -4],
	["court_column_a", 130.6, -88.6, 20, 1.0, 0.0, 0, 2], ["court_column_b", 154.6, -89.0, 70, 1.0, 0.0, 0, 0],
	# sân lớn: cột cũ ở rìa bắc, cờ hai bên lối vào
	["court_column_a", 131.6, -76.6, 30, 1.0, 0.0, 0, -3], ["court_column_b", 154.0, -76.4, 100, 1.0, 0.0, 0, 0],
	["desert_waymarker_banner", 138.2, -56.8, -20, 1.1, 0.0, 0, 5], ["desert_waymarker_banner", 146.0, -56.6, 14, 1.1, 0.0, 0, -4],
	["sandstone_boulder", 130.8, -61.0, 40, 1.0, 0.25, 0, 0],
	# bãi đầu: cờ đón ở lối vào, bộ xương bên hố
	["desert_waymarker_banner", 145.0, 11.4, -20, 1.1, 0.0, 0, 5], ["desert_waymarker_banner", 153.8, 10.6, 14, 1.1, 0.0, 0, -4],
	["pyramid_skeleton", 138.2, -1.8, 250, 1.05, 0.0, 0, 0],
	# bãi giữa: đồ trại khai quật bỏ lại, cột gãy
	["desert_ruined_crates", 119.4, -33.0, 70, 0.95, 0.1, 0, 0], ["court_column_b", 139.0, -33.2, 100, 1.0, 0.0, 0, 0],
	# chỗ nghỉ: bia cũ cạnh trụ hồi sinh
	["desert_hieroglyph_stele", 133.6, -48.6, 30, 1.0, 0.0, 0, 3],
]
## Đồ khu 1–5 đã dời / bỏ (01/01/2027, hết xuyên nhau): chỗ mới → chỗ cũ. Lúc rải cây đá vẫn né chỗ CŨ để cả map không bị xếp lại
const OLD_SPOTS := {Vector2(-9.0, 166.2): Vector2(-9.0, 164.4), Vector2(11.4, 163.4): Vector2(11.4, 162.6), Vector2(161.9, 169.3): Vector2(163.6, 171.6),
		Vector2(192.0, 161.0): Vector2(192.6, 161.0), Vector2(180.4, 149.0): Vector2(178.8, 150.0), Vector2(100.1, 80.1): Vector2(99.6, 79.7)}
const COURT_6 := Vector2(196.0, 29.6)
## bệ trên đỉnh tường bắc: Nhân Sư bay lên đây thổi sóng cát [x, cao, z]
const PERCH_6 := Vector3(196.0, 5.93, 20.05)
## hai dải cờ cũ trên mặt cổng (điểm màu của sân), dây thừng: [mesh, x, cao, z, quay, cỡ]
const TATTERS_6 := [["court_banner_l", 192.5, 5.1, 21.50, 0, 1.0], ["court_banner_l", 199.5, 5.1, 21.50, 0, 1.0], ["rope_mess", 191.8, 0.03, 35.4, 200, 1.0], ["rope_mess", 201.8, 0.03, 23.9, 30, 0.8]]
## đồ trong khu hầm cuối B (tọa độ thế giới)
const PROPS_B := [
	# mỗi khoang hai cụm ở hốc tường, đồ to nhỏ dựa vào nhau, chìm nghiêng trong cát
	["sandstone_arch", 290.6, 9.2, 14, 0.8, 1.3, 0, 6], ["ruin_pillar", 286.0, 12.4, 20, 1, 1.0, -8, 6], ["sandstone_boulder", 293.6, 7.4, 60, 1.0, 0.3, 0, 0],
	["ruined_house_a", 288.6, 33.0, 22, 1, 4.0, 4, 6], ["ruin_pillar", 293.2, 33.6, 20, 0.9, 1.2, 6, -12],
	["ruin_pillar", 320.6, 17.4, 50, 1, 1.0, 6, 8], ["sandstone_boulder", 322.6, 16.4, 15, 0.9, 0.3, 0, 0],
	["ruined_house_b", 343.6, 31.0, -14, 1, 4.0, 0, -5], ["ruin_pillar", 339.0, 32.4, 0, 1, 1.4, -5, 12], ["sandstone_boulder", 348.4, 25.8, 70, 1.0, 0.3, 0, 0],
	["ruined_house_a", 389.4, 31.0, -20, 1, 4.0, 0, 5], ["ruin_pillar", 385.2, 31.6, 70, 1, 1.0, 5, -10], ["sandstone_boulder", 366.4, 29.8, 0, 1.0, 0.3, 0, 0],
	["ruin_pillar", 414.8, 31.4, 0, 1, 1.0, 8, 6], ["sandstone_boulder", 417.4, 33.0, 40, 1.0, 0.3, 0, 0], ["sandstone_boulder", 440.6, 10.4, 40, 1.2, 0.3, 0, 0],
	# đồ bỏ lại trên mái
	["desert_pottery_group", 282.8, 22.8, 40, 0.9, 0, 0, 0], ["desert_supply_pile", 300.0, 23.2, 150, 0.85, 0, 0, 0], ["desert_pottery_group", 329.4, 22.4, 100, 0.9, 0, 0, 0],
	["desert_ruined_crates", 346.0, 7.4, 80, 0.8, 0.05, 0, 0], ["desert_waymarker_banner", 325.9, 36.6, 10, 1, 0, 0, -4], ["desert_pottery_group", 373.0, 9.8, 10, 0.9, 0, 0, 0],
	# mái đền: cột gãy ở góc, hai khối đá giữa sân để quạt quái đập vào
	["ruin_pillar", 419.2, 15.4, 0, 1, 0, 0, 0], ["ruin_pillar", 421.8, 11.8, 40, 1, 0.8, 0, 0], ["pyramid_torch", 430.5, 13.5, 0, 1.0, 0.0, 0, 0], ["ruin_pillar", 434.8, 25.0, 30, 1, 0.5, 0, 0],
	["sandstone_boulder", 422.8, 15.6, 20, 1.15, 0.25, 0, 0], ["sandstone_boulder", 429.6, 24.6, 110, 1.15, 0.25, 0, 0],
	# hang nghỉ
	["desert_ruined_crates", 314.4, 28.6, 200, 0.85, 0.1, 0, 0], ["desert_supply_pile", 408.2, 22.9, -60, 0.9, 0, 0, 0],
	["desert_extinguished_campfire", 406.2, 24.0, 0, 1, 0, 0, 0], ["desert_ruined_crates", 402.4, 29.4, 60, 0.9, 0.05, 0, 0],
]
## đồ trong hầm dài khu 4 (tọa độ thật)
const PROPS_B1 := [
	# sảnh
	["arena_wall_straight_ew", 299.6, 95.1, 0, 1.0, 1.9, 0, 0], ["pyramid_torch", 297.8, 96.8, 0, 1.0, 0.0, 0, 0],
	["ruin_pillar", 292.8, 101.6, 0, 1.0, 0.6, 0, 6], ["desert_pottery_group", 300.6, 103.4, 40, 1.0, 0.0, 0, 0],
	["pyramid_torch", 308.4, 99.5, 0, 0.9, 0.0, 0, 0],
	# phòng 1
	["arena_wall_straight_ew", 316.4, 95.9, 0, 1.0, 1.9, 0, 0], ["pyramid_torch", 319.4, 97.2, 0, 1.0, 0.0, 0, 0],
	["ruin_pillar", 317.0, 97.6, 0, 1.0, 1.4, 0, -6], ["ruin_pillar", 323.7, 102.0, 30, 1.45, 0.9, 0, 4],
	["pyramid_skeleton", 317.4, 104.8, 140, 1.0, 0.0, 0, 0],
	["pyramid_torch", 322.3, 90.6, 0, 0.9, 0.0, 0, 0],
	# phòng 2
	["arena_wall_straight_ew", 325.4, 73.3, 0, 1.0, 1.9, 0, 0], ["arena_wall_straight_ew", 331.4, 73.3, 0, 1.0, 2.4, 0, 0], ["arena_wall_broken_corner", 338.0, 73.6, 0, 1.0, 2.2, 0, 0],
	["ruin_pillar", 326.4, 80.4, 0, 1.0, 0.2, 0, 0], ["ruin_pillar", 332.6, 80.0, 20, 1.0, 0.2, 0, 0], ["ruin_pillar", 338.4, 82.8, 40, 1.0, 1.3, 0, -8],
	["pyramid_torch", 328.4, 74.9, 0, 1.0, 0.0, 0, 0], ["pyramid_torch", 335.0, 74.9, 0, 1.0, 0.0, 0, 0],
	["desert_hieroglyph_stele", 322.6, 75.4, 20, 1.0, 0.1, 0, 0], ["desert_ruined_crates", 336.6, 85.4, 205, 0.9, 0.18, 6, -10],
	# ngách phụ
	["pyramid_sarcophagus", 304.6, 78.6, 0, 0.8, 0.1, 0, 0], ["pyramid_torch", 309.0, 76.4, 0, 0.9, 0.0, 0, 0], ["pyramid_canopic_jars", 309.6, 81.6, 0, 0.9, 0.0, 0, 0],
	# phòng nghỉ (bày lại 28/12): trụ hồi sinh một mình sát vách bắc, trại gom góc đông bắc, giữa phòng trống làm lối đi.
	# Chỉ một đuốc, ở cửa ra: chỉ đường đi tiếp; mép bên kia là bộ xương báo nguy hiểm
	["torn_tent_small", 354.9, 75.5, -10, 0.95, 0.0, 0, 0], ["desert_extinguished_campfire", 354.3, 79.0, 0, 1.0, 0.0, 0, 0],
	["desert_supply_pile", 356.9, 77.4, -70, 0.95, 0.0, 0, 0],
	["pyramid_skeleton", 356.3, 81.9, 60, 1.1, 0.0, 0, 0], ["pyramid_torch", 350.4, 83.9, 0, 0.9, 0.0, 0, 0],
	# phòng cuối (28/12): vài món đơn giản sát mép, giữa sân trống cho trận tinh anh
	["pyramid_torch", 349.8, 95.6, 0, 1.0, 0.0, 0, 0], ["pyramid_torch", 355.4, 95.6, 0, 1.0, 0.0, 0, 0],
	["ruin_pillar", 345.4, 97.2, 0, 1.0, 1.3, 0, 6], ["sandstone_boulder", 344.0, 103.6, 20, 0.75, 0.35, 0, 0],
	["desert_pottery_group", 359.6, 95.9, 40, 1.05, 0.0, 0, 0], ["sandstone_boulder", 363.4, 97.2, 80, 0.7, 0.3, 0, 0],
]
## tọa độ lệch so với tâm phòng A
const PROPS_A := [
	["desert_gate_tower", 0.2, -6.9, 0, 1.05, 0.2, 0, 0],
	["arena_wall_straight_ew", -5.4, -7.1, 0, 1.0, 0.4, 0, 0],
	["arena_wall_broken_corner", -9.2, -7.0, 0, 1.0, 1.1, 0, 0],
	["arena_wall_straight_ew", 5.8, -7.1, 0, 1.0, 0.4, 0, 0],
	["arena_wall_straight_ew", 8.5, -7.1, 0, 1.0, 1.3, 0, 0],
	["pyramid_torch", -4.4, -5.6, 0, 1.0, 0.0, 0, 0],
	["pyramid_torch", 8.6, -5.6, 0, 1.0, 0.0, 0, 0],
	["pyramid_torch", 11.0, -4.0, 0, 1.0, 0.0, 0, 0],
	["desert_anubis_statue", 11.6, -2.4, -90, 1.1, 0.0, 0, 0],
	["ruin_pillar", -11.0, -2.4, 0, 1.05, 0.0, 0, 0],
	["ruin_pillar", -10.6, 4.0, 30, 1.05, 1.7, 0, 9],
	["ruin_pillar", 3.4, -4.4, 0, 1.0, 2.2, 0, 0],
	["desert_ruin_relief", 9.0, 6.0, 180, 1.0, 0.25, 0, 0],
	["desert_pottery_group", -2.6, -5.3, 40, 1.1, 0.0, 0, 0],
	["desert_ruined_crates", -5.6, 1.9, 205, 1.0, 0.18, 6, -10],
	["pyramid_skeleton", -4.6, 4.9, 140, 1.0, 0.0, 0, 0],
	["sandstone_boulder", -11.4, 0.6, 20, 0.9, 0.4, 0, 0],
	["sandstone_boulder", 11.2, 4.8, 80, 0.8, 0.4, 0, 0],
]
## [đợt, script, x, z]
const FOES_1 := [
	[1, "desert_scarab", 32.7, 166.6],          # con đầu: trồi một mình sát Go_2 (chỗ thật do SandStormAmbush đặt); hai con kia trồi cùng lúc, đứng hai bên Go_1
	[1, "desert_scarab", 24.6, 164.0], [1, "desert_scarab", 25.4, 173.4],
	[2, "desert_sand_viper", 18.6, 170.0], [2, "desert_sand_viper", 30.4, 163.2],
]
const FOES_2 := [
	["desert_scarab", 176.4, 163.4], ["desert_scarab", 181.4, 161.0], ["desert_scarab", 177.6, 168.4],
	["desert_sand_viper", 182.4, 158.4], ["desert_sand_viper", 182.0, 170.6],
]

## Lốc cát mỗi bậc: [x, z chân lốc, x, z chỗ đáp ở bậc trên]
const VORTEX_3 := [
	[185.6, 131.6, 186.6, 125.4],
	[193.6, 113.6, 189.8, 106.8],
]

var _root: Node3D
var _t: ForestTerrainData                       # đủ cả khung chữ nhật, chỉ dùng lúc dựng; bản lưu vào màn đã bỏ phần không lên hình
var _keep := PackedByteArray()                  # 1 = đỉnh `_t` có thể lên hình (`_find_seen`)
var _old7 := false                               # true = tính mặt đất như lúc chưa có khu 7
var _rooms := {}           # tên phòng → ForestTerrainData
var _noise := FastNoiseLite.new()
var _fine := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


func build() -> Error:
	_noise.seed = 21
	_noise.frequency = 0.06
	_noise.fractal_octaves = 2
	_fine.seed = 4
	_fine.frequency = 0.016
	_rng.seed = 2512
	_root = Node3D.new()
	_root.name = "DesertRemake"
	_root.set_script(load("res://scripts/level.gd"))
	_build_ground()
	_build_rooms()
	_build_environment()
	_build_bounds()
	_build_props()
	_build_player_ui()
	_build_gameplay()
	_build_debug_start()
	_build_decor()
	_root.set("player", _root.get_node("Player"))
	_root.set("spawn_point", _root.get_node("SpawnPoint"))
	_root.set("complete_message", "")
	_root.set("save_progress", false)        # đang dựng / thử map: không lưu tiến trình. Xong map thì bỏ dòng này + node FreshStart
	_root.set("bounds_min_y", -40.0)
	var ps := PackedScene.new()
	var e := ps.pack(_root)
	if e == OK:
		e = ResourceSaver.save(ps, OUT_SCENE)
	_root.free()
	return e


# ================================================================ hình dạng mặt đất
static func _sd_ellipse(p: Vector2, c: Vector2, r: Vector2) -> float:
	var q := (p - c) / r
	var k0 := q.length()
	if k0 < 0.001:
		return -minf(r.x, r.y)      # đúng tâm: công thức dưới cho 0 → mọc một cột tường vô hình giữa bãi
	var k1 := (q / r).length()
	return k0 * (k0 - 1.0) / maxf(k1, 0.0001)


static func _sd_seg(p: Vector2, a: Vector2, b: Vector2, r: float) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t) - r


## Khoảng cách tới rìa vùng chơi (âm = bên trong), rìa gồ ghề tự nhiên
func edge(p: Vector2, rough := true) -> float:
	var d := INF
	for a in AREAS:
		d = _smin(d, _sd_ellipse(p, Vector2(a[1], a[2]), Vector2(a[3], a[4])), 2.5)
	for b in BOXES:
		var o := (p - Vector2(b[1], b[2])).abs() - Vector2(b[3], b[4]) + Vector2.ONE * float(b[5])
		d = _smin(d, Vector2(maxf(o.x, 0.0), maxf(o.y, 0.0)).length() + minf(maxf(o.x, o.y), 0.0) - float(b[5]), 2.5)
	for s in PATHS:
		d = _smin(d, _sd_seg(p, Vector2(s[0], s[1]), Vector2(s[2], s[3]), s[4]), 2.5)
	if not _old7 and RECT_7.grow(20.0).has_point(p):
		d = _smin(d, edge7(p), 2.5)
	var q := _local(p)
	return d + (_noise.get_noise_2d(q.x, q.y) * 1.7 if rough else 0.0)


## Khoảng cách tới rìa riêng của khu 7
static func edge7(p: Vector2) -> float:
	var d := INF
	for a in AREAS_7:
		d = _smin(d, _sd_ellipse(p, Vector2(a[1], a[2]), Vector2(a[3], a[4])), 2.5)
	for b in BOXES_7:
		var o := (p - Vector2(b[1], b[2])).abs() - Vector2(b[3], b[4]) + Vector2.ONE * float(b[5])
		d = _smin(d, Vector2(maxf(o.x, 0.0), maxf(o.y, 0.0)).length() + minf(maxf(o.x, o.y), 0.0) - float(b[5]), 2.5)
	for s in PATHS_7:
		d = _smin(d, _sd_seg(p, Vector2(s[0], s[1]), Vector2(s[2], s[3]), s[4]), 2.5)
	return d


## Mép vách dưới thềm Kim Tự Tháp tại hoành độ x
func tier7_line(x: float) -> float:
	return TIER_7 + _noise.get_noise_2d(x * 1.4, 720.0) * 1.2


## Tọa độ dùng để lấy nhiễu: phần đã dời sang đông vẫn giữ đúng hình dạng lúc chưa dời
static func _local(p: Vector2) -> Vector2:
	return p - Vector2(DX, 0.0) if p.x > SEAM or p.y < 124.0 else p        # đường nối nằm ở chỗ không bao giờ lên hình


static func _smin(a: float, b: float, k: float) -> float:
	if a == INF:
		return b
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25


## Gờ phía nam: cao gần bằng cú nhảy (~3 m) để nhìn là biết không ra được; dốc ~58°, xấp xỉ tia nhìn của camera (51°) nên gần như không che Foxy
const SOUTH_RIM := 2.5
const SOUTH_RIM_W := 2.2

## Rìa phía bắc là vách đá cao, hai bên thấp dần, phía nam là gờ đá vừa phải (camera nhìn từ phía nam)
func height(p: Vector2) -> float:
	var d := edge(p)
	var q := _local(p)
	var y := 0.10 * _noise.get_noise_2d(q.x * 1.6 + 90.0, q.y * 1.6) * smoothstep(-0.5, -4.0, d)
	var n := Vector2.ZERO
	if d > 0.0:
		var e := 2.0
		n = Vector2(edge(p + Vector2(e, 0), false) - edge(p - Vector2(e, 0), false), edge(p + Vector2(0, e), false) - edge(p - Vector2(0, e), false)).normalized()
		var north := smoothstep(0.35, -0.65, n.y)          # n.y < 0: rìa nằm phía bắc
		north = lerpf(north, 0.45, smoothstep(6.0, 20.0, d))
		var h := lerpf(SOUTH_RIM, 6.4, north) + lerpf(0.5, 1.1, north) * _noise.get_noise_2d(q.x * 0.8, q.y * 0.8 + 50.0)
		var foot := 0.55 * smoothstep(0.0, 1.0, d)
		y = foot + (h - foot) * smoothstep(0.45, lerpf(SOUTH_RIM_W, 1.3, smoothstep(0.0, 0.35, north)), d)
		var dune := 1.0 + _fine.get_noise_2d(q.x, q.y) * 1.6
		var far := maxf(d - 2.5, 0.0)
		# xa dần: đồi cát – bắc lên cao, nam thoai thoải xuống
		y += lerpf(-0.07, 0.10, north) * minf(far, 16.0) * dune + 0.75 * _fine.get_noise_2d(q.x * 2.2, q.y * 2.2) * smoothstep(0.0, 6.0, far)
	else:
		y += 0.42 * smoothstep(-2.4, 0.0, d)               # chân vách thoải lên
	# khu 5: gờ đá giữa bãi đáp và bờ có giếng thoải dần về phía bờ – dựng đứng thì đổ một mảng bóng đen trông như hố
	if d > 0.0 and p.y > 56.0 and p.y < 108.0 and p.x > 92.0 and p.x < 136.0:
		y = lerpf(y, minf(y, lerpf(2.25, 4.4, smoothstep(65.0, 77.0, p.y) * smoothstep(92.0, 86.0, p.y)) + 0.35 * _fine.get_noise_2d(q.x * 2.0, q.y * 2.0)), smoothstep(136.0, 124.0, p.x))
	# khu đất đặt rương: vách tây và nam thấp lại cho nắng chiếu tới (nắng từ tây nam)
	if d > 0.0 and p.x < 73.0 and p.x > 44.0 and p.y > 56.0 and p.y < 86.0:
		y = lerpf(y, minf(y, lerpf(1.3, 2.25, smoothstep(65.0, 69.0, p.y)) + 0.35 * _fine.get_noise_2d(q.x * 2.0, q.y * 2.0)), smoothstep(57.0, 61.0, p.y) * smoothstep(86.0, 76.0, p.y) * smoothstep(44.0, 52.0, p.x))
	# khu 7: gờ phía tây thoải hơn góc nắng (38°), không thì cả sườn là một mảng bóng đen trông như hố
	if not _old7 and d > 0.0 and p.x > 104.0 and p.x < 156.0 and p.y < 29.0 and p.y > -106.0:
		var soft := smoothstep(0.12, 0.5, -n.x) * smoothstep(-0.8, -0.45, n.y) * smoothstep(29.0, 25.0, p.y) * smoothstep(-106.0, -102.0, p.y) * smoothstep(104.0, 110.0, p.x)
		y = lerpf(y, minf(y, 0.35 + minf(0.60 * d, 2.6) + 0.25 * _fine.get_noise_2d(q.x * 2.0, q.y * 2.0)), soft)
		# vách bắc của bãi này đổ bóng sang lối đi của bãi kế (nắng từ tây nam) thì hạ xuống cho bóng vừa dứt ở mép lối
		if n.y < 0.5 and d < 14.0:
			var cap := INF
			for t7 in [2.0, 4.0, 6.0, 8.0, 10.0, 12.0]:
				cap = minf(cap, 0.5 + 0.62 * t7 + 1.3 * maxf(edge(p + Vector2(0.57, -0.82) * t7, false), 0.0))
			y = lerpf(y, minf(y, cap), smoothstep(0.5, 0.2, n.y))
		# khe giữa bãi giữa và chỗ nghỉ
		y = lerpf(y, minf(y, 2.9 + 0.3 * _fine.get_noise_2d(q.x * 2.0, q.y * 2.0)), smoothstep(10.0, 7.0, p.distance_to(Vector2(145.0, -38.0))))
	# khe đất giữa Bãi xương và chân vách khu 3: cũng hạ gờ cho hết mảng bóng đen
	if d > 0.0:
		y = lerpf(y, minf(y, 3.3), smoothstep(9.0, 6.0, absf(p.x - 197.0)) * smoothstep(8.0, 5.5, absf(p.y - 150.0)))
	return y


## Cách mép mắt bão khu 6 bao nhiêu mét (âm = trong sân / lối vào) – cùng công thức `SandStormZone.eye_out`
static func eye6(p: Vector2, with_lane := true) -> float:
	var q := p - K6
	var d := ((q / EYE_6).length() - 1.0) * minf(EYE_6.x, EYE_6.y)
	return minf(d, absf(q.x) - LANE_6) if with_lane and q.y > 0.0 else d


## Mép vách tầng `i` tại hoành độ x
func tier_line(i: int, x: float) -> float:
	return TIERS[i] + _noise.get_noise_2d(_local(Vector2(x, 0.0)).x * 1.4, 300.0 + i * 70.0) * 1.7


## Đất được nâng thêm bao nhiêu (0 / 4 / 8 m)
func tier(p: Vector2) -> float:
	var y := 0.0
	for i in TIERS.size():
		var l := tier_line(i, p.x)
		y += TIER_H * smoothstep(l + 0.35, l - 0.35, p.y)
	y += TIER_H * smoothstep(tier_w(p.x) + 0.35, tier_w(p.x) - 0.35, p.y) * smoothstep(TIER_W_X + 1.5, TIER_W_X - 1.5, p.x)
	# khu 6 nằm ở mức 0, khe núi ra phía tây cũng vậy; phần đất cao của khu 3, khu 5 lùi ra xa cho khỏi đổ bóng đen lên đường
	var x6 := lerpf(134.0, 124.0, smoothstep(46.0, 40.0, p.y))
	if not _old7:
		x6 = lerpf(x6, 112.0, smoothstep(26.0, 14.0, p.y))      # cạnh bãi khu 7 cũng lùi ra
		x6 = lerpf(x6, 58.0, smoothstep(8.0, -4.0, p.y))       # bậc đất cao 12 m ở phía tây (không ai tới) đổ bóng đen tới tận bãi giữa: bỏ
	y *= 1.0 - smoothstep(x6, x6 + 5.0, p.x) * smoothstep(85.0, 81.0, p.y)
	if not _old7 and p.y < 0.0:                                # thềm Kim Tự Tháp
		y = maxf(y, TIER_H * smoothstep(tier7_line(p.x) + 0.35, tier7_line(p.x) - 0.35, p.y) * smoothstep(178.0, 172.0, p.x))
	return y


func tier_w(x: float) -> float:
	return TIER_W + _noise.get_noise_2d(x * 1.4, 510.0) * 1.5


static func pit_y(r: float, radius: float, depth: float) -> float:
	# phễu dốc thẳng – cùng công thức `cone` trong desert_sand_pit.gdshader
	var c := clampf(1.0 - pow(r / radius, 1.25), 0.0, 1.0)
	return -depth * c * c / (c + 0.07) * 1.07


## Vực bão khu 5: 0 = đất thường, 1 = đáy vực. Bờ đáp và bờ bên kia giữ nguyên, còn lại trong khoảng trống là vách dựng xuống đáy
func gorge(p: Vector2) -> float:
	if p.y > 112.0 or p.x < 60.0 or p.x > 140.0 or edge(p) > 0.75:
		return 0.0
	# chỉ khoét trong lòng vực: quanh phía đất liền của hai bờ, mép bờ và rìa vùng chơi gồ ghề lệch nhau – khoét cả đó thì thành khe hẹp sâu
	var bed := INF
	for i in 2:
		var s: Array = PATHS[i]
		bed = minf(bed, _sd_seg(p, Vector2(s[0], s[1]), Vector2(s[2], s[3]), s[4]))
	var q := _local(p)
	if bed + _noise.get_noise_2d(q.x, q.y) * 1.7 > 0.75:
		return 0.0
	var land := INF
	for a in AREAS:
		if String(a[0]).begins_with("K5"):
			land = minf(land, _sd_ellipse(p, Vector2(a[1], a[2]), Vector2(a[3], a[4])))
	return smoothstep(-0.35, 0.35, land + _noise.get_noise_2d(p.x * 2.0, p.y * 2.0) * 1.3)


func n5(p: Vector2) -> float:
	return _fine.get_noise_2d(p.x * 2.0, p.y * 2.0)


## Độ cao mặt đất tại một điểm (cộng đủ tầng, hố, miệng giếng, vực)
func _surface(p: Vector2, mounds: Array) -> float:
	var d := edge(p)
	var y := height(p)
	# cát dồn quanh chân đồ vật nặng
	for m in mounds:
		var q: float = p.distance_to(m[0]) / m[1]
		if q < 1.0:
			y += m[2] * (1.0 - q * q) * (1.0 - q * q)
	if p.x > 160.0 and p.y < 66.0:
		y = lerpf(0.0, y, maxf(smoothstep(0.0, 3.0, eye6(p, false)), smoothstep(-0.8, 0.4, d)))      # sân Nhân Sư phẳng hẳn
	# bãi lún khu 1: phẳng tuyệt đối quanh mép tấm cát, bên dưới khoét phễu + lòng giếng
	var rho := ((p - SINK) / SINK_R).length()
	if rho < 1.45:
		y = lerpf(0.0, y, maxf(smoothstep(1.14, 1.45, rho), smoothstep(-0.6, 0.5, d)))      # bờ bãi (vách, gờ) giữ nguyên
	if rho < SandSinkArena.LID:
		# bám ngay dưới tấm cát (cùng công thức `bowl`), khít dần lại ở mép để không hở khe
		var bowl := 1.0 - smoothstep(0.0, 1.0, rho / SandSinkArena.LID)
		var pit := -SINK_DEPTH * (bowl * 0.55 + bowl * bowl * 0.45) - 0.25 * (1.0 - smoothstep(0.86, 1.04, rho))
		y = lerpf(pit, y, smoothstep(-0.6, 0.5, d))
		if p.distance_to(SINK) < SINK_SHAFT + 0.55:
			y = -14.0
	for pit in PITS + ([] if _old7 else PITS_7):
		var r := p.distance_to(Vector2(pit[1], pit[2]))
		if r < pit[3] * 1.9:
			y = lerpf(0.0, y, smoothstep(pit[3] * 1.15, pit[3] * 1.9, r)) + pit_y(r, pit[3], pit[4]) - (0.2 if r < pit[3] - 0.3 else 0.0)      # chỗ hạ phải nằm gọn dưới tấm cát, không thì hở khe ở mép
	# cầu thang đá: nền phẳng quanh miệng, lòng thang khoét sâu (thành đá che mép khoét)
	for w: Vector2 in [STAIRS_4, STAIRS_6]:
		var sx := absf(p.x - w.x)
		var sz := w.y - p.y
		if sx < 3.6 and sz > -3.2 and sz < 5.8:
			y = lerpf(0.0, y, maxf(smoothstep(2.4, 3.6, sx), smoothstep(-1.8, -3.2, sz)))
			if sx < 1.75 and sz > 0.2:
				y = -3.4
	var rim_d := INF
	for w: Vector2 in WELLS:
		rim_d = minf(rim_d, p.distance_to(w))
	if rim_d < 5.0:
		y = lerpf(0.0, y, smoothstep(3.6, 5.0, rim_d))
		if rim_d < 2.45:
			y = -14.0 - tier(p)
	if not _old7 and p.y < PYRAMID_7.y - 0.6:                  # dưới chân Kim Tự Tháp: san phẳng cho đất khỏi đội lên qua bậc đá
		y = lerpf(0.0, y, smoothstep(20.0, 22.5, absf(p.x - PYRAMID_7.x)))
	return lerpf(y + tier(p), GORGE_Y + 0.5 * n5(p), gorge(p))


## Một hàng đỉnh địa hình: [độ cao, lớp nền]. Chạy trong nhiều luồng nên chỉ đọc, không ghi biến chung
func _ground_row(j: int, mounds: Array) -> Array:
	var hs := PackedFloat32Array()
	var sp := PackedByteArray()
	hs.resize(_t.width)
	sp.resize(_t.width * 3)
	for i in _t.width:
		var p := Vector2(X0 + i * FS, Z0 + j * FS)
		var d := edge(p)
		var k := i
		var rho := ((p - SINK) / SINK_R).length()
		var rim_d := INF
		for w: Vector2 in WELLS:
			rim_d = minf(rim_d, p.distance_to(w))
		hs[k] = _surface(p, mounds)
		# lớp nền: đất nứt ở lõi khu 2 + dọc đường, gạch lát lộ lác đác quanh miệng giếng và đường chính
		var n := _noise.get_noise_2d(_local(p).x * 1.3 + 7.0, p.y * 1.3)
		var dirt := 0.0
		for a in AREAS + AREAS_7:
			if not (String(a[0]).begins_with("K1") or String(a[0]).begins_with("K5")):
				dirt = maxf(dirt, smoothstep(-1.0, -7.0, _sd_ellipse(p, Vector2(a[1], a[2]), Vector2(a[3], a[4]))) * (0.42 + 0.75 * n))
		var pave := 0.0
		pave = maxf(pave, smoothstep(5.6, 3.2, rim_d))
		pave = maxf(pave, smoothstep(2.1, 0.8, _sd_seg(p, RIM_K2, Vector2(154, 167.4), 0.0) + 1.6 * n) * 0.85)
		pave = maxf(pave, smoothstep(2.1, 0.8, _sd_seg(p, Vector2(154, 167.4), Vector2(167, 164.4), 0.0) + 1.6 * n) * 0.85)
		pave = maxf(pave, smoothstep(2.1, 0.7, _sd_seg(p, Vector2(183, 154), Vector2(191.6, 138.4), 0.0) + 1.6 * n) * 0.85)
		pave = maxf(pave, smoothstep(2.1, 0.7, _sd_seg(p, Vector2(191, 125.5), Vector2(188.6, 119.6), 0.0) + 1.6 * n) * 0.85)
		pave = maxf(pave, smoothstep(2.1, 0.7, _sd_seg(p, Vector2(189.8, 106.8), Vector2(186.8, 104.4), 0.0) + 1.6 * n) * 0.85)
		pave = maxf(pave, smoothstep(4.4, 2.4, Vector2(p.x - STAIRS_4.x, (p.y - STAIRS_4.y - 0.8) * 1.3).length() + 1.4 * n) * 0.85)      # gạch lát quanh miệng cầu thang
		for q in ROAD_5:
			pave = maxf(pave, smoothstep(2.0, 0.7, _sd_seg(p, Vector2(q[0], q[1]), Vector2(q[2], q[3]), 0.0) + 1.6 * n) * 0.85)
		pave = maxf(pave, smoothstep(2.0, 0.7, _sd_seg(p, Vector2(11.5, 167.6), Vector2(74, 168), 0.0) + 1.8 * n) * 0.8)
		pave = maxf(pave, smoothstep(2.0, 0.7, _sd_seg(p, Vector2(96, 168), Vector2(136, 168), 0.0) + 1.8 * n) * 0.8)
		pave = maxf(pave, smoothstep(1.9, 0.7, _sd_seg(p, Vector2(-13, 169.8), Vector2(-3, 166.4), 0.0) + 1.7 * n) * 0.8)
		pave = maxf(pave, smoothstep(1.9, 0.7, _sd_seg(p, Vector2(-3, 166.4), Vector2(11.5, 167.6), 0.0) + 1.7 * n) * 0.8)
		if p.x > 160.0 and p.y < 66.0:              # sân cổ: đá lát còn sót từng mảng, dày ở giữa; đường lát từ chỗ đáp vào sân
			var rc := p.distance_to(COURT_6)          # lát kín tới viền đá, cát chỉ lấn vài mảng gần rìa
			pave = maxf(pave, smoothstep(10.1, 9.6, rc) * (1.0 - smoothstep(0.20, 0.46, n) * smoothstep(5.0, 8.6, rc)) * 0.9)
		if p.x > 140.0 and p.y < 72.0:
			for road: Array in [ROAD_6, ROAD_6_OUT]:
				for q in road.size() - 1:
					pave = maxf(pave, smoothstep(2.5, 1.0, _sd_seg(p, road[q], road[q + 1], 0.0) + 1.6 * n) * 0.85)
		if p.x > 120.0 and p.x < 168.0 and p.y < 26.0:
			for road: Array in ROAD_7:
				for q in road.size() - 1:
					pave = maxf(pave, smoothstep(2.6, 1.1, _sd_seg(p, road[q], road[q + 1], 0.0) + 1.6 * n) * 0.85)
			pave = maxf(pave, smoothstep(PYRAMID_7.y + 6.8, PYRAMID_7.y + 5.2, p.y + 1.2 * n) * smoothstep(7.6, 6.0, absf(p.x - PYRAMID_7.x) + 1.4 * n) * 0.88)      # sân nhỏ trước cửa
		pave *= smoothstep(1.12, 1.42, rho + 0.25 * n)      # bãi sập khu 1: toàn cát, đường lát dừng ở mép bãi
		for pit in PITS + PITS_7:
			var r := p.distance_to(Vector2(pit[1], pit[2]))
			var clear := smoothstep(pit[3] * 1.2, pit[3] * 2.0, r)
			pave *= clear
			dirt *= clear
		pave *= 1.0 - gorge(p)
		if d > 0.4:
			pave = 0.0
			dirt = 0.0
		sp[k * 3] = int(clampf(dirt, 0.0, 1.0) * 255.0)
		sp[k * 3 + 1] = int(clampf(pave, 0.0, 1.0) * 255.0)
		sp[k * 3 + 2] = int(255.0 * smoothstep(-0.9, 0.75, d))      # đất ngoài lối đi: sẫm (wet_sand_tint) để lối đi tự nổi
	return [hs, sp]


## Gọi `f(hàng)` cho mọi hàng trên các luồng, trả về kết quả theo thứ tự
static func _rows(n: int, f: Callable) -> Array:
	var out := []
	out.resize(n)
	var lock := Mutex.new()
	var work := func(j: int) -> void:
		var got: Variant = f.call(j)
		lock.lock()
		out[j] = got
		lock.unlock()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(work, n, -1, true))
	return out


## Khu 7: chỗ trũng nằm trong bóng của vách (nắng từ tây nam) trông như hố đen → đắp đất nghiêng theo tia nắng cho hết bóng; lối đi giữ nguyên
func _fill_shade7() -> void:
	var was := _t.heights.duplicate()
	var sun := Vector2(-0.57, 0.82)          # hướng về phía mặt trời
	for j in range(int((-80.0 - Z0) / FS), int((28.0 - Z0) / FS)):
		for i in range(int((106.0 - X0) / FS), int((158.0 - X0) / FS)):
			var p := Vector2(X0 + i * FS, Z0 + j * FS)
			var d := edge(p)
			if d < 0.8:
				continue
			var k := _t.index(i, j)
			var top := was[k]
			for n in range(1, 25):
				var q := p + sun * float(n)
				var a := clampi(roundi((q.x - X0) / FS), 0, _t.width - 1)
				var b := clampi(roundi((q.y - Z0) / FS), 0, _t.depth - 1)
				top = maxf(top, was[_t.index(a, b)] - 0.70 * n)
			_t.heights[k] = lerpf(was[k], top, smoothstep(0.8, 2.6, d))


func _build_ground() -> void:
	_t = ForestTerrainData.new()
	_t.origin = Vector2(X0, Z0)
	_t.spacing = FS
	_t.width = int((X1 - X0) / FS) + 1
	_t.depth = int((Z1 - Z0) / FS) + 1
	_t.heights.resize(_t.width * _t.depth)
	_t.splat.resize(_t.width * _t.depth * 3)
	var mounds := _mounds()
	_old_ground(mounds)
	_t.heights.clear()
	_t.splat.clear()
	for row: Array in _rows(_t.depth, func(j: int) -> Array: return _ground_row(j, mounds)):
		_t.heights.append_array(row[0])
		_t.splat.append_array(row[1])
	_fill_shade7()
	_find_seen()
	var cut := _t.duplicate() as ForestTerrainData
	cut.heights = _t.heights.duplicate()       # duplicate() của Resource vẫn dùng chung mảng
	var gone := 0
	for k in _keep.size():
		if _keep[k] == 0:
			cut.heights[k] = NAN
			gone += 1
	print("  địa hình không lên hình đã bỏ: %d / %d đỉnh (%.0f%%)" % [gone, _keep.size(), 100.0 * gone / _keep.size()])
	var mat: Material = load("res://assets/materials/desert_remake_terrain_material.tres")
	_add_terrain("Terrain", cut, OUT_TERRAIN, mat)
	_build_backdrop(mat)


# ---------------------------------------------------------------- bỏ địa hình không bao giờ lên hình (28/12)
## Foxy vào sâu nhất trong hai cơn bão khu 1, 2 chỉ tới đây rồi bị thổi về (đo ở tests t_storm: 72,2 / 104,1) – sau đó không ai tới được
const SUN_PITCH := -38.0
const VIEW_7 := 1.45            # thềm Kim Tự Tháp: camera lùi bấy nhiêu lần
const SUN_YAW := -35.0
const STORM_REACH := {"K1": 76.0, "K2": 100.0}
const VISIBILITY := preload("res://tools/mountain_visibility.gd")


func _reachable(p: Vector2) -> bool:
	if p.x < 150.0 and p.y < 124.0 and gorge(p) > 0.5:
		return p.y > 37.0 and p.y < 96.0        # trên vực: chỉ tính chỗ còn nhảy / bị thổi văng tới được
	return p.y < 124.0 or p.x < STORM_REACH["K1"] or p.x > STORM_REACH["K2"]


## Đánh dấu phần địa hình camera có thể thấy từ mọi chỗ Foxy đứng / nhảy tới, cộng phần đổ bóng vào khung hình
func _find_seen() -> void:
	var near := {}          # camera thường
	var mid := {}           # chỗ camera có lùi xa một chút: bãi sập khu 1, bài học hố cát khu 2
	var door := {}          # thềm Kim Tự Tháp: camera lùi xa cho thấy cả mặt tiền
	var wide := {}          # vừa vọt khỏi miệng giếng khu 2
	for j in range(0, _t.depth, 2):
		for i in range(0, _t.width, 2):
			var p := Vector2(X0 + i * FS, Z0 + j * FS)
			if edge(p) > 0.55 or not _reachable(p):
				continue
			var b := Vector2i(floori(p.x), floori(p.y))
			var y := clampf(_t.heights[_t.index(i, j)], tier(p) - 1.0, tier(p) + 0.5)
			var sets := [near]
			if p.distance_to(LAND_K2) < 7.0:
				sets.append(wide)
			if p.distance_to(LAND_K2) < 16.0 or p.distance_to(SINK) < 16.0:
				sets.append(mid)
			if p.y < TIER_7 - 1.0 and RECT_7.has_point(p):
				sets.append(door)
			for q: Dictionary in sets:
				var r: Vector2 = q.get(b, Vector2(INF, -INF))
				q[b] = Vector2(minf(r.x, y), maxf(r.y, y))
	var vis: VISIBILITY = VISIBILITY.new()
	vis.add_boxes(near, 1.0, 1.6, 1.0)            # đỉnh cú nhảy cao hơn nữa chỉ thoáng thấy thêm một dải ở mép trên: đã có nền xa lót
	vis.add_boxes(mid, 1.2, 1.0, 1.0)
	vis.add_boxes(wide, 1.5, 1.0, 1.0)
	vis.add_boxes(door, VIEW_7, 1.0, 1.0)
	_far_vis = VISIBILITY.new()
	_far_vis.add_boxes(near, 2.05, 2.0, 1.0)
	var sun := Basis(Vector3.UP, deg_to_rad(SUN_YAW)) * Basis(Vector3.RIGHT, deg_to_rad(SUN_PITCH))
	var ray := -sun.z / absf(sun.z.y)       # bóng dời ngang bao nhiêu mỗi mét hạ xuống
	_keep.resize(_t.heights.size())
	_keep.fill(0)
	const B := 2
	for j in range(0, _t.depth - 1, B):
		for i in range(0, _t.width - 1, B):
			var box := _ground_box(i, j, B)
			if not _box_seen(vis, box) and not _box_seen(vis, _shadow_spot(box, ray)):
				continue
			for b in range(j, mini(j + B, _t.depth - 1) + 1):
				for a in range(i, mini(i + B, _t.width - 1) + 1):
					_keep[_t.index(a, b)] = 1
	# lấp khe hẹp, nới viền 1 m cho mép gọn
	_keep = _grown(_grown(_keep, 8, 1), 6, 0)
	# bậc đất đông nam khu 5 (khu 6 hạ mức ngay sau nó): nền xa thấp hơn bậc này nên giữ nguyên, kẻo chiêu R của Quạt thấy một kẽ hở
	for j in range(int((74.0 - Z0) / FS), int((92.0 - Z0) / FS)):
		for i in range(int((132.0 - X0) / FS), int((150.0 - X0) / FS)):
			_keep[_t.index(i, j)] = 1


func _ground_box(i: int, j: int, n: int) -> AABB:
	var i1 := mini(i + n, _t.width - 1)
	var j1 := mini(j + n, _t.depth - 1)
	var lo := INF
	var hi := -INF
	for b in range(j, j1 + 1):
		for a in range(i, i1 + 1):
			var y := _t.heights[_t.index(a, b)]
			lo = minf(lo, y)
			hi = maxf(hi, y)
	lo = maxf(lo, -4.0)
	return AABB(Vector3(X0 + i * FS, lo, Z0 + j * FS), Vector3((i1 - i) * FS, maxf(hi - lo, 0.0), (j1 - j) * FS))


var _far_vis: VISIBILITY       # camera lùi xa gấp đôi (chiêu R của Quạt)
## `vis` thu hẹp theo mảng 16 m cho nhanh (nhớ lại theo mảng)
var _vis_tiles := {}


func _box_seen(vis: VISIBILITY, box: AABB) -> bool:
	const T := 16.0
	var m := Vector2i(floori(box.get_center().x / T), floori(box.get_center().z / T))
	if not _vis_tiles.has(m):
		var lo := Vector3(m.x * T - 1.0, -5.0, m.y * T - 1.0)
		_vis_tiles[m] = vis.narrowed(lo, lo + Vector3(T + 2.0, 45.0, T + 2.0))
	return _vis_tiles[m] != null and _vis_tiles[m].sees(box.position, box.end)


## Chỗ bóng của đỉnh mảng đất này rơi xuống (đi theo tia nắng tới khi chạm đất)
func _shadow_spot(box: AABB, ray: Vector3) -> AABB:
	var c := Vector3(box.get_center().x, box.end.y, box.get_center().z)
	for n in 28:
		c += Vector3(ray.x, -1.0, ray.z) * 0.5
		var i := roundi((c.x - X0) / FS)
		var j := roundi((c.z - Z0) / FS)
		if i < 0 or j < 0 or i >= _t.width or j >= _t.depth:
			break
		if c.y <= _t.heights[_t.index(i, j)]:
			break
	return AABB(c - Vector3(0.5, 0.1, 0.5), Vector3(1.0, 0.2, 1.0))


func _grown(mask: PackedByteArray, r: int, v: int) -> PackedByteArray:
	var out := mask.duplicate()
	var w := _t.width
	for j in _t.depth:
		for i in w:
			var k := j * w + i
			if mask[k] != v or i > 0 and i < w - 1 and j > 0 and j < _t.depth - 1 and mask[k - 1] == v and mask[k + 1] == v and mask[k - w] == v and mask[k + w] == v:
				continue
			for b in range(maxi(j - r, 0), mini(j + r, _t.depth - 1) + 1):
				var q := int(sqrt(float(r * r - (b - j) * (b - j)) + 0.5))
				for a in range(maxi(i - q, 0), mini(i + q, w - 1) + 1):
					out[b * w + a] = v
	return out


## Nền xa: lưới thưa 4 m, không va chạm, không cây đá, lót dưới và quanh phần đã cắt. Chỉ thấy lúc camera lùi rất xa (chiêu R của Quạt
## kéo camera xa gấp đôi) hoặc màn hình quá rộng – khỏi lộ khoảng trống
func _build_backdrop(mat: Material) -> void:
	const CELL := 4.0
	const OUT := 72.0
	var bd := ForestTerrainData.new()
	bd.origin = Vector2(X0 - OUT, Z0 - OUT)
	bd.spacing = CELL
	bd.width = int((X1 - X0 + OUT * 2.0) / CELL) + 1
	bd.depth = int((Z1 - Z0 + OUT * 2.0) / CELL) + 1
	bd.heights.resize(bd.width * bd.depth)
	bd.splat.resize(bd.width * bd.depth * 3)
	for j in bd.depth:
		for i in bd.width:
			var p := bd.origin + Vector2(i, j) * CELL
			var k := bd.index(i, j)
			bd.splat[k * 3 + 2] = 255
			# nằm trọn dưới phần còn giữ thì bỏ (chừa thêm 16 m về phía camera: mép cắt trên bậc cao nhìn từ nam thấy cả bên dưới)
			var under := true
			for o: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO, Vector2(0, 2), Vector2(0, 3), Vector2(0, 4), Vector2(-3, 0), Vector2(3, 0), Vector2(-2, 2), Vector2(2, 2)]:
				under = under and _kept(p + o * CELL)
			if under or not _far_vis.sees(Vector3(p.x - CELL, height(p) + tier(p) - 6.0, p.y - CELL), Vector3(p.x + CELL, height(p) + tier(p) + 1.0, p.y + CELL)):
				bd.heights[k] = NAN
				continue
			var y := INF
			for b in range(-2, 3):
				for a in range(-2, 3):
					var q := p + Vector2(a, b) * CELL * 0.5
					y = minf(y, height(q) + tier(q))
			bd.heights[k] = maxf(y, -1.0) - 0.45
	_add_terrain("Terrain_NenXa", bd, OUT_TERRAIN_FAR, mat)
	var node := _root.get_child(-1) as Node3D
	node.set("collision", false)
	node.visible = false
	var sw := Node.new()
	sw.name = "NenXa_BatTat"
	sw.set_script(load("res://components/desert/far_ground.gd"))
	sw.set("ground", NodePath("../Terrain_NenXa"))
	_add(_root, sw)


func _kept(p: Vector2) -> bool:
	var i := roundi((p.x - X0) / FS)
	var j := roundi((p.y - Z0) / FS)
	return i >= 0 and j >= 0 and i < _t.width and j < _t.depth and _keep[_t.index(i, j)] == 1


## Mặt đất vùng khu 7 như lúc chưa có khu 7, cùng lưới với `_t`
var _t_old: ForestTerrainData


func _old_ground(mounds: Array) -> void:
	_old7 = true
	_t_old = ForestTerrainData.new()
	_t_old.origin = RECT_7.position
	_t_old.spacing = FS
	_t_old.width = int(RECT_7.size.x / FS) + 1
	_t_old.depth = int(RECT_7.size.y / FS) + 1
	_t_old.heights.resize(_t_old.width * _t_old.depth)
	_t_old.heights.clear()
	for row: PackedFloat32Array in _rows(_t_old.depth, func(j: int) -> PackedFloat32Array:
			var hs := PackedFloat32Array()
			for i in _t_old.width:
				hs.append(_surface(RECT_7.position + Vector2(i, j) * FS, mounds))
			return hs):
		_t_old.heights.append_array(row)
	_old7 = false


## Độ cao dùng lúc rải cây đá (khu 5, 6 vẫn tính theo mặt đất cũ)
func _rh(x: float, z: float) -> float:
	return _t_old.height_at(x, z) if _old7 and RECT_7.grow(-1.0).has_point(Vector2(x, z)) else _t.height_at(x, z)


func _mounds() -> Array:
	var out := []
	for set_ in [PROPS_1, PROPS_2, PROPS_3, PROPS_4, PROPS_6]:
		for p in set_:
			if float(p[5]) >= 0.25 and p[0] != "giant_ribcage":
				out.append([Vector2(p[1], p[2]) + Vector2(0.5, 0.4), 2.7, minf(float(p[5]) * 0.7, 0.75)])
	out.append([Vector2(165.4, 153.4), 4.0, 0.5])
	return out


## Phố ngầm: sàn phẳng trong khối cát – đá tối, cát dồn thành đụn ở chỗ rơi và chân tường
func _build_rooms() -> void:
	var mat := (load("res://assets/materials/desert_remake_terrain_material.tres") as ShaderMaterial).duplicate() as ShaderMaterial
	mat.set_shader_parameter("sand_tint", A_SAND)
	mat.set_shader_parameter("paving_tint", Color(0.74, 0.76, 0.80))
	mat.set_shader_parameter("cliff_tint", Color(0.62, 0.52, 0.46))
	for r in ROOMS:
		var m := mat
		if r[0] == "B":                    # đèn ở khu này thưa hơn: cát ấm và sáng hơn kẻo ngả xanh
			m = mat.duplicate() as ShaderMaterial
			m.set_shader_parameter("sand_tint", B_SAND)
			m.set_shader_parameter("cliff_tint", Color(0.74, 0.58, 0.46))
		_build_room(r[0], r[1], r[2], r[3], r[4], m)


## Khoảng cách tới tường phòng (âm = trong phòng)
func room_edge(p: Vector2, c: Vector2, half: Vector2) -> float:
	var q := (p - c).abs() - half + Vector2.ONE * 2.0
	return Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() + minf(maxf(q.x, q.y), 0.0) - 2.0 + _noise.get_noise_2d(p.x, p.y) * 1.3


## Khoảng cách tới tường của hầm dài: các phòng chữ nhật bo góc hòa vào nhau
func tunnel_edge(p: Vector2) -> float:
	var d := INF
	for t in TUNNEL:
		var q := (p - Vector2(t[0], t[1])).abs() - Vector2(t[2], t[3]) + Vector2.ONE * 1.4
		d = _smin(d, Vector2(maxf(q.x, 0), maxf(q.y, 0)).length() + minf(maxf(q.x, q.y), 0.0) - 1.4, 1.2)
	return d + _noise.get_noise_2d(p.x, p.y) * 0.7


func edge_of(n_: String, p: Vector2, c: Vector2, half: Vector2) -> float:
	if n_ == "B":
		return _smin(sea_edge(p), cave_edge(p), 1.0)
	return room_edge(p, c, half) if n_ in BOXY else tunnel_edge(p)


const ROOM_RIM := 2.6


## Khoảng cách tới lòng hầm cuối (âm = trong): khoang bầu dục và hang cong hòa vào nhau, vách lồi lõm
func sea_edge(p: Vector2) -> float:
	var d := INF
	for e in SEAS_B:
		var q := (p - Vector2(e[0], e[1])).rotated(deg_to_rad(e[5])).abs() - Vector2(e[2], e[3]) + Vector2.ONE * float(e[4])
		d = _smin(d, Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - float(e[4]), 0.8)
	for s: Vector3 in SPURS_B:
		d = -_smin(-d, p.distance_to(Vector2(s.x, s.y)) - s.z, 0.8)
	for r: Rect2 in SOLID_B:
		var q := (p - r.get_center()).abs() - r.size * 0.5
		d = -_smin(-d, Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0), 0.8)
	d = -_smin(-d, flank_edge(p), 0.5)
	return d + 1.1 * _noise.get_noise_2d(p.x * 0.6, p.y * 0.6) + 1.0 * (0.4 - absf(_noise.get_noise_2d(p.x * 1.5 + 40.0, p.y * 1.5)))


## Khoảng cách tới sườn đất cạnh dòng cát (âm = trong sườn)
func flank_edge(p: Vector2) -> float:
	var d := INF
	for f: Vector4 in FLANKS_B:
		d = minf(d, p.distance_to(Vector2(f.x, clampf(p.y, f.y, f.z))) - f.w)
	return d


## Mặt sườn: cao nhất ở mép kề dòng cát, dốc về phía mái nhà và dốc xuống chân. Chỗ nào cũng dốc quá 53° để shader tô đá –
## thoải hơn thì từng tam giác nhảy sang cát, thành mấy mảng cắt cạnh thẳng
func _flank_top(p: Vector2) -> float:
	var h := 0.8
	for f: Vector4 in FLANKS_B:
		var side := (p.x - f.x) * (1.0 if f.x > 350.0 else -1.0)
		if absf(side) < f.w + 1.2:
			var z := p.y + 0.5 * _noise.get_noise_2d(p.x * 1.1, 7.0)
			h = 9.2 - 2.3 * maxf(f.w - side, -0.7) - 1.9 * maxf(z - 9.0, 0.0) + 0.3 * _noise.get_noise_2d(p.x * 0.7, p.y * 0.7)
	return maxf(h, 0.8)


## Sườn đất cạnh dòng cát mỏng nên thấy trọn cả sống: không phủ bóng tối lên nó, chỉ chìm dần ở đầu bắc và phía sau dòng cát
func _flank_dark(p: Vector2, was: float) -> float:
	var out := was
	for f: Vector4 in FLANKS_B:
		var e := p.distance_to(Vector2(f.x, clampf(p.y, f.y, f.z))) - f.w
		var side := (p.x - f.x) * (1.0 if f.x > 350.0 else -1.0)          # dương = về phía dòng cát
		if side > 0.0:
			e -= 1.6                       # sáng tới tận mép đá của dòng cát, không chừa khe đen
		out = lerpf(out, 0.0, smoothstep(1.4, 0.2, e) * smoothstep(5.0, 7.5, p.y))
		if side > -3.0 and side < 9.0:
			out = maxf(out, smoothstep(-2.6, 0.4, side) * smoothstep(7.5, 5.0, p.y))
	return out


func cave_edge(p: Vector2, i := -1) -> float:
	var d := INF
	for k in CAVES_B.size():
		if i >= 0 and k != i:
			continue
		var c: Array = CAVES_B[k]
		for m in c.size() - 1:
			var a := Vector2(c[m].x, c[m].y)
			var ab := Vector2(c[m + 1].x, c[m + 1].y) - a
			var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			d = minf(d, p.distance_to(a + ab * t) - lerpf(c[m].z, c[m + 1].z, smoothstep(0.0, 1.0, t)))
	return d + 0.9 * _noise.get_noise_2d(p.x * 1.3, p.y * 1.3 + 90.0)


## Nền khu hầm cuối: đáy biển cát thấp hơn mặt cát một chút, nền hang ngang mái nhà. Hang 2 vào từ trên cao (phải đi vòng qua mái cao mới tới)
func floor_b(p: Vector2) -> float:
	var cd := cave_edge(p)
	if cd > 3.2:
		return -0.35
	var up := ROOF_Y + 3.4 * smoothstep(358.4, 353.4, p.x) * smoothstep(346.0, 350.0, p.x)
	var w := lerpf(smoothstep(0.55, -0.45, cd), smoothstep(3.2, 1.6, cd), smoothstep(-0.9, 0.3, sea_edge(p)))
	return lerpf(-0.35, up, w)


func _build_room(n_: String, c0: Vector2, half: Vector2, drop: Vector2, well: Vector2, mat: Material) -> void:
	var ta := ForestTerrainData.new()
	var size := (half + Vector2(15.5, 14.8)).round()
	ta.origin = c0 - size
	ta.spacing = FS
	ta.width = int(size.x * 2.0 / FS) + 1
	ta.depth = int(size.y * 2.0 / FS) + 1
	ta.heights.resize(ta.width * ta.depth)
	ta.splat.resize(ta.width * ta.depth * 3)
	var dark := PackedFloat32Array()
	dark.resize(ta.width * ta.depth)
	for j in ta.depth:
		for i in ta.width:
			var p := ta.origin + Vector2(i, j) * FS
			var d := edge_of(n_, p, c0, half)
			var south := smoothstep(0.35, 0.8, (p.y - c0.y) / half.y) * smoothstep(1.6, 0.9, absf(p.x - c0.x) / half.x)
			var cap := 99.0
			if n_ not in BOXY and d > 0.0 and d < 10.0:     # hầm nhiều phòng: khối đất nằm phía nam một chỗ đi được thì hạ dưới tầm nhìn camera
				south = 0.0
				for t: float in [0.5, 1.0, 1.75, 2.5, 3.25, 4.0, 5.0, 6.0]:
					if minf(edge_of(n_, p - Vector2(0.8, t), c0, half), minf(edge_of(n_, p - Vector2(0, t), c0, half), edge_of(n_, p - Vector2(-0.8, t), c0, half))) < 0.0:
						cap = 0.75 + 0.75 * t
						south = 1.0
						break
			var fl := floor_b(p) if n_ == "B" else 0.0
			var y := fl + 0.06 * _noise.get_noise_2d(p.x * 2.0, p.y * 2.0)
			y += 0.7 * smoothstep(-2.0, 0.0, d)
			if d > 0.0:
				var tall := 1.7 * smoothstep(7.5, 4.0, p.distance_to(STAIRS_B + Vector2(0, -5)))        # vách ôm cửa cầu thang cao hơn khung cửa
				var h := tall + (lerpf(5.2, 1.0, south) if n_ in BOXY else minf(7.2 if n_ == "B" else 4.6, cap + maxf(fl, 0.0))) + (0.8 if cap > 9.0 else 0.25) * _noise.get_noise_2d(p.x * 0.7, p.y * 0.7)
				if n_ == "B" and flank_edge(p) < 1.0:            # không hạ theo tầm nhìn camera: phía bắc nó không có chỗ đi được
					h = lerpf(_flank_top(p), h, smoothstep(0.2, 1.0, flank_edge(p)))
				y = fl + 0.7 + (h - fl - 0.7) * smoothstep(0.3, 0.9, d) + minf(maxf(d - 1.5, 0.0), 10.0) * lerpf(0.10, -0.02, south)
			var rd := p.distance_to(drop)
			if n_ == "B":
				rd = 99.0
				var q := p - STAIRS_B
				if absf(q.x) < 2.6 and q.y > -3.8:         # lòng cầu thang không vướng đá
					y = lerpf(-0.35, y, smoothstep(1.9, 2.4, absf(q.x)))
			if ROOM_STAIRS.has(n_):                    # vào bằng cầu thang: không có đống cát rơi, nền phẳng dưới chân thang
				rd = 99.0
				var q: Vector2 = p - ROOM_STAIRS[n_]
				if absf(q.x) < 2.6 and q.y < 1.5 and q.y > -3.6:
					y = lerpf(-0.12, y, smoothstep(2.1, 2.6, absf(q.x)))
			y += 0.85 * pow(maxf(1.0 - rd / 3.6, 0.0), 1.4)
			var rw := p.distance_to(well) if n_ != "B" else 99.0
			y = lerpf(0.0, y, smoothstep(3.0, 4.5, rw))
			var k := ta.index(i, j)
			ta.heights[k] = y
			dark[k] = smoothstep(0.55, 1.9, d) + (1.0 if d > ROOM_RIM else 0.0)      # 2 = bỏ hẳn
			if n_ == "B":
				dark[k] = _flank_dark(p, dark[k])
				# cầu thang và hai mỏm đá ôm nó: tấm bóng không phủ lên, kẻo thành vệt đen ngay cạnh lối ra
				dark[k] *= maxf(smoothstep(6.5, 8.5, absf(p.x - STAIRS_B.x)), smoothstep(6.5, 9.0, STAIRS_B.y - p.y))
			var n := _noise.get_noise_2d(p.x * 1.7, p.y * 1.7)
			var pave := smoothstep(0.5, -2.4, d) * (0.95 + 0.9 * n) * smoothstep(1.6, 4.2, rd) * lerpf(0.45, 1.0, smoothstep(2.2, 4.6, rw))
			ta.splat[k * 3] = 0
			ta.splat[k * 3 + 1] = int(clampf(pave * (1.0 if fl >= 0.0 else 0.0), 0.0, 1.0) * 255.0)
			ta.splat[k * 3 + 2] = 0
	_rooms[n_] = ta
	# khối đất quanh phòng: từ ROOM_RIM m trở ra đã đen kịt dưới tấm tối, không ai thấy → bỏ đất, chỉ giữ tấm tối che phòng khác
	var cut := ta.duplicate() as ForestTerrainData
	cut.heights = ta.heights.duplicate()
	for k in dark.size():
		if dark[k] > 1.5:
			cut.heights[k] = NAN
	_add_terrain("Terrain_" + n_, cut, OUT_TERRAIN_ROOM % n_.to_lower(), mat)
	_shroud(dark, ta, n_)


## Bóng tối phủ khối cát quanh phòng: mép phòng chìm dần vào đen, không thấy chỗ địa hình bị cắt
func _shroud(dark: PackedFloat32Array, ta: ForestTerrainData, n_: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var id := {}
	var cells := []
	for j in ta.depth - 1:
		for i in ta.width - 1:
			cells.append([Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)])
	for c: Array in cells:
		var top := 0.0
		for q: Vector2i in c:
			top = maxf(top, dark[ta.index(q.x, q.y)])
		if top <= 0.001:
			continue
		for q: Vector2i in c:
			if not id.has(q):
				id[q] = id.size()
				var k := ta.index(q.x, q.y)
				# lấy chỗ cao nhất quanh đỉnh để tấm tối không bị vách xuyên qua
				var y := ta.heights[k]
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var w: Vector2i = (q + o).clamp(Vector2i.ZERO, Vector2i(ta.width - 1, ta.depth - 1))
					y = maxf(y, ta.heights[ta.index(w.x, w.y)])
				st.set_color(Color(1, 1, 1, minf(dark[k], 1.0)))
				st.add_vertex(Vector3(ta.origin.x + q.x * FS, y + 0.15, ta.origin.y + q.y * FS))
		for t in [0, 1, 2, 0, 2, 3]:
			st.add_index(id[c[t]])
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.030, 0.036, 0.045)
	m.disable_fog = true
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED      # mặt quay lưng về camera cũng phải che, không thì hở ra phòng phía sau
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.name = "BongToi_" + n_
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("xray_ignore", true)
	mi.add_to_group("no_highlight", true)
	_add(_root, mi)


func _add_terrain(n: String, data: ForestTerrainData, path: String, mat: Material) -> void:
	ResourceSaver.save(data, path, ResourceSaver.FLAG_COMPRESS)
	var t := ForestTerrain.new()
	t.name = n
	t.data = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	t.material = mat
	t.void_y = -13.0
	_add(_root, t)


func ground(x: float, z: float) -> float:
	if x > 230.0:
		for f in ROOFS_B:
			var fq := Vector2(x - float(f[2]), z - float(f[3])).rotated(deg_to_rad(f[7]))
			if absf(fq.x) < float(f[4]) * 0.5 and absf(fq.y) < float(f[5]) * 0.5:
				return f[6]
		for r in ROOMS:
			var q := (Vector2(x, z) - (r[1] as Vector2)).abs()
			if q.x < (r[2] as Vector2).x + 9.0 and q.y < (r[2] as Vector2).y + 9.0:
				return (_rooms[r[0]] as ForestTerrainData).height_at(x, z)
	return _t.height_at(x, z)


# ================================================================ ánh sáng
func _build_environment() -> void:
	var g := _group(_root, "Environment")
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.position = Vector3(60, 65, 168)
	sun.rotation_degrees = Vector3(SUN_PITCH, SUN_YAW, 0.0)             # nắng thấp: bóng dài
	sun.light_color = Color(1.0, 0.89, 0.70)   # bảng màu D (26/12): cát vàng cam rực, đường đá sáng, vách và đất ngoài lối đi sẫm, bóng ngả xanh
	sun.light_energy = 1.34
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 38.0
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 2.6
	_add(g, sun)
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.28, 0.58, 0.90)
	sm.sky_horizon_color = Color(0.95, 0.84, 0.66)
	sm.ground_horizon_color = Color(0.88, 0.75, 0.55)
	sm.ground_bottom_color = Color(0.62, 0.48, 0.32)
	var sky := Sky.new()
	sky.sky_material = sm
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.55, 0.77)
	env.ambient_light_energy = 0.56
	env.fog_enabled = true
	env.fog_light_color = Color(0.92, 0.80, 0.62)
	env.fog_density = 0.0009
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	_add(g, we)
	var amb: Node3D = load("res://components/desert_ambience.gd").new()
	amb.name = "DesertAmbience"
	amb.set("wind_dir", Vector3(sin(deg_to_rad(WIND)), 0.0, cos(deg_to_rad(WIND))))
	amb.set("tumbleweed_mesh", load(KIT + "edge_tumble_roll_mesh.res"))
	_add(g, amb)
	amb.add_to_group("surface_only", true)
	var wind := SandWind.new()
	wind.name = "SandWind"
	wind.wind_deg = WIND
	_add(g, wind)
	var cave := env.duplicate() as Environment
	cave.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cave.ambient_light_color = Color(0.46, 0.60, 0.68)
	cave.ambient_light_energy = 0.62
	# vẫn dùng kiểu nền "có trời" (trời tối đen) – đổi kiểu nền là mọi vật liệu phải dịch lại shader
	var dark := ProceduralSkyMaterial.new()
	for c in ["sky_top_color", "sky_horizon_color", "ground_horizon_color", "ground_bottom_color"]:
		dark.set(c, Color(0.030, 0.036, 0.045))
	dark.sun_angle_max = 0.0
	var dark_sky := Sky.new()
	dark_sky.sky_material = dark
	cave.sky = dark_sky
	cave.fog_light_color = Color(0.030, 0.036, 0.045)
	cave.fog_density = 0.012
	cave.fog_sky_affect = 0.0
	var ug := SandUnderground.new()
	ug.name = "Underground"
	ug.sun = NodePath("../Sun")
	ug.cave_env = cave
	_add(g, ug)
	# nắng rọi qua lỗ trần xuống chỗ Foxy rơi
	for r in ROOMS:
		var drop: Vector2 = r[3]
		if not ROOM_STAIRS.has(r[0]):
			var sh := LightShafts.new()
			sh.name = "LightShafts_" + String(r[0])
			sh.count = 4
			sh.radius = 1.5
			sh.length = 17.0
			sh.width_min = 0.9
			sh.width_max = 1.9
			sh.position = Vector3(drop.x, 0, drop.y)
			_add(g, sh)
		var k := 0
		var glows := [[r[3], 4.5, Color(1.0, 0.88, 0.64), 2.6, 9.0], [r[4], 4.2, Color(1.0, 0.90, 0.70), 1.8, 9.0]]
		if r[0] == "B1":
			glows += [[Vector2(320.5, 101.0), 4.4, Color(1.0, 0.88, 0.66), 1.7, 9.0], [Vector2(331.0, 80.5), 4.6, Color(1.0, 0.88, 0.66), 2.0, 11.0],
					[Vector2(352.4, 79.4), 2.6, Color(1.0, 0.72, 0.40), 2.6, 9.5], [Vector2(352.6, 101.5), 5.0, Color(1.0, 0.86, 0.62), 2.0, 12.0]]
		if r[0] == "B":
			for g2: Array in [[296.6, 13.4, 1.9], [298.0, 25.8, 1.9], [312.6, 26.0, 2.0], [327.4, 24.8, 1.9], [338.6, 23.0, 1.9], [343.4, 10.0, 1.9, 9.6], [328.0, 35.0, 1.6],
					[332.6, 17.0, 2.0, 7.0], [359.4, 21.6, 1.9], [373.4, 21.8, 2.0], [372.0, 8.6, 1.8, 9.6], [382.6, 23.0, 1.8], [390.8, 20.8, 1.7], [386.6, 16.0, 2.0, 7.0],
					[404.6, 26.0, 2.3], [421.8, 15.0, 2.0], [421.8, 26.0, 1.9], [432.8, 26.0, 1.9], [285.6, 32.0, 1.2, 4.0], [386.0, 32.0, 1.2, 4.0]]:
				glows.append([Vector2(g2[0], g2[1]), g2[3] if g2.size() > 3 else 6.2, Color(1.0, 0.86, 0.62), g2[2], 11.5])
		for L in glows:
			k += 1
			var o := OmniLight3D.new()
			o.name = "Glow_%s%d" % [r[0], k]
			o.position = Vector3((L[0] as Vector2).x, L[1], (L[0] as Vector2).y)
			o.light_color = L[2]
			o.light_energy = L[3]
			o.omni_range = L[4]
			_add(g, o)


# ================================================================ tường vô hình bám rìa
func _build_bounds() -> void:
	var body := StaticBody3D.new()
	body.name = "InvisibleWalls"
	body.collision_mask = 0
	body.add_to_group("bullet_pass_through", true)
	_add(_root, body)
	var faces := PackedVector3Array()
	_contour(faces, X0 + 1.0, Z0 + 1.0, X1 - 1.0, Z1 - 1.0, func(p: Vector2) -> float: return edge(p) - 0.55)
	for r in ROOMS:
		var c: Vector2 = r[1]
		var h: Vector2 = (r[2] as Vector2 + Vector2(8, 8)).round()
		_contour(faces, c.x - h.x, c.y - h.y, c.x + h.x, c.y + h.y, func(p: Vector2) -> float: return edge_of(r[0], p, c, r[2]) - 0.25)
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = sh
	_add(body, cs)


## Đường mức 0 của `f` (marching squares ô 1 m) dựng thành tường đứng cao 24 m (đủ cho tầng +8 m)
func _contour(out: PackedVector3Array, x0: float, z0: float, x1: float, z1: float, f: Callable) -> void:
	var nx := int(x1 - x0)
	var nz := int(z1 - z0)
	var v := PackedFloat32Array()
	v.resize((nx + 1) * (nz + 1))
	for j in nz + 1:
		for i in nx + 1:
			v[j * (nx + 1) + i] = f.call(Vector2(x0 + i, z0 + j))
	for j in nz:
		for i in nx:
			var c := [Vector2(x0 + i, z0 + j), Vector2(x0 + i + 1, z0 + j), Vector2(x0 + i + 1, z0 + j + 1), Vector2(x0 + i, z0 + j + 1)]
			var w := [v[j * (nx + 1) + i], v[j * (nx + 1) + i + 1], v[(j + 1) * (nx + 1) + i + 1], v[(j + 1) * (nx + 1) + i]]
			var pts: Array[Vector2] = []
			for k in 4:
				var a: float = w[k]
				var b: float = w[(k + 1) % 4]
				if (a < 0.0) != (b < 0.0):
					pts.append((c[k] as Vector2).lerp(c[(k + 1) % 4], a / (a - b)))
			for s in range(0, pts.size() - 1, 2):
				var a := pts[s]
				var b := pts[s + 1]
				var lo := -3.0
				var hi := 24.0
				out.append_array([Vector3(a.x, lo, a.y), Vector3(b.x, lo, b.y), Vector3(b.x, hi, b.y), Vector3(a.x, lo, a.y), Vector3(b.x, hi, b.y), Vector3(a.x, hi, a.y)])


# ================================================================ đồ đạc
func _put(parent: Node, it: Array, i: int, offset := Vector2.ZERO) -> Node3D:
	var n := (load(OBJ + it[0] + ".tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	n.name = "%s_%02d" % [String(it[0]).to_pascal_case(), i]
	var x: float = it[1] + offset.x
	var z: float = it[2] + offset.y
	var b := Basis(Vector3.UP, deg_to_rad(it[3])) * Basis(Vector3.RIGHT, deg_to_rad(it[6])) * Basis(Vector3.BACK, deg_to_rad(it[7]))
	n.transform = Transform3D(b.scaled(Vector3.ONE * float(it[4])), Vector3(x, ground(x, z) - float(it[5]), z))
	_add(parent, n)
	return n


func _build_props() -> void:
	var g := _group(_root, "Props")
	var g1 := _group(g, "Khu1_DoanBuon")
	for i in PROPS_1.size():
		_put(g1, PROPS_1[i], i)
	var g2 := _group(g, "Khu2_BaiXuong")
	for i in PROPS_2.size():
		_put(g2, PROPS_2[i], i)
	var g3 := _group(g, "Khu3_VachTang")
	for i in PROPS_3.size():
		_put(g3, PROPS_3[i], i)
	var g4 := _group(g, "Khu4")
	for i in PROPS_4.size():
		_put(g4, PROPS_4[i], i)
	var g6 := _group(g, "Khu6")
	for i in PROPS_6.size():
		var n6 := _put(g6, PROPS_6[i], i)
		if PROPS_6[i][0] == "pyramid_sphinx":              # tượng canh lối vào: cùng màu đá với sân
			_root.set_editable_instance(n6, true)
			(n6.get_node("Visual") as MeshInstance3D).material_override = load(KIT + "court_statue_material.tres")
	var perch := Marker3D.new()
	perch.name = "BeTuongBac"
	perch.position = PERCH_6
	perch.add_to_group("sphinx_perch", true)
	_add(g6, perch)
	for i in TATTERS_6.size():
		var t: Array = TATTERS_6[i]
		var mt := MeshInstance3D.new()
		mt.name = "VaiDay_%d" % (i + 1)
		mt.mesh = load(KIT + t[0] + "_mesh.res")
		mt.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(t[4])).scaled(Vector3.ONE * float(t[5])), Vector3(t[1], t[2], t[3]))
		_add(g6, mt)
	var g7 := _group(g, "Khu7")
	for i in PROPS_7.size():
		var n7 := _put(g7, PROPS_7[i], i)
		if PROPS_7[i][0] == "pyramid_sphinx":
			_root.set_editable_instance(n7, true)
			(n7.get_node("Visual") as MeshInstance3D).material_override = load(KIT + "court_statue_material.tres")
	for i in 2:                                                 # hai dải cờ trên tháp cổng
		var ban := MeshInstance3D.new()
		ban.name = "CoThap_%d" % (i + 1)
		ban.mesh = load(KIT + "court_banner_l_mesh.res")
		ban.position = Vector3(PYRAMID_7.x + (3.42 if i == 1 else -3.42), TIER_H + 7.3, PYRAMID_7.y + 1.50)
		_add(g7, ban)
	var ga := _group(g, "PhoNgam_A")
	for i in PROPS_A.size():
		_put(ga, PROPS_A[i], i, A0)
	var gb := _group(g, "Ham_B1")
	for i in PROPS_B1.size():
		_put(gb, PROPS_B1[i], i)
	var gp := _group(g, "PhoNgam_B")
	for i in PROPS_B.size():
		_put(gp, PROPS_B[i], i)


# ================================================================ Foxy + HUD
func _build_player_ui() -> void:
	var sp := Marker3D.new()
	sp.name = "SpawnPoint"
	sp.position = Vector3(-16.6, ground(-16.6, 170.4) + 0.3, 170.4)
	_add(_root, sp)
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	_add(_root, hud)
	var gh := (load("res://ui/hud/game_hud.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	gh.name = "GameHud"
	_add(hud, gh)
	var foxy := (load("res://entities/player_3d/foxy_3d.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	foxy.name = "Player"
	foxy.position = sp.position
	foxy.set("max_health", 100)
	foxy.set("base_movement_speed", 9.0)
	foxy.set("fall_damage_height", 999.0)      # map nhiều tầng: nhảy xuống không bao giờ mất máu (6 m tính cả cú nhảy nên xuống mái thấp cũng dính)
	foxy.set("show_passive_hud", false)
	_add(_root, foxy)
	var hh := Node.new()
	hh.name = "HudHost"
	hh.set_script(load("res://ui/hud/hud_host.gd"))
	_add(_root, hh)
	hh.set("hud", gh)
	hh.set("player", foxy)


# ================================================================ lối chơi
func _mark(parent: Node, n: String, p: Vector2, up := 0.0) -> Marker3D:
	var m := Marker3D.new()
	m.name = n
	m.position = Vector3(p.x, ground(p.x, p.y) + up, p.y)
	_add(parent, m)
	return m


func _foe(parent: Node, script: String, n: String, x: float, z: float, on: bool, y := INF) -> void:
	var e := CharacterBody3D.new()
	e.set_script(load(FOE + script + ".gd"))
	e.name = n
	e.position = Vector3(x, (ground(x, z) if y == INF else y) + 0.05, z)
	e.set("start_active", on)
	if script == "desert_sand_viper":
		e.set("camo", false)
	_add(parent, e)


func _build_gameplay() -> void:
	var g := _group(_root, "Gameplay")
	var fresh := Node.new()
	fresh.name = "FreshStart"
	fresh.set_script(load("res://components/desert/desert_remake_start.gd"))
	_add(g, fresh)

	# --- phố ngầm A
	var a := _group(g, "PhoNgam_A")
	var drop := _mark(a, "ChoRoi", A_DROP)
	var land := _mark(g, "ChoDap_K2", LAND_K2)
	var rim_m := _mark(g, "MiengGieng_K2", RIM_K2)
	rim_m.position.y = 0.0
	# đường lên: lốc tự mọc sau khi Foxy rơi xuống (phòng có thử thách thì đặt `sources`)
	var up := Node3D.new()
	up.name = "Loc_LenKhu2"
	up.set_script(load("res://components/desert/sand_vortex.gd"))
	up.position = Vector3(A_WELL.x, 0, A_WELL.y)
	_add(a, up)
	up.set("target", up.get_path_to(rim_m))
	up.set("target_land", up.get_path_to(land))
	# rương đứng cạnh miệng gió: mở ra, nhận Ngọc xong thì cát mới phun
	var chest := (load("res://entities/objects/chests/gold_chest.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	chest.name = "Ruong"
	chest.position = Vector3(CHEST_A.x, ground(CHEST_A.x, CHEST_A.y), CHEST_A.y)
	chest.set("amber", 10)
	chest.set("heal", false)            # bình máu rơi cạnh miệng gió sẽ bị bỏ lại khi Foxy bay lên
	_add(a, chest)
	up.set("chest", up.get_path_to(chest))

	# --- khu 1
	var k1 := _group(g, "Khu1")
	var arena := Area3D.new()
	arena.name = "Arena_K1"
	arena.set_script(load("res://components/arena_encounter.gd"))
	arena.position = Vector3(SINK.x, 0, SINK.y)
	arena.set("title", "Bãi cát lún")
	arena.set("close_delay", 0.0)
	_add(k1, arena)
	var cs := CollisionShape3D.new()
	cs.name = "Vung"
	var box := BoxShape3D.new()
	box.size = Vector3(24, 6, 18)
	cs.shape = box
	cs.position.y = 2.0
	_add(arena, cs)
	for w in [1, 2]:
		var wn := _group(arena, "Wave%d" % w)
		var k := 0
		for f in FOES_1:
			if f[0] == w:
				k += 1
				_foe(wn, f[1], "%s_%d" % [String(f[1]).trim_prefix("desert_").to_pascal_case(), k], f[2] - SINK.x, f[3] - SINK.y, false, 0.0)
	var sink := SandSinkArena.new()
	sink.name = "BaiLun"
	sink.position = Vector3(SINK.x, 0, SINK.y)
	sink.radii = SINK_R
	sink.depth = SINK_DEPTH
	sink.shaft_radius = SINK_SHAFT
	_add(k1, sink)
	sink.arena = sink.get_path_to(arena)
	sink.target = sink.get_path_to(drop)
	var list: Array[NodePath] = []
	for i in CACTI_1.size():
		var sp := SandCactus.new()
		sp.name = CACTI_1[i][0]
		sp.position = Vector3(CACTI_1[i][1], 0, CACTI_1[i][2])
		sp.size = CACTI_1[i][3]
		sp.rotation_degrees.y = CACTI_1[i][4]
		sp.mound = CACTI_1[i][5]
		_add(k1, sp)
		if sp.mound:
			list.append(sink.get_path_to(sp))
	sink.sinkers = list
	var st1 := _storm(k1, "DaiBao_1", STORM_1, 8.0)
	sink.storm = sink.get_path_to(st1)
	# vào bão rồi bị thổi ra → gió quét qua bãi, lật cát cho quái trồi lên
	var amb := SandStormAmbush.new()
	amb.name = "GioLatCat"
	amb.position = Vector3(SINK.x, 0, SINK.y)
	amb.radii = SINK_R
	_add(k1, amb)
	amb.storm = amb.get_path_to(st1)
	amb.arena = amb.get_path_to(arena)
	amb.lesson_rock = amb.get_path_to(k1.get_node("Go_2"))
	amb.rocks = [amb.get_path_to(k1.get_node("Go_2")), amb.get_path_to(k1.get_node("Go_1"))] as Array[NodePath]
	amb.land = Vector2(0.7, -0.6)

	# --- khu 2
	var k2 := _group(g, "Khu2")
	var well := _pit(k2, "Gieng_XuongA", RIM_K2, 2.0, 3.0, SandPit.Kind.WELL_DOWN)
	well.target = well.get_path_to(drop)
	for p in PITS:
		if String(p[0]).begins_with("Pit_K2"):
			_pit(k2, p[0], Vector2(p[1], p[2]), p[3], p[4], SandPit.Kind.PIT)
	_storm(k2, "DaiBao_K2", STORM_K2, 8.0)
	# giới thiệu cát lún (không chặn đường): một con quái lao tới Foxy, chạy qua hố thì bị lún mất
	var lesson := SandPitLesson.new()
	lesson.name = "BaiHoc_HoCat"
	lesson.position = Vector3(PITS[0][1], 0, PITS[0][2])
	_add(k2, lesson)
	lesson.pit = lesson.get_path_to(k2.get_node("Pit_K2a"))
	var fg := _group(k2, "Quai")
	for i in FOES_2.size():
		var f: Array = FOES_2[i]
		_foe(fg, f[0], "%s_%d" % [String(f[0]).trim_prefix("desert_").to_pascal_case(), i + 1], f[1], f[2], true)
		var e := fg.get_child(-1)
		e.set("leash_radius", 30.0)
		e.set("detect_radius", 9.0)
	# rương thưởng ở chân vách: mở lúc nào cũng được, không phong ấn, không lia camera (góp ý 28/12)
	_chest(k2, "Ruong_BaiXuong", "gold", CHEST_2, 14, 0.0)
	# --- khu 3: hai bậc vách, chân mỗi bậc có sẵn một cột lốc cát cuốn lên bậc trên. Không quái, không cơ quan
	var k3 := _group(g, "Khu3")
	for i in VORTEX_3.size():
		var v: Array = VORTEX_3[i]
		var land_m := _mark(k3, "ChoDap_Bac%d" % (i + 1), Vector2(v[2], v[3]))
		land_m.position.y = ground(v[2], v[3]) + 0.05
		var lift := Node3D.new()
		lift.name = "Loc_Bac%d" % (i + 1)
		lift.set_script(load("res://components/desert/sand_vortex.gd"))
		lift.position = Vector3(v[0], ground(v[0], v[1]), v[1])
		lift.set("tint", Color(1.0, 0.95, 0.88))
		lift.set("always", true)
		_add(k3, lift)
		lift.set("target_land", lift.get_path_to(land_m))

	# --- khu 4: cầu thang đá ngay trên đỉnh vách → hầm dài có Bọ Khiên Gương → rương + trụ cát → gờ trên
	var k4 := _group(g, "Khu4")
	var ham := _group(g, "Ham_B1")
	var down := StoneStairs.new()
	down.name = "CauThang_Xuong"
	down.position = Vector3(STAIRS_4.x, tier(STAIRS_4), STAIRS_4.y)
	_add(k4, down)
	var foot: Vector2 = ROOM_STAIRS["B1"]
	var top := StoneStairs.new()
	top.name = "CauThang_Len"
	top.way = StoneStairs.Way.UP
	top.position = Vector3(foot.x, 0, foot.y)
	_add(ham, top)
	down.partner = down.get_path_to(top)
	top.partner = top.get_path_to(down)
	var fb := _group(ham, "Quai")
	for i in FOES_B1.size():
		_foe(fb, FOES_B1[i][0], "%s_%d" % [String(FOES_B1[i][0]).trim_prefix("desert_").to_pascal_case(), i + 1], FOES_B1[i][1], FOES_B1[i][2], true)
	_foe(fb, "desert_skull_beast", "TinhAnh", ELITE_B1.x, ELITE_B1.y, true)
	fb.get_child(-1).set("leash_radius", 13.0)
	(fb.get_child(-1) as Node3D).rotation.y = PI        # quay mặt ra cửa vào
	# phòng nghỉ: bếp lửa cháy + bình máu
	var fire := Node3D.new()
	fire.name = "BepLua"
	fire.set_script(load("res://components/fx/stylized_fire.gd"))
	fire.set("radius", 0.34)
	fire.set("height", 0.95)
	fire.position = Vector3(354.3, ground(354.3, 79.0) + 0.12, 79.0)
	_add(ham, fire)
	var potion := Area3D.new()
	potion.set_script(load("res://components/pickups/health_pickup.gd"))
	potion.name = "BinhMau"
	potion.set("lifetime", 0.0)                  # nằm lại tới khi nhặt (mặc định tự mất)
	potion.position = Vector3(356.0, ground(356.0, 79.4) + 0.1, 79.4)
	_add(ham, potion)
	var box5 := (load("res://entities/objects/chests/wood_chest.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	box5.name = "Ruong_NgachPhu"
	box5.position = Vector3(307.0, ground(307.0, 79.4), 79.4)
	box5.set("amber", 6)
	_add(ham, box5)
	var well4: Vector2 = ROOMS[1][4]
	var out := _mark(k4, "TroiLen", OUT_4[0])
	var land4 := _mark(k4, "ChoDap", OUT_4[1], 0.05)
	var disc := MeshInstance3D.new()
	disc.name = "SanDa"
	disc.mesh = load(KIT + "vortex_floor_mesh.res")
	disc.material_override = load(KIT + "well_stone_material.tres")
	disc.scale = Vector3.ONE * 0.8
	disc.position.y = 0.03
	_add(out, disc)
	var lift4 := Node3D.new()
	lift4.name = "Loc"
	lift4.set_script(load("res://components/desert/sand_vortex.gd"))
	lift4.position = Vector3(well4.x, 0, well4.y)
	_add(ham, lift4)
	lift4.set("target", lift4.get_path_to(out))
	lift4.set("target_land", lift4.get_path_to(land4))
	var box4 := (load("res://entities/objects/chests/gold_chest.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	box4.name = "Ruong"
	box4.position = Vector3(CHEST_B1.x, ground(CHEST_B1.x, CHEST_B1.y), CHEST_B1.y)
	box4.set("amber", 12)
	box4.set("heal", false)
	# thứ tự bắt buộc (góp ý 29/12): hạ tinh anh → rương hết phong ấn → mở rương → trụ cát mọc lên. Không lia camera
	var clear4 := Node.new()
	clear4.name = "HaTinhAnh"
	clear4.set_script(load("res://components/desert/foe_down_source.gd"))
	_add(ham, clear4)
	var foes4: Array[NodePath] = [clear4.get_path_to(fb.get_node("TinhAnh"))]
	clear4.set("foes", foes4)
	_add(ham, box4)
	var src4: Array[NodePath] = [box4.get_path_to(clear4)]
	box4.set("unlock_sources", src4)
	box4.set("locked_hint", "Hạ Thú đội sọ trước đã!")
	lift4.set("chest", lift4.get_path_to(box4))
	_build_khu5(g)
	_build_khu6(g)
	_build_khu7(g)

	# --- điểm hồi sinh
	var cps := _group(g, "Checkpoints")
	for c in [["Checkpoint_1", -19.6, 172.4], ["Checkpoint_A", 292.4, 165.8], ["Checkpoint_2", 144.4, 174.0],
			["Checkpoint_3", 195.8, 141.0], ["Checkpoint_3c", 183.8, 106.2], ["Checkpoint_4b", 349.4, 75.7],
			["Checkpoint_5", 103.6, 87.2], ["Checkpoint_5b", 105.6, 49.5], ["Checkpoint_B", 288.0, 18.4], ["Checkpoint_B2", 312.4, 25.8],
			["Checkpoint_B3", 360.2, 21.2], ["Checkpoint_B4", 403.4, 24.0],
			["Checkpoint_6", 186.0, 50.6], ["Checkpoint_7", 153.2, 15.0], ["Checkpoint_7b", 142.0, -45.4], ["Checkpoint_7c", 152.0, -92.6]]:
		var n := (load("res://assets/models/checkpoint/checkpoint.tscn") as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
		n.name = c[0]
		n.position = Vector3(c[1], ground(c[1], c[2]), c[2])
		_add(cps, n)
	# khu 5: vừa tới bờ bên kia là lưu, rồi bậc đá cuối đổ sập
	var fallen := StepCollapse.new()
	fallen.name = "BacCuoiSap"
	fallen.position = Vector3(109.5, tier(Vector2(109.5, 52.6)), 52.6)
	_add(g.get_node("Khu5"), fallen)
	fallen.pillar = fallen.get_path_to(g.get_node("Khu5/BacNhay/Bac_6"))
	fallen.checkpoint = fallen.get_path_to(cps.get_node("Checkpoint_5b"))


# ---------------------------------------------------------------- khu 5: nhảy qua các cột đá trên vực đầy bão cát
const GORGE_C := Vector2(94.0, 50.0)
const OUT_GORGE := "res://levels/desert/desert_remake_gorge.res"


## Vật chắn dòng cát: x, z, bán kính – cột đá, bãi đáp, bờ bên kia
func _gorge_blocks() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for q: Array in STEPS_5:
		out.append(Vector3(q[0], q[1], 1.6 if q[4] else 2.5))
	out.append(Vector3(107.0, 84.0, 9.0))
	out.append(Vector3(110.0, 52.6, 8.0))
	return out


## Lưới mặt bão trong lòng vực (tọa độ quanh GORGE_C). UV = tọa độ theo dòng: nước chảy qua cọc tròn (x ngang dòng, y xuôi dòng) nên vân cát tự tách
## qua hai bên vật chắn. Màu đỉnh: r = cát dồn mặt đón gió, g = vệt khuất phía sau, b = càng gần vách càng lớn, a = sát vật chắn
func _gorge_surface() -> ArrayMesh:
	const C := 1.0
	var blocks := _gorge_blocks()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ids := {}
	var vert := func(i: int, j: int) -> int:
		var key := Vector2i(i, j)
		if ids.has(key):
			return ids[key]
		var p := Vector2(64.0 + i * C, -18.0 + j * C)
		var uv := p
		var heap := 0.0
		var lee := 0.0
		var touch := 0.0
		for b in blocks:
			var d := p - Vector2(b.x, b.y)
			var r2 := maxf(d.length_squared(), b.z * b.z * 0.8)
			uv += Vector2(-d.x, d.y) * (b.z * b.z / r2)
			var side := absf(d.x) / b.z
			touch = maxf(touch, smoothstep(b.z + 1.9, b.z + 0.7, d.length()))
			heap = maxf(heap, smoothstep(1.7, 0.4, side) * smoothstep(-b.z - 2.6, -b.z - 0.3, d.y) * smoothstep(b.z * 0.4, -b.z * 0.4, d.y))
			if b.z < 5.0:
				lee = maxf(lee, smoothstep(1.3, 0.3, side) * smoothstep(0.0, b.z, d.y) * smoothstep(b.z * 6.0, b.z * 1.5, d.y))
		var wall := 0.0
		for q: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			for far: float in [1.2, 2.6, 4.2]:
				wall = maxf(wall, (1.0 - gorge(p + q * far)) * (1.0 - far / 5.4))
		st.set_uv(uv)
		st.set_color(Color(heap, lee, clampf(wall, 0.0, 1.0), clampf(touch, 0.0, 1.0)))
		st.add_vertex(Vector3(p.x - GORGE_C.x, 0, p.y - GORGE_C.y))
		ids[key] = ids.size()
		return ids[key]
	for j in 130:
		for i in 62:
			var p := Vector2(64.5 + i * C, -17.5 + j * C)
			if gorge(p) + gorge(p + Vector2(1.2, 0)) + gorge(p - Vector2(1.2, 0)) + gorge(p + Vector2(0, 1.2)) + gorge(p - Vector2(0, 1.2)) <= 0.0:
				continue
			var a: int = vert.call(i, j)
			var b: int = vert.call(i + 1, j)
			var c: int = vert.call(i, j + 1)
			var d: int = vert.call(i + 1, j + 1)
			for n in [a, b, c, b, d, c]:
				st.add_index(n)
	var m := st.commit()
	m.custom_aabb = m.get_aabb().grow(3.0)
	ResourceSaver.save(m, OUT_GORGE, ResourceSaver.FLAG_COMPRESS)
	return load(OUT_GORGE)


func _build_khu5(g: Node) -> void:
	var k := _group(g, "Khu5")
	var fall := StormGorge.new()
	fall.name = "VucBao"
	fall.position = Vector3(GORGE_C.x, tier(GORGE_C), GORGE_C.y)
	fall.surface = _gorge_surface()
	var stops := PackedVector3Array()
	for b in _gorge_blocks():
		stops.append(b - Vector3(GORGE_C.x, GORGE_C.y, 0))
	fall.blocks = stops
	_add(k, fall)
	var steps := _group(k, "BacNhay")
	for i in STEPS_5.size():
		var q: Array = STEPS_5[i]
		var s := StepPillar.new()
		s.name = "Bac_%d" % (i + 1) if not q[4] else "BacPhu_%d" % (i - 5)
		s.position = Vector3(q[0], tier(Vector2(q[0], q[1])) + float(q[5]), q[1])
		s.rotation = Vector3(deg_to_rad(q[6]), 0, deg_to_rad(q[7]))
		s.shape = q[8]
		s.wide = q[2]
		s.turn = q[3]
		s.small = q[4]
		s.deco = i in DECO_5
		_add(steps, s)
	var rags := _group(k, "VaiDay")
	for i in ROPES_5.size():
		var e: Array = ROPES_5[i]
		var rope := RopeSpan.new()
		rope.name = "Day_%d" % (i + 1)
		rope.position = e[0]
		rope.to = e[1] - e[0]
		rope.sag = e[2]
		rope.rags = PackedFloat32Array(e[3])
		rope.seed_ = e[4]
		_add(rags, rope)
	for i in TATTERS_5.size():
		var e: Array = TATTERS_5[i]
		var m := MeshInstance3D.new()
		m.name = "%s_%d" % [e[0], i + 1]
		m.mesh = load(KIT + String(e[0]) + "_mesh.res")
		m.position = Vector3(e[1], ground(e[1], e[2]), e[2])
		m.rotation_degrees.y = e[3]
		m.scale = Vector3.ONE * float(e[4])
		_add(rags, m)
	_chest(k, "Ruong_KhuDat", "silver", CHEST_5, 6, 20.0)
	var drop := _build_pho_b(g)
	var well := _pit(k, "Gieng_XuongB", WELL_5, 2.0, 3.0, SandPit.Kind.WELL_DOWN)
	well.target = well.get_path_to(drop)
	well.light = 1.5
	var gems := _group(k, "Ngoc")
	for i in GEMS_5.size():
		var e: Array = GEMS_5[i]
		var a := Area3D.new()
		a.set_script(load("res://components/pickups/amber_pickup.gd"))
		a.name = "Ngoc_%d" % (i + 1)
		a.set("magnet", true)          # nhảy vào giếng là bay qua đầu viên trên vành → cho tự bay về
		a.set("magnet_radius", 2.6)
		var up := 0.0
		for q: Array in STEPS_5:
			if Vector2(q[0], q[1]).distance_to(Vector2(e[0], e[1])) < 0.1:
				up = q[5]
		a.position = Vector3(e[0], tier(Vector2(e[0], e[1])) + float(e[2]) + up, e[1])
		_add(gems, a)


## Phố cát chảy (ngầm, dưới giếng khu 5): băng dòng 1 → quảng trường có 3 quái → thông hố bị bịt, dòng 2 đổi hướng → rương + trụ cát lộ ra
func _build_pho_b(g: Node3D) -> Marker3D:
	var pb := _group(g, "PhoNgam_B")
	var drop := _mark(pb, "ChoRoi", B_DROP)
	var sea := SandSea.new()
	sea.name = "BienCat"
	sea.tint = B_SAND
	var zs: Array[Rect2] = [Rect2(272, -2, 176, 45)]
	sea.zones = zs
	_add(pb, sea)
	var roofs := _group(pb, "MaiNha")
	for f in ROOFS_B:
		var r := Rooftop.new()
		r.name = f[0]
		r.kind = f[1]
		r.size = Vector2(f[4], f[5])
		r.position = Vector3(f[2], f[6], f[3])
		r.rotation_degrees.y = f[7]
		_add(roofs, r)
	# vách bắc có cát tràn xuống, qua đúng các khoảng phải nhảy
	for q in FALLS_B:
		var sf := SandFalls.new()
		sf.name = q[0]
		sf.cliff = q[1]
		sf.position = Vector3(q[2], 0.0, q[3])
		var ls := PackedVector4Array()
		for l: Vector4 in q[4]:
			ls.append(l)
		sf.lanes = ls
		sf.period = q[5]
		sf.block = q[6]
		_add(pb, sf)
		sf.sea = sf.get_path_to(sea)
	for c in CHESTS_B:
		_chest(pb, c[0], "wood", Vector2(c[1], c[2]), 4, c[3])
	for l in LIFTS_B:
		var tower := Rooftop.new()
		tower.name = "Be_" + String(l[0])
		tower.kind = "roof_s"
		tower.size = Vector2(3.4, 3.4)
		tower.position = Vector3(l[1], ROOF_Y, l[2])
		tower.rotation_degrees.y = l[3]
		_add(roofs, tower)
		var up := SandVortex.new()
		up.name = l[0]
		up.position = tower.position
		up.always = true
		up.height = 9.0                       # cao hơn hẳn mái cao: đứng từ mái trước đã thấy
		up.floor_scale = 0.62
		_add(pb, up)
		up.target_land = up.get_path_to(_mark(pb, "Len_" + String(l[0]), Vector2(l[4], l[5]), 0.05))
	# hang 3: chỗ nghỉ dài nhất trước mái đền
	var fire := Node3D.new()
	fire.name = "BepLua"
	fire.set_script(load("res://components/fx/stylized_fire.gd"))
	fire.set("radius", 0.34)
	fire.set("height", 0.95)
	fire.position = Vector3(406.2, ground(406.2, 24.0) + 0.12, 24.0)
	_add(pb, fire)
	for q: Array in [["BinhMau_1", 359.4, 24.6], ["BinhMau_2", 405.6, 28.8]]:
		var potion := Area3D.new()
		potion.set_script(load("res://components/pickups/health_pickup.gd"))
		potion.name = q[0]
		potion.set("lifetime", 0.0)
		potion.position = Vector3(q[1], ground(q[1], q[2]) + 0.1, q[2])
		_add(pb, potion)
	var fb := _group(pb, "Quai")
	for i in FOES_B.size():
		_foe(fb, FOES_B[i][0], "%s_%d" % [String(FOES_B[i][0]).trim_prefix("desert_").to_pascal_case(), i + 1], FOES_B[i][1], FOES_B[i][2], true)
	# mái đền: hai đợt quái, hạ hết mới mở được rương, mở rương xong cát lấp cầu thang rút xuống
	var at := Vector2(427.0, 20.0)
	var arena := Area3D.new()
	arena.name = "Arena_MaiDen"
	arena.set_script(load("res://components/arena_encounter.gd"))
	arena.position = Vector3(at.x, ROOF_Y, at.y)
	arena.set("title", "Mái đền")
	arena.set("close_delay", 0.0)
	arena.set("wave_delay", 3.0)
	_add(pb, arena)
	var acs := CollisionShape3D.new()
	acs.name = "Vung"
	var abox := BoxShape3D.new()
	abox.size = Vector3(17.0, 6.0, 19.0)
	acs.shape = abox
	acs.position.y = 2.0
	_add(arena, acs)
	for w in [1, 2]:
		var wn := _group(arena, "Wave%d" % w)
		for i in FOES_B4.size():
			var f: Array = FOES_B4[i]
			if f[0] == w:
				_foe(wn, f[1], "%s_%d" % [String(f[1]).trim_prefix("desert_").to_pascal_case(), i + 1], f[2] - at.x, f[3] - at.y, false, 0.0)
	var box := _chest(pb, "Ruong", "silver", Vector2(432.8, 13.0), 8, 0.0)
	var src: Array[NodePath] = [box.get_path_to(arena)]
	box.set("unlock_sources", src)
	# cuối hầm: cầu thang đá đi lên như khu 4 (người dùng yêu cầu 31/12, thay trụ cát). Cát lấp bậc tới khi mở rương
	var foot := StoneStairs.new()
	foot.name = "CauThang_Len"
	foot.way = StoneStairs.Way.UP
	foot.position = Vector3(STAIRS_B.x, ROOF_Y, STAIRS_B.y)
	_add(pb, foot)
	foot.chest = foot.get_path_to(box)
	var mouth := StoneStairs.new()
	mouth.name = "CauThang_Xuong"
	mouth.position = Vector3(STAIRS_6.x, 0.0, STAIRS_6.y)
	_add(pb, mouth)
	foot.partner = foot.get_path_to(mouth)
	mouth.partner = mouth.get_path_to(foot)
	return drop


## Khu 6: mắt bão có Nhân Sư. Hạ xong bão tan: lộ đường lát đi về khe núi phía tây (khu 7 nối tiếp, chưa dựng), rương trong sân mở được
func _build_khu6(g: Node) -> void:
	var k := _group(g, "Khu6")
	var storm := _storm(k, "BaoVay", STORM_6, 3.0)
	storm.eye = EYE_6
	storm.eye_at = K6 - Vector2(STORM_6[0], STORM_6[1])
	storm.lane = LANE_6
	storm.south = 15.5
	storm.max_depth = 6.0
	storm.calm_time = 0.8
	storm.warn_time = 1.2
	storm.blow_damage = 0
	storm.grains = 1700
	_foe(k, "desert_sand_sphinx", "NhanSu", SPHINX_6.x, SPHINX_6.y, true)
	var clear := Node.new()
	clear.name = "HaNhanSu"
	clear.set_script(load("res://components/desert/foe_down_source.gd"))
	_add(k, clear)
	var foes: Array[NodePath] = [clear.get_path_to(k.get_node("NhanSu"))]
	clear.set("foes", foes)
	storm.calm_source = storm.get_path_to(clear)
	var box := _chest(k, "Ruong", "silver", CHEST_6, 10, -12.0)
	var src: Array[NodePath] = [box.get_path_to(clear)]
	box.set("unlock_sources", src)
	box.set("locked_hint", "Hạ Nhân Sư trước đã!")
	for i in GEMS_6.size():
		var a := Area3D.new()
		a.set_script(load("res://components/pickups/amber_pickup.gd"))
		a.name = "Ngoc_%d" % (i + 1)
		a.set("magnet", true)
		a.set("magnet_radius", 2.6)
		a.position = Vector3(GEMS_6[i].x, ground(GEMS_6[i].x, GEMS_6[i].y) + 0.7, GEMS_6[i].y)
		_add(k, a)


## Khu 7: bãi đánh tổng hợp trước Kim Tự Tháp. Ba đợt quái đông dần, dùng Quạt hất xuống hố hoặc vào xương rồng; hạ hết thì trụ cát tự mọc, lên thềm
## có rương, chỗ nghỉ rồi tới cửa vào màn boss
func _build_khu7(g: Node) -> void:
	var k := _group(g, "Khu7")
	for p in PITS_7:
		_pit(k, p[0], Vector2(p[1], p[2]), p[3], p[4], SandPit.Kind.PIT)
	for c in CACTI_7:
		var sp := SandCactus.new()
		sp.name = c[0]
		sp.position = Vector3(c[1], 0, c[2])
		sp.size = c[3]
		sp.rotation_degrees.y = c[4]
		sp.mound = false
		_add(k, sp)
	var arena: Area3D
	for ai in ARENAS_7.size():
		var ar: Array = ARENAS_7[ai]
		var at := Vector2(ar[2], ar[3])
		arena = Area3D.new()
		arena.name = ar[0]
		arena.set_script(load("res://components/arena_encounter.gd"))
		arena.position = Vector3(at.x, 0.0, at.y)
		arena.set("title", ar[1])
		arena.set("close_delay", 0.0)
		arena.set("wave_delay", 2.4)
		_add(k, arena)
		var acs := CollisionShape3D.new()
		acs.name = "Vung"
		var abox := BoxShape3D.new()
		abox.size = Vector3(ar[4], 6.0, ar[5])
		acs.shape = abox
		acs.position.y = 2.0
		_add(arena, acs)
		for w in [1, 2]:
			var mine := range(FOES_7.size()).filter(func(i: int) -> bool: return FOES_7[i][0] == ai and FOES_7[i][1] == w)
			if mine.is_empty():
				continue
			var wn := _group(arena, "Wave%d" % w)
			for i: int in mine:
				var f: Array = FOES_7[i]
				_foe(wn, f[2], "%s_%d" % [String(f[2]).trim_prefix("desert_").to_pascal_case(), i + 1], f[3] - at.x, f[4] - at.y, false, 0.0)
	var land := _mark(k, "ChoDap", LAND_7, 0.05)
	var lift := Node3D.new()
	lift.name = "Loc"
	lift.set_script(load("res://components/desert/sand_vortex.gd"))
	lift.position = Vector3(LIFT_7.x, ground(LIFT_7.x, LIFT_7.y), LIFT_7.y)
	lift.set("tint", Color(1.0, 0.95, 0.88))
	_add(k, lift)
	lift.set("target_land", lift.get_path_to(land))
	var src: Array[NodePath] = [lift.get_path_to(arena)]
	lift.set("sources", src)
	for c in CHESTS_7:
		_chest(k, c[0], c[1], Vector2(c[2], c[3]), c[4], c[5])
	for i in POTIONS_7.size():
		var potion := Area3D.new()
		potion.set_script(load("res://components/pickups/health_pickup.gd"))
		potion.name = "BinhMau_%d" % (i + 1)
		potion.set("lifetime", 0.0)
		potion.position = Vector3(POTIONS_7[i].x, ground(POTIONS_7[i].x, POTIONS_7[i].y) + 0.1, POTIONS_7[i].y)
		_add(k, potion)
	for i in GEMS_7.size():
		var a := Area3D.new()
		a.set_script(load("res://components/pickups/amber_pickup.gd"))
		a.name = "Ngoc_%d" % (i + 1)
		a.set("magnet", true)
		a.set("magnet_radius", 2.6)
		a.position = Vector3(GEMS_7[i].x, ground(GEMS_7[i].x, GEMS_7[i].y) + 0.7, GEMS_7[i].y)
		_add(k, a)
	# lên thềm thì camera lùi ra, thấy cả mặt tiền
	var view := Area3D.new()
	view.name = "TamNhin"
	view.set_script(load("res://components/swamp/view_zone.gd"))
	view.set("size", Vector3(40.0, 8.0, 20.0))
	view.set("tilt", 0.0)
	view.set("zoom", VIEW_7)
	view.set("no_fall", false)
	view.position = Vector3(143.0, TIER_H + 4.0, TIER_7 - 11.4)
	_add(k, view)
	var goal := Area3D.new()
	goal.name = "CuaBoss"
	goal.position = Vector3(PYRAMID_7.x, TIER_H, PYRAMID_7.y)
	goal.collision_layer = 0
	goal.collision_mask = 3
	goal.set_script(load("res://components/pyramid_boss_portal.gd"))
	goal.set("target_scene_path", "res://levels/desert/pyramid_boss_room.tscn")
	goal.set("target_portal", "SpawnPoint")
	goal.set("one_way", true)
	goal.set("transition_message", "Bước vào Lăng Mộ Pharaoh...")
	_add(k, goal)
	var gcs := CollisionShape3D.new()
	gcs.name = "Vung"
	var gbox := BoxShape3D.new()
	gbox.size = Vector3(3.6, 4.0, 2.0)
	gcs.shape = gbox
	gcs.position = Vector3(0.0, 2.0, -1.2)
	_add(goal, gcs)


## Chỉ để test trong editor: bắt đầu ở khu bất kỳ (Inspector `start_at` của node DebugStart) + danh sách khu của bảng F1
func _build_debug_start() -> void:
	var at := func(x: float, z: float) -> Vector3: return Vector3(x, maxf(ground(x, z), 0.0) + 0.3, z)
	var d := DebugStart.new()
	d.name = "DebugStart"
	d.points = [
		["1 Chỗ xuất phát (chơi từ đầu)", "Checkpoint_1"],
		["1 Trước cơn bão (vào bão thì quái mới ra)", at.call(36.0, 168.0)],
		["1 Quái trồi lên ngay", at.call(39.6, 167.5), "Gameplay/Khu1/GioLatCat", "trigger"],
		["1 Bãi sập ngay – khỏi đánh", at.call(SINK.x - 9.5, SINK.y + 1.0), "Gameplay/Khu1/BaiLun", "debug_sink"],
		["A Phố ngầm (rương, lốc)", "Checkpoint_A"],
		["2 Miệng giếng", "Checkpoint_2"],
		["2 Đẩy quái xuống hố (gió làm mẫu)", at.call(LAND_K2.x, LAND_K2.y)],
		["2 Bãi xương (quái, ba hố)", at.call(163.0, 165.2)],
		["3 Chân vách (lốc)", "Checkpoint_3"],
		["3 Lưng chừng vách", at.call(191.0, 122.0)],
		["3 Đỉnh vách (cửa hầm)", "Checkpoint_3c"],
		["4 Hầm dài – phòng quái đầu", at.call(311.0, 101.0)],
		["4 Hầm dài – phòng nghỉ trước tinh anh", "Checkpoint_4b"],
		["5 Nhảy đá trên vực bão (parkour)", "Checkpoint_5"],
		["5 Bờ bên kia vực (giếng xuống khu phố)", "Checkpoint_5b"],
		["B Mái nhà đầu tiên (rơi từ giếng xuống)", "Checkpoint_B"],
		["B Dòng cát tràn đầu tiên", "Checkpoint_B2"],
		["B Ba làn sóng cát", "Checkpoint_B3"],
		["B Hang nghỉ trước mái đền", "Checkpoint_B4"],
		["6 Đường lên sân Nhân Sư (vừa lên khỏi hầm)", at.call(215.6, 62.8)],
		["6 Sân Nhân Sư (tinh anh thứ hai)", "Checkpoint_6"],
		["7 Đường lên Kim Tự Tháp (bãi đầu)", "Checkpoint_7"],
		["7 Bãi giữa", at.call(136.6, -14.4)],
		["7 Chỗ nghỉ trước sân lớn", "Checkpoint_7b"],
		["7 Thềm Kim Tự Tháp (cửa boss)", "Checkpoint_7c"],
	]
	_add(_root, d)


func _chest(parent: Node, n: String, kind: String, at: Vector2, gems: int, yaw: float) -> Node3D:
	var c := (load("res://entities/objects/chests/%s_chest.tscn" % kind) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	c.name = n
	c.position = Vector3(at.x, ground(at.x, at.y), at.y)
	c.rotation_degrees.y = yaw
	c.set("amber", gems)
	c.set("heal", false)
	c.set("magnet", true)
	_add(parent, c)
	return c


func _pit(parent: Node, n: String, at: Vector2, r: float, d: float, kind: SandPit.Kind) -> SandPit:
	var p := SandPit.new()
	p.name = n
	p.position = Vector3(at.x, tier(at), at.y)
	p.kind = kind
	p.radius = r
	p.depth = d
	_add(parent, p)
	return p


static func _in_storm(p: Vector2, s: Array) -> bool:
	var q := (p - Vector2(s[0], s[1])).rotated(deg_to_rad(s[4]))
	return absf(q.x) < s[2] * 0.5 - 1.0 and absf(q.y) < s[3] * 0.5


func _storm(parent: Node, n: String, s: Array, soft := 1.5) -> SandStormZone:
	var z := SandStormZone.new()
	z.name = n
	z.position = Vector3(s[0], tier(Vector2(s[0], s[1])), s[1])
	z.size = Vector2(s[2], s[3])
	z.rotation.y = deg_to_rad(s[4])
	z.soft = soft
	if s[2] > 30.0:
		z.grains = 900
	_add(parent, z)
	return z


# ================================================================ cỏ, sỏi, bụi rải quanh rìa
func _build_decor() -> void:
	var root := Node3D.new()
	root.name = "Decor"
	var parts := {}
	var xfs := {}
	var busy: Array[Vector2] = []
	for set_ in [PROPS_1, PROPS_2, PROPS_3, PROPS_4, PROPS_6]:
		for p in set_:
			var at := Vector2(p[1], p[2])
			busy.append(OLD_SPOTS.get(at, at))
	busy.append(Vector2(189.4, 169.6))
	for v in CACTI_1:
		busy.append(Vector2(v[1], v[2]))
	for k in 4:
		busy.append(STAIRS_4 + Vector2(0, 1.5 - 2.2 * k))
		busy.append(STAIRS_6 + Vector2(0, 1.5 - 2.2 * k))
	busy.append_array([OUT_4[0], OUT_4[1], CHEST_2, Vector2(102.6, 52.6), Vector2(99.4, 82.8), Vector2(98.0, 82.8)])
	for v in GEMS_5:
		busy.append(Vector2(v[0], v[1]))
	for v in VORTEX_3:
		busy.append(Vector2(v[0], v[1]))
		busy.append(Vector2(v[2], v[3]))
	# [scene, số lượng, rìa trong, rìa ngoài, cỡ nhỏ, cỡ lớn]
	var kinds := [
		["edge_tumble", 49, -2.6, 0.3, 0.5, 0.9],
		["edge_agave", 86, -1.6, 9.0, 0.7, 1.2],
		["cactus_prickly", 49, 1.8, 11.0, 0.9, 1.4],
		["edge_saguaro_a", 20, 2.2, 12.0, 0.8, 1.15],
		["edge_saguaro_b", 46, 0.9, 7.0, 0.62, 0.86],
		["cactus_cluster", 34, 0.0, 9.0, 0.7, 1.1],
	]
	busy.append_array([CHEST_6, Vector2(215.6, 62.8), Vector2(186.0, 50.6), Vector2(148.4, 18.4)])
	for zone in 4:
		_scatter_zone = zone
		_old7 = zone < 3
		if zone == 3:
			_drop_changed(xfs)
			_rng.seed = 707
			for p in PROPS_7:
				busy.append(Vector2(p[1], p[2]))
			for v in CACTI_7:
				busy.append(Vector2(v[1], v[2]))
			for v: Vector2 in [Vector2(135.1, -97.4), Vector2(136.6, -95.4), Vector2(149.4, -95.4), Vector2(150.9, -97.4)]:
				busy.append(v)
			busy.append_array([LIFT_7, LIFT_7 + Vector2(1.5, 1.0), LAND_7, Vector2(153.2, 15.0), Vector2(142.0, -45.4), Vector2(152.0, -92.6)])
			for v: Vector2 in POTIONS_7:
				busy.append(v)
			for v in CHESTS_7:
				busy.append(Vector2(v[2], v[3]))
		if zone == 2:
			_rng.seed = 606
		if zone == 1:
			_rng.seed = 505
		_scatter(kinds, xfs, parts, busy)
		_edge_clusters(xfs, parts, busy)
	_clean_decor(xfs, parts)
	# cây, đá nằm ngoài phần địa hình còn giữ thì bỏ
	var all := 0
	var left := 0
	for key: String in xfs.keys():
		all += xfs[key].size()
		xfs[key] = (xfs[key] as Array).filter(func(x: Transform3D) -> bool: return _kept(Vector2(x.origin.x, x.origin.z)))
		left += xfs[key].size()
		if xfs[key].is_empty():
			xfs.erase(key)
	print("  cỏ / đá không lên hình đã bỏ: %d / %d" % [all - left, all])
	var id := 0
	for key: String in xfs:
		var path := key.split("|")[0]
		for part in parts[path]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _tone_mesh(part[0])
			mm.instance_count = xfs[key].size()
			for i in mm.instance_count:
				mm.set_instance_transform(i, xfs[key][i] * (part[1] as Transform3D))
			var mi := MultiMeshInstance3D.new()
			mi.name = "%s_%d" % [path.get_file().get_basename(), id]
			mi.multimesh = mm
			mi.material_override = _tone(part[2]) if part[2] else null
			if not path.contains("edge_") or path.contains("edge_rubble"):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			id += 1
			root.add_child(mi)
			mi.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	ResourceSaver.save(ps, OUT_DECOR, ResourceSaver.FLAG_COMPRESS)
	var inst := (load(OUT_DECOR) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	_add(_root, inst)
	print("  cỏ / đá rải: %d cụm" % id)


## Lọc đồ rải sau khi xếp (01/01/2027): cây đá cắm vào vách, treo ngoài mép vách, hoặc lấn vào đồ lớn / vào nhau thì xê ra, không xê được thì bỏ.
## Không dùng `_rng` nên chỗ các cây khác giữ nguyên. Thứ tự nhường chỗ: loại đứng sau nhường loại đứng trước
const RANK := ["edge_rock_a", "edge_rock_b", "edge_saguaro_a", "edge_saguaro_b", "cactus_prickly", "cactus_cluster", "edge_agave", "edge_bush", "edge_bush_dry", "edge_tumble", "edge_rubble"]

func _clean_decor(xfs: Dictionary, parts: Dictionary) -> void:
	# khung từng món đồ lớn, theo trục của chính nó
	var solid := []
	for g in [_root.get_node("Props"), _root.get_node("Gameplay")]:
		for n: Node in g.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var own := String(_root.get_path_to(mi))
			if mi.mesh == null or own.contains("GiantRibcage") or own.contains("CourtFloor") or own.contains("PhoNgam") or own.contains("Ham_B1"):
				continue
			var xf := mi.transform
			var q := mi.get_parent()
			while q and q != _root:
				if q is Node3D:
					xf = (q as Node3D).transform * xf
				q = q.get_parent()
			var box := mi.mesh.get_aabb()
			if (xf * box).size.length() < 60.0:
				solid.append([xf.affine_inverse(), box, xf.basis.get_scale().x, xf.origin])
	for v: Array in [[STAIRS_4, 2.6, 6.0], [STAIRS_6, 2.6, 6.0]]:                # cầu thang dựng lúc chạy, chưa có lưới
		solid.append([Transform3D(Basis.IDENTITY, Vector3(-v[0].x, 0, -v[0].y)), AABB(Vector3(-v[1], -5, -v[2]), Vector3(v[1] * 2.0, 12, v[2] + 1.2)), 1.0, Vector3(v[0].x, 0, v[0].y)])
	var all := []
	for key: String in xfs:
		var path := key.split("|")[0]
		var kind := path.get_file().get_basename().trim_suffix("_mesh")
		var pts := _sample(path, parts)
		for xf: Transform3D in xfs[key]:
			all.append([RANK.find(kind), key, xf, pts, kind])
	all.sort_custom(func(a, b): return a[0] < b[0])
	_old7 = false
	for key: String in xfs:
		xfs[key] = []
	var grid := {}
	var moved := 0
	var gone := {}
	for it in all:
		var xf: Transform3D = it[2]
		var ok := false
		var away := _away(xf.origin)
		for step in [Vector2.ZERO, away * 0.4, away * 0.8, away * 1.2, away * 1.7, away.rotated(0.9) * 0.9, away.rotated(-0.9) * 0.9, away * -0.8]:
			var to := xf
			to.origin.x += step.x
			to.origin.z += step.y
			if step != Vector2.ZERO:
				to.origin.y += _t.height_at(to.origin.x, to.origin.z) - _t.height_at(xf.origin.x, xf.origin.z)
				if edge(Vector2(to.origin.x, to.origin.z)) < minf(edge(Vector2(xf.origin.x, xf.origin.z)), 0.0) - 0.9:      # đừng đẩy ra giữa lối đi
					continue
			if _sits(to, it[3], it[4]) and _clear_of(to, it[3], it[0], solid, grid):
				ok = true
				moved += int(step != Vector2.ZERO)
				xfs[it[1]].append(to)
				var c := Vector2i(floori(to.origin.x / 4.0), floori(to.origin.z / 4.0))
				if not grid.has(c):
					grid[c] = []
				grid[c].append([to.origin, _wide(to, it[3]), it[0]])
				break
		if not ok:
			gone[it[4]] = gone.get(it[4], 0) + 1
	print("  lọc đồ rải: %d cây, xê %d, bỏ %s" % [all.size(), moved, gone])


## Vài chục đỉnh tiêu biểu của một loại cây đá
func _sample(path: String, parts: Dictionary) -> PackedVector3Array:
	var v := PackedVector3Array()
	for part in parts[path]:
		for q: Vector3 in (part[0] as Mesh).get_faces():
			v.append((part[1] as Transform3D) * q)
	var out := PackedVector3Array()
	for i in range(0, v.size(), maxi(1, v.size() / 160)):
		out.append(v[i])
	return out


## Nửa bề ngang nhìn từ trên xuống
func _wide(xf: Transform3D, pts: PackedVector3Array) -> float:
	var sum := 0.0
	for q in pts:
		var w := xf.basis * q
		sum += Vector2(w.x, w.z).length()
	return sum / pts.size() * 1.25


## Hướng rời chân vách (xuống dốc) hoặc lùi khỏi mép vách
func _away(p: Vector3) -> Vector2:
	var g := Vector2.ZERO
	for i in 12:
		var d := Vector2.from_angle(TAU * i / 12.0)
		g += d * clampf(p.y - _t.height_at(p.x + d.x * 1.2, p.z + d.y * 1.2), -2.0, 2.0)
	if p.y > 1.5 and g.length() > 0.5:          # đang ở trên mép: lùi vào trong
		g = -g
	return g.normalized() if g.length() > 0.2 else Vector2.from_angle(p.x * 7.0)


## Đứng trên đất: thân không chìm trong vách, chân không hở ra ngoài mép
func _sits(xf: Transform3D, pts: PackedVector3Array, kind: String) -> bool:
	var lo := INF
	var hi := -INF
	for q in pts:
		var y := (xf * q).y
		lo = minf(lo, y)
		hi = maxf(hi, y)
	var tall := hi - lo
	var sunk := 0
	var upper := 0
	var hang := 0
	var foot := 0
	for q in pts:
		var w := xf * q
		var h := _t.height_at(w.x, w.z)
		if w.y > lo + tall * 0.35:
			upper += 1
			sunk += int(h - w.y > 0.06)
		if w.y < lo + clampf(tall * 0.2, 0.12, 0.2):
			foot += 1
			hang += int(w.y - h > 0.28)
	return sunk <= upper * (0.22 if kind.contains("rubble") or kind.contains("rock") else 0.06) and hang <= foot * 0.3


func _clear_of(xf: Transform3D, pts: PackedVector3Array, rank: int, solid: Array, grid: Dictionary) -> bool:
	var r := _wide(xf, pts)
	for s in solid:
		if (s[3] as Vector3).distance_squared_to(xf.origin) > 400.0:
			continue
		var at: Vector3 = (s[0] as Transform3D) * (xf.origin + Vector3.UP * 0.25)
		if (s[1] as AABB).grow(r * 0.8 / float(s[2])).has_point(at):
			return false
	var c := Vector2i(floori(xf.origin.x / 4.0), floori(xf.origin.z / 4.0))
	for i in range(-1, 2):
		for j in range(-1, 2):
			for o: Array in grid.get(c + Vector2i(i, j), []):
				var near := (o[0] as Vector3).distance_to(xf.origin) / (r + float(o[1]))
				var soft: bool = rank >= 7 and (int(o[2]) < 2 or int(o[2]) >= 7)      # bụi, cỏ lăn, đất vụn nép sát đá thì được; mọc xuyên xương rồng thì không
				if near < (0.55 if soft else 0.85):
					return false
	return true


## Khu 5 (góc tây bắc) rải riêng bằng dãy số riêng: sửa bố cục khu 5 thì cây đá các khu khác không bị xếp lại
const DECOR_5 := Rect2(-10.0, -6.0, 156.0, 118.0)
const DECOR_6 := Rect2(140.0, -10.0, 84.0, 83.0)      # khu 6 cũng rải riêng
const DECOR_Z0 := 40.0
var _scatter_zone := 0


## Một chỗ ngẫu nhiên trong phần đang rải (0 = cả map trừ khu 5, 1 = khu 5)
## Cây đá của khu 5, 6 đứng đúng chỗ khu 7 vừa khoét / nâng thì bỏ
func _drop_changed(xfs: Dictionary) -> void:
	for key: String in xfs:
		xfs[key] = (xfs[key] as Array).filter(func(x: Transform3D) -> bool:
			var p := Vector2(x.origin.x, x.origin.z)
			if not RECT_7.grow(-1.0).has_point(p):
				return true
			_old7 = true
			var was := edge(p)
			_old7 = false
			return absf(_t_old.height_at(p.x, p.y) - _t.height_at(p.x, p.y)) < 0.05 and absf(edge(p) - was) < 0.05)


func _any_spot() -> Vector2:
	if _scatter_zone == 3:
		return Vector2(_rng.randf_range(106.0, 172.0), _rng.randf_range(-126.0, 22.0))
	if _scatter_zone == 1:
		return Vector2(_rng.randf_range(55.0, 144.0), _rng.randf_range(DECOR_5.position.y, 100.0))
	if _scatter_zone == 2:
		return Vector2(_rng.randf_range(DECOR_6.position.x, X1 - 2), _rng.randf_range(DECOR_6.position.y, DECOR_6.end.y))
	return Vector2(_rng.randf_range(X0 + 2, DECOR_X1 - 2), _rng.randf_range(DECOR_Z0 + 2, Z1 - 2))


func _scatter_count(n: int) -> int:
	return ceili(n * [1.0, 0.22, 0.27, 0.5][_scatter_zone])


func _scatter(kinds: Array, xfs: Dictionary, parts: Dictionary, busy: Array[Vector2]) -> void:
	for kd in kinds:
		var ours := String(kd[0]).begins_with("edge_")
		var path := KIT + String(kd[0]) + "_mesh.res" if ours else OBJ + String(kd[0]) + ".tscn"
		if not parts.has(path):
			parts[path] = [[load(path), Transform3D.IDENTITY, null]] if ours else _parts(path)
		var got := 0
		for tries in _scatter_count(kd[1]) * 60:
			if got >= _scatter_count(kd[1]):
				break
			var p := _any_spot()
			if _scatter_zone == 0 and (DECOR_5.has_point(p) or DECOR_6.has_point(p)):
				continue
			var d := edge(p)
			if _scatter_zone == 3 and (d < -1.3 or _off7(p)):
				continue
			if d < kd[2] or d > kd[3] or d < 0.0 and (_scatter_zone == 2 and p.y < 43.0 and d < -1.5 or _in_storm(p, STORM_1) or _in_storm(p, STORM_K2) or gorge(p) > 0.0):
				continue
			if p.x < SEAM and p.y > 124.0 and _rng.randf() < (0.7 if d < 0.6 else 0.4):      # khu 1 thoáng: bớt cỏ, đá, bụi
				continue
			if not _spot_ok(p, busy):
				continue
			var y := _rh(p.x, p.y)
			# phía nam giữ thấp cho khỏi che Foxy
			if String(kd[0]) in ["edge_saguaro_a", "cactus_prickly"] and edge(p + Vector2(0, -4)) < 0.0:
				continue
			got += 1
			var s := _rng.randf_range(kd[4], kd[5])
			var xf := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, y - 0.06 * s, p.y))
			var key := "%s|%d_%d" % [path, floori(p.x / 40.0), floori(p.y / 40.0)]
			if not xfs.has(key):
				xfs[key] = []
			xfs[key].append(xf)


## Chỗ không rải đồ của khu 7: trong thân Kim Tự Tháp, mép vách thềm, miệng hố
func _off7(p: Vector2) -> bool:
	return p.y < PYRAMID_7.y + 1.2 and absf(p.x - PYRAMID_7.x) < 23.0 or absf(p.y - tier7_line(p.x)) < 1.4 \
			or PITS_7.any(func(q: Array) -> bool: return p.distance_to(Vector2(q[1], q[2])) < float(q[3]) + 1.4)


## Chỗ này đặt cây / đá được không (tránh đồ có sẵn, hố, giếng, mép vách, dốc đứng)
func _spot_ok(p: Vector2, busy: Array[Vector2]) -> bool:
	if minf(absf(p.y - tier_line(0, p.x)), absf(p.y - tier_line(1, p.x))) < 1.4 or p.x < TIER_W_X + 2.0 and absf(p.y - tier_w(p.x)) < 1.4:
		return false
	var y := _rh(p.x, p.y)
	if maxf(absf(_rh(p.x + 0.6, p.y) - y), absf(_rh(p.x, p.y + 0.6) - y)) > 0.55 or y < -0.6 or ((p - SINK) / SINK_R).length() < 1.05:
		return false
	for b in busy:
		if b.distance_to(p) < 2.0:
			return false
	for pit in PITS:
		if p.distance_to(Vector2(pit[1], pit[2])) < pit[3] + 1.4:
			return false
	return WELLS.all(func(w: Vector2) -> bool: return p.distance_to(w) >= 5.0)


## Bụi cây, đá phân tầng, đất đá vụn (26/12): mọc thành CỤM – đá làm lõi, bụi nép bên, đất vụn vãi quanh chân – chừa khoảng trống giữa các cụm.
## [số cụm, rìa trong, rìa ngoài, hai cụm cách nhau, cỡ nhỏ, cỡ lớn]
const CLUSTERS := [[190, -1.3, 0.5, 3.9, 0.62, 0.98], [280, 2.0, 12.0, 4.6, 0.95, 1.5]]


func _edge_clusters(xfs: Dictionary, parts: Dictionary, busy: Array[Vector2]) -> void:
	for n in ["edge_bush", "edge_bush_dry", "edge_rock_a", "edge_rock_b", "edge_rubble"]:
		parts[KIT + n + "_mesh.res"] = [[load(KIT + n + "_mesh.res"), Transform3D.IDENTITY, null]]
	for c in CLUSTERS:
		var made: Array[Vector2] = []
		for tries in _scatter_count(c[0]) * 60:
			if made.size() >= _scatter_count(c[0]):
				break
			var p := _any_spot()
			if _scatter_zone == 0 and (DECOR_5.has_point(p) or DECOR_6.has_point(p)):
				continue
			var d := edge(p)
			if _scatter_zone == 3 and _off7(p):
				continue
			if d < c[1] or d > c[2] or made.any(func(q: Vector2) -> bool: return q.distance_to(p) < c[3]) or not _spot_ok(p, busy):
				continue
			if p.x < SEAM and p.y > 124.0 and d < 1.0 and _rng.randf() < 0.45:
				continue
			made.append(p)
			var s := _rng.randf_range(c[4], c[5])
			var kind := _rng.randf()
			var a := _rng.randf() * TAU
			var bushes := 1 + int(_rng.randf() < 0.5)
			if kind < 0.6:
				_drop(xfs, "edge_rock_a" if _rng.randf() < 0.45 else "edge_rock_b", p, s, c, busy)
			elif kind < 0.85:
				bushes += 1
				_drop(xfs, "edge_bush", p, s * 1.1, c, busy)
			else:
				bushes = 0
				_drop(xfs, "edge_rock_b", p, s * 0.7, c, busy)
			for i in bushes:
				a += _rng.randf_range(1.2, 2.4)
				_drop(xfs, "edge_bush_dry" if _rng.randf() < 0.38 else "edge_bush", p + Vector2.from_angle(a) * s * _rng.randf_range(1.25, 1.75), s * _rng.randf_range(0.7, 1.1), c, busy)
			_drop(xfs, "edge_rubble", p + Vector2.from_angle(a + 2.0) * s * 1.1, s * _rng.randf_range(0.8, 1.1), c, busy)


## Đặt một món của cụm, nghiêng theo mặt đất. Đá không được lấn vào chỗ đi lại (không có va chạm)
func _drop(xfs: Dictionary, n: String, p: Vector2, s: float, c: Array, busy: Array[Vector2]) -> void:
	var d := edge(p)
	if d < (-0.45 if n.contains("rock") else float(c[1]) - 0.7) or d > float(c[2]) + 1.0 or not _spot_ok(p, busy):
		return
	var y := _rh(p.x, p.y)
	var up := Vector3(_rh(p.x - 0.4, p.y) - _rh(p.x + 0.4, p.y), 0.8, _rh(p.x, p.y - 0.4) - _rh(p.x, p.y + 0.4)).normalized()
	up = Vector3.UP.lerp(up, 1.0 if n == "edge_rubble" else 0.5).normalized()
	var x := up.cross(Vector3.BACK).normalized()
	var b := Basis(x, up, x.cross(up)) * Basis(Vector3.UP, _rng.randf() * TAU)
	var key := "%s|%d_%d" % [KIT + n + "_mesh.res", floori(p.x / 40.0), floori(p.y / 40.0)]
	if not xfs.has(key):
		xfs[key] = []
	xfs[key].append(Transform3D(b.scaled(Vector3.ONE * s), Vector3(p.x, y - 0.03 * s, p.y)))


## Cây xanh hơn, đá mép ốc đảo bớt vàng – cho khớp bảng màu của map (chỉ đồ rải, vật liệu gốc giữ nguyên)
const TONES := {"olive": Color(0.50, 0.95, 0.65), "ochre": Color(0.50, 0.92, 0.60), "agave_blade": Color(0.60, 0.95, 0.75), "prickly_pad": Color(0.60, 0.95, 0.70),
		"_body": Color(0.60, 0.95, 0.70), "oasis_wet": Color(0.78, 0.62, 0.50), "oasis_moss": Color(0.70, 0.80, 0.55)}
var _toned := {}


func _tone(m: Material) -> Material:
	var sm := m as StandardMaterial3D
	if sm == null:
		return m
	if not _toned.has(sm):
		_toned[sm] = sm
		for k: String in TONES:
			if sm.resource_name.contains(k):
				var c := sm.duplicate() as StandardMaterial3D
				c.albedo_color = sm.albedo_color * (TONES[k] as Color)
				_toned[sm] = c
				break
	return _toned[sm]


## Vật liệu nằm trong mesh: có cái nào cần đổi màu thì nhân bản mesh (mỗi loại một lần)
func _tone_mesh(mesh: Mesh) -> Mesh:
	if not _toned.has(mesh):
		var out := mesh
		for i in mesh.get_surface_count():
			var a := mesh.surface_get_material(i)
			var b := _tone(a) if a else null
			if b != a:
				if out == mesh:
					out = mesh.duplicate() as Mesh
				out.surface_set_material(i, b)
		_toned[mesh] = out
	return _toned[mesh]


func _parts(path: String) -> Array:
	var inst := (load(path) as PackedScene).instantiate() as Node3D
	var out := []
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.visible:
			continue
		var xf := mi.transform
		var p := mi.get_parent()
		while p and p != inst:
			if p is Node3D:
				xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var mat: Material = mi.material_override
		if mat == null and mi.get_surface_override_material_count() > 0:
			mat = mi.get_surface_override_material(0)
		out.append([mi.mesh, xf, mat])
	inst.free()
	return out


# ----------------------------------------------------------------
func _group(parent: Node, n: String) -> Node3D:
	var g := Node3D.new()
	g.name = n
	_add(parent, g)
	return g


func _add(parent: Node, c: Node) -> void:
	parent.add_child(c)
	c.owner = _root
