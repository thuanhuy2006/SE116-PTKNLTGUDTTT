# Map Sa mạc làm lại – nửa sa mạc (thiết kế, 25/12/2026, bản 5)

Trạng thái: **sơ đồ bản 5 chờ duyệt**. Duyệt xong mới dựng bản chơi thử khối thô; các khu ngoài khu 1 chỉ chốt sau khi người dùng chơi thử. Chưa sửa code / map. Nhánh `remake/desert-map`.

![Sơ đồ nửa sa mạc](2026-12-25-desert-remake/so-do-nua-sa-mac.png)

## Vì sao
Làm lại toàn bộ cơ chế lẫn map Sa mạc. Map cần một chất riêng, khác map Rừng (sương mù + thắp đèn), đủ ngắn vì người chơi
không có nhiều thời gian, và **xoay quanh việc người chơi hiểu dần cách cát vận hành**.

## Đã chốt (người dùng)
- **Cát lún là cơ chế chính**, có thành phố ngầm nhỏ bên dưới. Bão cát là cơ chế phụ đi kèm.
- **Mọi hố đều không làm mất máu.** Chỉ một số hố dẫn xuống ngầm và phải có dấu hiệu phân biệt. Hố còn lại đưa về
  checkpoint kèm thông báo như khi rơi nước. Có hoạt ảnh Foxy bị hút xuống.
- **Bão thổi liên tục ở một khu**: đi vào được, ở lâu thì trả giá và **luôn bị gió đẩy về chỗ cũ** (25/12: bỏ kiểu lốc cuốn ném ra). Lối đi thật là các hố.
- **Không có khu cần vũ khí map sau.** Mọi thứ chơi được ngay bằng Kiếm + Quạt.
- **Không ai bỏ lỡ nội dung**; qua mỗi thử thách phải có cảm giác thành tựu.
- **Không gắn học kỹ năng vào từng chặng.** Trọng tâm là học cơ chế của map. Không đi theo lối mòn của map Sa mạc cũ.
- **Khu 1 là bãi đánh quái**: hạ hết quái thì khối cát tự lún, kéo Foxy xuống phố ngầm.
- **Đường đi không cần tuyến tính, nhưng phải luôn có một đường chính rõ ràng.** Các khu khác chốt sau khi xem bản chơi thử.
- **Được dùng cổng khóa** để buộc người chơi đi nhiều nhánh mới mở được.
- Nội dung chia đôi: nửa sa mạc (tài liệu này) và nửa lăng mộ (làm sau). Sân Kim Tự Tháp có miniboss do người dùng tự
  thiết kế, làm sau.

## Nguyên tắc chống lối mòn
**Thứ chặn đường và thứ mở đường luôn là cát, bão hoặc độ cao.** Có cổng khóa, nhưng cổng bị khóa *vì cát* và mở *bằng cách làm cát đổi hướng*.
- Không công tắc, bánh xe, chìa khóa, đếm đủ mấy món, câu đố đặt riêng trên một cái sân.
- Không "vào bãi → khóa cổng → đánh hết đợt → mở rương". Quái có mặt vì nó giúp dạy bài học của khu.
- Không dùng lại Làng, Ngã Tư, Ốc đảo, Đền, Lòng chảo của map cũ. Mỗi khu mới là một cảnh do cát tạo ra.
- Mỗi khu đúng **một** bài học. Học bằng cách nhìn và thử, không bằng chữ.

## Không làm trong phần này
Lăng mộ, miniboss, trận Pharaoh, model quái Sa mạc (người khác trong nhóm làm). Câu đố thổi lửa và ray đẩy bóng bỏ hẳn.

## Cách làm đã cân nhắc
| Cách | Được / mất | Kết quả |
|---|---|---|
| Bão che tầm nhìn, chạy giữa các chỗ trú | Trùng sương + đèn, trùng cả Sóng sương của map Rừng đêm | Bỏ |
| Gió đổi hướng bằng Quạt làm chủ đạo | Một luật cho mọi thứ, nhưng gió khó nhìn thấy | Bỏ |
| Cát lún + hub hai nhánh + nắp giếng hai cánh (bản 1) | Tự chọn đường, nhưng vẫn là "giải xong thì mở khóa" của map cũ | Bỏ |
| Cát lún + một mạch bài học duy nhất (bản 2) | Ai cũng học đủ, đúng thứ tự; nhưng quá tuyến tính | Bỏ |
| **Cát lún + đường chính theo bài học + lối phụ luôn nhập lại đường chính** | Vẫn học đủ dù rẽ lối nào; phải kiểm tra mỗi lối phụ có dạy đúng bài nó bỏ qua | **Đề xuất** |

# Phần 1 – Cơ chế

**Một nguyên lý: cát luôn chảy về hố; gió Quạt lật ngược dòng cát.** Năm luật dưới đây đều suy ra từ câu đó.
Các con số là đề xuất ban đầu, chỉnh khi chơi thử.

### C1. Hút
| | Giếng có vành đá | Hố cát thường |
|---|---|---|
| Hình | Vành đá tròn cao ~0,4 m, lòng rộng 4 m | Cát trơn, rộng 5 m, không viền |
| Bên trong | Cát đổ xuống như thác, thấy mái nhà bên dưới | Mặt cát xoáy, kín đáy |
| Ánh sáng | Xanh ngọc hắt lên | Không |
| Foxy rơi vào | Xuống ngầm | Về checkpoint, không mất máu |

0–1,5 s đầu: lún chân, bị kéo dần vào tâm, còn thoát được bằng nhảy / lướt / Quạt. 1,5–2,5 s: xoay theo dòng cát, chìm dần,
camera đứng yên. Hố thường: cát khép lại, màn mờ, "Bị cát lún nuốt – quay lại chỗ an toàn". Giếng: ánh sáng bùng lên, rơi theo
cột cát, đáp xuống đống cát, không có thông báo.

### C2. Phun
- **(Đổi 26/12) Hố chỉ có một luật: NUỐT.** Bỏ hẳn kiểu hố phun cột cát. Vung Quạt cạnh hố chỉ đẩy quái.
- Đường lên, kể cả lên bậc cao vài mét, là **lốc cát** (C6): hố là đi xuống, lốc là đi lên.
- Hố luôn mở, nuốt bao nhiêu quái cũng được (góp ý 26/12: bỏ kiểu lấp hố).

### C3. Nuốt quái
- Nhỏ: bị nuốt, vẫn rơi nguyên liệu. Vừa: kẹt 3 s, nhận ×1,5. Lớn, tinh anh, đang bay: không bị hút.
- Hai cách đưa quái vào hố: **đẩy** bằng Quạt, hoặc **dụ** cho nó lao hụt.
- Foxy rơi hố giữa trận: quái còn sống giữ nguyên máu.

### C4. Dòng cát (đã bỏ – phố B dựng thử rồi đổi sang đi trên mái nhà 30/12)
- Dải cát rộng 5 m chảy 5 m/s, chở Foxy, quái và đồ vật. Đứng yên là được chở; nhảy và lướt bình thường.
- **Dòng nào cũng chảy về một cái hố.** Hố đó phun thì mọi dòng nối với nó **chảy ngược lại** tới khi nó hút lại (hố lớn trong thành phố: 8 s).

- **Hố bị bịt** thì không nhận cát, dòng cát phải chảy đi chỗ khác. Thông hố ra thì cát lại đổ về đó.

### C5. Bão
- "Bão chặn trên mặt đất, đường đi bên dưới."
- **Ba nhịp** (sửa 26/12): 0–2 s vào được, chỉ chậm lại · 2–4 s cảnh báo (bụi lấn vào màn hình, Foxy khom, gió rít) · quá 4 s một cơn gió
  thổi Foxy lùi hẳn ra chỗ vừa vào, mất 8 máu **một lần** (dừng ở 1 máu). Tự quay ra kịp thì không mất gì. Chỉ là lực đẩy: không khóa điều khiển.
