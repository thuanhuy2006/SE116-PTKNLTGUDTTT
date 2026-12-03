# Design Spec: Chế Độ Vô Tận (Endless Mode)

**Ngày tạo:** 2026-11-28  
**Trạng thái:** Chờ duyệt thiết kế  
**Ngôn ngữ:** Tài liệu & UI tiếng Việt; tên lớp, file, node, biến, signal tiếng Anh (`snake_case` cho file/thư mục).  
**Phạm vi tham chiếu codebase:** `project.godot`, `autoload/game_manager.gd`, `autoload/save_manager.gd`, `scripts/level.gd`, `entities/player_3d/foxy_3d.gd`, `entities/player/player_health.gd`, `entities/enemies/forest/forest_enemy.gd`, `entities/bosses/forest/elderroot_boss.gd`, `entities/enemies/desert/sandstone_golem_boss.gd`, `entities/enemies/desert/pharaoh_mummy_boss.gd`, `levels/forest/forest_boss.tscn`, `levels/desert/pyramid_boss_room.tscn`, `ui/title/title_screen.gd`, `ui/hud/game_hud.gd`.

---

## 1. Tổng Quan, Mục Tiêu & Ràng Buộc

### 1.1 Ý tưởng cốt lõi (Intent)
Xây dựng **Chế độ Vô Tận (Endless Mode)** hoàn toàn độc lập với chế độ Cốt truyện, kết hợp nhịp chiến đấu hành động 3D trực tiếp của `Foxy3D` với hệ thống kinh tế PVE & thăng cấp cửa hàng lấy cảm hứng từ **Honkai: Star Rail — Chiến Tranh Tiền Tệ (Currency Wars)** và cơ chế Lõi Công Nghệ phá luật + hợp nhất nâng sao trang bị từ **Đấu Trường Chân Lý (TFT)**.

Mỗi lượt chơi (run) là một hành trình leo Giai đoạn (Stage) vô tận theo cấu trúc `Stage X` (`X-1` → `X-4` đánh quái ở đấu trường Endless, `X-5` chuyển sang **Scene Boss gốc**). Ở 4 Giai đoạn đầu người chơi mở khóa dần đủ 4 vũ khí (`Sword`, `Fan`, `Gun`, `Hammer`); từ Giai đoạn 5 trở đi mở bể **Lõi Công Nghệ Nâng Cao** cho phép triệu hồi các **Echo 3D** hỗ trợ bên cạnh và lắp trang bị riêng cho từng Echo.

### 1.2 Mục tiêu (Goals)
- **Tách biệt hoàn toàn với Cốt truyện**: Vào trực tiếp từ Menu chính (`ui/title/title_screen.gd`), mỗi run khởi đầu mới hoàn toàn (reset máu, vàng, vũ khí, Thiên Phú, Trang bị, Lõi, Echo). Có hệ thống tự động lưu giữa các trận (`Save & Resume`) và lưu Kỷ lục cá nhân vào `SaveManager`.
- **Chiến thuật kinh tế + build đồ sâu nhưng dễ tiếp cận**: Người chơi luôn đứng trước lựa chọn cân bằng giữa giữ vàng ăn lợi tức (và làm bảo hiểm hồi sinh), mua EXP nâng cấp Cửa hàng để tăng tỉ lệ ra đồ/thẻ bậc cao, roll trang bị nâng sao `1★ → 2★ → 3★`, hoặc nâng thanh Thiên Phú riêng cho từng vũ khí.
- **Giữ nguyên trụ cột "Combat sướng tay"**: Mọi vũ khí khi mới mở khóa đều dùng được trọn vẹn bộ chiêu gốc của `Foxy3D` (Đánh thường, Dash Attack, Hold, Skill E, Ultimate); Thiên Phú và Trang bị khuếch đại và biến đổi cảm giác chiêu thức chứ không khóa tính năng cơ bản.
- **Tái sử dụng tối đa tài sản có sẵn**: Dùng `Foxy3D`, toàn bộ 16 loại quái Rừng + Sa mạc (`ForestEnemy` + `EnemyStats`), và chuyển trực tiếp sang các **Scene Boss gốc** (`forest_boss.tscn`, `pyramid_boss_room.tscn`) qua cầu nối runtime.

### 1.3 Phi mục tiêu (Non-Goals)
- **Không** làm cây nâng cấp chỉ số vĩnh viễn ngoài run (không có hệ thống Advantage Layout / meta-stat tree).
- **Không** dùng cơ chế ghép 2 mảnh trang bị cơ bản thành 1 trang bị cao cấp (thay bằng bán thẳng trang bị hoàn chỉnh phân bậc + gộp 3 bản giống nhau lên sao `1★ → 2★ → 3★`).
- **Không** chia 3 bậc Bạc / Vàng / Kim Cương cho Lõi Công Nghệ (dùng 2 bể rõ ràng: **Lõi Tiêu Chuẩn** ở GĐ 1–4 và **Lõi Nâng Cao** từ GĐ 5+).
- **Không** tái sử dụng hệ thống Echo 2.5D di sản (`entities/echo/echo.gd`, vốn dùng sprite billboard và ghi phát lại khung hình).
- **Không** thêm hệ thống Tộc/Hệ liên kết (Bonds) rời ngoài vũ khí, trang bị, Thiên Phú và Lõi.

### 1.4 Phản mục tiêu (Anti-Goals)
- **Không làm hỏng chế độ Cốt truyện**: Mọi scene cốt truyện (`forest.tscn`, `desert_region.tscn`, `forest_boss.tscn`, `pyramid_boss_room.tscn`) và section `"progress"` trong `SaveManager` phải vận hành y hệt như trước khi không có run Endless hoạt động.
- **Không soft-lock ở phòng Boss**: Đặc biệt với `PharaohMummyBoss` (vốn yêu cầu Quạt thổi Trụ Hồi Máu và phản Cầu Cát ở Cốt truyện), không được để người chơi bị kẹt khi chưa chọn Quạt ở GĐ 1–3.
- **Không rò rỉ trạng thái UI/Pause**: Mở Cửa hàng, Kho đồ hay hộp thoại Hồi sinh không được làm kẹt trạng thái `paused`, `mouse_mode`, hoặc `cinematic_lock` khi quay lại điều khiển `Foxy3D`.

### 1.5 Ràng buộc kỹ thuật
- Engine **Godot 4.7**, GDScript, renderer **GL Compatibility**, physics 3D **Jolt**.
- Tuân thủ góc camera top-down nghiêng khóa góc của `Foxy3D`: phía Nam đấu trường Endless phải giữ thấp (`≤ 2 m`) để không che nhân vật.
- Toàn bộ chỉ số cân bằng, danh sách vật phẩm, Lõi, quái và vòng xoay Boss lưu bằng `Resource` (`.tres`) để dễ điều chỉnh và mở rộng (cắm thêm quái/boss Đầm lầy, Núi đá sau này).

---

## 2. Các Hướng Kiến Trúc Đã Cân Nhắc (Approaches)

### Hướng 1 (Đã chọn): Autoload `EndlessRunManager` + Data `Resource` + `EndlessBossBridge` runtime trên Scene Boss gốc
- Tạo `EndlessRunManager` (Autoload) làm nguồn sự thật duy nhất (single source of truth) cho toàn bộ trạng thái run, kinh tế, kho đồ, Lõi, Echo và Save/Resume.
- Toàn bộ Lõi, Trang bị, Bể quái, Vòng xoay Boss và Bảng cân bằng định nghĩa dưới dạng `Resource` trong `data/endless/`.
- Trận thường (`X-1` → `X-4`) chạy tại `levels/endless/endless_arena.tscn`. Trận Boss (`X-5`) chuyển sang **Scene Boss gốc** (`forest_boss.tscn`, `pyramid_boss_room.tscn`...) và tự động gắn `EndlessBossBridge` lúc runtime để scale Boss, áp dụng build của `Foxy3D`, tắt phần thưởng/cổng kết thúc của Cốt truyện và đón signal thắng Boss quay về `endless_arena.tscn`.
- **Ưu điểm**: Bảo toàn 100% logic Cốt truyện; khi team chỉnh sửa map hay AI Boss ở Cốt truyện thì Endless tự động thừa hưởng; thêm Boss Đầm lầy / Núi đá sau này chỉ cần thêm 1 entry `.tres`.
- **Đánh đổi**: Cần viết lớp cầu nối `EndlessBossBridge` xử lý khác biệt API giữa `ElderrootBoss` (`BossArena`), `PharaohMummyBoss` (`PyramidBossRoomController`) và Boss tạm chưa có scene riêng (`SandstoneGolemBoss`).

