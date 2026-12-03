# CLAUDE IMPLEMENTATION TICKETS — CHẾ ĐỘ VÔ TẬN (ENDLESS MODE)

- **Dự án:** Foxy Adventure (`SE116-PTKNLTGUDTTT`) — Godot 4.7 (`GDScript`) • `GL Compatibility` • `Jolt Physics 3D`
- **Nhánh làm việc đề xuất:** tạo nhánh `feat/endless-mode` từ `dev`
- **Tài liệu nguồn:** GDD Chế Độ Vô Tận (Endless Mode) — 28/11/2026 (xuất bản 03/12/2026)
- **Cách giao việc cho Claude:** Chạy tuần tự từng ticket (`TICKET-01` → `TICKET-06`). Chỉ chuyển sang ticket tiếp theo khi ticket hiện tại đã chạy qua toàn bộ autotest tương ứng với `0 FAIL` và không làm hỏng chế độ Cốt truyện.

---

## RÀNG BUỘC TOÀN CỤC (ÁP DỤNG CHO MỌI TICKET)

1. **Tách biệt tuyệt đối với Chế độ Cốt truyện (Zero-Regression):**
   - Không sửa tiến trình, dữ liệu lưu (`"progress"`, `"progress_world"`), hay luật chơi của Story Mode.
   - Mọi save của Endless chỉ dùng 2 section mới trong `SaveManager` (`autoload/save_manager.gd`): `"endless_record"` và `"endless_run"`.
   - Mọi hook vào file dùng chung (`foxy_3d.gd`, `player_health.gd`, `scripts/level.gd`, `ultimate.gd`, `pharaoh_mummy_boss.gd`, `title_screen.gd`) phải mặc định **tắt / no-op** khi `EndlessRunManager.is_active == false`.
2. **Tuân thủ kiến trúc UI/HUD & Godot 4.7 của repo:**
   - Tuân thủ `docs/adr/0001`–`0009` (đặc biệt ADR 0004, ADR 0005, ADR 0006): không sinh node tên `BossHealthHUD`, `PassiveHUD`, `PassiveStackHUD`, `PuzzleHUD`; menu tuân theo host pattern (`title_screen.gd`).
   - Khi mở/đóng Shop, Modal chọn Vũ khí / Lõi / Hồi sinh: **không được làm kẹt** `get_tree().paused`, `Input.mouse_mode` hay `cinematic_lock`.
   - Khi tạo script mới không dùng `class_name` làm kiểu tham chiếu cứng ở các script cốt lõi nếu chưa rebuild `.godot/global_script_class_cache.cfg` (ưu tiên `const ... := preload(...)` + biến kiểu `Node` / `Resource` để chạy CLI `--headless --script` không lỗi).
   - Shader `GL Compatibility` / GLES 3.0: không gọi `pow(x, y)` với `x <= 0.0`.
3. **Đồng bộ thông số thực tế hiện tại trong repo:**
   - `Foxy3D` hiện đã có `hammer_damage = 150` (đánh thường `0.6x = 90`, `E = 1.4x = 210`, Hold `1.4x/1.8x/2.4x`) và đã có hệ thống `ultimate_charge` / `add_ultimate_charge()` / `set_ultimate_charge()` + `CombatFeelVfx`.
   - **Quy chuẩn `Base Proc ATK = 10.0`:** mọi đòn đánh của Echo và hiệu ứng `% ATK` của Trang bị / Lõi đều tính trên nền `10.0 * total_atk_multiplier` (độc lập với `hammer_damage` hay vũ khí đang cầm).
4. **Lệnh kiểm thử chuẩn (Godot Headless):**
   ```powershell
   & "C:\Users\ADMIN\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe" --headless --fixed-fps 60 --path . --script res://tests/<test_file>.gd
   ```

---

## PHA 1: CORE LOOP GIAI ĐOẠN 1–4 & PHÒNG BOSS

---

### TICKET-01: Nền tảng Dữ liệu, `EndlessRunManager`, Save/Resume & Lối vào Menu Chính

**Mục tiêu:** Xây dựng bộ khung quản lý trạng thái run độc lập, toàn bộ Resource dữ liệu (`data/endless/`), Auto-Save/Resume qua `SaveManager` và lối vào từ Menu Chính (`title_screen.gd`).

