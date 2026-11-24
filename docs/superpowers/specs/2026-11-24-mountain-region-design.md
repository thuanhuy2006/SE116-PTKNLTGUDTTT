# Design Spec: `mountain_region` — Map 4 Đồi Núi Đá & Đại Lò Rèn Nham Thạch

**Ngày tạo:** 2026-11-24  
**Scene đích:** `res://levels/mountain/mountain_region.tscn` (dựng bằng `ForestTerrain` liền khối `0.5 m`, không dùng `GridMap`)  
**Vũ khí trọng tâm:** Búa (`WEAPON_HAMMER` — đập thường phá giáp/vật nứt, tụ lực `Hold` 3 mốc AOE, `Skill E` chuỗi 7 vụ nổ khe nứt dung nham ~10 m).  
**Phạm vi:** Đầy đủ khám phá, cơ chế giải đố Búa + Hang Pha Lê + Vượt Dung Nham + Thiên thạch, đấu trường, môi trường & trang trí. **Không dùng cơ chế Ngày–Đêm**; đấu Boss ở **scene riêng** qua cổng cuối map; quái tạm tái sử dụng từ các map hiện có (`ForestEnemy` / `Desert*`) để dễ thay thế sau khi code 6 quái Núi.

---

## 1. Hướng Hình Ảnh, Texture CC0 & Nguyên Tắc Camera

1. **Phong cách Stylized Hand-Painted đồng bộ Forest & Desert V3:**
   - Tông nền chủ đạo: đá phiến/bazan xám-xanh lam trầm (`Stylized Rocks 003`), đường mòn sỏi xám nâu (`Stylized Ground 001`), đá lát cổ đại Dwarven (`Stylized Stone Floor 002` & `Stylized Stone Wall 001`), đá bazan than nguội viền hang và sông dung nham (`Lava 004 Cooled`), vách đá đứng triplanar (`Stylized Cliff Rock 003`).
   - Điểm nhấn tương phản mạnh: **dung nham vàng-cam rực** (`Stylized Lava Rocks 001` với shader cuộn dòng & HDR emission) ở phía Đông Bắc và **tinh thể pha lê tím-lam phát sáng** độc quyền bên trong **Hang Pha Lê** phía Tây Bắc.
2. **Tuân thủ góc nhìn Camera Top-Down nghiêng hướng Nam:**
   - Tổng địa hình tăng dần từ **Tây Nam (`h = 1`, `y = 3 m`) → Đông Bắc (`h = 6..7`, `y = 13..15 m`)** (trái sang phải, dưới lên trên).
   - Toàn bộ vách núi cao, cổng lớn, và khối kiến trúc `CalderaForgeCitadel` đặt ở rìa Bắc / Đông Bắc; mép Nam của các bãi đất và đường đi luôn giữ thấp (`≤ 2 m`) hoặc lùi ra `≥ 10 m` để không che khuất Foxy3D.
   - Mái Hang Pha Lê dùng `CaveRoofFader` + `mountain_terrain_fade.gdshader` làm mờ mượt mái hang khi Foxy3D bước vào bên trong.

---

## 2. Kích Thước Map, Cao Độ & 7 Khu Vực Chính

