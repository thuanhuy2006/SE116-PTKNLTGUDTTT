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

## Trạng thái nhanh

| Giai đoạn | Tiến độ |
|---|---|
| 0 – Làm trước khi lập kế hoạch này | xong (3 việc) |
| A – Mở được và chơi được trên điện thoại | 0 / 5 |
| B – Mượt hơn (cả web máy tính) | 0 / 6 |
| C – Việc lớn, làm sau | 0 / 3 |

Việc kế tiếp: **A1 – Nén ảnh cho điện thoại** (cần chốt câu hỏi mở Q1 trước).

## Quyết định đã chốt

- 2026-12-09: ưu tiên số 1 là chơi được trên **web điện thoại**; máy tính / bản tải về xếp sau.
- Mức đồ họa Thấp / Vừa / Cao đã có (`SettingsManager.graphics_quality`); mức Di động sẽ thêm ở A3.
- Nhạc nền là OGG (đã đổi từ WAV).

## Câu hỏi mở (cần người dùng / nhóm quyết)

- **Q1** (chặn A1): làm 2 bản web riêng (máy tính: ảnh nén S3TC · điện thoại: ETC2/ASTC – gói nhỏ) hay 1 bản chứa cả 2
  kiểu nén (gói to gần gấp đôi phần ảnh)? Đề xuất: 2 bản. Nếu 2 bản: đưa lên itch.io thế nào (2 trang / 1 trang có 2 file /
  trang HTML tự chuyển theo thiết bị)?
- **Q2** (A2): bản điện thoại có giữ 2 video cắt cảnh (`Cut_Scene_Fan.ogv` 8,1 MB, `Cuscene_Sword.ogv` 3,6 MB) không?
  Đề xuất: bỏ trên điện thoại (bỏ qua cảnh) hoặc nén lại 640×360.
- **Q3** (A5): nhóm có máy thật nào để thử (Android hãng / đời? iPhone đời?).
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

- [ ] **A1. Nén ảnh cho điện thoại** (chờ Q1)
  - Bật `rendering/textures/vram_compression/import_etc2_astc=true` trong project.godot → editor import lại toàn bộ ảnh
    (lâu; `.godot/imported` to ra – không commit `.godot/`).
  - Theo Q1: thêm preset "Web Mobile" (`vram_texture_compression/for_mobile=true`, `for_desktop=false`), giữ preset
    "Web" cho máy tính; hoặc 1 preset bật cả hai.
  - Xong khi: file `.import` của ảnh VRAM có thêm bản `etc2`/`astc`; xuất được bản điện thoại; trên Android bộ nhớ
    texture xấp xỉ như máy tính (không gấp 4–8 lần).
- [ ] **A2. Cắt gói điện thoại < 100 MB**
  - Hạ `process/size_limit` ảnh không cần to (sửa trong file `.import` hoặc tab Import của editor): Rồng 4096 → 1024;
    vũ khí 2048 → 512 (trên tay Foxy rất nhỏ trên màn hình); NPC 2048 → 1024 / 512; `Foxy_Image_2` 2048 → 1024 (nhân
    vật chính – chụp ảnh so trước / sau). Chụp ảnh so sánh trong game trước khi chốt.
  - Loại file không tham chiếu: chạy `tools/perf/export_size.py`, grep từng tên file (đường dẫn ghép chuỗi lúc chạy dò
    không ra), thêm vào `exclude_filter` của preset; chơi thử bản xuất qua đủ 4 map + boss.
  - Video cắt cảnh theo Q2.
  - Xong khi: bản xuất điện thoại < 100 MB, chơi thử không thiếu tài nguyên.
- [ ] **A3. Mức đồ họa "Di động"** (tự bật trên web điện thoại)
  - Trong `autoload/settings_manager.gd`: thêm mức (hoặc dựa trên Thấp) chọn mặc định khi
    `OS.has_feature("web_android") or OS.has_feature("web_ios")`.
  - Nội dung đề xuất: tỉ lệ render ~0,5, trần 720 px, khóa `Engine.max_fps = 30`, tắt bóng + glow, atlas bóng đèn 0,
    tắt ánh lửa đọc độ sâu (`StylizedFire.glow_radius` = 0), giảm / tắt sương (`swamp_mist`, `GorgeMist`), giảm số hạt
    `CPUParticles3D`, khoảng cách `DistanceCuller` ngắn hơn.
  - Ô "Chất lượng đồ họa" trong Cài đặt (`ui/options/`, `ChoiceRow`) thêm lựa chọn nếu là mức riêng; giữ đúng kiến trúc
    UI (ADR 0004 / 0006 / 0008, `tests/ui_acceptance_autotest.gd`).
  - Xong khi: probe ở mức Di động nhẹ hơn rõ so với Thấp; ảnh chụp mỗi map vẫn đọc rõ.
