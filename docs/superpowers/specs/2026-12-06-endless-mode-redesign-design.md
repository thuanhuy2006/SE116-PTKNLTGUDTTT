# Design Spec: Đại Tu Giao Diện, Trang Bị, Echo & Kinh Tế Chế Độ Vô Tận (Endless Mode Redesign)

**Ngày tạo:** 2026-12-06  
**Trạng thái:** Chờ duyệt thiết kế  
**Thay thế / Cập nhật trên nền:** `docs/superpowers/specs/2026-11-28-endless-mode-design.md`  
**Ngôn ngữ:** Tài liệu & UI tiếng Việt; tên lớp, file, node, biến, signal tiếng Anh (`snake_case` cho file/thư mục).  
**Phạm vi tham chiếu codebase hiện có:** `autoload/endless_run_manager.gd`, `data/endless/endless_rules.gd`, `data/endless/endless_catalog.gd`, `data/endless/endless_item_def.gd`, `data/endless/endless_augment_def.gd`, `entities/player_3d/foxy_3d.gd`, `entities/player_3d/endless_combat_modifier.gd`, `entities/endless/endless_echo.gd`, `entities/endless/endless_echo_squad.gd`, `entities/endless/endless_wave_director.gd`, `entities/endless/endless_boss_bridge.gd`, `entities/endless/endless_ui_flow.gd`, `levels/endless/endless_arena.gd`, `ui/endless/*`, `ui/title/endless_entry_overlay.gd`.

---

## 1. Tổng Quan, Mục Tiêu, Phi Mục Tiêu & Ràng Buộc

### 1.1 Ý tưởng cốt lõi (Intent)
Đại tu gần như toàn bộ hệ thống giao diện, trang bị, cơ chế Echo và vòng lặp kinh tế của **Chế độ Vô Tận (Endless Mode)** nhằm biến chế độ này từ một bảng mua đồ chữ nhật đơn giản thành trải nghiệm chiến thuật PvE có chiều sâu thực sự:
- **Giao diện Cửa hàng & Chuẩn bị** học hỏi bố cục neo cạnh dưới của **Đấu Trường Chân Lý (TFT)** kết hợp tính trực quan kinh tế PvE và khóa từng ô của **Honkai: Star Rail — Chiến Tranh Tiền Tệ (Currency Wars)**, với nút Ẩn/Hiện nhìn thẳng ra đấu trường 3D.
- **Hệ thống Trang bị gắn Tag cho Player**: Vì Endless không có hệ thống tướng phụ lẫn tộc/hệ, 4 Vũ khí của Foxy đóng vai trò 4 "khung trang bị" độc lập (`4 × 3 = 12` ô). Kho **20 Trang bị hoàn chỉnh** được gắn Tag (`Đa dụng`, `Kiếm`, `Quạt`, `Súng`, `Búa`), cho phép lắp/tháo tự do để tùy biến build nhưng ưu đãi đúng chất từng vũ khí.
- **Hệ thống Echo Tinh Gọn & Chiến Thuật (`1 Chính [Q] + 2 Dự Bị [Bị động]`)**: Sau 3 vòng chọn **Lõi nâng cấp** ở Giai đoạn `1–3` và 3 vòng chọn **Echo** ở Giai đoạn `4–6` (dừng hoàn toàn chọn Lõi/Echo từ GĐ `7+`), người chơi sở hữu tối đa 3 Echo nhưng **chỉ trang bị 1 Echo Chính** xuất chiến 3D và bấm phím **`Q`** tung Kĩ năng Chủ động (kèm 1 ô Trang bị riêng); tối đa **2 Echo Dự Bị** còn lại kích hoạt Kĩ năng Bị động hỗ trợ Foxy với hồi chiêu dài hơn.
- **Giao diện Chọn Lõi / Echo / Vũ Khí mang bản sắc Foxy Adventure**: Giữ cấu trúc 3 thẻ + nút `Đổi Lại (1/1)` riêng dưới từng thẻ + nút Ẩn/Hiện soi sân đấu như TFT, nhưng sử dụng **khung viền thiên nhiên lồng ghép** (Rừng & Đầm Lầy, Đá Cát Sa Mạc, Nham Thạch Dung Nham, Cổ Thụ Ánh Trăng) tương ứng với bản chất của từng nhóm Lõi / Echo / Vũ khí.
- **Kinh tế Vàng & Áp lực Nhịp độ (Risk/Reward)**: Cắt bỏ vàng rơi lẻ từng quái để dồn thu nhập về cuối trận theo kiểu Chiến Tranh Tiền Tệ (`Lương cơ bản + Lãi suất mốc 50G + Chuỗi Thắng`); giảm hồi máu sau trận xuống còn `10%` (`25%` sau Boss); áp dụng **Cường Hóa Quái theo thời gian (kiểu La Hoàn Genshin Impact)** cho cả trận thường lẫn Boss (vượt mốc giờ sẽ tăng sức mạnh quái và cắt Chuỗi Thắng); đổi giá Hồi sinh bằng Vàng thành **`5 → 20 → 40 → 80...`** và chỉ hồi **`50% Max HP`** để người chơi phải tính toán cân bằng giữa tích lãi, mua đồ giữ máu và dọn sân kịp mốc giờ.

### 1.2 Phạm vi file codebase sẽ cập nhật hoặc bổ sung
- **Dữ liệu & Luật thuần**:
  - `data/endless/endless_rules.gd`, `data/endless/endless_catalog.gd`, `data/endless/endless_item_def.gd`, `data/endless/endless_augment_def.gd`
  - Thêm mới `data/endless/endless_echo_def.gd` + 6 resource `data/endless/echoes/*.tres`
  - Cập nhật 12 file và thêm 8 file trong `data/endless/items/*.tres` (tổng 20 trang bị)
  - Cập nhật bể Lõi trong `data/endless/augments/*.tres` (tập trung về 16 Lõi cho GĐ 1–3, bỏ 4 thẻ `echo_*` cũ khỏi bể Lõi thường vì Echo tách thành bể chọn riêng ở GĐ 4–6)
- **Quản lý Run & Combat**:
  - `autoload/endless_run_manager.gd` (`SAVE_VERSION = 2`)
  - `entities/player_3d/endless_combat_modifier.gd`, `entities/player_3d/foxy_3d.gd` (chỉ thêm hook phím `Q` khi `combat_modifier != null`)
  - `entities/endless/endless_echo.gd`, `entities/endless/endless_echo_squad.gd`
  - `entities/endless/endless_wave_director.gd`, `entities/endless/endless_boss_bridge.gd`, `entities/endless/endless_ui_flow.gd`, `entities/endless/endless_vfx_helper.gd`
  - `levels/endless/endless_arena.gd`
- **Tài nguyên Hình ảnh & UI**:
  - Bộ texture khung viền thiên nhiên nền trong suốt: `assets/ui/endless/frames/frame_forest_swamp.png`, `frame_desert.png`, `frame_lava.png`, `frame_moon_spirit.png`, và khung Vũ khí (`frame_forest.png`, `frame_swamp.png` — hoặc dùng chung bộ 4–5 frame theo quy định tại Mục 7.3)
  - Làm lại: `ui/endless/endless_modal_base.gd`, `endless_shop_overlay.gd/.tscn`, `endless_augment_select.gd/.tscn`, `endless_weapon_select.gd/.tscn`, `endless_revive_modal.gd/.tscn`, `endless_summary_screen.gd/.tscn`, `ui/title/endless_entry_overlay.gd/.tscn`
  - Thêm mới: `ui/endless/endless_hud_overlay.gd/.tscn` (HUD phụ Endless: Đồng hồ La Hoàn, Vàng/Chuỗi thắng, Ô Echo `[Q]` + 2 Echo Phụ)

### 1.3 Mục tiêu (Goals), Phi mục tiêu (Non-Goals) & Phản mục tiêu (Anti-Goals)
- **Mục tiêu**:
  - Toàn bộ luồng Endless chạy mượt ở cả `1152×648` và `1920×1080`, chữ tiếng Việt đầy đủ dấu không cắt xén, tương tác rõ ràng bằng chuột lẫn phím tắt (`B`/`Tab`, `F`, `D`, `Q`, `E`, `R`).
  - Vũ khí khi mặc trên `Foxy3D` giữ nguyên 100% cảm giác và bộ chiêu của Cốt truyện (`Đánh thường`, `Dash Attack`, `Hold`, `Skill E`, `Ultimate R`); phím `Q` dành riêng cho Kĩ năng Chủ động của Echo Chính.
  - Mọi chỉ số cân bằng tập trung trong `EndlessRules` và các `.tres` để dễ điều chỉnh không cần sửa logic UI.
- **Phi mục tiêu**:
  - **Không** làm hệ thống ghép 2 mảnh trang bị cơ bản thành trang bị hoàn chỉnh (vẫn giữ bán trang bị hoàn chỉnh + tự gộp 3 bản cùng sao `1★ → 2★ → 3★`).
  - **Không** làm hệ thống Tộc/Hệ liên kết hoặc tướng đồng minh khác ngoài Echo của Foxy.
  - **Không** làm cây nâng cấp vĩnh viễn ngoài run (meta-progression).
- **Phản mục tiêu (Anti-Goals)**:
  - **Không làm hỏng chế độ Cốt truyện**: Tất cả hook trong `foxy_3d.gd`, `hurt_area_3d.gd`, `player_health.gd`, `forest_boss.tscn`, `pyramid_boss_room.tscn` chỉ hoạt động khi `EndlessRunManager.is_active == true` (và khi phím `Q` không nằm trong `DayNightZone` của Cốt truyện).
  - **Không kẹt trạng thái UI / Pause / Chuột**: Mở Shop, Chọn Lõi, Hồi sinh hoặc dùng nút Ẩn/Hiện nhìn sân đấu không được làm kẹt `get_tree().paused` hoặc `Input.mouse_mode` khi vào trận hay thoát ra Menu chính.
  - **Không soft-lock phòng Boss**: Cơ chế fallback cho `PharaohKhafraBoss` khi chưa mở Quạt (`EndlessHooks.no_fan_fallback()`) tiếp tục giữ nguyên.

