# Đấu trường Hộ Vệ – sân chung của Chế độ Vô Tận

Ngày 2026-12-16 · nhánh `redesign_endless_mode` · trạng thái: **đã duyệt** (kèm yêu cầu 4)

## Mục đích

Sân hiện tại là một mặt phẳng vuông 28 × 28 m đổi 4 bộ màu theo giai đoạn (Rừng / Sa mạc / Đêm trăng / Cổ tự). Thay bằng **một đấu trường chung** có bản sắc riêng, hợp với quái của cả 4 vùng.

Ý tưởng: võ đài cổ nơi dòng tộc Hộ Vệ của Foxy từng luyện tập.

## Yêu cầu của người dùng

1. Một sân chung thay cho 4 tông map.
2. Phong cách Đấu trường Hộ Vệ (phương án 1).
3. **Không có mái vòm hay bất cứ thứ gì chắn tầm nhìn.** Trong vùng đánh không đặt vật trang trí; vật trang trí chỉ ở ngoài vùng.
4. **Vùng đánh phẳng hoàn toàn, có tường vô hình bao quanh, chặn cả quái** – quái không được ra ngoài map.
5. **Viền sân phải đọc ngay là không ra được** (góp ý sau khi xem ảnh: bờ đá thấp + bãi cỏ khiến tưởng nhảy qua được).

## Quy tắc tầm nhìn (bắt buộc)

Camera Foxy3D: cách 12,9 m về phía nam, cao 16,2 m, chúc 50°, FOV 40.

- Trong vành sân: chỉ có mặt sàn. Hình trang trí là hình vẽ phẳng, không nhô lên, không va chạm.
- Không có vòm, mái, xà ngang, cờ hay dây chăng ngang ở bất cứ đâu, kể cả trên cổng.
- Ngoài vành, nửa bắc và hai bên: được đặt vật cao.
- Ngoài vành, nửa nam: khối đặc tối đa 1 m; riêng rào giáo thanh mảnh, nhìn xuyên được, tối đa 1,5 m.
- Kiểm bằng test: với mọi chỗ Foxy đứng được, tia từ camera tới mọi điểm sàn trong khung hình không cắt vật nào.

## Giữ mọi thứ trong sân (bắt buộc)

Đo trên sân cũ (45 loại quái, mỗi loại 4 con, 12 s, Foxy đứng sát mép, có đẩy lùi ra ngoài): **Ong và Kền kền bay xuyên tường rồi rơi tới y −12 m, Ảo Ảnh Sương hiện ra ngoài tường, Sói đêm lấn rìa**. Quái rơi vẫn tính là còn sống nên đợt không bao giờ xong. Tường vật lý không đủ, vì một số đòn đặt thẳng vị trí. Vì vậy có 3 lớp:

1. **Sàn va chạm**: một mặt phẳng y = 0 duy nhất, rộng hơn hẳn vành sân. Vật trang trí không có va chạm.
2. **Tường vô hình** vòng tròn bán kính 18 m, cao 10 m, dày 2 m, chặn Foxy và quái đi / bị đẩy; quái vẫn đập vách bình thường.
3. **Bộ giữ biên** chạy sau mọi quái ở mỗi bước vật lý: Foxy, quái, quái gọi thêm hay boss mà tâm vượt biên hoặc lọt xuống dưới sàn thì được đưa ngay về mép trong.

Tiêu chí đạt: lặp lại phép đo trên, mọi loại có tâm luôn trong bán kính 18 m và không thấp hơn −0,5 m.

## Bố cục

