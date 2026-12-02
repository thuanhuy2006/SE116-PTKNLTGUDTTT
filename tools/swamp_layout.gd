class_name SwampLayout
extends RefCounted

## Bố cục map Đầm lầy (levels/swamp/swamp.tscn) – bản v8 "4 ĐẢO, MỖI ĐẢO CHIA BÃI" – dạng DỮ LIỆU, tools/swamp_builder.gd đọc.
## Thiết kế: tài liệu "Thiết kế map Đầm lầy – 4 đảo tuyến tính" (Claude Docs) + sơ đồ v8 (chia bãi).
##
## Tuyến: ① Bến Cổ → thuyền → ② Bãi Bùn → cầu phao → ③ Rừng Đước → lối lá sen → ④ Đảo Tổ → cổng boss.
## MỖI ĐẢO MỘT HỒ, mực nước riêng (`LAKES`); hồ chia theo đảo gần nhất (+ `LAKE_PAINT`), giữa hai hồ là ĐẬP – chỉ hở
## ở cửa đập (`GATES`). Mỗi đảo = vài BÃI nhỏ (20–30 m, giữa trống cho trận đánh, mép có trang trí chắn – `BORDERS`,
## chừa lối vào / ra), nối nhau bằng lối đổi theo mực nước. Màu mực nước: Thấp nâu · Vừa xanh lá · Cao xanh nước.
## ① tuyến thẳng: A Bến (trạm chỉ ▼) → hạ Thấp, đường đá → C Vịnh xác thuyền → bậc đá lên B Nhà sàn (trạm
##    ▲ ▼) → dâng Cao, thuyền nổi ở cầu tàu → bắn đứt cọc neo → thuyền qua cửa đập.
## ② A Bến tàu → hạ Thấp → B Chảo cá sấu (van A giữa chảo, van B đảo trong ao, van C trên mỏm) → D Đầu cầu phao
##    (chìa khóa) → cầu phao 3 nhịp (hồ ③).
## ③ A Đầu cầu → B Rừng giữa → lối một chiều xuống C Lòng hồ cạn (hồ riêng) → nhặt Ấn 2: ĐẬP VỠ, chạy lũ theo các gờ
##    gỗ men vách (2 đá thờ) → D Bờ cao (miếu) → canh 2 hàng lá sen trôi ngược chiều → ④.
## ④ bến tới → tầng 1 (đợt 1) → nước tự dâng 4 → sàn nổi lên tầng 2 (đợt 2) → dâng 8 → tầng 3 (tinh anh, Ấn 3) →
##    bệ 3 Ấn → cây Tổ hút cạn hồ → cổng boss lộ dưới chân đảo.
## TỌA ĐỘ: mét thế giới, x tây → đông, z bắc → nam (camera nhìn từ phía nam).

const START_LEVEL := 1
const TIER_Y := [0.45, 2.45, 4.45, 6.45, 8.45, 4.45, -3.55]
## Bậc vách dựng (không thềm nước nông)
const STEEP_TIERS := [3, 4, 5, 6]
const TERRACE := 4.0
const BED_Y := -1.6
const MAP_MIN := Vector2(60, 70)
const MAP_MAX := Vector2(300, 465)   # nước phía nam Bến Cổ tới z 465 = chỗ trận bè mở màn (`RAFT_*`)
## Đồ trang trí rải ngẫu nhiên (lá súng, dương xỉ…) chỉ lấy trong phần bản đồ cũ (z ≤ 390) – vùng trận bè để trống
const DECOR_MAX_Z := 390.0
const LAKE_CELL := 2.0

## Hồ: [tên, các mực nước (y), mực lúc vào map, tâm đảo x, z, bán kính x, z (chia hồ theo đảo gần nhất)]
const LAKES := [
	["Ho_BenCo", [0.0, 2.0, 4.0], 1, 118, 344, 40, 26],
	["Ho_BaiBun", [0.0, 2.0, 4.0], 2, 236, 312, 40, 48],
	["Ho_RungDuoc", [0.0, 2.0, 4.0], 0, 217, 209, 40, 30],
	["Ho_DaoTo", [0.15, 0.7, 2.5], 1, 197, 129.6, 40, 28],   # ④: [rút khỏi bãi đấu (sau 3 Ấn – ngoài bãi vẫn là nước), triều rút – nước ngập mắt cá, triều dâng] – `TideTree`
	["Ho_LongHo", [-9.8, 4.1], 0, -1, -1, 0, 0],
]
## Vẽ đè số hồ: [số hồ, "rect", x0, z0, x1, z1] | [số hồ, "ellipse", cx, cz, rx, rz]
const LAKE_PAINT := [
	[2, "rect", 222, 230, 248, 257],          # lạch cầu phao (hồ ③)
	[2, "rect", 198, 160, 242, 182],          # lối lá sen (hồ ③)
	[4, "rect", 199, 191, 241, 232],          # hố lòng hồ cạn giữa ③ (chạy lũ) + hẻm lối xuống
]
## Cửa đập: [tên, x, z, bề rộng, khe theo trục z, (cánh chắn mỗi bên m – tường vô hình nối tiếp 2 trụ, chặn nhảy từ
## đỉnh đập vòng qua cửa)]; "auto" = chỗ tuyến thuyền cắt đập
const GATES := [
	["Gate_BenCo", "auto", 0, 10.0, false],
	["Gate_BaiBun", 236, 258.5, 9.0, false, 9.0],
	["Gate_RungDuoc", 220, 161.2, 9.0, false],
]

