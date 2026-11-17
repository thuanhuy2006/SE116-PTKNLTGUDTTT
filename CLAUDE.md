# CLAUDE.md – Foxy Adventure (tên tạm)

Hướng dẫn cho Claude (và thành viên mới) khi làm việc trong project này. Trả lời và viết comment bằng tiếng Việt, giữ tên biến / hàm / node bằng tiếng Anh.

Tài liệu thiết kế gốc: **GDD v2 (24/10/2026)** – `GDD_Foxy_Adventure.docx`. Khi CLAUDE.md và GDD khác nhau về *thiết kế*, theo GDD; khi khác nhau về *code hiện có*, CLAUDE.md mô tả đúng hiện trạng.

## Tổng quan

- Game **action-adventure 3D**, camera top-down nghiêng khóa góc, **thiên về chiến đấu** (combat "sướng tay"), giải đố chỉ là phần nhẹ. Đồ án cuối khóa môn SE116.
- Foxy (chú cáo) giải cứu các vùng đất khỏi thực thể ngoài hành tinh bám vào các Lõi Sự sống. Mỗi khu vực: 1 màn khám phá + 1 màn boss; hạ boss → mở vũ khí mới + khu vực mới. GDD hiện tại **đã bỏ chủ đề động thực vật bị ký sinh** – không dùng ký sinh / tinh thể bám cây cho câu đố hay vật thể mới.
- **Cơ chế cốt lõi**: 4 vũ khí mở khóa dần (Kiếm – Rừng, Quạt – Sa mạc, Súng – Đầm lầy, Búa – Núi đá), nâng cấp skill bằng nguyên liệu rơi từ quái; **ngày – đêm chỉ có trong "khu ngày đêm"** của mỗi map (điểm nhấn, dùng ít).
- **Cơ chế Echo đã bị bỏ hoàn toàn** khỏi thiết kế. Code Echo còn sót trong project là di sản – không phát triển thêm, không dùng cho nội dung mới (xem mục "Code di sản").
- **Godot 4.7**, GDScript. Renderer **GL Compatibility** (GDD ghi Forward+ / Mobile nhưng project đang dùng Compatibility – giữ nguyên trừ khi cả nhóm quyết đổi). Physics 3D: **Jolt**.
- MVP theo GDD: Foxy, Kiếm + Quạt, 2 khu vực (Rừng rậm, Sa mạc) mỗi khu 1 màn khám phá + 1 boss, skill Mốc 1–2, mỗi map 1 khu ngày đêm, lửa trại, HUD và menu cơ bản.

## Trụ cột thiết kế (GDD 1.2) – dùng để quyết định khi phân vân

1. **Combat sướng tay**: sức mạnh nằm ở tay người chơi, không ở chỉ số. Game feel (hitstop, rung, âm thanh, đẩy lùi, nháy trắng) là ưu tiên.
2. **Vũ khí là chìa khóa**: mỗi vũ khí mở cách đánh mới và vùng đất mới, kể cả ở map cũ.
3. **Quay lại có lý do**: map cũ luôn còn khu ẩn, nguyên liệu, thử thách chờ vũ khí sau.
4. **Ngày đêm là khoảnh khắc đặc biệt**: dùng ít, mỗi lần dùng phải đáng nhớ.

## Nguyên tắc thiết kế màn (level design)

Hướng đi hiện tại của nhóm: **map rộng, cho người chơi tự khám phá và có nhiều không gian đánh quái**, không bắt người chơi đi tuyến tính qua chuỗi câu đố. Khi dựng / sửa màn:

- **Cấu trúc hub & nhánh** (GDD 6.1): hub trung tâm có lửa trại → 2 nhánh tỏa ra, mỗi nhánh 2–3 trận đánh + 1 đoạn khám phá bằng vũ khí của map → đường tắt về hub ở cuối nhánh → cổng boss. Thêm 1 khu ngày đêm và 1–2 khu ẩn (cần vũ khí map sau).
- **Không gian mở, nhiều lối**: vùng chơi là các "phòng" rộng nối nhau bằng nhiều đường (vòng lặp, lối phụ, đường tắt mở từ phía trong), không phải một hành lang dài. Người chơi được chọn đi đâu trước; vùng chưa đi tới được vẫn nhìn thấy (gợi tò mò, gợi khu ẩn).
- **Đấu trường đủ rộng để đánh**: khu đánh quái là mặt bằng phẳng, thoáng, tối thiểu khoảng **16 × 16 m** (đấu trường lớn / cao trào 24 × 24 m trở lên), ít vật cản ở giữa, có vài vật để tận dụng (cây cho Lợn rừng đâm vào, gờ thấp để nhảy chém). Camera thấy bán kính ~10 m quanh Foxy → đấu trường phải nằm gọn trong khung hình khi đứng giữa.
- **Hành lang nối** rộng ≥ 4 m (2 ô); lối 1 ô chỉ dùng cho lối phụ / khu ẩn ngắn. Không đặt trận đánh lớn trong lối hẹp (trừ khi cố ý, ví dụ lối hẹp có Lợn rừng để dạy né).
- **Nhịp màn**: xen kẽ *đánh – khám phá – nghỉ*. Trước khu đánh lớn có điểm đổi vũ khí an toàn / lửa trại. Mỗi loại quái mới được giới thiệu riêng (1–2 con) trước khi trộn vào bầy (GDD 6.4: giới thiệu → luyện tập → thử thách → kết hợp).
- **Câu đố vẫn nằm trên đường chính, nhưng giải bằng vũ khí**: câu đố là cách để người chơi *dùng vũ khí tương tác với map* mà vượt qua (kiếm chém dây leo / dây leo gai / khúc gỗ, quạt thổi đống lá – cát và hút vật ở xa, súng bắn công tắc xa / dây treo cầu, búa đập đá – sàn nứt – cọc; GDD 3.7, 5.4). Mỗi câu đố trên đường chính chỉ cần vũ khí của map hiện tại (hoặc map trước), giải nhanh, đọc được ngay trong khung hình; tránh chuỗi câu đố dài liên tiếp làm đứt nhịp đánh. Có thể kết hợp với quái (ví dụ chém đứt dây treo để thả khúc gỗ đè quái, bắn túi khí giữa bầy).
- **Câu đố phụ / khó hơn và chướng ngại cần vũ khí map sau** đặt ở nhánh phụ / khu ẩn (người chơi nhìn thấy từ lần đầu, quay lại sau), phần thưởng là rương, nguyên liệu, đường tắt. Không đặt chướng ngại cần đổi vũ khí ngay giữa khu đánh quái.
- **Thưởng cho khám phá**: góc khuất có rương, nguyên liệu, bình máu, khúc gỗ chém ra đồ; khu ẩn có trận đánh với quái mạnh hơn và rương 25–30 nguyên liệu.
- **Khu ngày đêm**: mỗi map 1 khu (Area3D giới hạn), có câu đố ngày đêm nhẹ + **quái tinh anh chỉ xuất hiện ban đêm**. Ngoài khu này không đổi được giờ.
- **Không để vật che Foxy**: camera nhìn từ phía nam → vật cao đặt ở phía bắc lối đi / đấu trường hoặc chỗ không đi được; phía nam giữ thấp (≤ 2 m). Vách cao phía nam một bãi phải lùi ra ≥ 10 m khỏi chỗ đi được (camera cách ~7,7 m về phía nam, cao hơn Foxy ~6,4 m).
- **Khe vực**: khe ≤ 8 m vượt được bằng nhảy + lướt; khe ≥ 10 m không vượt được (cần cầu / câu đố). Tầm bay tối đa trên nền phẳng (chạy + nhảy + lướt trên không) ~9,7 m.
- **Mép vách**: chỗ không muốn người chơi nhảy xuống thì chặn bằng gờ đá thấp + tường vô hình (xem `_rim_edges` trong `tools/forest_main_builder.gd`). Rơi ≥ 6 m mất máu (Foxy3D).
- Số lượt quái tham khảo: Rừng ~18, Sa mạc ~22, Đầm lầy ~24, Núi ~28 (GDD 6.2). Tối đa 2 quái tấn công Foxy cùng lúc (AttackToken).

