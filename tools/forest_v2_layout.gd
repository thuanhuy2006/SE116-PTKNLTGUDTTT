class_name ForestV2Layout
extends RefCounted

## Bố cục map rừng mới (bản phác v6, 11/2026) dạng DỮ LIỆU – tools/forest_v2_builder.gd đọc bảng này,
## làm mượt (Catmull-Rom), làm gồ ghề mép rồi rải thành lưới ô 2 × 2 m.
## Muốn sửa hình map: sửa số ở đây rồi dựng lại (tools/build_forest_v2.gd). Ảnh xem nhanh lưới ô: debug_png.
##
## TỌA ĐỘ: mét thế giới, x tây → đông, z bắc → nam (camera nhìn từ phía nam) – khớp với bản phác v6.
## Độ cao `h` tính theo ô (2 m): mặt đất y = 2h + 1. Mỗi khu phẳng; chỉ đổi độ cao ở cửa khu (bậc thang).
##   ① Bìa rừng h0 · ② Bãi hoa ong h1 · Ngã ba h2 · ③ Thung lũng h0 · ④ Rừng trăng h4 · ⑤ Đấu trường h4
## Thứ tự rải: đường mòn → khu (bãi trống) → cụm cây trong bãi → nước → vực → bậc thang (sau ghi đè trước).

## Viền đảo (ngoài viền = vách đá mép bản đồ). Các điểm được làm mượt + gồ ghề.
const LAND := [[-22, 60], [-16, 30], [-24, 2], [-8, -22], [30, -30], [60, -24], [74, -44], [114, -46], [150, -46],
	[180, -36], [204, -10], [216, 30], [206, 60], [218, 90], [214, 122], [198, 148], [160, 156], [122, 152], [88, 158],
	[50, 156], [14, 160], [-12, 150], [-26, 116], [-20, 86]]

## Khu / bãi trống: [tên, h, tâm x, tâm z, bán kính x, bán kính z, hạt gồ ghề]
const ZONES := [
	["Z1_Spawn", 0, 8, 147, 9, 7, 11],
	["Z1", 0, 28, 120, 20, 12, 1],
	["Z2", 1, 30, 82, 22, 14, 2],
	["NgaBa", 2, 95, 72, 11, 9, 3],
	["Z3", 0, 142, 112, 27, 20, 4],
	["Z3_Cave", 0, 177, 97, 4, 3, 5],
	["Z4_Entry", 4, 68, 44, 8, 6, 6],
	["Z4_Nook", 4, 25, 24, 8, 5, 7],
	["Z4_Wolves", 4, 46, 0, 19, 9, 8],
	["Z5", 4, 150, 16, 19, 16, 9],
	["Smith", 4, 160, -12, 9, 5, 10],
	["TreeGlade", 4, 156, -33, 10, 9, 12],    # bãi Cổ thụ Mẹ cuối map: lửa trại, thợ rèn, checkpoint trước cây – hốc cây là đường hầm sang màn boss
	["H1_Glade", 1, -6, 85, 10, 13, 13],
	["H2_Tower", 4, 191, 2.5, 12, 12, 16],   # khu ẩn H2 (Súng) – cao nguyên bên kia vực (đầu cầu kéo ở mép nam)
	["H2_Range", 4, 181, -3, 7, 10, 17],     # trường bắn phía tây cao nguyên (bệ gỗ ở mép nam, bia phía bắc)
	["H2_North", 4, 195, -6, 7, 5, 18],      # nền tháp canh góc đông bắc
	["H2_Rim", 4, 191, 26.3, 5, 2.6, 19],    # bãi nhỏ mép nam vực H2 (đầu cầu kéo bên này: mố + đèn + biểu tượng Súng)
]

## Đảo giữa nước (tô SAU nước): [tên, h, tâm x, tâm z, bán kính x, bán kính z, hạt gồ ghề] – hiện chưa dùng
const ISLANDS := []

## Vùng chữ nhật đi được (không gồ ghề): [tên, h, x0, z0, x1, z1] – mê cung (tường bụi do builder sinh ở bước 4)
const RECTS := [
	["Z4_Maze", 4, 22, 30, 58, 54],   # mê cung 6 × 4 ô lớn (6 m) – tường cây do ForestV2Gameplay.apply_maze sinh
]

