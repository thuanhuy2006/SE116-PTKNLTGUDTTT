# Quầy Bác Thợ Rèn – giao diện Cửa hàng Vô Tận

## Vì sao
Giao diện cũ phẳng, giống Đấu Trường Chân Lý, không có gì riêng của Foxy; phải đoán công dụng món đồ, chỉ số và thiên phú khó hiểu. Muốn: nhìn là biết game này, ít chữ, và việc nâng đồ là một chỗ có thật trong sân.

Hình phác đã duyệt phong cách: `2026-12-16-endless-smith-shop/vu_khi.jpg`, `echo.jpg`, `quay_trong_san.jpg`.

## Bác Thợ Rèn trong sân
- Quầy (bác lửng, đe, lò, mái bạt sọc đỏ – kem, vài món treo) đứng NGOÀI cổng Bắc, sau tường vô hình. Vùng đánh vẫn phẳng, không có vật gì.
- Đang đánh: song sắt cổng Bắc đóng, quầy nghỉ. Dọn sạch quái và nhặt cục hồi máu xong: cổng kéo lên, tiếng búa gõ đe, vòng sáng vàng trước cổng, mũi tên chỉ đường khi cổng ngoài khung hình.
- Foxy bước vào vòng sáng thì Cửa hàng tự mở (điện thoại không có nút Tương tác). Đóng rồi thì phải ra khỏi vòng và quay lại mới mở lần nữa.
- Cửa hàng không còn tự bật sau trận. Phím B / Tab và nút Túi vẫn mở được từ xa cho người muốn nhanh.
- "Ra sân!": đóng quầy, cổng hạ, rồi quái mới ra. Quái không xuất hiện trong vòng 6 m quanh Foxy. Trận Golem: Foxy được đưa về chỗ xuất phát trước.
- Chọn Vũ khí / Lõi / Echo đầu giai đoạn vẫn hiện như cũ, xong mới tới lượt quầy mở cổng.

## Cửa hàng
- Hai bảng gỗ là hai tab: **Vũ khí** và **Echo** (tab Echo khóa tới giai đoạn 4). Cột Foxy, túi đồ, quầy hàng giữ nguyên ở cả hai tab; bỏ tab Chỉ số.
- Trái: chỉ số của Foxy; chọn món nào thì chỉ số bị ảnh hưởng hiện trước → sau. Ba ô Lõi, bấm để xem.
- Giữa, tab Vũ khí: 4 khung vẽ tay, mỗi khung 3 ô đồ và thiên phú là năm đuôi cáo. Bấm cụm đuôi để xem cả năm bậc ở bảng bên phải.
- Giữa, tab Echo: Echo ra trận ở giữa (chiêu + thời gian hồi, ô đồ), hai Echo đứng sau hai bên, nút ⇅ đổi chỗ, chỗ chưa có ghi "Mở ở giai đoạn N".
- Phải: chi tiết món đang chọn, nút Mua (hoặc Bán khi chọn đồ của mình), bác thợ rèn nói một câu hợp với món đó.
- Dưới: góc lò rèn, 5 thẻ hàng, "Ra sân!".
- Góc lò rèn (theo TFT): cấp + EXP bằng số và thanh; bảng 4 viên ngọc màu độ hiếm kèm % thật của cấp hiện tại (`EndlessRules.shop_level_odds`), độ hiếm 0% thì mờ; nút "Nâng lò" và "Đổi hàng" kèm giá. Màu ngọc = màu viền thẻ hàng. Rê chuột / giữ "Nâng lò" hoặc chạm bảng tỉ lệ → mỗi % hiện thêm mũi tên sang số của cấp kế. Cấp 6: EXP ghi "Tối đa", nút nâng lò tắt.
- Chạm = xem, bấm Mua mới mất vàng. Nháy đúp vào thẻ = mua nhanh. Vẫn kéo thả, vẫn khóa được từng thẻ hàng (biểu tượng ổ khóa ở góc thẻ), phím tắt cũ giữ nguyên nhưng không in ra trên điện thoại.
- Ít chữ: mỗi thẻ tối đa tên + 2 dòng số; không có dòng hướng dẫn.

## Điện thoại
Không thu nhỏ bản máy tính. Cùng hình ảnh nhưng thẻ và ô to hơn, chữ không dưới 14 px thật; cột chỉ số và bảng chi tiết trượt ra khi chạm. Phác và duyệt riêng trước khi làm.

## Ràng buộc
- Không đổi luật kinh tế, giá, chỉ số, dữ liệu save.
- Hình vẽ sẵn thành ảnh (điện thoại tốn mỗi lệnh vẽ 2D một lần vẽ); biểu tượng bật mipmap để không vỡ hạt. Quầy trong sân ≤ 10 lần vẽ, không thêm đèn.
- Màn chọn Lõi / Vũ khí / Echo giữ khung, chỉ phóng biểu tượng và chừa lề chữ.

## Các hướng đã cân nhắc
- **Một màn hình, quầy thợ rèn (chọn)**: có nét riêng, thấy hết trong một lần nhìn; phải dựng lại bố cục.
- Cuốn sách như Túi đồ: đồng bộ cốt truyện nhưng chật.
- Chỉ thay áo: nhanh nhưng vẫn phải chuyển tab, vẫn phải đoán.
- Vị trí bác: đặt trong sân giữa các trận rồi biến mất thì gần hơn, nhưng phá yêu cầu sân trống nên chọn ngoài cổng Bắc.

## Để người làm quyết
Câu nói của bác, hiệu ứng mở cổng, cách chia file.

## Chỉnh theo góp ý (17/12)
- Điện thoại dùng chung bố cục với PC, vẫn 2 tab Vũ khí / Echo; không có tab Mua riêng. Bề ngang dư của màn dài dùng để phóng to chữ, ô đồ, nút (`dien_thoai_vu_khi.jpg`, `dien_thoai_echo.jpg`).
- Bỏ chân dung + lời nói của Bác Thợ Rèn ở góc phải trên; bảng chi tiết cao bằng cột Foxy.