## Bãi: [tên, bậc, tâm x, tâm z, bán kính x, bán kính z, số vành bậc thấp hơn (mặc định = bậc)]
const ZONES := [
	# ① Bến Cổ
	["Z1_A_Ben", 2, 93, 359, 14, 10, 0],
	["Z1_C_Vinh", 0, 129, 359, 19, 11, 0],
	["Z1_C_Bac", 1, 124, 341, 3.5, 3.5, 0],
	["Z1_B_NhaSan", 2, 133, 325, 12, 7.5, 0],
	["Z1_DaoEch", 2, 161, 319, 3.5, 3.5, 0],
	# ② Bãi Bùn
	["Z2_A_BenTau", 2, 204.5, 330, 13, 10, 0],
	["Z2_Chao", 2, 238.5, 316, 28, 24, 0],
	["Z2_C_MomVan", 3, 258, 296, 6, 5, 0],
	["Z2_D_DauCau", 2, 235, 273.5, 7.5, 7, 0],   # chỉ là đầu cầu tàu nhỏ (rương) – không còn trạm
	# ③ Rừng Đước
	["Z3_RungDuoc", 2, 217, 209, 40, 30, 0],
	# ④ Đảo Tổ
	# ④ Đảo Tổ: lòng chảo thấp (ngập khi triều dâng) + nền Cây Tổ vách dựng phía bắc (hốc cây khoét ở mặt nam – `DEEPS`)
	["Z4_Ben", 5, 220, 156.6, 8, 5, 0],   # bến vách dựng – xuống bãi đấu bằng 1 dốc (`RAMPS`), chân dốc có rễ khóa
	["Z4_Basin", 0, 200, 144, 22, 14, 0],
	["Z4_Tree", 5, 201, 123, 10, 7, 0],
]
## Lối trên đất: [tên, bậc, bề rộng, [[x, z], ...]]
const PATHS := [
	["P1_DuongDa", 0, 5.0, [[104, 359], [112, 359]]],
	["P2_ChaoDau", 2, 5.0, [[237, 294], [235, 279]]],
]
## Khoét (chỉ hạ): [tâm x, tâm z, [[bán kính x, bán kính z, y, độ chuyển], ...] từ ngoài vào]
const CARVES := [
	[238.5, 316, [[22, 18, 2.45, 4.0], [17, 13, 0.45, 4.0]]],   # ② chảo bùn + khán đài
	[228.5, 314, [[5, 4.5, -0.25, 2.5]]],                        # ② ao NÔNG trong chảo (cột đá ếch) – lội được, không thành hố kẹt
	[210.5, 186.8, [[3.2, 2.2, 3.75, 1.2]]],                     # ③ vũng suối sau thác bị chặn (nông – lội được)
	# ③ lạch nước xen giữa rừng đước (dải đất kín tây hố / đông hẻm – sau hàng rễ, không đi tới): đáy 1,8 (sâu 2,2 m khi hồ Cao 4,0 – đủ sẫm màu nước) →
	# cây đước đứng giữa nước; cách mép hố ≥ 4 m (không đụng hồ lòng hố – không sinh đập)
	[184.5, 206, [[5.7, 3.8, 1.8, 1.8]]], [190.5, 213.5, [[3.5, 4.9, 1.8, 1.6]]], [183.5, 221, [[5.1, 3.5, 1.8, 1.6]]],
	[189.5, 228.5, [[3.8, 3.0, 1.8, 1.4]]], [249.5, 205.5, [[4.1, 3.5, 1.8, 1.5]]], [252, 215, [[4.3, 4.6, 1.8, 1.6]]],
	[248, 224.5, [[3.5, 3.2, 1.8, 1.4]]], [181.5, 213, [[3.5, 4.1, 1.8, 1.4]]], [255.5, 221, [[3.5, 4.3, 1.8, 1.4]]],
	[246.5, 211.5, [[2.4, 3.2, 1.8, 1.2]]], [193, 220.5, [[2.4, 3.5, 1.8, 1.2]]],
]
## Đắp (chỉ nâng): [tâm x, tâm z, bán kính, y]
const RAISES := [[228.5, 314, 1.8, 2.45],   # ② cột đá giữa ao, ngang vành chảo (ếch đứng lúc nước Vừa)
	[192, 152, 3.0, 3.2], [207, 153, 3.0, 3.2]]   # ④ 2 gò nhỏ giữa bãi (`MOUNDS4`) – khô khi triều dâng
## Lạch sâu chữ nhật: [x0, z0, x1, z1, độ chuyển]
## [x0, z0, x1, z1, độ chuyển, (y đáy – mặc định BED_Y)]
## cột 7 (tùy chọn) = true: đáy KHÔ (tô như đất – phân biệt rõ với nước dâng)
## ③: hố chạy lũ (đáy −9,5, sâu 14 m) · hẻm lối xuống phía đông (đáy −4,5 – chiếu nghỉ 2), ngăn với hố bằng sườn đá
## x 227–230 (cao ngang mép)
const DEEPS := [[229, 236.5, 241, 257.5, 1.0], [199, 191, 227, 232, 0.4, -9.5, true], [230, 191, 241, 232, 0.4, -4.5, true],
	[197, 124.5, 205, 131.6, 0.5, 0.45, true]]   # ④ hốc gốc Cây Tổ (đáy ngang lòng chảo – ngập khi triều dâng)