## Đường mòn: [tên, h, bề rộng (m), điểm...]. Đường qua chỗ đổi độ cao được chia làm 2 đoạn nối bằng bậc thang.
const PATHS := [
	["P_Spawn", 0, 6.0, [[8, 144], [10, 134], [18, 126]]],
	["P_12a", 0, 6.0, [[30, 116], [34, 108], [35, 102]]],
	["P_12b", 1, 6.0, [[35, 100], [33, 94]]],
	["P_2N_a", 1, 7.0, [[46, 82], [60, 79], [72, 76], [80, 76]]],
	["P_2N_b", 2, 7.0, [[82, 76], [88, 74]]],
	["P_N3_a", 2, 7.0, [[104, 76], [112, 79], [118, 84], [118, 88]]],
	["P_N3_b", 0, 7.0, [[118, 92], [120, 98], [126, 103]]],
	["P_3Cave", 0, 4.0, [[160, 108], [168, 102], [176, 98]]],
	["P_ArenaTower", 4, 3.0, [[166, 22], [174, 26.5], [182, 27.5], [188, 27.5], [191, 26.0]]],   # lối mòn hẹp (lối phụ, um tùm) – khác lối chính rộng 6 m lên bãi thợ rèn
	["P_H1", 1, 4.0, [[11, 84], [6, 84], [1, 84]]],   # khe lá khô mép tây Bãi hoa ong → bãi kín H1
	["P_Root_a", 0, 6.0, [[162, 106], [162, 98]]],
	["P_Root_b", 2, 6.0, [[162, 94], [162, 86], [154, 80], [140, 78], [126, 74], [114, 70], [104, 68]]],
	["P_N4_a", 2, 7.0, [[93, 66], [90, 58], [90, 54]]],
	["P_N4_b", 4, 7.0, [[90, 50], [86, 46], [76, 44], [70, 44]]],
	["P_4Maze", 4, 5.0, [[56, 44], [64, 44]]],
	["P_MazeNook", 4, 5.0, [[25, 34], [25, 26]]],
	["P_Nook4", 4, 6.0, [[25, 22], [28, 12], [34, 5]]],
	["P_4Bridge", 4, 7.0, [[60, -2], [70, -10], [78, -16]]],
	["P_Bridge5", 4, 7.0, [[114, -16], [122, -10], [132, 0], [140, 8]]],
	["P_5Smith", 4, 6.0, [[158, 2], [160, -4], [160, -8]]],
	["P_SmithBoss", 4, 6.0, [[158, -16], [156, -26]]],
]

## Bậc thang: [x0, z0, x1, z1, hướng đi lên "N"|"S"|"E"|"W", h thấp nhất] – mỗi hàng bậc lên 1 ô (2 m)
const STAIRS := [
	[30, 100, 40, 102, "N", 0],     # ① → ② (1 hàng)
	[80, 72, 82, 80, "E", 1],       # ② → Ngã ba (1 hàng)
	[114, 88, 122, 92, "N", 0],     # Ngã ba → ③ (2 hàng xuống)
	[158, 94, 166, 98, "N", 0],     # ③ → lối rễ về Ngã ba (2 hàng)
	[86, 50, 94, 54, "N", 2],       # Ngã ba → ④ qua cổng rễ (2 hàng)
]

## Cụm cây giữa bãi (đảo cây cho tự nhiên + cột che): [tâm x, tâm z, bán kính]
const CLUMPS := [
	[40, 125, 2.4],
	[44, 90, 2.6], [12, 88, 2.2],
	[134, 100, 2.2],
	[56, -4, 2.2],
	[142, 22, 2.2], [160, 10, 2.0],
]

## Nước: [tên, h lòng (đáy), h bờ, bề rộng (m), điểm...] – lòng nước thấp hơn bờ, mặt nước dưới mép bờ 0,6 m.
## Suối nông (creek): rơi xuống chỉ bị đẩy về bờ (không mất máu). Sông: thác nối giữa các đoạn khác độ cao.
const WATERS := [
	["Creek", -1, 0, 6.0, [[-24, 118], [-16, 122], [0, 128], [12, 134], [28, 139], [48, 141], [68, 145], [90, 147],
		[110, 143], [124, 135], [136, 126]]],
	# Mạch nguồn: khe nước xẻ vào cao nguyên đấu trường, đổ xuống thành thác Fall_Spring
	["Spring", 3, 4, 7.0, [[151, 28], [150, 34], [151, 42]]],
	["RiverUpper", 1, 2, 8.0, [[151, 42], [150, 54], [148, 66], [148, 76], [148, 84], [148, 92]]],
	["RiverBasin", -1, 0, 8.0, [[148, 92], [147, 100], [148, 108], [146, 118]]],
	["RiverSouth", -1, 0, 8.0, [[148, 130], [149, 140], [151, 150], [152, 164]]],
]

## Hồ: [tên, h lòng, h bờ, điểm đa giác...]
const LAKES := [
	["Lake", -1, 0, [[134, 118], [150, 114], [158, 122], [154, 134], [140, 136], [132, 128]]],
]

## Vực (rơi xuống = về checkpoint): đa giác
const RAVINES := [
	[[74, -50], [114, -50], [117, -30], [115, -6], [100, 0], [84, -2], [76, -22]],
	# Vực H2 (rộng ~10,5 m – nhảy + lướt không qua, vẫn đủ hẹp để đứng mép này thấy đầu cầu bên kia) giữa lối mép đông đấu trường và cao nguyên tháp canh
	[[176, 13.5], [190, 13.4], [205, 13.5], [206, 24], [190, 24.2], [176, 23.5]],
]

