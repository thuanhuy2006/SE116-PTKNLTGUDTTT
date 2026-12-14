# Map Sa mạc – chỉ còn Thổi lửa và Ray đẩy bóng, khó dần (thiết kế, 11/12/2026)

Trạng thái: **chờ duyệt**. Chưa sửa code / map.

## Vì sao
Góp ý về map Sa mạc: câu đố cồng kềnh (nhiều bước), chưa trực quan, độ khó chưa tăng dần từ đầu tới cuối map.
Rà soát cho thấy tuyến chính có 5 cơ chế khác nhau, xếp theo thứ tự khó → khó nhất → dễ nhất → khó và lạ.

## Đã chốt (người dùng)
- **Giữ và phát triển**: Thổi lửa (`WindFlameBrazier`), Ray đẩy bóng (`PuzzleRailManager`, `PuzzleBall`).
- **Bỏ khỏi map**: thổi đụn cát, gương / tia nắng, máng nước, đẩy khối đá.
- Khó dần theo thứ tự gặp, **không quá khó**.
- Lần đầu gặp một cơ chế: dễ nhất và **có hướng dẫn**. Khi người chơi đã biết dùng vũ khí để giải thì tăng độ khó và
  **bỏ hướng dẫn**.

## Cách làm đã cân nhắc
- A. Giữ thứ tự cũ, chỉ rút bước. Không sửa được độ khó.
- B / C. Xếp lại theo Quạt, giữ cát + lửa + gương. Claude đề xuất, người dùng không chọn.
- **D (đã chọn).** Hai cơ chế lửa + ray, xen kẽ nhau, gộp lại ở câu cuối. Đổi lại phải sửa code ray: hiện mỗi bàn ray
  viết cứng trong `puzzle_rail_manager.gd`, nên phải tách thành dữ liệu trước khi thêm bàn mới.

## Nguyên tắc mỗi câu đố
- Tối đa 6 thao tác; nhân và quả nằm trong cùng khung hình, hoặc camera lia tới kết quả đúng một lần.
- Mỗi cổng chỉ có **một** điều kiện.
- Sai thì thử lại được ngay, không có trạng thái kẹt; mọi bàn ray có bệ đặt lại.
- Quạt là cách chính để giải. Vũ khí cận chiến khác vẫn đẩy được cầu (không chặn người chơi).

## Thay thế từng vị trí

`P` = trên tuyến chính, `p` = nhánh phụ. Số thao tác là tối thiểu.

| Gặp | Vị trí | Bị gỡ | Thay bằng | Thao tác | Mở ra |
|---|---|---|---|---|---|
| 1 p | Bờ Sông Nam (-30; 43) | Bánh xe nước | **Lửa 0**: 1 đài cháy → 1 đài đầu cầu | 1 | Cầu Sông Nam + rương bờ Nam |
| 2 p | Cồn Cát (-42; 25) | Đẩy khối đá + 4 đụn cát | **Ray 1**: đường chữ L, không trụ xoay | 2 | Rương Cồn Cát |
| 3 P | Đền Tháp Canh (-22; 0) | 2 gương + cổng phong ấn | **Lửa 1**: nguồn → đài giữa → đài cổng | 2 | Cổng xuống Lòng chảo |
| 4 P | Lòng chảo, phía Đông (-55; -55) | Máng nước, bánh xe hang, công tắc hang | **Ray 2**: 2 trạm, 1 ngã rẽ sai, không trụ xoay | 3 | Cầu Sông Bắc nổi |
| 5 p | Trước Hang Bắc (-80; -60) | Máng nước phía Tây | **Ray 3**: lần đầu có trụ xoay ray | 3 | Cửa Hang Bắc + rương vàng |
| 6 P | Thềm trên Tiền đền (2; -38) | (đang là 2 đài nối sẵn + Đấu trường 04) | **Lửa 2**: dẫn lửa qua 3 chặng, tự nhắm hướng | 3 | Cổng bậc xuống Tiền đền |
| 7 p | Lối tắt Sông Bắc (6,8; -7,2) | Đụn cát trên công tắc | **Lửa 3**: 1 đài → 1 đài | 1 | Cầu đá lối tắt |
| 8 P | Hố Bắc Kim Tự Tháp | Bàn ray cũ "Quiz 1" (5 thao tác) | **Ray 4**: 2 cụm ray đổi hướng cùng lúc | 4 | Ổ khóa thứ nhất |
| 9 P | Hố Nam Kim Tự Tháp | Bàn ray cũ "Quiz 2" (6 thao tác) | **Lửa + Ray**: thổi lửa vào cầu nguội rồi đẩy | 6 | Ổ khóa thứ hai → cửa Kim Tự Tháp |