## Hiện trạng project (cuối 10/2026)

Project đang **chuyển giao** từ bản 2.5D cũ (Foxy sprite + Echo + màn rừng giải đố tuyến tính) sang thiết kế GDD v2. Hiện có song song:

| Phần | Bản mới (theo GDD v2) | Bản cũ (di sản) |
|---|---|---|
| Nhân vật | `entities/player_3d/` – **`Foxy3D`** (model 3D `Foxy.glb`, xoay 360°, kiếm + búa, skill E, ultimate) | `entities/player/` – Foxy sprite `player.tscn` (pixel art billboard, Echo, bắn đạn) |
| Quái | `entities/enemies/forest/` – quái Rừng theo GDD (`ForestEnemy`: Thỏ, Ong, Lợn rừng, Bọ giáp tím, Sói đêm, Nhện rừng – model `assets/models/enemies/forest/`); `low_poly_mob.gd` (`LowPolyMob`) + `tests/wave_spawner.gd` cho phòng thử | `chaser_enemy`, `hedgehog`, `hanging_spider`, `thorn_beetle`, `echo_bat` |
| Boss | `entities/bosses/Eldeross/elderroot.tscn` (model boss rừng, chưa có AI) | `entities/bosses/thorn_parasite.gd` |
| Màn | **`levels/forest/jungle.tscn`** (main scene – màn 1-1 Rừng rậm, Foxy3D), `levels/test/desert_test.tscn` (sa mạc + kim tự tháp, hiện vẫn dùng Foxy sprite), `tests/foxy_3d_test.tscn` (phòng thử Foxy3D + đợt quái) | `levels/forest/forest_region.tscn` (13 câu đố + boss, xoay quanh Echo), `levels/forest/forest_1.tscn`, `tests/tutorial.tscn` |

- Nội dung mới **dùng `Foxy3D`**. Màn rừng mới là `jungle.tscn` (xem mục "Màn Rừng rậm"); `forest_region.tscn` chỉ còn để tham khảo.
- Chưa có: hệ thống nguyên liệu (Hổ phách rừng) / nâng cấp skill, chức năng lửa trại (mới có mô hình), rương (mới có mô hình `chest_spot`), Quạt và Súng (theo GDD), lướt / né hoàn hảo cho Foxy3D, boss 1-B, các autoload GameManager / ProgressionManager / SaveManager / AudioManager, camera rig theo GDD.

## Cấu trúc thư mục

```
assets/
  grid_map/forest|desert/  Model .glb + texture tile (nguồn cho MeshLibrary)
  meshlib/          MeshLibrary (.meshlib): block_, forest_, object_, desert_library
  models/           foxy/ (Foxy.glb), weapon/sword|hammer, jungle/ (tree, bush, bushwall, lotusleaf, bell, wood – bệ BeDo), desert/, private_ship/
  shaders/          sea_water, tree.gdshader, bushwall.gdshader…
  cuscene/          Video cutscene (Cuscene_Sword.ogv cho ultimate kiếm)
  sprites/          Pixel art của bản 2.5D cũ (foxy/, enemies/, palm/, smoke/)
  audio/ fonts/ ui/ textures/ particles/ materials/ backgrounds/
autoload/           day_night.gd (autoload DayNight)
entities/
  player_3d/        Foxy3D: foxy_3d.tscn/.gd, foxy_3d_animator.gd, weapon_holder.gd, states/
  player/           Foxy sprite (di sản) + player_health.gd (dùng chung)
  enemies/forest/   Quái Rừng theo GDD (ForestEnemy + rabbit, bee, boar, armored_beetle, night_wolf, spider)
  enemies/ bosses/  Quái cũ, boss
  objects/          trees/ (forest_tree), hedge/ (HedgeWall – tường bụi từ bushwall), desert/ (đồ trang trí sa mạc, rương, bẫy chông, đuốc), day_night_objects/, sea_water
  echo/             Echo (di sản)
levels/             forest/ (jungle.tscn – màn Rừng rậm mới; forest_region, forest_1 – màn cũ), test/ (desert_test)
scripts/            Code dùng chung: base_character, fsm/, level, camera_rig, day_night_cylce, day_night_object, node3d_factory, scriptsHeapler/ (HitArea3D, HurtArea3D)
components/         checkpoint, kill_zone, level_goal, day_night_zone, night_spawner, arena_encounter, pickups/ (health_pickup),
					collectible_seed, fireflies, pyramid_interior_zone, puzzle/, hazards/
tools/              EditorScript / builder chạy tay (File → Run / Ctrl+Shift+X)
tests/              Scene + autotest
ui/                 jungle_hud.gd (màn Rừng rậm), forest_hud.gd (màn cũ)
```

Quy ước: scene và script riêng của nó nằm cùng thư mục trong `entities/`; code dùng chung ở `scripts/`; tên file và thư mục `snake_case`.

## Kiến trúc chính

### Nhân vật: `BaseCharacter` (scripts/base_character.gd)
- Kế thừa `CharacterBody3D`; là lớp cha của cả Foxy sprite và `Foxy3D`. Trọng lực + `move_and_slide()`, coyote time, jump buffer, `jump()`, knockback (`knockback_timer` > 0 thì không ghi đè vận tốc), lướt (`can_dash`, `consume_dash`, `tick_abilities`; `dash_speed` 20, `dash_time` 0,2 s, `dash_cooldown` 0,5 s).
- **Trục**: Y hướng lên. Di chuyển ngang dùng `velocity.x`, `velocity.z`.
- Foxy nhảy cao khoảng 3 m (`jump_speed` 12, `gravity` 24): vượt được bậc 2 m, không vượt được 4 m. GDD đề xuất 2,5 m – chỉnh khi cân lại di chuyển.
- Bản sprite dùng hướng chuỗi `"up" | "down" | "left" | "right"` + animation `"<tên>_<hướng>"`; wall cling / wall jump chỉ với group `climbable`.