**Phạm vi & Tệp cần tạo / sửa:**
1. **Autoload `EndlessRunManager` (`autoload/endless_run_manager.gd`)** và đăng ký vào `project.godot`:
   - State machine cấp Run: `INACTIVE`, `SELECT_WEAPON`, `SELECT_AUGMENT`, `COMBAT_WAVE`, `SHOP`, `BOSS_COMBAT`, `REVIVE_PROMPT`, `RUN_SUMMARY`.
   - Trạng thái run cần quản lý:
     - `is_active: bool`, `stage: int` (1..∞), `round: int` (1..5), `gold: int` (khởi đầu `10`), `shop_level: int` (1..6), `shop_exp: int`, `reroll_free_tokens: int`, `shop_locked: bool`, `locked_shop_offers: Array`.
     - `unlocked_weapons: Array[StringName]` (chọn dần ở GĐ 1–4 trong 4 vũ khí: `&"Sword"`, `&"Fan"`, `&"Gun"`, `&"Hammer"`).
     - `weapon_talents: Dictionary` (`weapon_name -> int` từ `0..5`).
     - `weapon_items: Dictionary` (`weapon_name -> Array` tối đa 3 item `{id, star}`).
     - `bench_items: Array` (Kho Dự Bị tối đa 10 ô `{id, star}`).
     - `active_augments: Array[String]` (tối đa không giới hạn, hỗ trợ stack cho Lõi Vô Tận GĐ 9+).
     - `echo_slots: Array` (dùng ở Pha 2, chuẩn bị sẵn schema `{echo_id, item}`).
     - `player_hp: int`, `player_max_hp: int`, `ultimate_charge: float` (`0..100`), `revives_used: int`, `bosses_defeated: int`, `gold_spent_after_midas: int`, `stat_bonuses: Dictionary`.
   - **Auto-Save & Resume (`SaveManager`):**
     - Section `"endless_record"`: `best_stage`, `best_round`, `total_bosses_defeated`, `total_runs`.
     - Section `"endless_run"`: serialize toàn bộ run state thành `Dictionary` thuần (chỉ primitive/Array/Dict). Auto-save ngay sau: chọn Vũ khí, chọn Lõi, thắng trận X-1..X-4, mọi thao tác Shop/Kho đồ, và thắng Boss X-5.
     - Nếu thoát giữa trận combat → khi Resume vào lại đúng bước chuẩn bị trước trận đó.
2. **Định nghĩa Resource & Bảng dữ liệu trong `data/endless/`:**
   - `endless_item_def.gd` (`Resource`): `id`, `display_name`, `rarity` (`COMMON=0`, `RARE=1`, `EPIC=2`, `LEGENDARY=3`), `cost` (`3/5/8/12`), `base_stats: Dictionary`, `effect_id: String`, `description`. Tạo đủ **12 Trang bị** đúng bảng Mục 4.1 GDD.
   - `endless_augment_def.gd` (`Resource`): `id`, `display_name`, `pool` (`STANDARD`, `ADVANCED`, `INFINITE`), `category`, `effect_id`, `description`. Tạo đủ **12 Lõi Tiêu Chuẩn** (Mục 5.1), **8 Lõi Nâng Cao** (Mục 5.2), và **2 Lõi Vô Tận dự phòng GĐ 9+** (`Tăng Cường Tối Thượng +25% ATK & +35 Max HP`, `Kho Vàng Vô Tận +30 Vàng`).
   - `endless_talent_def.gd` (`Resource`): 4 vũ khí × 5 mốc (`0→5`), giá `4G / 6G / 8G / 10G / 14G` đúng bảng Mục 4.2.
   - `endless_stat_card_def.gd`: 7 loại Thẻ Chỉ Số × 4 phẩm chất (`3G / 5G / 8G / 12G`) đúng bảng Mục 3.3.