Tuyến chính: 2 → 3 → 3 → 4 → 6 thao tác, tổng 18 (trước ít nhất 23 + một trận đánh bắt buộc).
Quãng đường ở Lòng chảo còn khoảng 80 m (trước khoảng 186 m, ước tính theo tọa độ).

Giữ nguyên: Nghi thức Đài Lửa Gió (phụ), parkour Ốc Đảo, 2 ấn kiếm + đá Búa ở Đền, 4 khu ẩn cần vũ khí map sau, mọi
đấu trường, trạm lưu, tường và địa hình.

## Chi tiết câu đố lửa
Mọi đài mới dùng `jet_mode = true`: lửa phụt theo **hướng người chơi vung Quạt**, tầm 6 m, nón ±25°. Người chơi học một luật
duy nhất từ đầu map ("đứng sau đài, vung Quạt về phía đài kế") và gặp lại đúng luật đó ở map Núi.

| Câu | Đài (x; z) – đầu tiên cháy sẵn | Khoảng cách |
|---|---|---|
| Lửa 0 | (-32; 42,5) → (-27; 42,8) | 5,0 m |
| Lửa 1 | (-27,5; 5,5) → (-28; 0,5) → (-25,8; -3,4) | 5,0 · 4,5 m |
| Lửa 2 | (-5; -38,5) → (0; -36,4) → (4,8; -39,2) → (9,4; -36,2) | 5,4 · 5,6 · 5,5 m |
| Lửa 3 | (12; -8) → (7,2; -7,2) | 4,9 m |

Đã chạy thử bằng `WindFlameBrazier` thật trên độ cao địa hình thật: mỗi cú thổi đúng hướng chỉ bén đúng đài kế tiếp.

- **Lửa 1** thay `SunSealSlab` bằng `RootGate` (cùng chỗ (-22; -4,8), rộng 4,6 m, cao ≥ 5 m), nguồn = đài cuối.
- **Lửa 2**: nguồn ở cuối thềm phía Tây, người chơi mang lửa về cổng. Các đài xếp so le nên mỗi chặng phải đổi hướng đứng.
  Bỏ điều kiện hạ Đấu trường 04 khỏi `Gate_TempleDescent`; trận và rương của nó vẫn còn.
- **Nghi thức Đài Lửa Gió**: đài nguồn chỉ cháy sau khi Cầu Sông Bắc đã nổi, để người chơi không lẫn với việc chính.

## Chi tiết bàn ray
Ô 2 m. `S` xuất phát, `o` trạm dừng, `X` đoạn ray đổi hướng, `T` trụ xoay, `Đ` đích. Phía trên là hướng Bắc.

