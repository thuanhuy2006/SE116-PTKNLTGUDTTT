class_name ForestNight2Layout
extends RefCounted

## Bố cục NỬA SAU map Rừng đêm (tách ra 26/12/2026) – cùng hệ tọa độ, cùng lưới ô, cùng viền đảo với nửa đầu
## (tools/forest_night_layout.gd) nên cây / vách ở các khu này giữ nguyên như lúc còn chung một scene.
## Foxy đi tiếp trên lối mòn cánh hoa của Cây Trăng (từ phía đông vào) → trạm nghỉ → 7 Rừng già (P5) → trạm nghỉ → bãi Hồ Trăng cũ (đang TRỐNG, để dành nội
## dung mới) → 10 Sân Cổng gai cổ (P6) → 11 Cổ thụ Mẹ (boss).

const FIRST := preload("res://tools/forest_night_layout.gd")

const PART := 2
const ROOT_NAME := "ForestNight2"
const OUTPUT := "res://levels/forest/forest_night_2.tscn"
const TERRAIN := "res://levels/forest/forest_night_2_terrain.res"
const DECOR := "res://levels/forest/forest_night_2_decor.scn"

const LAND := FIRST.LAND

## Khu: [tên, h, tâm x, tâm z, bán kính x, bán kính z, hạt gồ ghề]
const ZONES := [
	["Z7_TramNghi", 0, 158.5, 80.5, 10, 7.5, 31],
	["Z8_Ruong", 0, 152, 50, 5, 4.5, 10],
	["Z8_TramHo", 0, 130, 25, 10, 7, 23],
	["Z8_HoTrang", 0, 100, 22, 14, 14, 11],
	["Z10_San", 0, 70, 37, 12, 7.5, 13],
	["Z10_BaiDanh", 0, 28.5, 27, 17, 11.5, 14],
	["Z10_Den2", 0, 43.5, 9, 5.5, 4.5, 24],
	["Z11_CoThu", 0, 70, 20.5, 11, 8, 25],
]

const ISLANDS := []
const RECTS := []

const PATHS := [
	# lối mòn cánh hoa: nối tiếp nửa đầu, vẫn đi về phía tây; quay ngược lại phía đông là về nửa đầu (`LANE_END`)
	["P_LoiHoa", 0, 5.5, [[204, 86], [190, 85.5], [181, 83.6], [173, 83.2], [165, 81.5]]],
	["P_7_8", 0, 7.0, [[161, 78], [163, 70], [165, 65.5]]],
	["Khu8_a", 0, 9.0, [[164, 65.5], [180, 65.5], [206, 65.5]]],
	["Khu8_ab", 0, 9.0, [[206, 65.5], [206, 52]]],
	["Khu8_b", 0, 9.0, [[206, 52], [186, 52], [167, 52]]],
	["Khu8_bc", 0, 9.0, [[167, 52], [167, 38.5]]],
	["Khu8_c", 0, 9.0, [[167, 38.5], [186, 38.5], [206, 38.5]]],
	["Khu8_cd", 0, 9.0, [[206, 38.5], [206, 25]]],
	["Khu8_d", 0, 9.0, [[206, 25], [180, 25], [150, 25]]],
	["Khu8_Pocket", 0, 5.0, [[167, 52], [160, 51], [152, 50]]],
	["P_8_9b", 0, 8.0, [[150, 25], [140, 25], [130, 24.5], [110, 23]]],
	["P_8_9", 0, 7.0, [[95, 30.5], [91, 37.8], [86, 42], [77, 40]]],
	["Khu11_Bai", 0, 6.0, [[60, 37.5], [52, 36], [42, 32]]],
	["Khu11_Suong1", 0, 5.0, [[60, 34.5], [53, 30], [52, 24], [52, 6], [51, -2]]],
	["Khu11_Suong2", 0, 5.0, [[51, -2], [38, -2.2], [25, -2]]],
	["Khu11_Suong3", 0, 5.0, [[25, -2], [23, 3.6], [26, 8.6], [40, 9]]],
	["Khu11_Tat", 0, 4.0, [[44, 9.5], [52, 10.5]]],
	["P_10_11", 0, 13.0, [[70, 33], [70, 24]]],
]

## Tim đường chính – theo thứ tự đi
const MAIN_ROUTE := [[150, 80], [160, 78], [163, 70], [166, 65.5], [180, 65.5], [206, 65.5], [206, 52], [186, 52], [167, 52], [167, 38.5], [186, 38.5], [206, 38.5], [206, 25],
	[180, 25], [150, 25], [140, 25], [130, 24.5], [100, 22], [94.6, 31.5], [91, 37.8],
	[85.5, 41.8], [78, 39.8], [70, 37], [70, 29], [70, 21]]

## Nhánh sương P6 (đèn 2): cũng có nấm phát quang dẫn đường như đường chính
const P6_BRANCH := [[60, 34.5], [53, 30], [52, 24], [52, 6], [51, -2], [38, -2.2], [25.5, -2], [23.2, 3.2], [26, 8.2], [32, 8.8], [42, 9]]