- **Kích thước ngang `desert_region_v3`:** `VW = 184, VD = 112` ô `2 m` (`368 m × 224 m`), gốc `OX = -144.0, OZ = -112.0`, lưới mịn `FS = 0.5 m` (`FW = 737, FD = 449`), công thức cao độ `y = 2h + 1.0`.
- **Thang tầng cao độ (`h = -1..7`):**
  - `h = -1` (`y = -1.0 m`): Lòng vực sâu / đáy sông dung nham.
  - `h = 1` (`y = 3.0 m`): **Trạm Thợ Rèn Cổ (Hub Tây Nam)** — Spawn, Checkpoint/Lửa trại, nhà rèn đá cổ, sân tập Búa.
  - `h = 2` (`y = 5.0 m`): **Mỏ Đá Bậc Thang (Nhánh Tây Bắc thấp)** & **Hẻm Cầu Sập (Nhánh Đông Nam thấp)**.
  - `h = 3` (`y = 7.0 m`): **Sân Khai Quật Tây Bắc** (cửa Hang Pha Lê), **Hang Pha Lê Phản Xạ** (lõi hang kín), & **Xưởng Đá Bàn Lề (Nhánh Đông Nam cao)**.
  - `h = 4` (`y = 9.0 m`): **Cao Nguyên Hội Tụ & Bờ Tây Sông Dung Nham** (đường tắt quay về Hub mở từ phía trong).
  - `h = 5` (`y = 11.0 m`): **Sông Dung Nham & Cánh Đồng Thiên Thạch** (đá nổi bazan nhảy parkour + lối cầu trụ sập).
  - `h = 6` (`y = 13.0 m`): **Tiền Sảnh Cổng Cổ Ngữ & Đấu Trường Đại Lò Rèn** (`28 m × 26 m` mặt bằng phẳng thoáng).
  - `h = 7` (`y = 15.0 m`): **Nền Đại Lò Rèn Nham Thạch (`CalderaForgeCitadel`)** & Cổng vào màn Boss riêng.

---

## 3. Cơ Chế Giải Đố Chuyên Búa & Môi Trường

### A. Bộ 4 Cơ Quan Giải Đố Búa Trên Đường Chính & Hang Động
1. **Tường / Đá Nứt (`MountainCrackedBoulder`):** Đập vỡ bằng Búa (đập thường hoặc tụ lực) để mở lối vào hang ẩn, phá đá chêm, hoặc thông đường tắt.
2. **Cầu Bàn Lề (`MountainHingedRamp` — Hinged Platform / Pivot Ramp):**
   - Bệ cầu đá-gỗ dựng nghiêng hoặc treo cao trên bản lề cố định, bị giữ bởi khối đá chêm nứt (`CrackedWedge`) hoặc trụ chống ở một đầu.
   - Người chơi dùng Búa đập vỡ `CrackedWedge` → bệ cầu quay sập một đầu quanh trục bản lề tạo thành **dốc leo tầng** hoặc **cầu bắc qua khe vực** (nhánh Đông Nam & lối tắt về Hub).
3. **Cột Đá Đổ Làm Cầu (`MountainTopplePillar`):**
   - Trụ đá khắc rune có cổ chân nứt rõ ràng đứng sát mép vực.
   - Đập Búa vào cổ chân nứt → cột đổ rạp theo hướng định sẵn, bắc ngang qua khe vực sâu hoặc dòng dung nham.
4. **Hang Pha Lê Phản Xạ Tia Sáng (`CrystalReflectorPillar` + `CrystalReceiverPedestal`):**
   - Đặt bên trong **Hang Pha Lê** phía Tây Bắc (có mái đá `CaveRoofFader`).
   - Một tia sáng mảnh từ lỗ trần hang chiếu thẳng vào trụ pha lê 1 đặt trên bệ xoay đá (`CrystalReflectorPillar`).
   - Người chơi dùng **Búa** đập vào bệ xoay để xoay góc `45°/90°` (hoặc đẩy/định hướng trụ pha lê 1 → phản xạ sang trụ pha lê 2 → chiếu trúng `CrystalReceiverPedestal`), kích hoạt mở `MountainRuneGate` lấy Rương Vàng & bật khóa năng lượng #1 dẫn ra Cổng Đại Lò Rèn.

### B. Nguy Hiểm Khu Vùng Dung Nham
1. **Parkour Sông Dung Nham:** Dải dung nham chảy (`FlowWater` gắn `mountain_lava_material.tres`) có `LavaHazardZone` gây sát thương và đưa Foxy về mép đá an toàn gần nhất. Trên mặt dung nham bố trí chuỗi `BasaltSteppingStone` (khoảng cách `4.5 m – 6.2 m`, vượt thoải mái bằng nhảy + lướt ~9.7 m) kèm một lối tắt dùng Búa đập sập cột bazan.
2. **Vùng Thiên Thạch Núi Lửa (`VolcanicMeteorZone`):** Ở bậc thềm dẫn lên Đại Lò Rèn (`h = 5..6`), các mảnh thiên thạch nóng rực rơi định kỳ từ đỉnh núi lửa; mỗi điểm rơi hiện **vòng cảnh báo đỏ dưới đất ~1.2 s** trước khi thiên thạch chạm đất nổ AOE nhẹ, tạo nhịp di chuyển/né tránh sôi động.

