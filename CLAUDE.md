# CLAUDE.md – Foxy: Echo of the Wild

Hướng dẫn cho Claude (và thành viên mới) khi làm việc trong project này. Trả lời và viết comment bằng tiếng Việt, giữ tên biến / hàm / node bằng tiếng Anh.

## Tổng quan

- Game platformer **2.5D** về chú cáo Foxy bảo vệ hệ sinh thái khỏi thực thể ngoài hành tinh. Đồ án cuối khóa môn SE116.
- **Godot 4.7**, GDScript. Renderer **GL Compatibility**. Physics 3D: **Jolt**.
- Phong cách hình ảnh: nhân vật là **pixel art 2D trên `Sprite3D` (billboard)**, môi trường dựng bằng **GridMap 3D** (model low-poly .glb).
- Góc nhìn **3/4 từ trên xuống**: nhân vật di chuyển trên mặt phẳng **X–Z** (lên/xuống/trái/phải) và nhảy theo trục **Y**. Không khóa trục Z.
- Main scene: `levels/forest/forest_region.tscn` – màn khu Rừng hoàn chỉnh (13 câu đố + boss), lấy từ project `foxy-echo-forest-demo` và chạy với Foxy của nhóm. Hai màn cũ `levels/level_1/stage_1.tscn`, `levels/forest/forest_1.tscn` vẫn giữ.
- Cơ chế cốt lõi theo GDD: **Echo** (tạo bản sao đứng yên làm bệ đỡ / đè công tắc / mồi nhử) và **dịch chuyển ngày – đêm**. Ngày/đêm đã có khung; Echo, attack, shoot, dash **chưa được triển khai** (mới có action trong Input Map).

## Cấu trúc thư mục

```
assets/
  grid_map/forest/  Model .glb + texture của tile rừng (nguồn cho MeshLibrary)
  meshlib/          MeshLibrary (.meshlib) + scene nguồn: block_, forest_, object_library
  models/           Model 3D khác (bush/tree)
  shaders/          sea_water.gdshader
  sprites/          Pixel art: foxy/ (sprite sheet + README quy tắc), palm/, smoke/
  textures/         Texture dùng chung, noise.tres (dùng cho gió)
autoload/           day_night.gd (autoload DayNight)
entities/
  player/           player.tscn, player.gd, player_anims.tres, states/
  objects/          palm_tree.tscn, sea_water.tscn
levels/
  level_1/          stage_1.tscn (màn thử nghiệm ban đầu, main scene)
  forest/           forest_1.tscn (khung màn Rừng, sinh bằng tools/build_forest_map.gd)
scripts/            Code dùng chung: base_character, fsm/, camera_rig, day_night_*, edge_detection_compositor
components/         Thành phần gắn vào màn chơi: checkpoint, kill_zone, level_goal
tools/              EditorScript chạy tay (File → Run / Ctrl+Shift+X): init_input_map, build_forest_library,
                    build_forest_map (+ forest_map_builder.gd chứa bản đồ độ cao của màn Rừng)
resources/ ui/      Đã tạo, hiện còn trống
tests/              Scene thử nghiệm của nhóm
```

Quy ước: scene và script riêng của nó nằm cùng thư mục trong `entities/`; code dùng chung ở `scripts/`; tên file và thư mục `snake_case`.

## Kiến trúc chính