### Hướng 2 (Đã loại): Nhân bản các Scene Boss sang `levels/endless/bosses/`
- Tạo bản sao chỉnh sửa riêng của `forest_boss.tscn` và `pyramid_boss_room.tscn` để bỏ sẵn `LevelGoal` và gắn script Endless trực tiếp.
- **Lý do loại**: Phải bảo trì hai bộ scene Boss song song; mọi sửa lỗi địa hình, camera hay cân bằng Boss bên Cốt truyện sẽ bị lệch với Endless.

---

## 3. Vòng Lặp Gameplay & Cấu Trúc Giai Đoạn

```mermaid
flowchart TD
    Title["Menu Chính: Chế độ Vô Tận"] -->|"Chơi mới / Tiếp tục"| Arena["Đấu Trường Endless (endless_arena.tscn)"]
    Arena --> CheckStage{"Đầu Giai đoạn X?"}
    CheckStage -->|"X <= 4"| PickWeapon["Chọn 1 Vũ khí chưa mở (4 -> 3 -> 2 -> 1)"]
    CheckStage -->|"X >= 5"| PickAugAdv["Chọn 1/3 Lõi Công Nghệ Nâng Cao"]
    PickWeapon --> PickAugStd["Chọn 1/3 Lõi Công Nghệ Tiêu Chuẩn"]
    PickAugStd --> AutoSave1["Auto-Save & Vào Trận X-1"]
    PickAugAdv --> AutoSave1

    AutoSave1 --> Combat["Đánh Quái (Trận X-1 .. X-4)"]
    Combat -->|"Hết máu"| Revive{"Hồi sinh bằng Vàng?"}
    Revive -->|"Trả vàng"| Combat
    Revive -->|"Từ chối / Không đủ vàng"| Summary["Tổng Kết Run & Lưu Kỷ Lục"]

    Combat -->|"Thắng trận"| PostRound["Rơi 1 Cục Hồi Máu + Cộng Thưởng, Lợi Tức, +2 EXP"]
    PostRound --> Shop["Mở Cửa Hàng & Kho Trang Bị (Auto-Save)"]
    Shop -->|"X < 4: Bấm Sẵn sàng"| Combat
    Shop -->|"X == 4: Vào Phòng Boss"| BossScene["Chuyển Scene Boss Gốc (X-5) + EndlessBossBridge"]

    BossScene -->|"Hết máu"| ReviveBoss{"Hồi sinh bằng Vàng?"}
    ReviveBoss -->|"Trả vàng"| BossScene
    ReviveBoss -->|"Từ chối / Không đủ vàng"| Summary
    BossScene -->|"Hạ Boss"| BossReward["Boss Bounty + Lợi Tức + Cục Hồi Máu + Tăng Stage X+1"]
    BossReward --> Arena
```

### 3.1 Lối vào Menu chính (`ui/title/title_screen.gd`)
- Trên cột nút chính của `title_screen.gd` (bên cạnh `Chơi mới`, `Tiếp tục`, `Cài đặt`, `Thoát`), thêm nút **`Chế độ Vô Tận`** (`[Đề xuất thiết kế]`: đặt ngay dưới nút `Tiếp tục`, tăng nhẹ chiều cao/khoảng cách cột nút hoặc giữ kích thước đồng nhất với `UITheme`).
- Bấm **`Chế độ Vô Tận`** mở `EndlessEntryModal`:
  - Hiển thị **Kỷ lục cá nhân** (`Giai đoạn cao nhất`, `Số Boss đã hạ`, `Tổng số lượt chơi`).
  - Nút **`Tiếp tục run (GĐ X-Y)`** (chỉ bật khi `SaveManager` có bản lưu Endless hợp lệ).
  - Nút **`Bắt đầu run mới`** (hỏi xác nhận nếu đang có run dở chưa hoàn tất).
  - Nút **`Đóng`** (`Esc` quay về Menu chính).

### 3.2 Cấu trúc 1 Giai đoạn (`Stage X`, bắt đầu từ `X = 1`, vô tận)
Mỗi Giai đoạn gồm **5 trận** (`X-1` → `X-5`), bắt đầu bằng pha lựa chọn đầu Giai đoạn:

1. **Pha Đầu Giai đoạn (`endless_arena.tscn`)**:
   - **Bước 1 — Chọn Vũ Khí (chỉ ở GĐ 1–4)**:
     - Hiện tất cả vũ khí còn lại chưa mở trong run (`GĐ 1`: chọn 1 trong 4; `GĐ 2`: 1 trong 3; `GĐ 3`: 1 trong 2; `GĐ 4`: tự mở vũ khí cuối cùng kèm bảng thông báo xác nhận).
     - Vũ khí mới mở có **Thanh Thiên Phú = `0 / 5`** và **3 ô Trang bị trống**.
     - Ở GĐ 1, Foxy tự trang bị ngay vũ khí vừa chọn; ở GĐ 2–4, Foxy vẫn giữ vũ khí đang cầm hoặc chuyển sang vũ khí mới bằng 1 nút bấm nhanh.
   - **Bước 2 — Chọn Lõi Công Nghệ**:
     - Hiện **3 thẻ Lõi** rút ngẫu nhiên không trùng từ bể tương ứng:
       - `GĐ 1–4`: **Bể Lõi Tiêu Chuẩn**.
       - `GĐ 5+`: **Bể Lõi Nâng Cao** (`[Đề xuất thiết kế]`: ở riêng **GĐ 5**, nếu người chơi chưa có Echo nào thì 3 thẻ đầu tiên đảm bảo có ít nhất **2 Lõi Triệu hồi Echo** để người chơi chắc chắn được trải nghiệm Echo đúng mốc GĐ 5).
       - **Quy tắc cạn bể Lõi ở GĐ rất cao (GĐ 9+) `[Đề xuất thiết kế]`**: Nếu bể Lõi Nâng Cao còn dưới 3 thẻ chưa sở hữu, các ô còn thiếu sẽ tự động lấp đầy từ các **Lõi Tiêu Chuẩn chưa sở hữu** (GĐ 1–4); nếu cả hai bể đều hết hoàn toàn các Lõi độc nhất, thay các ô thiếu bằng **Lõi Vô Tận có thể cộng dồn vô hạn** (ví dụ: *Tăng Cường Tối Thượng*: `+25% ATK & +35 Max HP`, hoặc *Kho Vàng Vô Tận*: nhận ngay `30 Vàng`) để không bao giờ kẹt/lỗi ở GĐ cao.
     - Mỗi ô thẻ có **1 nút Đổi lại (Reroll) miễn phí** (1 lần cho mỗi ô trong Giai đoạn đó, đúng kiểu chọn Lõi TFT).
   - **Bước 3 — Auto-Save** ngay sau khi chốt Lõi, rồi vào **Trận `X-1`** (hoặc cho phép bấm `Bắt đầu trận X-1` sau khoảng chờ ngắn `1.0s`).

2. **4 Trận Quái Thường (`X-1` → `X-4`) tại `endless_arena.tscn`**:
   - **`X-1`**: Trận mở màn Giai đoạn — nhóm quái cơ bản vừa phải.
   - **`X-2`**: Trận hỗn hợp cận chiến + tầm xa.
   - **`X-3`**: Trận bầy đông nhiều đợt nhỏ nối tiếp.
   - **`X-4`**: Trận áp lực cao — bắt buộc có ít nhất 1 **Quái Tinh Anh** (`NightWolf`, `ForestRhinoBeetle`, `DesertDuneCobra`, `DesertSandstormWraith`).
   - **Kết thúc mỗi trận thường**:
     - Spawn **1 cục hồi máu (`HealthPickup`)** tại trung tâm đấu trường (mặc định hồi **30% Max HP**, xóa cục hồi máu cũ của trận trước nếu người chơi chưa nhặt để tránh tích trữ vô hạn).
     - Cộng **Thưởng qua trận + Lợi tức Vàng + `+2 EXP` Shop**.
     - **Auto-Save** trạng thái sang bước chuẩn bị của trận kế tiếp (`pending_phase = "shop"`).
     - Hiện nút/bảng **Cửa Hàng & Kho Trang Bị** (người chơi có thể đóng tạm bảng Shop để chạy ra nhặt cục hồi máu, thử chiêu vũ khí mới, rồi bấm lại phím `B` hoặc tương tác **Bệ Chuẩn Bị** để mở Shop / bấm **`Vào Trận Tiếp Theo`**).