### C. 3 Khu Ẩn Metroidvania Phối Hợp Vũ Khí (Nhánh Phụ)
- `Secret01_HammerAndFanForgeVault`: Đá nứt (Búa) + Cồn bụi/chong chóng lò rèn (Quạt) → Rương Vàng + Hổ phách.
- `Secret02_HammerAndGunChasmTarget`: Cầu bàn lề (Búa) + Bia mục tiêu bên kia khe dung nham (Súng) → hạ cổng bí mật.
- `Secret03_HammerAndSwordCrystalNiche`: Đá nứt (Búa) + Trụ bùa dây kiếm (Kiếm) → rương thưởng ngách hang pha lê.

---

## 4. Nhịp Đấu Trường & Quái Tạm Thời (Modular Swap-Ready)

Tất cả 6 trận chiến (`Arena01` – `Arena06`) sử dụng hệ thống `ArenaEncounter` + `ForestEnemy` và hàm helper tập trung ở đầu `mountain_gameplay.gd` để sau này chỉ cần đổi `const` sang script trong `entities/enemies/mountain/`:
1. **Arena 01 — Bãi Khai Đá Tây Bắc (`h = 2`):** Skirmish mở màn (Bọ hung / Lợn rừng + Kền kền).
2. **Arena 02 — Cửa Hang Pha Lê (`h = 3`):** 2 đợt (Bọ giáp tím + Rắn tro → Golem sa thạch + Bọ cạp).
3. **Arena 03 — Sân Xưởng Đá Đông Nam (`h = 3`):** 2 đợt bảo vệ chốt mở Cầu Bàn Lề lớn.
4. **Arena 04 — Bờ Tây Dung Nham (`h = 4`):** 2 đợt (Bọ sừng huyết tinh + Rắn cát + Thằn lằn).
5. **Arena 05 — Bãi Thiên Thạch Cổng Lò Rèn (`h = 5`):** 2 đợt áp lực cao xen kẽ né thiên thạch.
6. **Arena 06 — Đấu Trường Đại Lò Rèn Nham Thạch (`h = 6`, `28 m × 26 m`):** Cao trào cuối map với Golem & Tinh anh (Hổ mang / Bọ sừng / Bọ giáp tím); hạ hết → mở **Cổng Màn Boss Riêng** + Rương Vàng cuối map.

---

## 5. Bộ 13 Model 3D Mới Cho Map 4 (`assets/models/mountain/`)

| # | Tên object | Kích thước mục tiêu (X×Y×Z m) | Vai trò |
|---|---|---|---|
| 1 | `mountain_cracked_boulder` | `2.8 × 2.5 × 2.6` | Đá nứt phá bằng Búa |
| 2 | `mountain_hinged_ramp` | `4.4 × 1.6 × 6.8` | Cầu bản lề + đá chêm nứt (`RampDeck`, `CrackedWedge`) |
| 3 | `mountain_topple_pillar` | `1.8 × 7.2 × 1.8` | Cột đá cổ đổ làm cầu khi đập chân nứt |
| 4 | `crystal_reflector_pillar` | `2.2 × 3.2 × 2.2` | Trụ pha lê trên bệ xoay hứng/bẻ tia sáng |
| 5 | `crystal_receiver_pedestal` | `1.8 × 2.1 × 1.8` | Bệ thu tia sáng cổ ngữ mở cổng hang |
| 6 | `mountain_rune_gate` | `7.4 × 5.8 × 1.6` | Cửa đá đôi Dwarven trượt mở sang hai bên |
| 7 | `basalt_stepping_stone` | `2.8 × 0.8 × 2.6` | Cụm cột bazan phẳng nhảy parkour trên dung nham |
| 8 | `basalt_column_cluster` | `3.8 × 5.2 × 3.4` | Cụm trụ bazan lục giác ven dung nham & vách núi |
| 9 | `mountain_forge_hut` | `7.6 × 5.4 × 6.4` | Trạm thợ rèn đá cổ ở Hub Tây Nam |
| 10 | `caldera_forge_citadel` | `24.0 × 15.5 × 18.0` | Đại Lò Rèn Lõi Nham Thạch ở Đông Bắc |
| 11 | `mountain_crystal_cluster` | `1.9 × 2.2 × 1.7` | Cụm tinh thể tím-lam trang trí trong Hang Pha Lê |
| 12 | `mountain_mining_scaffold` | `5.2 × 4.4 × 3.2` | Giàn gỗ khai thác đá & thùng quặng |
| 13 | `mountain_slate_boulder` | `2.6 × 1.8 × 2.2` | Tảng đá phiến tự nhiên rải cảnh quan toàn map |
| 14 | `mountain_resonance_stake` | `1.2 × 2.1 × 1.2` | Cọc Cộng Hưởng Búa (Hold AOE & Skill E chuỗi nổ 10 m) |
| 15 | `mountain_cave_arch` | `8.7 × 6.0 × 3.9` | Vòm Cửa Hang Đá Cổ Dwarven + vai đá vách núi |