### Nhân vật: `BaseCharacter` (scripts/base_character.gd)
- Kế thừa `CharacterBody3D`. Cần node con `Sprite3D` và `AnimationPlayer`.
- `_physics_process`: đổi animation → `fsm._update(delta)` → trọng lực + `move_and_slide()` → đổi hướng.
- **Trục**: Y hướng lên (nhảy là `velocity.y` dương, rơi là âm). Di chuyển ngang dùng `velocity.x` và `velocity.z`.
- **Hướng là chuỗi**: `"up" | "down" | "left" | "right"`. Dùng `change_direction()`, `turn_*()`, `BaseCharacter.direction_from_input(input)`. Không tự xoay node.
- **Animation**: gọi `change_animation("run")`; thực tế phát `"<tên>_<hướng>"` trên AnimationPlayer (ví dụ `run_left`). Mỗi animation mới phải có đủ 4 bản `_up`, `_down`, `_left`, `_right`. Hướng trái dùng cột "ngang" và lật bằng khóa `flip_h` trong animation `_left`, không lật bằng code.
- Có sẵn: coyote time, jump buffer, wall cling / wall jump (chỉ với vật thể thuộc group `climbable`), ceiling correction (`try_ceiling_correction`, dùng trong Jump) và ledge correction (`try_ledge_correction`, dùng trong Fall). Thông số là `@export`.
- Signal: `start_jump`.

### Máy trạng thái: `FSM` / `FSMState` (scripts/fsm/)
- Node con `States` chứa các node state; khởi tạo `fsm = FSM.new(self, $States, $States/Idle, debug)`.
- Tên state được **chuyển thành chữ thường**: `fsm.states.idle`, `fsm.states.wallcling`... Đổi tên node state sẽ làm hỏng lời gọi.
- State có `_enter()`, `_exit()`, `_update(delta)`; `obj` là nhân vật; `timer` + `update_timer(delta)`.
- `change_state(...)` có hiệu lực ở lần update kế tiếp.
- State của player `extends PlayerState` và dùng các hàm chung: `input_dir()`, `control_moving()`, `control_jump()`, `control_wall_cling()`.
- Player hiện có: Idle, Run, Jump, Fall, WallCling.

### Ngày – đêm
- Autoload **`DayNight`** (autoload/day_night.gd) giữ `is_night`, phát `time_changing(to_night)` (trước khi đổi, để cảnh báo) rồi `time_changed(is_night)`. Gọi `DayNight.toggle()` hoặc `DayNight.set_night(bool)`.
- `scripts/day_night_cylce.gd` gắn vào `DirectionalLight3D` của màn: xử lý phím `time_switch`, tween góc / màu / năng lượng mặt trời, và đặt `warning_time`, `cooldown` của DayNight theo `cycle_duration`. Màn chơi thiếu node này thì bấm phím không có tác dụng. Ban đêm chính đèn này làm **mặt trăng** (`moon_energy` 0,3, `moon_color` xanh lam, luôn ở trên trời; tắt dần khi qua đường chân trời lúc chuyển giờ).
- **`DayNightObject`** (scripts/day_night_object.gd) là lớp cha cho mọi vật thể đổi theo thời gian. Yêu cầu: node con `Visual` chứa mesh, các `CollisionShape3D` nằm bên trong. Chọn `active_time` (DAY/NIGHT); vật thể không hoạt động hiện mờ (`ghost_alpha`) và tắt va chạm; nếu player đang đứng chồng lên thì chờ player rời đi mới bật va chạm. Hiệu ứng riêng: ghi đè `_on_state_changed(active, instant)`.
- Vật thể mới thay đổi theo thời gian phải kế thừa `DayNightObject`, không tự nối signal `DayNight` theo cách khác.
- **Đèn đảo nghịch** (`entities/player/inversion_lantern.gd`, class `InversionLantern`, gắn làm con của Player; phím `lantern` = F): khi thắp, trong bán kính `radius` (3,5 m, mặt phẳng XZ) quanh Foxy giờ bị ĐẢO (đêm → ngày, ngày → đêm). Dầu `max_fuel` 8 s, tắt thì nạp lại (`recharge_rate`), cạn phải nạp ≥ `min_fuel_to_light` mới thắp lại. Giờ tại một chỗ: **`DayNight.is_night_at(pos)`** (hỏi các node group `time_lantern` qua `inverts(pos)`); vật thể / quái mới nên dùng hàm này thay vì đọc `is_night`. `DayNightObject` đã hỗ trợ: tự vào group `day_night_object`, đèn gọi `refresh_local_time()` cho vật ở gần mỗi 0,05 s. Vật được xét tại **gốc node** → vật dài (cầu, thảm gai) nên chia mảnh ~2 m. Chưa hỗ trợ: quái, `root_gate` theo giờ, `hazard_zone`, mực nước (vẫn đọc `DayNight.is_night`).
- Màn thử đèn: `levels/test/lantern_test.tscn` (F6), dựng bằng `tools/build_lantern_test.gd` (bố cục trong `tools/lantern_test_builder.gd`, ghi đè file), khối `components/puzzle/time_tile.gd` (`TimeTile.make`). Kiểm tra: `godot --headless --fixed-fps 60 --script res://tests/lantern_autotest.gd -- all`.
- **Mực nước** (`entities/objects/sea_water.gd`, gắn sẵn trong `sea_water.tscn`): ban đêm nước dâng thêm `rise_height` (mặc định 0.7 m) so với vị trí y đặt trong scene, ban ngày hạ về, chạy cùng lúc với mặt trời. Node cần nổi theo mặt nước (hoa súng, KillZone) thì thêm vào group `floating`.