### `Foxy3D` (entities/player_3d/foxy_3d.gd)
- Hướng nhìn là góc quay 360° của `VisualRoot` (model, kiếm, hitbox); collider capsule không xoay. Di chuyển có gia tốc / giảm tốc (`acceleration` 45, `deceleration` 60, `air_control` 0,6).
- Animation qua `Foxy3DAnimator` (node `Animator`), không dùng hậu tố hướng.
- Vũ khí: `WeaponHolder` (con của BoneAttachment3D xương tay phải) giữ nhiều vũ khí, ẩn vũ khí không dùng; `switch_weapon(WEAPON_SWORD | WEAPON_HAMMER)`, phím 1 = kiếm, 4 = búa (action `weapon_sword` / `weapon_hammer` nếu có, không thì phím mặc định).
- States: Idle, Move, Jump, Fall, Attack, Hurt, Dead, SkillE, Ultimate (ultimate tìm quái gần nhất trong `ultimate_search_radius`, khóa camera, có cutscene video).
- Camera: `CameraPivot/Camera3D` con của Foxy3D (chúc ~40°, cách ~10 m, FOV 45). **Mục tiêu GDD**: chúc ~50°, cách ~14 m, FOV 40, bám có smoothing theo X/Z, look-ahead 1,5 m, giới hạn theo Area3D từng khu, zoom out 20% ở đấu trường / boss, vật che chuyển dither.
- **Lướt**: trên đất `dash_duration` 0,28 s (~5,3 m, để né trong combat); trên không `air_dash_duration` 0,2 s (~3,5 m), trong lúc lướt trên không vẫn rơi `air_dash_gravity_scale` 75% trọng lực (không lơ lửng), chạm đất giữa chừng thì dừng lướt (`states/dash.gd`). Cuối cú lướt giảm mượt (`ease_out_time` 0,07 s) về `exit_speed` 6,5 m/s ≈ tốc độ chạy – **không giữ quán tính 20 m/s** sau lướt. Tầm bay xa nhất trên nền phẳng (chạy + nhảy + lướt trên không) ~9,7 m. Chém lướt trên không chỉ lướt tới `air_lunge_scale` 40% (`states/attack_dash.gd`).
- **Chém lướt** (`Attack_Dash` / `Hammer_dash` / `Gun_dash`) là kỹ năng mở khóa: `Foxy3D.dash_attack_unlocked` (mặc định false). Chưa mở thì bấm chém trong lúc lướt → hết lướt ra đòn chém thường (đòn 1).
- **Ngắt chiêu** (`states/attack.gd`, `_cancel_into_dash_or_jump`): đang combo chém thường, lướt ngắt được mọi lúc; nhảy ngắt mọi lúc trừ lúc vũ khí đang quét (bấm lúc đó thì quét xong nhảy ngay). Búa (nặng): lướt / nhảy chỉ sau khi đập xong (bấm sớm thì giữ lệnh). Ngắt xong chém lại → combo về đòn 1.
- **Hỗ trợ nhắm khi chém (soft-lock)** – kiếm / búa / quạt (súng có `aim_at_nearest_enemy` riêng): đầu mỗi combo `Foxy3D.find_melee_target()` chọn quái / sóc còn sống trong `melee_aim_radius` 3,5 m, không bị vách / cây che. Đang giữ phím hướng thì chỉ xét quái trong ±`melee_aim_cone_deg` 60° quanh hướng đó (ưu tiên lệch ít); không giữ phím thì xét mọi hướng, chọn gần nhất. Đòn 2, 3 giữ mục tiêu cũ. Foxy xoay mượt theo mục tiêu tới lúc quét, và hút lại gần (dừng cách mặt quái `melee_pull_gap` 0,75 m, xa nhất `melee_pull_max` 2 m); đã sát thì bỏ cú lướt tới. Không có quái → nhắm vật tương tác đang sáng viền (`InteractHighlight.aim_candidates()`), chỉ quay mặt khi hướng hiện tại chém không trúng (`strike_would_hit`), không hút; vật ngay phía trước (±45°) và gần hơn quái thì ưu tiên vật. Kiểm tra: `t_soft_lock` trong `tests/forest_main_autotest.gd`.
- **Rơi cao mất máu**: đo từ điểm cao nhất lúc ở trên không; rơi ≥ `fall_damage_height` 6 m mất `fall_damage_base` 2 máu, cứ thêm 4 m mất thêm 1. Bị dịch chuyển (hồi sinh) thì đo lại.
- `InteractHighlight` (`components/interact_highlight.gd`, Foxy3D tự thêm): vật trong group `tail_hittable` cách Foxy ≤ 3,5 m sáng viền xanh lơ (shader `interact_highlight.gdshader` qua `material_overlay`). Vật khai báo `can_highlight()` / `highlight_point(from)` nếu cần; bỏ qua quái và sóc.
- **Chuỗi chém** (`states/attack.gd`): mỗi đòn có bảng thời gian riêng `sword_timings` / `hammer_timings` (Vector4: phát từ – sát thương từ – sát thương đến – nối đòn từ, theo tỉ lệ clip), đo từ chuyển động tay cầm vũ khí trong `Foxy.glb` để bỏ đoạn đứng yên đầu clip. Bấm chém lúc nào trong đòn cũng được đệm; tới mốc nối thì sang đòn kế ngay. Lướt tới giữ đà đang chạy (`carry_momentum`), trong lúc chém vẫn đi được `move_control` (35%) tốc độ; sau vùng sát thương đi tiếp để hủy đoạn thu vũ khí (ngắt bằng lướt / nhảy: xem "Ngắt chiêu"). Đổi clip / model thì đo lại bảng thời gian. `Foxy3DAnimator.play_from(clip, tỉ_lệ)` phát clip từ giữa; phát lại cùng clip dùng `seek(0)` (không `stop()`).
- Kiểm tra: `godot --headless --fixed-fps 60 --path . --script res://tests/foxy_3d_autotest.gd`.

### Máy trạng thái: `FSM` / `FSMState` (scripts/fsm/)
- Node con `States` chứa các node state; `fsm = FSM.new(self, $States, $States/Idle, debug)`. State thêm bằng code qua `add_state_node()` trước `FSM.new`.
- Tên state được **chuyển thành chữ thường**: `fsm.states.idle`… Đổi tên node state sẽ làm hỏng lời gọi.
- State có `_enter()`, `_exit()`, `_update(delta)`; `obj` là nhân vật. `change_state(...)` có hiệu lực ở lần update kế tiếp.