```
Ray 1 – Cồn Cát 7×5            Ray 2 – Lòng chảo 8×6
gốc (-48; 21)                  gốc (-62; -60)
 ·  ·  ·  ·  ·  ·  ·            ·  ·  ·  ·  ·  ·  ·  ·
 ·  o  ─  ─  ─  S  ·            ·  o  ─  ─  o  ─  ─  ·
 ·  ─  ·  ·  ·  ·  ·            ·  ─  ·  ·  ─  ·  ·  ·
 ·  Đ  ·  ·  ·  ·  ·            ·  ─  ·  ·  ─  ─  ─  ─
 ·  ·  ·  ·  ·  ·  ·            ·  S  ·  ·  ·  ·  ·  Đ
Tây → Nam                       ·  ·  ·  ·  ·  ·  ·  ·
                               Bắc → Đông → Nam

Ray 3 – Hang Bắc 7×5           Ray 4 – Hố Bắc 9×8
gốc (-86; -64)                 gốc (66; -36)
 ·  ·  ·  ·  ·  ·  ·            ·  ·  ·  ·  ·  ·  ·  ·  ·
 ·  Đ  ─  X  ─  ─  ·            ·  ─  X  ─  Đ  ·  ·  ·  ·
 ·  ·  ·  ─  ·  ·  ·            ·  ·  ─  ·  ·  ·  T  ·  ·
 ·  T  ·  o  ─  S  ·            ·  ·  ─  ·  ·  ·  ·  ·  ·
 ·  ·  ·  ·  ·  ·  ·            ·  ·  o  ─  X  ─  o  ·  ·
gạt trụ → Tây → Bắc             ·  ·  ·  ·  ─  ·  ·  ·  ·
(gạt trụ lúc nào cũng được      ·  ·  ·  ·  o  ─  ─  S  ·
 trước cú đẩy cuối)             ·  ·  ·  ·  ·  ·  ·  ·  ·
                               Tây → Bắc → gạt trụ → Bắc

Lửa + Ray – Hố Nam 10×9, gốc (65; 11)
 ·  ·  ·  ·  ·  ·  ·  ·  ·  ·
 ·  ·  ·  ·  ─  ─  ─  ·  ·  ·
 ·  Đ  ─  ─  o  ─  X  ─  ─  ·
 ·  ·  ·  ·  ·  ·  ─  ·  ·  ·
 ·  ·  ·  ·  ·  ·  ─  ·  ·  ·
 ·  ·  o  ─  X  ─  o  ·  T  ·
 ·  ·  ·  ·  ─  ·  ·  ·  ·  ·
 ·  S  ─  ─  o  ·  ·  ·  ·  ·      đài lửa ở phía Nam ô S, cách ~3,5 m
 ·  ·  ·  ·  ·  ·  ·  ·  ·  ·
thổi lửa → Đông → Bắc → gạt trụ → Bắc → Tây
```

Cạnh ray từng bàn (tọa độ ô `x,y`; "cam" / "tím" = chỉ nối khi trụ ở màu đó):

| Bàn | Trạm | Cố định | Cam | Tím | Lúc đầu |
|---|---|---|---|---|---|
| Ray 1 | 1,1 | 5,1→1,1→1,3 | – | – | – |
| Ray 2 | 1,1 · 4,1 | 1,4→1,1→6,1 · 4,1→4,3→7,3→7,4 | – | – | – |
| Ray 3 | 3,3 | 5,3→3,3→3,2 · 4,1→5,1 · 2,1→1,1 | 3,2→3,1→4,1 | 3,2→3,1→2,1 | cam |
| Ray 4 | 4,6 · 2,4 · 6,4 | 7,6→4,6→4,5 · 3,4→2,4→2,2 · 5,4→6,4 · 3,1→4,1 | 4,5→4,4→3,4 · 2,2→2,1→1,1 | 4,5→4,4→5,4 · 2,2→2,1→3,1 | cam |
| Lửa + Ray | 4,7 · 6,5 · 2,5 · 4,2 | 1,7→4,7→4,6 · 5,5→6,5→6,3 · 3,5→2,5 · 7,2→8,2 · 5,2→1,2 · 4,2→4,1→6,1 | 4,6→4,5→3,5 · 6,3→6,2→5,2 | 4,6→4,5→5,5 · 6,3→6,2→7,2 | tím |