3. **Trận 5 (`X-5` — Phòng Boss)**:
   - Ở cuối `X-4`, nút chuyển trận đổi thành **`Vào Phòng Boss: <Tên Boss>`** (hiển thị trước tên Boss để người chơi biết và mua/đổi đồ phù hợp trước khi vào).
   - Bấm nút → `EndlessRunManager` lưu trạng thái chuyển cảnh và nạp **Scene Boss** tương ứng với Stage `X` (với `SandstoneGolemBoss` xem Mục 8.3).
   - Hạ Boss → thưởng **Boss Bounty + Lợi tức + `+4 EXP` Shop + 1 cục hồi máu lớn (hồi 50% Max HP)** → sau `2.5s` tự chuyển về `endless_arena.tscn` bắt đầu **Giai đoạn `X + 1`** (Auto-Save).

---

## 4. Hệ Thống Kinh Tế Vàng, Cấp Độ Cửa Hàng & Cửa Hàng

*(Tất cả hằng số kinh tế dưới đây đều đặt trong `EndlessBalanceConfig` Resource để cân chỉnh không cần sửa code; các con số cụ thể là `[Đề xuất thiết kế]` làm chuẩn khởi điểm).*

### 4.1 Nguồn thu Vàng & Lợi tức (Kiểu Chiến Tranh Tiền Tệ)
- **Vàng khởi đầu (GĐ 1)**: `10 Vàng`.
- **Vàng rơi khi hạ quái** (cộng trực tiếp vào túi Vàng kèm chữ nổi `+XG` và SFX/hiệu ứng bay về HUD để không mất công chạy nhặt ở biên sân):
  - Quái nhỏ (`rabbit`, `bee`, `desert_scarab`, `desert_vulture`, `beetle_larva`, `desert_storm_wisp`): **`1 Vàng`** (GĐ 3+: `2 Vàng`).
  - Quái trung/nặng (`boar`, `armored_beetle`, `spider`, `desert_scorpion`, `desert_sand_lizard`, `desert_sand_viper`, `desert_ash_adder`, `desert_sandstone_golem`): **`3 Vàng`**.
  - Quái Tinh Anh (`night_wolf`, `rhino_beetle`, `desert_dune_cobra`, `desert_sandstorm_wraith`): **`7 Vàng`**.
- **Thưởng qua trận**:
  - Trận thường (`X-1..X-4`): `5 + Stage` Vàng.
  - Trận Boss (`X-5`): `15 + Stage * 3` Vàng.
- **Lợi tức (Interest)**:
  - Tính trên số Vàng đang giữ **tại thời điểm kết thúc trận** (trước khi mở Shop): cứ mỗi **`10 Vàng`** nhận **`+1 Vàng`** tiền lãi.
  - Trần lợi tức mặc định: **`50 Vàng` (`+5 Vàng/trận`)** — có thể bị phá luật bởi Lõi Công Nghệ.

### 4.2 Cấp Độ Cửa Hàng (Shop Level `1 → 6`) & Tỉ lệ phẩm chất
- Sau mỗi trận thường tự động nhận `+2 EXP` (sau Boss nhận `+4 EXP`).
- Nút **Mua EXP** trong Cửa hàng: tốn **`4 Vàng` → `+4 EXP`**.

| Cấp Shop | EXP cần để lên cấp kế | Thường (Trắng) | Hiếm (Xanh) | Sử Thi (Tím) | Huyền Thoại (Vàng) |
|---|---|---|---|---|---|
| **Lv 1** | 4 EXP | 75% | 25% | 0% | 0% |
| **Lv 2** | 8 EXP | 55% | 35% | 10% | 0% |
| **Lv 3** | 14 EXP | 40% | 38% | 20% | 2% |
| **Lv 4** | 22 EXP | 25% | 38% | 27% | 10% |
| **Lv 5** | 32 EXP | 15% | 32% | 35% | 18% |
| **Lv 6 (Max)** | — | 10% | 25% | 37% | 28% |

### 4.3 Cấu trúc Cửa hàng & Kho Trang Bị
Mỗi lần mở Shop giữa trận (nếu không bị **Khóa**) sẽ roll **5 ô thẻ ngẫu nhiên**:
- **Làm mới (Reroll)**: tốn **`2 Vàng`** (hiển thị nổi bật; trừ khi có Lõi giảm giá hoặc lượt miễn phí).
- **Khóa cửa hàng (Lock)**: toggle giữ nguyên các ô chưa mua sang trận kế tiếp không bị tự động làm mới.
- **Phân bổ 3 loại mặt hàng** khi roll từng ô (`[Đề xuất thiết kế]`):
  - **40% Thẻ Chỉ số cơ bản** (cộng trực tiếp vĩnh viễn cho Foxy trong run).
  - **40% Trang bị hoàn chỉnh** (lắp cho Vũ khí hoặc Echo).
  - **20% Thẻ Thiên Phú Vũ khí** (chỉ chọn trong các vũ khí **đã mở khóa** và **chưa đạt 5/5**; nếu mọi vũ khí đã mở đều 5/5 thì dồn xác suất sang Chỉ số & Trang bị).

#### A. Thẻ Chỉ số cơ bản (Stat Cards)
Giá tham khảo theo phẩm chất: **Trắng `3G` / Xanh `5G` / Tím `8G` / Vàng `12G`**.

| Chỉ số | Trắng | Xanh | Tím | Vàng | Ghi chú áp dụng |
|---|---|---|---|---|---|
| **Máu tối đa (`Max HP`)** | +15 | +28 | +45 | +75 | Tăng `Max HP` và hồi ngay lượng HP tương ứng |
| **Tấn công (`ATK %`)** | +8% | +14% | +22% | +35% | Nhân vào sát thương mọi đòn & kỹ năng vũ khí |
| **Tốc độ đánh (`ATK Spd %`)** | +6% | +11% | +18% | +28% | Tăng tốc độ chuỗi đòn & giảm interval bắn Súng |
| **Tỉ lệ Chí mạng (`Crit Rate`)** | +5% | +9% | +15% | +22% | Cộng dồn (trần 100%, dư chuyển nhẹ sang Crit DMG) |
| **ST Chí mạng (`Crit DMG`)** | +15% | +28% | +45% | +70% | Mặc định gốc của Foxy là `150%` (`1.5x`) |
| **Tốc chạy & Thể lực** | +5% Spd / +8 Sta | +9% Spd / +15 Sta | +14% Spd / +24 Sta | +20% Spd / +36 Sta | Tăng tốc chạy & `max_stamina` |
| **Tích Nội tại (`Passive+`)** | +15% hiệu suất | +28% hiệu suất | +45% hiệu suất | +70% hiệu suất | Tăng điểm Nội tại nhận được mỗi hit |

#### B. Trang bị hoàn chỉnh & Cơ chế Nâng Sao (`1★ → 2★ → 3★`)
- **Ô mang trang bị**:
  - Mỗi **Vũ khí đã mở khóa** có **3 ô Trang bị** riêng. Hiệu ứng và chỉ số của 3 ô trên một vũ khí **chỉ kích hoạt khi Foxy đang cầm vũ khí đó** (khuyến khích đổi vũ khí theo tình huống).
  - Mỗi **Echo** (GĐ 5+) có **1 ô Trang bị** riêng.
  - Có **Kho Dự Bị (Bench)** sức chứa **`10 ô`** để chứa trang bị chưa lắp, tháo lắp tự do không tốn phí giữa các trận, hoặc kéo thả để **Bán hoàn `50%` giá gốc (làm tròn lên)**.
