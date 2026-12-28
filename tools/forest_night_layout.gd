class_name ForestNightLayout
extends RefCounted

## Bố cục map RỪNG ĐÊM (bản làm lại 12/2026 – Claude Doc "Đặc tả map Rừng đêm") dạng DỮ LIỆU, cùng định dạng với
## tools/forest_v2_layout.gd – tools/forest_night_builder.gd đọc bảng này (làm mượt, gồ ghề mép, rải lưới ô 2 m).
## TỌA ĐỘ: mét thế giới, x tây → đông, z bắc → nam (camera nhìn từ phía nam). Bản blockout: mọi khu cùng độ cao h0.
##
## NỬA ĐẦU (tách 26/12/2026 cho triển lãm – nửa sau ở tools/forest_night_2_layout.gd): 1 Bìa rừng trăng (nam) → 2 Lối sương đầu → 3 Suối gãy
## → 4 Thung lũng sương → 5 Trại Thợ rèn → 6 Rừng nấm phát quang → 7 trạm nghỉ → 8 Hồ Trăng (miniboss Bướm đêm) → 9 Cây Trăng, nở hoa thì lộ lối mòn cánh hoa sang nửa sau.

const PART := 1
const ROOT_NAME := "ForestNight"
const OUTPUT := "res://levels/forest/forest_night.tscn"
const TERRAIN := "res://levels/forest/forest_night_terrain.res"
const DECOR := "res://levels/forest/forest_night_decor.scn"

const LAND := [[-7, 2], [3, -9], [30, -9.5], [57, -9], [67, -2], [110, -2], [146, -8], [190, -8], [226, 4], [230, 48], [224, 80], [198, 96], [198, 130],
	[186, 160], [150, 170], [110, 172], [70, 168], [40, 150], [4, 140], [-6, 110], [-8, 70], [-6, 30]]

## Khu: [tên, h, tâm x, tâm z, bán kính x, bán kính z, hạt gồ ghề]
const ZONES := [
	["Z0_Start", 0, 140, 158, 13, 9, 15],     # bãi xuất phát: Sylph đánh thức Foxy, dạy di chuyển
	["Z1_BiaRung", 0, 96, 154, 20, 11, 1],
	["Z2_LoiSuong", 0, 60, 132, 8, 7, 2],
	["Z3_SuoiGay", 0, 31, 111, 20, 12, 3],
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
	# khu 7: trạm nghỉ KHÔNG sương giữa Rừng nấm (P4) và sân Bướm đêm – CP5 + lồng
	["Z7_TramNghi", 0, 158, 79.5, 11, 6, 9],
	# khu 8: sân Bướm đêm ngay phía bắc trạm nghỉ, KHÔNG có nước trong sân; khu 9: bãi Cây Trăng (đầu lối mòn cánh hoa sang nửa sau) liền phía bắc, ngăn bằng Gate_Out
	["Z8_HoTrang", 0, 166, 49, 14, 14, 11],
	["Z9_CayTrang", 0, 166, 27.5, 9.5, 8.0, 27],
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
	["P_7_8", 0, 7.0, [[160, 78.5], [166, 73.5], [169, 68], [169, 60]]],
	["P_8_9", 0, 8.5, [[166, 41], [166, 36], [166, 30]]],
	# lối mòn cánh hoa: từ bãi Cây Trăng đi về phía TÂY, bị rễ cây chắn tới khi hoa nở. Kéo dài quá chỗ sang màn để nhìn vẫn thấy đường đi tiếp
	["P_LoiHoa", 0, 5.5, [[160, 30.6], [154, 29.2], [147, 27.2], [139, 25.8], [128, 25.2]]],
]

## Tim đường chính (đom đóm dẫn đường bay dọc tuyến này) – theo thứ tự đi
const MAIN_ROUTE := [[149, 160], [138, 158], [126, 157], [114, 156], [100, 155], [92, 152], [86, 147], [72, 140], [60, 132], [48, 122], [38, 112], [30, 104], [30, 96], [33, 88],
	[30, 82], [20, 77], [13, 69], [13, 59], [22, 51], [34, 50], [46, 52], [52, 59], [56, 63.5], [60, 64], [70, 74], [78, 84], [89, 91], [103, 94], [114, 98], [118, 99], [121, 104], [121, 127], [125, 132], [133, 132],
	[136, 127], [136, 112], [140, 107.5], [148, 107.5], [151, 112], [151, 127], [155, 132], [163, 132], [167, 127], [167, 104],
	[163, 97.5], [155, 95.5], [149, 90.5], [152, 82], [160, 78.5], [166, 73.5], [169, 68], [169, 60], [166, 49], [166, 30]]