### 1.4 Ràng buộc kỹ thuật
- **Engine**: Godot `4.7`, GDScript, Renderer **GL Compatibility**, Physics **Jolt**.
- **Tương thích CLI Autotest**: Các script dữ liệu và logic cốt lõi (`endless_rules.gd`, `endless_catalog.gd`, `endless_combat_modifier.gd`, `endless_run_manager.gd`) tiếp tục không phụ thuộc `class_name` toàn cục ở chỗ nạp bằng `preload` để chạy ổn định với `godot --headless --script`.
- **Tuân thủ ADR UI của dự án**:
  - `EndlessEntryOverlay` trên Menu chính vẫn giữ nguyên tính thụ động theo **ADR 0006** (host `ui/title/title_screen.gd` đẩy dữ liệu qua setter và nối signal nút bấm).
  - `GameHud` gốc vẫn giữ nguyên theo **ADR 0005**; phần HUD riêng của Endless đặt trong `EndlessHudOverlay` gắn lên layer `CanvasLayer` riêng do `EndlessUIFlow` quản lý (ở cả `endless_arena.tscn` lẫn các scene Boss khi có `EndlessBossBridge`).

---

## 2. Các Hướng Kiến Trúc Đã Cân Nhắc (Approaches)

### Hướng 1 (Đã chọn): Texture Khung Viền Thiên Nhiên 2D + Hệ Thống UI Godot Tuỳ Biến + Mở Rộng Bể 6 Echo & 20 Trang Bị Tag
- Sinh bộ ảnh minh họa 2D nền trong suốt (`assets/ui/endless/frames/*.png`) đạt độ chi tiết hội họa (rễ cây rêu nấm, đá sa mạc, nham thạch nứt đỏ, cổ thụ ánh trăng) lồng ghép xung quanh các thẻ Chọn Lõi, Chọn Echo và Chọn Vũ Khí.
- Toàn bộ Thanh Shop neo đáy (TFT-style), Khung 4 Vũ khí × 3 ô, Khay Echo (`1 Chính + 2 Dự Bị`), Kho Dự Bị 10 ô, HUD Đồng hồ La Hoàn và màn Tổng kết dựng bằng Control Godot + `StyleBoxFlat` + `_draw()` vector/shader phát sáng để sắc nét ở mọi độ phân giải và dễ nối tooltip/animation.
- Mở rộng bể lên **6 Echo** (để chọn 3 lần ở GĐ 4–6 luôn đủ 3 thẻ không trùng và vẫn có thẻ dự phòng khi bấm Đổi Lại) và **20 Trang bị gắn Tag** (12 món cũ bổ sung Tag + 8 món mới chuyên sâu cho 4 vũ khí).
- **Ưu điểm**: Hình ảnh thẻ Lõi/Echo đạt chất lượng thị giác đúng mẫu người dùng kỳ vọng, bố cục Shop thoáng, tách bạch dữ liệu `.tres` dễ cân bằng.
- **Đánh đổi**: Cần quản lý dung lượng & import texture cho 4–5 ảnh khung PNG độ phân giải hợp lý (ví dụ `512×768` px cho mỗi khung) và cập nhật schema save lên `SAVE_VERSION = 2`.

### Hướng 2 (Đã loại): Vẽ 100% khung viền thiên nhiên bằng `_draw()` / shader thuần
- **Lý do loại**: Không tái tạo được độ phức tạp hữu cơ của rễ cây, nấm phát sáng, xương rồng sa mạc và nham thạch nứt như hình mẫu tham khảo.

### Hướng 3 (Đã loại): Giữ nguyên 4 Echo và 12 Trang bị cũ
- **Lý do loại**: Ở GĐ 6 (đã sở hữu 2 Echo), nếu chỉ có 4 Echo tổng thì màn chọn 3 thẻ sẽ không còn đủ 3 Echo chưa sở hữu và nút `Đổi Lại` bị vô hiệu; đồng thời 12 món cũ không đủ tạo sự khác biệt rõ rệt giữa các Tag `Kiếm / Quạt / Súng / Búa`.

---

## 3. Vòng Lặp Gameplay & Lịch Trình Giai Đoạn Mới

```mermaid
flowchart TD
    Title["Menu Chính: Chế độ Vô Tận"] -->|"Chơi mới / Tiếp tục"| StageCheck{"Đầu Giai đoạn X?"}

    StageCheck -->|"GĐ 1..3"| PickWeapon13["Chọn Vũ Khí (4 -> 3 -> 2)"]
    PickWeapon13 --> PickAugment["Chọn 1/3 Nâng Cấp Lõi (Đổi lại 1/1 mỗi ô)"]
    PickAugment --> ShopPrep["Cửa Hàng & Chuẩn Bị (Neo đáy TFT)"]

    StageCheck -->|"GĐ 4"| PickWeapon4["Mở khóa Vũ Khí cuối (1/1)"]
    PickWeapon4 --> PickEcho4["Chọn Echo 1/3 -> Vào Ô Echo Chính [Q]"]
    PickEcho4 --> ShopPrep

    StageCheck -->|"GĐ 5..6"| PickEcho56["Chọn Echo 1/3 -> Vào Ô Echo Dự Bị 1 / 2"]
    PickEcho56 --> ShopPrep

    StageCheck -->|"GĐ 7+"| ShopPrep

    ShopPrep -->|"Trận X-1 .. X-4"| WaveCombat["Đánh Quái + Đồng Hồ Cường Hóa La Hoàn"]
    ShopPrep -->|"Trận X-5"| BossCombat["Phòng Boss + Đồng Hồ Cường Hóa La Hoàn"]

    WaveCombat -->|"Hết máu"| Revive{"Hồi sinh (5->20->40->80G, 50% HP)?"}
    BossCombat -->|"Hết máu"| Revive
    Revive -->|"Trả vàng"| ResumeFight["Tiếp tục trận (Bất tử 3s)"]
    Revive -->|"Từ chối / Thiếu vàng"| Summary["Tổng Kết Run & Kỷ Lục"]

    WaveCombat -->|"Thắng trận"| WaveEnd["Cục Hồi Máu 10% + Lương + Lãi + Chuỗi Thắng + 2 EXP"]
    WaveEnd --> ShopPrep

    BossCombat -->|"Hạ Boss"| BossEnd["Cục Hồi Máu 25% + Lương Boss + Lãi + Chuỗi + 4 EXP -> Stage X+1"]
    BossEnd --> StageCheck
```

### 3.1 Lịch trình mở khóa qua từng Giai đoạn (`Stage X`, mỗi Stage gồm 5 trận `X-1 .. X-5`)
| Giai đoạn | Pha 1 (Đầu Giai đoạn) | Pha 2 (Đầu Giai đoạn) | Pha 3 (Chuẩn bị trước `X-1`) |
|---|---|---|---|
| **GĐ 1** | Chọn 1 trong 4 Vũ khí (tự cầm ngay) | Chọn 1 trong 3 **Lõi Nâng Cấp** (`Lõi #1`) | Mở Cửa hàng (`1-1` đã roll sẵn 5 ô) |
| **GĐ 2** | Chọn 1 trong 3 Vũ khí còn lại | Chọn 1 trong 3 **Lõi Nâng Cấp** (`Lõi #2`) | Mở Cửa hàng (`2-1`) |
| **GĐ 3** | Chọn 1 trong 2 Vũ khí còn lại | Chọn 1 trong 3 **Lõi Nâng Cấp** (`Lõi #3` — **Chốt đủ 3 Lõi**) | Mở Cửa hàng (`3-1`) |
| **GĐ 4** | Xác nhận mở Vũ khí thứ 4 cuối cùng | Chọn 1 trong 3 **Echo Linh Ảnh** (`Echo #1` → tự gán vào **Ô Echo Chính `[Q]`**) | Mở Cửa hàng (`4-1`) |
| **GĐ 5** | *(Không còn chọn Vũ khí)* | Chọn 1 trong 3 **Echo Linh Ảnh** chưa mở (`Echo #2` → tự gán vào **Ô Echo Dự Bị 1**) | Mở Cửa hàng (`5-1`) |
| **GĐ 6** | *(Không còn chọn Vũ khí)* | Chọn 1 trong 3 **Echo Linh Ảnh** chưa mở (`Echo #3` → tự gán vào **Ô Echo Dự Bị 2**) | Mở Cửa hàng (`6-1`) |
| **GĐ 7+** | *(Không chọn)* | *(Không chọn — đã kết thúc pha chọn Lõi & Echo từ GĐ 6)* | Vào thẳng Cửa hàng (`X-1`) |

### 3.2 Quy tắc Rút Thẻ & Đổi Lại (`1/1` mỗi ô) cho Lõi (GĐ 1–3) và Echo (GĐ 4–6)
- **Mỗi Giai đoạn có 3 ô lựa chọn không trùng nhau**. Mỗi ô có 1 nút **`Đổi Lại (1/1)`** nằm dưới chân thẻ, dùng độc lập cho từng ô.
- **Ở GĐ 1–3 (Chọn Lõi)**: Rút 3 Lõi chưa sở hữu từ bể **16 Lõi Nâng Cấp**. Khi bấm Đổi Lại ô `i`, rút 1 Lõi mới chưa sở hữu và không trùng với 2 ô còn lại trên màn hình (cũng không ra lại đúng Lõi vừa đổi của ô `i` đó).
- **Ở GĐ 4–6 (Chọn Echo)**: Rút 3 Echo chưa sở hữu từ bể **6 Echo Linh Ảnh**.
  - Ở **GĐ 4** (`đã mở 0`, còn `6`): hiện 3, còn 3 ứng viên để Đổi Lại hoàn toàn không trùng.
  - Ở **GĐ 5** (`đã mở 1`, còn `5`): hiện 3, còn 2 ứng viên để Đổi Lại hoàn toàn không trùng.
  - Ở **GĐ 6** (`đã mở 2`, còn `4`): hiện 3, còn 1 ứng viên chưa từng xuất hiện.
    - `[Quyết định kỹ thuật]` Để tránh lỗi kẹt hoặc trắng thẻ khi người chơi bấm Đổi Lại nhiều hơn 1 lần ở GĐ 6: mỗi lần Đổi Lại rút từ tập `(Echo chưa sở hữu) - (2 thẻ đang hiển thị còn lại) - (chính thẻ ở ô đang bấm)`. Với tập 4 Echo còn lại, luôn còn ít nhất **1** ứng viên hợp lệ khác hẳn cả 3 thẻ hiện tại (thẻ vừa bị đổi của ô `i` được đưa vào lại hàng đợi cho ô khác nếu cần, nhưng không bao giờ trùng với 2 ô bên cạnh).