### Chiến đấu (hiện có)
- Máu Foxy: node con **`Health`** (`entities/player/player_health.gd`: `damage(amount, from_pos)`, `heal_full()`, signal `changed`, `died`) – dùng chung cho cả hai bản Foxy. GDD: máu tối đa 100, 1 nhát kiếm cơ bản = 10 sát thương, bất tử 1 s sau khi trúng đòn.
- Hitbox / hurtbox: `scripts/scriptsHeapler/hit_area_3d.gd`, `hurt_area_3d.gd`.
- Vật thể nhận đòn (giải đố): group `tail_hittable` + `on_tail_hit(attacker_pos, from_echo)` (tham số `from_echo` là di sản, luôn `false` với nội dung mới).
- **Quái Rừng – `ForestEnemy`** (`entities/enemies/forest/forest_enemy.gd`, `@tool` để thấy hình trong editor): CharacterBody3D layer 3, nhận đòn qua `HurtArea3D` con (layer 5 – `SwordHitbox` và ultimate của Foxy3D quét layer này), group `enemy`, `is_dead()`. **Không** cho quái vào group `tail_hittable` (kiếm sẽ trừ máu 2 lần).
  - Vòng trạng thái: IDLE/PATROL → CHASE (`detect_radius`) → WINDUP (nháy đỏ + vòng đỏ trên sàn, `windup_time`) → ATTACK → RECOVER; mất dấu quá `leash_radius` trong `leash_time` s thì về nhà hồi máu; STUN; DEAD = **thanh tẩy** (tinh thể tan, đổi màu, chạy đi rồi biến mất; 15% rơi bình máu).
  - Token tấn công: tối đa `MAX_ATTACKERS` = 2 quái đánh Foxy cùng lúc, con khác đứng vây.
  - Cảm giác đánh: hitstop phía quái (đứng hình 0,04–0,07 s), nháy trắng, đẩy lùi, rung camera (`h_offset` / `v_offset`), mảnh vụn bắn ra. Chưa có hitstop phía Foxy, âm thanh.
  - **Model**: `model_path` / `model_scale` / `model_offset` (lớp con đặt trong `_init`) → nạp `.glb` (assets/models/enemies/<vùng>/<tên>/) vào `body_pivot`, AnimationPlayer chạy clip theo trạng thái (`anim_for_state`: Idle/Move, Alert khi phát hiện, Telegraph kéo dãn theo `windup_time`, Attack theo `attack_anim_time()`, Hurt, Stun; chết = Faint → Flee chạy đi → thu nhỏ biến mất; `play_once(clip, lock)` cho clip một lần như Howl). Nháy trắng / đỏ qua lớp phủ `enemy_tint.gdshader` (material của .glb dùng chung giữa các con – không sửa trực tiếp). Không có model → dựng bằng code như cũ.
  - **Quái Sa mạc** (`entities/enemies/desert/`, cũng kế thừa `ForestEnemy`, GDD 5.1.4 chia máu /10, ST /5): Bọ hung 2 / 1 (bầy – một con thấy Foxy thì gọi cả đàn, lăn húc), Kền kền 3 / 1 (kế thừa `InfectedBee`: lượn cao rồi sà mổ), Bọ cạp 7 / 2 (vùi dưới cát – không đánh trúng – tới gần 5 m thì trồi lên; càng phía trước nhận 30%; ban đêm nhanh + đau hơn), Thằn lằn phun cát 5 / 2 (giữ khoảng cách, phun `SandOrb` – có `deflect()` chờ Quạt; bị áp sát thì nhảy lùi), Golem sa thạch 12 / 4 (giáp 6 điểm: còn giáp nhận 30%, búa mài giáp ×3; đấm đất tạo sóng cát – nhảy qua là né), Linh thể bão cát 25 / 3 (tinh anh ban đêm: bão quanh mình 5 s bật / 4 s tắt – đang bão nhận 35% và gây 1 ST/s khi đứng gần, `disperse_storm()` chờ Quạt; lướt chém theo vệt đỏ; 70% / 35% máu gọi 3 Hồn bão 1 / 1). Golem / Linh thể / Hồn bão chết bằng clip Dissolve.
  - **Rắn sa mạc** (bổ sung 11/2026, chưa có trong GDD; model chung `sand_snake/` – 2 bảng màu, clip thêm Spit): Rắn cát `DesertSandViper` 3 / 2 (gồng theo vệt đỏ, khóa hướng 0,18 s cuối, mổ lao 4,5 m; mổ xong nằm sõng 0,8 s nhận x1,5), Rắn tro `DesertAshAdder` 3 / 1 (giữ khoảng cách, phun `VenomGlob` bay vòng cung tới chỗ Foxy – vòng đỏ báo chỗ rơi – thành `PoisonPuddle` 3 s: chậm 60% + 1 ST / 0,8 s; áp sát thì mổ). Tinh anh ban ngày Hổ mang cồn cát `DesertDuneCobra` 28 / 3 (`dune_cobra/`: mang bành, vương miện gai, lục lạc): luân phiên phun quạt 3 cục nọc ↔ độn thổ (gò cát trườn theo Foxy, vòng đỏ khóa 0,65 s rồi phóng lên 4 ST), Foxy đứng sát thì quật đuôi vòng 2,8 m; dưới 50% gọi 2 Rắn cát. Đặt ở Đỉnh vọng cảnh (Arena14).
  - **Bọ sừng huyết tinh** `ForestRhinoBeetle` (bổ sung 11/2026, chưa có trong GDD; `forest/rhino_beetle/`) – tinh anh map Rừng, đợt 4 (cuối) của đấu trường khu 5 forest_main: 24 / 3, bay là là (model nổi ~0,3 m, gốc vẫn ở mặt đất). Đòn thường húc sừng lao 7 m theo vệt đỏ (húc vào vách / cây → choáng 2 s, nhận x1,5; hụt → sõng 0,7 s). Kỹ năng: bung cánh cứng (vòng đỏ) thả 3 `ForestBeetleLarva` (1 / 1, lao về Foxy, cắn xong tan, tự tan sau 8 s) – hồi 9 s, dưới 50% máu hồi nhanh hơn. Tinh anh này bỏ qua giới hạn 2 lượt tấn công (`_take_token`). Kiểm tra: `tests/rhino_beetle_autotest.gd`.
  - **Thông số cân bằng từng loại quái (11/2026)**: mỗi loại có file `data/enemies/<vùng>/<tên script>.tres` (thư mục forest / desert / swamp / mountain như assets quái; <vùng> = thư mục chứa script) (Resource `EnemyStats`, `entities/enemies/enemy_stats.gd`): máu, sát thương, tốc độ chạy, tầm phát hiện, **tốc độ tấn công** – `attack_speed` (hệ số chung, 0,8 = chậm 20%) và từng khâu `windup_time` / `recover_time` / `attack_cooldown` (giây, chia cho `attack_speed`). `ForestEnemy.type_stats()` tự nạp file theo tên script lúc `_ready` → số trong file THẮNG số trong scene / `_init` (sửa file là mọi con loại đó đổi theo, không cần sửa scene). Con nào muốn giữ số đặt tay: tắt `use_type_stats`; gán `stats` = file khác để làm biến thể. Loại quái mới: chạy `tools/generate_enemy_stats.gd` (tạo file còn thiếu, không ghi đè file đã chỉnh; `-- force` tạo lại hết). Test `t_stats` trong `tests/desert_enemies_autotest.gd`.
  - **Nhịp đánh / báo đòn (11/2026, mọi quái)**: các file thông số khởi đầu đã chậm hơn bản cũ (báo đòn ×1,35 tối thiểu 0,6 s, hồi ×1,5, chờ 0,8 s). Không có file thì dùng `windup_scale` / `recover_scale` / `min_windup` của ForestEnemy như cũ. Lúc WINDUP luôn có dấu "!" trên đầu (`show_alert`, sáng lên 0,2 s cuối) và 0,15 s cuối khóa hướng (`windup_aim_lock`, `windup_locked()`). Đòn lao / húc vẽ vệt đỏ đúng quãng lao (`show_lane(length, width, grow, locked)` / `hide_lane()`); đòn nhiều điểm rơi dùng `make_ground_ring()`.
  - **Model đại tu 11/2026** (script sinh `enemies_export/chibi_monsters.py`, ngoài repo): khối mịn (đổ bóng mượt, cạnh > 42° vẫn sắc), lớp chi tiết `DETAILS` (khớp chân, móng, lông, gai…), golem dựng lại từ tảng đá góc cạnh + khung ôm lõi phát sáng. Bóng khe (AO) + loang sáng tối nướng vào màu đỉnh COLOR_0 → `ForestEnemy._use_vertex_colors()` bật `vertex_color_use_as_albedo` cho material của model (Godot không tự bật). Mọi chi tiết phải dính vào thân (kiểm bằng script `float_check`) – TRỪ quái thể khí / linh thể (`FREE_FLOAT` trong script sinh: Linh thể bão cát, Hồn bão, Linh thể đầm lầy): đầu, bàn tay, các vòng xoáy, mảnh vụn bay tự do. Lớp khối góc cạnh theo mẫu golem (`CHUNKS` / `armor()`): lông thành chùm khối, mai / vỏ thành tấm giáp, vảy thành mảng.
  - Map 2 (`levels/desert/desert_region.tscn`) chứa instance `DesertEnemies` = `levels/desert/desert_enemies.tscn`, dựng bằng `tools/place_desert_enemies.gd` theo bảng `PLAN` (đặt theo các marker `CombatArenas`, dò độ cao địa hình; GHI ĐÈ desert_enemies.tscn, không đụng map). Kiểm tra: `godot --headless --fixed-fps 60 --path . --script res://tests/desert_enemies_autotest.gd -- all`.
  - Bộ model có sẵn cho cả 4 vùng (Đầm lầy, Núi chưa có code quái); clip chung: Idle, Move, Alert, Telegraph, Attack, Hurt, Stun, Faint, Flee (+ riêng: Howl, Dig, Swim, Dissolve…). Model quay mặt +Z.
  - Lớp con ghi đè `_build_visual()` (dựng hình bằng code khi không có model: `add_part`, `add_crystal`), `_build_fx()` (hiệu ứng không thuộc thân), `_attack_start()` / `_attack_update()`, và các hook (`damage_multiplier`, `_on_hit_reaction`, `stun_duration`...). Gây sát thương bằng `try_hit_player(reach)` / `hurt_player(dmg)`.
  - Thông số (1 nhát kiếm = 1 sát thương, Foxy3D ở màn Rừng có 20 máu): Thỏ 2 máu / 1 ST, Ong 2 / 1 (bay, bổ nhào rồi ở sát đất 0,8 s), Lợn rừng 6 / 3 (lao thẳng, đâm cây / vách thì choáng 2 s, nhận x1,5 ST khi choáng), Bọ giáp tím 7 / 2 (mai phía trước chỉ nhận 30%; đòn khi Foxy cầm búa luôn đủ ST), Sói đêm 20 / 4 (tinh anh, vồ 2 lần liền, dưới 50% máu tru gọi 2 thỏ; báo đòn bằng vệt đỏ trên đất đúng hướng + độ dài cú vồ, 0,2 s cuối lúc gồng khóa hướng; giữa 2 cú vồ khựng 0,35 s, chỉ xoay ≤ 45°; nghỉ 1,2 s sau chuỗi vồ – lướt ngang khi vệt khóa là né được, test `wolf_dodge`), Nhện rừng 3 / 1 (tầm xa: phun tơ trúng thì Foxy chậm 50% trong 2 s – `Foxy3D.apply_player_slow`; áp sát thì nhảy cắn).
