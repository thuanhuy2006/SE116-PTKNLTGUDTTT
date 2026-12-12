# PROCESS – Tối ưu hiệu năng, ưu tiên bản web trên điện thoại

File theo dõi tiến trình cho đợt tối ưu nhiều phiên làm việc. **Claude / thành viên làm tiếp: đọc hết file này trước.**

## Cách dùng file này

1. Đọc mục "Trạng thái nhanh", "Quyết định đã chốt", "Câu hỏi mở" và dòng cuối của "Nhật ký".
2. Làm việc **chưa xong đầu tiên** theo thứ tự trong "Kế hoạch" (trừ khi người dùng chỉ định việc khác). Việc đang chờ
   câu hỏi mở thì hỏi người dùng trước.
3. Làm xong (hoặc dừng giữa chừng) một việc:
   - đổi trạng thái việc đó: `[ ]` chưa làm · `[~]` đang dở (ghi rõ còn gì) · `[x]` xong;
   - thêm 1 mục vào "Nhật ký": ngày, việc, nhánh / commit, số đo trước → sau, thứ còn dở, test đã chạy;
   - cập nhật "Trạng thái nhanh"; hệ thống mới / đổi cách làm thì ghi cả vào CLAUDE.md (mục tương ứng).
4. Số đo dùng công cụ ở mục "Công cụ đo", cùng máy, cùng cỡ cửa sổ, cùng mức đồ họa thì mới so sánh.
5. Commit / push chỉ khi người dùng bảo. Nhánh hiện tại: `perf/game-optimization` (chưa mở PR vào `dev`).

Nguyên tắc chung:
- Không đổi thiết kế / cảm giác chơi để lấy hiệu năng nếu chưa hỏi người dùng. Thứ chỉ dành cho điện thoại thì bật theo
  mức đồ họa hoặc feature tag (`OS.has_feature("web_android")`, `"web_ios"`), không làm xấu bản máy tính.
- Builder trong `tools/` GHI ĐÈ scene: sửa scene do builder dựng thì sửa cả builder.
- Renderer giữ GL Compatibility (web chỉ chạy được renderer này).

## Mục tiêu

- **Điện thoại** (Android Chrome, iPhone Safari): mở game không bị tắt trang, chơi được bằng cảm ứng, ổn định 30 FPS ở
  mức Di động.
- **Gói web cho điện thoại < 100 MB**; bộ nhớ lúc chơi < ~300 MB (Safari iPhone tự tải lại trang khi vượt khoảng mức này
  – theo báo cáo trên diễn đàn Godot, không phải tài liệu chính thức).
- **Web máy tính**: không khựng khi vào màn / khi hiệu ứng mới xuất hiện lần đầu.

## Yêu cầu 60 FPS trên điện thoại – rà soát 2026-12-10 (khuya)

Người dùng đặt yêu cầu **≥ 60 FPS và mượt trên bản web điện thoại** (chỉ web điện thoại + web máy tính, không làm app).
Số đo trên máy thử (REDMI Note 15 Pro – Helio G99 / Mali-G57 MC2, Chrome; map Rừng, mức Thấp, bỏ khóa 30 FPS):

| Phần (ms / khung) | Hiện tại | Ghi chú |
|---|---|---|
| Cả khung | ~39 (≈ 25 FPS) | 60 FPS cần ≤ 16,7 |
| Màn trống + ẩn HUD (chỉ còn Foxy, trời) | 16–17 | = trần 60 Hz của trình duyệt – **sàn của nền web trên máy này đã sát 16,7 ms** |
| HUD 2D | ~8 | lớp `HUD` ~7 (ẩn hết màn: 24 → 17 ms); dừng xử lý mọi lớp −4; lớp kho đồ (đang đóng) −2, lớp hiệu ứng màn hình −2 |
| Vật lý (30 Hz) | 5–6 (~4 / bước) | 1 quái đang thức ~0,8 ms GDScript / bước (`ForestEnemy`); ở 60 Hz gấp đôi |
| Script + xử lý nội bộ engine | ~4 | GDScript của mọi node chỉ ~1 ms (`pcost=1`); phần còn lại: hạt CPU, hoạt ảnh, tween, HUD |
| Vẽ 3D (CPU, gồm chờ GPU) | 15–18 | mức Cao: 24 ms (bóng mặt trời) |

Kết luận: trên máy tầm trung này, **60 FPS ở bản web không đạt được kể cả khi màn gần như trống** (sàn ~16–17 ms);
mức khả thi là **30 FPS đều** (khung < 33 ms – hiện 39). 60 FPS khả thi trên web máy tính và điện thoại cao cấp (CPU / GPU
nhanh hơn 3–4 lần) – cần máy thử cao cấp để xác nhận. Đề xuất (chờ người dùng chốt): xem "Kế hoạch 60 FPS" dưới đây.

### Kế hoạch 60 FPS (đề xuất 2026-12-10, chưa chốt)

- [ ] **P0. Chốt mục tiêu + máy chuẩn**: 60 FPS cho web máy tính + điện thoại cao cấp; 30 FPS đều (không tụt) cho máy
  tầm trung như máy thử. Cần ≥ 1 điện thoại cao cấp (hoặc dịch vụ máy thật từ xa) để đo.
- [~] **P1. HUD (~8 → ≤ 2 ms)**: đã sửa `HudFeedback` dựng lại bố cục mỗi khung, nút cảm ứng vẽ bằng 1 shader, avatar
  cắt tròn bằng shader (2026-12-10); ẩn HUD (có nút cảm ứng) còn nhanh hơn ~3 ms. Còn: tìm phần tử vẽ lại /
  chạy shader mỗi khung (thanh máu, vạch Nộ nhịp sáng, thanh thể lực, lớp hiệu ứng màn hình), ẩn hẳn CanvasLayer kho
  đồ + hiệu ứng khi không dùng, bớt viền / bóng chữ; đo thêm nút cảm ứng (lúc đo bị ẩn – chơi thật còn tốn thêm).
- [x] **P2. Vật lý** – lúc ĐỨNG / CHẠY thì chia đều, không có gì nổi bật; lúc ĐÁNH thì có và đã sửa 2026-12-11: bỏ vùng
  18 m quanh Foxy, tìm quái 1.378 → 137 µs / lần, tách quái 132 → 9 µs, đạn Súng gộp truy vấn (xem Nhật ký). Ghi chú cũ:  tìm vùng Area3D / thân va chạm tốn nhất (WaterKill, checkpoint, đồ nhặt, vùng
  gai…), làm nhẹ đường nóng `ForestEnemy._physics_process` (tách nhau, dò tường / đất mỗi bước); giữ vật lý 30 Hz + bật
  **nội suy vật lý** để hình chạy 60 (B5).
- [ ] **P3. Xử lý nội bộ (~3 ms)**: hạt CPUParticles3D (lá rơi, bụi phấn, đom đóm, checkpoint) → GPUParticles3D hoặc bớt;
  dừng AnimationPlayer quái / NPC ngoài khung hình.
- [~] **P4. Vẽ 3D (~15 ms)**: XONG nước bản nhẹ (−12 ms ở chỗ có nước), tán 1/3 cho mức Vừa (PC). Còn: cỏ / dương xỉ trang trí (ẩn: −6 ms) – giảm mật độ + bỏ gió trên điện thoại; lá cây còn
  ~3 ms; shader lá (hàm `light()` riêng), địa hình (đá chiếu 3 mặt); điện thoại không bật bóng mặt trời ở mọi mức (Cao =
  24 ms vẽ); bớt đèn điểm.
- [ ] **P5. Từng map**: Đầm lầy (364 lần vẽ ở chỗ xuất phát, 76 node vật lý), Sa mạc (101 node xử lý mỗi khung – 35 đuốc
  kim tự tháp), Núi – đo + tách nhóm như map Rừng.
- [~] **P6. Lúc đánh nhau** – XONG 2026-12-11, đã đo trên điện thoại: 9–21 → 23–30 FPS, lần khựng lâu nhất ~1,8 s → 0,1–0,4 s. Ghi chú cũ:  bài đo có quái + chiêu; gom / dùng lại đạn, số sát thương, mảnh vụn (B6).
- [ ] **P7. Nhịp khung đều**: khóa 30 trên máy yếu (đã có), tự mở 60 khi máy giữ được (đo vài giây đầu – C3).
- [~] **P8. Vào màn** – 2026-12-11: ~150 s → ~40 s trên máy thử (chỉ biên dịch shader thật sự dùng – `gl_lazy.js`). Còn: ~19 s
  vẽ trước + ~21 s tải engine / nạp màn (đo từ lúc mở trang, máy chủ ngay trên máy tính qua USB – mạng thật còn cộng thời gian tải gói).

## Trạng thái nhanh

| Giai đoạn | Tiến độ |
|---|---|
| 0 – Làm trước khi lập kế hoạch này | xong (3 việc) |
| A – Mở được và chơi được trên điện thoại | 1 / 5 (A1 xong; A3, A4, A5 đang dở; A2 xong phần web máy tính) |
| B – Mượt hơn (cả web máy tính) | 1 / 6 (B1 xong) |
| C – Việc lớn, làm sau | 0 / 3 |

**Thứ tự làm hiện tại (từ 2026-12-09, web máy tính trước):** A2 (cắt gói – có lợi cho cả 2 bản) → B1 → B2 → B4 → B3
→ B6 → rồi mới tới phần chỉ dành cho điện thoại: A1 → A3 → A4 → A5 → B5. Giai đoạn C sau cùng.

Việc kế tiếp: A3 phần còn lại – số lần vẽ ở map Rừng đã về ~130 nhưng máy thật vẫn ~22–24 FPS (trần 30): nghi phạm
còn lại là xử lý đỉnh (cỏ / dương xỉ của `Decor` – ẩn đi −58k tam giác, nhanh hơn ~6 ms) và CPU (script + vật lý ~10 ms)
– xem Nhật ký 2026-12-10 (đêm). Rồi rút thời gian vào màn trên điện thoại (~3 phút) – B2 + vẽ trước gọn hơn. (2026-12-10: người dùng đổi ưu tiên sang
điện thoại – điều khiển cảm ứng + bản thử máy thật làm trước B2. B1, A1, A4 chưa commit.)

## Quyết định đã chốt

- 2026-12-09: mục tiêu cuối là chơi được trên **web điện thoại**; bản tải về xếp sau.
- 2026-12-09 (sau): **làm web máy tính trước**, phần chỉ dành cho điện thoại (A1, A3, A4, A5, B5) làm sau – xem "Thứ tự
  làm hiện tại".
