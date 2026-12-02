# Inventory UI Redesign — Short Design Doc

## 1. Mục đích & Tầm nhìn
Thiết kế và tích hợp giao diện **Inventory UI (Túi nguyên liệu)** cho **Foxy Adventure** theo đúng bố cục, vị trí và tỷ lệ wireframe chuẩn `1440 × 800 px`, mang phong cách **Cuốn Sách Giấy Kem Ấm & Bìa Rừng** (Phương án 2 đã được duyệt trên bản xem trước).

## 2. Mục tiêu (Goals) & Phi mục tiêu (Non-Goals)
- **Goals**:
  - Giữ nguyên cấu trúc và tỷ lệ chuẩn từ wireframe:
    - Khung sách chính: `1440 × 800 px` (căn giữa màn hình, tự co giãn theo chiều cao viewport hoặc giữ tỷ lệ 1.8:1).
    - Trang trái: Tiêu đề `INVENTORY` phía trên + lưới `4 × 4` ô nguyên liệu kích thước `600 × 600 px` bên dưới.
    - Trang phải: Ô ảnh Preview vuông phẳng (`300 × 300 px`) phía trên (chỉ chứa hình nguyên liệu) + vùng Mô tả bên dưới **không có khung bo**, gồm: Tên nguyên liệu, Nhãn (pill badge) **Vị trí rơi**, và đoạn văn **Mô tả tác dụng**.
  - Các ô trong lưới 4×4 và ô Preview đều **phẳng hoàn toàn** (`#D5C7AC` trên mặt giấy `#E5DAC3`), không có viền nổi hay bóng đổ thụt vào.
  - Ô đang được chọn hiển thị **4 dấu góc vuông** (corner brackets `#D4953B`).
  - Số lượng nguyên liệu hiển thị ở góc dưới bên phải mỗi ô bằng **chữ số to, rõ** (`28 px` ở khung chuẩn `1440 × 800`), không có chữ `x`.
  - **Font chữ tiếng Việt không lỗi dấu và hợp phong cách sách cổ tích của game**: Dùng `SystemFont` / font serif & sans-serif hỗ trợ đầy đủ Unicode tiếng Việt (`Palatino Linotype`, `Georgia`, `Cambria`, `Segoe UI`, fallback mặc định của Godot) để dấu tiếng Việt tròn trịa, đồng nhất và không bao giờ bị lệch/lỗi glyph.
  - Có thể bật/tắt ngay trong màn chơi (phím `Tab` hoặc `I` / `B`, đóng bằng `Esc`) và đồng bộ số lượng thật của `AmberPickup.total` cùng các nguyên liệu trong game.
- **Non-Goals**:
  - Không có nút "Sử dụng / Nâng cấp" hay "Trang bị nhanh".
  - Không hiển thị vũ khí trong lưới (chỉ hiển thị nguyên liệu).

## 3. Các phương án đã cân nhắc (Approaches)
1. **Phương án A/B/C ban đầu (Panel UI nổi/lõm kiểu HUD)**: Đồng bộ với `UITheme` cũ nhưng các ô có viền nổi và nền thụt vào, không tạo cảm giác phẳng như trang sách.
2. **Phương án Sách Giấy Xám Ấm**: Giống màu ảnh tham khảo nhưng hơi lạnh so với tông rừng/hổ phách của Foxy Adventure.
3. **Phương án được chọn — Sách Giấy Kem Ấm & Bìa Rừng**: Bìa xanh rừng thẫm (`#28362E`), trang giấy kem ấm (`#E5DAC3`) có mép trang xếp chồng bên dưới và gáy sách ở giữa, ô phẳng (`#D5C7AC`), nhãn vị trí rơi bo tròn phẳng và chữ mô tả tác dụng in trực tiếp trên trang giấy.

## 4. Chi tiết kỹ thuật (Our Calls)
- Component chính: `ui/inventory/inventory_ui.gd` + `ui/inventory/inventory_ui.tscn` (kế thừa `Control`), kèm icon nguyên liệu vẽ sắc nét bằng vector/`Texture2D` để hiển thị đẹp ở cả ô nhỏ (`138 × 138 px`) và ô Preview lớn (`300 × 300 px`).
- Tích hợp vào màn chơi: `GameManager` tự gắn lớp `CanvasLayer` chứa `InventoryUI` khi vào `Level` (hoặc mở trực tiếpscene `ui/inventory/inventory_ui.tscn` bằng F6 để test độc lập), bấm `Tab` / `I` để mở/đóng túi đồ.