- **Vùng đánh**: hình tròn bán kính 18 m, phẳng, tâm ở gốc tọa độ. Vòng quái xuất hiện 12–14,4 m.
- **Vành đá**: vòng kín ngay ngoài tường vô hình, không viên nào mất, cao 1,2 m ở bắc / đông / tây, 0,75 m ở nam. Chỉ là hình.
- **Rào giáo sắt** kín vòng trên vành đá, có trụ đá mũ đồng cách đều: tổng cao 2,65 m ở bắc / đông / tây, ~1,5 m ở nam.
- **3 cổng quái** ở bắc, đông, tây: 2 trụ và song sắt hạ kín cao 2,45 m, không có gì nối hai đầu trụ, không có lối lát dẫn ra ngoài. Cổng là trang trí, quái vẫn trồi từ vòng báo trên sàn. Phía nam **không có cổng**.
- **Hào sâu phía nam** (5 m, có gai đá, lòng tối) ôm gần nửa vòng sân, lộ móng đá của võ đài. Chỉ là hình – sàn va chạm vẫn phẳng và tường vô hình vẫn chặn trước đó.
- **Sàn**: đá xám ấm lát thành vòng đồng tâm, tương phản thấp, độ sáng trung bình để quái, vòng đỏ báo đòn và số sát thương nổi rõ.
- **Ấn Hộ Vệ** giữa sân, bán kính 5 m, khắc phẳng: 4 phần là 4 vùng – Rừng (lá, xanh lá), Sa mạc (mặt trời, vàng), Đầm lầy (giọt nước, xanh ngọc), Núi (tinh thể, xanh lam nhạt). Không dùng đỏ / cam (trùng màu báo đòn). Phần của vùng đang đánh sáng dịu, 3 phần kia là rãnh khắc tối.
- **Ngoài vành phía bắc**: 3 bậc khán đài đổ nát và 4 tượng vũ khí (Kiếm, Quạt, Súng, Búa). Hai bên đông, tây: trụ gãy, cờ treo trên cọc đứng, chậu lửa.
- **Ngoài vành phía nam**: bên kia hào là gạch vỡ, cỏ thấp.

## Diễn biến theo giai đoạn

- Mỗi giai đoạn chỉ đổi phần ấn sáng (khớp vùng quái `(stage − 1) % 4`: Rừng, Sa mạc, Đầm lầy, Núi).
- Ánh sáng: một tông nắng ấm dịu cho giai đoạn 1–3; từ giai đoạn 4 ngả tím dần, giai đoạn 7 trở đi giữ mức tím cao nhất. Luôn đủ sáng để đọc đòn.
- Vết nứt tím của Vorath lan trên **mặt đất ngoài vành** theo cùng mốc. (Ý ban đầu là vết nứt trên trời, nhưng camera chúc xuống không bao giờ thấy trời.)
- Trận boss Golem dùng đúng sân này, chỉ đổi sang ánh hoàng hôn.

## Các cách dựng đã cân nhắc

| Cách | Được | Mất |
|---|---|---|
| **A. Bộ mô hình riêng dựng bằng Blender + sàn vẽ bằng shader (chọn)** | Đúng phong cách, sàn sắc nét, đổi ấn sáng không tốn, ít lần vẽ | Phải làm mô hình mới |
| B. Ghép tường / trụ có sẵn của map Sa mạc | Nhanh nhất | Vẫn ra chất Sa mạc, không có ấn và tượng |
| C. Vẽ cả sàn thành một ảnh lớn | Chi tiết tay | Ảnh nặng, mờ khi camera gần, khó đổi ấn sáng |

## Ràng buộc kỹ thuật

- GL Compatibility; ưu tiên web điện thoại: cảnh sân gộp mesh, mục tiêu thêm không quá 40 lần vẽ, không thêm đèn điểm, shader sàn không đọc bộ đệm độ sâu / màn hình. Lửa dùng `StylizedFire`.
- Sân dựng bằng builder trong `tools/` sinh ra scene con, `endless_arena.tscn` chỉ instance nó; giữ nguyên `WaveDirector`, `SpawnPoint`, `BossSpawnPoint`, HUD.
- Render xem trước mô hình cho người dùng duyệt trước khi đưa vào game.
- Cập nhật test đang đòi 4 tông màu / `Rims/RimSouth` / sàn vuông; 6 bộ test Vô Tận vẫn phải qua.

## Không làm

- Bẫy, vật cản, địa hình cao thấp trong sân; đổi luật, số quái hay vị trí xuất hiện.
- Phòng boss Elderroot và Pharaoh.

## Coi là hỏng nếu

- Có lúc nào vật trang trí che Foxy, quái hoặc vòng báo đòn.
- Hoa văn sàn làm khó nhìn vòng đỏ báo đòn.
- Nặng hơn rõ rệt trên điện thoại.

## Cập nhật: nới sân và bỏ phần khuất

Người dùng yêu cầu sân rộng hơn 20% (bán kính 15 → 18 m, vòng quái xuất hiện 12–14,4 m) và bỏ đất viền mà camera không bao giờ thấy. Script Blender thử từng mặt với mọi chỗ camera có thể đứng (khắp sân, nhảy cao, màn 21:9, chiêu R Quạt kéo xa gấp 2): mặt ngoài khung hình hoặc luôn quay lưng lại thì bỏ. Đất ngoài sân còn 11.545 / 24.807 m², cả mô hình 23.257 / 41.294 tam giác. Đổi camera Foxy hoặc thêm chiêu zoom xa hơn thì sửa `camera_spots()` rồi dựng lại.