### Màn chơi: `Level` (scripts/level.gd) và components/
- Node gốc của mỗi màn gắn `level.gd`: gán `player` và `spawn_point` trong Inspector. Level tự thêm player vào group `player`, tìm mọi node trong group `checkpoint`, `kill_zone`, `level_goal` và nối signal.
- `Checkpoint` (Area3D): player chạm vào thì thành điểm hồi sinh. `KillZone` (Area3D đặt dưới mặt nước / đáy vực): đưa player về điểm hồi sinh. `LevelGoal` (Area3D): phát `reached`, Level phát `level_completed`.
- Node `EditorNotes` chứa nhãn Label3D ghi chú từng khu, chỉ hiện trong editor (bật `show_notes_in_game` để hiện khi chạy).

### Dựng màn Rừng bằng bản đồ độ cao
- Bản đồ nằm trong `tools/forest_map_builder.gd`: `HEIGHT_MAP` (mỗi ký tự 1 ô 2×2 m, `0..9` = độ cao, `~` = hố nước), `PATHS`, `STAIRS`, `TREES`, `CHECKPOINTS`, `GOAL`. Chạy `tools/build_forest_map.gd` để sinh `levels/forest/forest_1.tscn`.
- Vách đá, góc vách, mép bản đồ được tính tự động. Quy tắc xoay tile (lấy từ stage_1): vách quay về nam = 0, bắc = 10, tây = 22, đông = 16. Chỉ dùng khối chữ nhật – góc lõm (chữ L) chưa hỗ trợ.
- Foxy nhảy cao khoảng 3 m: vượt được chênh 1 bậc (2 m), không vượt được 2 bậc (4 m).
- Mặc định không ghi đè file đã có (`OVERWRITE = false`), vì chỉnh tay trong scene sẽ mất khi sinh lại.