Bộ giải (duyệt mọi trạng thái, cùng luật lăn với `compute_roll_path`): số thao tác tối thiểu 2 / 3 / 3 / 4 / 5 (+1 thổi lửa);
số trạng thái 3 / 5 / 9 / 15 / 24; **0 trạng thái kẹt** ở cả 5 bàn. Hai bàn cũ có 30 và 34 trạng thái.
Cả 5 vị trí nằm gọn trên nền phẳng (đã dò `desert_terrain.res`).

- **Cầu nguội** (Hố Nam): cầu xám, đẩy thì chỉ rung (dùng phản hồi từ chối sẵn có); đài lửa cháy đứng ngay cạnh. Thổi lửa vào
  thì cầu bùng cháy và lăn được. Bệ đặt lại đưa cầu về ô đầu, vẫn đang cháy.
- **Thứ tự 2 hố**: làn đuốc dẫn đường chỉ sáng tới hố Bắc trước. Giải hố Bắc xong thì đài lửa hố Nam mới cháy và làn đuốc
  dẫn sang hố Nam.
- Chữ "Quiz 1 (1/2)" trên HUD đổi thành "Ổ khóa thứ nhất / thứ hai".

## Hướng dẫn và cách bỏ dần
Bài dạy gắn với **lần đầu gặp cơ chế**, không gắn với một chỗ. Nếu người chơi bỏ qua nhánh phụ thì bài dạy hiện ở câu đố kế
tiếp trên tuyến chính.

| Mức | Khi nào | Người chơi thấy |
|---|---|---|
| Dạy | Lần đầu gặp lửa / ray / trụ xoay | 1 câu của Destina + mũi tên trên đất chỉ chỗ đứng và hướng vung |
| Tự làm | Sau cú đúng đầu tiên của bài dạy | Mũi tên tắt, chỉ còn viền sáng của vật tương tác |
| Không hướng dẫn | Từ câu đố thứ hai của cơ chế đó | Chỉ viền sáng; không câu nhắc, không mũi tên đất |
| Cứu kẹt | Đứng trong câu đố 90 giây không có tiến triển | Đúng 1 câu nhắc, một lần mỗi câu đố |

Câu dạy (≤ 60 ký tự, chữ cuối do nhóm chỉnh):
- Lửa: "Đứng sau đài lửa, vung Quạt (phím 2) về phía đài kia."
- Ray: "Đánh vào quả cầu – nó lăn ra xa phía bạn đứng."
- Trụ xoay: "Đánh trụ giữa sân để đổi hướng đoạn ray sáng."

Destina chưa có model nên tạm là quả cầu sáng (`SpiritPresence` đã hỗ trợ). Gỡ các bia đá dài: `Hint_SunSeal`, `Hint_NWBasin`,
`Hint_ConCat`, `Hint_CaveBridgeSwitch`, `Hint_FireRitual`, `Hint_Avenue`, và chuyến lia 3 điểm `BasinGuideTour`. Sửa `Hint_Village` (đang dạy
phím J đã bỏ): chuột trái đánh, Space nhảy, Shift hoặc chuột phải lướt.

## Phần code
1. `RailLayout` (Resource): cỡ lưới, ô đầu / đích / trạm / trụ, các chuỗi ray cố định – cam – tím, màu lúc đầu. File `.tres` mỗi bàn
   trong `data/puzzles/rail/`. `PuzzleRailManager` đọc `layout` nếu có; không có thì chạy 3 bàn cũ như hiện nay.
