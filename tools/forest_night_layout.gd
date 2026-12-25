class_name ForestNightLayout
extends RefCounted

## Bố cục map RỪNG ĐÊM (bản làm lại 12/2026 – Claude Doc "Đặc tả map Rừng đêm") dạng DỮ LIỆU, cùng định dạng với
## tools/forest_v2_layout.gd – tools/forest_night_builder.gd đọc bảng này (làm mượt, gồ ghề mép, rải lưới ô 2 m).
## TỌA ĐỘ: mét thế giới, x tây → đông, z bắc → nam (camera nhìn từ phía nam). Bản blockout: mọi khu cùng độ cao h0.
##
## Đường chính chữ S (11 khu): 1 Bìa rừng trăng (nam) → 2 Lối sương đầu → 3 Suối gãy → 4 Thung lũng sương
## → 5 Trại Thợ rèn → 6 Rừng nấm phát quang → 7 Rừng già → 8 Hồ Trăng (miniboss) → 9 Khoảng nghỉ
## → 10 Mê lộ sương cổ → 11 Cổ thụ Mẹ (boss, tây bắc).

const LAND := [[-4, 4], [30, -2], [70, 0], [110, -2], [150, 2], [190, 8], [226, 10], [230, 48], [224, 80], [198, 96], [198, 130],
	[186, 160], [150, 170], [110, 172], [70, 168], [40, 150], [4, 140], [-6, 110], [-8, 70], [-6, 30]]

## Khu: [tên, h, tâm x, tâm z, bán kính x, bán kính z, hạt gồ ghề]
const ZONES := [
	["Z0_Start", 0, 140, 158, 13, 9, 15],     # bãi xuất phát: Sylph đánh thức Foxy, dạy di chuyển
	["Z1_BiaRung", 0, 96, 154, 20, 11, 1],
	["Z2_LoiSuong", 0, 60, 132, 8, 7, 2],
	["Z3_SuoiGay", 0, 31, 107, 20, 12, 3],
	["Z3_Pocket", 0, 12, 132, 6, 5, 4],
	# khu 4 (P3): thung lũng RỘNG vòng quanh một lõi rừng – các bãi chồng lên nhau, lối vào nam, lối ra đông
	["Z4_BaiNam", 0, 29, 80, 15, 8.5, 5],
	["Z4_BaiTay", 0, 14, 69, 13, 14, 16],
	["Z4_BaiBac", 0, 27, 51, 17, 8.5, 17],
	["Z4_BaiDong", 0, 48, 53.5, 11, 10, 18],
	["Z5_ThoRen", 0, 89, 91, 15, 12, 6],
	# khu 6 (P4): mê cung lối hẹp (PATHS Khu6_*), chỉ phình ra ở các đèn
	["Z6_Den1", 0, 122, 114, 5, 5, 7],
	["Z6_Den2", 0, 129, 132.5, 5.5, 4.5, 19],
	["Z6_Den3", 0, 144, 107, 5.5, 4.5, 20],
	["Z6_Den4", 0, 159, 132.5, 5.5, 4.5, 21],
	["Z6_ToOng", 0, 167, 106, 5, 6, 22],
	["Z6_Pocket", 0, 164, 146, 6, 5, 8],
	# khu 7: trạm nghỉ KHÔNG sương giữa P4 và P5; khu 8 (P5 Rừng già) = lối zig-zag Khu8_* trong PATHS
	["Z7_TramNghi", 0, 158, 79.5, 11, 6, 9],
	["Z8_Ruong", 0, 152, 50, 5, 4.5, 10],
	["Z8_HoTrang", 0, 118, 22, 14, 14, 11],
	["Z9_Nghi", 0, 88, 46, 12, 9, 12],
	["Z10_MeLo", 0, 50, 22, 24, 16, 13],
	["Z11_CoThu", 0, 12, 22, 11, 12, 14],
]

const ISLANDS := []
const RECTS := []

