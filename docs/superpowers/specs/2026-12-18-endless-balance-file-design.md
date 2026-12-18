# File cân bằng Chế độ Vô Tận – thiết kế ngắn (18/12/2026)

## Mục đích
Nhóm cân bằng chỉnh số của Vô Tận (số từng màn + số lõi) ở MỘT file mở bằng Inspector của Godot,
không phải sửa code chung (`endless_rules.gd` và ~20 file đọc nó) mỗi lần đổi một con số.

## Mục tiêu / không làm
- Có: một file `data/endless/endless_balance.tres` chia nhóm; số theo Giai đoạn là BẢNG (dòng = Giai đoạn),
  số theo trận là bảng 5 dòng (trận 1–4 + Boss); code chỉ đọc file.
- Có: số trong game KHÔNG đổi khi chuyển sang file (so từng số trước / sau một lần).
- Có: chọn file cân bằng khác để thử (bản sao) mà không mất bản chính.
- Có: kiểm tra file (tỉ lệ cộng đủ 100%, đủ dòng…), cảnh báo khi nạp + test.
- Không: bảng chỉnh lúc đang chơi (người dùng bỏ).
- Không: đổi số ô (túi 10, 3 ô vũ khí, 3 Echo, 5 thiên phú, 3 sao, 6 cấp cửa hàng) – giao diện vẽ theo các số này.
- Không: trang bị / thẻ / thiên phú / Echo / Lõi / bể quái – đã là `.tres` riêng.

## Cách làm đã chọn
Resource `EndlessBalance` (+ `EndlessStageRow`, `EndlessRoundRow`) – cùng kiểu `EnemyStats` của quái.
Phương án khác đã cân nhắc: bảng tính / JSON ngoài Godot (không kiểm tra kiểu, phải sửa ngoài editor);
plugin editor riêng (đẹp hơn nhưng tốn công, Inspector đã đủ). Bảng chỉnh trong game: người dùng bỏ.

## Thiết kế
- `endless_rules.gd` giữ nguyên TÊN mọi hằng số / hàm; số chỉnh được đổi thành `static var` nạp từ file trong
  `_static_init()` → các file khác không phải sửa.
- Nhóm trong file: Kinh tế · Cửa hàng · Chỉ số Foxy · Lịch Lõi / Echo · Trận đấu · Đồng hồ · Từng trận · Từng Giai đoạn.
- Bảng Giai đoạn 1→10: máu ×, sát thương ×, tốc độ ×, máu Boss ×, sát thương Boss ×, lương trận, lương Boss,
  thêm quái mỗi trận, thêm tinh anh. Giai đoạn sau dòng cuối: nhân / cộng tiếp theo nhóm "Sau bảng".
- Bảng trận: số quái gốc, tỉ lệ quái nhỏ, số tinh anh, chia đợt nhỏ, thời gian chuẩn, máu quái × theo trận.
- Hằng số rời trong `endless_wave_director.gd`, `endless_boss_bridge.gd`, `endless_combat_modifier.gd`
  (tỉ lệ quái nhỏ, tinh anh, hệ số Boss, ST chí mạng gốc, trần hút máu / giây, Nộ mỗi đòn…) chuyển vào file.
- Chọn file khác: tham số dòng lệnh `-- balance=res://…` hoặc Project Setting `endless/balance_file`;
  test gọi `Rules.use_balance(res)`.

## Để lại cho người làm
Tên trường, chú thích tiếng Việt (hiện thành gợi ý trong Inspector), cách ngoại suy sau bảng – miễn đúng số hiện tại.