- **Giá mua Trang bị (`1★`)**: Trắng **`3G`** / Xanh **`5G`** / Tím **`8G`** / Vàng **`12G`**.
- **Hợp nhất nâng sao (`1★ → 2★ → 3★`)**:
  - Bất cứ khi nào người chơi sở hữu đủ **3 bản giống nhau cùng bậc sao** (đếm tổng trên cả Vũ khí, Echo và Kho Dự Bị), hệ thống tự động hợp nhất thành **1 bản bậc sao cao hơn** (giữ nguyên vị trí đang lắp theo ưu tiên: `Vũ khí đang cầm > Vũ khí khác > Echo > Kho Dự Bị`).
  - Hệ số chỉ số & hiệu ứng: **`1★ = 1.0x`**, **`2★ = 1.8x`**, **`3★ = 3.0x`** (kèm hiệu ứng đặc biệt mở rộng ở `3★`).
  - Các trang bị đã đạt `3★` sẽ không bị kẹt nâng sao thêm; nếu mua dư từ Shop vẫn giữ hoặc bán lấy vàng.
- **Bộ 12 Trang bị hoàn chỉnh khởi điểm** (`data/endless/items/`):

| Phẩm chất | Tên Trang bị | Chỉ số nền (`1★`) | Hiệu ứng chiến đấu (`1★` → `3★` nhân hệ số) |
|---|---|---|---|
| **Trắng** | Huy Hiệu Bền Bỉ | `+20 Max HP` | Giảm `6%` sát thương nhận vào (`3★`: `18%`) |
| **Trắng** | Đá Mài Sắc Bén | `+10% ATK` | Đòn đánh thường gây thêm `4` ST chuẩn (`3★`: `12`) |
| **Trắng** | Lông Vũ Nhanh Nhẹn | `+8% ATK Spd`, `+6% Move Spd` | Sau khi Dash nhận `+12%` Tốc đánh trong `2.5s` |
| **Xanh** | Kiếm Hấp Huyết | `+10% ATK` | Hồi `3%` sát thương gây ra thành HP (`3★`: `9%`, tối đa `8 HP/hit`) |
| **Xanh** | Găng Tay Sét | `+8% ATK Spd`, `+6% Crit Rate` | Mỗi đòn đánh thứ 4 phóng tia sét lan 2 quái gần gây `45% ATK` |
| **Xanh** | Nhẫn Lửa Cháy | `+12% ATK` | Đòn đánh thiêu đốt quái gây `20% ATK/s` trong `3s` |
| **Xanh** | Mảnh Băng Giá | `+25 Max HP`, `+6% ATK` | Đòn đánh làm chậm quái `25%` trong `2s` (`3★`: `45%`) |
| **Tím** | Ấn Ký Phá Giáp | `+18% ATK` | Bỏ qua `35%` kháng giáp (Bọ giáp tím, Bọ cạp, Golem) & `+20% ST` lên Tinh anh/Boss |
| **Tím** | Mắt Bão Chí Mạng | `+12% Crit Rate`, `+25% Crit DMG` | Đòn Chí mạng tạo vụ nổ gió nhỏ bán kính `2.5m` gây `35% ATK` |
| **Tím** | Lõi Nạp Năng Lượng | `+12% ATK Spd` | Giảm `2` điểm Nội tại tiêu thụ của `Skill E` & `Hold` (tối thiểu `1`) |
| **Vàng** | Vương Miện Vĩnh Cửu | `+25% ATK`, `+40 Max HP` | Gây thêm `10%` máu đã mất của quái (cộng vào ST, có trần theo ATK với Boss); `3★` tăng gấp đôi |
| **Vàng** | Tim Phượng Hoàng | `+55 Max HP` | Khi nhận đòn chí tử (chỉ 1 lần/trận), chặn sát thương đó và hồi `35% Max HP` + nổ đẩy lùi quái (`3★`: hồi `70% Max HP`) |

*(Lưu ý cho Echo: Khi gắn cho Echo, các chỉ số công kích như `ATK%`, `Crit`, `Hiệu ứng đánh` áp dụng trực tiếp vào đòn đánh của Echo; các trang bị phòng thủ/hỗ trợ như `Huy Hiệu Bền Bỉ`, `Tim Phượng Hoàng`, `Kiếm Hấp Huyết` truyền `50%` hiệu quả bảo hộ/hồi phục sang Foxy chủ nhân).*

#### C. Thẻ Thiên Phú Vũ Khí (`Weapon Talent Token`)
- Chỉ định rõ cho 1 trong các vũ khí **đã mở khóa** và có bậc Thiên Phú `< 5`.
- Mua thẻ sẽ cộng ngay `+1` bậc trên Thanh Thiên Phú của vũ khí đó (`0 → 5`).
- Giá theo bậc sắp nâng (`[Đề xuất thiết kế]`):
  - Bậc `0 → 1`: **`4 Vàng`** (Trắng)
  - Bậc `1 → 2`: **`6 Vàng`** (Xanh)
  - Bậc `2 → 3`: **`8 Vàng`** (Xanh)
  - Bậc `3 → 4`: **`10 Vàng`** (Tím)
  - Bậc `4 → 5`: **`14 Vàng`** (Vàng)

---

## 5. Thanh Thiên Phú 5 Mốc Của 4 Vũ Khí (`0 → 5`)

Mỗi vũ khí có thanh tiến trình độc lập từ `0` đến `5`. Khi mới mở khóa vũ khí ở đầu GĐ `1..4`, thanh luôn bắt đầu ở `0/5`.

| Mốc | Kiếm (`Sword`) | Quạt (`Fan`) | Súng (`Gun`) | Búa (`Hammer`) |
|---|---|---|---|---|
| **Mốc 1 (Đòn thường)** | `+20%` ST đòn thường; nhát cuối combo phóng thêm sóng kiếm (`SwordGetsugaWave`) | `+20%` ST đòn thường; sóng gió (`FanWindWave`) rộng & xa hơn `25%` | Băng đạn `+8` viên (`20 → 28`); tốc độ nạp đạn nhanh hơn `30%` | `+25%` ST đòn thường; thời gian làm chậm của Búa tăng `1.0s → 1.8s` |
| **Mốc 2 (Nhịp & Nội tại)** | Tốc độ chuỗi chém `+12%`; mỗi đòn trúng cộng thêm `+1` Nội tại | Tốc độ chạy khi cầm Quạt tăng thêm `+15%`; mỗi đòn cộng thêm `+1` Nội tại | Tốc độ bắn nhanh hơn `18%` (`gun_fire_interval`); đạn thường `+15%` ST | Giảm `25%` thời gian thu chiêu sau đập; mỗi đòn cộng thêm `+2` Nội tại |
| **Mốc 3 (Skill E)** | `SwordStorm` tăng bán kính `+30%`, tồn tại `+1.5s`, `+25%` ST | `FanTornado` lực hút mạnh hơn, tồn tại `+2.0s`, `+35%` ST/s | Đạn cường hóa (`Skill E`) xuyên qua `1` mục tiêu phụ & `+25%` ST | `HammerShockwaveChain` thêm `+2` mắt xích chấn động & `+30%` ST |
| **Mốc 4 (Hold)** | `Hold` giảm `2` Nội tại tiêu thụ và tạo thêm `1` nhát chém nổ chéo | `Hold` giảm `2` Nội tại; quái bị đẩy lùi nhận trạng thái Suy Yếu (`+20%` ST nhận vào trong `4s`) | `Hold` (`GunKamehaBeam`) tụ nhanh hơn `25%`, giảm `2` Nội tại, tia rộng hơn `30%` | `Hold` nhảy đập (`hammer_knockup_slam`) tăng bán kính hố nổ `+35%` & gây Choáng `1.2s` |
| **Mốc 5 (Thức tỉnh Ultimate)** | `Ultimate` `+45%` ST; sau khi tung chiêu nhận `+30%` Tốc đánh trong `6s` | `Ultimate` triệu hồi thêm `2` lốc xoáy phụ tự rượt quái gần nhất | `Ultimate` bùng nổ diện rộng `+45%` ST & tự nạp đầy băng đạn ngay lập tức | `Ultimate` để lại vùng dung nham chấn động đốt quái trong `5s` & tăng mạnh phá giáp |