- **Đang có trận bên ngoài** (`fierce`): bước vào ~0,5 s là bị thổi ra, không mất máu. Quái không vào bão.
- Cả map **một hướng gió** (−24,8°, xuống tây nam) và **một nhịp gió chung** (`SandWind.gust`): cơn 2–3 s, lặng 4–6 s. Cờ, bụi cỏ quanh Foxy, cát là là sát đất và tiếng gió cùng mạnh lên rồi cùng lặng.
- **Cát bay quanh màn hình** (chốt 26/12): hạt cát mịn bị gió cuốn thành luồng (`desert_wind_grain`) + màn bụi mỏng che nhẹ
  (`desert_wind_veil`), cả hai nằm trong cảnh. Chia mức trong `SandWind` (Inspector, nhóm "Mức cát bay"): khu 1 0,30 → khu 2 0,38 → khu 3 0,47 →
  sát bão 0,60 → bão nổi giận 0,82 → trong bão 1,0; phố ngầm 0. Mỗi cơn gió cộng thêm 0,16. Quanh Foxy luôn trong hơn; đang đánh thì bụi mỏng đi.
  Lớp bụi lấn vào từ rìa (`desert_storm_edge`) chỉ có trong bão. Đã thử và bỏ: cụm bụi (giống mây), vệt mềm (giống tia nắng), cục cát (giống sỏi).
- **Bão nổi giận**: thổi Foxy ra xong thì cát bay mạnh hẳn lên ở cả vùng quanh bão. Vào lại chỉ ở được 1,7 s, lần nữa 0,9 s (lần đầu 4 s);
  để yên 22 s thì nguôi. Ở khu 1 bão giận suốt tới khi đánh xong bãi (vào là bị thổi ra sau 0,45 s, không mất máu).
- **Bảng màu D** (chốt thử 26/12): cát vàng cam rực là màu chính; đường đá kem sáng dẫn mắt; vách nâu đỏ sẫm; đất ngoài lối đi nâu sẫm
  (`splat.b` + `wet_sand_tint`) để lối đi tự nổi; đất nứt nâu đỏ. Màu lạnh để đối lại: bóng đổ ngả xanh, cờ dọc đường xanh ngọc
  (`SandStormZone.CLOTH_COLOR`), cây xanh hơn (`TONES` trong builder). Nắng thấp 38°. Tương phản nằm ở màu nền nên bản điện thoại (tắt bóng) vẫn rõ.
  Vật liệu riêng `desert_remake_terrain_material.tres`; map cũ không đổi. Đã so với ba hướng khác: `huong-mau.jpg`.
  Để dành: nắng chiều (hướng B) cho Sân Kim Tự Tháp trước miniboss – mới là ý đề xuất.
- **Báo lực đẩy bằng chính Foxy**: khom người ngược hướng đẩy, cát văng dưới chân, gió càng mạnh càng khom (`lean_max` 0,5 rad). Không thêm luồng bụi riêng theo hướng đẩy – nhìn như hai cơn gió ngược nhau (góp ý 25/12).
- **Rìa màn hình** (26/12): vào bão thì bụi nâu tạt qua mép khung hình, cùng chiều gió, càng sâu / ở lâu càng lấn vào; giữa màn hình luôn trong (`desert_storm_edge`). Mảng bụi to và mềm, không thành sợi.
- Khe bão giữa hai chỗ an toàn luôn ≥ 12 m (bản này 12,7–41 m; bão khu 1 và bão sau lưng khu 2 dày 38 m, loang dần 8 m ở mép).
- **Phải nhìn rõ** Foxy và đường quay ra. Đây là chỗ khác map Rừng đêm. Quái không vào bão.

### C6. Lốc – đường lên mặt đất
- "Hố lõm thì kéo xuống, lốc thì đưa lên."
- **Lốc là phần thưởng, không phải câu đố.** Xong thử thách của phòng (hạ hết quái, hoặc giải xong cơ quan) là lốc tự cuộn lên từ thềm đá quanh miệng gió; không thêm bước trung gian nào (góp ý 25/12). Phòng không có thử thách thì lốc tự mọc ngay sau khi Foxy rơi xuống.
- Bước vào là Foxy vọt thẳng lên, không xoay vòng; từ lúc bước vào tới lúc đứng trên mặt đất khoảng 1,3 s.

# Phần 2 – Chuỗi bài học

| # | Bài học | Ở đâu | Dựa trên bài |
|---|---|---|---|
| 1 | Bị cát nuốt không phải là chết | Khu 1 | – |
| 2 | Lốc đưa lên mặt đất | A. Cổng thành | 1 |
| 3 | Hố thường nuốt tất cả: mình lẫn quái | Khu 2 | 1 |
| 4 | Lốc cát đưa lên cao (đoạn nghỉ, không quái, không cơ quan) | Khu 3 | 2 |
| 5 | Quái có khiên: quạt đập vào tường cho choáng rồi mới đánh | Khu 4 (hầm dài) | 3 |
| 6 | (bỏ 29/12) Bão chặn trên thì đi bên dưới – khu 5 đổi thành đoạn nhảy đá giải trí | – | – |
| 7 | Quạt quái rơi khỏi mái; canh nhịp sóng cát của Nhân Sư rồi nhảy | B. Phố mái nhà | 5 |
| 8 | Né cú vồ rồi đánh trả; nhảy qua sóng cát thổi từ trên tường | Khu 6 | 1, 7 |

Ba màn: **cát là cửa** (1–2) → **cát là công cụ** (3–5) → **cát và bão** (6–8).

Mỗi khu đi theo bốn nhịp: **Thấy** (xem luật xảy ra với vật khác) → **Thử** (chỗ an toàn) → **Dùng** (có áp lực) → **Bất ngờ** (luật cũ, kết quả mới).

# Phần 3 – Đặc tả từng khu
Tọa độ mét: x sang đông, z xuống nam.

### Khu 1. Bãi cát lún – bài 1
Xuất phát (−16; 170) → đường lát đá → bãi trống (26; 168), 25,5 × 19,5 m → bão (66; 167). Đường chạy thẳng qua bãi vào bão
(viết lại 26/12 theo bản chốt với người dùng; sơ đồ bản 5 còn vẽ kiểu cũ). Khu 1 và khu 2 **không xây nối nhau**: khu 2, 3 dời sang đông 64 m,
mỗi bên một vùng bão với đường lát đá và hàng cờ gãy nối tiếp, nhìn như hai bờ của cùng một cơn bão.
- **Cảnh:** bãi cát thoáng, chưa có quái. Trong bãi có hai gò (đá phân tầng + xương rồng), ở cửa bão có hai cây xương rồng.
- **Vào bão:** đi vào rồi bị thổi ra, hoặc tự quay ra (ở trong ≥ 0,9 s) → cơn gió đuổi theo quét qua bãi và **cuốn Foxy về giữa bãi** (`SandStormAmbush._carry`, ≤ 1,4 s: bay là là rồi trượt trên cát; bị thổi thì cuốn thẳng từ trong bão về, một mạch). Foxy chạm đất rồi quái mới trồi lên trước mặt (góp ý: phải thấy quái trồi xong mới hướng dẫn); điều khiển khóa liền tới đúng lúc popup hiện (~1,2 s sau khi đáp). Nhờ vậy lúc nào Foxy cũng đứng cùng một chỗ khi trận bắt đầu.
- **Quái trồi lên:** cát đùn thành ụ ~0,9 s → quái chui ra, cách Foxy ≥ 5,5 m. 2 đợt, 5 quái (3 Bọ hung → 2 Rắn cát).
- **Bài học Quạt** (28/12 – người chơi thử không nhận ra cơ chế): vào map cầm sẵn Quạt. Cả ba Bọ hung đợt 1 trồi **cùng lúc**; con đầu trồi **sát gò đá phía tây `Go_2`** (khe 0,45 m), luôn đúng một chỗ, cách Foxy ~4 m. Trồi xong là **game dừng, màn tối, Destina hiện ra**, khoanh sáng con quái + vật cản, câu "Bấm chuột trái quạt nó vào vật cản!" (tối đa 8 chữ, khung thoại như map Rừng; điện thoại: "Chạm Đánh thường quạt nó vào vật cản!" + khoanh sáng nút) (`desert.guide_fan_wall`, `DialogueManager.guide_now`). Bấm đánh thường một nhát là choáng (lệch hướng cũng được dắt vào vật; đang cầm vũ khí khác thì tự đổi sang Quạt); Esc bỏ qua. (Bản lặn xuống trồi lại theo người chơi đã bỏ – góp ý "thiếu chuyên nghiệp".) Hai con kia đứng hai bên gò `Go_1`, chờ tới khi con đầu bị quạt choáng; sau đó 1,3–4 s mới vào đánh. Quái đợt 1 bị quạt gần gò nào thì được dắt vào gò đó (`_guide_near`) – đo quanh từng con ở nhiều góc, nhát nào cũng choáng. Các cơ chế sau dùng cùng kiểu hướng dẫn này.
- **Bài học Quạt 2** (28/12): đợt 2, hai Rắn cát (không ngụy trang) trồi **sát nhau**, thẳng hàng trước mặt Foxy (cách 3,4 m, hai thân hở 0,5 m). Foxy bị khóa ~1,1 s trong lúc chúng trồi rồi popup mở: "Bấm chuột trái quạt hai con vào nhau!" (`desert.guide_fan_pair`, `SandStormAmbush._pair_lesson`). Một nhát: con trước đập vào con sau, cả hai choáng. Foxy đang ở ngoài bãi thì chúng chờ tối đa 12 s.
- **Dấu hiệu choáng do đập vào vật** (mọi quái, mọi map – `ForestEnemy._slam_mark`): chữ "CHOÁNG!" + tia lóe, tiếng đá + chuông, khựng ngắn, sao to, quái gục nghiêng; choáng 1,8 s (trước 1,2). Sát thương giữ nguyên, vật đứng yên.
- Chết giữa trận thì quay lại bãi đánh tiếp.
- **Lúc đánh:** quái bị giữ trong bãi – không vào bão, không đuổi ra đường.
- **Quạt mạnh nhờ địa hình** (27/12): Quạt vừa nhận ở map trước nên khu này phải cho thấy sức của nó. Hai gò nằm ngay chỗ đánh để đẩy quái đập vào: hạ một Bọ hung 1,5 s, chém Kiếm 1,8 s, quạt giữa bãi trống 4,5 s. Không tăng sát thương va vật.
- **Báo trước:** hết đợt 1, giữa bãi trũng nhẹ và cát bắt đầu xoáy, chưa hút Foxy.
- **Hố sập:** hạ con cuối → chỗ trũng mở rộng ra hết bãi, hút Foxy xuống trong ~3–3,5 s, không thoát được. Foxy còn trong bão thì chờ gió đưa ra rồi mới sập.
  Foxy ở ngoài đường thì camera lia vào bãi cho thấy hố sập rồi quay về, hố nằm mở sẵn.
