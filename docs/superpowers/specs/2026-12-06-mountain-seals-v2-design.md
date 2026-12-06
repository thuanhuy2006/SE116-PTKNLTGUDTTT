# Map Núi – 3 Ấn Ký bản 2: dời ấn, phong ấn Cổng Đại Lò Rèn, lửa phụt Quạt (thiết kế, 06/12/2026)

Sửa tiếp bản 05/12 (`2026-12-05-mountain-seals-design.md`) sau khi nhóm xem ảnh trong game.

## Vì sao
- Cây cổ thụ (Ấn 1) đặt cạnh sông dung nham không hợp cảnh; Bãi Khai Đá Đông (Tầng 1, đồng bằng + rừng) hợp hơn
  và cho Ấn 1 một nhiệm vụ rõ: mở lối lên Mỏ 1 (thay tảng đá nứt).
- Con rồng bóng tối bị xích + Đài Phong Ấn thừa: phong ấn nên nằm ngay trên Cổng Đại Lò Rèn (giống cổng phong ấn
  mặt trời của map Sa mạc – vách đá có đĩa sáng, đủ điều kiện thì vách trượt xuống đất).
- Mỏ Dung Nham: nhánh Tây (Bia Súng → cổng rune → phòng Tinh Anh) bị chặn đường; câu đố lò lửa (Quạt) nhìn như
  lò tự bật – nhóm muốn thấy làn lửa hình quạt phụt ra và câu đố phức tạp hơn.

## Mục tiêu
1. **Ấn 1 → Bãi Khai Đá Đông** (Tầng 1, quanh (22, 82), mép Bắc gần miệng khe lên Mỏ 1): cây cổ thụ + màn dây leo
   (Kiếm) + 3 cọc. Tảng `Mine1ApproachBoulder` (23,5; 68,5) đổi thành **cổng** (cổng rune `MountainRuneGate`,
   kích thước vừa khe) – giải Ấn 1 → cắt cảnh → cổng mở, lối lên Sân Cửa Mỏ 1 thông. Cây đặt phía Bắc cụm cọc,
   không che Foxy; không đặt cụm cọc giữa lõi đấu trường `Arena01B_MineApproach` (để chỗ đánh quái).
2. **Ấn 2 → chỗ Ấn 1 cũ** (Tầng 5 Đông, quanh (64, −99,5), cửa ra Hang Pha Lê): đống tro (Quạt) + 3 cọc.
   Giải Ấn 2 → trụ bazan `SteppingStones` trồi qua Sông Dung Nham Thượng (như Ấn 1 cũ).
3. **Bỏ cửa đá `MagmaMineDoor`** – lối vào Mỏ Dung Nham luôn mở.
4. **Ấn 3 giữ chỗ** (Tiền Sảnh Đỉnh, chuông xích – Súng). **Bỏ Đài Phong Ấn và con rồng bóng tối** khỏi map
   (và code / scene / model không còn dùng). Thêm đồ trang trí kiểu xưởng rèn cổ đổ nát quanh sân (đe, ống thổi gãy,
   giá vũ khí, xích treo, cờ rách, máng xỉ nguội, lò than tắt…) – vật cao ở mép Bắc, không chắn đường / cụm cọc.
5. **Phong ấn Cổng Đại Lò Rèn** (gần giống `SunSealSlab` Sa mạc): vách đá bazan dựng chắn trước cánh cổng, mặt
   trước khắc 3 đĩa ấn (khắc số I / II / III hoặc ký hiệu 3 vũ khí). Mỗi ấn xong → đĩa tương ứng sáng; đủ 3 → vách
   trượt xuống lòng đất (bụi, rung, đèn), tắt va chạm, rồi cổng mở như cũ (Goal sang `next_scene`). Vào lại màn →
   trạng thái tức thì. Tường vô hình 2 bên giữ nguyên (không đi vòng).
6. **Cắt cảnh** (giữ cơ chế `MountainSealDirector`: dừng game, camera riêng, cắt cứng, xếp hàng):
   ấn i xong → cắt tới phong ấn cổng, đĩa i sáng → (Ấn 1: cổng Mỏ 1 mở; Ấn 2: trụ bazan trồi) → về Foxy.
   Ấn thứ 3 hoàn thành (bất kể ấn nào) → đĩa sáng → vách phong ấn hạ → cổng mở → về Foxy.
   HUD giữ "Ấn Ký x / 3".
7. **Lửa phụt hình quạt** (`WindFlameBrazier`, chế độ mới – map Sa mạc giữ cách nối cũ): đánh Quạt (chém hoặc sóng
   gió) vào lò đang cháy → làn lửa hình nón phụt từ lò theo hướng Foxy đang quay mặt, dài ~6 m, xòe ±25°,
   có hình ảnh rõ (lưỡi lửa hình quạt, tia lửa, đèn chớp). Lò chưa cháy trong nón + không bị vật cản (vách đá,
   trụ đá, địa hình) chắn giữa → bén lửa. Lửa trong nón đốt quái (sát thương nhẹ). Không cần `linked_target`.
8. **Câu đố Lõi Nhiệt Đỉnh mới** (Mỏ Dung Nham, khoang `MagmaMine_SummitCore`): 1 lò nguồn cháy sẵn, 4–5 lò,
   2–3 trụ đá chắn lửa đặt sao cho không thể thắp thẳng; phải thắp lò trung gian ở góc khác, đứng đúng phía mà
   quạt. Thắp đủ các lò đích → cổng ra Đông + rương vàng mở. Lò ngoài tầm 6 m của mọi lò khác thì không thắp được
   – kiểm tra lời giải bằng test.
9. **Nhánh Tây Mỏ Dung Nham**: tìm nguyên nhân chặn đường (tường vô hình chặn khe Bia Súng quá rộng / cao, cổng trên
   bậc không lên được…) bằng chạy thử, dựng lại cho đi được: bắn Bia Súng → cổng rune mở → phòng Tinh Anh + rương.
   Rà cả hang (vào → khe dung nham → sảnh → nhánh Đông → Bệ Nâng → Lõi Đỉnh → cổng ra) không còn chỗ kẹt.

## Không làm
- Màn boss Núi, model boss. Không đổi cơ chế cọc / che cọc / chuông / tro / dây leo (đã duyệt bản 05/12).

## Cách làm (đã chọn)
- Sửa trong builder (`tools/mountain_layout.gd`, `mountain_gameplay.gd`, `mountain_decor.gd`,
  `mountain_caves_builder.gd`) rồi dựng lại scene. Phong ấn cổng + lửa phụt dựng hình bằng code (như `SunSealSlab`),
  không cần model Blender mới. Đồ trang trí Ấn 3 ưu tiên tái dùng asset có sẵn trong project.
- Ảnh kiểm tra bằng `tools/capture_mountain_seal_sites.gd` (cập nhật chỗ chụp) gửi nhóm xem.

## Phương án đã cân nhắc
- Lửa chỉ đổi hình (vẫn nối cố định) → bỏ: nhóm muốn hướng quạt quyết định cách giải.
- Thêm lò tắt dần / vật cản cháy / lửa đốt quái làm yếu tố đố → nhóm chỉ chọn vách đá chặn lửa (đốt quái chỉ là
  hiệu ứng phụ, không phải yếu tố câu đố).
- Giữ cửa Mỏ Dung Nham do ấn khác mở → bỏ: không còn ấn nào ở đó.
