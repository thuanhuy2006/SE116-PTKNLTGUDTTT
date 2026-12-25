# Boss Vô Tận theo vũ khí – thiết kế ngắn (18/12/2026)

## Người dùng chốt
- Giai đoạn 1–4: vũ khí chọn ở đầu Giai đoạn quyết định Boss cuối Giai đoạn đó = Boss của màn vũ khí ấy thuộc về
  (GDD): Kiếm → Elderroot (Rừng) · Quạt → Pharaoh Khafra (Sa mạc) · Súng → Vua Đầm Lầy · Búa → Hỏa Long (Núi).
- Từ Giai đoạn 5: Boss ngẫu nhiên trong 4 Boss trên, có thêm quái thường đánh kèm.

## Thiết kế
- `EndlessRunManager`: bảng Boss theo loại (tên, scene), `WEAPON_BOSS`, `stage_boss` (lưu trong bản lưu lượt chơi).
  Chọn vũ khí → `stage_boss` = Boss của vũ khí đó; Giai đoạn ≥ 5 → rút ngẫu nhiên, không trùng Boss Giai đoạn trước.
  Vệ Thần Sa Thạch (Boss ngay trên sân) thôi nằm trong vòng – code giữ lại (test đặt `stage_boss` để thử).
- Màn chọn vũ khí ghi "Boss: <tên>" dưới mỗi vũ khí (Giai đoạn 1–4).
- `EndlessBossBridge` nối thêm Vua Đầm Lầy (`swamp_boss.tscn`, cùng `BossArena` như Elderroot) và Hỏa Long
  (`mountain_boss.tscn`): chỉnh máu / sát thương theo Giai đoạn + Đồng hồ quá giờ, tắt phần thưởng / đích cốt truyện,
  thắng → về sân nhận thưởng, thua → hồi sinh bằng Vàng / Tổng kết như Boss khác.
  Hỏa Long: `MountainBossController.endless_mode` – bỏ cắt cảnh mở màn, lời thoại, nạp lại màn khi thua, thưởng Đá
  hỏa tinh, lời thoại kết; giữ camera trận, 2 pha, sét lớn cuối trận.
- Lời thoại cốt truyện không phát khi đang trong lượt Vô Tận (`DialogueManager._allowed_here`).
- Máu Boss trong Vô Tận = máu ở màn × `EndlessBalance.boss_hp_<boss>` × hệ số Giai đoạn. Mặc định cho 4 Boss xấp xỉ
  nhau: Elderroot 900, Pharaoh 1250 (2 pha), Vua Đầm Lầy 1050, Hỏa Long 1125 (2 pha).
- Quái kèm Boss (Giai đoạn ≥ `boss_minions_from_stage` 5): `EndlessWaveDirector` chế độ "kèm Boss" đặt ở tâm sân
  Boss – giữ tối đa `boss_minion_cap` quái, cứ `boss_minion_interval` s thêm 1, mạnh theo Giai đoạn như trận thường;
  hạ Boss thì quái còn lại tan. Không tính vào điều kiện thắng. Boss khóa Foxy (cắt cảnh, ngoạm) thì quái đứng im.
  Vua Đầm Lầy pha 2 đánh trên bè giữa sông: không có quái kèm.

## Để lại cho người làm
Số mặc định quái kèm (số con, nhịp), bán kính ra quái theo cỡ sân từng Boss, cách tắt từng mảnh cốt truyện.