- **Làm sai:** không có cách làm sai; không có hố thường nào ở khu này.
- **Đã hiểu khi:** ở phòng A người chơi đi tiếp chứ không chờ màn hình chết.

### A. Cổng thành (ngầm) – bài 2
22 × 14 m
- **Cảnh:** cổng thành đổ, cát rơi từ trần, một vệt nắng rọi xuống.
- **Checkpoint** cạnh chỗ rơi (~3 m): chạm đất là tự bật.
- **Thấy** (đổi 28/12): rương vàng ở giữa phòng, bên cạnh nó (phía đông) là thềm đá lát cũ, nứt vỡ (đổi 28/12, bỏ hoa văn xoáy: đá trơn không đều, màu dịu gần nền hầm) với miệng gió tối ở giữa, trống không, chưa có chút cát nào.
- **Dùng** (đổi 28/12): mở rương → 10 Ngọc bay vào người → trụ cát mọc lên trên sàn đá bên cạnh, rương ở lại. Camera đứng yên (góp ý: bỏ zoom). Người chơi tự bước vào trụ cát thì được đẩy lên, đứng cạnh rương không bị hút. Phòng cuối hầm khu 4 cũng vậy, nhưng rương ở đó bị phong ấn tới khi hạ Thú đội sọ (góp ý 29/12): hạ tinh anh → mở rương → trụ cát mọc. Không lia camera.
- **Bất ngờ:** Foxy bay vọt lên khỏi mặt đất **ở bên kia cơn bão**; camera nhìn lại dải bão và đoàn buôn phía xa.
- **Quái:** không. **Làm sai:** không có cách làm sai; chưa mở rương thì cát chưa phun; đi xa rồi thì lốc đứng chờ.
- **Đã hiểu khi:** đi thẳng tới rương trong 10 s.

### Khu 2. Bãi xương – bài 3
(82; 168) 20 × 18 m, rồi (113; 162) 30 × 26 m
- **Cảnh:** bộ xương quái thú khổng lồ, xương sườn làm mốc nhìn.
- **Thấy** (viết lại 27/12 theo góp ý): vừa lên khỏi giếng thì **một** Bọ hung trồi lên ở bên kia hố, thấy Foxy liền lao thẳng tới, chạy vào cát lún → vùng vẫy, chìm dần rồi bị nuốt (~4 s). Không chữ, không khóa điều khiển, camera chỉ lùi nhẹ. Foxy ra đánh nó trước thì nó thành quái thường.
- **Thử:** Bãi xương ngay sau đó, 3 hố. Không có câu nhắc nào.
- **Không chặn đường** (góp ý 26/12: bỏ cổng hàm xương): đi thẳng hay chém kiếm đều qua được.
- **Dùng** (27/12): Bãi xương lớn, 3 hố, 3 Bọ hung + 2 Rắn cát có mặt ngay từ đầu (không chia đợt), đứng cách hố vài mét. **Chỉ có quái nhỏ – con nào hố cũng nuốt được**, đúng bài đang dạy; không khóa đường.
- Bọ cạp (hố không nuốt được) để dành cho Khu 4.
- **Làm sai:** Foxy bị hút → về checkpoint cách 13–29 m, quái giữ nguyên máu.
- **Đã hiểu khi:** hạ ít nhất 2 quái bằng hố.
- **Thưởng** (28/12, góp ý: đánh xong phải có cảm giác thành tựu): rương vàng 14 Ngọc ở chân vách, thẳng phía bắc trụ hồi sinh `Checkpoint_3` (dời khỏi Bãi xương theo góp ý: đánh xong đi lên là gặp ngay), **luôn mở được**, không phong ấn, không lia camera (góp ý 28/12). Không chặn đường. Cộng số nhặt từ đầu map thì khoảng 35 Ngọc, vừa đủ mở chiêu E của Quạt (33).

### Lối phụ: Hẻm xương
Từ mép tây bắc Bãi xương lớn → (86; 137) 22 × 17 m → nhập lại ở **Chân vách**, tức là *trước* bài 4. Qua hẻm ~79 m, đường chính ~29 m.
- 3 Bọ hung + rương trên bậc cao 4 m (chưa dựng; đường lên bậc phải nghĩ lại vì hố không phun nữa).
- Vào được từ cả hai đầu, nên đi đường chính rồi vẫn ngó thấy và quay vào.
- (Bản 3 cho hẻm nối thẳng tới Sông cát, làm người chơi bỏ qua cả Vách tầng → đã bỏ.)

### Khu 3. Vách tầng – bài 4
Chân vách (128; 137) → tầng 1 +4 m (126; 119) → đỉnh +8 m (122; 101)
- **Cảnh:** vách đá nhiều lớp, chân mỗi bậc có sẵn một cột lốc cát.
- Bước vào lốc là lên bậc trên trong khoảng 1 s. Không quái, không hố, không phải mở khóa gì (góp ý 26/12): đoạn nghỉ sau Bãi xương.
- **Đạt được:** đỉnh vách là chỗ nghỉ, camera lùi xa nhìn thấy sông cát phía trước và cơn bão lớn ở chân trời.