## Đường chính (nối khu) + nhánh phụ ngắn tới túi rương: [tên, h, bề rộng (m), điểm...]
const PATHS := [
	["P_0_1", 0, 7.0, [[129, 157], [121, 156], [114, 156]]],
	["P_1_2", 0, 12.0, [[86, 147], [72, 140], [60, 132], [48, 122], [40, 116]]],
	["P_3_4", 0, 10.0, [[30, 104], [30, 96], [33, 86]]],
	["P_3_Pocket", 0, 4.0, [[22, 116], [16, 126], [12, 131]]],
	["P_4_5", 0, 9.0, [[52, 59], [56, 63.5], [60, 64], [70, 74], [78, 84]]],
	["P_5_6", 0, 9.0, [[103, 94], [114, 98], [118, 99]]],
	# mê cung khu 6: bốn nhánh dọc nối nhau, ~185 m
	["Khu6_1", 0, 6.0, [[114, 98], [118, 99], [121, 104], [121, 127], [125, 132], [133, 132]]],
	["Khu6_2", 0, 6.0, [[133, 132], [136, 127], [136, 112], [140, 107.5], [148, 107.5], [151, 112]]],
	["Khu6_3", 0, 6.0, [[151, 112], [151, 127], [155, 132], [163, 132], [167, 127]]],
	["Khu6_4", 0, 6.0, [[167, 127], [167, 104], [163, 97.5], [155, 95.5], [149, 90.5]]],   # chừa vách sau gai – sát quá thì lách qua được
	# ngã rẽ cụt khu 6 (có thưởng, không có nấm phát quang)
	["Khu6_Pocket1", 0, 5.0, [[121, 121], [113.5, 123], [110, 130]]],
	["Khu6_Pocket2", 0, 4.5, [[136, 119], [142, 119]]],
	["Khu6_Pocket3", 0, 4.5, [[167, 114], [176, 115]]],
	["P_6_Pocket", 0, 5.0, [[164, 132], [166, 138], [164, 144]]],
	["P_6_7", 0, 10.0, [[148, 89], [152, 82]]],
	["P_7_8", 0, 7.0, [[161, 78], [163, 70], [165, 65.5]]],
	# P5 Rừng già: bốn hàng đông – tây cách nhau 13,5 m, ~225 m; sóng sương lăn dọc hàng từ đông sang tây
	["Khu8_a", 0, 9.0, [[164, 65.5], [180, 65.5], [206, 65.5]]],
	["Khu8_ab", 0, 9.0, [[206, 65.5], [206, 52]]],
	["Khu8_b", 0, 9.0, [[206, 52], [186, 52], [167, 52]]],
	["Khu8_bc", 0, 9.0, [[167, 52], [167, 38.5]]],
	["Khu8_c", 0, 9.0, [[167, 38.5], [186, 38.5], [206, 38.5]]],
	["Khu8_cd", 0, 9.0, [[206, 38.5], [206, 25]]],
	["Khu8_d", 0, 9.0, [[206, 25], [180, 25], [150, 25]]],
	["Khu8_Pocket", 0, 5.0, [[167, 52], [160, 51], [152, 50]]],
	["P_8_9b", 0, 8.0, [[150, 25], [140, 25], [130, 24]]],
	["P_8_9", 0, 7.0, [[105, 30], [98, 38], [94, 42]]],
	["P_9_10", 0, 8.0, [[77, 42], [72, 36], [63, 30]]],   # ăn hẳn vào khu 10 – ngắn hơn thì còn vệt vách ~1 m chắn ngang
	["P_10_11", 0, 8.0, [[27, 22], [22, 22]]],
]

## Tim đường chính (đom đóm dẫn đường bay dọc tuyến này) – theo thứ tự đi
const MAIN_ROUTE := [[149, 160], [138, 158], [126, 157], [114, 156], [100, 155], [92, 152], [86, 147], [72, 140], [60, 132], [48, 122], [38, 112], [30, 104], [30, 96], [33, 88],
	[30, 82], [20, 77], [13, 69], [13, 59], [22, 51], [34, 50], [46, 52], [52, 59], [56, 63.5], [60, 64], [70, 74], [78, 84], [89, 91], [103, 94], [114, 98], [118, 99], [121, 104], [121, 127], [125, 132], [133, 132],
	[136, 127], [136, 112], [140, 107.5], [148, 107.5], [151, 112], [151, 127], [155, 132], [163, 132], [167, 127], [167, 104],
	[163, 97.5], [155, 95.5], [149, 90.5], [152, 82], [160, 78], [163, 70], [166, 65.5], [180, 65.5], [206, 65.5], [206, 52], [186, 52], [167, 52], [167, 38.5], [186, 38.5], [206, 38.5], [206, 25],
	[180, 25], [150, 25], [140, 25], [130, 24], [118, 22], [105, 30], [98, 38],
	[88, 46], [77, 42], [72, 36], [62, 30], [50, 24], [38, 20], [27, 22], [16, 20]]