- **Quay lại màn Chuẩn Bị (Auto-Save)**: Sau khi chọn Lõi hoặc Echo xong ở đầu GĐ `X`, hệ thống tự động tạo 5 ô Shop mới (giữ lại các ô đã khóa nếu là GĐ `2+`, đồng thời ở riêng đầu **GĐ `1-1`** cũng roll sẵn 5 ô Shop đầu tiên), lưu Auto-Save và chuyển sang `RunState.SHOP`.

---

## 4. Hệ Thống Kinh Tế Vàng, Cửa Hàng Khóa Từng Ô & Cường Hóa Quái

*(Tất cả hằng số kinh tế đặt trong `data/endless/endless_rules.gd`; các giá trị cụ thể là điểm cân bằng khởi điểm).*

### 4.1 Nguồn thu Vàng kiểu Chiến Tranh Tiền Tệ (Không rơi vàng lẻ từ quái)
- **Vàng khởi đầu (GĐ `1-1`)**: **`8 Vàng`** `[Quyết định kỹ thuật]`.
- **Cắt vàng rơi lẻ từ quái thường**: `Rules.enemy_gold()` trả về **`0`** và tắt popup `+XG` trên từng quái khi chết. Người chơi nhận **toàn bộ thu nhập tập trung vào thời điểm kết thúc trận** để tính toán chính xác ngưỡng lãi `10 / 20 / 30 / 40 / 50G` trước khi chi tiêu và trước khi bấm Vào Trận (loại bỏ tình trạng đánh 2 trận tự dưng đầy 50G).
- **Cơ cấu thu nhập cuối mỗi trận** (cộng theo thứ tự: `Lương cơ bản + Lợi tức + Thưởng Chuỗi Thắng`):
  1. **Lương cơ bản (`round_reward` / `boss_reward`)**:
     - Trận thường (`X-1 .. X-4`): **`5 + int((Stage - 1) / 2)`** Vàng, trần **`9 Vàng`** `[Quyết định kỹ thuật]` (GĐ 1–2: `5G`, GĐ 3–4: `6G`, GĐ 5–6: `7G`...).
     - Trận Boss (`X-5`): **`10 + Stage * 2`** Vàng `[Quyết định kỹ thuật]`.
  2. **Lợi tức (`compute_interest`)**:
     - Tính trên số Vàng đang giữ **tại khoảnh khắc kết thúc trận** (trước khi mở Shop): cứ mỗi **`10 Vàng`** nhận **`+1 Vàng`** tiền lãi.
     - Trần mặc định: **`50 Vàng` (`+5 Vàng/trận`)**.
     - Lõi *Vua Lãi Suất*: nâng trần lên **`100 Vàng` (`+10 Vàng/trận`)**. Lõi *Đòn Bẩy Tiền Nóng*: khóa lãi ở `0G`.
  3. **Chuỗi Thắng Nhanh (`win_streak`)**:
     - Thắng trận (bao gồm cả trận Boss `X-5`) khi **chưa vượt mốc giờ Cường Hóa Quái (`overtime_tier == 0`)**: tăng `win_streak += 1`.
     - Thắng trận nhưng **đã bị Cường Hóa Quái (`overtime_tier >= 1`)**: `win_streak` bị đặt lại về **`0`** và nhận `0G` thưởng chuỗi trận đó.
     - Bảng thưởng Vàng theo `win_streak` (tính theo giá trị `win_streak` **sau khi vừa cộng**): `[Quyết định kỹ thuật]`
       - `0 – 1` trận: **`+0 Vàng`**
       - `2 – 3` trận: **`+1 Vàng`**
       - `4 – 5` trận: **`+2 Vàng`**
       - `6+` trận: **`+3 Vàng`**

### 4.2 Cấp Độ Cửa Hàng (`Lv 1 → 6`) & Tỉ Lệ Phẩm Chất
- Sau mỗi trận thường tự động nhận **`+2 EXP`**, sau Boss nhận **`+4 EXP`**.
- Nút **Mua EXP** (`[F]`): tốn **`4 Vàng` → `+4 EXP`** (với Lõi *Học Giả Đột Phá*: **`2 Vàng` → `+4 EXP`**).
- Bảng EXP kéo giãn hơn ở cấp 4–6 `[Quyết định kỹ thuật]` để tạo bài toán chiến thuật thật sự giữa **Roll sớm ở Lv 2–3 lấy đồ 2★/3★ giữ chuỗi thắng** vs **Nhịn roll, giữ 50G mua EXP lên Lv 5–6 săn đồ Tím/Vàng**:

| Cấp Shop | EXP lên cấp kế | Thường (Trắng - `3G`) | Hiếm (Xanh - `5G`) | Sử Thi (Tím - `8G`) | Huyền Thoại (Vàng - `12G`) |
|---|---|---|---|---|---|
| **Lv 1** | `4 EXP` | `80%` | `20%` | `0%` | `0%` |
| **Lv 2** | `8 EXP` | `60%` | `35%` | `5%` | `0%` |
| **Lv 3** | `16 EXP` | `42%` | `40%` | `16%` | `2%` |
| **Lv 4** | `28 EXP` | `25%` | `40%` | `27%` | `8%` |
| **Lv 5** | `44 EXP` | `15%` | `30%` | `37%` | `18%` |
| **Lv 6 (Max)** | `—` | `8%` | `22%` | `40%` | `30%` |

### 4.3 Khóa Riêng Từng Ô Hàng Hóa (`Per-Slot Lock`)
- Thay cho nút "Khóa toàn bộ Shop" cũ, mỗi trong 5 ô hàng hóa (`locked_shop_offers[0..4]`) mang thêm thuộc tính **`"locked": bool`** (mặc định `false`).
- Người chơi có thể bấm biểu tượng **🔒 / 🔓** trên từng thẻ hàng hóa để **khóa hoặc mở khóa riêng món đó**:
  - Khi bấm **Làm mới (`2G` hoặc token miễn phí)** HOẶC khi **qua trận mới Shop tự làm mới**: mọi ô có `locked == true` và `sold == false` được **giữ nguyên tại đúng vị trí đó**; chỉ các ô chưa khóa (hoặc đã mua `sold == true`) được roll món mới.
  - Khi người chơi mua một ô đang khóa (`buy_offer(i)`), trạng thái ô chuyển thành `sold = true, locked = false`.
  - Ô đã mua (`sold == true`) ẩn nút 🔒 và không thể khóa lại.
- **Báo hiệu Gộp Sao trực quan**: Khi một ô Trang bị trong Shop trùng `id` với ít nhất 1 bản `1★` (hoặc đủ giúp gộp dây chuyền lên `2★`/`3★`) mà người chơi đang sở hữu trong Vũ khí / Echo / Kho Dự Bị, thẻ đó hiển thị **viền vàng phát sáng + huy hiệu `✦ CÓ SẴN ×N` (`GỘP 2★!` / `GỘP 3★!` nếu đang có 2 bản)** giống cơ chế sáng viền của TFT & Chiến Tranh Tiền Tệ.

### 4.4 Giới Hạn Hồi Máu & Cơ Chế Cường Hóa Quái Kiểu La Hoàn (Áp Dụng Cả Boss)
- **Không tự hồi máu miễn phí giữa các trận**:
  - Sau mỗi trận thường (`X-1 .. X-4`): chỉ rơi **1 Cục Hồi Máu hồi `10% Max HP`** (`HEAL_ORB_ROUND = 0.10`).
  - Sau mỗi trận Boss (`X-5`): chỉ rơi **1 Cục Hồi Máu hồi `25% Max HP`** (`HEAL_ORB_BOSS = 0.25`) `[Quyết định kỹ thuật]`.
  - Lõi *Sinh Lực Dồi Dào* nhân đôi lượng hồi thành `20%` / `50%` và cộng thêm `+5 Max HP` mỗi lần nhặt.