### Khu 4. Hầm dài (đã dựng, 27/12)
Góp ý: đơn giản, ưu tiên giải đố, không lồng nhiều cơ quan; hố cát giữ nguyên công dụng; lối xuống hầm khác hẳn cát lún; **bỏ trò chọn đúng hố**; hầm phải dài và có quái phải quạt đập tường mới đánh được.
- **Cửa hầm (rút ngắn 28/12):** góp ý: đoạn trên mặt đất quá dài → bỏ hẳn bãi năm hố, cơn bão có rương và con đường nối. Cầu thang đá đặt ngay trên đỉnh vách, dưới chân tháp canh: cột lốc thứ hai đưa lên là thấy cửa hầm trước mặt, cách ~5 m, đi chưa tới 2 giây. Trụ hồi sinh nằm cạnh cửa.
- **Hầm dài (dưới đất, không hố, không bão, không cửa khóa):** sảnh → **phòng 1, học:** hai quái thường, con đầu đứng thẳng hàng với cột, quạt một nhát từ lối vào là trúng cột và choáng → **phòng cột, luyện:** ba quái thường (nhánh phụ phía tây có rương 6 Ngọc) → **phòng nghỉ** (bày lại 28/12): trụ hồi sinh một mình sát vách bắc, lều + bếp lửa + bình máu gom ở góc đông bắc, giữa phòng trống, một đuốc ở cửa ra và bộ xương báo nguy hiểm; không cây cỏ; không quái trong 14 m → hành lang → **phòng cuối, tinh anh:** bốn cột để đập, rương vàng 12 Ngọc đậy miệng gió → lốc đưa lên gờ +12 m.
- **Luật của tinh anh:** che kín cả người nên chặn mọi đòn (số 0 xám + hình khiên). Quạt chỉ đẩy lùi. Bị quạt đập vào hòm đá / cột (vách hang không tính) → choáng tối đa 4,5 giây, lúc đó một nhát mất một trong ba ô máu; mất ô hoặc hết choáng thì che lại.
- **Thú đội sọ – luật mới (28/12, thay cách đập vào cột):** không gì xô đẩy được nó (quạt, lốc, búa, vật văng, kể cả khối cát phản). Giáp chặn mọi đòn. Chỉ có một cách: **quạt phản khối cát nó bắn** → cát bay về trúng nó → chữ CHOÁNG!, giáp bung tại chỗ 4,5 s, lộ lõi trên lưng → một nhát vũ khí nào cũng mất một ô → nó về giữa phòng bắn tiếp. Ba ô thì hạ. Phải vung một nhát đúng lúc: nghỉ tay ≥ 0,22 s trước đó (`REST_BEFORE`), đo được cửa sổ 0,3–0,45 s sau khi bắn ở cự ly 5–6,5 m, chưa kể 1 s nó hút cát báo trước. Bấm quạt liên tục thì cát vỡ trước mặt: không mất máu, không choáng (bot bấm bừa 90 s không trừ được ô nào; trước khi có luật này thì thắng trong 9 s). Không cần vật trong phòng nên sân để trống.
- **Tinh anh đi lại (sửa 28/12):** mỗi lúc chỉ nhắm một chỗ đứng: bước về phía Foxy tới khi còn cách ~5,5 m nhưng không rời giữa phòng quá 2,5 m; Foxy áp sát thì đứng vững. Tầm bắn 12,8 m, phủ mọi góc phòng. (Bản cũ: tầm 7 m, luật đuổi theo và luật về giữa phòng tranh nhau → Foxy đứng góc là nó giật tại chỗ, không bắn.)
- **Tinh anh (27/12, luật choáng thay 28/12 – xem dòng trên): Thú đội sọ** `DesertSkullBeast` – đầu đội sọ sừng cuộn, lưng giáp xương xếp lớp, sống lưng rỉ sáng hổ phách. **3 ô máu**, cỡ 0,78 (cao ~2,1 m, thấp hơn Foxy). **Luật:** giáp chặn mọi đòn; quạt chỉ đẩy trượt (giáp hé, lõi le lói – gợi ý bằng hình), một nhát ~6 m (`fan_push_scale` 1,2). Quạt đập nó vào **vật thể** (group `armor_breaker`; vách hang thì không, chỉ trượt + tung bụi) thì giáp bung tối đa 4,5 s, lộ **một lõi hổ phách lớn** giữa lưng (đập như tim, quanh lõi nứt sáng, sao quay quanh đầu) = điểm yếu, vũ khí nào đánh cũng ăn; đang bung thì không cộng dồn choáng. **Một nhát bất kỳ vào lõi mất trọn một ô**, nó khép giáp ngay, ghì đất chạy về giữa phòng, bắn một phát rồi mới quạt được tiếp – nên ô nào cũng đủ nhịp né → quạt vào cột → đánh lõi. Mất ô thứ ba thì hạ. Cú đập không trừ máu.
- **Hai kiểu trúng đòn phải khác hẳn nhau:** trúng giáp = tiếng leng keng đục, tia lửa xám, số 0 xám kèm khiên, khựng ngắn; trúng lõi = tiếng nứt pha lê + cú thịch, lõi lóe trắng, mảnh hổ phách, số vàng cam to hiện hai bên lõi, khựng sâu hơn. Quái khác muốn dùng thì khai `hit_feel()` (&"block" / &"weak") cho `CombatFeelVfx`.
- **Ghì đất (mọi quái, `ForestEnemy.is_braced()`):** đang choáng thì gió Quạt không đẩy đi được, vẫn mất máu; quái bẹp xuống, rung, tung bụi. Muốn quạt quái xuống hố / vào vật thì quạt lúc nó chưa choáng.
- **Phòng cuối (28/12):** không theo chủ đề nào (người dùng chọn, sau khi xem ba kiểu hang ổ / sân đấu / phòng mộ): hai đuốc ở cửa, một cột gãy, hai tảng đá, một cụm bình gốm, tất cả sát mép. Trụ cát sát mép đông (361,2; 101), rương đứng cạnh nó về phía nam (361,4; 104,8). Vòng trống giữa sân ~12 m (trước ~8 m), quanh chỗ con thú đứng 6 m không có vật nào.
- **Đòn đánh: Gầm cát, dạng bắn (27/12, người dùng chọn; bỏ đòn húc)** – há miệng hút cát trên nền vào (0,2–0,9 s), ngả người ra sau, quăng đầu bắn một khối cát nén bay thẳng, bị giật lùi rồi gục đầu thở. Khối cát trúng Foxy thì **cuốn Foxy đi** tối đa 7,5 m: đập vào vật thì mất 14 máu + choáng 0,9 s, sau lưng trống thì chỉ mất 6. Lướt ngang / núp sau cột là thoát. **Quạt trúng khối cát thì cát bay ngược, hất chính nó** (mạnh hơn nhát quạt thường), sau lưng nó có vật là bung giáp. Đang vung quạt về phía khối cát thì tính là đỡ được; 0,22 s đầu khối cát chưa trúng ai để đứng gần vẫn kịp. Code: `skull_beast_shot.gd`, shader `desert_sand_ball` / `desert_sand_stream`.

### Khu 5. Nhảy đá trên vực bão (đã dựng, 29/12)
Trên gờ +12 m, từ chỗ trụ cát cuối hầm khu 4 đưa lên (108; 85,6) tới bờ có giếng (111,5; 52,6). Đoạn giải trí sau hầm dài: chỉ nhảy, không quái, không cơ quan. Người dùng chọn thay cho bài "bão chặn trên thì đi bên dưới" (bản Miệng giếng) và bản né luồng cát (bỏ vì giống Sóng sương ở Rừng đêm).
- **Gờ phía nam (cả map, 29/12):** cao ~2–2,4 m, dốc đứng, có bóng đổ dưới chân để nhìn là biết không nhảy ra ngoài được; độ dốc gần bằng tia nhìn camera nên gần như không che Foxy (`SOUTH_RIM`, `SOUTH_RIM_W` trong builder).
- **Cảnh:** khe vực chạy bắc – nam, dưới chân ~4 m là **bão cát chảy từ bắc xuống nam**, cùng ảnh bụi, màu, tốc độ với bão khu 1, tách qua hai bên cột đá, sẫm dần sát vách (`StormGorge`, `desert_storm_gorge.gdshader`, lưới `desert_remake_gorge.res`).
- **Vách đá chặn lối tắt:** bờ đông giữa bãi đáp và bờ có giếng là vách đá liền, không đi thẳng lên được, phải vòng qua các cột đá bên trái.
- **Tuyến chính – chữ C lệch, 6 bậc:** từ bãi đáp bên phải nhảy ngang sang trái → đi từ dưới lên trên, các bậc so le không thẳng hàng, to nhỏ hơi khác nhau, nằm giữa lòng vực → vòng sang phải tới bờ có giếng. Khe mép tới mép 3,8–4,4 m: nhảy thường là qua, không cần lướt.
- **Bệ đá** (`StepPillar`, 3 dáng lớn + 1 dáng nhỏ, dựng lại 30/12): khối đá liền cùng màu với vách vực, mép trên vỡ không đều, có góc sụt, thân gãy thành mảng dọc, chân có tảng vỡ tựa vào; mặt trên cát đọng loang lổ. Va chạm bám đúng đường viền đá. Cao thấp lệch nhau tối đa 0,85 m, bốn bệ nghiêng 6–8° xuôi gió, còn lại 0–2°; đứng yên, không trượt.
- **Trang trí nhẹ** (30/12, người dùng chọn thay cho lều, tượng, bộ xương): vải rách bay theo gió + dây thừng quấn ở mép nam bệ 2, 4, 5; hai sợi dây cũ căng từ bệ 3, 4 sang vách có vải mắc; vài đống dây bung và một mảnh vải ở các bãi. Tất cả chỉ là hình, không va chạm (`DECO_5`, `ROPES_5`, `TATTERS_5`, `RopeSpan`).
- **Nhánh phụ – 2 bậc nhỏ (bán kính 1,3 và 1,5 m) sang khu đất riêng khoét vào vách tây:** rẽ từ bậc 2, qua hai bậc nhỏ là tới khu đất ~12 × 9 m có rương bạc (6 Ngọc); lấy xong nhảy ngược lại hai bậc đó về tuyến chính. Trên bậc đá không đặt gì để không vướng chân (người dùng chốt, sau khi thử rương đặt trên bậc).
- **Bất ngờ cuối đoạn** (`StepCollapse`): vừa chạm bờ bên kia là lưu điểm hồi sinh, rồi bậc đá cuối nứt, rung và đổ sập xuống bão (~1,6 s), chìm mất hẳn, không để lại gốc đá. Không zoom / lia camera, không lời thoại, không khóa điều khiển.
- **Ngọc dẫn đường:** bậc 1, 3, 5, bậc phụ 1, miệng giếng.
- **Rơi:** bị bão cuốn về phía nam → màn tối → trụ hồi sinh gần nhất, không mất máu (luật hố cát).
- **Bờ bên kia:** trụ hồi sinh, giếng vành đá ánh xanh ngọc xuống khu phố ngầm.
- **Thời gian:** bot nhảy cả tuyến 10–11 s; người chơi lần đầu ước tính 30–60 s.

  ![Khu 5 – Nhảy đá trên vực bão](2026-12-25-desert-remake/khu-5.jpg)