## Dốc / bậc thẳng (đắp đè lên sau `DEEPS`): [x0, z0, x1, z1, y đầu, y cuối, trục ("x": đầu ở x0 | "z": đầu ở z0)]
## ③ lối xuống men vách đông, đi về bắc: dốc 1 (từ cầu phao) → chiếu nghỉ 1 → dốc 2 → chiếu nghỉ 2 (đáy hẻm) → dốc 3
## qua khe sườn đá (hẻm) xuống đáy hố
const RAMPS := [
	# ④ dốc lên 3 gò cao (tránh triều dâng)
	[189.0, 138.0, 193.5, 140.6, 3.2, 0.45, "x"],   # bờ cao tây: dốc đông
	[181.0, 143.0, 183.6, 147.5, 3.2, 0.45, "z"],   # bờ cao tây: dốc nam
	[203.5, 135.0, 208.0, 137.6, 0.45, 3.2, "x"],   # bờ cao đông: dốc tây
	[213.0, 140.0, 215.6, 144.5, 3.2, 0.45, "z"],   # bờ cao đông: dốc nam
	[195.0, 151.0, 199.5, 153.4, 3.2, 0.45, "x"],   # gò nhỏ 1: dốc đông
	[205.8, 145.5, 208.2, 150.0, 0.45, 3.2, "z"],   # gò nhỏ 2: dốc bắc
	[216.4, 144.5, 220.6, 151.8, 0.45, 4.45, "z"],   # bến → bãi đấu
	[230, 224, 241, 232, 0.45, 4.45, "z"],      # dốc 1
	[230, 212, 241, 224, 0.45, 0.45, "z"],      # chiếu nghỉ 1 (đợt 1)
	[230, 204, 241, 212, -4.5, 0.45, "z"],      # dốc 2 (chiếu nghỉ 2 = đáy hẻm −4,5, đợt 2)
	[222, 193.5, 230.5, 197.5, -9.5, -4.5, "x"],   # dốc 3 qua khe sườn đá xuống đáy hố
]

## Trạm: [tên, x, z, số hồ cần gạt (−1 = chỉ checkpoint), cần ("both" | "down")]
const TRAMS := [
	["BenCo_A", 88, 359, 0, "down"],
	["BenCo_B", 128, 323, 0, "both"],
	["BaiBun", 199, 329, 1, "both"],
	["RungDuoc", 225.5, 234.5, -1, ""],
	["DaoTo", 216, 158, -1, ""],
	["DaoTo_BoTay", 184, 139.5, -1, ""],
	["DaoTo_BoDong", 213, 136.5, -1, ""],
]
const CHECKPOINTS := [[217.5, 186.8]]   # ③ chỗ thoát lũ lên mép bắc hố (miếu)
const SPAWN := [86, 364]   # (không dùng khi có trận bè – Foxy bắt đầu trên bè, xem `RAFT_START`)
## Trận bè MỞ MÀN ngay trong map (KillCountEncounter): bè 16 × 14 m đứng yên ở `RAFT_START` lúc đánh (cảnh 2 bờ
## `SwampDrift` trôi qua – cảm giác bè trôi), thắng thì bè chạy THẬT lên bắc tới `RAFT_DOCK` (mép bắc bè chạm cầu ván
## sàn cập bè của bến gỗ `RAFT_PIER` – `RaftPier`); `RAFT_LAND` = chỗ đứng trên bờ (điểm hồi sinh sau khi cập).
## Bến gỗ Bến Cổ: [x, z đầu bến trên bãi A, y mặt ván] – cầu ván 9 m → cầu dốc 5 m hạ 1,9 m → sàn cập bè 3 m (mép z 383)
## Chỗ nấp ếch: [x, z cục bộ quanh tâm bè lúc đánh, kiểu 0 khúc gỗ / 1 gò lau / 2 xác thuyền] – ngoài đường bè chạy vào bến
const RAFT_SIZE := Vector2(16.0, 14.0)
const RAFT_DECK := 0.5
const RAFT_PIER := [93.0, 366.0, 4.5]
const RAFT_START := [93.0, 426.0]
const RAFT_DOCK := [93.0, 390.0]
const RAFT_LAND := [93.0, 364.0]
const RAFT_PERCHES := [[-18.0, -4.0, 0], [18.0, -4.0, 1], [13.0, -16.0, 2]]