- **Cơ chế Cường Hóa Quái theo Thời Gian (Overtime / Enrage kiểu La Hoàn)**:
  - Trận đấu **không giới hạn cứng thời gian thua**, nhưng mỗi trận có một mốc thời gian chuẩn `par_time`:
    - Trận `X-1, X-2`: **`45.0 s`** `[Quyết định kỹ thuật]`
    - Trận `X-3, X-4`: **`55.0 s`** `[Quyết định kỹ thuật]`
    - Trận Boss `X-5`: **`90.0 s`** `[Quyết định kỹ thuật]`
  - Khi thời gian chiến đấu `elapsed > par_time`:
    - `overtime_tier = 1 + int(floor((elapsed - par_time) / 15.0))` (bước tăng mỗi **`15.0 s`** `[Quyết định kỹ thuật]`: giây 45→60 là Bậc 1, 60→75 là Bậc 2, 75→90 là Bậc 3...).
    - Mọi quái đang sống trên sân, quái mới spawn ra tiếp theo, và Boss (`ElderrootBoss`, `SandstoneGolemBoss`, `PharaohKhafraBoss`) đều được cập nhật hệ số tức thì theo `overtime_tier` dựa trên **chỉ số nền đã scale theo Stage** (`endless_base_scaled`):
      - **Sát thương**: nhân thêm `1.0 + 0.25 * overtime_tier` (`+25%` ST / bậc). Riêng chiêu `s2_supernova` của `PharaohKhafraBoss` trong Endless giữ cố định mức `85% Max HP` (không nhân thêm để tránh biến thành 1-hit kill không thể đỡ bằng Giáp Ảo), còn mọi đòn đánh thường & chiêu khác của cả 3 Boss (bao gồm `stomp_damage` của `ElderrootBoss`) đều scale đầy đủ theo Stage và `overtime_tier` `[Quyết định kỹ thuật]`.
      - **Nhịp tấn công & Tốc chạy (`overtime_cadence_mult`)**: nhân `move_speed` (và `charge_speed` của Golem, `enrage_speed` của Elderroot) với `m = min(1.0 + 0.12 * overtime_tier, 1.60)` (`+12%` / bậc, trần `+60%`), đồng thời **chia `recover_time` và các `attack_cooldown` / `leap_cooldown` / `root_cooldown` / `stomp_cooldown` / `seed_interval` cho `m`** — **không** rút ngắn thời gian gồng báo đòn (`windup_time`, `claw_windup`, `s2_supernova_charge_time`...) để người chơi vẫn đọc được đòn và né bằng kỹ năng thay vì bị đánh bất ngờ; đối với Boss đổi pha giữa trận (`SandstoneGolemBoss` / `PharaohMummyBoss`), `EndlessBossBridge` lưu hệ số `overtime_speed_mult` để giữ nguyên nhịp cường hóa sau khi chuyển pha `[Quyết định kỹ thuật]`.
    - **Phản hồi thị giác**: HUD chuyển đồng hồ sang trạng thái báo động đỏ cam; quái/Boss trên sân hiện viền sáng đỏ (`enemy_tint` / overlay nhẹ) kèm thông báo banner ngắn `"Quái Cường Hóa Bậc X! (+Y% ST)"`.
    - **Hệ quả kinh tế**: Để trận bước vào `overtime_tier >= 1` đồng nghĩa đánh quá chậm → làm mất `win_streak` về `0` và tăng mạnh nguy cơ mất máu / phải trả tiền hồi sinh. Điều này trừng phạt trực tiếp lối chơi "tham ôm 50G không chịu mua đồ sớm".

### 4.5 Hồi Sinh Bằng Vàng (`5 → 20 → 40 → 80...` & Hồi `50% Max HP`)
- Công thức giá hồi sinh lần thứ `n + 1` (`n = revives_used` bắt đầu từ `0`):
  - `n = 0`: **`5 Vàng`**
  - `n = 1`: **`20 Vàng`**
  - `n = 2`: **`40 Vàng`**
  - `n = 3`: **`80 Vàng`**
  - `n >= 4`: **`80 * int(pow(2, n - 3))`** (`160 → 320 → ...`) `[Quyết định kỹ thuật]`
  - Lõi *Bảo Hiểm Sinh Mệnh*: lần đầu (`n == 0`) vẫn **`0 Vàng`**; từ `n >= 1` giảm **`35%`** giá (`roundi(base * 0.65)`).
- Khi người chơi chọn **Hồi sinh**:
  - Trừ vàng, tăng `revives_used += 1`.
  - Hồi máu Foxy lên đúng **`ceili(max_hp * 0.50)`** (**`50% Max HP`** thay vì `100%` như bản cũ).
  - Kích hoạt **`3.0 s` bất tử** + xung đẩy lùi quái bán kính `5 m`.
  - Giữ nguyên tiến trình trận / máu Boss hiện tại **và tiếp tục đồng hồ trận đấu hiện tại** (không reset `overtime_tier` để không lạm dụng tự sát xóa Cường Hóa).

---

## 5. Hệ Thống Vũ Khí, 20 Trang Bị Gắn Tag & Thanh Thiên Phú

### 5.1 Quy tắc Ô Trang Bị Vũ Khí (`4 × 3 = 12` ô) & Hệ thống Tag
- Giữ nguyên **4 Vũ khí** (`Sword`, `Fan`, `Gun`, `Hammer`), mỗi vũ khí có **Thanh Thiên Phú `0 → 5`** và **3 ô Trang bị riêng** (`weapon_items[weapon]`, tổng tối đa **12 trang bị**).
- Các ô trên vũ khí nào kích hoạt **100%** khi Foxy đang cầm vũ khí đó (hoặc truyền thêm `30%` chỉ số nền từ 3 vũ khí đang cất nếu có Lõi *Vũ Khí Toàn Năng*).
- **Hệ thống Tag trên `EndlessItemDef`** (`@export var tags: Array[String] = ["universal"]`):
  - 5 loại Tag: **`"universal"` (Đa dụng)**, **`"sword"` (Kiếm)**, **`"fan"` (Quạt)**, **`"gun"` (Súng)**, **`"hammer"` (Búa)**.
  - **Lắp tùy biến tự do**: Người chơi được phép kéo/bấm lắp **bất kỳ món đồ nào vào bất kỳ vũ khí nào** (kể cả lắp đồ Tag `Súng` lên `Kiếm` để tận dụng chỉ số nền `base_stats` hoặc chờ lúc cần chuyển sang Súng), và tháo lắp/đổi chỗ hoàn toàn miễn phí giữa 4 Vũ khí, 1 ô Echo Chính và Kho Dự Bị `10` ô.
  - **Cơ chế kích hoạt theo Tag**:
    - `base_stats` (`ATK%`, `Max HP`, `ATK Spd%`, `Crit Rate`, `Crit DMG`, `Move Spd%`...): luôn áp dụng 100% khi cầm vũ khí gắn món đó (hoặc trên Echo theo quy tắc Echo).
    - `effect_id` (nội tại đặc biệt của món đồ):
      - Món có Tag `"universal"` kích hoạt nội tại trên **mọi vũ khí** (và trên Echo).
      - Món chuyên biệt theo vũ khí (Tag `"sword"`, `"fan"`, `"gun"`, `"hammer"`): **chỉ kích hoạt nội tại khi được lắp đúng vào vũ khí trùng Tag** (nếu lắp lệch vũ khí hoặc lắp lên Echo thì chỉ lấy `base_stats`; UI ghi rõ cảnh báo màu cam `"Chỉ kích hoạt nội tại khi lắp cho <Tên Vũ Khí>"` khi lắp lệch). `[Quyết định kỹ thuật]`
  - **Phân bổ roll trong Shop**:
    - Tỉ lệ loại mặt hàng mỗi ô Shop: **`50% Trang bị`** / **`30% Thẻ Chỉ số`** / **`20% Thiên Phú Vũ khí`** `[Quyết định kỹ thuật]` (tăng từ 40% lên 50% Trang bị để dễ xoay 12 ô đồ + Echo hơn).
    - Khi roll một Trang bị ở phẩm chất `rarity`: ưu tiên lọc các món có Tag `"universal"` **hoặc** có ít nhất 1 Tag trùng với vũ khí đã mở khóa trong `unlocked_weapons` (chống tình huống GĐ 1 mới cầm mỗi Kiếm mà Shop toàn ra đồ trấn Súng/Búa; nếu phẩm chất đó chưa có món khớp thì mới fallback sang toàn bộ phẩm chất đó).

### 5.2 Danh Sách Đầy Đủ 20 Trang Bị Hoàn Chỉnh (`1★ = 1.0x`, `2★ = 1.8x`, `3★ = 3.0x`)

*(12 món cũ bổ sung Tag + 8 món mới chuyên biệt cho 4 vũ khí; proc `% ATK` tính theo `Base Proc ATK = 10.0 * atk_mult`).*

