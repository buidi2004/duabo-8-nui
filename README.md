# Đua Bò 8 Núi · Tỉnh Mèo (Godot 4.8 — Android & PC)

Game 3D mô phỏng lễ hội **Đua Bò Bảy Núi (An Giang)** dựng bằng **Godot Engine 4.8**, tối ưu sâu cho cả **Android ARM64 (Vulkan Mobile / Samsung Galaxy Note 20 Ultra)** và **PC Linux Forward+**.

## Tải bản cài Android (APK Release `arm64-v8a`)

- **Trang phát hành (GitHub Releases):** https://github.com/buidi2004/duabo-8-nui/releases/tag/v1.0.0
- **Tải trực tiếp APK (`460 MB`, đã ký v2/v3):**
  [DuaBo8Nui_Note20U_arm64.apk](https://github.com/buidi2004/duabo-8-nui/releases/download/v1.0.0/DuaBo8Nui_Note20U_arm64.apk)

### Cài đặt trên điện thoại Android
1. Mở link tải trực tiếp ở trên bằng trình duyệt trên điện thoại để tải `DuaBo8Nui_Note20U_arm64.apk`.
2. Chạm mở file APK và cho phép cài ứng dụng từ trình duyệt (nếu Android hỏi).
3. Hoặc cài qua máy tính bằng ADB:
   ```bash
   adb install -r DuaBo8Nui_Note20U_arm64.apk
   ```

## Tính năng & Tối ưu nổi bật (`v1.0.0`)
- **Động lực học Bekker 60 Hz & Dây cương XPBD 17 nút**: mô phỏng lún bùn thực, lướt nước, phản hồi thăng bằng nài bò 36 xương & bò 41 xương, chống xuyên bừa/ách.
- **Khu Chuồng Bò 3D chuẩn Miền Tây & Dắt bò ra sân**: chăm bò, đeo ách, móc bừa, cầm dây mũi dắt đôi bò từ chuồng qua bờ đê xuống lòng sân bùn và lên bừa thi đấu trực tiếp.
- **Tối ưu tầng thấp Vulkan Mobile (0% giảm độ nét)**:
  - Render **Native `1.00×`** ở mức đồ họa **Cao**, Auto-DRS thích ứng, MSAA 2× + ASTC/ETC2.
  - Back-face culling phần cứng cho ~460k tam giác khối đặc & thân cây, tối ưu băng thông normal/roughness trên 13 shader, giải phóng 33 MB bộ đệm `.bin` thô sau khi dựng bản đồ.
  - Giao diện cảm ứng Mobile ngang 19.3:9 / 20:9 / 16:9 đầy đủ nút điều khiển (đua bò, dắt bò, khám phá Chùa Miêu Tiên).

## Cấu trúc mã nguồn trong repo
- `game/scripts/` & `game/thu_tuc/`: mã nguồn GDScript cốt lõi (luật đua, vật lý đôi bò/bừa/bùn, chuồng bò, điều khiển cảm ứng Mobile, tối ưu đồ họa).
- `game/shaders/` & `game/thu_tuc/shaders/`: toàn bộ shader PBR tối ưu cho Mali-G77 / Adreno / Desktop Vulkan.
- `game/scenes/`: màn hình tải game (`man_hinh_tai_game.tscn`) & sân đua chính (`duong_dua_thu.tscn`).
- `tools/`: script sinh tài nguyên và đóng gói (`dong_goi_android.sh`, `dong_goi.sh`, `mo.sh`).
- `docs/`: tài liệu thiết kế & cẩm nang tài nguyên 3D.

> **Lưu ý:** File cài đặt APK (`460 MB`) và các gói tài nguyên 3D nhị phân dung lượng lớn không đẩy trực tiếp vào lịch sử Git (giới hạn 100 MB/file của GitHub) mà được phát hành qua mục **Releases**.
