class_name ForestV2Layout
extends RefCounted

## Bố cục map rừng mới (bản phác v6, 11/2026; RÚT GỌN 12/2026 (v3: bãi thỏ / bãi ong / thung lũng thu nhỏ, Mạch gió Sylph) – Ngã ba sát Bãi hoa ong, Thung lũng sát Ngã ba,
## một lối xuống Thung lũng + hầm rễ quay về, vực cầu treo hẹp lại, cụm đấu trường dời tây) dạng DỮ LIỆU – tools/forest_v2_builder.gd đọc bảng này,
## làm mượt (Catmull-Rom), làm gồ ghề mép rồi rải thành lưới ô 2 × 2 m.
## Muốn sửa hình map: sửa số ở đây rồi dựng lại (tools/build_forest_v2.gd). Ảnh xem nhanh lưới ô: debug_png.
##
## TỌA ĐỘ: mét thế giới, x tây → đông, z bắc → nam (camera nhìn từ phía nam) – khớp với bản phác v6.
## Độ cao `h` tính theo ô (2 m): mặt đất y = 2h + 1. Mỗi khu phẳng; chỉ đổi độ cao ở cửa khu (bậc thang).
##   ① Bìa rừng h0 · ② Bãi hoa ong h1 · Ngã ba h2 · ③ Thung lũng h0 · ④ Rừng trăng h4 · ⑤ Đấu trường h4
## Thứ tự rải: đường mòn → khu (bãi trống) → cụm cây trong bãi → nước → vực → bậc thang (sau ghi đè trước).

## Viền đảo (ngoài viền = vách đá mép bản đồ). Các điểm được làm mượt + gồ ghề.
const LAND := [[-14, 62], [-16, 30], [-20, 2], [-6, -20], [30, -26], [60, -22], [74, -38], [102, -40], [138, -44],
	[164, -34], [190, -10], [194, 30], [176, 44], [152, 56], [142, 70], [140, 96], [128, 114], [110, 124], [90, 130],
	[70, 138], [40, 140], [20, 146], [0, 146], [-12, 132], [-18, 104], [-18, 82]]

## Khu / bãi trống: [tên, h, tâm x, tâm z, bán kính x, bán kính z, hạt gồ ghề]
const ZONES := [
	["Z1_Spawn", 0, 10, 136, 8, 6, 11],
	["Z1", 0, 28, 112, 14, 9, 1],            # 12/2026 v3: bãi thỏ thu nhỏ (trước 20 × 12)
	["Z2", 1, 32, 84, 16, 10, 2],            # 12/2026 v3: bãi hoa ong thu nhỏ (trước 22 × 14)
	["NgaBa", 2, 66, 74, 11, 9, 3],
	["Z3", 0, 94, 96, 20, 13, 4],            # 12/2026 v3: thung lũng thu nhỏ (trước 27 × 20), sát Ngã ba
	["Z3_Cave", 0, 108, 80, 4, 3, 5],        # hang sóc: hốc mép bắc thung lũng
	["Z3_VentNook", 0, 120, 89, 5, 4, 20],   # hõm Mạch gió Sylph cạnh chân thác (lối tắt bay về Ngã ba)
	["Z4_Entry", 4, 68, 44, 8, 6, 6],
	["Z4_Nook", 4, 25, 24, 8, 5, 7],
	["Z4_Wolves", 4, 46, 0, 19, 9, 8],
	["Z5", 4, 138, 16, 19, 16, 9],
	["Smith", 4, 148, -12, 9, 5, 10],
	["TreeGlade", 4, 144, -33, 10, 9, 12],    # bãi Cổ thụ Mẹ cuối map: lửa trại, thợ rèn, checkpoint trước cây – hốc cây là đường hầm sang màn boss
	["H1_Glade", 1, 2, 84, 10, 13, 13],
	["H2_Tower", 4, 179, 2.5, 12, 12, 16],   # khu ẩn H2 (Súng) – cao nguyên bên kia vực (đầu cầu kéo ở mép nam)
	["H2_Range", 4, 169, -3, 7, 10, 17],     # trường bắn phía tây cao nguyên (bệ gỗ ở mép nam, bia phía bắc)
	["H2_North", 4, 183, -6, 7, 5, 18],      # nền tháp canh góc đông bắc
	["H2_Rim", 4, 179, 26.3, 5, 2.6, 19],    # bãi nhỏ mép nam vực H2 (đầu cầu kéo bên này: mố + đèn + biểu tượng Súng)
]

## Đảo giữa nước (tô SAU nước): [tên, h, tâm x, tâm z, bán kính x, bán kính z, hạt gồ ghề] – hiện chưa dùng
const ISLANDS := []

## Vùng chữ nhật đi được (không gồ ghề): [tên, h, x0, z0, x1, z1] – mê cung (tường bụi do builder sinh ở bước 4)
const RECTS := [
	["Z4_Maze", 4, 22, 30, 58, 54],   # mê cung 6 × 4 ô lớn (6 m) – tường cây do ForestV2Gameplay.apply_maze sinh
]