- Theo GDD (chưa làm): hitstop phía Foxy (dừng AnimationPlayer), né hoàn hảo, giáp hồi lại, dữ liệu sát thương / máu để trong Resource.

### Ngày – đêm
- Autoload **`DayNight`** (autoload/day_night.gd; GDD gọi là TimeManager) giữ `is_night`, phát `time_changing(to_night)` rồi `time_changed(is_night)`. Gọi `DayNight.toggle()` / `DayNight.set_night(bool)`.
- `scripts/day_night_cylce.gd` gắn vào `DirectionalLight3D`: xử lý phím `time_switch`, tween mặt trời / mặt trăng (`moon_energy` 0,3), đặt `warning_time`, `cooldown`. Màn thiếu node này thì bấm phím không có tác dụng.
- **`DayNightObject`** (scripts/day_night_object.gd): lớp cha cho vật đổi theo giờ (node con `Visual` + các `CollisionShape3D`; `active_time` DAY/NIGHT; không hoạt động thì mờ + tắt va chạm; chờ player rời đi mới bật va chạm; ghi đè `_on_state_changed`). Vật mới đổi theo giờ phải kế thừa lớp này.
- **`DayNightZone`** (`components/day_night_zone.gd`, Area3D): phím `time_switch` (đang là U – GDD muốn Q nhưng Q đang là ultimate) CHỈ đổi giờ khi Foxy đứng trong khu. Rời khu → cả màn về ngày nhưng khu nhớ trạng thái; quay lại → khôi phục. Màn có khu phải đặt `handle_input = false` cho `day_night_cylce.gd` (đèn mặt trời). HUD (`jungle_hud.gd`) chỉ hiện biểu tượng ngày/đêm khi ở trong khu.
  - **Năng lượng đổi giờ** (`use_charges`, `max_charges` – Rừng trăng ở forest_main: 1 nấc): mỗi lần đổi tốn 1 nấc, hết nấc thì Q không có tác dụng; nạp lại bằng cách đứng lên **Đền Nhật Nguyệt** (`SunMoonShrine`, `components/puzzle/sun_moon_shrine.gd` – bệ đá tròn, bậc thang, 4 cột lửa mặt trời / trăng, mặt đền vẽ bằng shader `sun_moon_emblem.gdshader`; gọi `recharge()` của khu chứa nó; group `highlightable` nên sáng viền khi lại gần). `lock_rects` (x0, z0, x1, z1): vùng không đổi được giờ (mê cung trong sương). HUD hiện ◆ / ◇ theo số nấc.
- **`NightSpawner`** (`components/night_spawner.gd`): các ForestEnemy con (đặt `start_active = false`) chỉ hiện ban đêm; trời sáng thì lui về chỗ cũ, hồi máu.
- Chưa theo GDD: thời gian chuyển / hồi (đang theo `cycle_duration` 2 s của đèn mặt trời: chuyển 1 s, hồi 1 s).
- **Mực nước** (`sea_water.gd`): ban đêm dâng `rise_height` (0,7 m). Node cần nổi theo nước thêm vào group `floating`.

### Màn chơi: `Level` (scripts/level.gd) và components/
- Node gốc mỗi màn gắn `level.gd`: gán `player`, `spawn_point`. Level tự thêm player vào group `player`, nối signal của group `checkpoint`, `kill_zone`, `level_goal`, và `Health.died` để hồi sinh.
- `Checkpoint`, `KillZone` (rơi vực → về checkpoint; GDD: chỉ trừ một lượng máu), `LevelGoal`. Node `EditorNotes` chứa Label3D ghi chú, chỉ hiện trong editor.
- Màn dựng bằng code: builder trong `tools/` (`jungle_builder.gd`, `desert_test_builder.gd`, `forest_region_builder.gd`…) **ghi đè** file .tscn – scene đã chỉnh tay thì không chạy lại builder.
- `ArenaEncounter` (`components/arena_encounter.gd`): Foxy vào vùng → đóng `lock_gates`, quái ra theo từng node con "Wave…" (ForestEnemy `start_active = false`); hết đợt → mở lại cổng + `reward_gates`, phát `cleared`.
- Câu đố dùng vũ khí (`components/puzzle/`, group `tail_hittable` + `on_tail_hit`, Foxy3D gọi qua `strike_objects()` – tầm ~2 m trước mặt):
  - `CuttableVine` – mành dây leo chắn lối, chém 2 nhát thì đứt hẳn.
  - `ThornHedge` (DayNightObject DAY) – dây leo gai: ban ngày chắn + đâm (2 ST), ban đêm cuộn lại; chém 1 nhát rút xuống 10 s rồi mọc lại. Tạo bằng `ThornHedge.make(...)`. `cuttable = false`: gai sắt, chém không rút (cửa mê cung Rừng trăng – chỉ qua được ban đêm).
  - `ChoppableLog` – khúc gỗ, 3 nhát vỡ, rơi bình máu.
  - `WeaponObstacle` – chướng ngại khu ẩn cần vũ khí map sau: BOULDER (Búa – Foxy3D cầm búa chém là vỡ), LEAF_PILE (Quạt), EYE_SWITCH (Súng); gọi `clear_obstacle()` khi vũ khí đó làm xong.
  - `VineGate` – cổng rễ `open()` / `close()` (cửa đấu trường, đường tắt, cổng boss).
  - `VineWall` – mành dây leo (model `vine_curtain_large_*`) chắn lối, chém 1 nhát là đứt, mở hẳn.
  - `RootKnot` + `RootNetwork` – củ rễ (3 nhát) nối bằng gân rễ (đường XZ, độ cao dò địa hình – GridMap hoặc ForestTerrain – lúc chạy) về một bụi gai; đứt hết củ thì gân rễ khô dần, tới bụi gai thì `is_on` (nguồn cho RootGate). `sink` / `sink_ease`: lún gân rễ xuống đất, hai đầu trồi dần lên.
  - `EnemyClearSource` (`components/puzzle/enemy_clear_source.gd`) – nguồn cho RootGate: `is_on` khi mọi quái trong `enemies` đã bị hạ (cổng đầu cầu treo sau 2 Sói tinh anh ở forest_main).
  - `HangingLog` – khúc gỗ treo trên giá: chém cọc buộc dây (hoặc Lợn rừng đâm cột giá – hook `on_boar_crash`) → gỗ rơi đè công tắc nặng / quái.