### Màn khu Rừng (levels/forest/forest_region.tscn)
- **Scene này giờ được chỉnh tay** – KHÔNG chạy lại builder (sẽ mất mọi chỉnh sửa). Ban đầu sinh bằng `tools/forest_region_builder.gd` (bản đồ `MAP` 72 × 48 ô, các hàm `_section_*`); chạy `tools/build_forest_region.gd` để dựng lại (cần renderer; chỉnh tay trong scene sẽ mất). Gợi ý trong scene đã đổi theo phím của nhóm.
- Vật thể / quái mang theo: `components/puzzle/` (công tắc, cổng rễ, chuông, cối xay, tia pha lê, bệ nâng, khối ngày/đêm…), `components/hazards/` (bụi gai, đá đẩy, nấm nhún, nấm bào tử, cầu mục, khúc gỗ lăn), `entities/enemies/` (thỏ / cú `ChaserEnemy`, nhím, nhện, bọ giáp), boss `entities/bosses/thorn_parasite.gd`, HUD `ui/forest_hud.gd`.
- Giao tiếp với Foxy:
  - Vật thể nhận đòn có group `tail_hittable` + hàm `on_tail_hit(attacker_pos, from_echo)`. Nhát chém J (state Attack) gọi hàm này cho vật ở trước mặt; Echo chém thì `from_echo = true` (không gây sát thương).
  - Quái / bẫy gây sát thương qua node con **`Health`** của Foxy (`entities/player/player_health.gd`: `damage(amount, from_pos)`, `heal_full()`, signal `died`) – player.gd tạo node này lúc chạy; `HurtArea3D` cũng đi qua nó. Level nối `died` để hồi sinh và hồi máu.
  - Echo phải ở group `echo` và có `hit()` (bị đánh thì biến mất). HUD đọc `player.echo_status_text()`, đá thu hồi gọi `player.clear_echo()`.
- **Cây rừng** là scene dùng chung `entities/objects/trees/forest_tree.tscn` (StaticBody3D + hình là model cây của nhóm `assets/models/tree/tree.tscn` + hộp va chạm 2 × 16 × 2 m, đúng 1 ô). Muốn thêm cây: kéo scene vào node `Forest`, đặt ở **tâm ô** (tọa độ x, z lẻ: 1, 3, 5…), không xoay / scale, chọn `size` trong Inspector (BUSH = mesh bụi `assets/models/bush/tree.tres` ~2 × 1,3 m, SMALL 3,5 m, MEDIUM 4,6 m, NORMAL 5,8 m, TALL 6,7 m). Độ lệch và góc xoay của hình tự tính theo vị trí. Sửa màu / chất liệu trong `tree.tscn` thì cả rừng đổi theo. Shader lá `tree.gdshader` (thư mục gốc): `color` (ngọn) → `shade_color` (đáy tán) theo chiều cao, `light_steps`, `rim_strength`, `tint_variation` – đang chỉnh cho đồng tông với mesh bụi.
- Rừng dùng **tán lá rút gọn** `assets/models/tree/tree_canopy_lite.tres` (1/3 số lá của model, lá to hơn) cho nhẹ máy – sửa `Tree.glb` thì chạy lại `tools/build_tree_lite.gd` (File → Run). Muốn dùng nguyên model: `USE_LITE_CANOPY = false` trong `forest_tree.gd`.
- **Không để vật che Foxy** (camera chéo 45° nhìn từ phía nam): cây ở mép nam lối đi phải nhỏ. Sau khi đổi model cây / thêm cây / sửa địa hình, chạy `godot --script res://tools/fit_tree_sizes.gd -- res://levels/forest/forest_region.tscn` (cần renderer, đóng scene trong editor trước): tool tự chọn cỡ lớn nhất cho từng cây mà thân Foxy (cao 1 m) ở mọi chỗ đứng được vẫn thấy được, chỉ sửa dòng `size` trong file. Khi thêm vách / vật cao khác, đặt ở phía bắc hoặc chỗ không đi được, hoặc giữ phía nam thấp (≤ 2 m).
- **Hẻm gió (thay Cầu Ánh trăng, khe vực thứ hai của Câu 3, node `S1_1_BiaRung/EchoGorge3`)**: 4 `EchoStone` (đá cộng hưởng, chỉ Echo bật được) trên cột đá điều khiển 4 `RootStep` (bệ rễ; trồi khi đá bật, còn đứng `linger` 3 s sau khi tắt rồi rút xuống vực). `BatNest` thả 3 `EchoBat` (dơi nhiễm, bay dọc hẻm lao vào Echo, chết sau 1 viên đạn / 1 nhát chém) mỗi lần Echo bước lên đá 1. `WindGorge` làm tan Echo tĩnh lơ lửng trong hẻm (chặn mẹo bắc cầu bằng Echo trên không). Cách giải: ghi Echo động đi qua đá 1 → 4, nhảy theo bệ và bắn dơi. Scene ở `components/puzzle/` và `entities/enemies/echo_bat.tscn`.
- Dây leo (`climb_vine.gd`) không trèo: ban ngày mọc thành các bậc lá so le (vật rắn) để nhảy lên vách, ban đêm cuộn lại.
- Kiểm tra tự động: `godot --headless --fixed-fps 60 --script res://tests/forest_region_autotest.gd -- p5` (p1…p13, boss, các test "n…" kiểm tra không có Echo / ngày–đêm thì không qua, `mech` kiểm tra R hủy Echo, giới hạn ghi 8 s, lướt).

