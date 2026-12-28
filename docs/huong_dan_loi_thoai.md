# Hướng dẫn tự chỉnh lời thoại & thông báo

Mọi lời thoại nằm trong **file JSON**, không cần sửa code. Sửa xong lưu file, chạy lại game (F5) là thấy.

| File | Chứa gì |
| --- | --- |
| `data/dialogue/speakers.json` | Danh sách nhân vật: tên hiện trên khung, màu, cao độ tiếng bíp, model / ảnh chân dung |
| `data/dialogue/forest.json` | Lời thoại map Rừng + khi nào phát. Map khác tạo file cùng tên thư mục màn: `desert.json`, `swamp.json`… |
| `data/ui/notice_rules.json` | Thông báo hệ thống hiện kiểu gì: ẩn / tiêu đề lớn / cảnh báo / thẻ tiến độ / rút gọn (mục 4) |

## 1. Sửa câu chữ

Mở `data/dialogue/forest.json`, tìm đoạn theo id (vd `"forest.vines"`), sửa chữ trong `pages`:

```json
"forest.vines": {"mode": "play", "pages": [
	["sylph", "Dây leo bị bọn chúng làm hư rồi… [b]chuột trái[/b], thử đi!"]
]},
```

- Mỗi dòng `["người nói", "câu thoại"]` là **một trang** (bấm chuột trái / Space / T để sang trang). Thêm trang = thêm dòng, nhớ dấu phẩy giữa các dòng (dòng cuối không có phẩy).
- `"người nói"` là id trong `speakers.json` (`sylph`, `squirrel`, `smith`, …).
- In đậm: `[b]chữ[/b]` (khung thoại tự tô màu nhân vật cho chữ đậm).
- Dấu `"` trong câu phải viết `\"`.
- Muốn bản điện thoại nói khác máy tính: thêm `"touch": [["sylph", "…"]]` cạnh `"pages"`. Không có thì dùng chung.
- Câu hướng dẫn nút bấm (màn tối, chờ bấm nút): `"mode": "guide"`, `"press"` là một trong `move`, `jump`, `attack`, `dash`, `skill`, `ult`, `book`. Sửa lời thoải mái, đừng đổi `press`. Câu cho E / R ở `data/dialogue/common.json`.
- Tên nút: viết `{attack}`, `{hold}`, `{jump}`, `{dash}`, `{move}`, `{skill}`, `{ult}`, `{time}`, `{bag}`, `{sword}`, `{fan}`, `{gun}`, `{hammer}` – máy tính hiện "phím 4", điện thoại hiện "nút Búa". Đừng viết thẳng tên phím.

## 2. Các tùy chọn của một đoạn

| Khóa | Ý nghĩa |
| --- | --- |
| `"mode": "play"` | **Khung thoại** dưới màn hình, game tạm dừng – dùng cho cốt truyện, giới thiệu khu |
| `"mode": "toast"` | **Bong bóng nhắc** trên đầu tinh linh, không dừng game, tự tắt – giữ câu **ngắn (≤ ~60 ký tự)** |
| `"once": false` | Phát lại mỗi lần gặp (mặc định chỉ phát 1 lần mỗi lượt chơi) |
| `"seconds": 3.0` | Bong bóng giữ bao lâu (mặc định 4,5 s) |
| `"restore": 0.5` | Sau đoạn này tinh linh hồi phục tới 50% (model rõ dần) |

## 3. Khi nào phát (mục `triggers`)

Mỗi dòng trong `"triggers"` nối một đoạn với một sự kiện:

| Kiểu | Ví dụ | Khi nào |
| --- | --- | --- |
| `start` | `{"id": "forest.arrive", "on": "start", "scene": "forest.tscn"}` | Vừa vào màn |
| `near` | `{"id": "forest.moon", "on": "near", "node": "Gameplay/Z4_RungTrang/Shrine_MazeEntry", "r": 10}` | Foxy tới gần node (đường dẫn node trong màn, xem ở cây Scene) trong `r` mét. Có thể dùng `"pos": [x, y, z]` thay `node` |
| `enemy` | `{"id": "mountain.tip_bat", "on": "enemy", "class": "MountainBat", "r": 10}` | Lần đầu thấy quái có class đó (map Rừng không dùng: gặp quái không nhắc gì, trừ ong hút sáng) |
| `flash` | `{"id": "forest.boar_stun", "on": "flash", "match": "Lợn rừng đâm vào cây"}` | Game sắp hiện một **thông báo cũ** chứa chuỗi `match` → hiện lời nhân vật **thay cho** thông báo đó |
| `hint` | như `flash` | Thay chữ của bia đá gợi ý (HintStone) |

`"scene": "forest_boss.tscn"` (tùy chọn) – chỉ chạy trong đúng scene đó.
`"keep": true` (với `flash` / `hint`) – phát lời thoại nhưng **vẫn giữ** thông báo cũ.
`"always_hide": true` (với `flash`) – kể cả khi đoạn thoại đã xem rồi vẫn giấu thông báo cũ.

