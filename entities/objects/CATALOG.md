# Danh Mục Object (`entities/objects/`)

> **Quy tắc:** Luôn tra cứu danh mục này **trước khi** tạo object mới. Khi một object mới (hoặc object sửa lại) được người dùng duyệt và đưa vào Godot, bắt buộc cập nhật bảng dưới đây.
>
> Quy ước tên & vị trí: xem [CLAUDE.md](../../CLAUDE.md#L55-L83). Độ rộng × cao × sâu tính theo trục `(X × Y × Z)` của Godot (mét).

---

## 1. Sa Mạc (`entities/objects/desert/`)

### Kiến trúc & Công trình
| Tên scene | Đường dẫn | Kích thước (X×Y×Z m) | Va chạm | Nguồn gốc | Ghi chú |
|---|---|---|---|---|---|
| `ancient_watchtower` | `entities/objects/desert/ancient_watchtower.tscn` | 6.35 × 10.01 × 6.35 | Có | `.gd/.tres` (`v3_kit`) | Tháp canh cổ |
| `desert_bazaar_shop` | `entities/objects/desert/desert_bazaar_shop.tscn` | 7.35 × 3.44 × 5.03 | Có | `.gd/.tres` (`v3_kit`) | Sạp/cửa hàng adobe |
| `desert_dry_well` | `entities/objects/desert/desert_dry_well.tscn` | 3.30 × 3.91 × 3.30 | Có | `.gd/.tres` (`v3_kit`) | Giếng khô làng |
| `desert_gate_tower` | `entities/objects/desert/desert_gate_tower.tscn` | 7.75 × 6.07 × 3.97 | Có | `.gd/.tres` (`v3_kit`) | Tháp cổng làng |
| `desert_house_1f` | `entities/objects/desert/desert_house_1f.tscn` | 6.35 × 3.60 × 6.05 | Có | `.gd/.tres` (`v3_kit`) | Nhà sa mạc 1 tầng |
| `desert_house_2f` | `entities/objects/desert/desert_house_2f.tscn` | 7.15 × 6.55 × 6.75 | Có | `.gd/.tres` (`v3_kit`) | Nhà sa mạc 2 tầng |
| `desert_modular_house` | `entities/objects/desert/desert_modular_house.tscn` | 8.16 × 3.82 × 4.37 | Có | `.glb` (`v3_kit`) | Nhà adobe modular |
| `ruined_house_a` | `entities/objects/desert/ruined_house_a.tscn` | 6.15 × 4.91 × 5.06 | Có | `.glb` (`v3_kit`) | Nhà đổ nát A |
| `ruined_house_b` | `entities/objects/desert/ruined_house_b.tscn` | 6.15 × 4.91 × 5.06 | Có | `.glb` (`v3_kit`) | Nhà đổ nát B |
| `pyramid_stepped_shell` | `entities/objects/desert/pyramid_stepped_shell.tscn` | 30.50 × 8.40 × 34.60 | Có | `.gd/.tres` (`v3_kit`) | Vỏ Kim Tự Tháp bậc thang |
| `purple_ancient_gate` | `entities/objects/desert/purple_ancient_gate.tscn` | 7.40 × 6.25 × 1.80 | Có | `.gd/.tres` (`v3_kit`) | Cổng cổ tím |
| `sandstone_arch` | `entities/objects/desert/sandstone_arch.tscn` | 8.70 × 4.79 × 2.57 | Có | `.gd/.tres` (`v3_kit`) | Cổng vòm sa thạch (đi xuyên được) |
| `sandstone_temple` | `entities/objects/desert/sandstone_temple.tscn` | 18.40 × 11.24 × 13.98 | Có | `.blend/.glb` + texture riêng | Đền cổ Pylon Ai Cập cỡ lớn có sảnh cột Hoa Sen & bệ thờ đi vào được |
| `desert_quarry_crane` | `entities/objects/desert/desert_quarry_crane.tscn` | 5.82 × 9.83 × 6.78 | Có | `.blend/.glb` + texture riêng | Tháp trục cẩu đá & giàn giáo gỗ 2 tầng treo khối đá phù văn cổ đại (Quần thể khai quật Tây Bắc) |
| `torn_tent_large` | `entities/objects/desert/torn_tent_large.tscn` | 8.44 × 4.39 × 5.98 | Có | `.glb` | Lều rách lớn (trại cướp) |
| `torn_tent_small` | `entities/objects/desert/torn_tent_small.tscn` | 3.54 × 2.57 × 3.52 | Có | `.glb` | Lều rách nhỏ |
| `broken_wooden_pier` | `entities/objects/desert/broken_wooden_pier.tscn` | 2.60 × 2.34 × 6.26 | Có | `.gd/.tres` | Cầu tàu gỗ gãy |
| `desert_log_bridge` | `entities/objects/desert/desert_log_bridge.tscn` | 4.24 × 0.42 × 9.00 | Có | `.blend/.glb` + texture riêng | Cầu gỗ dầm tròn đơn giản gác mố đá sa thạch (thay `ancient_rope_bridge` trên `desert_v3`) |
| `suspension_bridge` | `entities/objects/desert/suspension_bridge.tscn` | 3.02 × 2.46 × 8.08 | Có | `.gd/.tres` | Cầu treo gỗ |
| `ancient_rope_bridge` | `entities/objects/desert/ancient_rope_bridge.tscn` | (theo chiều dài) | Không* | script | Cầu dây cổ (chưa có collider tĩnh sẵn) |
| `desert_stair` | `entities/objects/desert/desert_stair.tscn` | 6.00 × 2.00 × 5.00 (tùy chỉnh) | Có | `@tool` script | Cầu thang đá sa thạch tùy chỉnh `stair_width`, `stair_length`, `stair_height`, `step_count`, `has_rails` |

### Đá, Trụ, Thực vật & Trang trí (Props)
| Tên scene | Đường dẫn | Kích thước (X×Y×Z m) | Va chạm | Nguồn gốc | Ghi chú |
|---|---|---|---|---|---|
| `sandstone_boulder` | `entities/objects/desert/sandstone_boulder.tscn` | 2.63 × 2.02 × 1.49 | Có | `.gd/.tres` | Tảng đá sa thạch |
| `sandstone_pillar` | `entities/objects/desert/sandstone_pillar.tscn` | 1.95 × 2.80 × 1.74 | Có | `.gd/.tres` | Trụ đá sa thạch tự nhiên |
| `ruin_pillar` | `entities/objects/desert/ruin_pillar.tscn` | 1.26 × 3.55 × 1.26 | Có | `.gd/.tres` | Cột tàn tích |
| `pyramid_statue` | `entities/objects/desert/pyramid_statue.tscn` | 1.40 × 3.56 × 1.54 | Có | `.blend/.glb` + texture riêng | Tượng Anubis Kim Tự Tháp điêu khắc lại qua Blender |
| `pyramid_sphinx` | `entities/objects/desert/pyramid_sphinx.tscn` | 6.03 × 7.02 × 16.07 | Có | `.blend/.glb` + texture riêng | Tượng Đại Nhân Sư Giza đá vôi phong hóa nứt vỡ (2 bên tiền sảnh Kim Tự Tháp) |
| `palm_tree_3d` | `entities/objects/desert/palm_tree_3d.tscn` | 3.69 × 4.62 × 4.00 | Có | `.gd/.tres` | Cây cọ đơn 3D |
| `palm_twin_3d` | `entities/objects/desert/palm_twin_3d.tscn` | 4.87 × 5.12 × 4.11 | Có | `.gd/.tres` | Cây cọ đôi 3D |
| `desert_tree` | `entities/objects/desert/desert_tree.tscn` | 3.69 × 4.62 × 4.00 | Có | `.gd/.tres` | Cây sa mạc |
| `dead_tree` | `entities/objects/desert/dead_tree.tscn` | 1.90 × 3.39 × 1.73 | Có | `.gd/.tres` | Cây khô |
| `cactus_saguaro` | `entities/objects/desert/cactus_saguaro.tscn` | 1.86 × 4.34 × 0.94 | Có | `.gd/.tres` | Xương rồng cao |
| `cactus_cluster` | `entities/objects/desert/cactus_cluster.tscn` | 1.30 × 1.43 × 0.99 | Có | `.gd/.tres` | Cụm xương rồng |
| `cactus_prickly` | `entities/objects/desert/cactus_prickly.tscn` | 1.53 × 1.41 × 0.31 | Có | `.gd/.tres` | Xương rồng tai thỏ |
| `agave_plant` | `entities/objects/desert/agave_plant.tscn` | 1.43 × 0.90 × 1.43 | Có | `.gd/.tres` | Cây thùa |
| `desert_stump` | `entities/objects/desert/desert_stump.tscn` | 1.72 × 0.73 × 1.72 | Có | `.gd/.tres` | Gốc cây khô |
| `desert_grass` | `entities/objects/desert/desert_grass.tscn` | 1.44 × 1.28 × 1.31 | Không | `.gd/.tres` | Bụi cỏ sa mạc |
| `desert_shrub` | `entities/objects/desert/desert_shrub.tscn` | 1.44 × 1.28 × 1.31 | Không | `.gd/.tres` | Bụi cây sa mạc |
| `tumbleweed` | `entities/objects/desert/tumbleweed.tscn` | 1.02 × 1.02 × 0.96 | Có | `.gd/.tres` | Cỏ lăn |
| `desert_skull` | `entities/objects/desert/desert_skull.tscn` | 1.59 × 0.77 × 1.22 | Có | `.gd/.tres` | Đầu lâu trang trí |
| `desert_waterfall` | `entities/objects/desert/desert_waterfall.tscn` | 4.04 × 6.19 × 1.26 | Không | `.gd/.tres` | Thác nước sa mạc trang trí |
| `desert_extinguished_campfire` | `entities/objects/desert/desert_extinguished_campfire.tscn` | 2.22 × 2.26 × 2.08 | Có | `.glb` | Đống lửa trại tắt |
| `desert_broken_fence` | `entities/objects/desert/desert_broken_fence.tscn` | 3.74 × 2.07 × 0.39 | Có | `.gd/.tres` | Hàng rào gỗ gãy |
| `desert_barrel_stack` | `entities/objects/desert/desert_barrel_stack.tscn` | 2.96 × 1.83 × 1.34 | Có | `.gd/.tres` | Chồng thùng gỗ |
| `desert_cart_empty` | `entities/objects/desert/desert_cart_empty.tscn` | 1.76 × 1.11 × 2.74 | Có | `.gd/.tres` | Xe đẩy gỗ trống |
| `desert_cart_barrel` | `entities/objects/desert/desert_cart_barrel.tscn` | 2.19 × 1.47 × 2.75 | Có | `.gd/.tres` | Xe đẩy chở thùng |
| `desert_cart_supplies` | `entities/objects/desert/desert_cart_supplies.tscn` | 2.20 × 1.28 × 2.75 | Có | `.gd/.tres` | Xe đẩy tiếp tế |
| `desert_market_canopy` | `entities/objects/desert/desert_market_canopy.tscn` | 3.10 × 2.80 × 2.06 | Có | `.gd/.tres` | Mái che chợ |
| `desert_market_stall` | `entities/objects/desert/desert_market_stall.tscn` | 3.10 × 2.80 × 2.06 | Có | `.gd/.tres` | Quầy chợ |
| `desert_market_stall_single` | `entities/objects/desert/desert_market_stall_single.tscn` | 3.10 × 2.80 × 2.06 | Có | `.gd/.tres` | Quầy chợ đơn |
| `desert_market_stall_stocked` | `entities/objects/desert/desert_market_stall_stocked.tscn` | 3.70 × 2.80 × 2.06 | Có | `.gd/.tres` | Quầy chợ đầy hàng |
| `desert_pottery_group` | `entities/objects/desert/desert_pottery_group.tscn` | 1.24 × 0.88 × 0.94 | Có | `.gd/.tres` | Cụm bình gốm |
| `desert_ruined_crates` | `entities/objects/desert/desert_ruined_crates.tscn` | 2.51 × 1.34 × 2.46 | Có | `.gd/.tres` | Thùng gỗ vỡ |
| `desert_supply_pile` | `entities/objects/desert/desert_supply_pile.tscn` | 1.86 × 0.81 × 1.11 | Có | `.gd/.tres` | Đống đồ tiếp tế |
| `oasis_reed_clump` | `entities/objects/desert/oasis_reed_clump.tscn` | 1.55 × 1.85 × 1.45 | Không | `.blend/.glb` + texture riêng | Khóm lau sậy & bông cỏ lau ven hồ ốc đảo |
| `oasis_water_lily_patch` | `entities/objects/desert/oasis_water_lily_patch.tscn` | 2.24 × 0.29 × 2.09 | Không | `.blend/.glb` + texture riêng | Thảm 5 lá súng & 2 hoa súng nổi mặt hồ ốc đảo |
| `oasis_date_palm_cluster` | `entities/objects/desert/oasis_date_palm_cluster.tscn` | 4.51 × 5.35 × 4.13 | Có | `.blend/.glb` + texture riêng | Cụm 3 cây cọ chà là thân cong + chùm quả & dương xỉ gốc |
| `oasis_shore_rocks` | `entities/objects/desert/oasis_shore_rocks.tscn` | 2.75 × 1.25 × 2.15 | Có | `.blend/.glb` + texture riêng | Cụm đá sa thạch phân tầng bờ nước bám rêu ẩm |
| `pyramid_canopic_jars` | `entities/objects/desert/pyramid_canopic_jars.tscn` | 0.88 × 0.93 × 0.79 | Có | `.gd/.tres` | Bình canopic |
| `pyramid_sarcophagus` | `entities/objects/desert/pyramid_sarcophagus.tscn` | 1.56 × 1.32 × 2.56 | Có | `.gd/.tres` | Quách đá |
| `pyramid_skeleton` | `entities/objects/desert/pyramid_skeleton.tscn` | 1.29 × 0.41 × 1.45 | Có | `.gd/.tres` | Bộ xương |
| `desert_battle_remains` | `entities/objects/desert/desert_battle_remains.tscn` | (sinh runtime) | Không | script | Dấu tích chiến trận |

### Gameplay, Puzzle & Bẫy Sa Mạc
| Tên scene | Đường dẫn | Kích thước (X×Y×Z m) | Va chạm | Nguồn gốc | Ghi chú |
|---|---|---|---|---|---|
| `ancient_zipline` | `entities/objects/desert/ancient_zipline.tscn` | 1.65 × 28.83 × 73.65 | Có | `.gd/.tres` | Cáp trượt Khu 17 |
| `hieroglyph_dial` | `entities/objects/desert/hieroglyph_dial.tscn` | 1.65 × 3.23 × 1.65 | Có | `.gd/.tres` | Trụ xoay chữ tượng hình |
| `light_obelisk` | `entities/objects/desert/light_obelisk.tscn` | (có đèn/vùng sáng)* | Có | `.gd/.tres` | Tháp nhận tia sáng |
| `solar_mirror` | `entities/objects/desert/solar_mirror.tscn` | 1.90 × 2.07 × 1.90 | Có | `.gd/.tres` | Gương phản chiếu tia sáng |
| `sun_moon_totem` | `entities/objects/desert/sun_moon_totem.tscn` | (có đèn/vùng sáng)* | Có | `.gd/.tres` | Totem đổi Ngày/Đêm |
| `wind_chime_totem` | `entities/objects/desert/wind_chime_totem.tscn` | 1.70 × 3.69 × 1.35 | Có | `.gd/.tres` | Chuông gió (quạt kích hoạt) |
| `stepping_stone_cyan` | `entities/objects/desert/stepping_stone_cyan.tscn` | 2.35 × 0.74 × 2.35 | Có | `.gd/.tres` | Đá bước thủy triều / đêm nổi |
| `sand_geyser` | `entities/objects/desert/sand_geyser.tscn` | 2.90 × 5.50 × 2.90 | Có | `.gd/.tres` | Mạch phun cát nâng người |
| `quicksand_pit` | `entities/objects/desert/quicksand_pit.tscn` | 5.20 × 0.08 × 5.20 | Có | `.gd/.tres` | Hố cát lún |
| `pyramid_chest` | `entities/objects/desert/pyramid_chest.tscn` | 1.36 × 0.98 × 1.01 | Có | `.gd/.tres` | Rương kho báu |
| `pyramid_torch` | `entities/objects/desert/pyramid_torch.tscn` | (có đèn/vùng sáng)* | Có | `.gd/.tres` | Đuốc Kim Tự Tháp |
| `pyramid_sealed_door` | `entities/objects/desert/pyramid_sealed_door.tscn` | 7.80 × 7.30 × 1.28 | Có | `.blend/.glb` + texture riêng | Cửa đá đôi phong ấn lối vào Kim Tự Tháp (2 ổ khóa cổ ngữ + huy hiệu & xích đồng, trượt mở sang 2 bên) |
| `pyramid_spike_trap` | `entities/objects/desert/pyramid_spike_trap.tscn` | 1.85 × 0.78 × 1.85 | Có | `.gd/.tres` | Bẫy chông |
| `blast_rock_pile` | `entities/objects/desert/blast_rock_pile.tscn` | (theo `pile_size`) | Có (`extra_block_height`) | script (`BlastRockPile`) | Đống đá sa thạch vỡ bằng Búa (dùng thống nhất cho mọi hẻm đá chặn) |
| `desert_blowable_sand_pile` | `entities/objects/desert/desert_blowable_sand_pile.tscn` | 2.15 × 1.32 × 1.87 | Có | `.blend/.glb` + texture riêng | Cồn cát lưỡi liềm thực tế + anim `blow_away` thổi bay (`BlowableSandPile`) |
| `desert_brazier` | `entities/objects/desert/desert_brazier.tscn` | 1.37 × 2.20 × 1.44 | Có | `.blend/.glb` + texture riêng | Chậu đuốc đá & đồng đền cổ (`Flame` bật/tắt) |
| `desert_crumble_bridge` | `entities/objects/desert/desert_crumble_bridge.tscn` | 2.01 × 0.35 × 2.18 | Có | `.blend/.glb` + texture riêng | Cầu ván gỗ mục Hồ Ốc Đảo (`CrumbleBridge`) |
| `desert_crypt_plinth` | `entities/objects/desert/desert_crypt_plinth.tscn` | 4.40 × 5.00 × 4.40 | Có | `.blend/.glb` + texture riêng | Bệ đá cao hầm cổ (`Secret04` plinth) |
| `desert_hint_stone` | `entities/objects/desert/desert_hint_stone.tscn` | 1.04 × 1.78 × 1.20 | Có | `.blend/.glb` + texture riêng | Bia đá gợi ý tinh linh (`Area3D` + `SolidBody`) |
| `desert_lift_platform` | `entities/objects/desert/desert_lift_platform.tscn` | 3.06 × 0.44 × 3.06 | Có | `.blend/.glb` + texture riêng | Bệ nâng đá khắc phù văn (`LiftPlatform`) |
| `desert_lotus` | `entities/objects/desert/desert_lotus.tscn` | 1.97 × 0.51 × 1.99 | Có | `.blend/.glb` + texture riêng | Hoa sen bật nhảy sa mạc (`Visual/Pad`, `Flower`, `group "floating"`) |
| `desert_portal_goal` | `entities/objects/desert/desert_portal_goal.tscn` | 3.80 × 3.78 × 1.60 | Có | `.blend/.glb` + texture riêng | Cổng vòm đá & xoáy dịch chuyển đích màn (`LevelGoal`) |
| `desert_pressure_switch` | `entities/objects/desert/desert_pressure_switch.tscn` | 2.00 × 0.25 × 2.00 | Có | `.blend/.glb` + texture riêng | Công tắc dẫm bát giác (`PressureSwitch`) |
| `desert_push_boulder` | `entities/objects/desert/desert_push_boulder.tscn` | 1.84 × 1.84 × 1.78 | Có | `.blend/.glb` + texture riêng | Đá tròn đẩy thường đai phù văn ngọc (`PushBoulder`) |
| `desert_root_gate` | `entities/objects/desert/desert_root_gate.tscn` | 4.35 × 4.06 × 0.94 | Có | `.blend/.glb` + texture riêng | Cổng phong ấn sa thạch (`RootGate`) |
| `desert_shot_blocker` | `entities/objects/desert/desert_shot_blocker.tscn` | 1.02 × 2.40 × 1.02 | Có | `.blend/.glb` + texture riêng | Trụ hộ vệ bát giác chắn đạn (`bullet_blocker`) |
| `desert_treasure_chest` | `entities/objects/desert/desert_treasure_chest.tscn` | 1.56 × 1.06 × 1.02 | Có | `.blend/.glb` + texture riêng | Rương kho báu sa mạc mới có nắp bản lề `LidPivot`, vàng ngọc bên trong, anim `open`, vòng phong ấn tự tan & hỗ trợ đủ 4 vũ khí (`open_range = 3.2m`) |
| `desert_vault_plinth` | `entities/objects/desert/desert_vault_plinth.tscn` | 2.90 × 0.09 × 2.90 | Có | `.blend/.glb` + texture riêng | Bệ đá đồng tâm gắn vòng đồng trong Hầm/Vault |
| `desert_weapon_push_boulder` | `entities/objects/desert/desert_weapon_push_boulder.tscn` | 1.84 × 1.84 × 1.84 | Có | `.blend/.glb` + texture riêng | Đá bazan nặng đai gió đẩy bằng Quạt (`WeaponPushBoulder`) |
| `desert_weapon_stake` | `entities/objects/desert/desert_weapon_stake.tscn` | 0.92 × 1.74 × 0.88 | Có | `.blend/.glb` + texture riêng | Cọc đóng đất đai đồng đỏ (`WeaponSwitch.STAKE`, Búa) |
| `desert_weapon_target` | `entities/objects/desert/desert_weapon_target.tscn` | 1.48 × 2.34 × 0.56 | Có | `.blend/.glb` + texture riêng | Bia mắt đá mục tiêu (`WeaponSwitch.TARGET`, Súng) |
| `desert_weapon_windmill` | `entities/objects/desert/desert_weapon_windmill.tscn` | 3.04 × 4.52 × 0.99 | Có | `.blend/.glb` + texture riêng | Công tắc chong chóng gió buồm dệt (`WeaponSwitch.WINDMILL`, Quạt) |
| `desert_sword_seal` | `entities/objects/desert/desert_sword_seal.tscn` | 1.59 × 3.14 × 1.59 | Có | `.blend/.glb` + texture riêng | Trụ dây bùa Kiếm cổ đại (`DesertSwordSeal`, chỉ chém đứt bằng Kiếm `&"Sword"`) |
| `song_nam_water_wheel` | `entities/objects/desert/song_nam_water_wheel.tscn` | 2.95 × 2.97 × 2.44 | Có | `.blend/.glb` + texture riêng | Bánh xe nước gỗ & trụ đá Sông Nam |
| `oasis_floating_crates` | `entities/objects/desert/oasis_floating_crates.tscn` | 1.80 × 0.78 × 1.62 | Có | `.blend/.glb` + texture riêng | Cụm thùng gỗ & thùng rượu nổi làm bệ đáp Parkour Hồ Ốc Đảo |
| `oasis_floating_plank` | `entities/objects/desert/oasis_floating_plank.tscn` | 1.51 × 0.44 × 2.40 | Có | `.blend/.glb` + texture riêng | Bè ván gỗ phao tròn buộc dây thừng làm bệ Parkour Hồ Ốc Đảo |
| `wind_flame_brazier` | `entities/objects/desert/wind_flame_brazier.tscn` | 1.85 × 2.35 × 1.845 | Có | `.blend/.glb` + texture riêng | Đài Lửa Dẫn Gió (`WindFlameBrazier`, Quạt thổi truyền lửa) |
| `tomb_healing_pillar` | `entities/objects/desert/tomb_healing_pillar.tscn` | 1.86 × 3.95 × 1.80 | Có | `.blend/.glb` + texture riêng | Trụ Hồi Máu Cát 5 mảng nứt (`TombHealingPillar`, Quạt thổi tan từng mảng từ dưới lên) |
| `aqueduct_sluice_gate` | `entities/objects/desert/aqueduct_sluice_gate.tscn` | 3.20 × 4.60 × 2.80 | Có | `.blend/.glb` + texture riêng | Cửa Đập Xích Máng Nước (`AqueductSluiceGate`, Súng bắn chốt mở cửa đập) |
| `aqueduct_pillar_straight` | `entities/objects/desert/aqueduct_pillar_straight.tscn` | 2.10 × 3.60 × 4.00 | Có | `.blend/.glb` + texture riêng | Nhịp Trụ Máng Nước Đá Thẳng kèm vòm dưới đi xuyên qua được |
| `aqueduct_rotatable_trough` | `entities/objects/desert/aqueduct_rotatable_trough.tscn` | 4.81 × 3.80 × 2.813 | Có | `.blend/.glb` + texture riêng | Trụ Máng Nước Xoay Chữ L 90° (`AqueductRotatableTrough`, Súng bắn bia xoay 90°) |
| `destructible_container` | `entities/objects/desert/destructible_container.tscn` | (sinh runtime) | Có (runtime) | script | Vật chứa đập vỡ được |
| `tnt_barrel` | `entities/objects/desert/tnt_barrel.tscn` | (sinh runtime) | Có (runtime) | script | Thùng thuốc nổ |

---

## 2. Rương Kho Báu Dùng Chung (`entities/objects/chests/`)

> 3 hạng rương tái chế đa map (`TreasureChest.chest_tier`: `"wood" | "silver" | "gold"`), cùng model 3D riêng, animation mở nắp `open` (`LidPivot`), `open_range = 3.2m`, hỗ trợ đủ 4 vũ khí.

| Tên scene | Đường dẫn | Kích thước (X×Y×Z m) | Khóa mặc định | Hạng & Ghi chú |
|---|---|---|---|---|
| `wood_chest` | `entities/objects/chests/wood_chest.tscn` | 1.44 × 0.98 × 0.94 | Không (`false`) | Rương Gỗ (Thường) — đai sắt rèn, `amber = 12` |
| `silver_chest` | `entities/objects/chests/silver_chest.tscn` | 1.56 × 1.06 × 1.02 | Không (`false`) | Rương Bạc (Quý) — ngọc sapphire, không khóa, `amber = 25` |
| `silver_chest_locked` | `entities/objects/chests/silver_chest_locked.tscn` | 1.56 × 1.06 × 1.02 | Có (`true`) | Rương Bạc (Quý) — kèm `SealVisual` sapphire, tự tan khi `unlock()` |
| `gold_chest` | `entities/objects/chests/gold_chest.tscn` | 1.70 × 1.16 × 1.11 | Không (`false`) | Rương Vàng (Hiếm) — vương miện vàng, không khóa, `amber = 40`, `heal = true` |
| `gold_chest_locked` | `entities/objects/chests/gold_chest_locked.tscn` | 1.70 × 1.16 × 1.11 | Có (`true`) | Rương Vàng (Hiếm) — kèm `SealVisual` hoàng kim, `amber = 45`, `heal = true` |

---

## 3. Rừng & Dùng Chung (`entities/objects/trees/`, `day_night_objects/`, `water/`)

| Tên scene | Đường dẫn | Kích thước (X×Y×Z m) | Va chạm | Nguồn gốc | Ghi chú |
|---|---|---|---|---|---|
| `forest_tree` | `entities/objects/trees/forest_tree.tscn` | 4.09 × 5.80 × 4.12 | Có | `.gd/.tres` + `tree.tscn` | Cây rừng nhiều cỡ (`size`) |
| `lotus` | `entities/objects/day_night_objects/lotus.tscn` | 2.00 × 0.49 × 2.00 | Có | `primitive/.gd` | Hoa súng Ngày/Đêm/Cả hai (`BOTH`) |
| `vine` | `entities/objects/day_night_objects/vine.tscn` | 0.30 × 4.00 × 0.80 | Có | `primitive/.gd` | Dây leo Ngày/Đêm |
| `flow_water` | `entities/objects/water/flow_water.tscn` | (theo `points`) | Không | script | Dải nước sông/suối/hồ |
| `flow_waterfall` | `entities/objects/water/flow_waterfall.tscn` | 7.00 × 9.53 × 2.40 | Không | script | Thác nước mịn |
| `river_water` | `entities/objects/water/river_water.tscn` | 3.00 × 0.00 × 8.00 | Không | script | Sông (bản cũ) |
| `waterfall` | `entities/objects/water/waterfall.tscn` | 7.00 × 9.53 × 2.40 | Không | script | Thác nước (bản cũ) |
| `sea_water` | `entities/objects/sea_water.tscn` | 200.00 × 0.00 × 200.00 | Có | script | Biển + KillZone |
| `palm_tree` | `entities/objects/palm_tree.tscn` | (sprite 2.5D) | Có | script/sprite | Bản cũ |

*(Một số bộ cây/cỏ Rừng như `tree_variants/`, `flora/` và `assets/models/puzzles/desert/` còn lưu trực tiếp ở `assets/models/` — ưu tiên gói thành `.tscn` trong `entities/objects/` nếu đưa vào map mới.)*

---

## 4. Núi Đá (`entities/objects/mountain/`)

> Bộ 22 vật thể kiến trúc, đá bazan, Hang Pha Lê, Vòm Cửa Hang và cơ quan giải đố Búa của Map 4 (`mountain_region`), dựng từ Blender 5.2 + texture CC0 `assets/textures/mountain/`.

| Tên scene | Đường dẫn | Kích thước (X×Y×Z m) | Va chạm | Nguồn gốc | Ghi chú |
|---|---|---|---|---|---|
| `mountain_cracked_boulder` | `entities/objects/mountain/mountain_cracked_boulder.tscn` | 2.86 × 2.08 × 2.49 | Có | `.blend/.glb` + CC0 tex | Đá nứt phát sáng khe – phá bằng Búa (`MountainCrackedBoulder`) |
| `mountain_hinged_ramp` | `entities/objects/mountain/mountain_hinged_ramp.tscn` | 4.20 × 1.30 × 6.80 | Có | `.blend/.glb` + CC0 tex | Cầu bản lề & đá chêm nứt – đập Búa vào `CrackedWedge` để sập cầu/dốc (`MountainHingedRamp`) |
| `mountain_topple_pillar` | `entities/objects/mountain/mountain_topple_pillar.tscn` | 1.80 × 7.20 × 1.80 | Có | `.blend/.glb` + CC0 tex | Cột đá cổ chân nứt – đập Búa vào `CrackedBase` để đổ ngang thành cầu (`MountainTopplePillar`) |
| `crystal_reflector_pillar` | `entities/objects/mountain/crystal_reflector_pillar.tscn` | 2.16 × 3.19 × 2.16 | Có | `.blend/.glb` + CC0 tex | Trụ pha lê trên bệ xoay – đập Búa xoay 90° (Bắc / Tây / Nam / Đông) phản xạ tia sáng Hang Pha Lê (`CrystalReflectorPillar`) |
| `crystal_receiver_pedestal` | `entities/objects/mountain/crystal_receiver_pedestal.tscn` | 1.80 × 2.18 × 1.80 | Có | `.blend/.glb` + CC0 tex | Bệ thu tia sáng cổ ngữ bật `is_on` mở cổng/rương (`CrystalReceiverPedestal`) |
| `mountain_rune_gate` | `entities/objects/mountain/mountain_rune_gate.tscn` | 7.40 × 5.80 × 1.72 | Có | `.blend/.glb` + CC0 tex | Cửa đá đôi Dwarven trượt mở sang hai bên theo nguồn `is_on` (`MountainRuneGate`) |
| `mountain_resonance_stake` | `entities/objects/mountain/mountain_resonance_stake.tscn` | 1.20 × 2.10 × 1.20 | Có | `.blend/.glb` + CC0 tex | Cọc cộng hưởng Búa (Hold AOE / Skill E chuỗi nổ / đập trực tiếp) đồng bộ khóa nhóm (`MountainResonanceStake`) |
| `mountain_cave_arch` | `entities/objects/mountain/mountain_cave_arch.tscn` | 8.66 × 6.04 × 3.91 | Có | `.blend/.glb` + CC0 tex | Vòm cửa hang đá cổ Dwarven + vai đá vách núi, lòng cửa đi bộ rộng 4.6m × 4.4m |
| `basalt_stepping_stone` | `entities/objects/mountain/basalt_stepping_stone.tscn` | 2.74 × 0.80 × 2.64 | Có | `.blend/.glb` + CC0 tex | Bệ đá bazan phẳng nhảy parkour trên sông dung nham |
| `basalt_column_cluster` | `entities/objects/mountain/basalt_column_cluster.tscn` | 3.80 × 5.20 × 3.02 | Có | `.blend/.glb` + CC0 tex | Cụm cột bazan lục giác ven sông dung nham & vách núi |
| `mountain_forge_hut` | `entities/objects/mountain/mountain_forge_hut.tscn` | 7.60 × 5.50 × 6.66 | Có | `.blend/.glb` + CC0 tex | Trạm thợ rèn cổ Hub Tây Nam (có đe rèn & ống khói) |
| `caldera_forge_citadel` | `entities/objects/mountain/caldera_forge_citadel.tscn` | 67.76 × 60.53 × 29.90 | Có | `.blend/.glb` + CC0 tex | Pháo đài Ziggurat 3 tầng kiểu Blackrock Foundry cao ngang đỉnh núi (`-14m..+46.53m`), 2 cánh trùm qua `SongDungNham_KheLoRen` & máng đổ `ThacDungNham_NuiLua1`, cửa lò bánh răng & 4 tháp lửa; gồm luôn Cổng Đại Lò Rèn (3 Ấn) và sảnh lò sau cửa |
| `mountain_crystal_cluster` | `entities/objects/mountain/mountain_crystal_cluster.tscn` | 2.01 × 2.22 × 1.68 | Có | `.blend/.glb` + CC0 tex | Cụm tinh thể tím-lam phát sáng (chỉ đặt trong Hang Pha Lê) |
| `mountain_mining_scaffold` | `entities/objects/mountain/mountain_mining_scaffold.tscn` | 4.88 × 3.42 × 3.24 | Có | `.blend/.glb` + CC0 tex | Giàn gỗ khai thác mỏ, thang & thùng quặng |
| `mountain_slate_boulder` | `entities/objects/mountain/mountain_slate_boulder.tscn` | 2.81 × 1.89 × 1.98 | Có | `.blend/.glb` + CC0 tex | Tảng đá phiến rải cảnh quan toàn map |
| `cave_mine_timber_frame` | `entities/objects/mountain/cave_mine_timber_frame.tscn` | 5.60 × 4.72 × 1.10 | Có | `.blend/.glb` + CC0 tex | Khung vòm gỗ chống hầm mỏ kèm 2 đèn lồng ánh vàng ấm treo cổng (lòng đi bộ rộng 4.0m) |
| `cave_wooden_walkway` | `entities/objects/mountain/cave_wooden_walkway.tscn` | 3.20 × 3.25 × 6.00 | Có | `.blend/.glb` + solid | Cầu gỗ cọc sàn phẳng (`y=+0.25m`) bắc qua suối ngầm và khe dung nham trong hang |
| `cave_minecart_set` | `entities/objects/mountain/cave_minecart_set.tscn` | 1.72 × 1.25 × 5.00 | Có | `.blend/.glb` + solid | Đường ray sắt & xe goòng mỏ chở quặng tinh thể phát sáng (ray không cản chân) |
| `cave_rune_brazier_pillar` | `entities/objects/mountain/cave_rune_brazier_pillar.tscn` | 1.36 × 3.82 × 1.36 | Có | `.blend/.glb` + CC0 tex | Cột đá bát giác thánh điện khắc cổ ngữ cyan + chậu lư lửa đồng trên đỉnh |
| `cave_stone_dais` | `entities/objects/mountain/cave_stone_dais.tscn` | 7.20 × 0.14 × 7.20 | Có | `.blend/.glb` + CC0 tex | Bệ đá bát giác cổ ngữ 2 tầng thấp đi bộ lên êm để đặt rương hoặc cọc cộng hưởng |
| `mountain_minecart_puzzle` | `entities/objects/mountain/mountain_minecart_puzzle.tscn` | 2.20 × 1.56 × 10.00 | Có | `.blend/.glb` + CC0 tex | Xe goòng chiến mũi đồng đập Búa phóng dọc ray vào ụ chốt `EndDock` (`MountainMinecartPuzzle`) |
| `mountain_forge_lift` | `entities/objects/mountain/mountain_forge_lift.tscn` | 4.12 × 3.30 × 4.17 | Có | `.blend/.glb` + CC0 tex | Bệ nâng bánh răng lò rèn 2 chiều có cặp bánh răng đồng phía Bắc & tự gọi thang (`MountainForgeLift`) |