## Nhà sàn / sàn gỗ: [tên, tâm x, tâm z, rộng x, sâu z, y mặt sàn, chòi, góc y độ, (model nhà sàn tre trong
## assets/models/swamp/props/, sâu chòi m – chòi phần bắc, hiên nam)]
## "Ledge_*" = gờ gỗ men vách hố lòng hồ cạn (đường chạy lũ – xem `FLOOD_ROUTE`)
const HOUSES := [
	["NhaSan_BenCo", 140, 321, 6, 5, 5.8, true, 0, "stilt_hut_6x5", 3.3],
	["Pier_CauPhao", 235, 263, 6, 14, 4.5, false, 0],
	["Ledge_1", 200.7, 198, 3.4, 4, -8.2, false, 0],
	["Ledge_2", 200.7, 203.5, 3.4, 4, -6.9, false, 0],
	["Ledge_4", 200.7, 214.5, 3.4, 4, -4.3, false, 0],
	["Ledge_5", 201.6, 220.3, 5.2, 4.5, -3.4, false, 0],   # gờ đá thờ (góc tây nam) – đầu cầu mục
	["Cot_P6", 215.2, 220.5, 4.4, 4, -2.6, false, 0],     # bệ cột đứng giữa hố (cột chạm đáy) – khe 6 m sang gờ 7: nhảy + lướt
	["Ledge_7", 225.1, 217.5, 3.4, 15, -1.8, false, 0],   # vách đông, có mành dây leo
	["Ledge_9", 225.1, 201, 3.4, 4, 0.7, false, 0],
	["Mieu_Sen", 237, 182, 5, 4, 5.4, true, 0, "stilt_hut_5x4", 2.5],
]
## Đá thờ (checkpoint) giữa đường chạy lũ: [tên, gờ ("" = đáy hố), mực nước lùi khi hồi sinh ở đó, x, z].
## Đá thờ đáy hố tự thành điểm hồi sinh lúc nhổ Ấn 2
const FLOOD_STONES := [["DaTho_Day", "", -9.8, 216.0, 199.5], ["DaTho_1", "Ledge_5", -6.0, 200.0, 221.6]]
## Thác bị chặn: đập rễ trên vách bắc hố (nước rỉ qua kẽ rễ; vỡ khi nhổ Ấn 2): [x, z, y, góc y độ]; đỉnh thác x, y, z, rộng
const ROOT_DAM := [210.5, 191.4, 0.2, 0]
const FLOOD_FALL := [210.5, 3.9, 191.7, 4.6]
## Ụ rễ giữ Ấn 2 dưới đáy hố [x, z]
const SEAL_MOUND := [211.0, 205.0]
## Vũng suối sau thác: [x, z, y mặt nước, rộng x, sâu z]
const SPRING_POOL := [210.5, 186.8, 4.12, 5.6, 3.8]
## Sạt lở bịt khe sườn đá (lối cũ) khi đập vỡ: [x0, z0, x1, z1]
const ROCKFALL := [225.8, 193.2, 230.6, 197.8]
## Hàng rễ chống đước (chắn thật, có va chạm theo hình – cao 3,5 m > tầm nhảy): [tên, [[x, z], …], nguồn mở (tên
## node, "" = chắn mãi), thuộc tính nguồn ("is_on" mặc định), lia camera khi mở, (y mặt đất – rễ chắn trong hẻm thấp
## hơn mép: phải ghi rõ, không thì dò địa hình ở 2 đầu – đầu đoạn chạm vách sẽ lấy nhầm độ cao mép)]
const ROOT_BARRIERS := [
	["Roots_Tay", [[198.3, 190.3], [198.3, 232.7]], "", "", false],                          # mép tây hố
	["Roots_Nam", [[198.3, 232.7], [217.4, 232.7]], "", "", false],                            # mép nam hố (đoạn tây)
	["Roots_CauGo", [[217.4, 232.7], [222.0, 232.7]], "FloodRun", "", false],                 # đầu nam cầu phao lòng hố: héo khi thoát lũ
	["Roots_Nam_Dong", [[222.0, 232.7], [228.5, 232.7], [228.5, 197.9]], "", "", false],     # mép nam hố (đoạn đông) + sườn đá
	["Roots_SuonBac", [[228.5, 193.1], [228.5, 190.3]], "", "", false],                      # sườn đá phía bắc khe
	["Roots_Bac_Tay", [[189.3, 190.3], [216.6, 190.3]], "", "", false],                        # bờ bắc (dải tây + mép bắc hố)
	["Roots_Thoat", [[216.6, 190.3], [222.8, 190.3]], "FloodRun", "started", false],         # chỗ thoát: bật ra khi lũ
	["Roots_Bac_Dong", [[222.8, 190.3], [241.7, 190.3]], "", "", false],                     # mép bắc hố + hẻm
	["Roots_Dong", [[241.7, 190.3], [241.7, 232]], "", "", false],                           # mép đông hẻm
	["Roots_DongBac", [[241.7, 190.3], [256, 190.3]], "", "", false],                          # dải đông (rừng kín) – chắn mãi
	["Roots_Doc2", [[230.2, 211.6], [241.2, 211.6]], "Wave_RungDuoc_1", "", false, 0.35],          # chiếu nghỉ 1 → dốc 2
	["Roots_Hem", [[231.0, 193.2], [231.0, 197.8]], "Wave_RungDuoc_2", "", false, -4.5],           # chiếu nghỉ 2 → khe xuống đáy
]
## Hàng rễ dọc bờ đảo (sinh điểm theo elip, kéo vào tới chỗ đất ≥ mép − 0,3): [tên, tâm x, z, bán kính x, z, góc đầu,
## góc cuối (độ, 0 = đông, 90 = nam; đi theo chiều giảm), bước góc, điểm nối cuối [x, z]]
## ③ bờ tây: từ bờ tây bãi miếu vòng qua dải đất phía tây hố xuống góc tây nam, nối vào hàng rễ mép nam hố
const SHORE_FENCES := [["Roots_BoTay", 217, 209, 37.5, 27.5, 240.0, 118.0, 7.0, [198.3, 232.7]]]
## Rừng đước trang trí đảo ③ (tools/mangrove_builder.gd): vùng rải dày [x0, z0, x1, z1, bước] – dải đất kín phía tây hố,
## dải phía đông hẻm; vành bờ đảo ③ (`BORDERS` có tâm 217, 209) dùng cây đước thay cây chết
const MANGROVE_FILL := [[179, 201, 197, 231, 4.6], [243.5, 201, 254, 229, 4.6]]   # z ≥ 201: không đứng ngay phía nam bãi miếu (che camera)
const MANGROVE_ISLAND := [217, 209]
## Cụm rễ bò thêm (x, z, cỡ) – chiếu nghỉ lối xuống, chân vách
const ROOT_SPRAWLS := [[231.4, 222.6, 0.9], [239.6, 213.4, 0.8], [239.7, 192.6, 0.9], [231.6, 202.6, 0.8],
	[201.0, 186.5, 1.1], [232.5, 186.0, 1.0], [244.5, 186.6, 1.0]]