### B. Phố mái nhà (ngầm, khu hầm cuối) – bài 7 (đã dựng, 30/12)
~165 × 38 m, x 276..444, z 0..42 · ![](2026-12-25-desert-remake/khu-ham-mai-nha.jpg)
- **Cảnh:** khu phố đá cổ chìm trong **cát lún**, đi trên mái nhà. Lòng hầm ghép từ mảng góc vuông lẫn góc tròn, có mỏm đá nhô ra; ba hang ngắn uốn cong, hai đầu lệch nhau.
- **Nhà:** phế tích đá xây (ảnh đá thật, vữa bong, góc sụp lòi xà gỗ), mỗi căn xoay một hướng. Không vòm tròn, mái hiên sọc hay mặt mái lát đá đều – người dùng chê giống bậc thềm, rồi hoạt hình.
- **Luật:** rơi xuống cát là chìm → trụ hồi sinh gần nhất, không mất máu. Cả map: nhảy / rơi từ trên cao xuống nền không mất máu (`fall_damage_height` 999). Quạt quái nhỏ về phía mép (≤ 4,5 m) là văng xuống cát = hạ; quái tự đi / lao đòn thì dừng ở mép.
- **Cụm 1 – làm quen:** ba mái, một Bọ hung.
- **Cụm 2 – dòng cát đầu tiên:** cát từ trên cao tràn xuống một vách đá liền ở phía bắc (không hốc, không miệng phun – người dùng chê tinh anh đứng quạt sóng, rồi miệng gió xây và hốc đá). Lúc nghỉ chỉ rỉ mỏng; tới lượt thì chảy dày dần 0,8 s, cát ứ ra 0,8 s, rồi đổ ào qua khe 9 m/s; nhịp 4 s. Đứng trên mái luôn an toàn; đang nhảy mà cát tới thì bị cuốn xuống, không mất máu. **Độ khó vừa phải** (người dùng chốt): nhảy bừa dính khoảng 1/5 số lần. **Trụ cát** trên tháp đá giữa hai nhà đưa lên mái cao (hai quái) → mái gỗ mục → hang 2. Nhánh phụ phía nam có rương.
- **Vách cát tràn là một phần của vách hầm** (`SOLID_B`, `fall_cliff()`): đầu vách quành góc chui vào vách hầm, mặt trên chìm vào bóng tối. Đứng trên mái cao nhìn ngang vẫn phải là khối đá đặc.
- **Trụ cát lên mái cao:** đặt trên một tháp đá cụt nhô khỏi cát giữa hai nhà, cao vượt mái cao để thấy từ xa; nhảy sang là được đưa lên. Người dùng chê trụ cát đặt trên mái là vô lý; đã thử gió xanh ngọc thay cát nhưng nhìn không tự nhiên → giữ trụ cát.
- **Cụm 3 – ba dòng cát** to nhỏ, trước sau khác nhau trên cùng một vách, đổ lần lượt trái → phải cách nhau 1 s, nhịp 4 s; giữa là một mái nhỏ và một mái gỗ mục (mọi mái đều đứng cố định – kiểu sập rồi mọc lại người dùng đã bỏ 31/12). Nhánh phụ: trụ cát (cũng trên tháp giữa hai nhà) lên mái cao có rương.
- **Hang 1, 2, 3:** chỗ nghỉ, có trụ hồi sinh, không quái, không bẫy; hang 3 dài nhất, có bếp lửa, bình máu.
- **Cụm 4 – cao trào:** mái đền lớn (cùng kiểu phế tích với các nhà, đá lát cũ lộ từng mảng giữa đất cát), hai đợt ba quái cách nhau 3 s → rương (8 Ngọc) → cát lấp cầu thang rút xuống, theo cầu thang đá lên mặt đất (khu 6).
- **Tạm:** khu sau chưa dựng nên trụ cát đưa về bờ khu 5.
- **Code:** `Rooftop`, `SandSea`, `SandFalls` (`components/desert/`); hình nhà `ruin()` / `ruin_crack()`, vách cát tràn `fall_cliff()` trong `build_remake_kit.py` + `desert_ruin.gdshader`; bố cục `SEAS_B`, `SPURS_B`, `CAVES_B`, `ROOFS_B`, `FALLS_B` trong builder. Kiểm tra: `desert_remake_autotest.gd -- mai`, `-- mai2`.

### Khu 6. Sân Nhân Sư – bài 8 (đã dựng, 31/12)
Tâm sân (196; 30), nằm ở mức 0, tách hẳn khu 3 và khu 5.
- **Đường vào (người dùng yêu cầu 31/12, "làm đường đi 1 đoạn"):** cuối hầm là cầu thang đá ở giữa mép bắc mái đền, cùng mẫu với hầm khu 4 (người dùng yêu cầu, thay trụ cát), đá xây cùng chất với mái đền, nằm lọt vào khe vách giữa hai mỏm đá, một đuốc bên phải (làm lại 31/12 vì bản khối đá xếp chồng bị chê xấu, thiếu tự nhiên). Cát lấp bậc tới khi mở rương mái đền thì rút xuống. Lên tới miệng cầu thang (219; 61) ở góc đông nam, đi được cả hai chiều, từ đó đi ~50 m theo đường lát uốn
  dưới chân vách (cột, bia, tượng, cờ ngọc lam ở mép bắc; 3 Ngọc dọc đường), qua trụ hồi sinh (186; 51) rồi mới vào sân. Không có quái: đoạn nghỉ trước tinh anh.
- **Đường ra (31/12):** đường lát từ mép tây sân qua hai hàng cột, hai tượng canh, vào khe núi tới (150; 21). Lúc đánh nó nằm trong vành bão: không thấy, đi ra
  thì bị thổi về. Hạ Nhân Sư → bão tan 3,5 s → đường lộ ra, đi tiếp ngay, không cổng khóa, không lia camera. Khu 7 nối tiếp từ cuối khe núi.
Thay cho Thung lũng bão + cổng khóa (cần dòng cát và hầm C, cả hai đã bỏ).
- **Cảnh (làm lại 31/12, "sân đền tròn cũ của Nhân Sư"):** khoảng lặng ~28 × 27 m giữa **mắt bão** (`SandStormZone.eye`), chạy ra hướng nào cũng bị gió
  đẩy về, không mất máu. Lòng chảo quanh sân rộng 57 × 47 m để camera lùi xa cũng không thấy vách; cát tan trước khi tới chân vách (`WALL_GAP`).
  Nền tròn bán kính 10 m có viền đá; bệ tròn thấp giữa sân là chỗ Nhân Sư đứng. **Điểm nhấn:** tường đền cao 5,9 m chắn bão ở đầu bắc, treo hai dải cờ
  ngọc lam, mặt trên phẳng cho Nhân Sư bay lên. Hai tượng Nhân Sư nằm canh lối vào. Bốn cột đứng và hai cột đổ nằm **ngoài** vành sân
  (người dùng: cột trong sân nhìn vướng). Trong vòng đánh không đặt đồ trang trí.
- **Không vật nào xuyên nhau (người dùng yêu cầu 01/01/2027, rà cả các khu trên mặt đất):** cột, tượng, cờ đứng hẳn trên đất, cách vách và cách vành sân; đã bỏ tượng cạnh trụ hồi sinh,
  cột đổ ở đường vào, góc tường cát phía bắc và một đống xương ở khu 2 vì không có chỗ đặt tử tế. Cây, đá rải có bước lọc `_clean_decor` (cắm vào vách / vật khác thì xê ra hoặc bỏ). Kiểm tra: phần `props`.
