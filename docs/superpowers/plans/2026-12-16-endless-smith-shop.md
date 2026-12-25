# Quầy Bác Thợ Rèn – Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Thay Cửa hàng Vô Tận bằng quầy thợ rèn (giao diện + quầy thật ở cổng Bắc) như hình phác đã duyệt.

**Architecture:** `endless_shop_overlay.gd` giữ điều khiển (chọn, mua, kéo thả, phím); hình và bố cục tách sang `ui/endless/shop/`. Bố cục viết theo tọa độ hình phác 1600 × 900 nhân hệ số `k`. Hình tĩnh vẽ sẵn vào một atlas. Quầy trong sân là `EndlessSmithStall`, sân chỉ bảo nó mở / đóng.

**Tech Stack:** Godot 4.7 GDScript, Chrome headless + Pillow (dựng atlas), Blender (tách cổng Bắc).

**Spec:** `docs/superpowers/specs/2026-12-16-endless-smith-shop-design.md`

## Global Constraints
- Không đổi luật kinh tế, giá, chỉ số, dữ liệu save.
- Quầy trong sân ≤ 10 lần vẽ, không đèn, không va chạm trong vùng đánh.
- Mỗi thẻ hàng tối đa tên + 2 dòng; không dòng hướng dẫn.
- Giữ tên node test đang dùng: `Offers`, `Offer_i`, `Lock_i`, `Bench_i`, `Slot_<W>_i`, `EquipWeapon_<W>`, `Talent_<W>`, `EchoItemSlot`, `SwapEcho_i`, `MainEchoCard`, `ShopSellDropZone`, `BuyExpButton`, `RerollButton`, `StartButton`.
- Không commit file dở của người dùng (export_presets.cfg, mountain_caves_terrain_material.tres, mountain_boss.tscn).

## Review Focus
- Kho đầy 10 món mà bấm Mua → không mất vàng, nút Mua tắt.
- Thẻ đang chọn bị đổi hàng / đã bán → bảng chi tiết không giữ món cũ.
- Nháy đúp hai thẻ khác nhau liên tiếp → không mua nhầm.
- Đóng quầy khi đứng trong vòng → không bật lại ngay; mở từ xa rồi đóng trong vòng cũng vậy.
- Màn hình tỉ lệ khác 16:9 → không tràn, mái và quầy phủ hết bề ngang.

### Task 1: Atlas hình vẽ sẵn
**Files:** Create `tools/build_smith_shop_atlas.py`, `assets/ui/endless/smith/smith_atlas.webp`, `ui/endless/shop/smith_atlas.gd`; bật mipmap cho icon / khung Endless.
**Produces:** `SmithAtlas.tex(name) -> AtlasTexture`, `SmithAtlas.box(name, margins, k) -> StyleBoxTexture`.

- [ ] Sinh ảnh trong suốt bằng Chrome, xếp vào atlas ≤ 2048², ghi bảng ô ra GDScript
- [ ] `--import`, xem ảnh atlas bằng mắt, commit

### Task 2: Chữ và số liệu của quầy
**Files:** Create `ui/endless/shop/smith_shop_info.gd`; Test `tests/endless_smith_shop_autotest.gd`.
**Produces:** `stats(run) -> Dictionary`, `stats_if(run, focus) -> Dictionary`, `describe(run, focus) -> {name, icon, sub, lines, effect, star, own, rarity}`, `quote(run, focus) -> String`, `odds(level) -> Array[int]`.
`focus` = `{"kind": "offer"|"item"|"talent"|"echo"|"augment"|"", ...}`.

- [ ] Test trước: mỗi món 1–2 dòng số đúng `base_stats`; mọi món có câu công dụng không còn "Proc", "ATK"; tỉ lệ khớp `SHOP_ODDS`; Đá Mài khi cầm Kiếm → sát thương trước 100 sau 110; món Súng khi cầm Kiếm không làm đổi chỉ số; hết ô thì không có "sau"
- [ ] Chạy thấy FAIL → viết → PASS → commit

### Task 3: Cửa hàng mới
**Files:** Create `ui/endless/shop/smith_shop_view.gd`; Modify `ui/endless/endless_shop_overlay.gd/.tscn`; Test: file trên + `endless_phase1_e2e`, `endless_phase2_e2e`.
**Produces:** node `BuyButton`, `SellButton`, `UnequipButton`, `CloseButton`, `DetailPanel`, `StatsPanel`, `OddsRow`; `set_center_tab("weapons"|"echo")`; `focus: Dictionary`.

- [ ] Test trước: chạm thẻ = xem, vàng không đổi; `BuyButton` mới trừ vàng; hai lần bấm cùng thẻ < 350 ms = mua; hai thẻ khác nhau thì không; kho đầy → `BuyButton` tắt; đổi hàng → bỏ chọn; tab Echo từ chối khi chưa có Echo; ô đồ bấm lần 1 xem, lần 2 tháo; rê Nâng lò → có số cấp kế; không tràn ở 1152×648, 1152×864, 1440×648
- [ ] FAIL → viết → PASS; sửa phase1 / phase2 theo cách mua mới → PASS → commit

### Task 4: Quầy trong sân
**Files:** Create `entities/endless/endless_smith_stall.gd`, `tests/endless_smith_stall_autotest.gd`; Modify `build_guardian_arena.py`, `tools/build_guardian_arena.gd`, `guardian_arena.gd`, `endless_arena.gd`, `endless_wave_director.gd`.
**Produces:** `GuardianArena.set_north_gate(open, animate)`; `EndlessSmithStall.set_open(bool)`, `is_open`, signal `visited`; `EndlessWaveDirector.min_player_distance` = 6.

- [ ] Test trước: thắng trận + nhặt cục máu → cổng mở, Cửa hàng chưa mở; vào vòng → mở; đóng → không mở lại tới khi ra rồi vào; "Ra sân!" → cổng đóng, quái ≥ 6 m; trận Golem → Foxy về SpawnPoint; quầy ≤ 10 lần vẽ, không đèn, không va chạm; phím B mở từ xa
- [ ] FAIL → viết → PASS; phase1 đi tới quầy thay vì chờ Shop → commit

### Task 5: Màn chọn
- [ ] Phóng biểu tượng, chừa lề chữ ở `endless_augment_select.gd`, `endless_weapon_select.gd`; chụp trước / sau → commit

### Task 6: Phác điện thoại
- [ ] Vẽ phác 2 tab ở 20:9, gửi người dùng duyệt (không viết code)

### Task 7: Kiểm tra cuối
- [ ] Cả bộ test endless, `check_export.py --preset mobile`, ảnh trong game, số lần vẽ; cập nhật CLAUDE.md