## Không khí rừng đước ③ (`MangroveAtmosphere`): vùng (x, z, rộng, sâu) – trong vùng sương nền dày hơn, có bào tử, bọt khí
const ATMOS_AREA := Rect2(170, 160, 95, 90)
## Sương mỏng trên đáy hố lũ: [x, z]
const ATMOS_PIT_MIST := [[206, 200], [219, 207], [208, 224], [221, 226], [212, 214]]
## Tia nắng xuyên tán đước: [x, z, số tia, bán kính cụm, dài tia]
const ATMOS_SHAFTS := [[212, 212, 3, 6.0, 22.0], [236, 216, 2, 3.0, 15.0], [222, 184, 3, 6.0, 15.0], [247, 186, 2, 3.5, 14.0]]
## Đồ trang trí (tools/swamp_props_builder.gd – không va chạm): [kiểu, x, z, góc xoay (độ), cỡ, (y)]; y mặc định = mặt đất.
## Kiểu: nipa_l / nipa_s (dừa nước) · bones_a / bones_b / bones_s / fish (xương).
## Vật cao (dừa nước lớn) chỉ đặt ở mép bắc / chỗ không đi được – không đứng phía nam lối đi (che Foxy).
const SWAMP_PROPS := [
	# ① Bến Cổ: dừa nước mép bắc bãi bến + bãi nhà sàn + đảo ếch; xương lộ ở đáy vịnh khi hạ nước
	["nipa_l", 86, 348, 20, 1.0], ["nipa_s", 100, 349, 140, 1.0], ["nipa_l", 122, 318.5, 75, 0.9], ["nipa_s", 143, 318, 200, 1.1],
	["nipa_l", 161, 312.5, 300, 0.85], ["bones_b", 117, 364, 35, 1.0], ["fish", 138, 368, 110, 1.0], ["fish", 109, 351, 250, 0.9],
	# ② Bãi Bùn: dừa nước vành bắc chảo + đầu cầu; xương trong đáy chảo cá sấu
	["nipa_l", 224, 296, 10, 1.0], ["nipa_s", 250, 296.5, 160, 1.0], ["nipa_l", 263.5, 301, 250, 0.9], ["nipa_s", 193, 322, 60, 1.1],
	["nipa_l", 226, 266, 120, 0.9], ["nipa_s", 244.5, 266, 30, 1.0],
	["bones_a", 247, 321, 115, 1.0], ["bones_s", 242, 307, 20, 1.0], ["fish", 234.5, 318, 200, 1.0], ["bones_b", 224, 323, 280, 0.95],
	# ③ Rừng Đước: dừa nước bờ bắc + dải đước kín; xương đáy hố lũ + cạnh miếu
	["nipa_l", 187, 191, 40, 0.9], ["nipa_s", 203, 180, 90, 1.0], ["nipa_l", 229, 179, 300, 1.0],
	["nipa_l", 245, 184, 210, 0.9], ["nipa_s", 248.5, 188.5, 130, 1.0],
	["nipa_s", 182, 205, 0, 1.1], ["nipa_l", 255, 222, 80, 0.9],
	["bones_a", 205.5, 223, 60, 1.0], ["bones_b", 220, 214, 200, 1.0], ["fish", 204, 211, 30, 1.0], ["bones_s", 223.5, 226.5, 300, 1.0],
	["bones_s", 202.5, 229, 140, 0.9],
]