3. **Kinh tế & Logic Nâng Sao thuần (Pure Logic dễ unit-test):**
   - `compute_interest(gold) -> int`: mỗi `10G` sinh `+1G`, trần mặc định `50G (+5G)`; hỗ trợ Lõi `Vua Lãi Suất` (`100G / +10G`) và `Đòn Bẩy Tiền Nóng` (`0G`).
   - `shop_level_odds`: bảng tỉ lệ phẩm chất Shop Lv 1→6 & ngưỡng EXP `4 / 8 / 14 / 22 / 32`.
   - `try_auto_merge_items()`: bất cứ khi nào có 3 bản cùng `id` và cùng `star` (`1★→2★` hoặc `2★→3★`) tính gộp trên Vũ khí + Echo + Kho Dự Bị → tự hợp nhất thành 1 bản `star + 1`, ưu tiên vị trí: `Vũ khí đang cầm > Vũ khí khác > Echo > Kho Dự Bị`. Hệ số sao: `1★ = 1.0x`, `2★ = 1.8x`, `3★ = 3.0x`.
   - `revive_cost(n) -> int`: `20 + 10 * n * (n + 1)` (`20 → 40 → 70 → 110 → 160G`), hỗ trợ Lõi `Bảo Hiểm Sinh Mệnh` (lần đầu miễn phí, các lần sau `-35%`).
4. **Lối vào Menu Chính (`ui/title/title_menu.tscn`, `ui/title/title_screen.gd`):**
   - Thêm nút **Chế độ Vô Tận** (`EndlessModeButton`) theo đúng phong cách & ADR 0006.
   - Khi bấm mở panel vào chế độ hiển thị: Kỷ lục cá nhân (`best_stage`, `total_bosses_defeated`, `total_runs`), nút **Tiếp tục run (GĐ X-Y)** (chỉ hiện/bật khi có `"endless_run"` hợp lệ) và nút **Bắt đầu run mới**.

**Tiêu chí nghiệm thu (Acceptance Criteria):**
- Tạo và chạy `tests/endless_core_logic_autotest.gd` kiểm chứng: kinh tế lợi tức, bảng tỉ lệ Shop Lv 1–6, auto-merge `1★→2★→3★` đúng ưu tiên vị trí (kể cả gộp dây chuyền `9 × 1★ → 1 × 3★`), công thức giá hồi sinh, cạn bể Lõi GĐ 9+ rơi về Lõi Tiêu Chuẩn rồi Lõi Vô Tận, Save/Reload qua `SaveManager` không đụng `"progress"`.
- Chạy `tests/title_menu_autotest.gd` vẫn `0 FAIL`.

---

### TICKET-02: Hook Chiến Đấu `Foxy3D`, `PlayerHealth` & Bộ Điều Phối Chỉ Số (`EndlessCombatModifier`)

**Mục tiêu:** Gắn các hook tối thiểu, an toàn (no-op ở Story Mode) vào `Foxy3D`, `PlayerHealth` và `Ultimate` để toàn bộ Chỉ số, 12 Trang bị (1★–3★), 5 mốc Thiên Phú của 4 vũ khí và 12 Lõi Tiêu Chuẩn hoạt động thật trong combat.

**Phạm vi & Tệp cần tạo / sửa:**
1. **`entities/player_3d/endless_combat_modifier.gd`:**
   - Đọc trạng thái từ `EndlessRunManager` và tính tổng chỉ số hiện hành cho vũ khí đang cầm (`current_weapon`):
     - `atk_mult`, `atk_speed_mult`, `crit_chance` (trần `1.0`, dư chuyển sang `crit_dmg`), `crit_dmg` (gốc `1.5`), `move_speed_mult`, `max_stamina_bonus`, `stamina_regen_mult`, `passive_gain_mult`, `passive_cost_reduction`, `damage_reduction`, `lifesteal_ratio`, `armor_pen_ratio`, `elite_boss_bonus`, `virtual_shield`.
   - Cung cấp hook xử lý sự kiện chiến đấu:
     - `modify_outgoing_damage(raw_dmg, weapon, target, is_basic, is_skill_e, is_hold, is_ult) -> Dictionary {damage, is_crit}`
     - `on_hit_enemy(target, damage_dealt, is_crit, is_basic)` — kích hoạt hiệu ứng Trang bị & Lõi:
       - `Đá Mài Sắc Bén` (+true dmg đòn thường), `Kiếm Hấp Huyết` (hồi HP cap 8/hit × sao), `Găng Tay Sét` (mỗi đòn thứ 4 phóng sét lan 2 quái `45% Base Proc ATK`), `Nhẫn Lửa Cháy` (thiêu đốt `20% Base Proc ATK/s` trong 3s), `Mảnh Băng Giá` (làm chậm `25%–45%` 2s), `Ấn Ký Phá Giáp` (xuyên giáp + `+20%` lên Tinh anh/Boss), `Mắt Bão Chí Mạng` (nổ gió 2.5m `35% Base Proc ATK`), `Vương Miện Vĩnh Cửu` (`+10%` máu đã mất, có trần theo ATK với Boss).
       - `Cuồng Chiến Sĩ`, `Bạo Kích Dây Chuyền`, `Kho Báu Tham Lam`.
     - `on_dash_near_enemy()`, `on_weapon_switched()`, `on_fatal_damage_check() -> bool` (`Tim Phượng Hoàng` chặn đòn chí tử 1 lần/trận + hồi 35%–70% Max HP + nổ đẩy lùi).
   - Áp dụng đầy đủ **5 mốc Thiên Phú cho 4 vũ khí** (bảng Mục 4.2):
     - `Sword` M1–M5, `Fan` M1–M5, `Gun` M1–M5, `Hammer` M1–M5.