## Các tuyến có nấm phát quang dẫn đường
const GLOW_ROUTES := [MAIN_ROUTE]
## Bãi không đặt nấm (sân đấu): [x, z, bán kính]
const NO_GLOW := [[166, 49, 14.0], [166, 30, 9.0]]

## Tâm sân Bướm đêm (MothArena) và Cây Trăng
const MOTH := [166, 49]
const MOON_TREE := [166, 25.0, 0.85]      # x, z, tỉ lệ cổ thụ

## Lối mòn cánh hoa (components/firefly/petal_lane.gd), chỗ rễ chắn [x, z, hướng đi (dx, dz), bề rộng] và chỗ sang nửa sau [x, z, bán kính]
const PETAL_LANE := [[166, 31.6], [160.5, 31], [154, 29.2], [147, 27.2], [139, 25.8], [130, 25.3]]
const ROOT_VEIL := [154.2, 29.25, -1.0, -0.27, 6.4]
const LANE_END := [139.5, 25.8, 4.2]
## Từ nửa sau quay về thì đứng ở đây [x, z, góc quay (độ)] – trên lối mòn, quay mặt về phía Cây Trăng
const LANE_BACK := [147.6, 27.4, -90.0]

## Sân Bướm đêm: đường đất sáng màu dừng ở cổng, không ăn vào nền cỏ của sân – [x, z, hết hẳn trong bán kính, đầy đủ từ bán kính]
const DIRT_CLEAR := [[166, 49, 15.5, 18.0], [166, 28, 9.0, 12.0]]

## Cổng sân Bướm đêm: [tên, x, z, hướng đi qua cổng (dx, dz), đóng sẵn] – đứng giữa chỗ lối thắt lại; bề rộng builder tự đo.
## Gate_In do MothArena đóng / mở; cổng đóng sẵn (Gate_Out, sang bãi Cây Trăng) chỉ Cây Trăng mở: hoa nở, gió cánh hoa thổi tới thì gai héo
const MOTH_GATES := [
	["Gate_In", 169.0, 67.0, 0.0, -1.0, false],      # lệch đông 3 m để đèn nam không đứng chắn ngay lối vào
	["Gate_Out", 166.0, 35.4, 0.0, -1.0, true],
]

const STAIRS := []

## Cụm cây giữa bãi (che chắn tự nhiên, phá khoảng trống phẳng): [tâm x, tâm z, bán kính]
const CLUMPS := [
	[100, 150, 1.8],
	# gốc cây rải trong thung lũng khu 4 – che bớt, dễ lạc hướng
	[24, 82, 1.3], [36, 77, 1.3], [9, 74, 1.4], [18, 64, 1.4], [21, 47, 1.3], [40, 55, 1.3], [53, 50, 1.3],
]

## Vùng [x0, z0, x1, z1] mà mọi ô chặn ở mép rừng đều phải có bụi / cây nhìn thấy được: Thung lũng sương (P3) + lối sang Trại Thợ rèn
const FILL_EDGES := [[-4, 40, 78, 92]]
## Cây / bụi đặt thêm (có va chạm): [x, z, cỡ ForestTree.Size]. Hai bụi ở hai đầu dải bờ suối P3: trước đây lách men mép nước ra được ngoài rừng
const EXTRA_TREES := [[25, 91, 0], [39, 91, 0]]

## Nước: [tên, h lòng, h bờ, bề rộng (m), điểm...] – Suối gãy cắt ngang khu 3 (chặt cây khô đổ làm cầu). Rộng 16,5 m vì tầm
## bay xa nhất (chạy + nhảy + lướt) là ~12 m, cầm Quạt ~14,3 m: chưa chặt cây thì không qua được (test: camp_autotest --only=leap)
const WATERS := [
	["Creek", -1, 0, 16.5, [[-10, 108], [6, 102], [22, 99], [38, 99], [52, 103], [64, 110]]],
]