## Đường mòn: [tên, h, bề rộng (m), điểm...]. Đường qua chỗ đổi độ cao được chia làm 2 đoạn nối bằng bậc thang.
const PATHS := [
	["P_Spawn", 0, 6.0, [[10, 131], [12, 125], [16, 119]]],
	["P_12a", 0, 6.0, [[32, 106], [32, 100], [32, 98]]],
	["P_12b", 1, 6.0, [[32, 95], [32, 93]]],
	["P_2N_a", 1, 7.0, [[46, 84], [52, 81]]],
	["P_2N_b", 2, 7.0, [[55, 80], [60, 78]]],
	# Ngã ba → ③: lối DUY NHẤT xuống Thung lũng; quay về bằng Mạch gió Sylph (bay)
	["P_N3_a", 2, 7.0, [[73, 78], [76, 81], [77, 82]]],
	["P_N3_b", 0, 7.0, [[78, 86], [81, 90], [85, 93]]],
	["P_3Cave", 0, 4.0, [[104, 86], [106, 82]]],
	["P_Vent", 0, 4.0, [[111, 91], [117, 89]]],
	["P_ArenaTower", 4, 3.0, [[154, 22], [162, 26.5], [170, 27.5], [176, 27.5], [179, 26.0]]],   # lối mòn hẹp (lối phụ, um tùm) – khác lối chính rộng 6 m lên bãi thợ rèn
	["P_H1", 1, 4.0, [[16, 84], [11, 84]]],   # khe lá khô mép tây Bãi hoa ong → bãi kín H1
	["P_N4_a", 2, 7.0, [[61, 66], [60, 58], [62, 54]]],
	["P_N4_b", 4, 7.0, [[62, 50], [64, 47], [66, 46]]],
	["P_4Maze", 4, 5.0, [[56, 44], [64, 44]]],
	["P_MazeNook", 4, 5.0, [[25, 34], [25, 26]]],
	["P_Nook4", 4, 6.0, [[25, 22], [28, 12], [34, 5]]],
	["P_4Bridge", 4, 7.0, [[60, -2], [70, -10], [78, -16]]],
	["P_Bridge5", 4, 7.0, [[102, -16], [110, -10], [120, 0], [128, 8]]],
	["P_5Smith", 4, 6.0, [[146, 2], [148, -4], [148, -8]]],
	["P_SmithBoss", 4, 6.0, [[146, -16], [144, -26]]],
]

## Bậc thang: [x0, z0, x1, z1, hướng đi lên "N"|"S"|"E"|"W", h thấp nhất] – mỗi hàng bậc lên 1 ô (2 m)
const STAIRS := [
	[27, 95, 37, 97, "N", 0],       # ① → ② (1 hàng)
	[53, 77, 55, 85, "E", 1],       # ② → Ngã ba (1 hàng)
	[74, 82, 82, 86, "N", 0],       # Ngã ba → ③ (2 hàng xuống) – lối duy nhất xuống Thung lũng
	[58, 50, 66, 54, "N", 2],       # Ngã ba → ④ qua cổng rễ (2 hàng)
]

## Cụm cây giữa bãi (đảo cây cho tự nhiên + cột che): [tâm x, tâm z, bán kính]
const CLUMPS := [
	[35, 115.75, 2.0],
	[42.2, 89.7, 2.2], [18.9, 88.3, 1.8],
	[88.1, 87.6, 1.8],
	[56, -4, 2.2],
	[130, 22, 2.2], [148, 10, 2.0],
]

## Nước: [tên, h lòng (đáy), h bờ, bề rộng (m), điểm...] – lòng nước thấp hơn bờ, mặt nước dưới mép bờ 0,6 m.
## Suối nông (creek): rơi xuống chỉ bị đẩy về bờ (không mất máu). Sông: thác nối giữa các đoạn khác độ cao.
const WATERS := [
	["Creek", -1, 0, 6.0, [[-18, 110], [-6, 117], [4, 122], [12, 125], [24, 129], [40, 133], [58, 134], [74, 130],
		[84, 122], [89, 114]]],
	# Mạch nguồn: khe nước xẻ vào cao nguyên đấu trường, đổ xuống thành thác Fall_Spring
	["Spring", 3, 4, 7.0, [[139, 28], [138, 34], [139, 42]]],
	["RiverUpper", 1, 2, 8.0, [[139, 42], [140, 56], [136, 70], [131, 80], [130, 84]]],
	# chân thác Fall_Basin → men mép đông thung lũng → hồ (Mạch gió Sylph ở bờ tây chân thác)
	["RiverBasin", -1, 0, 8.0, [[130, 84], [129, 92], [125, 98], [114, 104], [104, 106]]],
	["RiverSouth", -1, 0, 7.0, [[100, 114], [102, 122], [104, 132]]],
]

## Hồ: [tên, h lòng, h bờ, điểm đa giác...]
const LAKES := [
	["Lake", -1, 0, [[90, 104], [102, 101], [110, 106], [107, 114], [96, 116], [88, 111]]],
]