## P5: hốc cây chắn sóng [x, z] = tâm lòng hốc, miệng mở về phía TÂY, trong lòng có một đèn (2 con); chặng đầu ngắn (~17 m, học nhịp), sau đó ~30–37 m
const WAVE_SHELTERS := [[183, 63.4], [207.3, 57.5], [180, 49.9], [179, 36.4], [207.3, 33], [183, 22.9]]

const STAIRS := []

## Cụm cây giữa bãi (che chắn tự nhiên, phá khoảng trống phẳng): [tâm x, tâm z, bán kính]
const CLUMPS := [
	[100, 150, 1.8],
	# gốc cây rải trong thung lũng khu 4 – che bớt, dễ lạc hướng
	[24, 82, 1.3], [36, 77, 1.3], [9, 74, 1.4], [18, 64, 1.4], [21, 47, 1.3], [40, 55, 1.3], [53, 50, 1.3],
	[40, 14, 2.0],
]

## Nước: [tên, h lòng, h bờ, bề rộng (m), điểm...] – Suối gãy cắt ngang khu 3 (chặt cây khô đổ làm cầu)
const WATERS := [
	["Creek", -1, 0, 7.0, [[-10, 108], [6, 101], [22, 98], [38, 98], [52, 102], [64, 110]]],
]

const LAKES := [
	["Pond", -1, 0, [[64, 104], [74, 102], [80, 110], [74, 118], [66, 116]]],
	["MoonLake", -1, 0, [[136, 4], [148, 4], [152, 12], [146, 20], [137, 17]]],
]

const RAVINES := []
const TREE_GROUND := []
const BRIDGES := []
const FALLS := []

## Cầu gỗ từ cây khô đổ (khu 3) – để tính tầm nhìn khi lược cây
const EXTRA_VIEW_LINES := [
	[31.3, 94, 31.3, 102],
]

## Cây theo vùng: rừng đêm chủ yếu lá kim tối, Rừng nấm / Hồ Trăng có cây hoa tím
const TREE_MIX := [
	[110, 80, 200, 140, {"blossom": 0.18, "conifer": 0.22}],
	[95, -10, 160, 45, {"blossom": 0.2, "conifer": 0.2}],
]
const TREE_MIX_DEFAULT := {"conifer": 0.3, "autumn": 0.05}

## Cổ thụ mốc: [x, z, góc quay, tỉ lệ] – Cổ thụ Mẹ (×2) cuối map, hốc quay về nam = đường hầm sang màn boss
const LANDMARKS := [
	[106, 147, 0.3, 0.8],
	[145.5, 71.5, 0.3, 0.8],   # gốc cây phía bắc trạm nghỉ (đặt phía nam thì cành che hàng đầu của P5)
	[12, 13, 0.0, 2.0],
]

## Rừng đêm không có tia nắng
const SHAFTS := []

const SPAWN := [149, 160]

## Chỉnh tay trong editor (12/2026) – builder áp lại sau khi dựng để không mất: đường dẫn node → vị trí mới, null = xoá.
## Chỉnh thêm bằng tay trong scene thì ghi vào đây trước khi dựng lại map.
const HAND_EDITS := {
	"Forest/Tree_71_55": null, "Forest/Tree_51_40": Vector3(81.878586, 1, 76.50259),
	"Forest/Tree_46_41": Vector3(81, 1, 73.89231), "Forest/Tree_51_42": Vector3(77.14438, 1, 71.20768),
	"Forest/Tree_72_56": Vector3(133, 1, 98.96192),
	"Forest/Tree_72_58": Vector3(134.6609, 1, 109.31171), "Forest/Tree_53_71": Vector3(91.51222, 1, 133),
	"Forest/Tree_81_81": Vector3(153.40967, 1, 154.79736), "Forest/Tree_82_82": Vector3(154.33186, 1, 156.77805),
	"Forest/Tree_95_82": Vector3(155.44975, 1, 158.77722),
	"Forest/Tree_74_56": null, "Forest/Tree_71_57": null, "Forest/Tree_73_58": null,
	"Gameplay/Checkpoint01": Vector3(146.76361, 1, 157), "Gameplay/Checkpoint03": Vector3(90.82963, 1, 96),
	"Gameplay/Checkpoint04": null,
}
