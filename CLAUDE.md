# CLAUDE.md – Foxy: Echo of the Wild

Hướng dẫn cho Claude (và thành viên mới) khi làm việc trong project này. Trả lời và viết comment bằng tiếng Việt, giữ tên biến / hàm / node bằng tiếng Anh.

## Tổng quan

- Game platformer **2.5D** về chú cáo Foxy bảo vệ hệ sinh thái khỏi thực thể ngoài hành tinh. Đồ án cuối khóa môn SE116.
- **Godot 4.7**, GDScript. Renderer **GL Compatibility**. Physics 3D: **Jolt**.
- Phong cách hình ảnh: nhân vật là **pixel art 2D trên `Sprite3D` (billboard)**, môi trường dựng bằng **GridMap 3D** (model low-poly .glb).
- Góc nhìn **3/4 từ trên xuống**: nhân vật di chuyển trên mặt phẳng **X–Z** (lên/xuống/trái/phải) và nhảy theo trục **Y**. Không khóa trục Z.
- Main scene: `levels/level_1/stage_1.tscn`.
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
- `scripts/day_night_cylce.gd` gắn vào `DirectionalLight3D` của màn: xử lý phím `time_switch`, tween góc / màu / năng lượng mặt trời, và đặt `warning_time`, `cooldown` của DayNight theo `cycle_duration`. Màn chơi thiếu node này thì bấm phím không có tác dụng.
- **`DayNightObject`** (scripts/day_night_object.gd) là lớp cha cho mọi vật thể đổi theo thời gian. Yêu cầu: node con `Visual` chứa mesh, các `CollisionShape3D` nằm bên trong. Chọn `active_time` (DAY/NIGHT); vật thể không hoạt động hiện mờ (`ghost_alpha`) và tắt va chạm; nếu player đang đứng chồng lên thì chờ player rời đi mới bật va chạm. Hiệu ứng riêng: ghi đè `_on_state_changed(active, instant)`.
- Vật thể mới thay đổi theo thời gian phải kế thừa `DayNightObject`, không tự nối signal `DayNight` theo cách khác.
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

### Camera
- `CameraRig` (scripts/camera_rig.gd): offset mặc định `(0, 30, 30)`, FOV 30, `look_at` tự tính góc. Hàm `_follow()` **chưa viết** (chỉ có comment hướng dẫn). Hiện player.tscn đang dùng `Camera3D` gắn trực tiếp làm con của Player.

### Shader global (Project Settings → Shader Globals)
`wind_direction`, `wind_noise`, `wind_scale`, `wind_speed`, `wind_strength` – dùng cho hiệu ứng gió của cây cỏ.

## Input Map

`right` (D, →), `left` (A, ←), `up` (W, ↑), `down` (S, ↓), `jump` (Space), `attack` (J), `shoot` (K), `dash` (Shift), `echo` (Q), `time_switch` (U), `interact` (E). Deadzone 0.2, physical keycode.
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