| # | Phẩm chất (Giá) | ID & Tên Trang Bị | Tag | Chỉ số nền (`1★`) | Hiệu ứng chiến đấu (`1★` → `3★` theo hệ số sao) |
|---|---|---|---|---|---|
| 1 | **Trắng (`3G`)** | `badge_endurance` — **Huy Hiệu Bền Bỉ** | `Đa dụng` | `+20 Max HP` | Giảm `6%` sát thương nhận vào (`3★`: `18%`) |
| 2 | **Trắng (`3G`)** | `whetstone` — **Đá Mài Sắc Bén** | `Đa dụng` | `+10% ATK` | Đòn đánh thường gây thêm `4` ST chuẩn (`3★`: `12`) |
| 3 | **Trắng (`3G`)** | `swift_feather` — **Lông Vũ Nhanh Nhẹn** | `Đa dụng` | `+8% ATK Spd`, `+6% Move Spd` | Sau khi Dash nhận `+12%` Tốc đánh trong `2.5s` (`3★`: `+36%`) |
| 4 | **Trắng (`3G`)** | `sword_tassel` — **Tua Kiếm Khí** *(Mới)* | `Kiếm` | `+6% ATK`, `+6% ATK Spd` | Khi lắp cho **Kiếm**: Đòn kết thúc combo (nhát 3) gây thêm `+25%` ST và hồi `+1` Nội tại (`3★`: `+75%`, `+3` Nội tại) |
| 5 | **Trắng (`3G`)** | `gun_powder_pouch` — **Bao Thuốc Súng** *(Mới)* | `Súng` | `+8% ATK`, `+4% Crit Rate` | Khi lắp cho **Súng**: Tăng `+4` đạn tối đa (`3★`: `+12`) và đạn cuối băng gây `+45%` ST (`3★`: `+135%`) |
| 6 | **Xanh (`5G`)** | `vampiric_blade` — **Kiếm Hấp Huyết** | `Đa dụng` | `+10% ATK` | Hồi `3%` sát thương gây ra thành HP, tối đa `8 HP/hit` (`3★`: `9%`, `24 HP/hit`) |
| 7 | **Xanh (`5G`)** | `lightning_gauntlet` — **Găng Tay Sét** | `Đa dụng` | `+8% ATK Spd`, `+6% Crit Rate` | Mỗi đòn đánh thường thứ 4 phóng tia sét lan 2 quái gây `45% Proc ATK` (`3★`: `135%`) |
| 8 | **Xanh (`5G`)** | `fire_ring` — **Nhẫn Lửa Cháy** | `Đa dụng` | `+12% ATK` | Đòn đánh thiêu đốt quái gây `20% Proc ATK/s` trong `3s` (`3★`: `60%/s`) |
| 9 | **Xanh (`5G`)** | `frost_shard` — **Mảnh Băng Giá** | `Đa dụng` | `+25 Max HP`, `+6% ATK` | Đòn đánh làm chậm quái `25%` trong `2s` (`3★`: `45%`) |
| 10 | **Xanh (`5G`)** | `fan_gale_charm` — **Bùa Gió Cuộn** *(Mới)* | `Quạt` | `+8% Move Spd`, `+10% ATK` | Khi lắp cho **Quạt**: Mọi sóng gió và Lốc Xoáy gây thêm `+18%` lực đẩy lùi và để lại vết gió cắt gây `25% Proc ATK` (`3★`: `75%`) |
| 11 | **Xanh (`5G`)** | `hammer_heavy_core` — **Lõi Sắt Nặng** *(Mới)* | `Búa` | `+30 Max HP`, `+12% ATK` | Khi lắp cho **Búa**: Đòn đánh làm tăng `+20%` thời gian làm chậm của Búa và gây thêm `15%` ST lên quái đang bị chậm/choáng (`3★`: `+45%` ST) |
| 12 | **Tím (`8G`)** | `armor_breaker` — **Ấn Ký Phá Giáp** | `Đa dụng` | `+18% ATK` | Bỏ qua `35%` kháng giáp (`3★`: `70%`) & `+20%` ST lên Tinh anh/Boss (`3★`: `+60%`) |
| 13 | **Tím (`8G`)** | `storm_eye` — **Mắt Bão Chí Mạng** | `Đa dụng` | `+12% Crit Rate`, `+25% Crit DMG` | Đòn Chí mạng tạo vụ nổ gió bán kính `2.5m` gây `35% Proc ATK` (`3★`: `105%`) |
| 14 | **Tím (`8G`)** | `energy_core` — **Lõi Nạp Năng Lượng** | `Đa dụng` | `+12% ATK Spd` | Giảm `2` Nội tại tiêu thụ của `Skill E` & `Hold` (`2★`: `3`, `3★`: `4`, tối thiểu `1`) |
| 15 | **Tím (`8G`)** | `sword_echo_crest` — **Kiếm Ấn Liên Hoàn** *(Mới)* | `Kiếm` | `+14% ATK`, `+10% ATK Spd` | Khi lắp cho **Kiếm**: Đòn `Dash Attack` và `Skill E` Bão Kiếm có `35%` cơ hội tạo thêm 1 kiếm ảnh chém bồi gây `50% Proc ATK` (`3★`: `100%` kích hoạt, `90% Proc ATK`) |
| 16 | **Tím (`8G`)** | `fan_cyclone_jade` — **Ngọc Bội Lốc Xoáy** *(Mới)* | `Quạt` | `+14% ATK`, `+10% Crit Rate` | Khi lắp cho **Quạt**: Khi dùng `Skill E` hoặc `Hold`, hút quái mạnh hơn `+30%` và mỗi `1s` trong lốc xoáy hồi cho Foxy `1.5% Max HP` (`3★`: `4.5% Max HP/s`) |
| 17 | **Tím (`8G`)** | `gun_ricochet_scope` — **Ống Ngắm Nảy Đạn** *(Mới)* | `Súng` | `+15% ATK Spd`, `+12% Crit Rate` | Khi lắp cho **Súng**: Đạn thường bắn trúng nảy sang `1` quái gần nhất trong `6m` gây `40%` sát thương đạn (`3★`: nảy `2` quái, `75%` ST) |
| 18 | **Tím (`8G`)** | `hammer_seismic_anvil` — **Đe Chấn Địa** *(Mới)* | `Búa` | `+45 Max HP`, `+16% ATK` | Khi lắp cho **Búa**: Đòn `Hold` nhảy đập và `Skill E` tạo thêm vòng dư chấn thứ hai sau `0.5s` gây `60% Proc ATK` (`3★`: `180% Proc ATK`) |
| 19 | **Vàng (`12G`)** | `eternal_crown` — **Vương Miện Vĩnh Cửu** | `Đa dụng` | `+25% ATK`, `+40 Max HP` | Gây thêm `10%` máu đã mất của quái (có trần `3×/5.4×/9× Proc ATK` với Tinh anh/Boss; `3★`: `20%`) |
| 20 | **Vàng (`12G`)** | `phoenix_heart` — **Tim Phượng Hoàng** | `Đa dụng` | `+55 Max HP` | Chặn đòn chí tử 1 lần/trận, hồi `35% Max HP` (`3★`: `70%`) + nổ đẩy lùi quái `4m` |

### 5.3 Thanh Thiên Phú Vũ Khí (`0 → 5`) & Quy chuẩn Sát thương / Ultimate
- Giữ nguyên bảng Thiên Phú 5 mốc (`4 / 6 / 8 / 10 / 14 Vàng`) cho cả 4 vũ khí (`Sword`, `Fan`, `Gun`, `Hammer`) và cơ chế Thanh Nộ Ultimate `0..100` (bỏ cutscene video `9.5s` trong Endless) như đặc tả gốc.
- Lưu ý đồng bộ tham số `Base Proc ATK = 10.0 * atk_mult` cho mọi hiệu ứng `% Proc ATK` của Trang bị, Lõi và Echo để cầm Búa (sát thương gốc mỗi cú đập lớn hơn Kiếm/Súng) không làm vỡ cân bằng proc.

---

## 6. Hệ Thống Lõi (GĐ 1–3) & Hệ Thống 6 Echo Linh Ảnh (GĐ 4–6)

### 6.1 Bể Lõi Nâng Cấp (Xuất hiện ở GĐ 1, 2, 3 — Tổng 16 Lõi)
Mỗi Lõi có thuộc tính `biome_frame` để màn hình Chọn Lõi tự động bọc đúng **Khung Viền Thiên Nhiên** tương ứng với bản chất của Lõi đó (4 Lõi triệu hồi Echo cũ được tách ra thành Hệ thống Echo ở Mục 6.2; các Lõi Vô Tận cũ không cần nữa vì việc chọn Lõi kết thúc sau GĐ 3 và chọn Echo kết thúc sau GĐ 6):

| Khung Viền Thiên Nhiên (`biome_frame`) | Bản chất nhóm | ID & Tên Lõi | Hiệu ứng cơ chế |
|---|---|---|---|
| **Rừng & Đầm Lầy** (`forest_swamp`) | Sinh mệnh · Hồi phục · Bền bỉ · Khống chế | `abundant_vitality` — **Sinh Lực Dồi Dào** | Cục Hồi Máu sau trận hồi gấp đôi (`10% → 20%`, Boss `25% → 50%`) và tăng vĩnh viễn `+5 Max HP` mỗi lần nhặt. |
| **Rừng & Đầm Lầy** (`forest_swamp`) | Sinh mệnh · Thể lực | `enduring_gladiator` — **Đấu Sĩ Bền Bỉ** | Thể lực tối đa `+30`, hồi Thể lực `+40%`, và `Dash Attack` gây `+35%` sát thương. |
| **Rừng & Đầm Lầy** (`forest_swamp`) | Sinh tồn · Bảo hộ | `life_insurance` — **Bảo Hiểm Sinh Mệnh** | Lần Hồi sinh bằng Vàng đầu tiên miễn phí (`0G`); các lần sau giảm `35%` giá vàng. |
| **Rừng & Đầm Lầy** (`forest_swamp`) | Nội tại · Hồi năng lượng | `endless_passive` — **Bất Tận Nội Tại** | Nội tại tối đa tăng `20 → 30` và tự hồi thụ động `1 Nội tại / 1.5s` trong combat. |
| **Rừng & Đầm Lầy** (`forest_swamp`) | Phòng thủ · Phản đòn *(Mới)* | `root_aegis` — **Giáp Rễ Cổ Thụ** | Nhận `+45 Max HP`, giảm `10%` sát thương nhận vào; khi bị đánh mất máu tỏa vòng gai làm chậm quái `30%` trong `2s` quanh `3.5m`. |
| **Đá Cát Sa Mạc** (`desert`) | Kinh tế · Lợi tức | `interest_king` — **Vua Lãi Suất** | Trần lợi tức tăng từ `50G (+5)` lên **`100G (+10)`**. Nhận ngay `8 Vàng`. |
| **Đá Cát Sa Mạc** (`desert`) | Kinh tế · Tiền nóng | `hot_money` — **Đòn Bẩy Tiền Nóng** | Nhận ngay **`26 Vàng`**, nhưng lợi tức mỗi trận bị khóa ở `0` trong phần còn lại của run. |
| **Đá Cát Sa Mạc** (`desert`) | Kinh tế · EXP | `scholar` — **Học Giả Đột Phá** | Chi phí Mua EXP giảm từ `4 Vàng` xuống **`2 Vàng`** (vẫn nhận `+4 EXP`). |
| **Đá Cát Sa Mạc** (`desert`) | Kinh tế · Reroll | `vip_customer` — **Khách Hàng VIP** | Mỗi lần mở Shop sau trận nhận **`2` lượt Làm mới miễn phí** (cộng dồn nếu không dùng). |
| **Đá Cát Sa Mạc** (`desert`) | Kinh tế → Sát thương | `greedy_treasure` — **Kho Báu Tham Lam** | Foxy nhận thêm **`+1% ATK`** cho mỗi **`5 Vàng`** đang giữ (tối đa `+60%`). |
| **Đá Cát Sa Mạc** (`desert`) | Kinh tế · Tiêu vàng | `midas_ascension` — **Hóa Thần Kim Tiền** | Cứ mỗi `25 Vàng` tiêu trong Shop (tính từ khi nhận Lõi): tăng vĩnh viễn **`+5% ATK`** và **`+12 Max HP`**. |
| **Nham Thạch Dung Nham** (`lava`) | Sát thương · Lướt | `thunder_step` — **Bước Nhảy Lôi Điện** | Khi Dash qua hoặc gần quái (`3m`), giáng tia sét gây `60% Proc ATK` và hồi `+1 Nội tại`. |
| **Nham Thạch Dung Nham** (`lava`) | Sát thương · Điên cuồng | `berserker` — **Cuồng Chiến Sĩ** | Cứ mỗi `10% HP` đã mất, Foxy nhận `+7% ATK` và `+1.5%` Hút máu. |
| **Nham Thạch Dung Nham** (`lava`) | Sát thương · Đổi vũ khí | `weapon_master` — **Bậc Thầy Chuyển Vũ Khí** | Đổi sang vũ khí khác trong combat kích hoạt xung năng lượng & `+30% ATK` trong `3.5s` (hồi `6s`). |
| **Nham Thạch Dung Nham** (`lava`) | Sát thương · Chí mạng | `chain_crit` — **Bạo Kích Dây Chuyền** | Đòn chí mạng hồi thêm `1 Nội tại` và giảm `0.2s` trễ hồi Thể lực. |
| **Nham Thạch Dung Nham** (`lava`) | Sát thương · Trang bị | `omni_weapon` — **Vũ Khí Toàn Năng** | Trang bị lắp trên 3 vũ khí không cầm vẫn truyền `30%` chỉ số nền sang cho Foxy mọi lúc. |