2. **Hook tối thiểu trên `entities/player_3d/foxy_3d.gd`:**
   - `@export var allowed_weapons: Array[StringName] = []` (rỗng = cho phép tất cả như Story Mode; ở Endless chỉ cho phép đổi sang vũ khí nằm trong `allowed_weapons`).
   - `var combat_modifier: Node = null` (null ở Story Mode).
   - Áp dụng `atk_speed_mult`, `move_speed_mult`, `max_stamina`, `passive_gain_mult`, `passive_cost_reduction`, `max_passive` (20 → 30 khi có Lõi `Bất Tận Nội Tại`).
   - Thanh Nộ Ultimate trong Endless: chỉ cho phép bấm `R` khi `ultimate_charge >= 100.0`; tích `+4/hit` đòn thường, `+10` khi dùng Skill E / Hold, `+6` khi mất máu.
3. **Hook tối thiểu trên `entities/player_3d/states/ultimate.gd`:**
   - Thêm flag `skip_cutscene_in_endless: bool` (khi Endless active → bỏ qua `Phase.CUTSCENE` 9.5s, vào thẳng pha tàu hải tặc / 4 phân thân 3D).
4. **Hook tối thiểu trên `entities/player/player_health.gd`:**
   - Cho phép giảm sát thương (`damage_reduction`), trừ `virtual_shield` trước khi trừ `hp`, và gọi `on_fatal_damage_check()` (`Tim Phượng Hoàng`) trước khi phát `died`.

**Tiêu chí nghiệm thu:**
- Tạo và chạy `tests/endless_combat_modifier_autotest.gd` kiểm chứng: `allowed_weapons` khóa đúng vũ khí chưa mở, Crit + Crit overflow, `Base Proc ATK = 10.0` độc lập với Búa, hiệu ứng 12 Trang bị (cả 1★ vs 3★), `Tim Phượng Hoàng` cứu chết 1 lần/trận, Thiên Phú 5 mốc, Nộ Ultimate 0→100 và bỏ qua cutscene ở Endless.
- Chạy `tests/foxy_3d_autotest.gd` đạt `0 FAIL` (không hồi quy Story Mode).

---

### TICKET-03: Đấu Trường Endless `28×28m`, `EndlessWaveDirector` (16 Quái) & Cục Hồi Máu

**Mục tiêu:** Xây dựng Đấu trường Endless 3D hoàn chỉnh, bộ điều phối đợt quái 16 loại có scale theo Stage/Round, rơi vàng trực tiếp + chữ nổi `+XG` và Cục Hồi Máu cuối trận.

**Phạm vi & Tệp cần tạo:**
1. **Đấu trường `levels/endless/endless_arena.tscn` + `levels/endless/endless_arena.gd`:**
   - Mặt sân phẳng `28 m × 28 m`, viền bao quanh chắc chắn, **rìa Nam giữ thấp `<= 2 m`** để không che camera của `Foxy3D`.
   - Gắn chuẩn `HUD/GameHud` + `HudHost` (`show_passive_hud = false`) tuân thủ ADR 0005.
   - Chuyển đổi ánh sáng / bầu trời / tông màu theo chu kỳ Stage (`(Stage - 1) % 4`: Rừng rậm → Sa mạc nắng → Đêm trăng → Cổ tự).
   - Hỗ trợ 2 chế độ: `WAVE_MODE` (trận X-1..X-4) và `BOSS_MODE` (dùng cho `SandstoneGolemBoss` ở vòng xoay Boss 1).