- **Tinh anh chết kiểu Bướm đêm (người dùng yêu cầu 01/01/2027):** Thú đội sọ và Nhân Sư gục tại chỗ, thân trắng dần lên rồi tan thành đốm sáng bay lên (`ForestEnemy.purify_to_light`), không chìm vào cát nữa.
  Bọ hung, Rắn cát giữ kiểu quái thường (lóe trắng, chạy đi, thu nhỏ). Kiểm tra: phần `chet`.
- **Sóng chào (người dùng yêu cầu 01/01/2027):** lúc đầu Nhân Sư đứng sẵn trên tường bắc. Foxy qua khỏi hai tượng, tới mép nền sân (cách giữa sân 11,5 m) thì đứng lại, camera lia
  tới Nhân Sư (0,8 s) xem nó quạt một sóng, rồi trôi theo sóng về Foxy; camera vừa về tới thì sóng cũng vừa tới (còn ~4 m) → game dừng ngay, Destina nhắc nhảy. Cả cảnh ~4 s.
  Sóng qua rồi nó lao xuống giữa sân, vào trận. Chỉ lia + nhắc lần đầu trong một lượt mở game; vào lại thì camera chỉ lùi ra, vẫn có sóng chào.
- **Tinh anh thứ hai – Nhân Sư** (`DesertSandSphinx`). **Đòn thường dưới sân: VỒ (01/01/2027, người dùng yêu cầu** "1 cái đánh thường ở dưới sân và đánh sóng cát trên
  tường thôi"; thay ba sóng cát nhỏ dưới sân vì "hơi chán và bị lặp lại"). Xoay mặt về Foxy bằng bước chân → rình 0,84 s (hạ ức, xòe cánh, lắc mông, nén người; khóa hướng
  0,1 s cuối) → vồ tới chỗ Foxy vừa đứng (3,5–9,5 m, không ra khỏi sân), trúng mất 14 → đuối sức 1,5 s → gượng dậy 0,5 s. Né bằng chạy ngang hoặc lướt.
  Đánh lúc nào cũng mất máu, lúc nó đuối thì gấp đôi; không gì đẩy được nó. Thanh máu thường trên đầu, **420 máu** (bot tay trung bình: Quạt ~51 giây, Kiếm ~33 giây).
- **Bay lên tường:** **một lần** cả trận, lúc máu còn 50% (người dùng chốt 01/01/2027, trước là hai lần; đánh mạnh mấy cũng dừng đúng mốc). Nó bay lên tường bắc,
  miễn sát thương, thổi **3 lần** xuống sân, mỗi lần **một sóng dài vừa bề ngang nền sân** (~25 m ngang giữa sân;
  bản 44 m bị chê to quá) quét từ tường tới cửa, khác hẳn đòn vồ dưới sân. Chỉ nhảy hoặc lướt qua được. Sóng 9,5 m/s,
  cách nhau 1,8 s. Đã bỏ kiểu hai tia / hai lớp sóng. Hết thì đáp xuống giữa sân, thở dốc 3,2 s. Trong lúc này camera lùi ra, nhìn cố định vào sân
  (`Foxy3D.camera_watch`). Số liệu: `WALL_ROUNDS` trong `desert_sand_sphinx.gd`.
- **Đã bỏ (31/12):** quạt Nhân Sư đập vào cột đá cho khuỵu, cùng câu hướng dẫn của nó – người dùng thấy "không cần thiết". Quạt không đẩy được nó. Bốn cột giờ chỉ là cảnh.
- **Động tác quạt (01/01/2027, chỉ trên tường):** thu mình → chồm lên giơ cánh, khựng lại → quật cánh xuống sát đất, **sóng ra đúng lúc cánh chạm đất**. `_swing`, `_lean`.
- **Hoạt ảnh vồ (01/01/2027):** dựng bằng khung xương, từng bộ phận cử động riêng (chân bám đất bằng IK, lưng uốn, cánh và đuôi trễ theo thân, không lọt sàn):
  `tools/build_sphinx_rig.gd` → nướng bằng `tools/build_sphinx_moves.gd` (chạy headless được) → `sphinx_moves.res`. Bản chỉ nghiêng cả khối thân bị chê "giả".
  Hình chạy theo nhịp màn hình (`_process` trộn giữa hai bước vật lý): để clip tự chạy thì màn 144 Hz nhìn giật.
- **Model:** `build_remake_kit.py` (`court_*`, `statue_plinth`) → `tools/build_desert_court_props.gd`.
- **Hướng dẫn (Destina, mỗi câu một lần):** sóng chào tới gần → "Bấm Space nhảy qua sóng cát!".
- **Hạ xong:** bão tan hẳn, lộ đường ra phía tây; rương bạc mở được (10 Ngọc). Đã bỏ trụ cát tạm đưa về khu 5. Đi tiếp là khu 7.
- **Đã bàn và bỏ (31/12):** ba bài né (sóng, bổ nhào, Quang Pháo sau trụ đá), ném khối cát để quạt phản, thanh máu boss – người dùng muốn đơn giản;
  cột nứt đổ đè, đụn cát lóa mắt, hố cát trước bệ, rũ từng cánh, vải quấn cánh, cánh làm khiên, bay rồi quạt rơi.

### C. Hầm trú bão – đã bỏ (30/12)
B là khu hầm cuối.

### Khu 7. Đường lên Kim Tự Tháp – trận tổng hợp, khu cuối trước boss
Người dùng (02/01/2027): "khu này sẽ là nơi đánh quái tổng hợp và cũng là nơi cuối trước khi vào scene boss"; sau khi chơi bản một bãi: "dài hơn 1 tí và phân bổ lại mấy quái và đường đi sao cho tăng tiến theo pacing. Nhớ bố trí cả các phần thưởng trong game".

![Sơ đồ khu 7](2026-12-25-desert-remake/khu-7-so-do.png)

- **Dạy:** không có gì mới. Người chơi dùng lại mọi thứ đã tập: quạt quái xuống hố, quạt vào vật cản, né Rắn cát.
- **Nhịp:** ba bãi lớn dần, mỗi đợt đông hơn đợt trước (3 · 3, 4 · 5, 6; cả khu 21 con), xen giữa là đoạn đường ~15 m không quái có quà.

  | Chặng | Quái | Có sẵn để dùng | Quà |
  |---|---|---|---|
  | Đường vào | không | trụ hồi sinh | 2 Ngọc |
  | Bãi đầu (22 × 17 m) | 3 Bọ hung | 1 hố, 1 xương rồng | rương gỗ 4 Ngọc; 2 Ngọc trên đường đi tiếp |
  | Bãi giữa (25 × 21 m) | 1 Bọ hung + 2 Rắn cát → 2 + 2 | 1 hố, 1 xương rồng | rương bạc 8 Ngọc ở góc xa, bình máu |
  | Chỗ nghỉ | không | trụ hồi sinh (hồi đầy máu) | 2 Ngọc |
  | Sân lớn (31 × 25 m) | 3 Bọ hung + 2 Rắn cát → 3 + 3 | 2 hố, 2 xương rồng | bình máu ở mép sân |
  | Thềm Kim Tự Tháp | không | trụ hồi sinh | rương vàng 14 Ngọc, 1 Ngọc |
- **Luật:** như khu 1 và khu 2. Quái bị quạt xuống hố là hạ; quạt vào xương rồng hoặc vào nhau thì choáng; Foxy rơi hố thì về trụ hồi sinh, không mất máu. Không cổng khóa giữa các bãi.
- **Hạ hết quái sân lớn:** trụ cát ở mép bắc tự mọc, bước vào là lên thềm (+4 m). Không công tắc, không lia camera.
- **Thềm:** camera lùi nhẹ (1,45 lần) để thấy cả mặt tiền.
- **Cửa boss:** đi vào lòng cửa là sang thẳng `pyramid_boss_room.tscn` (một chiều, giữ máu và vũ khí).
- **Cảnh đáng nhìn:** mặt tiền Kim Tự Tháp bậc thang, cổng hai tháp treo cờ ngọc lam, đĩa mặt trời có cánh, hai tượng Nhân Sư nằm canh.
- **Đã dựng 02/01/2027.** Bot chơi thử: bãi đầu ~11 giây, bãi giữa 21–33 giây, sân lớn 53–75 giây, còn 85–100 máu ở mỗi bãi. Chưa thử trên điện thoại.
- **Chưa dạy ở khu nào:** đòn Quang Pháo giết ngay của Pharaoh.