---

## 6. Nâng Cấp Bản v2 (Núi Thông Xanh Hùng Vĩ, Hang Xuyên Lòng Núi & Cơ Quan Sóng Búa)

- **Bảng màu & Thảm thực vật tự nhiên:**
  - Base nền chân núi & sườn núi dùng `Stylized Grass 002` (`mountain_grass_albedo.png`) nắng ấm + `Stylized Ground 002` (`mountain_dirt_albedo.png`) cho đường mòn đất leo dốc chữ Z, kết hợp rừng thông `conifer_lite`, cây lá thu `autumn_lite` và bụi cỏ/hoa dại.
  - Đá phiến/đá lát/bazan giữ vai trò **điểm nhấn** cho vách núi, mỏ đá, hang động và tự chuyển hẳn sang đá núi khi độ cao `y > 19.5 m`.
- **Núi cao thật sự (`y = 3 m → 29 m` khu chơi, chóp rìa Bắc `33 m – 39 m`):**
  - Mở rộng thang tầng từ `h = 1` (Hub `3 m`) → sườn trung `h = 3..7` (`7 m – 15 m`) → đỉnh Thiên Thạch & Đại Lò Rèn `h = 9..14` (`19 m – 29 m`), giữ rìa Nam mở thoáng không che camera.
- **Hệ thống Hang Động Xuyên Lòng Núi & Đường Ẩn (3 `CaveRoofFader`):**
  - `MountainCoreRoof` phủ liên thông **Hang Pha Lê (`h=4`) → Hầm Ngầm Ẩn sau tường đá nứt → Hang Lõi Cộng Hưởng (`h=5`) → Hốc Bí Mật `Secret03`**, nối thẳng ra ban công tầng trên hoặc đi song song bằng đường mòn sườn núi ngoài trời.
  - 2 hang phụ riêng biệt: `SideCaveRoof_SW` (`Secret01`, `h=2`) và `EastCliffCaveRoof` (`Hang Vách Đông`, `h=9`).
- **Cơ quan Sóng Búa (`MountainResonanceStake`):**
  - Nối `foxy_3d.hammer_knockup_slam()` (Hold AOE) và `HammerShockwaveChain` (Skill E 10 m) gọi trực tiếp `on_hammer_wave_hit` / `on_tail_hit`.
  - Bố trí cụm 3 cọc tụ lực tại Xưởng Đá Đông Nam (`ForgeResStake_1..3`) và hàng 3 cọc Skill E bên trong Hang Lõi Cộng Hưởng (`CoreResStake_1..3`).

---

## 7. Nâng Cấp Địa Hình Mặt Cắt Nam → Núi Giữa → Thung Lũng Sông & Cầu Bắc Ngang (v3)