- [ ] **A4. Điều khiển cảm ứng**
  - Joystick ảo bên trái (đổi thành action `left/right/up/down`), nút bên phải: Đánh (giữ = đòn Hold), Nhảy, Lướt,
    E (skill), R (ultimate), đổi vũ khí 1–4, tương tác (T), túi đồ, nút tạm dừng = mở Cài đặt như phím Esc
    (`GameManager._open_ingame_options`, đã có). Chỉ hiện khi
    `DisplayServer.is_touchscreen_available()`. Xem action thật trong project.godot (`jump`, `attack`, `dash`,
    `ultimate`, `interact`…) và cách Foxy3D đọc phím đổi vũ khí (`_is_weapon_key`).
  - Camera trận Rồng (`levels/mountain/mountain_boss_controller.gd`, `BossCam` rê chuột) → vuốt nửa phải màn hình.
  - Theo kiến trúc UI của project: component thụ động, host nối signal.
  - Xong khi: chơi được từ menu tới hết map Rừng chỉ bằng chạm (thử bằng chế độ giả lập điện thoại của Chrome rồi máy
    thật).
- [ ] **A5. Thử trên máy thật** (theo Q3)
  - Cần: export template Godot 4.7.2 (Editor → Manage Export Templates), xuất bản điện thoại, đưa lên itch.io (trang
    nháp) hoặc server có HTTPS.
  - Thêm ô hiện FPS bật được trên bản web (vd phím / tùy chọn ẩn) để đọc số trên máy thật.
  - Ghi vào Nhật ký cho từng máy: thời gian tải, có bị tắt trang không, FPS từng map, nóng máy sau 10 phút chơi liên tục.
  - Android: gỡ lỗi qua `chrome://inspect` trên máy tính; iPhone: Web Inspector của Safari (cần máy Mac).

### Giai đoạn B – mượt hơn (cả web máy tính)

- [ ] **B1. Biên dịch shader sẵn trong màn chờ**: Sa mạc khựng 6 s lúc vào ngay trên máy tính, web còn tệ hơn. Cho mỗi
  map vẽ một lần mọi vật liệu / hạt / hiệu ứng chiêu (nằm sau màn tối) trước khi mở màn.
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
- **Lưu ý khi chạy test**: `tests/game_ui_autotest.gd` xóa `user://save.cfg` ở đầu và cuối → sao lưu save trước
  (`%APPDATA%/Godot/app_userdata/Foxy_Echo of the wild/save.cfg`).
- **Test đang lỗi từ trước** (đừng tốn công tìm – không do đợt tối ưu này):
  `menu_scenes_autotest` 5 FAIL (cột nút menu chính), `game_ui_autotest` 1 FAIL ("cột nút ở giữa màn hình"),
  `ui_acceptance_autotest` dừng ở SCRIPT ERROR `bg_color` on Nil, `progression_autotest` 3 FAIL (hạ Pharaoh → hoàn thành
  Sa mạc).

## Nhật ký

- **2026-12-09** – Giai đoạn 0 xong (commit `b7d490d`, `969425b`, `5b41b4f`, đã push `perf/game-optimization`). Khảo sát
  web điện thoại, đo số gốc (bảng trên), lập kế hoạch A / B / C, tạo file này + `tools/perf/render_probe.gd` +
  `tools/perf/export_size.py`. Việc kế tiếp: A1 (chờ Q1).

## Nguồn tham khảo

- Godot – Exporting for the Web (4.7): https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html
- Godot – Physics interpolation (4.7): https://docs.godotengine.org/en/4.7/tutorials/physics/interpolation/physics_interpolation_introduction.html
- Godot – OccluderInstance3D (tắt trên web): https://docs.godotengine.org/en/4.3/classes/class_occluderinstance3d.html
- Diễn đàn Godot – web giật trên điện thoại do cách làm ảnh: https://forum.godotengine.org/t/godot-4-web-export-stutters-on-mobile-its-probably-your-art-pipeline-not-your-code-31fps-to-60fps-benchmarks-inside/143268
- Diễn đàn Godot – crash trên iOS: https://forum.godotengine.org/t/game-crashes-randomly-on-ios-devices-html-export/114043
- Android Developers – Netmarble giảm nhiệt bằng độ phân giải động: https://developer.android.com/stories/games/netmarble-got-adpf
- Unity – tối ưu đồ họa game di động: https://unity.com/blog/games/optimize-your-mobile-game-performance-expert-tips-on-graphics-and-assets
