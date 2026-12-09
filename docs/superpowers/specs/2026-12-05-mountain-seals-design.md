# Map Núi – 3 Ấn Ký phong ấn boss (thiết kế, 05/12/2026)

## Vì sao
Bệ cộng hưởng ấn đá hiện dạy người chơi dùng Skill E Búa, và việc thắp ấn không có phản hồi gì
(Đại Cổng chỉ đếm ngầm). Nhóm muốn: tương tác Búa đơn giản (đánh thường / giữ tụ lực), mỗi ấn
thắp xong có cắt cảnh thấy rõ tiến độ, giải theo thứ tự, và cái kết là phá phong ấn boss cuối.

## Mục tiêu
- Cọc cộng hưởng (`MountainResonanceStake`, dùng chung) chỉ nhận đánh thường Búa (mỗi cọc sáng 6 s,
  đủ 3 cọc cùng sáng → khóa) hoặc giữ tụ lực (đập 1 lần trúng cả 3). Bỏ Skill E + mọi gợi ý [E].
- 3 bệ ấn ngoài trời trong `mountain_region`, mỗi bệ 3 cọc, 1 cọc bị vật che cần vũ khí khác:
  - Ấn 1 – Thềm Tầng 5 cửa ra Hang Pha Lê (53, −96): màn rêu dây leo núi → chém Kiếm.
    Mở đường tại chỗ: trụ bazan trồi khỏi Sông Dung Nham Thượng thành lối nhảy sang Cánh Đồng Thiên Thạch.
  - Ấn 2 – Sân trước Mỏ Dung Nham (−30, −120): đống tro núi lửa (không dùng cát) → thổi Quạt.
    Mở đường: cửa đá vòm Mỏ Dung Nham trượt mở.
  - Ấn 3 – Tiền Sảnh cạnh Đài Phong Ấn: chuông đá treo xích chụp cọc → bắn bia khóa ròng rọc bằng Súng.
- Cắt cảnh kiểu mặt tượng Đầm lầy (dừng game, camera đặt sẵn, cắt – không lia): Ấn 1/2 → Đài Phong Ấn,
  xích ấn tương ứng sáng → cắt tới chỗ đường vừa mở → về Foxy. Ấn 3 → 3 xích vỡ, boss bóng tối phá
  phong ấn bay lên trời về phía Đại Lò Rèn → cắt tới Cổng Đại Lò Rèn mở khóa → về Foxy.
- Đài Phong Ấn thay Đại Cổng 2 cánh ở Tiền Sảnh (không chặn lối, vật cao đặt phía Bắc).
- Cổng boss ở Nền Đại Lò Rèn: giữ vị trí, đổi chức năng (khóa tới khi xong Ấn 3, không phụ thuộc Đấu Trường
  Đỉnh Núi), đổi hình thành Cổng Đại Lò Rèn lớn (vòm đá + sắt, 2 cánh cửa, tường nối tới vách – không đi vòng
  được); mở ra là luồng dịch chuyển, đi vào sang scene boss (tạm trỏ scene cũ).
- Trong hang: gỡ 2 phòng cọc (Lõi Cộng Hưởng, Lõi Nhiệt Đỉnh), thay câu đố khác mở cổng ra hang + rương vàng
  (đề xuất: tia pha lê ngắn 1 trụ phát + 1 trụ phản chiếu; thổi lửa Quạt sang 2 lò rèn – `WindFlameBrazier`).
  Các câu đố khác trong hang giữ nguyên. Gỡ 3 cọc + bia ở Xưởng Đá (Tầng 3).

## Không làm
- Màn boss Núi (làm sau). Model boss thật (dùng bóng tối tạm dựng bằng Blender, 1 node dễ thay).

## Cách làm (đã chọn)
- Model mới dựng bằng script Blender theo bộ `assets/models/mountain/mountain_kit_utils.py`
  (`build_<tên>.py` → .blend + .glb trong `assets/models/mountain/<tên>/`), render ảnh xem trước cho nhóm duyệt
  TRƯỚC khi nạp vào Godot.
- Gameplay sửa trong builder (`mountain_gameplay.gd`, `mountain_caves_builder.gd`, `mountain_layout.gd`) rồi dựng
  lại scene (builder là nguồn gốc scene). Cắt cảnh: component mới theo mẫu `SealFace` (Đầm lầy).

## Phương án đã cân nhắc
- Cắt cảnh "thị kiến" trong hang / phát cảnh khi ra khỏi hang → bỏ: nhóm chọn đưa cả 3 ấn ra map ngoài.
- 3 bệ khác kiểu nhau → bỏ: nhóm chọn cọc giống nhau + vật che cần vũ khí khác.
- Cổng boss mới đặt ở Đài Phong Ấn → bỏ: giữ vị trí cổng cũ, đổi chức năng + hình.