## Các tuyến có nấm phát quang dẫn đường
const GLOW_ROUTES := [MAIN_ROUTE, P6_BRANCH]
## Bãi không đặt nấm: [x, z, bán kính]
const NO_GLOW := []

## P5: hốc cây chắn sóng [x, z] = tâm lòng hốc, miệng mở về phía TÂY, trong lòng có một đèn (2 con); chặng đầu ngắn (~17 m, học nhịp), sau đó ~31–35 m (ánh sáng 10 s)
const WAVE_SHELTERS := [[183, 63.4], [207.3, 57.5], [177, 49.9], [177, 36.4], [207.3, 33], [183, 22.9]]

const DIRT_CLEAR := []
const STAIRS := []

const CLUMPS := [
	[15.5, 23, 1.2], [41, 20.5, 1.2],   # bãi đánh P6: gốc cây cho Lợn rừng đâm vào (phía bắc bãi – không che Foxy)
]

## Vùng mép rừng phải kín bụi nhìn thấy được – xem tools/forest_night_layout.gd
const FILL_EDGES := []
## Gốc cây phía bắc bãi đánh P6 cho Lợn rừng đâm vào (cụm [41, 20.5] từng chỉ có hộp chặn vô hình, không có cây)
const EXTRA_TREES := [[41, 21, 1]]

const WATERS := []
const LAKES := [
	["MoonLake", -1, 0, [[136, 4], [148, 4], [152, 12], [146, 20], [137, 17]]],
]
const RAVINES := []
const TREE_GROUND := []
const BRIDGES := []
const FALLS := []
const EXTRA_VIEW_LINES := []

const TREE_MIX := [
	[144, 70, 206, 98, {"blossom": 0.85}],      # lối mòn cánh hoa + trạm nghỉ
	[110, 80, 200, 140, {"blossom": 0.18, "conifer": 0.22}],
	[95, -10, 160, 45, {"blossom": 0.2, "conifer": 0.2}],
]
const TREE_MIX_DEFAULT := FIRST.TREE_MIX_DEFAULT

const LANDMARKS := [
	[70, 14.8, 0.0, 1.65],   # Cổ thụ Mẹ; rễ ×2 dài 18 m vươn sang nhánh sương
]
const SHAFTS := []

const SPAWN := [189, 85.4, 90.0]      # x, z, góc quay (độ) – quay mặt về phía tây

## Chỗ sang lại nửa đầu [x, z, bán kính]
const LANE_END := [198.5, 85.9, 4.0]
const PETAL_LANE := [[203, 86], [190, 85.5], [181, 83.6], [173, 83.2], [166, 82], [160.5, 81]]

## Sương theo khu: [tên, x0, z0, x1, z1]
const FOGS := [
	["Fog_Z8", 140, 13, 219, 75],   # P5: sóng sương (FogWave), không phải sương thường trực
	["Fog_Z10", -6, -14, 59, 14],   # P6: chỉ nhánh sương của đèn 2 – sân cổng và bãi đánh thoáng
	["Fog_Z10b", 46, 8, 58.5, 32],   # đoạn đầu nhánh (hành lang giữa bãi đánh và sân Cổ thụ)
]

## Lồng đom đóm (điểm nạp): [x, z]
const CAGES := [[153.5, 79.5], [126.5, 21.0], [68.5, 42.5]]

## Chỉnh tay trong editor – builder áp lại sau khi dựng (quy ước như nửa đầu)
const HAND_EDITS := {
	# cây sát chỗ lối thắt lại → bụi thấp ("bush")
	"Forest/Tree_65_14": "bush", "Forest/Tree_65_19": "bush", "Forest/Tree_49_22": "bush",
	"Forest/Tree_53_24": "bush", "Forest/Tree_53_25": "bush",
	"Forest/Tree_34_0": null, "Forest/Tree_33_1": null, "Forest/Tree_34_1": null, "Forest/Tree_13_13": null, "Forest/Tree_29_17": null,
	"Forest/Tree_10_18": null, "Forest/Tree_44_18": null, "Forest/Tree_57_29": null, "Forest/Tree_53_31": null,
	"ForestWall@79,25": null, "Forest/Tree_48_18": 2,
	"Underground": Vector3(110.429756, -11, 84.51316),
	"Forest/Tree_34_2": Vector3(57.62677, 1, -5.5278034), "Forest/Tree_13_3": Vector3(18.402573, 1, -3),
	"Forest/Tree_12_4": Vector3(16.40257, 1, 0.4657235), "Forest/Tree_41_7": Vector3(83.2072, 1, 23.772152),
	"Forest/Tree_13_12": Vector3(14.377804, 1, 16.244392), "Forest/Tree_12_15": Vector3(14.349537, 1, 21),
	"Forest/Tree_28_16": Vector3(48.08932, 1, 26.414272), "Forest/Tree_46_18": Vector3(81.224396, 1, 27),
	"Forest/Tree_47_19": Vector3(83.62831, 1, 29),
}