### 5.1 Giới hạn & Nạp năng lượng Ultimate (`R`) trong Endless `[Đề xuất thiết kế]`
Trong `entities/player_3d/foxy_3d.gd`, `can_cast_ultimate()` hiện đang trả về `true` vô điều kiện và `states/ultimate.gd` dừng toàn cây scene `9.5 s` để phát video `Cuscene_Sword.ogv`. Để tránh spam bất tử vô hạn và giữ nhịp combat hành động nhanh trong Endless:
- **Thanh Nộ Ultimate (`0 → 100`)**: Trong Endless Mode, `Ultimate` dùng thanh nạp năng lượng `0..100` (nối trực tiếp vào `GameHud.set_ultimate_charge` / hiển thị trên `EndlessHudOverlay`). Bắt đầu run với `0/100`; tích năng lượng qua:
  - Gây sát thương bằng đòn thường / Dash Attack: `+4` mỗi hit trúng.
  - Gây sát thương bằng `Skill E` / `Hold`: `+10` mỗi lần tung trúng.
  - Trúng đòn mất máu: `+6`.
  - Qua mỗi trận giữ nguyên lượng nộ hiện có (sang Boss có thể mang theo nộ đã tích). Đạt `100/100` mới bấm được `R` và tiêu hao toàn bộ về `0`.
- **Cutscene Video khi dùng Ultimate**: Trong Endless Mode, mặc định **bỏ qua video cutscene `9.5 s`** (`cutscene_duration_override = 0.0` hoặc skip thẳng sang pha tàu hải tặc lao xuống bắn pháo `SHIPS_ENTER → BOMBARD → DIVE`), giữ nguyên toàn bộ hiệu ứng chiến đấu 3D hoành tráng trên sân nhưng không làm gián đoạn nhịp tay người chơi quá lâu.

### 5.2 Quy chuẩn `ATK` cho Echo & Hiệu ứng Trang bị / Lõi (`% ATK`) `[Đề xuất thiết kế]`
Trong `Foxy3D`, sát thương gốc các vũ khí không đồng nhất (`Sword = 10`, `Fan = 10`, `Gun = 10`, `Hammer = 30` đánh chậm hơn). Để việc cầm Búa không vô tình làm sát thương Echo hay tia sét/đốt của Trang bị mạnh gấp 3 lần:
- Tách bạch **`Base Proc ATK = 10.0`** (độc lập với vũ khí đang cầm) nhân với tổng hệ số `ATK%` từ Thẻ Chỉ số, Trang bị và Lõi.
- Toàn bộ đòn đánh của **Echo (`55% ATK`)** và hiệu ứng `% ATK` của Trang bị/Lõi (`Găng Tay Sét 45%`, `Nhẫn Lửa Cháy 20%/s`, `Mắt Bão Chí Mạng 35%`, `Bước Nhảy Lôi Điện 60%`, `Linh Ảnh Xung Kích 120%`) đều tính theo **`Endless ATK = 10.0 * total_atk_multiplier`** chứ không nhân theo `hammer_damage = 30`.
- Sát thương đòn đánh trực tiếp của vũ khí vẫn giữ nguyên tỉ lệ gốc của từng vũ khí (`Sword/Fan/Gun = 10`, `Hammer = 30`) nhân với `total_atk_multiplier` và Thiên Phú tương ứng.

---

## 6. Hệ Thống Lõi Công Nghệ (Augments — 2 Bể Rõ Ràng)

Đầu mỗi Giai đoạn chọn **1 trong 3 Lõi** (mỗi ô có 1 lượt Reroll miễn phí). Lõi đã chọn tồn tại suốt cả run.

### 6.1 Bể Lõi Tiêu Chuẩn (Xuất hiện ở GĐ 1–4)

| Nhóm | ID / Tên Lõi | Hiệu ứng cơ chế |
|---|---|---|
| **Kinh tế (Phá luật)** | **Vua Lãi Suất** | Trần lợi tức tăng từ `50 Vàng (+5)` lên **`100 Vàng (+10)`**. Nhận ngay `8 Vàng`. |
| **Kinh tế (Phá luật)** | **Đòn Bẩy Tiền Nóng** | Nhận ngay **`30 Vàng`**, nhưng lợi tức mỗi trận bị khóa ở `0` trong phần còn lại của run. |
| **Kinh tế (Phá luật)** | **Học Giả Đột Phá** | Chi phí Mua EXP giảm từ `4 Vàng` xuống **`2 Vàng`** (vẫn nhận `+4 EXP`). |
| **Kinh tế (Phá luật)** | **Khách Hàng VIP** | Mỗi lần mở Shop sau trận nhận **`2` lượt Reroll miễn phí** (cộng dồn nếu không dùng trong trận đó). |
| **Kinh tế (Phá luật)** | **Kho Báu Tham Lam** | Foxy nhận thêm **`+1% ATK`** cho mỗi **`5 Vàng`** đang giữ trong túi (tối đa `+60%`). |
| **Kinh tế (Phá luật)** | **Bảo Hiểm Sinh Mệnh** | Lần **Hồi sinh bằng Vàng** đầu tiên hoàn toàn miễn phí; các lần hồi sinh sau giảm `35%` giá vàng. |
| **Chiến đấu / Đột biến** | **Bước Nhảy Lôi Điện** | Khi **Dash** qua hoặc gần quái, để lại tia sét gây `60% ATK` và hồi `1` Nội tại. |
| **Chiến đấu / Đột biến** | **Cuồng Chiến Sĩ** | Cứ mỗi `10% HP` đã mất, Foxy nhận `+7% ATK` và `+1.5%` Hút máu. |
| **Chiến đấu / Đột biến** | **Bậc Thầy Chuyển Vũ Khí** | Đổi sang vũ khí khác trong combat kích hoạt xung năng lượng & **`+30% ATK`** trong `3.5s` (hồi chiêu `6s`). |
| **Chiến đấu / Đột biến** | **Bạo Kích Dây Chuyền** | Đòn đánh chí mạng hồi thêm **`1` Nội tại** và giảm `0.2s` thời gian hồi Thể lực. |
| **Chiến đấu / Đột biến** | **Sinh Lực Dồi Dào** | Cục Hồi Máu sau mỗi trận hồi gấp đôi (`30% → 60%`) và tăng vĩnh viễn `+5 Max HP` mỗi lần nhặt. |
| **Chiến đấu / Đột biến** | **Đấu Sĩ Bền Bỉ** | Thể lực tối đa `+30`, tốc độ hồi Thể lực `+40%`, và `Dash Attack` gây `+35%` sát thương. |

### 6.2 Bể Lõi Nâng Cao (Xuất hiện từ GĐ 5+)

| Nhóm | ID / Tên Lõi | Hiệu ứng cơ chế |
|---|---|---|
| **Triệu hồi Echo** *(tối đa 4 Echo tổng)* | **Triệu Hồi: Linh Ảnh Đồng Hành** | Triệu hồi **1 Echo Cận Chiến/Tia** bên cạnh Foxy (có **1 ô Trang bị**). Tự bắn/chém phụ mỗi khi Foxy tấn công. |
| **Triệu hồi Echo** | **Triệu Hồi: Linh Ảnh Bão Tố** | Triệu hồi **1 Echo Phong Ảnh** (có **1 ô Trang bị**). Định kỳ mỗi `1.2s` bắn sóng gió xuyên thấu đẩy lùi quái. |
| **Triệu hồi Echo** | **Triệu Hồi: Linh Ảnh Hộ Vệ** | Triệu hồi **1 Echo Khiên Ảnh** (có **1 ô Trang bị**). Mỗi `10s` tạo cho Foxy lớp Giáp Ảo bằng `20% Max HP` và phóng xung chấn quanh Foxy. |
| **Triệu hồi Echo** | **Triệu Hồi: Linh Ảnh Xung Kích** | Triệu hồi **1 Echo Đột Kích** (có **1 ô Trang bị**). Mỗi khi Foxy dùng `Skill E` hoặc `Hold`, Echo lao vào cụm quái gây nổ AoE `120% ATK`. |
| **Đột biến cao cấp** | **Cộng Hưởng Linh Ảnh** | Toàn bộ Echo tăng **`+40%` hiệu quả Trang bị** và đồng loạt tung đòn cường hóa mỗi khi Foxy dùng `Ultimate`. |
| **Đột biến cao cấp** | **Vũ Khí Toàn Năng** | Các Trang bị lắp trên **3 vũ khí không cầm** vẫn truyền **`30%` chỉ số nền** sang cho Foxy mọi lúc. |
| **Đột biến cao cấp** | **Hóa Thần Kim Tiền** | Cứ mỗi `25 Vàng` tiêu xài trong Shop (tính từ khi nhận Lõi), Foxy tăng vĩnh viễn **`+5% ATK`** và **`+12 Max HP`**. |
| **Đột biến cao cấp** | **Bất Tận Nội Tại** | Giới hạn Nội tại tối đa tăng `20 → 30` và tự hồi thụ động `1 Nội tại / 1.5s` trong combat. |

