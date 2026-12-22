class_name ForestNightLayout
extends RefCounted

## Bố cục map RỪNG ĐÊM (bản làm lại 12/2026 – Claude Doc "Đặc tả map Rừng đêm") dạng DỮ LIỆU, cùng định dạng với
## tools/forest_v2_layout.gd – tools/forest_night_builder.gd đọc bảng này (làm mượt, gồ ghề mép, rải lưới ô 2 m).
## TỌA ĐỘ: mét thế giới, x tây → đông, z bắc → nam (camera nhìn từ phía nam). Bản blockout: mọi khu cùng độ cao h0.
##
## Đường chính chữ S (11 khu): 1 Bìa rừng trăng (nam) → 2 Lối sương đầu → 3 Suối gãy → 4 Thung lũng sương
## → 5 Trại Thợ rèn → 6 Rừng nấm phát quang → 7 Rừng già → 8 Hồ Trăng (miniboss) → 9 Khoảng nghỉ
## → 10 Mê lộ sương cổ → 11 Cổ thụ Mẹ (boss, tây bắc).

const LAND := [[-4, 4], [30, -2], [70, 0], [110, -2], [150, 2], [192, 12], [198, 50], [194, 90], [198, 130],
	[186, 160], [150, 170], [110, 172], [70, 168], [40, 150], [4, 140], [-6, 110], [-8, 70], [-6, 30]]

## Khu: [tên, h, tâm x, tâm z, bán kính x, bán kính z, hạt gồ ghề]
const ZONES := [
	["Z0_Start", 0, 140, 158, 13, 9, 15],     # bãi xuất phát: Sylph đánh thức Foxy, dạy di chuyển
	["Z1_BiaRung", 0, 96, 154, 20, 11, 1],
	["Z2_LoiSuong", 0, 60, 132, 8, 7, 2],
	["Z3_SuoiGay", 0, 31, 107, 20, 12, 3],
	["Z3_Pocket", 0, 12, 132, 6, 5, 4],
	["Z4_ThungLung", 0, 40, 68, 20, 17, 5],
	["Z5_ThoRen", 0, 89, 91, 15, 12, 6],
	["Z6_RungNam", 0, 142, 108, 25, 20, 7],
	["Z6_Pocket", 0, 164, 146, 6, 5, 8],
	["Z7_RungGia", 0, 160, 60, 25, 20, 9],
	["Z7_Pocket", 0, 184, 30, 6, 5, 10],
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
	["P_3_4", 0, 10.0, [[30, 104], [30, 96], [33, 88], [36, 82]]],
	["P_3_Pocket", 0, 4.0, [[22, 116], [16, 126], [12, 131]]],
	["P_4_5", 0, 9.0, [[52, 62], [60, 64], [70, 74], [78, 84]]],
	["P_5_6", 0, 9.0, [[103, 94], [114, 98], [122, 102]]],
	["P_6_Pocket", 0, 4.0, [[152, 124], [158, 136], [163, 143]]],
	["P_6_7", 0, 10.0, [[148, 89], [152, 82]]],
	["P_7_Pocket", 0, 4.0, [[176, 46], [182, 36]]],
	["P_7_8", 0, 8.0, [[140, 46], [134, 38], [128, 32]]],
	["P_8_9", 0, 7.0, [[105, 30], [98, 38], [94, 42]]],
	["P_9_10", 0, 8.0, [[77, 42], [72, 36]]],
	["P_10_11", 0, 8.0, [[27, 22], [22, 22]]],
]

## Tim đường chính (đom đóm dẫn đường bay dọc tuyến này) – theo thứ tự đi
const MAIN_ROUTE := [[149, 160], [138, 158], [126, 157], [114, 156], [100, 155], [92, 152], [86, 147], [72, 140], [60, 132], [48, 122], [38, 112], [30, 104], [30, 96], [33, 88],
	[38, 76], [46, 66], [52, 62], [60, 64], [70, 74], [78, 84], [89, 91], [103, 94], [114, 98], [128, 104], [142, 104],
	[148, 89], [152, 82], [152, 70], [146, 56], [140, 46], [134, 38], [128, 32], [118, 22], [105, 30], [98, 38],
	[88, 46], [77, 42], [72, 36], [62, 30], [50, 24], [38, 20], [27, 22], [16, 20]]

const STAIRS := []

## Cụm cây giữa bãi (che chắn tự nhiên, phá khoảng trống phẳng): [tâm x, tâm z, bán kính]
const CLUMPS := [
	[100, 150, 1.8],
	[28, 60, 2.2], [52, 78, 2.0],
	[136, 118, 2.4], [154, 118, 2.0],
	[148, 46, 2.2], [170, 66, 2.2],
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
	[30, 94, 30, 102],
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
	[168, 74, -0.2, 1.0],
	[12, 13, 0.0, 2.0],
]

## Rừng đêm không có tia nắng
const SHAFTS := []

const SPAWN := [149, 160]