- **Lia camera khi cổng mở** – `CameraFocus.show(node, pos, hold, on_arrive)` (`components/camera_focus.gd`) → `Foxy3D.focus_camera_on()`: khóa điều khiển (`cinematic_lock`), Foxy bất tử, camera lướt tới chỗ đó ~1,1 s, giữ `hold` (mặc định 1,8) s rồi lướt về ~1,1 s; nhiều yêu cầu thì lia lần lượt; chỗ đó cách Foxy < 7 m (đang trong khung hình) thì chỉ rung nhẹ. Đang dùng: RootGate mở lần đầu do câu đố (`announce`, bỏ qua 1 s đầu màn và cổng theo giờ), `VineGate` / `HedgeGate.open(announce)` (đấu trường: cổng khóa không lia, cổng thưởng lia), BeehiveTrap khi nhặt nụ hoa (dây leo nở đúng lúc camera tới). Autotest tắt bằng `camera_focus_enabled = false` (bật lại trong `t_gate_focus`).
- **Checkpoint** (`components/checkpoint.gd`, model `assets/models/checkpoint/checkpoint.tscn`): chưa kích hoạt = đá xám "thở" nhẹ + đốm sáng lững lờ; đang là điểm hồi sinh = lửa xanh trên đá, vầng sáng, cột sáng mờ, đèn; đã kích hoạt trước đó = lửa nhỏ dịu. Chạm vào: vòng sáng lan trên đất, cột sáng, tia lửa, đá nảy, hồi đầy máu, HUD "Đã lưu điểm hồi sinh"; chạm lại trụ cũ thì nó thành điểm hồi sinh hiện tại.
- **Câu đố không dùng chữ**: forest_main chỉ giữ đá gợi ý (`hint_stone.gd`) cho mẹo đánh quái; câu đố phải tự rõ bằng hình: vật tương tác được phủ sáng viền xanh lơ khi Foxy lại gần (`InteractHighlight`, shader `interact_highlight.gdshader` blend_mix – vàng cũ bị lẫn với nền cỏ / lá); thứ tự chém 3 cọc dây leo theo hàng bụi hoa trên gò (trái → phải); cọc dây leo khép nụ (`FlowerVinePost.bloomed = false`) có bóng nụ hoa trống nhấp nháy trên xà; tổ ong vỡ → món đồ nằm trong bọc mật giữa bầy ong, vòng hạt sáng dần theo số ong bị hạ, hạ hết thì bọc vỡ, món đồ rơi kèm cột sáng; nấm nhún ban đêm có đom đóm nhún nhảy trên mũ.
- `HealthPickup` (`components/pickups/`) – bình máu, hồi 25% máu tối đa. Thêm vào cây bằng `add_child.call_deferred` nếu đang trong callback va chạm.

### Map rừng mới (levels/forest/forest_v2.tscn) – đang dựng (11/2026)
- Theo bản phác v6: ① Bìa rừng → ② Bãi hoa ong → Ngã ba → ③ Thung lũng → lối rễ về Ngã ba → ④ Rừng trăng → cầu treo → ⑤ Đấu trường → bãi thợ rèn → Boss. `forest_main.tscn` giữ nguyên.
- Bố cục là **dữ liệu** trong `tools/forest_v2_layout.gd` (viền đảo, khu bầu dục gồ ghề, đường mòn, suối / sông / hồ, vực, bậc thang, cụm cây); `tools/forest_v2_builder.gd` (`ForestV2Builder`, kế thừa `ForestMainBuilder`) làm mượt Catmull-Rom rồi rải thành lưới. Chạy `tools/build_forest_v2.gd` (File → Run) – ghi đè `forest_v2.tscn` và `forest_v2_terrain.res`.
- **Địa hình liền khối**: lưới độ cao mịn 0,5 m (`ForestTerrainData`, .res nhị phân nén) → `ForestTerrain` (`components/terrain/forest_terrain.gd`, @tool) dựng mesh theo khối 32 m + `HeightMapShape3D` lúc `_ready` (không lưu vào scene). Mép khu / vách / bờ nước cong theo bố cục; đỉnh trên vách lệch ngang ngẫu nhiên. Shader `forest_terrain_mesh.gdshader`: lớp nền (R đất lộ, G lá khô, B rêu) lấy từ màu đỉnh, mặt đứng nhận bằng pháp tuyến mặt (dFdx/dFdy), đá chiếu 3 mặt, viền cỏ mép trên theo UV2.x. `height_at(x, z)` để dò mặt đất.
- Lưới ô 2 m (`_kind` / `_h`) vẫn giữ để trồng cây và đặt đồ (`_p()` lấy độ cao từ lưới mịn). Bậc thang = dốc 45° trong địa hình (va chạm) + bậc đá chỉ để nhìn (`_build_stairs`); đầu đường mòn lấn qua hàng bậc được kéo về đúng tầng (`_stair_band`).
- Nước: `FlowWater` (`entities/objects/water/flow_water.tscn/.gd`, @tool) – dải nước dựng lúc `_ready` dọc `points` (tim dòng), shader `flow_water.gdshader`: UV = mét ngang / xuôi dòng nên vệt sáng trôi theo dòng cả khi uốn cong; màu theo độ sâu thật (depth buffer, như sea_water), bọt trắng sát bờ, trong nhẹ thấy đáy, phản chiếu trời, bọt đầu / cuối dòng (`start_foam` / `end_foam`) ở chỗ thác. Sông, suối, hồ (FlowWater thẳng, chảy rất chậm) đều dùng nó. Thác: `flow_waterfall.tscn` (script `waterfall.gd`, shader `flow_waterfall*.gdshader` – bản mịn cùng bảng màu). `river_water` / `waterfall` / `sea_water` cũ giữ nguyên cho map khác.
- **Trộn cây và trang trí** (đã đưa vào map): `ForestTree.variant` (PackedScene, để trống = cây gốc) thay hình bằng kiểu mới lúc chạy (node "Variant" không lưu), va chạm / cỡ giữ nguyên. Tỉ lệ kiểu cây theo vùng: `TREE_MIX` trong layout (Bìa rừng keo xòe, Rừng trăng cây hoa, Ngã ba / đấu trường thông + cây thu…). Cổ thụ mốc `LANDMARKS` đặt trong các bãi người chơi đi qua (instance `entities/objects/trees/ancient_tree.tscn`, bỏ cây thường và đồ trang trí quanh gốc). Cây kiểu mới cách lối đi > 2 ô dùng bản tán nhẹ `<kiểu>_lite.tscn` (40% số lá, lá to hơn). Đồ trang trí: `tools/forest_v2_decor.gd` rải theo lưới mịn (mép bãi: cỏ cao, dương xỉ, bụi hoa, nấm, thường xuân; bãi trống: đám hoa dại, Bãi hoa ong dày hơn; dưới tán: dương xỉ cao, gốc cây, khúc gỗ, cây khô; vách: đá, sỏi; bờ nước: lau sậy; hồ: lá súng) → `levels/forest/forest_v2_decor.scn` (nhị phân, MultiMesh theo ô 48 m; đồ có va chạm chỉ trên ô cây). **Dựng lại cần renderer** (chạy trong editor; headless thì MultiMesh rỗng).
- **Môi trường âm u** (`ForestV2Builder._build_environment`): nắng dịu (`max_sun_energy` 1,15, cao 48°, bóng 2 tầng, 35 m, độ đậm bóng `shadow_opacity` 0,9), ánh sáng môi trường màu xanh lam lục tối (0,4), tone mapping Filmic phơi sáng 0,82, tương phản 1,12, bão hòa 0,92, sương theo độ sâu xanh lam xám từ 20 m tới 75 m; cỏ của `forest_terrain_mesh_material.tres` ngả xanh mát. Hạt bay quanh Foxy: `ForestAmbience` (`components/forest_ambience.gd`, node `Environment/ForestAmbience`) – lá rơi tự sáng nhẹ + bụi phấn cộng sáng (CPUParticles3D bám người chơi, số hạt cố định); ban đêm bụi phấn thành đốm xanh như đom đóm.
- **Tia nắng, glow, tông ngày – đêm** (cũng trong `_build_environment`): glow nhẹ (ngưỡng HDR 1,0, soft light – chỉ chỗ rất sáng lan sáng). Cả rừng chung một tông, **không đổi theo khu**: ngày = tông âm u mát đặt sẵn trong Environment; đêm = tím xanh, sáng môi trường cao hơn, sương thấp. `ForestMood` (`components/forest_mood.gd`, node `Environment/ForestMood`) chuyển dần giữa hai tông theo `current_time` của đèn Sun (bảng `NIGHT` trong script) và dời mức sương thấp ban đêm theo mặt đất dưới Foxy (`ForestTerrain.height_at`, không theo y của Foxy). Tia nắng xiên: `LightShafts` (`components/light_shafts.gd`, nhóm `Environment/LightShafts`, vị trí = `SHAFTS` trong layout) – ống hở cộng sáng `assets/shaders/light_shaft.gdshader`, dùng chung 1 material, chỉ hiện ban ngày. Tia cố ý nghiêng về phía bắc–tây (xa camera) chứ không theo hướng mặt trời, để nhìn từ trên xuống vẫn thấy.
- Kiểu cây mới (`assets/models/jungle/tree_variants/`, dựng bằng `tools/build_tree_variants.gd`): keo xòe, thông tầng, cây hoa, cây thu (`tools/tree_variant_builder.gd` – tán lá billboard như cây gốc, mặt nạ hình lá riêng trong `assets/textures/leaf_masks/`) và cổ thụ `gnarled.tscn` (`tools/gnarled_tree_builder.gd`, đơn vị mét, thân xoắn có hốc, rễ bạnh, rêu rủ). Cùng lần dựng sinh `entities/objects/trees/ancient_tree.tscn` (StaticBody3D: Model = gnarled.tscn + va chạm bám hình: lăng trụ thân chừa hốc phía +Z, trụ thân trên, hộp thành đứng ≥ 1,1 m dọc từng rễ → chỉ nấp được vào hốc, không đi xuyên rễ; nhảy thì qua). Sửa hình cổ thụ → chạy lại builder rồi dựng lại forest_v2. Thân mọi cây (kể cả `tree.tscn`) phủ `tree_bark_painted.png` theo tọa độ thế giới.
- **Quái + câu đố** (`tools/forest_v2_gameplay.gd` – `ForestV2Gameplay`, builder gọi sau khi dựng cầu; dùng lại câu đố / helper của `ForestMainBuilder`; mỗi vị trí được kiểm tra nằm trên đỉnh mịn đi được, lệch thì in cảnh báo khi dựng). Mạch chơi bắt buộc ③ trước ④. Đã làm (đợt 1):
  - ① Bìa rừng: 3 Thỏ, khúc gỗ, 2 đá kê qua suối (lối từ bãi xuất phát), mành dây leo `VineWall_Z1` chắn lối lên ②.
  - ② Bãi hoa ong: 3 Ong + 2 Thỏ; sóc S1 trộm nụ hoa cọc 3 → ném lên tổ ong (dưới cụm cây 14, 88) → 3 đợt ong → nụ hoa; chém 3 cọc dây leo theo hàng hoa mép bắc (vàng → hồng → xanh) → `Gate_NgaBa` mở.
  - Ngã ba: lửa trại + checkpoint, không quái; `Gate_North` (lên Rừng trăng) mở khi `RootNetwork_NgaBaNorth` héo.
  - ③ Thung lũng: bờ tây Lợn + 2 Thỏ, bờ đông Lợn lẻ; 3 củ rễ (bờ tây, bờ đông, trong hang đông) – gân rễ bện thừng (mảnh, lún `sink` 0,18 m giữa đường, hai đầu trồi lên cắm liền vào chân vòm củ rễ / gốc bụi gai cổng) chạy dọc lối rễ về cổng bắc Ngã ba. **Cứu sóc** (lần gặp sóc thứ 2 – sóc chỉ xuất hiện 2 lần): sóc `SquirrelRescue` (`entities/npc/squirrel/squirrel_rescue.gd`, kế thừa SquirrelThief) ngồi co rúm giữa Bọ giáp + 2 Thỏ (`guards`), hiện khi S1 xong; hạ hết → sóc dẫn đường tới cửa hang đông, gặm đứt bụi gai (`is_on` → `Gate_Cave` mở), chui vào hang; trong hang củ rễ 3 + rương.
  - Chưa làm (đợt 2): ④ Rừng trăng (mê cung sương, đền, nhện, 2 sói – không có sóc), cầu treo qua vực, ⑤ Đấu trường, bãi thợ rèn, cổng boss.
  - Kiểm tra: `godot --headless --fixed-fps 60 --path . --script res://tests/forest_v2_autotest.gd -- all` (ground stones gate_z1 vines zone2_chain rescue root_network).