# Đường chính và lối phụ
**Đường chính:** 1 → A → 2 → 3 → 4 → 5 → B → 6 → 7. Nhận ra bằng **đường lát đá** và giếng có vành đá nằm ngay cuối đường.
**Lối phụ chỉ cộng thêm, không bao giờ thay thế.** Không lát đá, có rương, nhập lại đường chính **trước bài học kế tiếp** và **không ngắn hơn**
đường chính. Mỗi khi thêm lối phụ phải kiểm tra: rẽ vào đó có mất bài học hay trận đánh nào của đường chính không?
1. Bãi xương → Hẻm xương → Chân vách.

**Không còn cổng khóa:** Thung lũng bão (khu 6 cũ) đã bỏ 31/12.

# Phần 4 – Cảm giác thành tựu
Phần thưởng chính là **làm được điều vừa nãy còn không làm được**, kèm một cảnh đáng nhìn ở cuối mỗi khu:

| Khu | Cảnh |
|---|---|
| 1 | Tưởng chết, hóa ra tìm thấy một thành phố |
| A | Bay vọt lên bên kia cơn bão |
| 2 | Con quái cuối rơi hố, các hố cùng phun cát ăn mừng |
| 3 | Đỉnh vách, nhìn toàn cảnh |
| 4 | Qua được bãi bảy hố sát bão |
| 5 | Dám nhảy xuống, gặp cả khu phố |
| B | Cả thành phố đổi chiều vì một cú vung Quạt |
| 6 | Hai dòng cát rút đi, giếng cổ hiện ra giữa cơn bão |
| 7 | Lên thềm, cả mặt tiền Kim Tự Tháp hiện ra |

Ngọc sa thạch vẫn rơi từ quái, bình gốm và 3 rương phụ như mọi map, **không gắn mốc học kỹ năng**. Tổng cả map không vượt mức 176 hiện tại.

# Phần 5 – Số liệu
- Kích thước ~140 × 185 m, đi từ nam lên bắc. Bãi đánh nhỏ nhất 18 × 16 m.
- 24 quái trên đường chính + 3 ở Hẻm xương (GDD ghi ~22 cho cả map, nên nửa lăng mộ phải ít quái).
- Ước tính **~10 phút** chưa tính miniboss: đi bộ ~255 m, cưỡi cát ~77 m, 8 s mỗi quái, 30 s thử / hiểu mỗi khu. Chưa chơi thử.
- Mọi hố cách checkpoint trước nó ≤ 32 m.

# Phần 6 – Để lại cho người dựng
- **Dùng lại:** `FallDeathFx` + `Level.fall_to` (thêm kiểu "sand"), `PlayerHealth.drain` (không hút chết),
  `apply_player_slow`, `MechanicLesson` (câu nhắc của Destina), `CameraFocus`, `AmberPickup`.
- **Làm mới:** hố / giếng, dòng cát (đổi chiều được), vùng bão, hoạt ảnh bị hút (gửi người dùng xem trước), vật trôi theo cát.
- **Phòng ngầm nằm cùng scene**, đặt lệch ngoài rìa map; đoạn rơi trong cát che lúc chuyển chỗ → không có màn tải.
- Giữ đường dẫn `levels/desert/desert.tscn` và màn boss `pyramid_boss_room.tscn`.
- **Điện thoại là ưu tiên:** bão là vài lớp mặt phẳng nhiễu lấy từ ảnh, không đọc bộ đệm độ sâu / màn hình.
- Camera thấy ~15 m phía bắc, ~7 m phía nam, ~13 m hai bên: thứ cần thấy của mỗi bài phải lọt khung này.
- "Bão lớn ở chân trời" ở đỉnh vách phải làm bằng lia camera, vì góc nhìn thường không thấy chân trời.

# Phần 7 – Làm thử trước khi dựng cả map
Khối thô, ba bài khó nhất: **bài 1, 2 (khu 1 + A)**, **khu 5 (nhảy đá)**, **bài 7 (B)**. Đạt khi người chưa chơi:
- Khu 5: hiểu ngay phải nhảy qua các cột đá, rơi xuống bão là hỏng.
- Tự tìm ra việc đổi chiều dòng cát ở B trong 60 s.
- Không băng qua được bão bằng lướt / nhảy.

Và trên điện thoại, đứng cạnh bão vẫn giữ 30 FPS.

## Bản chơi thử khu 1 → phố ngầm A → khu 2 → khu 3 → khu 4 (25–26/12/2026)

- Scene: `levels/desert/desert_remake.tscn` (mở rồi F6 – luôn chơi lại từ đầu). Map Sa mạc cũ `desert.tscn` không đổi.
- Dựng bằng `tools/build_desert_remake.gd` (File → Run, trong editor) – GHI ĐÈ scene; bố cục là các bảng ở đầu `tools/desert_remake_builder.gd`.
- Cơ chế ở `components/desert/`; mọi số chỉnh cảm giác là `@export` trong Inspector:
  - `SandPit` (hố thường / giếng xuống): `escape_time` 1,5 s, `pull_edge` / `pull_core`, `lift_height` 8 m, `spout_time` 3 s, `fan_reach` 2,6 m, `fill_after` 3, `fill_time` 8 s.
  - `SandSinkArena` (bãi khu 1 tự lún), `SandStormZone` (`push` 11 m/s khi cách chỗ vào `push_depth` 10 m, tối đa `push_max` 17; sau `grace` 2 s mạnh thêm `push_grow` 2,2 m/s mỗi giây, mất 3 máu mỗi 0,6 s).
- Hình bão và cột cát (làm lại 25/12 theo góp ý: "như các khối đám mây đi quanh nhau", rồi "nhìn tự nhiên hơn"): không dùng cụm bụi có khối, không dùng nét kẻ sắc như tóc / mưa.
  - Bão (`SandStormZone`): màn bụi mềm đi xuyên 7 lớp mỏng (`desert_storm_veil`, điện thoại 4 lớp), dáng bụi lấy từ ảnh mô phỏng `dust_smoke.png` (`tools/build_dust_smoke.py`), đậm nhạt theo từng cơn giật, rìa loang ra ngoài vùng tính khoảng 6 m; đốm hạt mờ (`desert_storm_grain`); cát trườn sát đất (`desert_storm_ground`). Cờ (`desert_storm_cloth`) và cây cỏ trong / sát bão rạp theo gió. Thổi dọc trục +Z của node, đặt trong khe núi để gió có đường vào, đường ra. Chỉnh `speed`, `grains`.
  - Cột cát, cát rơi (`SandFx`): tia (`desert_sand_jet`), hạt bay theo quỹ đạo ném (`desert_sand_spray`), bụi mỏng ở chân (`desert_dust_burst`). Ảnh tia `sand_flow.png` sinh bằng `tools/build_sand_flow.py`.
  - Hố và giếng (25/12, góp ý "bên ngoài cái hố nhìn cho hợp lí"): vành giếng = đá cong xếp khít cùng màu gạch lát, vòng đá lát chìm ngang nền, 2 khối sụt cho cát tràn vào lòng giếng, cát vun quanh chân (`ancient_well_rim` + `Drift`, shader `desert_sand_drift`; dựng bằng `build_remake_kit.py` → `build_desert_remake_props.gd`); mặt cát trong giếng tụt sâu 0,85 m. Hố thường = phễu dốc thẳng, mép lở không tròn đều, cát sụt từng bậc trôi về tâm (`desert_sand_pit`, `cone` 1). Tránh kiểu xoáy bóng 3 cánh. Phân biệt: có vành đá = xuống phố ngầm, hố trơn = về checkpoint.
  - Thử từng khu (chỉ khi chạy từ editor): bấm **F1** lúc đang chơi, hoặc chọn `start_at` ở node `DebugStart` rồi F6 (trả về "Không" trước khi commit). Danh sách khu ở `_build_debug_start` trong `tools/desert_remake_builder.gd` – dựng khu mới thì thêm vào đó.
  - Map này đang **tắt lưu tiến trình** (26/12, để thử bằng DebugStart): `save_progress` = false ở node gốc. Xong map thì bật lại trong builder.
  - Đường lên = `SandVortex` (`Gameplay/PhoNgam_A/Loc_LenKhu2`, `components/desert/sand_vortex.gd`). Đặt `sources` = đấu trường / cơ quan của phòng (node có `is_on`) thì xong là lốc tự mọc; để trống thì mọc khi Foxy xuống tới phòng. Chỉnh: `delay` 0,8 s, `height`, `catch_radius`, `pull`. Hình lốc kiểu vẽ tay (góp ý 25/12 "đẹp và hài hòa với phong cách game hơn"): mảng màu lớn 3 sắc quấn xoắn, lòng phễu tối, dải gió thuôn, đá vụn low-poly – không dùng vệt hạt mảnh; shader `desert_vortex*`, dáng chung ở `desert_vortex_shape.gdshaderinc`. Mọi cột cát (hố phun, miệng giếng, dòng cát rơi từ trần – `SandFx.spout` / `falling_column`) dùng cùng kiểu: shader `desert_sand_jet` (ngọn toác thành lưỡi cát) + `desert_sand_clods` (cục cát văng). Góp ý sau đó "bớt hoạt hình tí": ranh màu mềm, mép tan thành hạt (`desert_sand_grain.gdshaderinc`), thêm hạt mịn + bụi mỏng; giữ dáng và bảng màu của game. Bốn kiểu trước đã bỏ: giếng phun, bệ nâng, tấm chắn xoay, đống cát phải thổi.