2. `RailPuzzleController`: nhận `layout`; bàn không có trụ thì không tạo trụ; `cold_start` cho hố Nam.
3. `PuzzleBall`: trạng thái nguội, `is_on`, `ignite()`. Đài lửa hố Nam dùng `linked_target` (code hiện có gọi `ignite()` của đích).
4. `MechanicLesson` (mới): bài dạy theo khóa `fire` / `rail` / `rail_switch`, lưu SaveManager, "Chơi mới" thì xóa.
5. `data/dialogue/desert.json`: 3 câu dạy + câu cứu kẹt.
6. `DesertV3Gameplay`, `DesertV3Wayfinding`, `PyramidQuizGuide`: đặt lại theo bảng trên; giữ vài trụ máng làm phế tích, không có logic.
7. `WindFlameBrazier` dùng chung với map Núi: không đổi giá trị mặc định.

Code cũ (`aqueduct_*`, `*_mirror`, `sun_seal_slab`, `blowable_sand_pile`, `desert_step_block`, `desert_socket_plate`) chỉ gỡ khỏi map
ở đợt này. Xóa hẳn là một đợt riêng sau khi map mới chạy ổn.

## Kiểm tra xong việc
- `desert_progression_autotest.gd` viết lại theo tuyến mới: giải trọn 5 câu tuyến chính, mỗi cổng đóng trước / mở sau, không nhảy tắt.
- Test mới cho `RailLayout`: mỗi bàn giải được đúng số thao tác, không có trạng thái kẹt.
- Test bài dạy: hiện đúng 1 lần, hiện ở câu kế nếu bỏ qua nhánh phụ, mất sau cú đúng đầu tiên.
- `flame_jet_autotest`, `mountain_caves_autotest` vẫn đạt (đài lửa dùng chung).
- Bỏ phần test của cơ chế đã gỡ trong `test_desert_area3_puzzles`, `test_desert_region_v3`, `test_desert_v3_layout_and_terrain`.
- Ảnh chụp góc camera game ở 9 vị trí: câu đố đọc được, không vật che Foxy.
- Cập nhật mục "Map Sa mạc" trong CLAUDE.md.

## Rủi ro
- Dựng lại map **ghi đè `desert.tscn`**: chỉnh tay trong scene sẽ mất. Đối chiếu scene với builder trước khi dựng.
- Chưa có ai chơi thử: số thao tác là tối thiểu trên giấy, độ khó thật phải chơi mới biết.

## Không làm
Không thêm cơ chế thứ ba, không đổi địa hình, không đụng trận boss, không làm model Destina.

## Các điểm Claude tự quyết (cần bạn xem khi duyệt)
1. Bánh xe Sông Nam cũng thay bằng lửa, để map chỉ còn 2 cơ chế.
2. Thay 2 bàn ray cũ ở Kim Tự Tháp bằng 2 bàn mới gọn hơn; 2 bàn cũ giữ trong code, không đặt trong map.
3. Câu cuối ghép lửa với ray bằng quả cầu nguội.
4. Có câu cứu kẹt sau 90 giây, dù về sau không còn hướng dẫn.
5. Cổng Tiền đền không còn đòi hạ Đấu trường 04.

## Thay đổi khi làm (12/12/2026)

- **Lửa 3 (lối tắt Sông Bắc) bỏ**: đồng đội (fix_map(2) trên `dev`) đã xóa `Bridge_SongBac_Crossroads` + công tắc / đụn cát lối tắt;
  builder đi theo – không còn chỗ đặt Lửa 3.
- **Có model Destina** (người dùng yêu cầu sau khi duyệt spec, thay cho "không làm model Destina"): `DestinaModel`
  (`entities/npc/spirits/destina_model.gd`, glb `assets/models/npc/destina/Destina_2Sided.glb`) cùng cách `SylphModel`,
  khai báo `"model"` trong `speakers.json`; lời thoại Sa mạc ở `data/dialogue/desert.json` (Destina, Bazu, Mira – từ tài
  liệu cốt truyện cũ, sửa theo cơ quan mới).
- `MechanicLesson`: giải luôn câu đố trong lúc đang dạy cũng ghi khóa "đã học" (trước đây đài lửa bén ngay thì lần sau dạy lại).