### Echo, lướt (luật đang dùng)
- Q/O: nhấn nhanh 2 lần (< 0,3 s) = Echo tĩnh, nhấn – đi – nhấn = Echo động, ghi tối đa **8 s**. **R** (`echo_cancel`): đang ghi thì bỏ bản ghi, đang có Echo thì thu hồi.
- Echo tĩnh tạo trên không hiện ngay dưới chân. Mỗi lần rời mặt đất thật chỉ tạo được 1 Echo tĩnh (kể cả Echo tạo dưới đất nhấc Foxy lên) – không chồng Echo leo vách được.
- Lướt (`dash`, phím L): `dash_speed` 20, `dash_time` 0,2 s, `dash_cooldown` 0,5 s, trên không 1 lần; tham số và hàm (`can_dash`, `consume_dash`, `tick_abilities`) nằm trong `BaseCharacter` để Echo động phát lại được. State `Dash` (và `Attack` cho Echo) được thêm bằng code qua `add_state_node()` trước `FSM.new`.
- `knockback_timer` (BaseCharacter) > 0 thì `control_moving` không ghi đè vận tốc – Foxy bị đẩy lùi thật khi trúng đòn.

### Camera
- Sprite Foxy và Echo (cả `Jump_Effect`) dùng **Y-billboard** (`billboard = 2`) để sprite đứng thẳng, không ngả vào tường phía bắc; `scale.y = 1.41421` (= 1/cos 45°) bù phần bị ép thấp do camera nhìn xuống 45°. Đổi góc camera thì đổi lại hệ số này (1/cos góc nghiêng). Quái 2D vẫn đang dùng billboard thường.
- `CameraRig` (scripts/camera_rig.gd): offset mặc định `(0, 30, 30)`, FOV 30, `look_at` tự tính góc. Hàm `_follow()` **chưa viết** (chỉ có comment hướng dẫn). Hiện player.tscn đang dùng `Camera3D` gắn trực tiếp làm con của Player.

### Shader global (Project Settings → Shader Globals)
`wind_direction`, `wind_noise`, `wind_scale`, `wind_speed`, `wind_strength` – dùng cho hiệu ứng gió của cây cỏ. Không dùng shader khoét lỗ theo vị trí Foxy (đã bỏ global `player_pos`).

## Input Map

`right` (D, →), `left` (A, ←), `up` (W, ↑), `down` (S, ↓), `jump` (Space), `attack` (J), `shoot` (K), `dash` (Shift), `echo` (Q), `time_switch` (U), `lantern` (F – đèn đảo nghịch), `interact` (E). Deadzone 0.2, physical keycode.
- Sửa Input Map bằng `tools/init_input_map.gd` (sửa `ACTIONS` rồi chạy) để giữ đồng bộ giữa script và project.godot.
- Đọc input qua tên action; di chuyển dùng `Input.get_vector("left", "right", "up", "down")`.

## Art pixel và import