2. **Bể Quái `data/endless/endless_enemy_pool.gd` & `EndlessWaveDirector` (`entities/endless/endless_wave_director.gd`):**
   - Đăng ký đủ **16 loại quái hiện có**:
     - **7 quái Rừng (`entities/enemies/forest/`):** `rabbit.gd`, `bee.gd`, `boar.gd`, `armored_beetle.gd`, `spider.gd`, `night_wolf.gd`, `rhino_beetle.gd`.
     - **9 quái Sa mạc (`entities/enemies/desert/`):** `desert_scarab.gd`, `desert_vulture.gd`, `desert_scorpion.gd`, `desert_sand_lizard.gd`, `desert_sandstone_golem.gd`, `desert_sand_viper.gd`, `desert_ash_adder.gd`, `desert_dune_cobra.gd`, `desert_storm_wraith.gd`.
   - Phân tầng độ khó:
     - `X-1`, `X-2`: quái thường hỗn hợp.
     - `X-3`: bầy đông (nhiều tiểu đợt nối tiếp).
     - `X-4`: trận Tinh Anh, **bắt buộc có tối thiểu 1 Tinh Anh** (`NightWolf`, `ForestRhinoBeetle`, `DesertDuneCobra`, `DesertSandstormWraith`).
   - Công thức Scale:
     - `hp_mult = pow(1.28, stage - 1) * (1.0 + 0.08 * (round - 1))`
     - `dmg_mult = pow(1.16, stage - 1)`
     - `speed_mult = minf(1.0 + 0.03 * (stage - 1), 1.35)`
   - **Giới hạn sân:** tối đa **`7` quái sống đồng thời** (phần dư chờ spawn nối tiếp khi có quái chết); không chạm `MAX_ATTACKERS = 2`.
   - **Vàng rơi trực tiếp:** khi quái chết cộng thẳng vào `EndlessRunManager` kèm chữ nổi 3D `+XG`: Quái nhỏ `1G` (từ GĐ 3+: `2G`), Quái trung/nặng `3G`, Quái Tinh Anh `7G`.
3. **Cục Hồi Máu (`entities/endless/endless_heal_orb.gd`):**
   - Cuối mỗi trận quái rơi giữa sân hồi `30% Max HP` (cuối Boss hồi `50% Max HP`; nhân đôi & `+5 Max HP` vĩnh viễn nếu có Lõi `Sinh Lực Dồi Dào`).
   - Nhặt xong (hoặc tự hút sau 1.5s) phát signal kết thúc dọn sân → cộng thưởng trận (`5 + Stage` Vàng) + Lợi tức + `+2 EXP Shop` → Auto-Save → mở Cửa hàng.

**Tiêu chí nghiệm thu:**
- Tạo và chạy `tests/endless_wave_director_autotest.gd`: kiểm chứng load đủ 16 loại quái không lỗi null, giới hạn đồng thời `<= 7`, công thức scale HP/DMG/Speed chính xác ở GĐ 1 và GĐ 5, trận X-4 luôn có Tinh Anh, giết hết quái rơi Cục Hồi Máu + cộng đúng Vàng + Lợi tức + EXP.

---

### TICKET-04: Giao diện Chuẩn bị (Chọn Vũ Khí / Chọn Lõi / Cửa Hàng & Kho Đồ), `EndlessBossBridge` (3 Boss), Hồi Sinh Vàng & Tổng Kết Run

**Mục tiêu:** Hoàn thiện trọn vẹn **Pha 1** có thể chơi từ Menu Chính qua GĐ 1-1 → 1-4 → Boss 1-5 → GĐ 2 → GĐ 3 (đủ cả 3 Boss) đến hết run.