## Ván mục (sụp sau `delay` s đứng lên): [tên, tâm x, z, rộng x, sâu z, y mặt, delay, cầu]
const ROTTEN := [
	["Plank_P3", 200.7, 209, 3.4, 4.0, -5.6, 0.6, false],
	["Plank_Cau_1", 205.7, 220.5, 2.9, 2.0, -3.4, 0.55, true],
	["Plank_Cau_2", 208.6, 220.5, 2.9, 2.0, -3.4, 0.55, true],
	["Plank_Cau_3", 211.5, 220.5, 2.9, 2.0, -3.4, 0.55, true],
	["Plank_P8", 225.1, 206.5, 3.4, 4.0, -0.6, 0.6, false],
	["Plank_P10", 220.8, 192.9, 4.4, 3.4, 2.0, 0.6, false],   # vách bắc – nhảy lên mép bắc là thoát
]
## Mành dây leo chắn gờ 7 (chém 1 nhát): [x, y, z, rộng]
const FLOOD_VINE := [225.1, -1.8, 213.0, 3.4]
## Tim đường chạy lũ (nước bám theo tiến độ trên tuyến này): [x, y, z] …
const FLOOD_ROUTE := [[211, -9.5, 205], [203.5, -9.5, 198], [200.7, -8.2, 198], [200.7, -6.9, 203.5], [200.7, -5.6, 209],
	[200.7, -4.3, 214.5], [201.6, -3.4, 220.5], [212.5, -3.4, 220.5], [215.2, -2.6, 220.5], [225.1, -1.8, 220.5],
	[225.1, -1.8, 210.5], [225.1, -0.6, 206.5], [225.1, 0.7, 201], [221.5, 2.0, 193.5], [219.8, 4.45, 189.0]]
## Đợt nước trào: [nút (is_on), m, chữ HUD]
const FLOOD_SURGES := [["Vine_Flood", 0.9, "Dây leo đứt – nước trào lên!"], ["Plank_Cau_1", 1.0, "Cầu mục rung lên – nước trào!"],
	["Plank_P10", 1.3, "Đập vỡ thêm một mảng!"]]
## Cầu tàu: [tên, a, b, y, rộng]
const DOCKS := [
	["Dock_BenCo", [141, 329], [141, 349.6], 4.5, 3.6],
	["Dock_BaiBun", [194, 332], [188.6, 332], 4.5, 3.6],
]

## Phà: [tên, kiểu, góc y độ, tuyến [[x, z], ...], mực tối thiểu để nổi (y)]
const FERRIES := [
	["Boat_XacThuyen", "boat", 0, [[141, 355], [163, 356], [178, 345], [186.8, 332]], 3.95],
]

## Cầu phao (hồ ③): [tên, x, z, nổi từ (y | −99), nổi tới (y | 99)] – nằm trên đáy lạch tới khi mở cửa đập ②: nước
## tràn vào, hồ ③ lên Cao (`GATE_RAISE`), cả 4 phao nổi ngang mặt cầu tàu thành cầu liền
const PONTOONS := [
	["Pontoon_1", 235, 253.2, -99, 99],
	["Pontoon_2", 235, 248.2, -99, 99],
	["Pontoon_3", 235, 243.2, -99, 99],
	["Pontoon_4", 235, 238.2, -99, 99],
]
## ③ Cầu phao LÒNG HỐ (lối quay về ② sau khi thoát lũ – hẻm cũ ngập + khe sạt lở): [tên, x, z]. Ẩn tới khi thoát lũ
## (`FloodRun.done`), rồi trồi lên nổi ngang mặt nước lũ đầy hố (4,1 ≈ mép 4,45) thành cầu liền bờ bắc (chỗ thoát,
## `Roots_Thoat`) ↔ mép nam (`Roots_CauGo` héo) – ngay cạnh trạm `Tram_RungDuoc` / cầu phao sang ②.
const PIT_PONTOONS := [
	["Phao_LongHo_1", 219.7, 193.5], ["Phao_LongHo_2", 219.7, 198.06], ["Phao_LongHo_3", 219.7, 202.63],
	["Phao_LongHo_4", 219.7, 207.19], ["Phao_LongHo_5", 219.7, 211.75], ["Phao_LongHo_6", 219.7, 216.31],
	["Phao_LongHo_7", 219.7, 220.88], ["Phao_LongHo_8", 219.7, 225.44], ["Phao_LongHo_9", 219.7, 230.0],
]
## Cửa đập mở thì dâng hồ: [cửa, số hồ, mực, điểm camera x, y, z]
const GATE_RAISE := [["Gate_BaiBun", 2, 2, 235.5, 3.0, 249.0]]
## Trụ đá giữa cầu có cần nâng nước: [tên, x, z, y mặt trụ, cao vùng nhận đòn của cần] (bản v8 bỏ – cầu tự nổi)
const PILLARS := []
## ④ BÃI ĐẤU NHỊP TRIỀU – bờ cao lớn sát mép (đỉnh 3,2 > triều dâng 2,5, mỗi bờ 2 dốc + checkpoint): [x0, z0, x1, z1, y]
const LEDGES4 := [[179, 136, 189, 143, 3.2], [208, 133, 218, 140, 3.2]]
## gò nhỏ giữa bãi (thoát gấp): [x, z, bán kính] (khớp `RAISES`)
const MOUNDS4 := [[192, 152, 3.0], [207, 153, 3.0]]
## ván gỗ neo xích nổi theo triều (chỗ đứng tạm giữa 2 gò nhỏ): [tên, x, z, góc y độ, mục (đứng lâu thì sụp – không dùng)]
const PLANKS4 := [["Plank_2", 199.5, 156.5, 90, false]]
const TIDE_TREE := [201, 120.5]