- **Mặt cắt địa hình rõ rệt S → N:**
  - **Chân núi Nam (`h=1..3, y=3..7 m`):** Hub Tây Nam, Hang Phụ SW (`Secret01`), Hẻm Cầu Sập & Xưởng Đá Đông Nam.
  - **Núi Giữa (`NuiGiua_CentralMesa`, `h=5..6, y=11..13 m`):** Khối núi độ cao vừa ở trung tâm map với tiền đồn mỏ đá & đầu cầu bắc ngang sang Tây, sang Đông và bắc thẳng qua hẻm vực sang Núi Bắc.
  - **Thung Lũng Sông Núi Xanh (`h=2, y=5 m`, đáy sông `h=0, y=1 m`):** Kẹp sâu giữa Núi Giữa và Dãy Núi Bắc, có dòng `SongNuiXanh` + Thác `ThacNuiBac` đổ từ vách Bắc (`h=15, y=31 m`) xuống hồ sông (`y=5 m`), cầu thang đá 2 nhịp đi xuống ven bờ khám phá **Hang Thung Lũng Bắc (`RiverGorgeCave` + `RiverGorgeCaveRoof` mái `35 m`)** và cầu thang 3 nhịp leo lên Cao Nguyên Hội Tụ (`h=7, y=15 m`).
  - **Dãy Núi Cao Phía Bắc (tầng chơi `21–23 m`, vách & chóp núi `57–77 m`):** Nâng cao gấp đôi so với bản trước với cụm sườn hang `SanHangPhaLe` (`h=10, y=21 m`), `HangPhaLe` (`21 m`), `ResonanceCore` & `Secret03` (`h=11, y=23 m`), mái hang `CaveRoofFader` cao `35–53 m`, cầu thang nhiều nhịp nối từ `MoDa_ChasmNorthLip` (`9 m`) và `Bridge_MidToNorth` (`13 m`) lên đỉnh dốc Bắc rồi hạ xuống Cao Nguyên Hội Tụ (`15 m`), giữ Đỉnh Lò Rèn (`29 m`).
  - **Núi Lửa Đông Bắc & Hẻm Dung Nham Chảy Về Phía Nam (`NE Volcano & SE Lava Canyon`):** Đã bỏ `SongDungNham` giữa map (thay bằng cao nguyên cỏ xanh `CaoNguyenTrungDong`, `y = 15 m` và đường đất `Path_Convergence_East`). Toàn bộ khối Núi Lửa Đông Bắc & thung lũng xung quanh phủ đá cháy đen / bazan nguội (`cooled_basalt_albedo.png` + vách đá cháy tối màu), kèm một **viền hẹp (`~1.8 m`) texture đá dung nham (`lava_rocks_albedo.png` ửng nhẹ `0.65`) ôm sát mép dòng & chân thác** (không lan lên đỉnh núi). Chính giữa đỉnh Đông Bắc đặt **Đại Pháo Đài Ziggurat Lò Rèn (`caldera_forge_citadel`, `67.76 × 60.53 × 29.90 m`, cao tới `y ≈ 75.5 m` ngang đỉnh núi)** với 3 tầng mái sừng đe, lò cao bánh răng, cánh Tây bắc vòm trùm qua `SongDungNham_KheLoRen` & `ThacDungNham_NuiLua2`, cánh Đông có máng xả xỉ đổ thẳng `ThacDungNham_NuiLua1` (`flow_speed = 0.75`) vào `SongDungNham_Thuong` (`y = 18.4 m`), trước khi trút qua thác `ThacDungNham_DongNam` xuống `SongDungNham_DongNam` (`y = 8.4 m`, `flow_speed = 0.50`) kèm `LavaHazardZone_KheLoRen`, `LavaHazardZone_NE_Upper` & `LavaHazardZone_SE_Lower`.
- **5 Cầu Gỗ-Đá `desert_log_bridge.tscn` (`Bridges`):** `Bridge_WestToMid`, `Bridge_MidToNorth` (bắc qua hẻm sông sâu ở độ cao `13 m`), `Bridge_MidToEast`, `Bridge_RiverFloor` (bắc qua suối dưới đáy thung lũng `5 m`) và `Bridge_ForgeChasm` (bắc qua khe dung nham `SongDungNham_KheLoRen` giữa Đấu trường và nền Đại Lò Rèn ở độ cao `25 m`).