**Phạm vi & Tệp cần tạo / sửa:**
1. **Giao diện Modal Endless (`ui/endless/`):**
   - `endless_weapon_select.tscn/.gd`: đầu GĐ 1–4 hiện danh sách vũ khí chưa mở (`4 → 3 → 2 → 1`), mô tả chiêu + thanh Thiên Phú `0/5`.
   - `endless_augment_select.tscn/.gd`: hiện 3 thẻ Lõi ngẫu nhiên không trùng, **mỗi ô có 1 nút Reroll miễn phí**; GĐ 1–4 rút Bể Tiêu Chuẩn.
   - `endless_shop_overlay.tscn/.gd`:
     - Thanh trên: Stage/Round (và báo trước tên Boss sau trận X-4), Vàng hiện tại + Lợi tức dự kiến, Cấp Shop (`Lv 1–6`) + EXP + nút **Mua EXP (`4G → +4 EXP`, hoặc `2G` với Lõi `Học Giả Đột Phá`)**.
     - 5 ô mặt hàng (tỉ lệ `40% Thẻ Chỉ Số / 40% Trang Bị / 20% Thiên Phú`), nút **Làm mới (`2G`, ưu tiên dùng token Reroll miễn phí)**, nút **Khóa Shop**, nút **Chiến tiếp / Vào Phòng Boss**.
     - Khu **Kho Dự Bị (10 ô)** + **Bảng 3 ô Trang bị cho từng Vũ khí đã mở** + **Thanh Thiên Phú `0/5`**: hỗ trợ click/kéo thả tháo lắp miễn phí, bán đồ hoàn `50%` giá gốc (làm tròn lên), hiện hiệu ứng sáng khi tự hợp nhất `1★→2★→3★`.
   - `endless_revive_modal.tscn/.gd`: hiện khi Foxy hết máu (tạm dừng trận), hiển thị giá `Cost(n)`, nút **Hồi sinh (`X Vàng`)** (disable nếu thiếu vàng) và nút **Kết thúc Run**.
   - `endless_summary_screen.tscn/.gd`: hiển thị Stage/Round đạt được, số Boss đã hạ, Kỷ lục mới (nếu phá), tổng kết Vũ khí/Lõi/Trang bị, nút **Chơi lại** và **Về Menu Chính**.
   - Mọi modal quản lý `get_tree().paused` & `Input.mouse_mode` sạch sẽ (không bao giờ kẹt chuột hoặc kẹt pause khi đóng).
2. **`EndlessBossBridge` (`entities/endless/endless_boss_bridge.gd`) & Hook Scene Boss Gốc:**
   - Vòng xoay 3 Boss theo `(stage - 1) % 3`:
     - `0` (GĐ 1, 4, 7...): `res://levels/forest/forest_boss.tscn` (`ElderrootBoss`) — scale HP `×1.30^(S-1)`, DMG `×1.16^(S-1)`; tắt `LevelGoal` và `WeaponPickup` cốt truyện.
     - `1` (GĐ 2, 5, 8...): `res://levels/endless/endless_arena.tscn` (chế độ Boss tông Sa mạc) spawn `SandstoneGolemBoss` + gắn thanh máu Boss lên `GameHud`.
     - `2` (GĐ 3, 6, 9...): `res://levels/desert/pyramid_boss_room.tscn` (`PharaohMummyBoss`) — chuẩn hóa HP Foxy & nhân thang sát thương Boss (`×5`); tắt rương/cổng thoát cốt truyện.
   - **Bảo vệ chống Soft-lock cho `PharaohMummyBoss` (`pharaoh_mummy_boss.gd`, `tomb_healing_pillar.gd`, `solar_sand_orb.gd`):**
     - Chỉ khi `EndlessRunManager.is_active == true`:
       - Nếu người chơi chưa mở Quạt (`Fan`): mọi vũ khí cận chiến & Súng đều phá được Trụ Hồi Máu và đánh bật Cầu Cát (`1 hit/đòn`; nếu có Quạt vẫn nhanh gấp đôi như gốc).
       - `S2_SOLAR_SUPERNOVA`: chuyển từ `instant_kill` sang gây **`85% Max HP` một lần duy nhất mỗi đợt nổ** để tương thích Giáp Ảo, `Tim Phượng Hoàng` và Hồi sinh Vàng.
   - **Hook `scripts/level.gd`:** thêm `@export var death_handled_externally: bool = false`. Khi Endless active, `EndlessBossBridge` đặt `true` và nhận signal `died` của Foxy để bật **Hồi Sinh Vàng** (hồi 100% HP + `3.0s` bất tử + đẩy lùi quái, **giữ nguyên máu Boss hiện tại**!).
   - Hạ Boss: thưởng `15 + Stage * 3` Vàng + Lợi tức + `+4 EXP` + Cục Hồi Máu `50% Max HP`, sau `2.5s` quay về `endless_arena.tscn` sang `Stage + 1` (Auto-Save).