*(Ghi chú: 16 Lõi — 5 Rừng/Đầm Lầy + 6 Sa Mạc + 5 Dung Nham — hoàn toàn đủ cho 3 vòng chọn đầu GĐ 1–3 kể cả khi người chơi bấm Đổi Lại cả 3 ô ở mọi vòng).*

### 6.2 Hệ Thống 6 Echo Linh Ảnh (Mở ở GĐ 4, 5, 6 — Khung Cổ Thụ Ánh Trăng `moon_spirit`)
- **Nguyên tắc trang bị & xuất chiến**:
  - Người chơi tích lũy tối đa **3 Echo** qua GĐ 4, 5, 6.
  - **Ô Echo Chính (1 ô)**: Echo được gắn vào ô này sẽ **triệu hồi mô hình 3D Hologram** (`EndlessEcho`, scale `0.78×`, nổi `+0.35m` sau vai Foxy, bất tử và không có va chạm) bay cạnh Foxy trong trận. **Echo Chính không tự động đánh thường định kỳ** như bản cũ; nó chỉ thi triển **Kĩ năng Chủ động `[Q]`** khi người chơi bấm phím `Q` (CD `8s–12s`), **đồng thời không kích hoạt Kĩ năng Bị động hay dòng chỉ số Bị động của chính nó** (nhường vai trò Bị động cho tối đa 2 Echo Dự Bị). Ngoài ra ô này mang theo **1 ô Trang bị riêng (`echo_item`)**. `[Quyết định kỹ thuật]`
  - **Ô Echo Dự Bị (tối đa 2 ô)**: Các Echo đã mở còn lại tự động nằm ở 2 ô Dự Bị. Echo Dự Bị **không** xuất hiện mô hình 3D trên sân nhưng liên tục chạy **Kĩ năng Bị động** và cộng dòng chỉ số Bị động bổ trợ cho Foxy trong trận (hồi chiêu dài hơn kỹ năng Chủ động).
  - **Đổi vai trò linh hoạt**: Trong Cửa hàng giữa các trận, người chơi bấm vào bất kỳ Echo Dự Bị nào để **Hoán đổi lên làm Echo Chính** ngay lập tức (ô Trang bị `echo_item` gắn cố định với vị trí Echo Chính nên giữ nguyên đồ; Echo cũ bị đẩy xuống Dự Bị sẽ bật Kĩ năng Bị động của nó).
- **Cách kích hoạt phím `Q` trong trận (`Foxy3D` + `EndlessCombatModifier`)**:
  - Trong `project.godot`, phím `Q` đang gán cho action `time_switch`. Do cả `endless_arena.tscn`, `forest_boss.tscn` và `pyramid_boss_room.tscn` đều không sử dụng `DayNightCycle` / `DayNightZone`, khi `EndlessRunManager.is_active == true`, `EndlessCombatModifier` bắt phím `Q` (`KEY_Q` / `time_switch`) trong `_unhandled_input` để gọi `echo_squad.trigger_active_skill()`, đồng thời đánh dấu `set_input_as_handled()`.
  - Kĩ năng Chủ động của Echo Chính **tốn `0` Nội tại**, chỉ phụ thuộc vào **hồi chiêu (Cooldown)** riêng (`8s – 12s`) và không khóa động tác đánh/lướt của Foxy (`Foxy3D` vẫn điều khiển mượt lúc `Q` kích hoạt).
- **Áp dụng `echo_item` (1 ô Trang bị của Echo Chính)**:
  - Đồ công kích (`ATK%`, `Crit Rate`, `Crit DMG`, `ATK Spd%`, hiệu ứng on-hit `Nhẫn Lửa`, `Mảnh Băng`, `Ấn Ký Phá Giáp`, `Mắt Bão`, `Vương Miện`) áp dụng trực tiếp lên **Kĩ năng Chủ động `[Q]` của Echo Chính**; `ATK Spd%` trên `echo_item` giúp **giảm hồi chiêu `[Q]`** theo công thức `cd / (1.0 + atk_speed_pct * 0.5)`. Riêng 2 món vốn ghi điều kiện "đòn đánh thường" (`whetstone` Đá Mài Sắc Bén và `lightning_gauntlet` Găng Tay Sét): khi lắp lên `echo_item`, `whetstone` cộng thêm ST chuẩn vào từng hit của `[Q]`, còn `lightning_gauntlet` kích hoạt thẳng tia sét lan `2` quái mỗi lần tung `[Q]` trúng đích để không có trang bị Đa dụng nào bị vô dụng trên Echo `[Quyết định kỹ thuật]`.
  - Đồ phòng hộ / hồi phục (`badge_endurance`, `vampiric_blade`, `phoenix_heart`) truyền **`50%`** hiệu quả bảo hộ/hồi máu/Max HP sang cho Foxy (giữ như cơ chế đã có ở `EndlessCombatModifier`).
  - Đồ có Tag vũ khí (`sword`, `fan`, `gun`, `hammer`) khi lắp vào `echo_item` vẫn cộng `100%` `base_stats` cho `[Q]` của Echo Chính, nhưng không kích hoạt nội tại chuyên biệt vũ khí (theo đúng quy tắc Tag ở Mục 5.1).

#### Bảng 6 Echo Linh Ảnh (`data/endless/echoes/*.tres`)
| # | ID & Tên Echo | Màu Hologram | Kĩ năng Chủ động `[Q]` (Khi lắp Ô Chính) | Kĩ năng Bị động (Khi nằm Ô Dự Bị) |
|---|---|---|---|---|
| 1 | `echo_sword` — **Kiếm Ảnh** | Lam ngọc (`#40F2E6`) | *(CD `8.0s`)* Lướt chém **4 nhát kiếm khí** hình chữ thập quanh quái gần nhất (tầm `14m`), gây tổng **`220% Proc ATK`** & áp hiệu ứng on-hit của `echo_item`. | *(CD `3.5s`)* Khi Foxy đánh trúng bằng **Kiếm** (`Sword`), bồi thêm 1 nhát chém bóng gây **`65% Proc ATK`**. Ngoài ra tăng **`+6% Tốc đánh`**. |
| 2 | `echo_fan` — **Phong Ảnh** | Lục gió (`#73FF73`) | *(CD `9.0s`)* Phóng **cuồng phong xuyên thấu** dài `11m`, đẩy lùi mạnh mọi quái trên đường đi, gây **`180% Proc ATK`** và làm chậm `35%` trong `2.5s`. | *(CD `5.0s`)* Khi Foxy đánh trúng bằng **Quạt** (`Fan`), phát xung gió đẩy nhẹ quái quanh mục tiêu (`3m`) và gây **`55% Proc ATK`**. Ngoài ra tăng **`+6% Tốc chạy`**. |
| 3 | `echo_gun` — **Xạ Ảnh** | Xanh thiên thanh (`#58B8FF`) | *(CD `8.0s`)* Khai hỏa **5 tia đạn linh ảnh** liên hoàn nhắm vào quái nguy hiểm nhất (ưu tiên Tinh anh/Boss), gây tổng **`240% Proc ATK`**. | *(CD `2.8s`)* Khi Foxy bắn trúng bằng **Súng** (`Gun`), phóng thêm 1 viên đạn linh ảnh truy kích gây **`60% Proc ATK`**. Ngoài ra tăng **`+5% Tỉ lệ Chí mạng`**. |
| 4 | `echo_hammer` — **Nham Ảnh** | Cam hổ phách (`#FF9E3D`) | *(CD `11.0s`)* Phóng to búa linh thể nện xuống cụm quái gần nhất, nổ AoE bán kính `4m` gây **`250% Proc ATK`** và **Choáng `1.2s`**. | *(CD `6.0s`)* Khi Foxy đập trúng bằng **Búa** (`Hammer`), tạo dư chấn gây **`75% Proc ATK`** và **làm choáng nhẹ quái `0.15s`**. Ngoài ra tăng **`+10% Xuyên giáp`**. |
| 5 | `echo_guardian` — **Hộ Ảnh** | Vàng kim (`#FFD14D`) | *(CD `12.0s`)* Tạo cho Foxy lớp **Giáp Ảo bằng `25% Max HP`** (tồn tại `6s`) đồng thời phát xung chấn bán kính `4.5m` đẩy lùi quái và gây **`120% Proc ATK`**. | *(CD `12.0s`)* Tự động mỗi `12s` trong combat bọc cho Foxy lớp Giáp Ảo mỏng **`8% Max HP`** (`4s`). Ngoài ra giảm **`6%` sát thương nhận vào**. |
| 6 | `echo_striker` — **Lôi Ảnh** | Tím điện (`#C780FF`) | *(CD `9.0s`)* Gọi **cột thiên lôi AoE** (`3.5m`) tại cụm quái đông nhất gây **`210% Proc ATK`**, giật sét lan sang 3 quái khác mỗi tia `65% Proc ATK`. | *(CD `5.5s`)* Mỗi khi Foxy dùng **`Skill E` hoặc `Hold`** trúng đích, giáng 1 tia sét phụ **`75% Proc ATK`** và hồi **`+1 Nội tại`**. |