Đọc `assets/sprites/foxy/fox_hat/README.md` trước khi thêm hoặc sửa sprite. Tóm tắt: ô 64×64, cột = hướng (0 xuống, 1 ngang, 2 lên, cột 4 bỏ trống), hàng = khung hình, `frame = hàng × 4 + cột`; `texture_filter = NEAREST`, `alpha_cut = DISCARD`; import **không nén, không mipmap**.

## Quy ước code

- GDScript có kiểu tĩnh (`var hp: int`, `-> void`, `:=`). Thụt lề bằng tab.
- `class_name` cho lớp dùng lại; comment tài liệu bằng `##`.
- Thông số gameplay để `@export` hoặc hằng số đầu file.
- Giao tiếp giữa scene bằng signal (con báo lên cha / autoload phát sự kiện); cha gọi hàm xuống con. Tránh `get_node` đường dẫn dài xuyên scene.

## Lưu ý khi sửa project

- Không sửa hay commit `.godot/`. Không xóa file `.uid` / `.import`, không tự đổi `uid://...`.
- Hạn chế sửa `.tscn` / `.meshlib` bằng tay; đổi tên / di chuyển file trong editor Godot để cập nhật tham chiếu.
- Renderer là GL Compatibility: không dùng tính năng chỉ có ở Forward+ (CompositorEffect, `RenderingDevice`, SDFGI, volumetric fog...).
- Kiểm tra trong editor sau mỗi thay đổi (F5 chạy main scene, F6 chạy scene hiện tại).

## Các vấn đề đã biết

- `entities/player/states/run.gd`: khi hết input lại gọi `change_state(fsm.states.run)` – có lẽ phải là `idle`.
- `player.tscn` **chưa đặt group `player`**: màn dùng `Level` sẽ tự thêm lúc chạy, còn `stage_1` thì chưa, nên ở đó `DayNightObject._overlaps_player()` không nhận ra player.
- `scripts/edge_detection_compositor.gd` dùng `CompositorEffect` / `RenderingDevice` (không chạy trên GL Compatibility) và load file shader `assets/shaders/PostProcessing/edge_detection_shader.glsl` không tồn tại.
- `tools/build_forest_library.gd` ghi ra `res://assets/meshes/forest_library.tscn`, trong khi thư viện thực tế nằm ở `assets/meshlib/`.
- `day_night_cylce.gd` (tên file sai chính tả "cylce"): trong `_on_time_changing`, dòng `_tween = create_tween().set_trans(...)` cuối hàm ghi đè tham chiếu tween đang chạy, nên lần đổi sau `_tween.kill()` không dừng được tween cũ.
- `CameraRig._follow()` chưa triển khai.
- Player đang bật debug FSM (`FSM.new(..., true)`) → in log mỗi lần đổi state.
- Có các file rác `*.tscn<số>.tmp` trong `entities/player/` và `levels/level_1/` – nên xóa và thêm `*.tmp` vào `.gitignore`.
- Chưa đặt tên physics layer trong Project Settings → Layer Names.
- `lily_pad.tscn` trỏ script tới đường dẫn cũ `res://day_night/lily_pad.gd`; Godot vẫn tìm được nhờ uid nhưng nên mở scene và lưu lại để sửa đường dẫn.
- `forest_object_library.meshlib` chứa Tree / LilyPad / Vine: đặt bằng GridMap sẽ **mất script** (chỉ còn mesh + collision), nên vật thể ngày/đêm phải được instance từ scene `.tscn`.
- Trong `levels/forest/forest_1.tscn`, khối cam `Placeholders/TODO_EchoStep` là bậc tạm để lên vách 2 tầng; xóa khi cơ chế Echo hoàn thành.

## Git

- Nhánh `main` (ổn định) và `dev` (đang phát triển). Làm tính năng trên nhánh riêng tách từ `dev`, tạo Pull Request vào `dev`.
- Commit nhỏ, message ngắn mô tả việc đã làm.
- Trước khi merge, mở project trong Godot kiểm tra không có lỗi thiếu tài nguyên.