## Vực (rơi xuống = về checkpoint): đa giác
const RAVINES := [
	[[74, -42], [102, -42], [105, -28], [103, -6], [88, 0], [84, -2], [76, -22]],
	# Vực H2 (rộng ~10,5 m – nhảy + lướt không qua, vẫn đủ hẹp để đứng mép này thấy đầu cầu bên kia) giữa lối mép đông đấu trường và cao nguyên tháp canh
	[[164, 13.5], [178, 13.4], [193, 13.5], [194, 24], [178, 24.2], [164, 23.5]],
]

## Nền dưới cây đặt tay theo vùng (ghi đè độ cao loang): [h, điểm đa giác...] – cao nguyên đấu trường
const TREE_GROUND := [
	[4, [[105, -50], [192, -50], [194, 40], [170, 44], [152, 38], [145, 42], [133, 42], [128, 40], [114, 44], [107, 30], [109, 12], [104, 0]]],
]

## Cầu (gỗ, có va chạm) bắc qua nước: [tên, x0, z0, x1, z1, bề rộng, h bờ]
const BRIDGES := [
]

## Thác: [tên, x, z (mép thác), bề rộng, h nước trên, h nước dưới] (h theo ô: mặt nước = 2h + 1 − 0,6)
const FALLS := [
	["Fall_Spring", 139, 42, 7.0, 4, 2],
	["Fall_Basin", 130, 84, 8.0, 2, 0],
	["Fall_South", 104, 128, 7.0, 0, -5],
]

## Đoạn thẳng người chơi đứng được nhưng không phải ô đất (cầu treo qua vực…) – để tính tầm nhìn khi lược cây
const EXTRA_VIEW_LINES := [
	[78, -16, 102, -16],
]

## Cây trộn kiểu mới theo vùng (x0, z0, x1, z1, {kiểu: tỉ lệ}) – vùng đầu tiên chứa tâm ô thắng; ngoài mọi vùng dùng DEFAULT.
## Kiểu: assets/models/jungle/tree_variants/<kiểu>.tscn. Bụi (cỡ BUSH) luôn là cây gốc.
const TREE_MIX := [
	[52, 60, 80, 86, {"conifer": 0.24, "autumn": 0.1, "acacia": 0.06}],           # Ngã ba
	[-40, 100, 60, 170, {"acacia": 0.26, "autumn": 0.1, "conifer": 0.04}],         # ① Bìa rừng – keo xòe xanh vàng
	[-40, 60, 52, 100, {"acacia": 0.16, "blossom": 0.12, "autumn": 0.08}],         # ② Bãi hoa ong
	[-40, -60, 90, 56, {"blossom": 0.22, "conifer": 0.16, "autumn": 0.04}],        # ④ Rừng trăng – cây hoa hồng tím
	[60, 60, 210, 170, {"conifer": 0.18, "autumn": 0.14, "acacia": 0.08}],         # ③ Thung lũng
	[90, -60, 210, 60, {"conifer": 0.26, "autumn": 0.16}],                         # ⑤ Đấu trường, thợ rèn, boss
]
const TREE_MIX_DEFAULT := {"conifer": 0.2, "autumn": 0.08}

## Cổ thụ mốc (gnarled.tscn, đơn vị mét) đặt NGAY TRONG các bãi người chơi đi qua (thay cho cụm cây giữa bãi), hốc gốc
## quay về +Z (phía camera); quanh gốc để trống: [x, z, góc quay (rad), tỉ lệ]
const LANDMARKS := [
	[21.7, 106.75, 0.3, 0.8],  # ① Bìa rừng – giữa bãi, phía tây lối đi
	[24.7, 79.7, -0.2, 0.85],  # ② Bãi hoa ong – góc tây bắc bãi
	[74, 63, 0.25, 0.85],      # Ngã ba – mép đông bắc, cạnh lối lên cổng rễ
	[112.5, 105.1, -0.3, 0.9], # ③ Thung lũng – góc đông nam
	[38, 0, 0.2, 1.0],         # ④ Rừng trăng – bãi sói
	[144, -42, 0.0, 2.0],      # Cổ thụ Mẹ (×2) – mép bắc bãi cuối, hốc quay về nam = đường hầm sang màn boss
]

## Cụm tia nắng xiên (components/light_shafts.gd): [x, z (chân tia), số tia, bán kính rải, hạt ngẫu nhiên]
const SHAFTS := [
	[27.6, 86.9, 3, 4.5, 1], [37.8, 81.1, 2, 3.0, 2], [28.4, 78.3, 2, 2.4, 3],   # ② Bãi hoa ong (nhiều tia)
	[68, 72, 3, 4.0, 4],                                                        # Ngã ba – dẫn mắt về giữa ngã ba
	[143, -36, 3, 4.5, 5],                                                      # Cổ thụ Mẹ
	[23.8, 109.75, 2, 2.5, 6],                                                  # ① cổ thụ Bìa rừng
	[120, 89, 2, 3.0, 7],                                                       # ③ Mạch gió cạnh thác
	[40, 3, 2, 3.0, 8],                                                         # ④ bãi sói Rừng trăng
]

## Điểm xuất phát
const SPAWN := [10, 138]