- **Tối ưu** (11/2026): mật độ cây theo khoảng cách tới chỗ đi được `TREE_KEEP_V2` (sát lối 100%, 2 ô 70%, 3 ô 45%, 4–6 ô 25%, xa hơn 12–15%, ngoài 10 ô `FAR_KEEP` 10%) → ~2.400 cây, ~18,6 nghìn node, 280–560 draw call ở các bãi (trước: ~4.070 cây, 30,7 nghìn node, 760–1.050). Cây cách lối đi ≥ 3 ô không đổ bóng (`ForestTree.cast_shadows`), đồ trang trí nhỏ (`DECOR_NO_SHADOW`) cũng vậy. Quái ở xa ngủ: `ForestEnemy.sleep_distance` 34 m (chỉ khi đứng / tuần tra) – bỏ qua AI, vật lý, tắt AnimationPlayer.
- **Truy vấn hình cầu gần đất**: `HeightMapShape3D` của ForestTerrain trả về nhiều kết quả (mỗi tam giác chạm) trong `intersect_shape` → lấp đầy giới hạn kết quả, đòn chém / đạn bỏ sót vật. Truy vấn nào cần tìm vật / quái phải thêm `ForestTerrain.query_exclude()` vào `exclude` (đã làm ở Foxy3D, gun_bullet, push_boulder, day_night_object).
- Cây cỏ mặt đất (`assets/models/jungle/flora/`, dựng bằng `tools/build_ground_flora.gd` → `tools/ground_flora_builder.gd`): fern, fern_tall, ivy (mảng nằm sát đất), lily (thả ở mặt nước), dead_oak, dead_small (cây khô). Hình khối lấy từ `Low poly foliege.blend` (glb trong `flora/source/`), lá dùng shader `flora_card.gdshader` (hình từ alpha, màu theo bảng màu game, đung đưa nhẹ), cây khô phủ `tree_bark_painted.png`. Không có va chạm.

### Màn Rừng rậm (levels/forest/jungle.tscn) – màn 1-1 theo GDD v2
- **Main scene.** Dựng bằng `tools/jungle_builder.gd` (chạy `tools/build_jungle.gd`, File → Run) – builder **ghi đè** scene; nếu đã chỉnh tay trong editor thì sửa tiếp bằng tay, đừng chạy lại builder (hoặc sửa bố cục trong builder rồi dựng lại từ đầu).
- Bố cục (lưới ô 2 m, `AREAS` / `RAVINES` / `STAIRS` / `HEDGES` / `PILLAR_TREES` trong builder; xem `EditorNotes` trong scene):
  - A Bìa rừng (xuất phát, dây leo chắn lối) → B Bãi thỏ (2 Thỏ) → C Bãi cỏ ong (3 Ong) → bậc lên **D Hub lửa trại**.
  - Tây: E **Rừng trăng** (khu ngày đêm, dây gai lối vào, đá trăng qua vực chỉ có ban đêm) → F Lùm sói (2 Sói đêm canh rương).
  - Đông: G Lối lợn rừng (cây giữa lối cho lợn đâm) → H Bãi bọ giáp (Bọ giáp + 2 Thỏ, khúc gỗ) → bậc lên **J Đấu trường rễ** (đợt 1: 3 Thỏ + 3 Ong; đợt 2: Lợn rừng + 2 Thỏ). Thắng → mở đường tắt về Hub (phía tây) và cổng boss (phía bắc, `LevelGoal` = sang màn 1-B).
  - Khu ẩn: hang lá khô (Quạt) cạnh A, gò xa bên kia vực có mắt công tắc (Súng) cạnh C, hang sau tảng đá (Búa, có Bọ giáp canh) ở H.