*(Lưu ý: Nếu người chơi đang lắp `echo_sword` làm Echo Dự Bị nhưng lại cầm Quạt đánh quái, Kĩ năng Bị động chém bóng của `echo_sword` vẫn chờ đúng lúc Foxy đổi sang Kiếm đánh trúng mới nổ — khuyến khích chiến thuật đổi vũ khí hợp với Echo Dự Bị, đồng thời vẫn nhận dòng chỉ số cộng thêm thường trực như `+6% Tốc đánh` / `+5% Chí mạng`).*

---

## 7. Đặc Tả Chi Tiết Bộ Giao Diện Mới (UI / UX Architecture)

### 7.1 Nguyên tắc Thị giác & Font chữ
- **Font Unicode tiếng Việt**: Dùng lại helper font Serif cổ điển / Sans-Serif sạch của `ui/inventory/inventory_slot.gd` (`Palatino Linotype` / `Georgia` / `Cambria` cho tiêu đề thẻ; `Segoe UI` / `Tahoma` cho số liệu rõ nét) — đảm bảo 100% không lỗi dấu tiếng Việt.
- **Responsive Viewport (`1152×648` → `1920×1080`)**: Toàn bộ màn hình UI sử dụng neo Anchor + container co giãn theo tỉ lệ màn hình (hoặc `scale` chuẩn trên khung tham chiếu `1280×720` / `1440×810` tương tự `InventoryUI._fit_book_to_viewport()` `[Quyết định kỹ thuật]`) để không bao giờ bị tràn khung ở màn nhỏ hay quá bé ở màn 1080p.
- **Ẩn tạm nhìn Sân đấu (`Peek Arena`)**: Cả màn Chọn Lõi/Echo lẫn màn Cửa hàng đều có nút **`👁 Soi Sân Đấu`** (hoặc bấm phím `Space` / `H` / `B` tùy màn) giúp thu gọn lớp phủ tối để kiểm tra vị trí Foxy, cục hồi máu hoặc các chỉ số trên sân rồi bấm lại để mở bảng.

### 7.2 Bố Cục Giao Diện Cửa Hàng & Trang Bị (`EndlessShopOverlay`)
Lấy cảm hứng trực tiếp từ **Thanh Shop neo đáy của TFT** kết hợp **Bảng Quản Lý Trang Bị & Echo ở nửa trên**:

```text
+---------------------------------------------------------------------------------------------------+
| [NỬA TRÊN — BẢNG NHÂN VẬT, TRANG BỊ & KHO DỰ BỊ]                      [👁 Ẩn Shop soi sân] [Đóng] |
| +----------------------------------------------------+ +----------------------------------------+ |
| | VŨ KHÍ & TRANG BỊ (4 × 3 ô)                        | | KHO DỰ BỊ (10 ô: 5 × 2)                | |
| | [✋] Kiếm   · TP ●●●○○ | [Đá Mài★★] [Tua Kiếm] [+] | | [1] [2] [3] [4] [5]                    | |
| | [  ] Quạt   · TP ●○○○○ | [Bùa Gió]  [+]       [+] | | [6] [7] [8] [9] [10]                   | |
| | [  ] Súng   · TP ○○○○○ | [+]        [+]       [+] | +----------------------------------------+ |
| | [  ] Búa    · TP ○○○○○ | [+]        [+]       [+] | | CHI TIẾT MÓN ĐANG CHỌN / BÁN (+XG)     | |
| +----------------------------------------------------+ |  Tên · Tag · Mô tả chỉ số & hiệu ứng   | |
| | ĐỘI HÌNH ECHO (Mở từ GĐ 4–6)                       | |  [Bán (+4G)]                           | |
| | [Q CHÍNH] Kiếm Ảnh   | Đồ Echo: [Tim Phượng Hoàng★] | +----------------------------------------+ |
| | [DỰ BỊ 1] Phong Ảnh  | [Đổi lên Chính]             | | CHỈ SỐ FOXY & 3 LÕI ĐÃ CHỌN            | |
| | [DỰ BỊ 2] Nham Ảnh   | [Đổi lên Chính]             | | HP · ATK% · Spd · Crit · [Lõi1][Lõi2][Lõi3] |
+---------------------------------------------------------------------------------------------------+
| [DẢI THÔNG TIN TRÊN DOCK]                                                                         |
| Lv.3 [████░░ 6/16] · ⚪42% 🟢40% 🟣16% 🟡2%   |  🪙 28G  ●●●●○ (+2 Lãi)  🔥 ×3 (+1G)  | GĐ 2 · Trận 2/5 |
+---------------------------------------------------------------------------------------------------+
| [Mua EXP] | +-------------+ +-------------+ +-------------+ +-------------+ +-------------+ | [Làm] |
|  4G → +4  | | [🔒]        | | [🔒]        | | [🔓]        | | [🔓]        | | [🔓]        | |  Mới  |
|   [F]     | |  Icon Vẽ    | |  Icon Vẽ    | |  Icon Vẽ    | |  Icon Vẽ    | |  Icon Vẽ    | |  2G   |
|           | |  Tên Món    | |  Thẻ Chỉ Số | |  Thiên Phú  | |  Tên Món    | |  Tên Món    | |  [D]  |
|           | |  [Tag]  3G  | |  [Chỉ số]5G | |  Kiếm  6G   | |  [Súng] 8G  | |  [Búa]  5G  | |-------|
|           | | (Sáng nếu   | |             | |             | |             | |             | | CHIẾN |
|           | | sắp gộp ★!) | |             | |             | |             | |             | |  TRẬN |
+---------------------------------------------------------------------------------------------------+
```

- **Chi tiết tương tác trên `EndlessShopOverlay`**:
  1. **Dải thông tin trên Dock**:
     - Trái: `Shop Lv.X`, thanh tiến độ EXP (`current/need`), và 4 pill tỉ lệ `%` có màu đúng phẩm chất (`Trắng / Xanh / Tím / Vàng`).
     - Giữa: Số Vàng hiện tại + **5 chấm ngọc Mốc Lãi (`10..50G`)** sáng lên từng viên giống các trụ tích lãi trên bàn cờ TFT + nhãn `(+X Lãi)` + huy hiệu `🔥 ×N (+YG)` Chuỗi thắng. Rê chuột vào hiện tooltip giải thích thu nhập trận kế tiếp.
     - Phải: `Giai đoạn X – Trận Y / 5` (khi `Y == 5`, đổi chữ sang màu vàng hổ phách `Boss: <Tên Boss>` để nhắc chuẩn bị).
  2. **5 Thẻ Hàng Hóa ở Thân Dock**:
     - Khung viền đổi màu theo phẩm chất (`Trắng / Xanh / Tím / Vàng`); có **Icon vẽ riêng** cho từng nhóm (`Trang bị`, `Thẻ Chỉ số`, `Thiên Phú Vũ khí`), nhãn **Tag màu** (`Đa dụng`, `Kiếm`, `Quạt`, `Súng`, `Búa`), giá vàng và **nút Khóa riêng `🔒 / 🔓`** ở góc trên phải mỗi thẻ.
     - Khi thẻ Trang bị trùng với đồ đang có, viền thẻ sáng vàng và hiện nhãn `✦ SẮP GỘP 2★` / `✦ SẮP GỘP 3★`.
  3. **Bảng Vũ Khí & Echo**:
     - Mỗi hàng vũ khí có nút chọn cầm nhanh (`✋ Đang cầm`), **5 chấm Thiên Phú** (rê chuột xem mô tả 5 mốc), và **3 ô vuông Trang bị** (hiển thị icon, số sao `★`, viền phẩm chất; hiện dấu cảnh báo nhẹ nếu món lắp vào lệch Tag vũ khí).
     - Khay Echo hiện tối đa `1 Chính + 2 Dự Bị` (khi chưa tới GĐ 4 hiện chữ mờ `"Mở khóa Echo từ Giai đoạn 4–6"`). Ô Echo Chính hiển thị phím `[Q]` + 1 ô Trang bị Echo bên cạnh; 2 ô Dự Bị có nút bấm **Hoán đổi lên Chính**.
     - Thao tác lắp/tháo: Hỗ trợ **click chọn → click ô đích** (bấm ô trống để lắp, bấm ô đang lắp để tháo về Kho hoặc hoán đổi) **VÀ kéo thả (`drag & drop`)** trực tiếp giữa Kho Dự Bị, 12 ô Vũ khí và ô Đồ Echo `[Quyết định kỹ thuật]`.

### 7.3 Giao Diện Chọn Lõi / Chọn Echo / Chọn Vũ Khí (Khung Viền Thiên Nhiên Lồng Ghép)
Tham khảo trực tiếp ảnh mẫu do người dùng cung cấp:
- **Bộ tài nguyên Khung Viền Thiên Nhiên (`assets/ui/endless/frames/*.png`)**: Trong pha triển khai, kỹ sư tạo mới 5 texture khung viền nền trong suốt bằng công cụ sinh ảnh (`image-generator` / `generate_image`) và xử lý tách nền trong suốt (`alpha channel`), kích thước tham chiếu `512×768` px, có lỗ giữa tối sẫm bán trong suốt hoặc khoét aperture để lồng chữ & biểu tượng phát sáng; còn các biểu tượng vật phẩm/thẻ/Echo dùng helper vẽ `_draw()` vector tùy biến sắc nét trong `ui/endless/` `[Quyết định kỹ thuật]`:
  1. `frame_forest_swamp.png`: Rễ cây cổ thụ quấn dây leo, rêu xanh, nấm phát sáng xanh ngọc ở góc dưới — dùng cho **Lõi Sinh Mệnh / Phòng Thủ / Bền Bỉ** và Vũ khí **Súng** (vùng Đầm Lầy — hoặc tách thêm `frame_forest.png` cho Kiếm Rừng). `[Quyết định kỹ thuật]`: Sinh đủ **5 khung** (`frame_forest_swamp.png`, `frame_desert.png`, `frame_lava.png`, `frame_moon_spirit.png`, và `frame_forest_sword.png` cho Kiếm ở Chọn Vũ Khí để phân biệt với Đầm Lầy khi chọn đủ 4 vũ khí GĐ 1).
  2. `frame_desert.png`: Đá sa thạch chạm khắc cổ, cát vàng chảy tràn viền, xương rồng nhỏ — dùng cho **Lõi Kinh Tế / Vàng / Shop** và Vũ khí **Quạt**.
  3. `frame_lava.png`: Đá bazan đen nứt rực dung nham cam đỏ — dùng cho **Lõi Sát Thương / Chí Mạng / Đột Biến** và Vũ khí **Búa**.
  4. `frame_moon_spirit.png`: Cành cổ thụ ánh trăng bạc tím kết tinh đom đóm linh ảnh — dùng cho **Chọn Echo (GĐ 4–6)**.