*(Ghi chú: 4 Lõi Triệu hồi Echo có thể xuất hiện lại để triệu hồi tối đa **4 Echo** cùng lúc; khi đã đủ 4 Echo thì không roll ra thêm Lõi Triệu hồi Echo nữa, nhường chỗ cho Đột biến cao cấp).*

---

## 7. Thiết Kế Hệ Thống Echo 3D (`entities/endless/endless_echo.gd`)

### 7.1 Hình thái & Di chuyển
- **Mô hình**: Tái sử dụng `res://assets/models/foxy/Foxy.glb` (không dùng sprite 2.5D cũ ở `entities/echo/`), scale `0.78x`, nổi nhẹ `+0.35m` trên mặt đất.
- **Shader Hologram**: Dùng vật liệu bán trong suốt phát sáng nhẹ (additive/rim glow) phân màu theo loại Echo: Lam ngọc (Đồng Hành), Lục gió (Bão Tố), Vàng kim (Hộ Vệ), Tím (Xung Kích).
- **Va chạm & Sinh tồn**: Hoàn toàn **bất tử** (không có `HurtArea3D`, không nhận sát thương) và **không có va chạm đẩy Foxy hay quái**.
- **Đội hình bám theo**: Bay lướt mượt theo 4 điểm neo hình vòng cung phía sau-trái/phải của `Foxy3D` (chỉnh độ cao/vị trí để không che tầm nhìn camera top-down).

### 7.2 Chiến đấu & Tương tác với 1 ô Trang bị
- Mỗi Echo giữ `echo_type: StringName` và `equipped_item: EndlessItemInstance` (`1` ô Trang bị hoàn chỉnh, có thể `null`).
- **Nhịp ra đòn**:
  - Tự quét quái sống gần nhất trong bán kính `14 m` (bỏ qua quái đang `is_dead()` hoặc invulnerable).
  - Echo Đồng Hành bắn theo signal `Foxy3D.attack_landed` (cooldown nội tại `0.45s`) hoặc tự đánh định kỳ `1.5s`; Echo Bão Tố / Hộ Vệ / Xung Kích kích hoạt đúng chu kỳ/điều kiện ghi ở Mục 6.2.
  - Sát thương gốc của đòn Echo lấy **`55%` tổng ATK hiện tại của Foxy** (nhân thêm hệ số sao và chỉ số của Trang bị lắp trên Echo đó).
- **Áp dụng Trang bị trên Echo**:
  - Chỉ số công (`ATK%`, `Crit Rate`, `Crit DMG`, `ATK Spd%`) cộng thẳng vào đòn đánh của Echo.
  - Hiệu ứng on-hit (`Nhẫn Lửa Cháy`, `Găng Tay Sét`, `Mảnh Băng Giá`, `Ấn Ký Phá Giáp`, `Mắt Bão Chí Mạng`, `Vương Miện Vĩnh Cửu`) kích hoạt trực tiếp từ đòn đánh của Echo.
  - Hiệu ứng bảo hộ/hồi phục (`Huy Hiệu Bền Bỉ`, `Kiếm Hấp Huyết`, `Tim Phượng Hoàng`) truyền **`50%`** giá trị sang bảo vệ/hồi máu cho Foxy.

---

## 8. Đấu Trường Endless, Bể Quái, Vòng Xoay Scene Boss & Sống Còn

### 8.1 Đấu trường Endless (`levels/endless/endless_arena.tscn`)
- **Mặt sân**: Sân đấu phẳng rộng **`28 m × 28 m`** (`x ∈ [-14, 14], z ∈ [-14, 14]`), bo viền đá/hàng rào thấp kèm tường vô hình tránh rơi vực; rìa Nam giữ thấp `≤ 2 m` đúng quy tắc camera trong `CLAUDE.md`.
- **Chuyển tông môi trường theo Giai đoạn** (`[Đề xuất thiết kế]`): `DirectionalLight3D` + `WorldEnvironment` + vật liệu sàn tự tween nhẹ theo modulo Giai đoạn (Rừng rậm → Sa mạc nắng → Đêm trăng tím → Cổ tự rực sáng) để đỡ nhàm chán khi đánh nhiều Giai đoạn.
- **Khu vực tương tác giữa trận**:
  - Giữa sân: điểm spawn **Cục Hồi Máu (`HealthPickup`)** sau mỗi trận.
  - Rìa Bắc (`z = -11`): **Bệ Chuẩn Bị / Cổng Trận Kế** (hiển thị vòng sáng & nhãn `"Bấm T mở Cửa Hàng / Chuẩn Bị"`, đồng thời có phím tắt HUD `Tab` / `B` để mở nhanh Shop mọi lúc ngoài combat).
- **Sinh quái (`EndlessWaveDirector`)**:
  - Quái spawn ở 6–8 điểm vòng ngoài (`bán kính 10–12 m`) kèm vòng sáng báo trước `0.8 s` trước khi hiện hình, `detect_radius = 45.0` và `leash_radius = 60.0` (giống `ArenaEncounter`) để quái luôn chủ động tìm Foxy.

### 8.2 Bể Quái & Công thức Scale theo Giai đoạn
Tái sử dụng **16 loại quái hiện có** (7 Rừng: `rabbit`, `bee`, `boar`, `armored_beetle`, `spider`, `night_wolf`, `rhino_beetle`; 9 Sa mạc: `desert_scarab`, `desert_vulture`, `desert_scorpion`, `desert_sand_lizard`, `desert_sandstone_golem`, `desert_sand_viper`, `desert_ash_adder`, `desert_dune_cobra`, `desert_sandstorm_wraith`), định nghĩa qua `EndlessEnemyPool` để sau này thêm quái Đầm lầy / Núi đá chỉ cần thêm vào mảng Resource.

- **Công thức scale chỉ số** với Stage `S` (`>= 1`) và Round `R` (`1..4`):
  - `hp_mult = pow(1.28, S - 1) * (1.0 + 0.08 * (R - 1))`
  - `dmg_mult = pow(1.16, S - 1)`
  - `speed_mult = minf(1.0 + 0.03 * (S - 1), 1.35)` *(trần `1.35x` để người chơi vẫn né đòn bằng kỹ năng được ở GĐ cao)*.
- **Giới hạn quái trên sân**: Mỗi trận thường có `6–14` quái tùy Round; tối đa **`7` quái sống đồng thời trên sân** (phần dư ra ngay khi có quái bị hạ) nhằm đảm bảo hiệu năng GL Compatibility và tôn trọng cơ chế `MAX_ATTACKERS = 2` của `ForestEnemy`.

### 8.3 Vòng xoay Scene Boss & `EndlessBossBridge`
Vòng xoay định nghĩa trong `EndlessBossRotation` Resource (`Stage % N`, lặp vô tận; dễ chèn thêm Boss Đầm lầy / Núi đá về sau):