const LAKES := [
	["Pond", -1, 0, [[64, 104], [74, 102], [80, 110], [74, 118], [66, 116]]],
	# Hồ Trăng: phông nền SAU LƯNG Cây Trăng, dải cây rừng chắn giữa nên không đi tới được (góp ý 26/12: hồ trong sân đấu dễ rơi xuống nước)
	["MoonLake", -1, 0, [[143, 15], [150, 17.5], [158, 16.2], [166, 15.6], [174, 16.2], [182, 17.5], [190, 15], [188, 7], [176, 4], [166, 3], [156, 4], [146, 7]]],
]

const RAVINES := []
const TREE_GROUND := []
const BRIDGES := []
const FALLS := []

## Cầu gỗ từ cây khô đổ (khu 3) – để tính tầm nhìn khi lược cây
const EXTRA_VIEW_LINES := [
	[31.3, 90, 31.3, 107],
]

## Cây theo vùng: rừng đêm chủ yếu lá kim tối, Rừng nấm / Hồ Trăng có cây hoa tím
const TREE_MIX := [
	[124, 14, 152, 36, {"blossom": 0.85}],      # hai bên lối mòn cánh hoa
	[110, 80, 200, 140, {"blossom": 0.18, "conifer": 0.22}],
]
const TREE_MIX_DEFAULT := {"conifer": 0.3, "autumn": 0.05}

## Cổ thụ mốc: [x, z, góc quay, tỉ lệ] – Cổ thụ Mẹ (×2) cuối map, hốc quay về nam = đường hầm sang màn boss
const LANDMARKS := [
	[106, 147, 0.3, 0.8],
	[145.5, 71.5, 0.3, 0.8],   # gốc cây phía bắc trạm nghỉ
]

## Rừng đêm không có tia nắng
const SHAFTS := []

const SPAWN := [149, 160]

## Sương theo khu: [tên, x0, z0, x1, z1] – khu 0, 1, 3 (Suối gãy – P2), 5, 7, 8 không sương (nghỉ / đánh quái / đấu trường)
const FOGS := [
	["Fog_Z2", 44, 120, 80, 146],
	["Fog_Z4", -2, 42, 64, 90],
	["Fog_Z6", 104, 86, 182, 148],
]

## Lồng đom đóm (điểm nạp): [x, z] – lồng đầu tiên trao đàn đom đóm. Về checkpoint là MẤT đàn (phải lại gần lồng) → checkpoint đặt ngay cạnh
## lồng (cửa Rừng nấm, trạm nghỉ); bãi Suối gãy (CP2, không sương) không có lồng – lồng nằm ngay đầu bên kia cầu cây đổ
const CAGES := [[82, 146], [34, 86], [98, 98], [164, 82]]

## Chỉnh tay trong editor (12/2026) – builder áp lại sau khi dựng để không mất: đường dẫn node → vị trí mới, null = xoá,
## "bush" = đổi thành bụi thấp (giữ va chạm).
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
	# chỉnh tay 24/12 (số = cỡ cây ForestTree.Size; "ForestWall@x,z" = hộp chặn vô hình ở chỗ đó)
	"Forest/Tree_60_49": null,
	"Underground": Vector3(110.429756, -11, 84.51316),
	# chỉnh tay ở Thung lũng sương (25/12)
	"ForestWall@23,89": null, "ForestWall@17,89": null,
	"Forest/Tree_8_47": Vector3(5, 1, 83.15638), "Forest/Tree_6_48": Vector3(23.092558, 1, 88.86799), "Forest/Tree_8_50": Vector3(20.303139, 1, 88.05433),
	"Forest/Tree_5_28": Vector3(6.6141367, 1, 55.332027),
	# chỉnh tay 26/12 (Rừng nấm + bờ suối P2)
	"Forest/Tree_57_41": null, "Forest/Tree_57_42": null, "Forest/Tree_58_44": null, "Forest/Tree_62_48": null, "Forest/Tree_63_48": null, "Forest/Tree_19_76": null,
	"Forest/Tree_73_47": null,
	"Forest/Tree_17_70": Vector3(29.550964, 1, 126.607544), "Forest/Tree_17_76": Vector3(31.964546, 1, 127.52673),
}