## Nền dưới cây đặt tay theo vùng (ghi đè độ cao loang): [h, điểm đa giác...] – cao nguyên đấu trường
const TREE_GROUND := [
	[4, [[117, -50], [204, -50], [206, 40], [182, 44], [164, 38], [157, 42], [145, 42], [140, 40], [126, 44], [119, 30], [121, 12], [116, 0]]],
]

## Cầu (gỗ, có va chạm) bắc qua nước: [tên, x0, z0, x1, z1, bề rộng, h bờ]
const BRIDGES := [
	["Bridge_Basin", 140, 106, 156, 106, 4.0, 0],
	["Bridge_RootRiver", 140, 79, 156, 79, 4.0, 2],
]

## Thác: [tên, x, z (mép thác), bề rộng, h nước trên, h nước dưới] (h theo ô: mặt nước = 2h + 1 − 0,6)
const FALLS := [
	["Fall_Spring", 151, 42, 7.0, 4, 2],
	["Fall_Basin", 148, 92, 8.0, 2, 0],
	["Fall_South", 152, 157, 8.0, 0, -5],
]

## Đoạn thẳng người chơi đứng được nhưng không phải ô đất (cầu treo qua vực…) – để tính tầm nhìn khi lược cây
const EXTRA_VIEW_LINES := [
	[78, -16, 114, -16],
]

## Cây trộn kiểu mới theo vùng (x0, z0, x1, z1, {kiểu: tỉ lệ}) – vùng đầu tiên chứa tâm ô thắng; ngoài mọi vùng dùng DEFAULT.
## Kiểu: assets/models/jungle/tree_variants/<kiểu>.tscn. Bụi (cỡ BUSH) luôn là cây gốc.
const TREE_MIX := [
	[-40, 98, 80, 170, {"acacia": 0.26, "autumn": 0.1, "conifer": 0.04}],          # ① Bìa rừng – keo xòe xanh vàng
	[-40, 60, 80, 98, {"acacia": 0.16, "blossom": 0.12, "autumn": 0.08}],          # ② Bãi hoa ong
	[-40, -60, 82, 60, {"blossom": 0.22, "conifer": 0.16, "autumn": 0.04}],        # ④ Rừng trăng – cây hoa hồng tím
	[80, 44, 124, 100, {"conifer": 0.24, "autumn": 0.1, "acacia": 0.06}],          # Ngã ba
	[116, 44, 210, 170, {"conifer": 0.18, "autumn": 0.14, "acacia": 0.08}],        # ③ Thung lũng
	[116, -60, 210, 44, {"conifer": 0.26, "autumn": 0.16}],                        # ⑤ Đấu trường, thợ rèn, boss
]
const TREE_MIX_DEFAULT := {"conifer": 0.2, "autumn": 0.08}

## Cổ thụ mốc (gnarled.tscn, đơn vị mét) đặt NGAY TRONG các bãi người chơi đi qua (thay cho cụm cây giữa bãi), hốc gốc
## quay về +Z (phía camera); quanh gốc để trống: [x, z, góc quay (rad), tỉ lệ]
const LANDMARKS := [
	[19, 113, 0.3, 0.9],      # ① Bìa rừng – giữa bãi, phía tây lối đi
	[20, 75, -0.2, 0.95],     # ② Bãi hoa ong – góc tây bắc bãi
	[103, 61, 0.25, 0.85],    # Ngã ba – mép đông bắc, cạnh lối lên cổng rễ (không chắn lối rễ)
	[167, 125, -0.3, 1.0],    # ③ Thung lũng – góc đông nam bờ đông (lùi khỏi lối hang để tán không che camera)
	[38, 0, 0.2, 1.0],        # ④ Rừng trăng – bãi sói
	[156, -42, 0.0, 2.0],     # Cổ thụ Mẹ (×2) – mép bắc bãi cuối, hốc quay về nam = đường hầm sang màn boss
]

## Cụm tia nắng xiên (components/light_shafts.gd): [x, z (chân tia), số tia, bán kính rải, hạt ngẫu nhiên]
const SHAFTS := [
	[24, 86, 3, 6.0, 1], [38, 78, 2, 4.0, 2], [26, 74, 2, 3.0, 3],   # ② Bãi hoa ong (nhiều tia)
	[97, 70, 3, 4.0, 4],                                                # Ngã ba – dẫn mắt về giữa ngã ba
	[155, -36, 3, 4.5, 5],                                              # Cổ thụ Mẹ
	[22, 117, 2, 3.0, 6],                                               # ① cổ thụ Bìa rừng
	[167, 112, 2, 3.0, 7],                                              # ③ cổ thụ Thung lũng
	[40, 3, 2, 3.0, 8],                                                 # ④ bãi sói Rừng trăng
]

## Điểm xuất phát
const SPAWN := [8, 149]