| Vòng (`(Stage - 1) % 3`) | Boss | Nguồn Scene | Cách xử lý trong Endless |
|---|---|---|---|
| **0 (GĐ 1, 4, 7...)** | `ElderrootBoss` | `res://levels/forest/forest_boss.tscn` | Chuyển thẳng vào scene gốc; `EndlessBossBridge` tự kích hoạt. |
| **1 (GĐ 2, 5, 8...)** | `SandstoneGolemBoss` | `res://levels/endless/endless_arena.tscn` *(chế độ Boss)* | Vì repo hiện **chưa có scene riêng** cho `SandstoneGolemBoss`, `EndlessBossBridge` chuyển `endless_arena.tscn` sang chủ đề Sa mạc hoàng hôn, đóng cổng & spawn `SandstoneGolemBoss` (scale kích thước `2.4x`, `max_hp` chuẩn Boss `750 * scale`, thanh máu Boss trên HUD). Khi team tạo scene riêng sau này chỉ cần điền `scene_path` vào Resource. |
| **2 (GĐ 3, 6, 9...)** | `PharaohMummyBoss` | `res://levels/desert/pyramid_boss_room.tscn` | Chuyển thẳng vào scene gốc; `EndlessBossBridge` tự kích hoạt kèm fallback chống soft-lock. |

#### Chuẩn hóa & Cầu nối `EndlessBossBridge` trên Scene Boss gốc
Khi `EndlessRunManager` chuyển vào `forest_boss.tscn` hoặc `pyramid_boss_room.tscn`, `EndlessBossBridge` tự động gắn vào root của scene đó và thực hiện:
1. **Đồng bộ Player & Echo**:
   - Tìm `Foxy3D`, set `health_node.max_hp` & `hp` đúng theo trạng thái run (lưu ý `pyramid_boss_room.tscn` đang đặt `max_health = 20` trên node `Player` — Bridge phải ghi đè bằng `EndlessRunManager` để Foxy luôn giữ đúng máu của run!).
   - Áp dụng `allowed_weapons`, vũ khí đang cầm, Thiên Phú, Trang bị, Lõi và spawn lại toàn bộ `EndlessEcho` quanh Foxy.
   - Đánh dấu `Level.death_handled_externally = true` để chết không bị `RegionTravel.restart` hoặc hồi sinh miễn phí của Cốt truyện.
2. **Scale Boss & Chuẩn hóa thang sát thương**:
   - `ElderrootBoss` (gốc `max_hp = 900`, thang `100` HP): nhân `max_hp` với `boss_hp_mult(S)` (`pow(1.30, S - 1)`) và sát thương các chiêu với `boss_dmg_mult(S)` (`pow(1.16, S - 1)`).
   - `PharaohMummyBoss` (trong `pyramid_boss_room.tscn`, Stage 1 `1000 HP`, Stage 2 `1500 HP`, nhưng các đòn đánh gốc đang dùng thang `2..3` sát thương cho `Player max_health = 20`): `EndlessBossBridge` nhân **hệ số chuẩn hóa thang 100 HP (`×5`)** cho các đòn thường của Pharaoh rồi mới nhân `boss_dmg_mult(S)`.
   - **Xử lý Quang Pháo Mặt Trời (`s2_supernova_instant_kill`) `[Đề xuất thiết kế]`**: Trong Endless Mode, đặt `s2_supernova_instant_kill = false` và chỉnh cơ chế thành **gây sát thương lớn `85% Max HP` một lần duy nhất mỗi đợt nổ** (cộng thêm cờ chống đánh lại nhiều lần trong cùng 1 đợt Supernova để không bị tick `0.18s` bào chết liên tiếp). Nhờ vậy người chơi vẫn bắt buộc phải nấp sau 1 trong 4 trụ góc để tránh mất gần hết máu, nhưng Giáp Ảo (`Linh Ảnh Hộ Vệ`), `Tim Phượng Hoàng` và thời gian bất tử sau khi Hồi sinh bằng Vàng vẫn hoạt động nhất quán, không gây chết lại ngay lập tức sau 0.18s vừa hồi sinh.
3. **Vô hiệu hóa phần thưởng & cổng kết thúc Cốt truyện**:
   - Ở `forest_boss.tscn`: ẩn/tắt `LevelGoal`, đặt `BossArena.reward_weapon = &""` và `BossArena.reward_amber = 0`.
   - Ở `pyramid_boss_room.tscn`: vô hiệu hóa `victory_chest` và `return_portal` trong `PyramidBossRoomController`.
4. **Chống soft-lock cho `PharaohMummyBoss` khi chưa có Quạt (`WEAPON_FAN`)**:
   - Kiểm tra `not EndlessRunManager.has_weapon(&"Fan")`:
   - Trong `TombHealingPillar` và `SolarSandOrb`: nếu `EndlessRunManager.is_run_active()` và người chơi **chưa mở Quạt**, cho phép `on_tail_hit` của mọi vũ khí (Kiếm / Búa) và đạn Súng (`GunBullet`, bằng cách không chặn bởi `no_gun_auto_aim` trong mode Endless khi chưa có Quạt) phá Trụ / phản Cầu (`1 hit` mỗi đòn), đồng thời `PharaohMummyBoss` đổi chuỗi `shield_state_changed` prompt hiển thị `"Phá 3 Trụ Hồi Máu!"` / `"Đánh bật 3 Cầu Cát!"` thay vì ép chữ `"Dùng Quạt"`. Nếu người chơi đã có Quạt, giữ nguyên ưu thế Quạt phá/phản nhanh (`2 hit`/Gió xa).
5. **Hoàn thành Boss**:
   - Lắng nghe `BossArena.boss_defeated` hoặc `PyramidBossRoomController.boss_defeated`.
   - Khi thắng: thưởng Boss Bounty + Lợi tức + EXP, spawn 1 cục hồi máu lớn tại vị trí an toàn gần Foxy, hiện banner chúc mừng, chờ `2.5 s` rồi tăng `Stage + 1`, Auto-Save và chuyển về `levels/endless/endless_arena.tscn`.

### 8.4 Cơ chế Hồi máu & Hồi sinh bằng Vàng
- **Cục Hồi Máu qua mỗi phòng**: Dùng `HealthPickup` (`components/pickups/health_pickup.gd`), tự spawn tại trung tâm sân sau khi thắng mỗi trận (`30% Max HP` sau trận thường, `50% Max HP` sau Boss; tăng gấp đôi nếu có Lõi *Sinh Lực Dồi Dào*).
- **Hồi sinh bằng Vàng khi hết máu**:
  - Khi `PlayerHealth.died` phát trong Endless (cả ở đấu trường lẫn Scene Boss), tạm dừng game (`get_tree().paused = true`) và mở `EndlessReviveModal` (`process_mode = ALWAYS`).
  - **Giá hồi sinh** (`n = revives_used` bắt đầu từ `0`):
    $$\text{Cost}(n) = 20 + 10 \cdot n \cdot (n + 1) \quad \Rightarrow \quad 20 \to 40 \to 70 \to 110 \to 160 \text{ Vàng}$$
    *(Nếu có Lõi Bảo Hiểm Sinh Mệnh: `n = 0` tốn `0G`, các lần sau giảm `35%`).*
  - Nếu người chơi bấm **Hồi sinh** (đủ vàng): trừ vàng, tăng `revives_used`, hồi `100% HP`, kích hoạt **`3.0 s` bất tử (`_invuln = 3.0`)** + xung đẩy lùi nhẹ mọi quái trong bán kính `5 m` quanh Foxy, bỏ pause và đánh tiếp đúng trận / pha Boss hiện tại (không reset máu Boss đã đánh).
  - Nếu người chơi bấm **Kết thúc Run** (hoặc không đủ vàng): ghi Kỷ lục vào `SaveManager`, xóa `"endless_run/active"`, hiện màn hình **Tổng kết Run** (`EndlessSummaryScreen` với thống kê Stage/Round đạt được, Boss đã hạ, tổng vàng kiếm được, Lõi & Vũ khí/Trang bị đã build, nút `Chơi lại` / `Về Menu chính`).

---

## 9. Lưu Trữ (`SaveManager`), Kiến Trúc File & Điểm Hook Tối Thiểu

### 9.1 Dữ liệu lưu trong `SaveManager` (`user://save.cfg`)
Hoàn toàn tách biệt với section `"progress"` của Cốt truyện:
- **Section `"endless_record"`**:
  - `best_stage: int`, `best_round: int`, `best_bosses_killed: int`, `total_runs: int`, `best_build_summary: Dictionary`.