- Khu 2, 3 (đổi 26/12): `SandPitLesson` (`Gameplay/Khu2/BaiHoc_HoCat` – một con quái tự chạy qua hố `Pit_K2a`); `SandVortex` với `always` và không có `target` = lốc có sẵn trên mặt đất (`Gameplay/Khu3/Loc_Bac1|2`). Đã bỏ checkpoint cạnh Bãi xương và ở lưng chừng vách.
- **Không khóa choáng quái (28/12, áp dụng mọi map):** choáng xong quái đứng vững tối đa 4 s (viền sáng báo hiệu đã bỏ theo góp ý; chỉ còn cái lắc mình lúc tỉnh): quạt không hất văng, không choáng lại, không ngắt đòn; nó đánh xong một đòn thì lại choáng được. Nhịp muốn có: quạt vào vật → đánh lúc choáng → né một đòn → quạt tiếp. Hố cát vẫn nuốt quái nhỏ kể cả lúc này. Bấm quạt liên tục không né: quái bị khóa ~34% thời gian (trước 83%), đánh trả 2–3 đòn / 15 s (trước 0–1).
- **Chỉ giữ địa hình lên hình (28/12):** góc nhìn từ trên xuống nên phần đất xa lối đi là phí. Lúc dựng, builder tính khung nhìn từ mọi chỗ Foxy đứng / nhảy tới (`_find_seen`, dùng `tools/mountain_visibility.gd`, tới màn 21:9, cộng phần đổ bóng vào khung) rồi bỏ phần còn lại: 44% lưới mặt đất, cây đá trên đó, và khối đất đen quanh phòng ngầm. Nhìn trong editor từ xa thấy map "cụt" là đúng. Chiêu R của Quạt kéo camera xa gấp đôi → có nền xa lưới thưa `Terrain_NenXa`, `far_ground.gd` chỉ bật lúc đó. Bão cuối (`STORM_2`) kéo lại gần: gờ trên ngắn đi 14 m. Đổi camera hoặc tầm vào bão thì sửa `STORM_REACH` / hệ số zoom rồi dựng lại, chạy `tests/desert_remake_view_check.gd` (đứng khắp map, đếm chỗ lộ nền; cần cửa sổ).
- Khu 4 (đổi 27/12): `StoneStairs` (`components/desert/stone_stairs.gd`, hai đầu trỏ `partner` vào nhau) + `SandTravel.walk_between`. Hầm dài = bảng `TUNNEL` (các hộp phòng / hành lang hòa vào nhau), `FOES_B1`, `PROPS_B1`, `OUT_4` trong builder; đất nằm phía nam chỗ đi được tự hạ thấp cho camera. Quái: `DesertMirrorMite.needs_slam` (mặc định tắt – map khác, Vô Tận giữ luật cũ) + `data/enemies/desert/variants_mirror_mite_tomb.tres` (240 máu).
  ![Khu 4 – cửa hầm trên đỉnh vách](2026-12-25-desert-remake/khu-4-bai-1.jpg)

  ![Khu 4 – hầm dài](2026-12-25-desert-remake/khu-4-ham-dai.jpg)
- Khu 1 (đổi 27/12): vật cản đều là `SandCactus` – `Go_1|2` (`mound` = gò đá + xương rồng) trong chỗ đánh, chìm theo cát khi bãi sập; `XuongRong_1|2` ở hai bên cửa bão. Quái bị Quạt đẩy được văng quá mép bãi một chút cho chạm tới hai cây ngoài. Cây là vật cản đứng yên: Quạt đẩy quái đập vào thì mất máu + choáng theo luật đập tường chung, không chữ, cây không co giật (góp ý 26/12); Foxy chạm không sao. Đợt 1 trồi lên xong, gió từ bão hất một Bọ hung vào cây làm mẫu một lần, camera lùi ra cho thấy (`SandStormAmbush.spikes`). Đã bỏ: bản trại đoàn buôn (góp ý: tối đa 2 vật, dễ hiểu) và bản rào cọc gỗ (góp ý: tự nhiên, đơn giản hơn).
  ![Khu 1, khu 2, hầm sau khi sửa 27/12](2026-12-25-desert-remake/khu-1-2-ham.jpg)
- Hầm: `Ruong` + `SandVortex.chest` (hai phòng: `CHEST_A`, `CHEST_B1`).
  ![Đẩy quái xuống hố](2026-12-25-desert-remake/day-quai-xuong-ho.jpg)
  - Mất máu trong bão không làm Foxy khựng.
- Khác với đặc tả khi đưa vào game: đứng gần tâm hố thì chìm nhanh hơn (khoảng 0,9 s); đi bộ vào bão được khoảng 5 m thì không tiến thêm được, lướt liên tục được khoảng 10 m.
- Khu 3 (dựng 26/12): chân vách (128; 137,5) → tầng 1 (126; 119) → đỉnh (122; 101,5), mỗi bậc cao 4 m (`TIERS`, `TIER_H` trong builder). Hố `Pit_K3_ChanVach`, `Pit_K3_Tang1` nằm sát chân vách.
  - Chỉ đường không dùng chữ: vệt cát bám trên vách ngay phía trên hố (`VetCat_*`, shader `desert_sand_drape`) + Ngọc sa thạch lơ lửng trên hố rồi tới mép bậc. Loanh quanh cạnh hố đầu 14 s mà chưa thổi thì hiện một câu nhắc (`SandPitHint`).
  - Mỗi tầng một checkpoint: rơi hố ở tầng nào về tầng đó. Lên đỉnh thì camera lùi xa (`SandLookout`).
  - Dải bão 2 dời từ lối vào khu 3 lên mép tây đỉnh vách, chặn lối sang khu 4 (chưa dựng).
  - Đồ nặng phải để cách chân vách ≥ 5 m kẻo thành bệ nhảy lên.
- Trang trí ngoài rìa, đợt 1 (26/12, đã duyệt): bụi cây `edge_bush` / `edge_bush_dry`, đá phân tầng `edge_rock_a` / `_b`, đất đá vụn `edge_rubble` (dựng trong `build_remake_kit.py`), thay `desert_shrub`, `desert_grass`, `sandstone_boulder`, `oasis_shore_rocks` ở phần rải. Rải thành cụm, chừa khoảng trống: bảng `CLUSTERS` + `_edge_clusters()` trong builder. Không va chạm; đá luôn nằm ngoài chỗ đi được.
  ![Trang trí đợt 1](2026-12-25-desert-remake/trang-tri-dot-1.jpg)
- Trang trí ngoài rìa, đợt 2 (26/12, chờ duyệt): xương rồng cột `edge_saguaro_a` (cao, đặt xa) / `_b` (thấp ≤ 2 m, sát mép được), cây lá nhọn `edge_agave`, cỏ lăn `edge_tumble` (đứng yên) + `edge_tumble_roll` (gốc ở tâm: lăn trong bão và quanh Foxy). Còn bản cũ: `cactus_prickly`, `cactus_cluster`.
  ![Trang trí đợt 2](2026-12-25-desert-remake/trang-tri-dot-2.jpg)
- Chưa làm: lời thoại, Hẻm xương, khu 5 trở đi.
- Kiểm tra: `godot --headless --fixed-fps 60 --path . --script res://tests/desert_remake_autotest.gd -- story|pits|lesson|storm|fight|sink|debug|cliff|nosave|slam|khu4`.
- Kéo / dời Foxy bằng tween thì gán vào `SandTravel.motion` để được dừng trước khi dịch chuyển – không thì ở màn hình 100 Hz trở lên Foxy bị kéo xuyên sàn phố ngầm.