## ② Cửa xả trên vành chảo bùn (lộ ra lúc nước Vừa) – bè rác chặn, bắn / quật để thông; đủ hết mới hạ được nước
## xuống Thấp. [tên, góc quanh tâm chảo (độ, 0 = đông, 90 = nam)] – chỉ đặt ở nửa bắc / đông (mặt cống quay về nam / tây, camera nhìn thấy; cửa xả nửa nam quay lưng về camera, bị nóc cống che); đặt trên elip `DRAIN_RING` [tâm x, z, rx, rz]
const DRAIN_RING := [238.5, 316, 17.2, 13.6]
const DRAINS := [["Drain_TayBac", -120.0], ["Drain_Dong", 10.0], ["Drain_DongBac", -50.0]]
## ② Ba cá sấu chúa dưới đáy chảo (đợt `Wave_CaSau`, ra lần lượt – `WAVE_PACE`)
const CROCS := [[242.5, 316], [233.5, 310.5], [240, 324]]
## ② Ấn 1 nằm dưới đáy chảo – ngập nước lúc Cao / Vừa, lộ ra khi xả xuống Thấp (nhặt được giữa trận cá sấu)
const SEAL1 := [235.5, 319.5]

## ③ → ④ lối lá sen: 2 hàng trôi qua lại NGƯỢC CHIỀU nhau – người chơi canh lá trôi tới trước mặt mà nhảy (bờ ③ → hàng 1
## → hàng 2 → bến ④). Mỗi hàng [z, x đầu, x cuối, tốc độ trung bình m/s, chiều (1 = bắt đầu đi đông), số lá, khoảng cách lá];
## cùng nhịp → 2 hàng luôn ngược chiều, tới đầu hàng chậm lại rồi QUAY ĐẦU (không chìm). Mép bờ ③ ~z 178,6, mép bến ④ ~z 161,6
## (lá Ø 3,2 m → mỗi khoảng nước phải nhảy 2,8–4 m)
const LILY_ROWS := [[173.3, 207, 233, 2.8, 1, 2, 9.0], [167.6, 207, 233, 2.8, -1, 2, 9.0]]

## Đồ nhặt: [tên, x, z, y (−1 = mặt đất), đích, kiểu, thông báo]; x < 0 = trên thuyền
## Đồ nhặt nằm đúng chỗ quái giữ (`REVEAL`) chỉ hiện ra khi quái đó chết
const PICKUPS := [
	["Seal_1", SEAL1[0], SEAL1[1], -1, "", "seal", "Nhặt được Ấn thứ nhất – Ấn bay về mặt tượng đá dưới gốc Cây Tổ!"],
	["Seal_2", 211, 205, -1, "", "seal", "Nhặt được Ấn thứ hai… rễ quanh bệ héo rũ"],
	["Seal_3", 200, 146, -1, "", "seal", "Nhặt được Ấn thứ ba!"],
]
## Đồ nhặt hiện ra khi quái chết: [đồ nhặt, quái (tên node), lệch x]
const REVEAL := [["Seal_3", "Wave_DaoTo_5", 0.0]]