- **Section `"endless_run"`**:
  - `active: bool`
  - `stage: int`, `round: int`, `bosses_killed: int`, `gold: int`, `total_gold_earned: int`, `total_gold_spent: int`
  - `shop_level: int`, `shop_exp: int`, `revives_used: int`, `free_rerolls: int`
  - `current_hp: int`, `max_hp_bonus: int`, `stat_bonuses: Dictionary`
  - `unlocked_weapons: Array[String]` (ví dụ `["Sword", "Gun"]`), `active_weapon: String`
  - `weapon_talents: Dictionary` (`{"Sword": 2, ...}`)
  - `weapon_equips: Dictionary` (mỗi vũ khí lưu mảng 3 slot `{id, stars}` hoặc `null`)
  - `bench_equips: Array` (tối đa 10 slot `{id, stars}`)
  - `augments: Array[String]`
  - `echoes: Array[Dictionary]` (mỗi phần tử `{type_id, equip: {id, stars} | null}`)
  - `shop_locked: bool`, `shop_offers: Array[Dictionary]`
  - `pending_phase: String` (`"weapon_pick" | "augment_pick" | "shop" | "combat"`)
- **Thời điểm Auto-Save**: Sau khi chọn Vũ khí/Lõi đầu GĐ, sau khi thắng trận (trước khi mở Shop), sau mỗi thao tác mua/bán/lắp đồ/reroll/mua EXP trong Shop, và ngay sau khi thắng Boss. *(Không lưu giữa lúc đang đánh quái: nếu thoát game giữa trận, lần sau "Tiếp tục" sẽ quay lại đúng pha chuẩn bị trước trận đó hoặc đầu pha Boss).*

### 9.2 Điểm Hook Tối Thiểu Vào Code Hiện Có
Để giữ ảnh hưởng lên codebase hiện tại ở mức nhỏ nhất và an toàn tuyệt đối cho Cốt truyện:

1. **`project.godot`**:
   - Đăng ký thêm Autoload `EndlessRunManager="*res://autoload/endless_run_manager.gd"`.
2. **`ui/title/title_screen.gd`**:
   - Thêm nút `"Chế độ Vô Tận"` và mở `EndlessEntryModal`.
3. **`scripts/level.gd`**:
   - Thêm `@export var death_handled_externally: bool = false`. Khi `true`, signal `health.died` không kích hoạt `_on_player_fell` mặc định của `Level` (vẫn giữ xử lý rơi vực `kill_zone` nếu scene có).
4. **`entities/player_3d/foxy_3d.gd`, `entities/player_3d/states/ultimate.gd` & `entities/player/player_health.gd`**:
   - Thêm `allowed_weapons: Array[StringName] = []` trên `Foxy3D`: khi rỗng (Cốt truyện) cho đổi tất cả 4 vũ khí như cũ; khi không rỗng (Endless) `switch_weapon()` chỉ chấp nhận vũ khí trong mảng và không ghi đè `"progress"/"current_weapon"` của `SaveManager`.
   - Thêm `combat_modifier: Node = null` (hoặc RefCounted) trên `Foxy3D` để các điểm tính sát thương (`attack_damage`, `Skill E`, `Hold`, `Ultimate`, `gun_damage`), tốc đánh (`attack_speed_scale`), chí mạng, tiêu hao/tích Nội tại, gating `can_cast_ultimate()` (thanh nộ `0..100` trong Endless) và callback `on_hit_enemy` có thể được `EndlessCombatModifier` điều chỉnh tập trung ở 1 file mà không rải logic Roguelike vào `foxy_3d.gd`.
   - Trên `states/ultimate.gd`: hỗ trợ cờ `skip_cutscene_in_endless` (hoặc đọc từ `combat_modifier` / `EndlessRunManager`) để bỏ qua video `9.5 s` khi đang ở Endless Mode mà không ảnh hưởng Cốt truyện.
   - Thêm helper `heal(amount: int)` và `set_max_hp(new_max: int, keep_ratio_or_add_diff: bool)` trên `PlayerHealth`.
5. **`entities/enemies/desert/tomb_healing_pillar.gd`, `solar_sand_orb.gd`, `pharaoh_mummy_boss.gd`**:
   - Thêm kiểm tra fallback sạch khi `EndlessRunManager.is_run_active()` và người chơi chưa mở `WEAPON_FAN` (như mô tả ở Mục 8.3).
6. **`ui/hud/game_hud.gd` & `ui/hud/weapon_bar.gd` (hoặc `ui/jungle_hud.gd` trong Scene Boss gốc)**:
   - Giữ nguyên HUD gốc; Endless gắn thêm 1 CanvasLayer gọn (`EndlessHudOverlay`) hiển thị Giai đoạn/Trận (`GĐ X - Trận Y/5`), Vàng, Lợi tức dự kiến, Shop Level, số Echo và các phím tắt mở Shop/Kho đồ. Trên `WeaponBar`, hỗ trợ làm mờ/khóa các ô vũ khí chưa mở khóa.

### 9.3 Cấu Trúc Thư Mục Mới Cho Endless Mode
```text
autoload/
  endless_run_manager.gd
scripts/endless/
  endless_balance_config.gd
  endless_item_data.gd
  endless_augment_data.gd
  endless_boss_entry.gd
  endless_enemy_pool.gd
  endless_wave_director.gd
  endless_boss_bridge.gd
entities/endless/
  endless_combat_modifier.gd
  endless_echo.gd
data/endless/
  balance_config.tres
  enemy_pool.tres
  boss_rotation.tres
  items/*.tres
  augments/*.tres
levels/endless/
  endless_arena.tscn
  endless_arena_controller.gd
ui/endless/
  endless_entry_modal.gd
  endless_hud_overlay.gd
  endless_weapon_pick_panel.gd
  endless_augment_pick_panel.gd
  endless_shop_panel.gd
  endless_inventory_panel.gd
  endless_revive_modal.gd
  endless_summary_screen.gd
tests/
  endless_mode_autotest.gd
```

---

## 10. Lộ Trình Triển Khai Đề Xuất & Phần Để Lại Cho Người Xây Dựng

### 10.1 Lộ trình triển khai 2 Pha (cho bước lập kế hoạch sau khi duyệt)
- **Pha 1 — Core Loop GĐ 1–4 & Scene Boss**:
  - `EndlessRunManager` + `SaveManager` (Save/Resume & Kỷ lục) + `EndlessEntryModal` ở Menu chính.
  - `endless_arena.tscn` + `EndlessWaveDirector` (quái Rừng & Sa mạc scale theo GĐ) + Cục hồi máu sau mỗi trận.
  - Chọn Vũ khí GĐ 1–4, Bể Lõi Tiêu Chuẩn, Cửa hàng (Kinh tế Lợi tức, Shop Level `1→6`, Thẻ Chỉ số, Trang bị `1★→3★` gắn 3 ô/vũ khí, Thanh Thiên Phú 5 mốc).
  - `EndlessBossBridge` kết nối `ElderrootBoss` (`forest_boss.tscn`), `SandstoneGolemBoss` (`endless_arena`), và `PharaohMummyBoss` (`pyramid_boss_room.tscn` + fallback không cần Quạt).
  - Hồi sinh bằng Vàng & Màn hình Tổng kết Run + Autotest Pha 1.
- **Pha 2 — Late-Game GĐ 5+ & Hệ thống Echo 3D**:
  - Bể Lõi Công Nghệ Nâng Cao (4 loại Lõi Triệu hồi Echo + 4 Lõi Đột biến cao cấp).
  - `EndlessEcho` 3D (hologram `Foxy.glb`, đội hình bay theo, AI hỗ trợ đánh & truyền hiệu ứng từ 1 ô Trang bị).
  - Mở rộng giao diện Kho Trang Bị hỗ trợ kéo/bấm lắp đồ cho từng Echo, hoàn thiện hiệu ứng VFX/SFX + Autotest Pha 2.

### 10.2 Các chi tiết để lại cho người xây dựng (What's left to the builder)
- Thiết kế chi tiết layout pixel, padding, icon placeholder và phối màu các panel UI dựa trên `UITheme` (`ui/ui_theme.gd`).
- Hằng số VFX / particle / shader chi tiết cho tia đánh của Echo, hiệu ứng nâng sao trang bị, và hiệu ứng đổi tông màu sân đấu theo GĐ.
- Tinh chỉnh cụ thể trọng số từng quái theo round trong `enemy_pool.tres` và chi tiết kịch bản test trong `tests/endless_mode_autotest.gd`.