**Tiêu chí nghiệm thu:**
- Tạo và chạy `tests/endless_phase1_e2e_autotest.gd`: giả lập trọn vẹn luồng `Menu → Chọn Vũ khí → Chọn Lõi → Thắng X-1..X-4 → Mua đồ & Merge ở Shop → Chuyển Scene Boss (kiểm tra cả 3 vòng xoay Elderroot / Golem / Pharaoh fallback không cần Fan) → Hồi sinh Vàng không reset máu Boss → Thắng Boss về Stage 2 → Từ chối hồi sinh ra Tổng kết & lưu Kỷ lục`.
- Chạy `tests/foxy_3d_autotest.gd` đạt `0 FAIL`.

---

## PHA 2: LATE-GAME GIAI ĐOẠN 5+ & HỆ THỐNG ECHO 3D

---

### TICKET-05: Bể Lõi Nâng Cao (GĐ 5+) & Thực Thể `EndlessEcho` 3D Hỗ Trợ

**Mục tiêu:** Mở khóa bước ngoặt Giai đoạn 5+: Bể Lõi Nâng Cao (4 Lõi Triệu hồi Echo + 4 Lõi Đột biến cao cấp + Lõi Vô Tận dự phòng GĐ 9+) và thực thể `EndlessEcho` 3D bám đội hình chiến đấu cùng Foxy.

**Phạm vi & Tệp cần tạo / sửa:**
1. **Bể Lõi Nâng Cao trong `EndlessRunManager`:**
   - Từ GĐ 5+: màn chọn Lõi rút từ `ADVANCED`. Riêng **GĐ 5** đảm bảo có **tối thiểu 2 lựa chọn Triệu hồi Echo** nếu người chơi chưa có Echo nào.
   - Khi cạn bể Nâng Cao (GĐ 9+): tự lấp ô thiếu từ Lõi Tiêu Chuẩn chưa chọn; nếu cả 2 bể đều hết → phát Lõi Vô Tận cộng dồn.
   - Triển khai đủ **4 Lõi Đột biến cao cấp**:
     - `Cộng Hưởng Linh Ảnh`: Echo `+40%` hiệu quả Trang bị & đồng loạt tung đòn cường hóa khi Foxy dùng Ultimate.
     - `Vũ Khí Toàn Năng`: 3 vũ khí không cầm vẫn truyền `30%` chỉ số nền sang Foxy mọi lúc.
     - `Hóa Thần Kim Tiền`: mỗi `25G` tiêu trong Shop sau khi nhận Lõi → vĩnh viễn `+5% ATK` & `+12 Max HP`.
     - `Bất Tận Nội Tại`: `max_passive` `20 → 30` và tự hồi `1 Nội tại / 1.5s` trong combat.
2. **Thực thể `EndlessEcho` 3D (`entities/endless/endless_echo.gd` + `assets/shaders/endless_echo_hologram.gdshader`):**
   - Tái sử dụng model `Foxy.glb` thu nhỏ `0.78×`, phủ shader hologram phát sáng phân màu theo 4 loại Echo (tương thích `GL Compatibility`), **không có `HurtArea3D`**, **không va chạm vật lý** đẩy Foxy hay quái.
   - **Đội hình vòng cung:** tối đa 4 Echo lơ lửng bám mượt phía sau-trái/phải của Foxy; tự động đi theo khi chuyển giữa `endless_arena.tscn` và các Scene Boss gốc.
   - **AI chiến đấu tự động (bán kính quét `14 m`, sát thương nền `55% × Base Proc ATK`):**
     - `Linh Ảnh Đồng Hành`: tự chém/bắn phụ mỗi khi Foxy tấn công.
     - `Linh Ảnh Bão Tố`: mỗi `1.2s` bắn sóng gió xuyên thấu đẩy lùi quái.
     - `Linh Ảnh Hộ Vệ`: mỗi `10s` tạo `Giáp Ảo 20% Max HP` + xung chấn đẩy lùi quanh Foxy.
     - `Linh Ảnh Xung Kích`: mỗi khi Foxy dùng Skill E hoặc Hold → lao vào cụm quái nổ AoE `120% Base Proc ATK`.
   - **Cơ chế 1 ô Trang bị riêng cho mỗi Echo:**
     - Trang bị tấn công (`Đá Mài`, `Găng Tay Sét`, `Nhẫn Lửa`, `Mảnh Băng`, `Phá Giáp`, `Mắt Bão`, `Vương Miện`) kích hoạt trực tiếp từ đòn đánh của Echo (nhân hệ số sao & `+40%` nếu có `Cộng Hưởng Linh Ảnh`).
     - Trang bị bảo hộ/hồi máu (`Huy Hiệu Bền Bỉ`, `Kiếm Hấp Huyết`, `Tim Phượng Hoàng`) truyền `50%` hiệu quả sang Foxy chủ nhân.