- Cây: `forest_tree.tscn` trồng trong 6 ô quanh chỗ đi được; cỡ chọn theo khoảng cách tới lối đi ở phía bắc (gần phía nam lối đi → bụi / cây thấp). Tường bụi `HedgeWall` chỉ đặt ở mép bắc / đông / tây.
- Kiểm tra: `godot --headless --fixed-fps 60 --path . --script res://tests/jungle_autotest.gd -- all` (hp vine rabbit bee boar beetle log thorn zone boulder arena; chạy ~5 phút).

### Màn rừng cũ (levels/forest/forest_region.tscn) – di sản, sẽ thiết kế lại
- Scene đã **chỉnh tay** – KHÔNG chạy lại `tools/build_forest_region.gd` (mất chỉnh sửa). Phần lớn câu đố xoay quanh Echo (hẻm gió `EchoGorge3`, đá cộng hưởng, công tắc đè…), không còn hợp thiết kế mới.
- Phần tái dùng được: địa hình GridMap, **cây rừng** `entities/objects/trees/forest_tree.tscn` (StaticBody3D + model `assets/models/jungle/tree/tree.tscn`, hộp va chạm 2 × 16 × 2 m; đặt ở tâm ô – tọa độ x, z lẻ; chọn `size`: BUSH 1,3 m, SMALL 3,5, MEDIUM 4,6, NORMAL 5,8, TALL 6,7; tán lá rút gọn `tree_canopy_lite.tres`, dựng lại bằng `tools/build_tree_lite.gd`), dây leo / dây leo gai ngày đêm (`ThornVine`, `climb_vine`), hazards (bụi gai, nấm nhún, cầu mục, khúc gỗ lăn…).
- Sau khi đổi cây / địa hình: `godot --script res://tools/fit_tree_sizes.gd -- res://levels/forest/forest_region.tscn` (cần renderer) để tự chọn cỡ cây không che Foxy.
- Shader lá `assets/shaders/tree.gdshader`: `color` → `shade_color` theo chiều cao, `light_steps`, `rim_strength`, `tint_variation`.

### Shader global (Project Settings → Shader Globals)
`wind_direction`, `wind_noise`, `wind_scale`, `wind_speed`, `wind_strength` – hiệu ứng gió cây cỏ. Không dùng shader khoét lỗ theo vị trí Foxy.

## Input Map

**Mục tiêu theo GDD (3.3)**: WASD di chuyển · Space nhảy · **Chuột trái** đánh thường · **Chuột phải** lướt / né · **1–5 hoặc cuộn chuột** đổi vũ khí · **Q** đổi ngày đêm (chỉ trong khu ngày đêm) · **E** skill · **R** ultimate.

**Hiện có trong project.godot** (chưa chuyển sang GDD): `right/left/up/down` (WASD + mũi tên), `jump` (Space, K), `attack` (J), `attack2` (I), `dash` (L), `echo` (Q, O – di sản), `echo_cancel` (R – di sản), `ultimate` (Q – **trùng phím với `echo`**), `time_switch` (U), `interact` (E). Foxy3D đổi vũ khí bằng phím 1 / 4 (không qua action).
- Khi chuyển sang bộ phím GDD: bỏ `echo`, `echo_cancel`; thêm action chuột và `skill`, `weapon_1..5`; sửa qua `tools/init_input_map.gd` (sửa `ACTIONS` rồi chạy) để script và project.godot đồng bộ.
- Đọc input qua tên action; di chuyển dùng `Input.get_vector("left", "right", "up", "down")`.

## Code di sản (Echo và bản 2.5D)

Không thêm tính năng mới dựa trên các phần sau; khi gỡ phải kiểm tra tham chiếu trong scene trước:
- Echo: `entities/echo/`, logic Echo trong `entities/player/player.gd` + `states/attack.gd`, `components/puzzle/echo_stone`, `bat_nest`, `wind_gorge`, `reset_stone` (`pressure_switch` còn dùng được: nhận player / vật nặng), `entities/enemies/echo_bat`, các nhánh `echo` trong hazards / quái / boss cũ, `tests/test_echo_mechanism.gd`, các test "n…" và `mech` trong `tests/forest_region_autotest.gd`.
- Foxy sprite (`entities/player/`), quy tắc art pixel (`assets/sprites/foxy/fox_hat/README.md`), Y-billboard + `scale.y = 1.41421` – chỉ còn ý nghĩa với màn cũ.

## Quy ước code

- GDScript có kiểu tĩnh (`var hp: int`, `-> void`, `:=`). Thụt lề bằng tab.
- `class_name` cho lớp dùng lại; comment tài liệu bằng `##`.
- Thông số gameplay để `@export` hoặc hằng số đầu file; số liệu cân bằng (máu, sát thương, giá skill) nên gom vào Resource (GDD 9.4).
- Giao tiếp giữa scene bằng signal (con báo lên cha / autoload phát sự kiện); cha gọi hàm xuống con. Tránh `get_node` đường dẫn dài xuyên scene.
- Physics layer theo GDD 9.7 (chưa đặt tên trong Project Settings): 1 World, 2 Player, 3 Enemy, 4 PlayerHitbox, 5 EnemyHitbox, 6 Pickup, 7 Hazard, 8 TimeObject, 9 Obstacle.

## Lưu ý khi sửa project

- Không sửa hay commit `.godot/`. Không xóa file `.uid` / `.import`, không tự đổi `uid://...`.
- Hạn chế sửa `.tscn` / `.meshlib` bằng tay; đổi tên / di chuyển file trong editor Godot để cập nhật tham chiếu.
- Renderer là GL Compatibility: không dùng tính năng chỉ có ở Forward+ (CompositorEffect, `RenderingDevice`, SDFGI, volumetric fog...).
- Kiểm tra trong editor sau mỗi thay đổi (F5 chạy main scene, F6 chạy scene hiện tại).

## Các vấn đề đã biết

- Camera của Foxy3D gần (cách ~10 m, FOV 45 → thấy ~14 m bề ngang) so với GDD (~14 m, FOV 40) – đấu trường Rừng rậm (36 × 24 m) chưa lọt hết khung hình.
- Phím `Q` vừa là `echo` vừa là `ultimate`.
- `entities/player/states/run.gd`: khi hết input lại gọi `change_state(fsm.states.run)` – có lẽ phải là `idle`.
- `day_night_cylce.gd` (sai chính tả "cylce"): `_tween` bị ghi đè cuối `_on_time_changing`, lần đổi sau `_tween.kill()` không dừng tween cũ.
- `CameraRig._follow()` (scripts/camera_rig.gd) chưa triển khai.
- `forest_object_library.meshlib` chứa Tree / LilyPad / Vine: đặt bằng GridMap sẽ **mất script** → vật ngày/đêm phải instance từ `.tscn`.
- `tools/build_forest_library.gd` ghi ra `res://assets/meshes/…`, trong khi thư viện thực tế ở `assets/meshlib/`.
- `assets/cuscene/` (sai chính tả "cutscene") chứa video ~20 MB và `temp_frames/` – nên cân nhắc Git LFS / bỏ file tạm.

## Git

- Nhánh `main` (ổn định) và `dev` (đang phát triển). Làm tính năng trên nhánh riêng tách từ `dev`, tạo Pull Request vào `dev`.
- Commit nhỏ, message ngắn mô tả việc đã làm.
- Trước khi merge, mở project trong Godot kiểm tra không có lỗi thiếu tài nguyên.