**Đổi một thông báo cũ thành lời nhân vật:** chép đúng một đoạn chữ của thông báo (thấy trong game) vào `match`, thêm đoạn thoại mới trong `lines`. Thông báo không có trong `triggers` sẽ hiện ở **thẻ thông báo** (thẻ kem phía trên giữa màn hình).

## 4. Thông báo hệ thống – hiện ở đâu, kiểu gì

Code gọi `call_group("hud", "flash_message", "chữ", giây)`. Sau khi lời thoại nhân vật (mục 3) không nhận, dòng đó được xếp kiểu theo **`data/ui/notice_rules.json`** (sửa file này, không cần đụng code):

| Mục trong JSON | Hiện thành | Ví dụ |
| --- | --- | --- |
| `hide` | Không hiện gì (người chơi đã tự thấy) | "Thêm ong kéo tới", "– choáng!", "Đợt 2 / 3" |
| `title` | **Tiêu đề lớn** giữa màn hình; phần trước dấu `!` đầu tiên là dòng to, phần sau là dòng nhỏ | "Nhận được Quạt Gió!  Bấm 2…", "Hoàn thành khu Rừng!…" |
| `warn` | **Cảnh báo** chữ cam giữa màn hình, câu ngắn thay cho câu gốc: `"đoạn khớp": "chữ hiện ra"` | Chiêu boss, nước dâng |
| `track` | **Thẻ tiến độ** nhỏ phía trên (tự ẩn sau 4 s) | "Hạt mầm 3 / 5", "Cửa xả thông 2 / 4" |
| `replace` | Thẻ thông báo kem nhưng chữ rút gọn: `"đoạn khớp": "chữ mới"` | |
| (không khớp mục nào) | **Thẻ thông báo kem** phía trên giữa, xếp hàng không chồng nhau | Checkpoint, thiếu vũ khí… |

- Mỗi mục là một **đoạn chữ nằm trong** thông báo. Muốn khớp theo mẫu thì viết `"re:"` + biểu thức chính quy, vd `"re:^Đợt \\d+"` (mọi dòng bắt đầu bằng "Đợt" + số).
- Xét lần lượt hide → title → warn → track → replace, khớp mục nào trước thì theo mục đó.
- Không cần `flash_message` cho những việc sau, chúng có phản hồi riêng:
  - **Nhặt nguyên liệu**: icon bay vào **túi đồ** (góc phải-dưới, phím B hoặc bấm chuột), cạnh túi hiện dòng nhỏ "+5 Hổ phách rừng · 12". Code: `call_group("hud", "pickup_feed", kind, số_nhặt, tổng, vị_trí_3D)`.
  - **Hồi máu**: số "+20" xanh cạnh thanh máu. Code: `call_group("hud", "heal_feedback", số_máu)`.
  - **Số quái / đợt** của đấu trường: thẻ tối phía trên "Tên – Đợt 2/3 – còn 4 quái", tự hiện khi đang đánh.
  - **Quái bị choáng**: vòng sao vàng quay trên đầu quái.
- Sửa chữ gốc: tìm chuỗi trong script (Ctrl+Shift+F trong Godot), vd `components/checkpoint.gd` → `saved_text`; nhiều node có ô chữ ngay trong Inspector (`intro_text`, `open_message`, `picked_text`…).
- Giao diện: thẻ kem = `ui/hud/game_hud.tscn` → `MessageBanner`; túi đồ, dòng nhặt đồ, tiêu đề, cảnh báo, thẻ tiến độ = `ui/hud/hud_feedback.gd` (màu ở đầu file: `C_CREAM`, `C_WARN`, `C_TITLE`…).

## 5. Thêm nhân vật

Trong `speakers.json` thêm một dòng:

```json
"bazu": {"name": "Lão Lạc Đà Bazu", "color": "#d9b07a", "pitch": 0.80, "glyph": "B"}
```

`pitch` = cao độ tiếng bíp (thấp = trầm), `glyph` = chữ trên huy hiệu khi chưa có ảnh, `"portrait": "res://…png"` = ảnh chân dung, `"spirit": true` + `"model": "res://…gd"` = tinh linh có model bay cạnh Foxy.

## 6. Thử nhanh

- Đã xem rồi muốn xem lại: **Chơi mới** (xóa cờ đã xem), hoặc phím **H** nghe lại đoạn gần nhất.
- JSON sai cú pháp → Output của Godot báo `DialogueManager: lỗi JSON … dòng N`. Kiểm tra dấu phẩy / ngoặc ở dòng đó.
- `notice_rules.json` sai cú pháp → Output báo `HudHost: lỗi JSON …`.
- Sửa JSON xong nên chạy `godot --headless --path . --script res://tests/dialogue_data_autotest.gd`: báo trigger trỏ sai node / thông báo, câu quá dài, mã nút sai.
- Chạy test: `godot --headless --fixed-fps 60 --path . --script res://tests/dialogue_autotest.gd` (lời thoại) và `res://tests/hud_feedback_autotest.gd` (thông báo / túi đồ).