**Tiêu chí nghiệm thu:**
- Tạo và chạy `tests/endless_echo_autotest.gd`: kiểm chứng đảm bảo ≥2 Lõi Echo ở GĐ 5, spawn tối đa 4 Echo không va chạm/không nhận damage, 4 hành vi AI hoạt động đúng, Echo mang Trang bị kích hoạt proc tấn công và truyền 50% hiệu quả phòng thủ/hồi máu về Foxy, Echo đi theo sang Scene Boss, và 4 Lõi Đột biến hoạt động chuẩn.

---

### TICKET-06: Giao Diện Kho Đồ Echo, Polish VFX/SFX & Kiểm Định Toàn Diện Pha 2

**Mục tiêu:** Hoàn thiện trải nghiệm lắp trang bị cho Echo trong Shop, thêm feedback VFX/SFX cho các sự kiện đặc trưng của Endless và kiểm thử hồi quy toàn dự án.

**Phạm vi & Tệp cần tạo / sửa:**
1. **Cập nhật `ui/endless/endless_shop_overlay.tscn/.gd`:**
   - Thêm khu vực **Đội hình Echo (tối đa 4 ô)** hiện khi người chơi đã triệu hồi ít nhất 1 Echo: hiển thị biểu tượng loại Echo, 1 ô Trang bị gắn trực tiếp, tháo lắp miễn phí với Kho Dự Bị và tự động tham gia vòng Auto-Merge `1★→2★→3★`.
   - Hiển thị rõ tooltip chỉ số đang truyền về Foxy (như `50%` từ đồ phòng hộ trên Echo, `30%` từ Lõi `Vũ Khí Toàn Năng`).
2. **Polish VFX/SFX Endless (`entities/endless/endless_vfx_helper.gd`):**
   - Chữ nổi 3D `+XG` khi quái chết, hiệu ứng ánh sáng vàng khi nâng sao `2★` / `3★`, vòng xung chấn hồi sinh bằng Vàng, hiệu ứng kích hoạt `Tim Phượng Hoàng`, `Giáp Ảo` quanh Foxy, và tia sét/lửa/băng nhẹ cho các proc Trang bị.
   - Tích hợp âm thanh sẵn có qua `Sfx` / `AudioManager` (mua đồ, nâng sao, chọn Lõi, hồi sinh, thắng Boss).
3. **Kiểm định tổng hợp:**
   - Chạy toàn bộ bộ test Endless (`endless_core_logic_autotest.gd`, `endless_combat_modifier_autotest.gd`, `endless_wave_director_autotest.gd`, `endless_phase1_e2e_autotest.gd`, `endless_echo_autotest.gd`).
   - Chạy kiểm thử hồi quy Story Mode & HUD (`foxy_3d_autotest.gd`, `combat_vfx_autotest.gd`, `title_menu_autotest.gd`, `level_hud_compliance_autotest.gd`) bảo đảm **0 hồi quy**.
   - Xác nhận thoát game ở bất kỳ bước nào giữa trận / Shop / GĐ 5+ rồi bấm **Tiếp tục run** khôi phục chính xác 100% Vũ khí, Thiên Phú, Đồ 1★–3★, Lõi, Echo và Vàng.