- itch.io giới hạn bản HTML5: mỗi file sau giải nén ≤ 200 MB, tổng ≤ 500 MB (https://itch.io/docs/creators/html5) –
  gói `.pck` phải nằm dưới 200 MB.
- Mức đồ họa Thấp / Vừa / Cao đã có (`SettingsManager.graphics_quality`); mức Di động sẽ thêm ở A3.
- Nhạc nền là OGG (đã đổi từ WAV).
- 2026-12-10 (tối): **điện thoại chạy vật lý 30 lần / giây + khóa 30 FPS** (`SettingsManager.MOBILE_PHYSICS_TICKS` /
  `MOBILE_MAX_FPS`) – không bật nội suy vật lý nên hai thứ phải đi đôi. Mức đồ họa của điện thoại lưu khóa riêng
  `settings/graphics_quality_mobile` (mặc định Thấp) – máy thử đã lưu mức Cao (~7 FPS) dưới khóa chung cũ.
- 2026-12-10: **Q1 → 2 bản web** (theo đề xuất, người dùng bảo "làm theo đề xuất"): preset "Web" (máy tính, S3TC) và
  "Web Mobile" (điện thoại, ETC2/ASTC, xuất ra `../web_mobile/`). Cách đưa lên itch.io (2 trang / 1 trang chuyển theo
  thiết bị) vẫn để ngỏ.
- 2026-12-10: giao diện + điều khiển cảm ứng theo bản mẫu "HUD mobile kiểu Genshin v2" của người dùng, **bỏ nút Tương
  tác** (người dùng yêu cầu).

## Câu hỏi mở (cần người dùng / nhóm quyết)

- ~~Q1~~ → đã chốt 2 bản (xem "Quyết định đã chốt"); còn hỏi: đưa lên itch.io thế nào (2 trang / 1 trang có 2 file /
  trang HTML tự chuyển theo thiết bị)?
- **Q2** (A2): bản điện thoại có giữ 2 video cắt cảnh (`Cut_Scene_Fan.ogv` 8,1 MB, `Cuscene_Sword.ogv` 3,6 MB) không?
  Đề xuất: bỏ trên điện thoại (bỏ qua cảnh) hoặc nén lại 640×360.
- **Q3** (A5): đã có 1 máy Android – REDMI Note 15 Pro (MediaTek MT6789, GPU Mali-G57, RAM 12 GB, màn 1080 × 2392,
  Android 16, Chrome 158). Còn thiếu: máy Android yếu hơn, iPhone.
- **Q4** (tùy chọn): có làm thêm bản Android cài đặt (APK)? Tài liệu Godot nói bản cài đặt luôn nhanh hơn bản web rõ rệt.

## Số đo gốc (2026-12-09, trước giai đoạn A)

Máy đo: Intel UHD Graphics (GPU tích hợp), cửa sổ 1920×1080, mức Vừa, điểm xuất phát của map
(`tools/perf/render_probe.gd`):

| Map | Khung TB | Khung chậm nhất | Khựng lúc vào | Draw call | Tam giác | Texture |
|---|---|---|---|---|---|---|
| Rừng `forest.tscn` | 9,0 ms | 28,0 ms | 984 ms | 278 | 468k | 71 MB |
| Sa mạc `desert.tscn` | 7,9 ms | 10,3 ms | **6 076 ms** | 180 | 113k | 90 MB |
| Đầm lầy `swamp.tscn` | **19,3 ms** | **568,6 ms** | 712 ms | 197 | 166k | 71 MB |
| Núi `mountain_region.tscn` | 8,5 ms | 25,1 ms | 485 ms | 184 | 177k | 74 MB |
| Hang Núi `mountain_caves.tscn` | 6,8 ms | 19,3 ms | 1 245 ms | 118 | 94k | 72 MB |
| Boss Rừng `forest_boss.tscn` | 5,4 ms | 16,7 ms | 575 ms | 88 | 120k | 68 MB |
| Boss Núi `mountain_boss.tscn` | 7,3 ms | 70,6 ms | 141 ms | 185 | 444k | 82 MB |
| Boss Sa mạc `pyramid_boss_room.tscn` | 6,5 ms | 18,9 ms | 310 ms | 97 | 51k | 71 MB |

Số dao động giữa các lần chạy (vd Boss Rừng lần sau 8,3 ms / 223k tam giác) – so sánh nhiều lần chạy.

Dung lượng (`tools/perf/export_size.py`, ước tính từ file đã import – chưa xuất thử vì máy này **chưa cài export
template** Godot 4.7.2):
- Phần có tham chiếu ≈ **204 MB**: ảnh `.png` 98,9 · `.glb` 23,0 · `.tscn` 22,9 · video `.ogv` 15,0 · `.res` 13,6 ·
  nhạc `.ogg` 13,5 · `.tres` 5,7 · `.jpg` 4,6 · `.gd` 3,2 MB.
- Không tham chiếu (vẫn bị xuất vì preset dùng `all_resources`) ≈ 40 MB: `assets/models` 30,5 (phần lớn ảnh nguồn của
  công cụ dựng model Núi), `entities/objects` 4,1, `assets/textures` 4,1 MB. (Dòng `.superpowers/…` và `.mp4` trong kết
  quả không vào gói – bỏ qua.)
- Ảnh lớn nhất (bản đã import):
  - `assets/models/enemies/mountain/red_dragon/red_dragon_redDragon_Emission_color.png` 11,2 MB (4096 px, không giới hạn
    cỡ), `red_dragon_Fit_For_Godot.png` 2,8 MB;
  - mỗi file ~1,4 MB (2048 px): vũ khí `assets/models/weapon/{gun/9_mm_*, fan/chinese_hand_fan_*, sword/legendsword_*,
    hammer/Hammer_BattleHammer_*}`, `assets/models/foxy/Foxy_Image_2.png`, `foxy/textures/BattleHammer_normal.png`,
    NPC `assets/models/npc/{iris,gnome,destina}/*_Texture.png`;
  - nền menu `assets/backgrounds/{title_screen_bg,level_select_bg}.jpg` ~1 MB mỗi file (nén Lossless);
  - glb lớn: `assets/models/WindDragon/WindDragon_Fly.glb` 6,1 MB, `red_dragon.glb` 2,2 MB, `Foxy.glb` 1,6 MB.

Hiện trạng liên quan điện thoại:
- **Chưa có điều khiển cảm ứng** (không có code xử lý chạm). Menu bấm được nhờ chạm giả lập chuột; vào map cần bàn phím
  + chuột.
- **Ảnh chỉ nén S3TC** (`rendering/textures/vram_compression/import_etc2_astc` chưa bật; preset Web
  `vram_texture_compression/for_mobile=false`). GPU điện thoại thường không đọc S3TC → Godot giải nén ra ảnh thô, bộ nhớ
  ảnh tăng ~4–8 lần (71 MB → ~300–550 MB).
- Bản web mặc định tải **cả gói .pck vào RAM** trước khi chạy.
- 5 shader đọc lại màn hình / độ sâu (tốn trên GPU điện thoại): `assets/shaders/fire_glow.gdshader` (ánh lửa mọi chậu
  lửa), `flow_water.gdshader` (mọi dòng nước / hồ), `swamp_mist.gdshader` (sương Đầm lầy + biển sương Núi),
  `sea_water.gdshader`, `screen_vfx_overlay.gdshader`.
- 16 shader dùng `discard` / alpha scissor (lá cây…); 166 chỗ dùng `CPUParticles3D`, 3 chỗ `GPUParticles3D`;
  `visibility_range` mới dùng ở 1 file.
- Preset Web: một luồng (`thread_support=false`), `canvas_resize_policy=2`, `exclude_filter` = renders câu đố,
  `temp_frames`, `tests/`, `tools/`, `docs/`.
- Occlusion culling của Godot bị tắt trong template web mặc định (cần tự build template) – không dựa vào nó.

## Kế hoạch

### Giai đoạn 0 – đã làm (trước khi lập file này)

- [x] Mức đồ họa Thấp / Vừa / Cao + tỉ lệ render 3D, trần 1080 px; giảm tầng bóng đổ ở Hang Núi, boss Núi, Lăng Mộ,
  Vô tận – commit `b7d490d`.
- [x] Nhạc nền WAV → OGG 44,1 kHz (gói nhạc 33,9 → 13 MB), thêm nhạc map Sa mạc / Núi – commit `969425b`.
- [x] (Không phải tối ưu) Map Núi lên Bản đồ thế giới – commit `5b41b4f`.

### Giai đoạn A – mở được và chơi được trên điện thoại (bắt buộc)

- [x] **A1. Nén ảnh cho điện thoại** (2026-12-10, chưa commit)
  - Bật `rendering/textures/vram_compression/import_etc2_astc=true` trong project.godot → editor import lại toàn bộ ảnh
    (lâu; `.godot/imported` to ra – không commit `.godot/`).
  - Theo Q1: thêm preset "Web Mobile" (`vram_texture_compression/for_mobile=true`, `for_desktop=false`), giữ preset
    "Web" cho máy tính; hoặc 1 preset bật cả hai.
  - Xong khi: file `.import` của ảnh VRAM có thêm bản `etc2`/`astc`; xuất được bản điện thoại; trên Android bộ nhớ
    texture xấp xỉ như máy tính (không gấp 4–8 lần).
- [~] **A2. Cắt gói điện thoại < 100 MB** – phần web máy tính XONG (2026-12-10, xem Nhật ký); còn phần điện thoại.
  - [x] Hạ `process/size_limit`: Rồng 4096 → 1024, vũ khí + Foxy 2048 → 512 (31 file `.import`; ảnh so trước / sau gần
    như không khác). NPC Iris / Gnome / Destina không cần hạ – không dùng, đã loại khỏi gói.
  - [x] Loại file không dùng: `exclude_filter` chung cho 2 preset (Web + Windows Desktop), kiểm bằng
    `tools/perf/check_export.py` (bắt buộc chạy trước mỗi lần xuất).
  - [x] Gộp ảnh trùng do `.glb` tự trích ra: vật liệu chung `assets/materials/glb_shared/` (`tools/dedupe_glb_textures.gd`),
    scene / script trỏ về ảnh gốc, bản sao bị loại khỏi gói.
  - [ ] Phần điện thoại (< 100 MB): video cắt cảnh theo Q2; có thể hạ ảnh đồ Sa mạc 512 → 256 (~28 MB, cần chụp ảnh so
    sánh + hỏi nhóm vì đổi độ nét); gói điện thoại còn phụ thuộc A1 (nén ETC2/ASTC).
  - Xong khi: bản xuất điện thoại < 100 MB, chơi thử không thiếu tài nguyên.
- [~] **A3. Mức đồ họa "Di động"** (tự bật trên web điện thoại) – 2026-12-10 (tối) làm phần đo được lợi nhất, chưa thêm
  mức riêng: điện thoại mặc định Thấp, vật lý 30 Hz + khóa 30 FPS, cây không đổ bóng + tán rút 1/3 ở mọi mức, Vừa / Cao
  trần 720 dòng (xem Nhật ký). Còn lại trong danh sách dưới chưa làm vì đo trên máy thật không thấy lợi (độ phân giải,
  hạt) hoặc chưa đo (ánh lửa, sương).
  - Trong `autoload/settings_manager.gd`: thêm mức (hoặc dựa trên Thấp) chọn mặc định khi
    `OS.has_feature("web_android") or OS.has_feature("web_ios")`.
  - Nội dung đề xuất: tỉ lệ render ~0,5, trần 720 px, khóa `Engine.max_fps = 30`, tắt bóng + glow, atlas bóng đèn 0,
    tắt ánh lửa đọc độ sâu (`StylizedFire.glow_radius` = 0), giảm / tắt sương (`swamp_mist`, `GorgeMist`), giảm số hạt
    `CPUParticles3D`, khoảng cách `DistanceCuller` ngắn hơn.
  - Ô "Chất lượng đồ họa" trong Cài đặt (`ui/options/`, `ChoiceRow`) thêm lựa chọn nếu là mức riêng; giữ đúng kiến trúc
    UI (ADR 0004 / 0006 / 0008, `tests/ui_acceptance_autotest.gd`).
  - Xong khi: probe ở mức Di động nhẹ hơn rõ so với Thấp; ảnh chụp mỗi map vẫn đọc rõ.
- [~] **A4. Điều khiển cảm ứng** (2026-12-10, chưa commit – bản đầu chạy trên máy thật; còn: phím K / H chưa có nút,
  chưa chơi thử hết map Rừng chỉ bằng chạm, menu chính / Bản đồ thế giới dùng chạm giả lập chuột)
  - Joystick ảo bên trái (đổi thành action `left/right/up/down`), nút bên phải: Đánh (giữ = đòn Hold), Nhảy, Lướt,
    E (skill), R (ultimate), đổi vũ khí 1–4, tương tác (T), túi đồ, nút tạm dừng = mở Cài đặt như phím Esc
    (`GameManager._open_ingame_options`, đã có). Chỉ hiện khi
    `DisplayServer.is_touchscreen_available()`. Xem action thật trong project.godot (`jump`, `attack`, `dash`,
    `ultimate`, `interact`…) và cách Foxy3D đọc phím đổi vũ khí (`_is_weapon_key`).
  - Camera trận Rồng (`levels/mountain/mountain_boss_controller.gd`, `BossCam` rê chuột) → vuốt nửa phải màn hình.
  - Theo kiến trúc UI của project: component thụ động, host nối signal.
  - Xong khi: chơi được từ menu tới hết map Rừng chỉ bằng chạm (thử bằng chế độ giả lập điện thoại của Chrome rồi máy
    thật).
- [~] **A5. Thử trên máy thật** (theo Q3 – lần đầu 2026-12-10 qua USB, xem Nhật ký; còn: FPS từng map, nóng máy 10 phút)
  - Cần: export template Godot 4.7.2 (Editor → Manage Export Templates), xuất bản điện thoại, đưa lên itch.io (trang
    nháp) hoặc server có HTTPS.
  - Thêm ô hiện FPS bật được trên bản web (vd phím / tùy chọn ẩn) để đọc số trên máy thật.
  - Ghi vào Nhật ký cho từng máy: thời gian tải, có bị tắt trang không, FPS từng map, nóng máy sau 10 phút chơi liên tục.
  - Android: gỡ lỗi qua `chrome://inspect` trên máy tính; iPhone: Web Inspector của Safari (cần máy Mac).

### Giai đoạn B – mượt hơn (cả web máy tính)

- [x] **B1. Biên dịch shader sẵn trong màn chờ** (2026-12-10): `ShaderWarmup` (`components/perf/shader_warmup.gd`) –
  `Level` vẽ trước mọi vật liệu của màn + shader / vật liệu trong hằng số script (hiệu ứng chiêu, đạn) dưới màn tải
  `LoadingScreen` (`ui/loading/` – tranh + "ĐANG TẢI... N%" + thanh tải; vào màn từ menu / qua cổng thì nạp màn chạy
  nền nên % là thật – trừ bản web hiện tại: không bật luồng phụ nên nạp liền, thanh nhảy cóc 0 → 30%). Số đo + giới hạn: xem Nhật ký 2026-12-10 (B1). Còn lại (làm sau nếu
  thấy khựng): vật liệu tạo bằng code lúc chạy, đấu trường Vô tận (không phải `Level`), thời gian chờ ở map Núi dài
  hơn khựng cũ (xem nhật ký).
- [ ] **B2. Lưu sẵn mesh + va chạm địa hình**: `ForestTerrain` (`components/terrain/forest_terrain.gd`) đang dựng mesh +
  `HeightMapShape3D` lúc `_ready` → lưu sẵn khi chạy builder, hoặc dựng dần theo khung hình.
- [ ] **B3. Bớt lá cây map Rừng** (468k tam giác): lá cắt viền trong suốt rất nặng trên GPU iPhone. Cây xa lối đi dùng
  tán ảnh phẳng / bản `_lite` ít lá hơn; xem `TREE_KEEP_V2` trong `tools/forest_v2_builder.gd`.
- [ ] **B4. Tìm nguyên nhân Đầm lầy chậm** (19,3 ms TB, có khung 569 ms): đo bằng Profiler / Visual Profiler của
  editor; nghi: `swamp_mist`, `flow_water`, `MangroveAtmosphere` (bọt khí), `SwampScatter`, quái.
- [ ] **B5. Vật lý 30 lần/giây trên điện thoại** + bật physics interpolation (ghi đè theo feature tag trong
  project.godot). Rủi ro: nhịp đòn đánh / hitbox – chạy lại autotest chiến đấu ở 30 Hz.
- [ ] **B6. Hạt và tạo / xóa đối tượng**: giảm `CPUParticles3D` trên điện thoại; tái sử dụng (pool) đạn, số sát thương,
  mảnh vụn thay vì tạo mới liên tục.

### Giai đoạn C – việc lớn, làm sau

- [ ] **C1. Tách gói theo map**: gói đầu chỉ có menu + map đang vào; map khác tải khi cần
  (`ProjectSettings.load_resource_pack`). Giảm RAM và thời gian mở game.
- [ ] **C2. Tự build template web** bỏ module không dùng → file `.wasm` nhỏ, tải nhanh (tài liệu Godot khuyên cho điện
  thoại). Cần môi trường build (SCons + Emscripten).
- [ ] **C3. Độ phân giải tự điều chỉnh theo FPS** (hạ tỉ lệ render khi FPS tụt / máy nóng).

## Công cụ đo

- **Render từng map** (cần cửa sổ, không `--headless`):
  `godot --path . --windowed --resolution 1280x720 --script res://tools/perf/render_probe.gd -- [lọc] [q=0|1|2]`
  (`godot` = file exe Godot 4.7.2 trên máy; cỡ cửa sổ thật in ở dòng đầu).
- **Dung lượng gói + file không tham chiếu**: `python tools/perf/export_size.py .`
- **Kiểm bộ lọc xuất (chạy trước MỖI lần xuất / sau khi thêm mẫu loại)**:
  `GODOT=<exe Godot> python tools/perf/check_export.py [--preset Web] [--unused N] [--suggest] [--try "mẫu1, mẫu2"]`
  – báo lỗi (thoát mã 1) nếu file được xuất tham chiếu tới file bị loại (đường dẫn, uid, `class_name`, phụ thuộc file
  nhị phân / `.glb` đọc bằng `tools/perf/dump_deps.gd`); `--unused` liệt kê file được xuất mà không đi tới từ
  project.godot; `--suggest` đề xuất mẫu loại. Đường dẫn ghép lúc chạy (`"%s.glb" % …`, `DirAccess`) được tính theo thư
  mục + đuôi file script nhắc tới – thêm kiểu nạp động mới thì chạy thử gói xuất.
- **Xuất gói không cần export template**: `godot --headless --path . --export-pack "Web" <ra.pck>` (~20 s); kích cỡ từng
  phần: `python tools/perf/pck_list.py <ra.pck> --top 30 --depth 3`. Chạy thử màn từ gói:
  `godot --headless --main-pack <ra.pck> --script <script nạp lần lượt các màn>` (script nằm ngoài gói).
- **Vẽ trước shader (B1)** (cần cửa sổ; đo như bản web: đổi tên thư mục `shader_cache` trong
  `%APPDATA%/Godot/app_userdata/Foxy_Echo of the wild/` trước, trả lại sau):
  `godot --path . --windowed --resolution 1280x720 --script res://tools/perf/warmup_probe.gd -- <màn .tscn> [frames=N]
  [noomni] [noscripts] [scriptinst] [profile]` – in thời gian vẽ trước + khung > 25 ms sau khi màn hiện; `profile` in
  60 vật liệu biên dịch lâu nhất.
- **Lưu ý khi chạy test**: `tests/game_ui_autotest.gd` xóa `user://save.cfg` ở đầu và cuối → sao lưu save trước
  (`%APPDATA%/Godot/app_userdata/Foxy_Echo of the wild/save.cfg`).
- **Test đang lỗi từ trước** (đừng tốn công tìm – không do đợt tối ưu này):
  `menu_scenes_autotest` 5 FAIL (cột nút menu chính), `game_ui_autotest` 1 FAIL ("cột nút ở giữa màn hình"),
  `ui_acceptance_autotest` dừng ở SCRIPT ERROR `bg_color` on Nil (rồi treo tới hết giờ – tắt tay), `foxy_3d_autotest`
  4 FAIL (Súng R tạo 4 phân thân ×3, "Súng bắn thường … tích +1 (0 -> 0)" – đã thử bỏ phần sửa cảm ứng: lỗi y hệt), `progression_autotest` 3 FAIL (hạ Pharaoh → hoàn thành
  Sa mạc), `region_travel_autotest` 2 FAIL (`boss_death_forest_at_checkpoint`, `camera_current` – kèm Compile Error
  "Identifier not found: SaveManager"; đã thử trên code trước B1: lỗi y hệt). `mountain_caves_autotest` in SCRIPT ERROR
  "Nonexistent function 'new'" ở `CollectibleSeed._swap_to_material` (`amber_pickup.gd` không biên dịch dưới `--script`)
  – vẫn 105 / 105. `desert_enemies_autotest` không chạy được (trỏ tới `levels/desert/desert_region.tscn` đã xóa). `forest_v2_autotest` mục `wolves` FAIL (đếm 4 con hiện trong `NightWolves` thay vì 2 – sói tru gọi
  thỏ làm con của nhóm; thấy 2026-12-10, không do đợt tối ưu).

- **Đo tự động trên máy thật – `PerfBench`** (`components/perf/perf_bench.gd`, GameManager bật khi có tham số `bench`):
  bản web `index.html?bench=<số map>&q=<0|1|2>&b=<nhãn>&steps=<bước1,bước2>` (dấu cách = `_`, `+` = `%2B` để gộp nhiều
  bước; chữ tiếng Việt mã hóa URL), máy tính `godot --path . --windowed --resolution 1280x720 -- bench=0 q=0
  "steps=gốc,ẩn_Forest" [shot=<thư mục>] [mobile=1] [prof=1] [trees=1]`. Vào map như người chơi (màn tải + vẽ trước),
  khóa Foxy (`cinematic_lock`, bất tử), tắt lời thoại (meta `no_dialogue`), rồi mỗi bước đo CẶP: trước / sau khi áp
  (mỗi nửa 4 s, nghỉ 2 s) – FPS, trung vị khung, script, vật lý (số bước / khung), render CPU, draw call, tam giác. Kết
  quả in ra console (máy tính) và ghi vào TIÊU ĐỀ tab (`BENCH|… ; …`) – đọc qua `adb forward tcp:9222
  localabstract:chrome_devtools_remote` + `curl http://127.0.0.1:9222/json/list`. Bước có sẵn: `ẩn <nhóm con của màn>`,
  `ẩn hết`, `ẩn tán`, `ẩn thân`, `tán 1 lá`, `lá đặc`, `tán nhẹ`, `tán 1/3`, `cây không bóng`, `scale <x>`, `dpr <x>`,
  `nửa độ phân giải`, `vật lý 30Hz`, `tắt hạt`, `dừng quái`, `dừng Gameplay`, `dừng che`, `che mỗi khung`, `gộp cây`
  (tạo `TreeBatcher` nếu chưa có – máy tính), `bỏ gộp cây` (vẽ từng cây), `ô cây <m>` (cạnh ô gộp). Tham số khác:
  `at=<tên node | x,z>` (đứng ở chỗ khác – trên điện thoại máy đo vào map ở checkpoint đã lưu, vd `at=Checkpoint05` để
  máy tính đo cùng chỗ), `nomerge=1` (không gộp mesh `MeshMerge` – so với trước khi gộp), chế độ báo cáo
  `split=<nhóm>` (ẩn lần lượt từng con 2 cấp của nhóm, in số lần vẽ bớt đi), `meshes=<nhóm>` (vật nào gồm nhiều mesh
  nhất), `draws=<nhóm>` (ước lượng lần vẽ trong khung theo loại vật + đèn gần), `nocap=1` (bỏ khóa 30 FPS của điện thoại
  – thấy giới hạn thật), `pcost=1` (bấm giờ `_process` / `_physics_process` GDScript của từng node), `layers=1` (in các
  CanvasLayer đang hiện); bước `ẩn HUD` (mọi CanvasLayer), `ẩn lớp <tên>`, `dừng HUD`, `dừng màn` (dừng mọi xử lý của
  màn), `vật lý 60Hz`. Dòng đầu in thêm số
  kiểu / ô / bản sao đang gộp + thời gian dựng / chọn ô. Trang "Web Mobile" nhận `?dpr=<x>` (ép tỉ lệ điểm ảnh khung vẽ
  trước khi nạp game). Thêm: `touchvis=1` (giữ nút cảm ứng hiện – như chơi thật; mặc định máy đo khóa Foxy nên
  TouchHost ẩn nút), `walk=1` (Foxy tự chạy vòng 7 m), `dist=<giây>` (phân bố thời gian khung đứng yên rồi đang chạy:
  p50 / p90 / p99, tỉ lệ khung > 34 / > 50 ms, so khung chậm với khung thường theo vật lý / script / vẽ / còn lại),
  `nolite=1` (tán lá điện thoại giữ shader đầy đủ); bước `tán đặc gộp`, `ẩn thân gộp`, `ẩn tán gộp`, `ẩn cỏ`, `ẩn hoa`,
  `ẩn dương xỉ`, `hiện nút chạm`, `ẩn 2d <tên node>`. Dòng kết quả có p90.
- **`PerfBench` – tham số thêm 2026-12-11**: `fight=<giây>` (tự gọi quái và đánh bằng từng vũ khí, 2 vòng – lần vẽ, p50 / p90
  / p99, khung giật), `dcsrc=1` (lần vẽ đến từ đâu lúc đánh), `stacks=1` (script nào tạo mesh), `shot=<thư mục>` (chụp 5
  ảnh / s lúc đánh), `lights=1` (giữ đèn điểm ở mức Thấp điện thoại), `leafkeep=<N>` / `leafgrow=<x>` (số / cỡ lá),
  `terrainlite=0|1` (ép shader mặt đất đầy đủ / nhẹ), `night=1` (đổi sang đêm), `snap=<file.png>` (chụp 1 ảnh chỗ đang đứng
  rồi thoát – máy tính). Cửa sổ đo trên máy tính không lấy tiêu điểm, đặt ngoài màn hình bằng `--position -6000,100`.
- **Chạy riêng, không đụng save / shader_cache của mình**: đặt biến môi trường `APPDATA` sang một thư mục tạm trước khi gọi
  Godot (trừ lúc xuất bản – cần export template trong `%APPDATA%` thật). Dùng cho cả test lẫn máy đo.
- **Chỉ số `TIME_PHYSICS_PROCESS` / `TIME_PROCESS` của Godot cập nhật mỗi giây** (giá trị lớn nhất trong giây đó): so phần nhỏ
  thì đo thời gian thật của vài trăm bước `--headless --fixed-fps 60`.
- **Đo trên điện thoại – lưu ý** (2026-12-10): mỗi lượt mở 1 tab Chrome mới; tab cũ (~400 MB / tab) để lại thì máy thiếu
  bộ nhớ + nóng → số chậm tới 50% (lượt b=32/33: script 3 → 12 ms, vào màn 175 → 246 s). Script đo
  (`scratchpad/run_phone.sh`) giờ tự đóng tab sau khi đo; trước lượt đo quan trọng kiểm nhiệt pin
  (`adb shell dumpsys battery` – dưới ~37°C) và đóng tab cũ qua `http://127.0.0.1:9222/json/close/<id>`. `prof=1`:
  tắt từng node đang xử lý để đo (máy tính – nhiễu ~0,3 ms); `trees=1`: đếm cây / tam giác trong khung hình. Không ghi
  save của người chơi (mức đồ họa đặt thẳng biến). Lúc đo đừng chạm máy.

- **Đo từng hành động (2026-12-11)**: `acts=1&nocap=1` – đo riêng lúc trống, máu thấp, trúng đòn, quái vây, rồi với từng vũ khí: chém,
  chém + 4 quái, E, R; mỗi lượt Foxy về đúng một chỗ, khóa chạm. `actsel=<chuỗi>` chỉ chạy lượt có tên chứa chuỗi, `actsec=<giây>`
  độ dài mỗi lượt. Dòng "khung > 45 ms" tách lý / kịch bản / vẽ + node vừa sinh ra.
- **Tìm chỗ khựng trong trận (2026-12-11)**: `fight=10` in FPS thật mỗi nửa giây (đúng nhịp ô FPS); thêm `fcost=1` → thời gian bước vật lý của Foxy / quái
  và các bước Foxy > 7 ms kèm trạng thái; `micro=1` → µs / lần gọi các hàm nặng. Quái bench gọi ra giữa trận gây khung 70–120 ms, màn thật không có.
  Hàm script nào nặng: chạy máy tính với `-d --profiling`.
- **`ui=1` (2026-12-11)**: đo đổi ngày đêm 2 lượt, khung thoại, bong bóng nhắc, túi đồ – kèm số shader biên dịch thêm mỗi lượt; `uisel=<chuỗi>` chọn lượt,
  kèm `at=Checkpoint04` để đứng ở Rừng trăng.
- Tham số thêm 2026-12-12: `boss=1` (vào màn boss của map `bench=`), `mobs=<a,b,…>` (quái gọi ra khi `fight=` – mặc định quái của map),
  bước `ẩn ánh lửa`, `missmat=1` chạy được cả với `dist=`; trang web `?glsrc=1` → `window.__glz.src` (tên biến của từng shader vừa biên dịch).
  Chiều 2026-12-12: bước `tắt bóng trời`, `tắt glow`, `tắt đèn điểm` (tách chi phí mức Vừa), `mistlite=0|1` (ép sương đầy đủ / bản nhẹ).
- Tham số thêm 2026-12-11: `missmat=1` (máy tính, cùng `fight=`): in vật liệu hiện ra lúc đánh mà chưa được vẽ trước
  (`tools/perf/missing_mats.gd`). Trên trang web: `nolazy=1` tắt `gl_lazy.js`, `cold=1` không cho Chrome dùng lại shader đã lưu;
  `window.__glz` = số chương trình game đòi / thật sự biên dịch + thời điểm từng lần.
- Đo lúc đánh trên điện thoại phải toàn màn hình, để máy nguội giữa các lượt: cùng một bản có thể lệch 5–8 FPS giữa 2 lượt → ≥ 2 lượt.

## Nhật ký

- **2026-12-09** – Giai đoạn 0 xong (commit `b7d490d`, `969425b`, `5b41b4f`, đã push `perf/game-optimization`). Khảo sát
  web điện thoại, đo số gốc (bảng trên), lập kế hoạch A / B / C, tạo file này + `tools/perf/render_probe.gd` +
  `tools/perf/export_size.py`. Việc kế tiếp: A1 (chờ Q1).
- **2026-12-10** – A2 phần web máy tính (nhánh `perf/game-optimization`, commit `1d624e9`). Gói `.pck` preset Web
  **233,9 → 131,2 MB** (ảnh `.png` 98,9 → 34,6 MB), dưới giới hạn 200 MB / file của itch.io:
  - hạ cỡ ảnh Rồng / Foxy / vũ khí (233,9 → 172,5 MB cùng với bước loại file);
  - `exclude_filter` chung 2 preset: test, công cụ dựng, model / ảnh không dùng (`assets/models/mountain/*`, NPC Destina
    / Gnome / Iris, model rương cũ, ~30 glb Sa mạc không dùng, `levels/test/*`, `forest_main*`, ảnh quiz `.jpg` gốc…);
  - gộp ảnh trùng do glb trích ra: 59 glb → 91 vật liệu chung `assets/materials/glb_shared/`, 30 scene `.tscn` +
    `aqueduct_mesh_kit.gd` trỏ về ảnh gốc, ~220 bản sao bị loại (172,5 → 131,2 MB cùng vòng loại cuối). Ảnh chụp 10 model
    trước / sau giống từng pixel, riêng Quạt lệch sắc rất nhẹ (normal map nén khác) – mắt không thấy.
  - **Lỗi có sẵn được sửa**: preset cũ loại cả `tools/` → trong bản xuất map Đầm lầy lỗi 781 script (class
    `SwampPlankKit`, `SwampLayout`… nằm trong `tools/`). Nay loại theo mẫu cụ thể; nạp thử 11 màn từ gói mới: 0 lỗi.
  - Công cụ mới: `tools/perf/check_export.py` (+ `tools/perf/dump_deps.gd`), `tools/dedupe_glb_textures.gd`,
    `tools/perf/pck_list.py` – xem "Công cụ đo".
  - Phần lớn còn lại trong gói: ảnh 34,6 · glb 24 · `.res` 19,4 · `.scn` 16 · video 15 · nhạc 13,5 MB. Ảnh đồ Sa mạc
    (512 px) là khối ảnh lớn nhất còn lại – hạ 256 tiết kiệm ~28 MB nhưng đổi độ nét, chưa làm (chờ nhóm).
  - Test: xuất gói + nạp lần lượt 11 màn từ gói (`--main-pack`), `check_export.py` OK cả 2 preset.

- **2026-12-10** – **B1 xong** (nhánh `perf/game-optimization`, CHƯA commit):
  - Nguyên nhân khựng lớn nhất: renderer Compatibility biên dịch shader lúc vật được vẽ lần đầu. Bộ đệm shader trống
    (bản web LUÔN trống – WebGL không lưu shader đã biên dịch; trình duyệt có thể tự lưu một phần) → khung đầu đứng:
    Rừng 23,5 s · Sa mạc ~18 s · Đầm lầy 13 s (+ khựng 2,5 s giữa chừng) · Núi 7,8 s · hang Núi 5,6 s · boss Rừng 5,6 s
    · boss Rồng 7,5 s · lăng mộ Pharaoh 15,8 s (máy tính, đo bằng `warmup_probe` không vẽ trước).
  - Làm: `ShaderWarmup` (`components/perf/shader_warmup.gd`) + `Level.warmup_shaders`, che bằng màn tải
    `LoadingScreen` (`ui/loading/loading_screen.gd` – theo ảnh mẫu của nhóm: tranh cáo trên vách đá + "ĐANG TẢI... N%"
    + thanh tải vàng có dấu chân cáo; nạp màn chạy nền `load_threaded_request` khi vào từ Bản đồ thế giới và qua cổng
    `RegionTravel` – trước đây đổi scene đứng hình 3–11 s không có gì trên màn; tiến độ: nạp 0 → 30%, vẽ trước 30 →
    100%; ảnh nền 228 KB trong gói). Bản web không luồng phụ (preset Web `thread_support` = false) nạp liền một lần
    (`LoadingScreen.can_load_in_background`) – màn tải vẫn hiện trước rồi mới đứng chờ nạp; autotest `--script` cũng nạp
    liền (nạp nền headless ~0,6 s thật = 700–900 khung, quá giờ chờ của test cũ) trừ khi SceneTree có meta
    `loading_test`. Camera riêng cao 3000 m trên màn vẽ từng lô ô vuông, mỗi ô 1 vật liệu, cùng
    môi trường / mặt trời có bóng của màn; khung có đèn điểm chỉ cho Foxy / quái / mặt đất / vật trong tầm đèn điểm có
    sẵn; bỏ shader `<vùng khác>_…` (CameraOcclusionController nạp sẵn shader địa hình của mọi map); giữ vật liệu theo map
    → chết / ra Menu vào lại / map ↔ boss không biên dịch lại.
  - Thời gian màn chờ (bộ đệm trống, máy tính; "tổng" = từ lúc thêm màn tới lúc hiện): Rừng 27,9 s · Sa mạc 18,2 s ·
    Đầm lầy 19,5 s · Núi 20,6 s · hang Núi 20,2 s · boss Rừng 12,9 s · boss Rồng 12,9 s · Pharaoh 17,3 s. Khung đầu sau
    khi hiện còn 0,05–0,3 s (trước: 5–23 s). Bộ đệm đầy (bản tải về, lần vào sau): Sa mạc 1,4 s.
  - Đánh đổi: map Núi / hang chờ lâu hơn khựng cũ (8 / 6 → 20 s) vì biên dịch thêm hiệu ứng chiêu, quái đợt sau…
    – bù lại không khựng giữa trận. Chưa đo trực tiếp khựng giữa trận khi chiêu / quái hiện lần đầu.
  - Đã thử, không giữ: tắt lượt độ sâu trước (`driver/depth_prepass/enable`) – vẽ trước nhanh hơn ~15%, khung hình như
    cũ, ảnh giống nhau; không đổi vì lợi ít (GPU điện thoại Mali / Adreno / PowerVR / Apple Godot đã tự tắt). Bóng mềm →
    bóng cứng (`soft_shadow_filter_quality` 0): nhanh hơn ~20% nhưng đổi hình – chờ nhóm quyết nếu cần.
  - Test: `tests/shader_warmup_autotest.gd` 15 / 15 (headless + có cửa sổ); `tests/loading_screen_autotest.gd` 23 / 23
    (menu → map Rừng: nạp chạy nền + vẽ trước dưới màn tải, game dừng, nuốt phím; qua cổng sang boss rồi quay về map đang
    giữ – không vẽ lại); chạy có cửa sổ (máy tính): menu → Rừng ~20 s (nạp scene ~8,7 s + vẽ trước), Rừng → boss
    ~2,3 s; `death_fall`, `ingame_options`, `forest_region_dialogue` PASS, `mountain_boss_gate` 15 / 15,
    `mountain_caves` 105 / 105; `region_travel` (2 FAIL) và `progression` (3 FAIL) đúng các lỗi có sẵn (xem "Test
    đang lỗi từ trước"); `check_export.py` OK cả Web lẫn Windows.
- **2026-12-10 (chiều)** – Điều khiển cảm ứng (A4), nén ảnh điện thoại (A1), preset "Web Mobile", thử máy thật (A5).
  Chưa commit.
  - **A4**: `ui/touch/` – `TouchControls` (joystick `TouchStick` + nút `TouchButton`, bố cục trong `touch_controls.tscn`
    theo bản mẫu của người dùng, không có nút Tương tác) + `TouchHost` (HudHost tạo khi `TouchHost.wanted()`: web
    Android / iOS, `?touch=1`, `-- touch`). Joystick → action theo độ mạnh, nút → `InputEventAction`, giữ Chém =
    `Foxy3D.touch_attack_held` (Hold); đang chơi tắt giả lập chuột từ chạm (không thì chạm nào cũng thành chém);
    `Foxy3D.touch_mode` bỏ đọc chuột trái thẳng (`is_hold_attack_input`); HUD đổi bố cục (`set_touch_layout`); trận
    Rồng vuốt nửa phải màn hình xoay camera (group `touch_look`); `GameManager.toggle_inventory()` / `open_pause_menu()`.
    6 icon SVG mới. Chi tiết: CLAUDE.md "Điều khiển cảm ứng".
  - **A1**: `import_etc2_astc=true` → import lại 39 s, 555 / 555 ảnh nén VRAM có thêm bản `etc2` (559 file `.import`
    đổi). Preset "Web Mobile" (`for_mobile` bật, `for_desktop` tắt, cùng `exclude_filter`, `head_include`: chạm lần đầu →
    toàn màn hình + khóa ngang). Gói điện thoại: `index.pck` **131,5 MB** (chỉ ETC2, không S3TC) – bằng bản máy tính
    (ETC2 ≈ S3TC về dung lượng), wasm 39,5 MB. `check_export.py` OK cả "Web" lẫn "Web Mobile".
  - Ô FPS (`components/perf/fps_overlay.gd`, `?fps=1` / `-- fps`): FPS, khung chậm nhất, draw call, độ phân giải 3D, VRAM.
  - **Máy thật** (REDMI Note 15 Pro, Chrome 158; máy chủ tĩnh trên máy tính + `adb reverse tcp:8060 tcp:8060` →
    `http://localhost:8060/index.html?fps=1`): mở được, màn tiêu đề 49 FPS; vào map Rừng mất **~1 phút 50 giây** (tải
    gói + nạp scene đồng bộ + vẽ trước shader – lúc nạp, thanh tải đứng ở 0% vì không có luồng phụ); trong màn ở mức Vừa
    (3D 1092 × 518) **9 FPS / 563 draw call**, mức Thấp (3D 819 × 388) **17 FPS / 349 draw call**; VRAM ~232 MB; RAM
    Chrome ~375 MB (RSS). Joystick + nút chạy đúng trên máy (người dùng tự chơi). Xiaomi chặn `adb shell input`
    (cần bật "Gỡ lỗi USB (Cài đặt bảo mật)") – chỉ chụp màn hình được.
  - Test: `tests/touch_controls_autotest.gd` 49 / 49 (mới); `hud_feedback`, `hud_acceptance` 337 / 337,
    `ingame_options` PASS; `game_ui` còn đúng 1 lỗi cũ (đã sửa test chờ màn tải đóng – trước đó chờ cứng 20 khung, hụt
    0,3 s mờ của màn tải B1); `foxy_3d` 343 / 4 FAIL có sẵn; `ui_acceptance` lỗi cũ.

- **2026-12-10 (tối)** – Sửa tụt FPS trên điện thoại (phần chính của A3). Chưa commit.
  - **Đo trước** (máy thật, map Rừng ở điểm xuất phát, `PerfBench`, mức Thấp 3D 1366 × 648): ~17,5 FPS / 53–55 ms – script
    ~7 ms, vật lý ~10 ms (3,4 bước 60 Hz / khung, ~3 ms / bước), render CPU ~7 ms, 433 draw call, 590k tam giác. Máy thử
    đang lưu mức **Cao**: 7 FPS (1339k tam giác, 723 draw call); Vừa 10 FPS.
  - **Không phải do độ phân giải**: 3D ×0,25 hoặc dpr 2,81 → 1,5 không nhanh hơn. **Cây** là phần lớn nhất (ẩn nhóm
    `Forest` 18 → 27 FPS): tán lá ~9 ms (thay tán bằng 1 lá, giữ draw call → −7 ms ⇒ tốn ở số đỉnh lá, không phải tô
    điểm ảnh; lá đặc không alpha chỉ −1 ms), thân ~2 ms; ở Vừa / Cao bóng cây vẽ lại cả tán (tắt bóng cây: −258 draw
    call, −640k tam giác). Bộ làm mờ vật che camera (`CameraOcclusionController`) ~0,8 ms / khung trên máy tính
    (trên điện thoại ~3 ms). Dừng quái / dừng Gameplay / tắt hạt: không đổi.
  - **Đã sửa**:
    - `SettingsManager`: `is_mobile()` (web Android / iOS, Android / iOS; thử: `?mobile=1`, `-- mobile=1`); điện thoại
      mặc định mức Thấp, khóa lưu riêng `graphics_quality_mobile`; vật lý 30 Hz + `Engine.max_fps` 30; Vừa / Cao trần
      720 dòng (`MOBILE_MAX_RENDER_HEIGHT`).
    - `ForestTree`: điện thoại (mọi mức) + mức Thấp (máy tính) dùng tán rút gọn `low_canopy()` – tán kiểu mới đầy → tán
      nhẹ, rồi giữ 1/3 số lá phóng ×1,45 (`decimate_canopy`, dùng chung theo mesh nguồn); điện thoại: cây không đổ bóng.
      Đổi mức đồ họa giữa chừng → cây đổi tán ngay (`graphics_changed`). Ảnh so sánh: gần như không khác.
    - `CameraOcclusionController.check_interval` 0,1 s: dò vật che 10 lần / giây thay vì mỗi khung (độ mờ vẫn chuyển
      mỗi khung). `ForestMood`: chỉ ghi Environment / tia nắng khi giá trị đổi (trước ghi ~10 thuộc tính mỗi khung).
    - Đếm theo bước vật lý quy theo `Engine.physics_ticks_per_second`: `ForestEnemy._react_first` (0,25 s),
      `Foxy3D` trần Nộ mỗi khung vật lý.
  - **Đo sau** (máy thật, cùng chỗ): mặc định (Thấp) **22,8 FPS / 42–44 ms** – script 4,6, vật lý 4,0 (1,3 bước),
    render CPU 7,4, 434 draw call, 302k tam giác; Vừa (3D 1518 × 720) **17–19 FPS** (trước 10), 465 draw call, 413k.
    Ẩn cây còn +5 FPS (Thấp) / +8 FPS (Vừa); ẩn hết chạm trần 30 FPS. Thời gian vào map trên máy ~2 phút 20 giây (chưa
    đụng tới).
  - Còn lại: GPU / trình duyệt ~25 ms / khung – có vẻ theo **số draw call** (ẩn cây −184 draw call ≈ −8 ms) → hướng tiếp:
    gộp cây thành MultiMesh theo ô trên điện thoại (phải giữ làm mờ cây che camera).
  - Test: `forest_v2_autotest` 15 / 16 (`wolves` lỗi có sẵn – đếm 4 con trong `NightWolves` vì sói tru gọi thỏ làm con
    của nhóm; không do đợt này), `weapon_react` PASS, `touch_controls` 49 / 49, `ingame_options` PASS; `foxy_3d`
    343 / 4 FAIL, `game_ui` 1 FAIL, `ui_acceptance` – đúng các lỗi có sẵn. Giả lập điện thoại trên máy tính
    (`-- bench=0 q=1 mobile=1 trees=1`): 85 cây trong khung, cả 76 tán (kể cả cây kiểu mới) đã rút còn ~945 tam giác.

- **2026-12-10 (khuya)** – Gộp cây thành MultiMesh trên điện thoại (A3). Chưa commit.
  - `TreeBatcher` (`components/perf/tree_batcher.gd`): `Level._ready` → `batch_level` (chỉ điện thoại); mỗi node cha chứa
    `ForestTree` một bộ gộp, ẩn hình từng cây, mỗi kiểu (mesh + vật liệu – map Rừng 38 kiểu) 1 MultiMesh. Chỉ gộp cây
    trong khung hình: ô 8 m tính sẵn lúc vào màn (dựng ~0,4 s trên máy), camera dời > 1,5 m thì thử từng ô với hình chóp
    nhìn (nới 2,5 m), chỉ nạp lại bộ đệm của kiểu có ô thay đổi (máy thật: chọn ô 1,4 ms, nạp hết 3,2 ms). Gộp cả rừng
    một lần thì GPU vẽ mọi bản sao; ô 16 m thêm ~20% tam giác, ô 4 m chỉ bớt ~2% mà thử nhiều ô hơn → giữ 8 m. Shader lá
    (`tree.gdshader`: billboard + màu theo `MODEL_MATRIX[3]`) chạy đúng với MultiMesh – ảnh chụp giống hệt.
  - Không bật trên máy tính vì: cây ngoài khung hình không đổ bóng, thân cây không mờ khi che Foxy (tán lá vốn không mờ).
  - **Đo trên máy thật** (mức Thấp, điểm xuất phát): gộp ~24 FPS / 40–42 ms, 272 lần vẽ, 360k tam giác; bỏ gộp 20,6–23 FPS
    / 42–48 ms, 433 lần vẽ, 302k tam giác (render CPU 8,5 → 6,6 ms). Ẩn cả rừng giờ chỉ nhanh thêm ~3 ms (trước gộp ~8).
  - **Không phải do độ phân giải** (lần 2): ép khung vẽ trình duyệt về tỉ lệ điểm ảnh 1,5 (`?dpr=1.5`, 1215 × 576) – vẫn
    ~24 FPS; 3D ×1,0 cũng vậy.
  - **Phần còn lại** (cặp trước / sau, máy thật): ẩn `Gameplay` −157 lần vẽ, 42 → 33 ms (lớn nhất); ẩn `Decor` −39 lần
    vẽ, 39 → 36 ms; `Terrain`, `Water` không đổi.
  - Test: `tests/tree_batcher_autotest.gd` 23 / 23 (mới – headless + có cửa sổ); `forest_v2_autotest` 15 / 16 (`wolves` lỗi
    có sẵn).

- **2026-12-10 (đêm)** – Gộp mesh bụi gai (A3, nhóm Gameplay). Chưa commit.
  - **Máy đo trên điện thoại vào map ở checkpoint đã lưu** (máy thử: `Checkpoint05` – cửa Rừng trăng), không phải điểm
    xuất phát như trên máy tính → mọi số "trên máy thật" từ 2026-12-10 (tối) là đo ở cửa Rừng trăng. Máy tính đo cùng
    chỗ bằng `at=Checkpoint05`.
  - Tách nhóm trên máy thật (`split=Gameplay`): 157 lần vẽ "của Gameplay" gần như toàn bộ là MỘT bụi gai
    `Z4_RungTrang/ThornGate_MazeOut` (144) – `ThornHedge` dựng từ ~72 khối trụ thân + gai, mỗi khối 1 lần vẽ, ×2 vì
    viền sáng tương tác (`material_overlay` của InteractHighlight). Cả map có 3 bụi gai (WolfBridge 144 khối, MazeIn /
    MazeOut 72); vật nhiều mesh khác: tháp canh H2 254, mạng rễ 59, bác thợ rèn 49, đèn lồng lối chính 30.
  - Sửa: `MeshMerge` (`components/perf/mesh_merge.gd`) gộp khối tĩnh theo vật liệu; `ThornHedge._ready` gộp `Visual`
    trước `super()` và bật `depth_draw_mode` ALWAYS cho vật liệu (trong suốt – gộp rồi không còn xếp xa → gần, gai phía
    trước bị thân vẽ đè; ảnh chụp sau khi sửa giống hệt bản cũ).
  - **Đo trên máy thật** (cửa Rừng trăng, mức Thấp, 2 lượt nạp riêng – gộp / `nomerge=1`): số lần vẽ 272 → 132, render
    CPU 6,6–6,8 → 4,9–5,3 ms, nhưng FPS gần như không đổi (~22, trung vị 37–42 ms so với 42 ms). Sau khi gộp, ẩn cả
    Gameplay chỉ bớt 17 lần vẽ mà vẫn nhanh hơn ~4 ms (script + vật lý ~1,2 ms, phần còn lại không đo được); ẩn `Decor`
    (−39 lần vẽ, −58k tam giác) nhanh hơn ~6 ms → **số lần vẽ không còn là chỗ nghẽn**; nghi xử lý đỉnh (shader cỏ /
    lá có gió) + CPU.
  - Test: `forest_v2_autotest` 15 / 16 (`maze` – cổng gai mê cung chặn ban ngày, qua được ban đêm – PASS; `wolves` lỗi
    có sẵn), `tree_batcher_autotest` 23 / 23.

- **2026-12-10 (khuya, rà soát 60 FPS)** – Yêu cầu mới: ≥ 60 FPS, mượt trên web điện thoại (chỉ web). Đo trên máy thật
  (bảng ở mục "Yêu cầu 60 FPS…"): màn trống + ẩn HUD 16–17 ms (sát trần 60), HUD ~8 ms, vật lý ~4 ms / bước, vẽ 3D
  15–18 ms. Máy đo trên điện thoại chạy ở mức người chơi đang chọn nếu không có `q=` – lượt đo 2026-12-10 (khuya, b=21/22)
  là mức **Cao** (người dùng vừa chọn khi chơi thử): vẽ 24 ms, ~19 FPS. 4 map trên máy tính (giả lập điện thoại, mức
  Thấp, chỗ xuất phát): Rừng 139 lần vẽ / 247k tam giác / 23k node; Sa mạc 184 / 113k / 10k (101 node `_process`, 35 đuốc);
  Đầm lầy 364 / 264k / 7k (76 node vật lý); Núi 184 / 177k / 5k.
  - **Sửa lỗi**: `HudFeedback` (node thẳng dưới CanvasLayer, `size` = 0) so `size.y != _h` luôn đúng → `_layout()` mỗi
    khung (đặt lại vị trí + cỡ chữ cả cụm túi đồ / nút kỹ năng / dòng nhặt đồ / tiêu đề / cảnh báo) – 0,9 ms script trên
    điện thoại, chưa kể vẽ lại chữ. Giờ so cùng chiều cao `_layout` dùng: 50 lần `_process` 0,17 ms trên máy tính (trước
    0,07–0,14 ms / lần). Test: `hud_feedback` 28 PASS, `touch_controls` 49 / 49, `hud_acceptance` 337 / 0.

- **2026-12-10 (khuya, tam giác ở đâu)** – Có dùng bộ đếm thời gian GPU (máy đo in `gpu` nếu có – máy tính có, Chrome
  điện thoại không). Máy tính dùng **Intel UHD Graphics** (GPU tích hợp): mức Thấp 65–75 FPS (GPU 10,9 ms), Vừa 31–39 FPS
  (GPU 24–30 ms, 1,29 triệu tam giác), Cao 33 FPS – 60 FPS trên PC hiện chỉ đạt ở mức Thấp với GPU loại này.
  - **Máy tính, mức Vừa, cửa Rừng trăng** (ẩn từng nhóm): cây (`Forest`) 1288k → 315k tam giác, GPU 23,5 → 13,8 ms; tắt
    bóng cây −613k, GPU −3 ms; tán 1/3 −706k, GPU −5,6 ms; Landmarks (2 cổ thụ) −66k; Decor −56k, GPU −3 ms; Terrain
    −95k, ~0; Gameplay −10k; Water 0 tam giác, GPU −0,8 ms → **trên PC tam giác của cây là chính**.
  - **Điện thoại, mức Thấp** (chỗ checkpoint đã lưu, 242k tam giác): độ phân giải 3D ×0,4 không nhanh hơn, ×0,8 chậm hơn
    nhiều (vẽ 17 → 29 ms); **nước (`Water`, 1 lần vẽ, ~2k tam giác) ẩn đi: vẽ 17,3 → 4,7 ms, khung 41 → 36 ms** –
    `flow_water.gdshader` đọc `hint_depth_texture` + `hint_screen_texture` (có mipmap) → mỗi khung chép bộ đệm độ sâu
    + màu và dựng mipmap; cây −132k tam giác ~−3,6 ms; Decor −45k ~−1,6 ms; Terrain −33k ~−0,6 ms; HUD vẫn ~7 ms (sau khi
    sửa HudFeedback) → **trên điện thoại tam giác không phải thủ phạm chính**: đọc lại bộ đệm màn hình (nước) và HUD 2D
    tốn hơn. Shader khác cũng đọc bộ đệm: `fire_glow` (ánh lửa chậu / lửa trại), `swamp_mist`, `sea_water`,
    `screen_vfx_overlay` (lớp hiệu ứng màn hình).

- **2026-12-10 (khuya, mục tiêu điện thoại ≥ 45 FPS, PC 60 FPS – người dùng chốt)** – Đợt 1: nước nhẹ + HUD + tán ở mức
  Vừa. Chưa commit.
  - **Nước bản nhẹ cho điện thoại** (`flow_water_lite.gdshader` – xem CLAUDE.md "Đọc lại bộ đệm màn hình…"): không đọc
    bộ đệm độ sâu / màn hình; độ sâu lấy từ màu đỉnh do `FlowWater` ghi lúc dựng (tra `ForestTerrain.height_any` – bảng
    địa hình mới trong `forest_terrain.gd`). Ảnh suối chỗ xuất phát: lòng suối xanh + viền bọt dọc bờ gần như bản đầy đủ,
    hơi tối hơn.
  - **HUD**: `TouchButton` chỉ vẽ lại khi đang nhấp nháy (trước: ~12 nút vẽ lại mỗi khung – lúc đo nút bị ẩn nên chưa
    thấy trong số); `HudFeedback` (đợt trước).
  - **Mức Vừa dùng tán 1/3** (`ForestTree._low_quality`: Thấp + Vừa + điện thoại).
  - **Đo máy thật** (mức Thấp, bỏ khóa 30, cùng chỗ với lượt trước): trung vị khung 38–41 → **33 ms**, vẽ (CPU) 17 →
    4–5 ms, FPS trung bình 23–25 → 25–27; ẩn nước không còn nhanh hơn (trước −12 ms). Phần còn lại: ẩn cây 33 → 27 ms,
    ẩn trang trí 33 → 29, ẩn HUD 33 → 28; màn trống + ẩn HUD 16 ms. Trung vị đứng đúng 33 ms → khung hình đang bị nhịp
    60 Hz của trình duyệt làm tròn (mỗi khung chờ tới lần làm tươi kế tiếp): chỉ có 60 / 30 FPS hoặc xen kẽ – muốn
    "45 FPS" thì phần lớn khung phải xong dưới 16,7 ms.
  - **PC mức Vừa** (Intel UHD, 1920 × 1080): 31–39 → **44–50 FPS**, GPU 23–30 → 17–19 ms, 1,29 triệu → 582k tam giác.
  - Test: `water_edge` 9 PASS, `forest_v2` 15 / 16 (`wolves` lỗi có sẵn), `shader_warmup` 16 PASS, `tree_batcher` 23 / 23.

- **2026-12-10 (khuya, đợt 2 – HUD / cây trên điện thoại)**. Chưa commit.
  - Đo tách (máy thật, mức Thấp, bỏ khóa 30): **bật nút cảm ứng +124 lần vẽ, khung 34 → 39 ms** (mọi lượt đo trước
    đều ẩn nút – máy đo khóa Foxy → TouchHost ẩn nút; nay có `touchvis=1`); avatar HUD (`clip_children`) ~4 ms; tán cây
    gộp ~4 ms; thân −1 ms; cỏ / hoa / dương xỉ ~0.
  - Sửa: `TouchButton` vẽ đĩa / viền / vòng tiến độ / nhịp sáng bằng 1 shader (`touch_button_disc.gdshader`) – bộ nút
    +124 → +49 lần vẽ; avatar cắt tròn bằng shader mặt nạ khi ở bố cục cảm ứng (`CircularFrameWidget.shader_mask`);
    điện thoại giữ 1/5 lá (`ForestTree.MOBILE_KEEP` 5, phóng ×1,8) – ảnh gần như không đổi nhưng tán vẫn ~3 ms (lá to
    hơn → tô nhiều điểm ảnh hơn; lá cắt viền tắt early-Z).
  - **Đo sau** (nút cảm ứng hiện, như chơi thật): trung vị **31 ms** (trước đợt 2: 36; trước khi sửa nút: 39), FPS trung
    bình ~25–26; ẩn avatar không còn nhanh hơn; ẩn HUD 31 → 28; ẩn tán 29 → 26 (FPS trung bình 28 → 39); màn trống +
    ẩn HUD 16 ms. Khóa 30 (như chơi thật) cũng trung vị 31 ms.
  - Test: `touch_controls` 49 / 49, `hud_feedback` 28, `hud_acceptance` 337 / 0, `hud_autotest` 478 / 0, `tree_batcher`
    23 / 23.

- **2026-12-10 (đêm, giữ 30 FPS đều)** – Người dùng: "chạy ổn định trên 30 FPS, ít tụt", rồi làm đợt 3. Chưa commit.
  - `dist=15` (khóa 30, nút cảm ứng hiện): đứng yên 24 FPS, p50 33 / p90 63 / p99 89 ms, 45% khung > 34 ms – khung xen
    kẽ ~33 / ~60 ms; khung chậm không tốn thêm script / vật lý / vẽ CPU, phần "còn lại" 17 → 38 ms → **CPU chờ GPU**.
  - Thử phía GPU (bỏ khóa, lượt sạch b=31 / 34 / 35): 3D ×0,45 FPS 25 → 33, p90 61 → 34; ẩn tán p90 → 29–31, FPS
    37–38; tán đặc (không cắt viền) p90 66 → 39; ẩn địa hình 25 → 28; lá bản không tính đèn (`tree_mobile.gdshader`)
    chỉ +1 FPS → **nghẽn ở số điểm ảnh phải tô** (lá cắt viền tô chồng nhiều lớp), không ở tính đèn.
  - Lượt khung game 2278 × 765 (trình duyệt hiện thanh địa chỉ – người dùng đang dùng máy): 34–35 FPS, p90 32 → ít điểm
    ảnh hơn ~30% là giữ được 30 FPS.
  - Áp cho điện thoại: mức Thấp 3D ×0,5 (`SettingsManager.MOBILE_LOW_SCALE`), lá ×1,45 (`ForestTree.MOBILE_GROW`), tán lá
    bằng `tree_mobile.gdshader`. **Chưa đo xác nhận trên máy** (máy bận) – lượt tới: `dist=15` khóa 30 + `touchvis=1`.
  - Test: `tree_batcher` 23 / 23, `touch_controls` 49 / 49, `ingame_options` PASS, `forest_v2` 15 / 16 (`wolves` có sẵn).

- **2026-12-10 (đêm, xác nhận 30 FPS)** – Máy rảnh, đã đóng mọi tab game, pin ~40,7°C (đang sạc). Lượt `b=40` (khóa 30,
  nút cảm ứng hiện, mức Thấp 3D ×0,5, lá ×1,45, lá bản nhẹ): **đứng yên 29,4 FPS, p50 33 / p90 35 / p99 38 ms, 0% khung
  > 50 ms; đang chạy vòng 29,4 FPS, p90 35 / p99 42, 0% > 50 ms** (trước: 24 FPS, p90 63, 26% > 50 ms). Bỏ khóa: 33–34 FPS.
  - Lưu ý: khung game 2278 × 765 (tab mở bằng lệnh không vào được toàn màn hình – chơi thật chạm lần đầu thì toàn màn
    hình 2278 × 1080, nhiều điểm ảnh hơn ~40%) → chưa đo trường hợp toàn màn hình.
  - Còn vài cú giật đơn lẻ 215 / 462 ms mấy giây đầu (đứng yên lẫn đang chạy) – nghi vật liệu tạo bằng code lúc chạy (vòng
    báo đòn của quái…) chưa được vẽ trước → biên dịch shader lần đầu xuất hiện. Đưa vào đợt 3.

- **2026-12-11 (đợt 3: giật lẻ, trận đánh, mặt đất)** – chưa commit.
  - **Giật lẻ 215 / 462 ms**: vật liệu tạo bằng code (`StandardMaterial3D.new()`) và vật lần đầu lọt vào tầm một đèn điểm →
    biên dịch thêm shader giữa lúc chơi. Sửa: danh mục `data/perf/runtime_materials.tres` (58 tổ hợp, 193 script) cho
    `ShaderWarmup` vẽ trước; điện thoại mức Thấp: đèn điểm không chiếu lên vật nào (`SettingsManager.point_lights_off`).
    Ảnh đêm Rừng trăng: đèn lồng / trụ lưu vẫn sáng, mất vầng xanh hắt xuống đất.
  - **Trận đánh** (`fight=10`, máy tính giả lập điện thoại, mức Thấp): nguồn lần vẽ là hàng trăm mảnh tia lửa / máu, mỗi mảnh 1
    mesh + 1 vật liệu, và thân quái 5–10 bề mặt × 3 lớp. Sửa: `FxBatch`, `EnemyBody`, bão kiếm 30 kiếm = 3 MultiMesh.
    **Lần vẽ giữa trận Kiếm / Quạt / Súng / Búa 489 / 412 / 436 / 278 → 161–199; đỉnh 899 → 253; khung > 50 ms
    9–24% (Súng tới 56%) → 0–1%.** So ảnh quái cũ – mới gần như trùng. Còn 2–3 khung giật 90–180 ms ở lần đầu phản đạn /
    đạn cường hóa.
  - **Mặt đất bản nhẹ cho điện thoại** (map Rừng, boss Rừng, Đầm lầy): `forest_terrain_lite` (+ `_fade_lite` khi mờ che Foxy),
    đọc ảnh 4 lần / điểm thay vì 9 (mép vách 4 thay vì 13). Ảnh gần như không đổi. **Lợi bao nhiêu thì chưa biết** – máy tính không
    nghẽn ở đây (27,6 FPS cả hai), phải đo trên điện thoại (`terrainlite=0` và `1`).
  - `ShaderWarmup`: mỗi máy chỉ vẽ trước bản shader của mình (`PC_SHADERS` / `MOBILE_SHADERS`).
  - **Vật lý**: 600 bước đo bằng thời gian thật = 1,2 ms / bước (cả script); tắt lần lượt từng nhóm của `Gameplay` chỉ đổi ≤ 0,2 ms
    (nhiễu) → không sửa gì.
  - Test: `shader_warmup` 16, `enemy_lab` 42, `invaders` 105, `weapon_react` 26, `enemy_solid` 33, `movesets` 79,
    `mountain_enemies` 69, `combat_vfx` 17, `rhino_beetle` 10 (sửa test theo thân gộp), `tree_batcher` 23, `touch_controls` 49,
    `ingame_options` 19, `loading_screen` – đều đạt; `foxy_3d` 343 / 4 FAIL (chạy trên commit `1d624e9` chưa sửa: y hệt 4 mục đó).
  - **Chưa đo trên điện thoại** (máy đang được dùng). Lượt cần chạy: `dist=15`, `fight=12`, `terrainlite=0` so với `1`, toàn màn hình.

- **2026-12-11 (chiều) – lúc đánh trên điện thoại: hết đứng hình do shader, vào màn 150 → 40 s** (commit `5fe69ac`)
  - **Chờ GPU mỗi khung**: lúc đưa hình lên màn, mã emscripten hỏi `getParameter(SCISSOR_TEST)` – Chrome phải chờ GPU xong hết mới
    trả lời (~18 ms / khung lúc đánh). Đổi thành `isEnabled` (cùng giá trị, không chờ).
  - **Biên dịch shader khi cần**: Godot dựng 5 chương trình / shader dù chỉ dùng 1–2 (~0,8 s / shader trên máy thử; map Rừng 642
    chương trình). `tools/web/gl_lazy.js` ghi nhớ mã, tới lần vẽ đầu mới biên dịch: 174 / 641 chương trình, 11–13 s thay vì ~131 s.
    Nhúng vào `html/head_include` của cả "Web" lẫn "Web Mobile" bằng `python tools/web/embed_head.py` (sửa file js thì chạy lại).
    Lượt `cold=1` (Chrome không lấy được shader đã lưu) vẫn ~41 s. Ảnh chụp bật / tắt trên điện thoại nhìn giống nhau.
  - **Danh mục vật liệu sai**: ResourceSaver bỏ `emission_enabled` khi vật liệu UNSHADED → vẽ trước nhầm bản; sửa bằng `hidden_props` +
    `restore()`. Script tạo shader từ chuỗi khai `static func warm_materials()` (tia sét Búa, Rồng Gió, quầng sáng hỗ trợ).
  - Giảm vật lý lúc đánh: xem P2. Máy tính, bước có 4 quái 7,1 → 5,4 ms; lúc bắn Súng 12,1 → 4,5 ms.
  - Đo điện thoại (`fight=12`, toàn màn hình, khóa 30 FPS; vòng 1 / vòng 2):

    | Lượt | Vào màn | Kiếm | Quạt | Súng | Búa | Khựng lâu nhất |
    |---|---|---|---|---|---|---|
    | Trước (b=63) | – | 18,8 / 20,3 | 22,5 / 24,4 | 19,4 / 22,4 | 23,7 / 23,7 | 917–1.796 ms |
    | + không chờ GPU (b=66) | ~150 s | 23,5 / 30,1 | 30,0 / 30,1 | 25,1 / 30,1 | 25,3 / 29,9 | 1.720 ms |
    | + biên dịch khi cần (b=70) | 39,5 s | 28,9 / 27,7 | 30,0 / 29,9 | 26,7 / 30,1 | 27,6 / 30,0 | 241 ms |
    | bản xuất, `cold=1` (b=73) | 41,7 s | 25,2 / 21,8 | 22,4 / 26,6 | 28,3 / 29,8 | 19,6 / 28,8 | 391 ms |
    | bản xuất, `cold=1` (b=74) | 40,2 s | 29,4 / 28,5 | 24,7 / 30,1 | 29,9 / 28,2 | 28,6 / 26,6 | 236 ms |
    | bản xuất, `cold=1` (b=75) | 41,0 s | 26,8 / 23,3 | 26,4 / 29,5 | 29,8 / 29,4 | 27,5 / 25,4 | 326 ms |
    | bản cuối, máy nóng 41 °C (b=80) | 47,6 s | 24,6 / 29,8 | 25,9 / 28,0 | 22,8 / 28,7 | 28,6 / 26,6 | 340 ms |
    | bản cuối, máy nóng 41 °C (b=81) | 47,6 s | 24,0 / 19,3 | 23,8 / 29,3 | 20,9 / 29,4 | 24,2 / 26,8 | 315 ms |

    **Chưa đều 30**: còn dao động 20–30 giữa các vòng, CHƯA rõ nguyên nhân (mọi phần của khung cùng chậm; không phải shader – không còn
    chương trình nào biên dịch sau khi vào màn; cho Chrome lưu wasm đã tối ưu cũng không khác; máy 38–40 °C). Khựng 150–390 ms còn lại
    phần lớn trùng lúc bài đo tạo quái mới giữa trận – map thật đặt quái sẵn.
  - Sửa tán lá điện thoại đen từng mảng (lỗi của `tree_mobile.gdshader` đợt trước: không lật pháp tuyến cho mặt sau lá) – tính sẵn ánh
    sáng 2 mặt ở đỉnh, chọn bằng `FRONT_FACING`, `m_gain` 0,9.
  - Bản web PC: đã xem trong trình duyệt (map Rừng, mức Vừa, đánh quái) – hình đúng, không lỗi console; CHƯA đo tốc độ (khung trình
    duyệt lúc thử bị ẩn, chỉ vẽ ~1 khung / giây).
  - Bỏ khóa 30 (`nocap=1`, `dist=12`), mặt đất nhẹ / đầy đủ đo xen kẽ: đứng yên 41,0 / 39,2 rồi 38,7 / 35,9 FPS · chạy 42,3 / 39,8 rồi
    40,5 / 36,4 → bản nhẹ hơn ~2–4 FPS. **Mốc 45 FPS chưa đạt** (đi lại ~39–42; lúc đánh chưa đo bỏ khóa).
  - Test: `foxy_3d` 343 / 4 FAIL (4 mục cũ), `weapon_react` 26, `enemy_solid` 33, `combat_vfx` 17, `enemy_lab` 42, `invaders` 105, `movesets` 79,
    `mountain_enemies` 69, `forest_boss` 45, `endless_combat_modifier` 112, `shader_warmup` 16; `check_export` đạt cả 2 preset web.

- **2026-12-11 (cuối chiều) – sửa 2 lỗi cảm ứng người dùng báo khi chơi thử**
  - Nút Chém "cứ tụ lực, không đánh được": chạm > 0,14 s (ngưỡng giữ chuột) là vào Hold, thả sớm thì về Idle, không ra nhát nào. Ở
    `touch_mode` giờ chém trọn nhát 1, còn giữ mới tụ lực (`attack.gd`).
  - Đế joystick trượt theo ngón tay: giờ đứng yên khi kéo (`stick_home_reach`, bỏ `stick_follow`).
  - Tìm thêm khi viết test: trình duyệt nuốt tín hiệu nhấc ngón thì ngón đó chết luôn → lần chạm sau tự nhả nút cũ.
  - Test `touch_controls` 63 (thêm chạm 100 / 200 / 300 ms × Kiếm, Quạt, Búa). Máy thật: 3 lần chạm 200 ms → 3 nhát chém; kéo xa → đế đứng
    yên; giữ 1,8 s → nhát 1 rồi tụ lực + tung đòn. Công cụ: `?bench=0&play=1` = vào map chơi tự do, ghi trạng thái Foxy vào tiêu đề tab.

- **2026-12-11 (tối) – lỗi "không đánh được, cứ tụ lực" trên điện thoại: nguyên nhân gốc** (người dùng chơi lại xác nhận đã ổn)
  - Máy ghi `?trace=1` bắt được đúng lúc lỗi: nút Chém nhận đủ, bước vật lý không thấy `attack` lần nào. Chạm qua lời thoại / lia camera /
    Cài đặt → giả lập chuột trái; game chạy tiếp, tắt giả lập lúc ngón chưa nhấc → chuột trái giả kẹt "đang giữ" mãi.
  - Sửa: `TouchHost._stop_mouse_emulation()` báo nhấc mọi ngón rồi mới tắt. Test `touch_controls` 71 (4 mục trượt trên bản chưa sửa).
  - Trang Web Mobile vào lại toàn màn hình ở cú chạm kế khi đã thoát ra (ngoài toàn màn hình nút nhỏ 30%, dễ bấm trượt).

- **2026-12-11 (đêm) – tụt FPS khi đánh quái / tung chiêu / bị đánh**
  - Đo trên REDMI, map Rừng, mức Thấp, bỏ khóa 30 (`acts=1&nocap=1`), cùng một chỗ đứng; FPS trung bình · khung lâu nhất (trước → sau):

    | Lúc | FPS | Khung lâu nhất |
    |---|---|---|
    | Đứng yên | 40 → 42 | 49 → 98 ms |
    | Máu thấp | 33 → 39 | 70 → 60 ms |
    | Bị đánh liên tục | 38 → 43 | 59 → 48 ms |
    | Chém Kiếm + 4 quái | 30 → 41 | 101 → 82 ms |
    | E Kiếm + 4 quái | 26 → 39 | 133 → 74 ms |
    | Chém Quạt + 4 quái | 34 → 36 | 68 → 74 ms |
    | Chém Súng + 4 quái | 32 → 39 | 76 → 51 ms |
    | R Súng | 32 → 34 | 328 → 130 ms |
    | Chém Búa + 4 quái | 27 → 34 | 88 → 72 ms |
    | E Búa + 4 quái | 31 → 36 | 79 → 67 ms |
    | R Búa | 34 → 38 | 234 → 113 ms |

    R Quạt 40 → 35 nhưng lần đo trước Foxy đứng chỗ khác (ít vật hơn) – không so được. Mỗi bên mới đo 1 lượt, chênh 1–2 FPS là nhiễu.
  - Nguyên nhân → sửa: lớp phủ toàn màn hình đọc lại ảnh màn hình → `screen_vfx_overlay_lite` + lưới · kiếm 19,5k tam giác (5 lớp trùng)
    → 3,6k, kiếm của bão kiếm 532 · 4 phân thân Foxy 51k tam giác → 7,7k / 1 bề mặt, súng phân thân gộp sẵn 1 lần (gộp lúc tung chiêu từng
    khựng 868 ms) · tia sét Thần Lôi dựng lại ~3.800 đỉnh mỗi khung → hình dựng sẵn · hào quang Búa / thanh máu HUD dựng lại mỗi lần ·
    quái đứng yên bỏ `move_and_slide` · tối đa 2 bước vật lý / khung trên điện thoại.
  - Test: `foxy_3d` 343 / 4 FAIL (4 mục cũ), `combat_vfx` 17, `gauge_widget` 143, `weapon_react` 26, `enemy_solid` 33, `shader_warmup` 16, `invaders`
    105, `hud` 478, `enemy_lab` 42, `movesets` 79, `touch_controls` 71; `check_export` đạt cả 2 preset web.
  - Còn lại: R Súng / R Búa khựng ~110–130 ms lúc vừa hết cắt cảnh; chém Búa + 4 quái còn 6% khung > 50 ms; các map khác chưa đo.

- **2026-12-11 (đêm, tiếp) – "đánh quái tụt về 9 FPS, bị đánh 17 → 13 FPS" ở mức Thấp** (commit `9c3deaa`)
  - **Ô FPS đo sai lúc khựng đòn**: lấy `delta / time_scale`, lúc khựng (time_scale 0,08 trong 65–130 ms) ra 1–13 FPS dù game vẫn vẽ ~30 →
    `fps_overlay.gd` đo bằng đồng hồ thật. Phần lớn con số 9 là do đây; tụt thật trước khi sửa là 13–25.
  - Đo trận đánh tự động (REDMI 42–43°C, khóa 30, `fight=10`, vòng 2; trung bình · nửa giây thấp nhất):

    | Vũ khí | Trước | Sau (lượt 1) | Sau (lượt 2, kèm sửa chiêu R) |
    |---|---|---|---|
    | Kiếm | 25,5 · 21 | 29,7 · 26 | 28,3 · 23 |
    | Quạt | 28,3 · 23 | 30,0 · 26 | 29,2 · 22 |
    | Súng | 26,2 · 20 | 29,9 · 26 | 28,3 · 21 |
    | Búa | 23,0 · 16 | 29,8 · 25 | 25,9 · 18 |

    Chênh giữa 2 lượt "sau" là máy nóng + trận đánh ngẫu nhiên (lượt 2 không thêm việc gì cho đòn thường).
  - Nguyên nhân → sửa (đòn thường): vệt chém dựng bằng ImmediateMesh từng đỉnh (Búa 6,1 ms / khung trên máy) → mảng + ArrayMesh, nhanh
    3–8 lần · dò vật che / vật sáng viền loại sớm theo khoảng cách, dò thưa hơn trên điện thoại · hố nứt Búa 67 mảnh rời → 1 mesh + `FxBatch`
    · sóng gió, lốc Quạt, hố nứt dựng lại lưới mỗi lần tung → giữ trong `WindVfxHelpers` và dựng sẵn lúc vào màn · đá chắn của Búa nạp lại
    scene từ đĩa mỗi lần → `preload` · SFX nạp hết lúc màn tải · đồ trang trí gộp mesh (Bác Thợ Rèn 48 → 8 lần vẽ, đền, bậc thang).
  - **Chiêu R** (`acts=1&actsel=R&actsec=15`):
    - Quạt đứng hình **1,2 s** lúc hết cảnh cắt: `CameraOcclusionController` coi con rồng là vật che và dựng lưới 326.890 tam giác (đọc ngược
      từ GPU) → chỉ xét công trình có thân va chạm khi vật sinh ra lúc đang chơi; vật của màn dựng sẵn lưới lúc màn tải. Model rồng rút còn
      40.000 tam giác (11,3 → 1,3 MB, gói .pck 132 → 126,8 MB). Nhiễu của bão cát / quả cầu đọc từ ảnh thay công thức, 700 hạt cát do GPU
      tự dời: lúc cưỡi rồng 11–17 → 22–29 FPS.
    - Kiếm: hai tàu ma dựng rải trong lúc chiếu cảnh cắt + vẽ trước shader trong suốt của tàu: thấp nhất 6 → 13–19 FPS.
  - Không có lợi, đã bỏ: cỏ tính đèn ở đỉnh, vẽ mặt đất sau cùng. Vỏ cây bản nhẹ (`tree_bark_mobile`) giữ lại nhưng không đo được lợi.
  - **Còn tụt**: lúc tàu bắn của R Kiếm 13–22 FPS, quả cầu nổ cuối R Quạt 8–11 FPS (~1,5 s, camera lùi xa gấp đôi nên thấy nhiều cây), 4 phân
    thân của R Súng 14–20 FPS. Bước vật lý nền ~4 ms / bước (Jolt, không phụ thuộc số vật trong màn) – không cắt được bằng script.

- **2026-12-11 (khuya) – tụt FPS lúc đổi ngày đêm, hiện lời thoại, mở túi đồ** (commit ngay sau `9c3deaa`)
  - Đo bằng chế độ mới `ui=1`, REDMI, mức Thấp, đứng ở cửa Rừng trăng (Checkpoint04), khóa 30 (trước → sau):

    | Lúc | Trước | Sau |
    |---|---|---|
    | Ngày → đêm lần đầu | đứng hình mấy giây (nửa giây thấp nhất 1 FPS), 30 shader biên dịch | 29,7 FPS, thấp nhất 26, 0 shader |
    | Các lần đổi giờ sau | thấp nhất 20–27, khung lâu nhất 273 ms | thấp nhất 27–28, khung lâu nhất 85 ms |
    | Khung thoại lần đầu (nửa giây đầu) | 16 FPS | 25 FPS, sau đó 30 |
    | Túi đồ đang mở | 11 FPS | 30 FPS |

    Giữa mê cung (Checkpoint05, sương + đom đóm): đổi giờ thấp nhất 27, đêm đứng yên 30.
  - Nguyên nhân → sửa:
    - Túi đồ 3.590 lần vẽ mỗi khung (mỗi thớ giấy 1 `draw_polyline`) + shader giấy nhiễu nhiều tầng → 2 trang là ảnh vẽ sẵn.
    - Mặt trời bị ẩn 1–2 khung lúc qua chân trời → cả màn đổi sang biến thể shader "không có đèn trời" → đèn luôn hiện, năng lượng về 0.
    - Nhạc đêm: web giải nén cả bài lúc phát lần đầu → `AudioManager.prepare_bgm` lúc màn tải.
    - Trời vẽ lại ảnh phản chiếu 6 mặt mỗi khung lúc mặt trời đổi (~180 lần vẽ) → điện thoại: `sky_mode` LIGHT_ONLY.
    - Khung thoại: cụm lá ~100 lần vẽ → ảnh; khung, bộ chữ, Sylph dựng sẵn lúc màn tải (`DialogueManager.prepare_begin / _end`).
  - Còn lại: 1 khung ~75–100 ms đúng lúc giờ đổi xong. Các màn có cơ quan ngày đêm khác (Sa mạc) chưa đo.
  - Test: `dialogue` 11, `smith` 17, `materials` 11, `ingame_options` 19, `shader_warmup` 16, `loading_screen` 24, `hud_feedback` 28, `touch_controls`
    71, `forest_boss` 45, `enemy_lab` 42, `mountain_region` 200 đạt. Trượt có sẵn từ trước (chạy lại trên `8beba4e` trượt y hệt): `progression` 3,
    `region_travel` 2. `forest_v2` 1 (`wolves` đếm cả 2 thỏ sói tru gọi ra – kịch bản cũ chờ đúng 2 con), `inventory_ui` 1 (chữ gợi ý cũ "[ESC]"), `desert_enemies` không chạy được (tìm `desert_region.tscn` đã đổi tên).

- **2026-12-12 – map Sa mạc + màn boss Lăng Mộ Pharaoh trên điện thoại** (chưa commit)
  - Đo REDMI, mức Thấp, khóa 30, mỗi chỗ đứng yên 10 s rồi chạy vòng 20 s (`dist=10&at=<checkpoint>`); `boss=1` mới để vào màn
    boss của map. Trước → sau (FPS nửa giây thấp nhất khi chạy · khung lâu nhất):

    | Chỗ | Trước | Sau |
    |---|---|---|
    | Làng (xuất phát) | 23 · 189 ms | 30 · 42 ms |
    | Ngã Tư | 26 · 109 ms (600–760 lần vẽ) | 29 · 96 ms (212–324 lần vẽ) |
    | Lòng chảo Tây Bắc | 18 · 242 ms (vẽ 12,5 ms / khung) | 30 · 44 ms (vẽ 4,5 ms) |
    | Đền Tháp Canh | 21 · 137 ms | 29 · 51 ms |
    | Ốc Đảo / Tàn tích / Chân Kim Tự Tháp | 25–30 · ≤ 134 ms | (chưa đo lại – trước đã ổn) |
    | Màn boss, chạy quanh sàn | 13 · 410 ms | 30 · 41 ms |

    Đánh quái Sa mạc (máy đo giờ gọi quái của map: Bọ hung, Bọ cạp, Thằn lằn, Golem – `REGION_MOBS`, `mobs=` để chọn), vòng 2:
    Kiếm 29,6 · Quạt 29,8 · Súng 29,9 · Búa 28,3 FPS; vòng đầu Súng / Búa tụt 14–17 lúc hiệu ứng hiện lần đầu (như ở Rừng). Màn boss
    đánh: 30 FPS (khung 34 s trong lượt đo là Foxy tự đánh lạc ra cổng ra Lăng Mộ → tải map Sa mạc, không phải lỗi).
  - Nguyên nhân → sửa:
    - Khựng 15–120 ms mỗi lần một vật liệu bị giải phóng rồi tạo lại: `gl_lazy.js` xóa chương trình đã biên dịch khi không còn ai dùng → giữ
      lại tối đa 400 chương trình rảnh (`IDLE_MAX`) để dùng lại. Thêm `?glsrc=1` → `__glz.src` ghi tên biến của shader vừa biên dịch.
    - Ánh lửa `fire_glow` (đọc bộ đệm độ sâu + ảnh màn hình) của 4 đài lửa Lòng chảo: ~9 ms / khung → điện thoại dùng
      `fire_glow_lite.gdshader` (tấm sáng tròn trên mặt đất, đặt theo 5 tia dò xuống, lấy độ cao giữa); lửa phụt không có ánh lửa.
      Map Núi (100+ đuốc / chậu) cũng hưởng. Máy đo: bước `ẩn ánh lửa`.
    - Ngã Tư: 2 khối đá đẩy + bệ reset + ổ khối của câu đố Con Cát = ~420 lần vẽ (model .glb nhiều mảnh) → `Level.MERGE_MODELS` gộp
      lúc vào màn (cả lều, bếp lửa tắt). Hình y hệt (so ảnh chụp).
    - Cột / tường bị làm mờ khi che Foxy đổi sang vật liệu trong suốt – biến thể shader chưa vẽ trước (màn boss: 2 lần khựng 333–410 ms) →
      `CameraOcclusionController.prepare()` dựng sẵn bản mờ (mỗi tổ hợp tính năng một mẫu) dưới node ẩn `FadeWarmup` cho ShaderWarmup
      vẽ trước. Máy đo: `missmat=1` giờ chạy cả với `dist=`.
  - Còn lại: chạm checkpoint / bia gợi ý mỗi vòng chạy vẫn có khung script 15–20 ms (do máy đo chạy vòng qua đó); thời gian vào map Sa mạc
    44–58 s; nhà trong làng mỗi nhà 7–12 vật liệu (~40 lần vẽ khi đứng ở làng); quiz 1–2 (đường ray) chưa đo; Đầm lầy, Núi, màn boss Rừng / Núi chưa đo.
  - Test: `desert_progression` 43, `test_desert_area3_puzzles` 67, `test_rail_quiz_scenes` 113, `shader_warmup` 16, `flame_jet` 27,
    `fire_glow_lite` (mới) 7, `mountain_region` 200 đạt. `test_pyramid_boss_room` 115/1 – mục va thân Pharaoh trượt y hệt trên `1de31fc`.

- **2026-12-12 (chiều) – mức đồ họa Vừa trên điện thoại** (chưa commit)
  - Mức Vừa trên điện thoại khác Thấp: bóng mặt trời, glow, đèn điểm, khung 3D 720 dòng (Thấp ×0,5). Đo REDMI, khóa 30,
    đứng yên 10 s + chạy vòng 20 s (`q=1&dist=10`); tách từng phần bằng `nocap=1&steps=…` (bước mới `tắt bóng trời`, `tắt glow`,
    `tắt đèn điểm`). FPS nửa giây thấp nhất khi chạy · khung lâu nhất · % khung > 50 ms:

    | Chỗ | Trước | Sau |
    |---|---|---|
    | Rừng – xuất phát / Rừng trăng | 30 · 45 ms / 25 · 150 ms (1%) | (đã ổn, không đổi) |
    | Sa mạc – Lòng chảo | 25 · 110 ms · 9% | 27 · 53 ms · 0% |
    | Đầm lầy – Bãi Bùn | 20 · 160 ms · 9% (đứng yên 24 FPS) | 25 · 88 ms · 0% (trung bình 29,9) |
    | Núi – xuất phát | 27 · 84 ms · 31% | 29 · 57 ms · 0% |

    Đánh quái Sa mạc mức Vừa (vòng 2): Kiếm 29,6 · Quạt 27,2 · Súng 26,6 · Búa 27,3 – chậm hơn Thấp 1–3 FPS (bóng của quái / hiệu ứng);
    phần nặng chung của cả 2 mức là bước vật lý lúc đông quái (11–17 ms / khung). Điện thoại nóng dần trong buổi đo (pin 34 → 38 °C).
  - Nguyên nhân → sửa:
    - Đèn điểm (Lòng chảo: 14 đèn đuốc / lửa / checkpoint quanh Foxy – Compatibility vẽ thêm lượt cho vật trong tầm đèn, vật mới lọt vào
      tầm thì biên dịch thêm biến thể): tắt đi 30 → 45 FPS, p90 56 → 32 ms → `SettingsManager.point_lights_off()` giờ đúng cho cả mức Vừa
      trên điện thoại (chỉ Cao giữ đèn). Bóng mặt trời (+350 lần vẽ, −3 FPS) và glow (~0) giữ – đó là phần Vừa hơn Thấp.
    - Mặt đất Núi: ẩn địa hình 28,5 → 55 FPS – `mountain_terrain_mesh` đọc ảnh ~20 lần / điểm (vách ~30) → bản nhẹ
      `mountain_terrain_lite.gdshader` (+ `mountain_terrain_fade_lite`, phần chung `.gdshaderinc`): nhiễu tính ở đỉnh, mỗi vân đọc 1 lần,
      lớp đá cao / bazan / dung nham / đá lát chỉ đọc khi có, vách 1 lần đọc theo mặt chiếu chính. `ForestTerrain.LITE_SHADERS` đổi trên
      điện thoại. Không nhiễu: 29 → 35 FPS. So ảnh `terrainlite=0|1` – khác rõ nhất là vân đá lát mịn hơn (bỏ lớp vân thứ 2).
    - Sương Đầm lầy `swamp_mist` đọc bộ đệm độ sâu → CPU chờ GPU mỗi khung (Bãi Bùn: phần vẽ 21 ms, ẩn `Decor` còn 6) → điện thoại dùng
      `swamp_mist_lite.gdshader` (`components/fx/mist_lite.gd`): độ cao mặt đất ghi ở UV2.x của lưới đỉnh tấm sương (mép chạm đất vẫn mờ),
      nhiễu mây đọc từ ảnh `wind_noise_16_6.png`. Dùng ở `MangroveAtmosphere` (Đầm lầy) và `GorgeMist` (hố sương Núi). Bãi Bùn: phần vẽ
      21 → 7 ms. Máy đo: `mistlite=0|1`.
  - Còn lại: Đầm lầy lúc mở màn trên bè (`bench=2`, 28 FPS, p99 ~100 ms – chưa tách); Rừng trăng có lúc 25 FPS khi chạy; ảnh chụp Đầm lầy
    trên máy tính (`mobile=1 snap=`) ra cảnh như chìm dưới nước ở cả bản đầy đủ – chưa tìm hiểu; hang Núi / boss Núi / boss Rừng chưa đo ở mức Vừa.
  - Test: `shader_warmup` 16, `mountain_region` 200, `fire_glow_lite` 7 đạt.

- **2026-12-12 (tối) – màn boss Rừng, trận Rồng, hang Núi: 45 FPS trên điện thoại** (chưa commit)
  - Đo REDMI mức Thấp, bỏ khóa (`nocap=1`), đánh boss thật (`fight=12&mobs=0` – không gọi thêm quái). FPS trung bình mỗi vòng:

    | Chỗ | Trước | Sau |
    |---|---|---|
    | Boss Rừng – đứng yên / đánh tới trước mốc 30% | 60 / ~55 | (không đổi) |
    | Boss Rừng – từ mốc 30% (3 hoa hạt) | 37–40, 600–700 lần vẽ | 52–58, 160–230 lần vẽ |
    | Trận Rồng | không vào được trận (xem dưới) → sửa xong: ~47, 280–340 lần vẽ | 45–54, 116–222 lần vẽ |
    | Hang Núi – đấu trường Mỏ 1 / Pha Lê / Dung Nham | 60 / 58,5 / 60, không khung > 50 ms | (không đổi) |

  - **Trận Rồng hỏng từ commit 5fe69ac**: `mountain_boss_controller.gd` dòng `var touch := player != null and … == true` là lỗi
    biên dịch (không suy được kiểu) → cả script không nạp, rồng không xuất hiện, cả bản web. Sửa: `var touch: bool = …`.
  - Hoa hạt của Elderroot (`SeedFlowerModel`): mỗi hoa 77 MeshInstance3D (thân xoắn, 3 tầng cánh, 10 xúc tu…) – 3 hoa + viền sáng
    tương tác ≈ 460 lần vẽ. Giờ dựng trên CPU (`commit_to_arrays`, không đọc ngược mesh từ GPU) thành 1 mesh thân + 1 mesh đầu hoa;
    hé / nở = đổi giữa 6 mesh tư thế dựng sẵn (`POSES`, `BossSeedFlower._set_open`), giữ trong bộ nhớ tĩnh theo chiều cao; quả hạt
    1 mesh 2 bề mặt. Ảnh trước / sau gần như giống hệt. 3 hoa: 231 → 6 mesh.
  - Trận Rồng: 30 cột bazan quanh sân + 21 đá bậc thang + 6 tảng đá + đá cổng mọc lên (mỗi tảng 1 lần vẽ) → `ProxyBatch`
    (`components/perf/proxy_batch.gd`): gom các mesh giống nhau thành 1 MultiMesh, mesh gốc giữ nguyên (`layers` = 0) để code ẩn / hiện
    / dời chúng vẫn chạy; `sync()` chép vị trí + ẩn hiện sang MultiMesh (controller gọi khi vật che đổi, và mỗi khung trong lúc đá cổng
    đang mọc). Máy tính: 260–350 → 140–190 lần vẽ.
  - **Khóa 45 FPS theo màn** (`SettingsManager.MOBILE_FAST_SCENES`: boss Rừng, boss Núi, hang Núi; chỉ mức Thấp): đổi màn
    (`current_scene`) thì đặt `max_fps` + `physics_ticks_per_second` = 45 (mỗi khung 1 bước vật lý, không giật), về map → 30.
    Trận Rồng khóa 45 (`p222`): 43–45 FPS trung bình mỗi vòng, đúng 1 bước vật lý / khung, thấp nhất nửa giây 33–40. Map ngoài trời giữ
    30 (trận đông quái bước vật lý 11–17 ms). Mức Vừa không bật: boss Rừng mức Vừa bỏ khóa chỉ 35–40.
  - Khựng ở boss Rừng (trước: 150–440 ms, 1–2 lần mỗi vòng 12 s; ~210 ms lúc 3 hoa mọc, ~300 ms loạt hạt đầu). `missmat=1` trên máy
    tính: 8 vật liệu chưa vẽ trước – bản MỜ của hoa / hạt (hoa là `StaticBody3D` sinh lúc chơi → `CameraOcclusionController` coi là vật
    che, đổi sang vật liệu trong suốt lần đầu là biến thể shader mới; còn `generate_triangle_mesh` đọc ngược mỗi mesh tư thế hoa từ GPU)
    + bản instancing của 5 kiểu tia bụi / vỏ gỗ / tia lửa CPUParticles3D. Sửa:
    - `SeedFlowerModel._commit` dựng sẵn `TriangleMesh` từ dữ liệu CPU, gắn meta `occ_tri` trên mesh → bộ làm mờ dùng luôn.
    - Group `fade_warm` (`CameraOcclusionController.FADE_WARM_GROUP`): mesh thuộc group được dựng sẵn bản mờ lúc màn tải. Elderroot
      `_prewarm_flowers()` thêm 1 bông + 2 hạt mẫu ẩn dưới boss (vừa dựng sẵn hình trong bộ nhớ tĩnh, vừa cho ShaderWarmup vẽ trước).
    - Hạt bay (`seed_node`) vào `xray_ignore` – không phải vật che.
    - ShaderWarmup đọc thêm `static func warm_instanced_materials()` (như `warm_materials` nhưng vẽ bản instancing); vật liệu tia bụi
      của Elderroot / hoa tách thành hàm tĩnh dùng chung cho cả 2 chỗ. Preload `boss_seed_flower.gd` + `seed_flower_model.gd` trong
      elderroot để ShaderWarmup quét được (trước chỉ gọi qua class_name).
    - Sau (`missmat`: 0 vật liệu). Điện thoại bỏ khóa (`p225`): 52–58 FPS, khung lâu nhất mỗi vòng 39–66 ms (1 lần 110 ms), lúc hoa
      mọc 56 ms. Khóa 45 (`p226`): 6 / 8 vòng 44–45 FPS; 2 vòng cuối 38–41 – bước vật lý 7–18 ms lúc bắn Súng / đập Búa + máy nóng
      sau 2 lần đo liền.
  - Còn lại: thang bộ trận Rồng khựng 1 lần ~115 ms; boss Rừng đoạn cuối trận bước vật lý nặng hơn (chưa tách).
  - Tham số `PerfBench` thêm: `part=<i>` (scene `parts` của map – hang Núi), `mobs=0` (không gọi quái), `cap=<n>` / `hz=<n>` (đặt
    khóa FPS / số bước vật lý), `interp=1` (bật nội suy vật lý), `nohl=1` (tắt viền sáng tương tác). Đo hang: đặt Foxy ở tâm đấu trường
    (`at=Arena_Crystal_Main`) – đứng cạnh cổng hang thì vòng chạy đi vào cổng, đổi scene, đo đứng.
  - Test: `forest_boss` 45, `forest_boss_rematch` 2, `mountain_boss_gate` 15, `shader_warmup` 16 đạt.

## Nguồn tham khảo

- Godot – Exporting for the Web (4.7): https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html
- Godot – Physics interpolation (4.7): https://docs.godotengine.org/en/4.7/tutorials/physics/interpolation/physics_interpolation_introduction.html
- Godot – OccluderInstance3D (tắt trên web): https://docs.godotengine.org/en/4.3/classes/class_occluderinstance3d.html
- Diễn đàn Godot – web giật trên điện thoại do cách làm ảnh: https://forum.godotengine.org/t/godot-4-web-export-stutters-on-mobile-its-probably-your-art-pipeline-not-your-code-31fps-to-60fps-benchmarks-inside/143268
- Diễn đàn Godot – crash trên iOS: https://forum.godotengine.org/t/game-crashes-randomly-on-ios-devices-html-export/114043
- Android Developers – Netmarble giảm nhiệt bằng độ phân giải động: https://developer.android.com/stories/games/netmarble-got-adpf
- Unity – tối ưu đồ họa game di động: https://unity.com/blog/games/optimize-your-mobile-game-performance-expert-tips-on-graphics-and-assets