- **Cấu trúc mỗi thẻ lựa chọn**:
  - Lớp nền: Texture khung viền thiên nhiên (hiệu ứng hover: nhấc thẻ lên `10px`, tăng nhẹ độ sáng viền).
  - Nửa trên: **Biểu tượng minh họa phát sáng vàng/màu hệ** (cho phép vẽ vector sắc nét hoặc icon riêng theo từng Lõi/Echo/Vũ khí).
  - Giữa: **Tên in hoa đậm** (font Serif) + dải phụ phân loại (`LÕI KINH TẾ`, `LINH ẢNH · KIẾM`, `VŨ KHÍ RỪNG RẬM`).
  - Nửa dưới: Mô tả súc tích. Riêng thẻ **Echo (GĐ 4–6)** chia rõ 2 khung nhỏ:
    - `[Q] Chủ động`: Mô tả chiêu chủ động + CD.
    - `[Dự bị] Bị động`: Mô tả chiêu bị động bổ trợ + chỉ số cộng thêm.
  - Chân thẻ (nằm ngoài khung thiên nhiên phía dưới): Nút chữ nhật viền đồng vàng **`🎲 ĐỔI LẠI (1/1)`** (bấm xong chuyển thành **`ĐÃ ĐỔI (0/1)`** vô hiệu hóa).
  - Đáy màn hình: Nút **`👁 Ẩn bảng / Soi sân & Đồ`** để thu gọn màn hình chọn tạm thời kiểm tra trang bị hoặc vàng trước khi chốt.

### 7.4 HUD Phụ Trong Trận Đấu (`EndlessHudOverlay`)
Gắn lên `CanvasLayer` riêng (layer dưới các Modal, trên `GameHud` gốc) trong suốt thời gian `COMBAT_WAVE` và `BOSS_COMBAT` (kể cả trên `forest_boss.tscn` và `pyramid_boss_room.tscn`):
- **Đỉnh giữa (dưới dải `Counter` của `GameHud`) — Thanh Đồng Hồ La Hoàn**:
  - Bình thường: Viền đá tối + chữ **`⏱ 00:42`** (đếm ngược tới mốc Cường Hóa `par_time`) + thanh tiến trình màu ngọc bích/vàng cạn dần. Khi còn `< 10s` nhấp nháy vàng cam.
  - Quá mốc giờ (`overtime_tier >= 1`): Thanh chuyển sang màu đỏ rực **`⚠ CƯỜNG HÓA BẬC X (+Y% ST QUÁI) · 00:12`** (đếm ngược 15s tới bậc tiếp theo).
- **Góc phải trên (neo bên trái `DayNightIndicator` của `GameHud`)**:
  - Giữ nguyên `GameHud` theo **ADR 0005** (không sửa `ui/hud/game_hud.gd` hay ẩn `DayNightIndicator`). `EndlessHudOverlay` đặt huy hiệu kinh tế nhỏ gọn **`🪙 28G (+2)  |  🔥 ×3`** ở góc phải trên, dịch sang trái khỏi vùng vòng tròn `DayNightIndicator` (`offset_right` trừ `~(day_night_margin + day_night_diameter + 16px)` theo tỉ lệ chiều cao viewport) để hiển thị sạch sẽ, không đè nhau ở cả `1152×648` và `1920×1080` `[Quyết định kỹ thuật]`.
- **Góc phải dưới — Cụm Kỹ Năng Echo**:
  - **1 Vòng tròn lớn `[Q]`** của **Echo Chính**: viền màu Echo, icon Echo ở tâm, lớp phủ quét góc (`TextureProgressBar` radial) khi đang hồi chiêu + số giây còn lại; nhấp nháy sáng khi sẵn sàng bấm `Q` (khi chưa tới GĐ 4 không hiện cụm này).
  - **2 Huy hiệu tròn nhỏ** xếp bên cạnh cho tối đa **2 Echo Dự Bị**: hiện vòng CD bị động và phát sáng một nhịp mỗi khi Kĩ năng Bị động tự động kích hoạt.

### 7.5 Hồi Sinh (`EndlessReviveModal`), Tổng Kết Run (`EndlessSummaryScreen`) & Menu Vào Endless (`EndlessEntryOverlay`)
- **`EndlessReviveModal`**: Khung đá/gỗ rừng viền vàng kim đồng bộ UI mới; hiển thị rõ giá hồi sinh nhảy bậc **`5 → 20 → 40 → 80G`**, dòng nhấn mạnh **`Hồi lại 50% Máu tối đa (đồng hồ trận vẫn tiếp tục)`**, số vàng đang có, và 2 nút `Hồi sinh` / `Kết thúc Run`.
- **`EndlessSummaryScreen`**: Bảng tổng kết dạng hồ sơ chiến tích: Giai đoạn/Trận cao nhất, số Boss hạ, **Chuỗi thắng dài nhất**, tổng Vàng; bên dưới hiển thị trực quan **4 hàng Vũ khí × 3 ô Trang bị**, **1 Echo Chính (kèm đồ) + 2 Echo Dự Bị**, và **3 Lõi đã chọn**.
- **`EndlessEntryOverlay`**: Giữ nguyên kiến trúc thụ động **ADR 0006** (`title_screen.gd` làm host), làm mới phong cách bảng gỗ cổ điển viền vàng kim đồng bộ với các màn Endless mới, bổ sung dòng Kỷ lục **`Chuỗi thắng dài nhất`**.

---

## 8. Lưu Trữ (`SaveManager`) & Kiểm Thử Tự Động

### 8.1 Cập nhật Schema Lưu (`SaveManager` section `"endless_run"` & `"endless_record"`)
- Nâng **`SAVE_VERSION = 2`** trong `EndlessRunManager`:
  - Thêm vào `"endless_run"`:
    - `win_streak: int`, `best_win_streak: int`
    - `unlocked_echoes: Array[String]`, `main_echo: String`, `sub_echoes: Array[String]`, `echo_item: Variant`
    - `locked_shop_offers`: mỗi phần tử chứa thêm `"locked": bool` (xóa bỏ `shop_locked: bool` toàn cục).
    - `state` enum/name: hỗ trợ thêm trạng thái `SELECT_ECHO` tách rõ khỏi `SELECT_AUGMENT` (tổng `INACTIVE, SELECT_WEAPON, SELECT_AUGMENT, SELECT_ECHO, SHOP, BOSS_COMBAT, COMBAT_WAVE, REVIVE_PROMPT, RUN_SUMMARY`).
  - Trong `from_save_dict(d)`: nếu `version != SAVE_VERSION` (ví dụ bản lưu cũ `version == 1`), trả về `false` an toàn để không nạp dữ liệu cũ không tương thích.
- Section `"endless_record"`: giữ tương thích ngược hoàn toàn các khóa cũ (`best_stage`, `best_round`, `total_bosses_defeated`, `total_runs`), bổ sung tùy chọn `best_win_streak: int` (mặc định `0`).

### 8.2 Chiến lược Kiểm thử Tự động (Headless Autotest ở Pha Thi công)
Khi triển khai xong, các bộ autotest hiện tại trong `tests/endless_*_autotest.gd` sẽ được cập nhật và mở rộng để chạy qua `godot --headless --fixed-fps 60 --path . --script ...`:
1. **`tests/endless_core_logic_autotest.gd`**: Kiểm tra lịch trình `GĐ 1–3` Chọn Lõi / `GĐ 4–6` Chọn Echo / `GĐ 7+` thẳng vào Shop; Đổi Lại `1/1` ở GĐ 6 không kẹt; `enemy_gold == 0`; Chuỗi thắng cộng Vàng khi `overtime_tier == 0` và reset về `0` khi `overtime_tier >= 1`; khóa từng ô Shop giữ đúng ô khi Reroll & qua trận; giá Hồi sinh `5 → 20 → 40 → 80G` và hồi `50%` máu; Save/Resume `SAVE_VERSION = 2`.
2. **`tests/endless_combat_modifier_autotest.gd`**: Kiểm tra đủ 20 Trang bị (gồm cả Tag khớp vũ khí vs lắp lệch vũ khí), 16 Lõi, 6 Echo (`1 Chính [Q]` + `2 Dự Bị` proc đúng điều kiện vũ khí & CD), và áp lực `overtime_tier` tăng sát thương/tốc độ quái.
3. **`tests/endless_wave_director_autotest.gd`**: Kiểm tra `par_time`, đếm `overtime_tier` theo bước `15s`, scale chỉ số quái đang sống + quái mới spawn, và Cục Hồi Máu `10%` / `25%`.
4. **`tests/endless_echo_autotest.gd` & `tests/endless_phase1_e2e_autotest.gd` / `endless_phase2_e2e_autotest.gd`**: Kiểm tra chỉ sinh đúng 1 model `EndlessEcho` cho `main_echo`, bấm `Q` kích hoạt chủ động, `EndlessShopOverlay` neo đáy + khóa từng ô + hoán đổi Echo Chính/Phụ, `EndlessAugmentSelect` gắn khung viền thiên nhiên đúng nhóm, `EndlessHudOverlay` hiển thị đồng hồ La Hoàn & CD Echo.