## Đợt quái: [tên, kích hoạt, tham số, tâm x, z, [[loại, x, z, (trồi từ x, z)], ...], y riêng (tùy chọn)]
## kích hoạt: "near" (bán kính) · "level" ([số hồ, mực]) · "source" (tên node) · "hp_below" ([tên quái, tỉ lệ])
## Loại "bee" tạm thay Muỗi đầm, "wraith" tạm thay Hồn đầm lầy (quái mới làm sau)
const WAVES := [
	["Wave_BenCo_1", "near", 14.0, 93, 359, [["leech", 88, 353, 86, 345], ["leech", 100, 354, 104, 346], ["leech", 98, 365, 100, 373], ["leech", 86, 364, 80, 370], ["rabbit", 96, 357], ["rabbit", 90, 361]]],
	["Wave_BenCo_2", "level", [0, 0], 129, 359, [["scarab", 122, 355], ["scarab", 126, 351], ["scarab", 133, 353], ["scarab", 136, 363], ["scarab", 128, 366], ["scarab", 120, 363]]],
	["Wave_BenCo_3", "level", [0, 2], 136, 333, [["frog", 161, 319], ["frog", 152, 342], ["leech", 136, 331, 144, 336], ["leech", 130, 332, 128, 339], ["leech", 125, 329, 119, 333]]],
	["Wave_BaiBun_1", "near", 14.0, 204.5, 330, [["beetle", 208, 325], ["beetle", 212, 335], ["boar", 199, 335], ["boar", 207, 322]]],
	["Wave_BaiBun_2", "level", [1, 1], 238.5, 316, [["frog", 228.5, 314], ["leech", 247, 330.5, 243, 324], ["leech", 255.5, 309, 250, 311]]],
	["Wave_CaSau", "level", [1, 0], 238.5, 316, [["croc", CROCS[0][0], CROCS[0][1]], ["croc", CROCS[1][0], CROCS[1][1]], ["croc", CROCS[2][0], CROCS[2][1]]]],
	["Wave_RungDuoc_1", "near", 6.5, 235.5, 218, [["spider", 233.5, 214.5], ["spider", 239, 214.5], ["bee", 236.5, 215], ["bee", 239, 217]], 0.45],
	["Wave_RungDuoc_2", "near", 7.0, 235.5, 197.5, [["spider", 233.5, 194], ["spider", 238.5, 200], ["bee", 236.5, 194], ["bee", 239, 196], ["bee", 234, 200]], -4.5],
	["Wave_RungDuoc_3", "near", 13.0, 212, 206, [["golem", 216, 210], ["scarab", 206, 211], ["scarab", 212, 214], ["scarab", 219, 205]], -9.5],
	["Wave_RungDuoc_Bay", "source", ["FloodRun", 0], 213, 206, [["flybee", 213, 184], ["flyvulture", 203, 183], ["flyvulture", 224, 183]]],
	# đợt 4 trên bờ cao ③ (trước lối lá sen) – không đặt quái dưới hồ / trên đường lá sen
	["Wave_RungDuoc_4", "near", 13.0, 220, 184, [["spider", 211, 185], ["spider", 229, 184], ["vulture", 220, 181]]],
	# ④ bãi đấu nhịp triều: đợt ra theo CHU KỲ TRIỀU (`TideTree` – `TIDE_WAVES`: đợt k ra ở pha đó, khi đợt trước đã hạ);
	# quái đất (ngập thì đứng im, miễn sát thương) · quái bơi (nổi, đánh lên gờ) · quái bay (đánh người núp trên gờ)
	["Wave_DaoTo_1", "source", ["TideTree", 0.0], 200, 146, [["scarab", 198, 146], ["scarab", 203, 149], ["scarab", 206, 143], ["bee", 200, 141]]],
	["Wave_DaoTo_2", "source", ["TideTree", 0.0], 200, 146, [["leech", 194, 146, 190, 148], ["leech", 206, 147, 210, 150], ["frog", 200, 151]]],
	["Wave_DaoTo_3", "source", ["TideTree", 0.0], 200, 146, [["golem", 200, 147], ["spider", 194, 151], ["spider", 207, 142], ["vulture", 200, 144]]],
	["Wave_DaoTo_4", "source", ["TideTree", 0.0], 200, 146, [["croc", 200, 150], ["leech", 195, 144, 192, 146], ["leech", 205, 148, 208, 150], ["bee", 203, 145]]],
	# tinh anh (con ĐẦU của đợt – giữ Ấn 3, `REVEAL`) + 2 Đỉa
	["Wave_DaoTo_5", "source", ["TideTree", 0.0], 200, 146, [["wraith", 200, 146], ["leech", 197, 146, 194, 144], ["leech", 203, 150, 206, 152]]],
]
## Nhịp ra quái riêng của đợt: {tên: [first_batch, spawn_gap s, max_alive]} (mặc định 2, 1,8, 3)
const WAVE_PACE := {"Wave_CaSau": [1, 4.0, 2], "Wave_RungDuoc_Bay": [1, 4.0, 2]}
## Đợt "level" ra cả khi hồ ở mực đó hoặc thấp hơn (Foxy chết sau khi đã hạ tiếp – đợt vẫn ra lại)
const WAVE_LEVEL_OR_BELOW := ["Wave_BaiBun_2"]
## Cửa ra: [cửa đập, cần mở khóa (chìa), [nguồn (tên node), ...], (mở sẵn từ đầu)]
const EXITS := [
	["Gate_BenCo", false, [], true],   # mở sẵn (cột 4) – thuyền chỉ cần nước Cao là nổi, chở sang ②
	["Gate_BaiBun", false, ["Wave_BaiBun_2", "Wave_CaSau"]],   # hạ hết quái trong chảo → cửa mở (lia camera)
	["Gate_RungDuoc", false, ["FloodRun", "Wave_RungDuoc_1", "Wave_RungDuoc_2", "Wave_RungDuoc_3", "Wave_RungDuoc_4"]],
]
## Đảo Tổ: bệ 3 Ấn [x, z]; cổng boss lộ khi hồ cạn [x, z, góc y độ]
## ④ mặt tượng đá giữ 3 Ấn + cửa hầm boss dưới gốc Cây Tổ (`SealFace`): chân giữa miệng [x, z], mặt nhìn về nam
const SEAL_FACE := [201, 126.4]
## ④ pha triều mở từng đợt (cùng thứ tự `Wave_DaoTo_k`): "low" = đầu lúc triều rút · "rise" = đầu lúc báo triều dâng
const TIDE_WAVES := ["low", "rise", "low", "rise", "low"]

## Viền trang trí chắn quanh bãi: [tâm x, tâm z, bán kính x, bán kính z, [[góc lối hở (độ, 0 = đông, 90 = nam), rộng (độ)], ...]]
const BORDERS := [
	[93, 359, 14, 10, [[0, 40]]],
	[129, 359, 19, 11, [[180, 30], [-105, 35], [0, 50]]],
	[133, 325, 12, 7.5, [[119, 45], [32, 45]]],
	[204.5, 330, 13, 10, [[0, 80], [180, 40]]],
	[238.5, 316, 28, 24, [[180, 40], [-92, 26]]],
	[235, 273.5, 7.5, 7, [[90, 60], [-90, 60]]],
	[217, 209, 40, 30, [[56, 18], [-84, 18]]],
]
## Cụm trang trí ngăn các bãi trong cùng đảo (③): [x, z, bán kính]
const CLUSTERS := [[191, 185, 4], [189, 226, 4]]

## Rương: [tên, x, z, y (−1 = mặt đất), hạng, Hổ phách]; x < 0 = trên thuyền
const CHESTS := [
	["Chest_Vinh", 120, 365, -1, "silver", 15],
	["Chest_XacThuyen", -1, -1, -1, "silver", 20],
	["Chest_DauCau", 241, 276, -1, "wood", 10],
	["Chest_BoCao", 206, 184, -1, "silver", 20],
]
