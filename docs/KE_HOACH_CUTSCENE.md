# Kế hoạch In-Engine Cutscene & Chuyển động Diễn hoạt (Nài Bò & Đôi Bò)
**Dự án**: Đua Bò Bảy Núi – An Giang (Godot 4.8 Forward+, tối ưu GTX 1650 4 GB)  
**Phong cách đạo diễn**: **In-Engine Real-time Cutscene** kiểu *Black Myth: Wukong* (khóa góc máy đạo diễn, dựng hình thời gian thực bằng chính bộ model, trang phục, vết bùn và ánh sáng đang chơi — **0 file video MP4 nặng máy**).

---

## 1. Vì sao chọn In-Engine Cutscene thay vì Pre-rendered (FMV)?

| Tiêu chí | In-Engine Real-time Cutscene (Chọn) | Pre-rendered Video (MP4) |
| :--- | :--- | :--- |
| **Dung lượng & RAM** | **~15 KB GDScript**, dùng chung VRAM sẵn có (~1.75 GB) | 200–800 MB/đoạn video 1080p |
| **Đồng bộ trang phục & bối cảnh** | Tự động khớp **đội bò đang chọn** (Trắng/Vàng), **bùn bám thật**, và **buổi sáng/trưa/chiều vàng** đang chơi | Cố định theo video gốc, dễ lệch màu khi chuyển vào gameplay |
| **Chuyển cảnh vào gameplay** | **Liền mạch 0 ms** (camera trượt từ góc cận mặt trực tiếp về Chase Cam) | Chớp đen chuyển cảnh |
| **Chất lượng cận mặt (Close-Up)** | Tận dụng ngay **8 FACS Blend Shapes** (mắt/miệng/mày/mũi) + xương mắt `eye_L`/`eye_R` + **DoF xoá phông** + **Rim Light mặt** | Đẹp sẵn nhưng tốn công render offline trong Blender (đã bỏ Blender) |

---

## 2. Kiến trúc 3 Tầng Chuyển Động Trong Cutscene

### Tầng A — Khuôn mặt Nài Bò (Cận mặt Close-Up chuẩn mắt & miệng)
Tận dụng trực tiếp rig 36 xương + **8 GPU FACS Blend Shapes** có sẵn trong [doi_bo.gd](file:///home/buidi/Documents/duabo/game/thu_tuc/doi_bo.gd):
1. **Ánh mắt có hồn (`eye_L`, `eye_R` + `blink_L`, `blink_R`)**:
   - Đảo tròng mắt nhìn thẳng vào ống kính (`Look-At Camera` theo góc xoay đầu), kết hợp vi đảo mắt (`micro-saccade`) và **chớp mắt bất đối xứng sinh học** (mắt trái dẫn mắt phải 18 ms) để mắt không bị "đơ tượng".
   - Đèn `SpotLight3D` siêu nhẹ (không đổ bóng) tạo **catchlight** (đốm sáng phản chiếu trong giác mạc) và ánh sáng viền gò má ở cảnh cận mặt.
2. **Lip-Sync & Biểu cảm Miệng/Mày theo nhịp thoại**:
   - Khớp cử động miệng thủ tục theo âm tiết phụ đề thoại (`shout_urge` mở hàm + `breath_flare` phồng cánh mũi/môi + `grit_strain` cắn răng) có kiểm soát đối kháng (`antagonist clamping`) không méo môi.
   - Chuyển trạng thái cảm xúc theo mạch kịch bản: `focus` (nhíu mày quan sát) → `grin` (nhếch mép thách thức) → `shout` (gầm hét thúc bò) → `grin` (mỉm cười chiến thắng).
3. **Sắc mặt sinh lý & Khăn rằn**:
   - Điều khiển `sac_mat_do` (hồng hào/căng máu gò má) và `bieu_cam_cang` (nếp nhăn trán/đuôi mắt), kết hợp **12 xương khăn rằn `SpringBoneSimulator3D`** bay phần phật trong gió chiều Bảy Núi.

### Tầng B — Chuyển động Biểu diễn Đôi Bò Bos indicus (35 xương)
Điều khiển bổ trợ trên [bo_dua.gd](file:///home/buidi/Documents/duabo/game/thu_tuc/bo_dua.gd) trong thời gian Cutscene mà không làm hỏng hệ thống chạy đua:
1. **Dậm móng sục bùn (`Hoof Pawing`)**: Chân trước (`FL`/`FR`) nhấc cong rồi quào mạnh xuống nước bùn theo nhịp hăng tiết, kích hoạt phản lực nhẹ lên u vai `hump` và cột sống `thorax`/`lumbar`.
2. **Hất đầu & Khịt mũi thị uy (`Head Toss & Snort`)**: Lò xo cổ `neck1`/`neck2` + `head` cúi thấp lộ cặp sừng cong rồi hất ngược lên, hai tai `ear_L`/`ear_R` ép ra sau đầy khí thế, đuôi `tail1` quất ngang.
3. **Phì hơi trắng từ lỗ mũi (`Nostril Steam VFX`)**: Hệ hạt `GPUParticles3D` siêu nhẹ (16 hạt sương ấm ngược nắng) phụt ra đúng tọa độ mũi bò khi gầm hất đầu trước giờ xuất phát!

### Tầng C — Đạo Diễn Máy Quay & Điện Ảnh (Camera Rig + UI Điện ảnh)
Đóng gói toàn bộ trong module độc lập [cutscene_dien_anh.gd](file:///home/buidi/Documents/duabo/game/thu_tuc/cutscene_dien_anh.gd):
- **Khóa cứng điều khiển camera người chơi** (`_khoa_cam = true`) khi Cutscene đang phát; có nút `[SPACE / ESC] Bỏ qua` gọn ở góc dưới phải.
- **Khung điện ảnh Letterbox 2.39:1**: Hai dải đen trên/dưới trượt mượt (`ease-out`) khi vào/ra cắt cảnh; tạm ẩn toàn bộ HUD gameplay.
- **Độ sâu trường ảnh (Depth of Field Bokeh)**: Chỉ bật `dof_blur_far_enabled` trên `CameraAttributesPractical` khi quay cận mặt (`2.4–3.2 m`) để làm mờ hậu cảnh như ống kính 85 mm điện ảnh, **tự tắt hoàn toàn khi vào gameplay** để giữ hiệu năng GTX 1650.
- **Thẻ Danh Hiệu Đối Thủ kiểu *Black Myth: Wukong***: Bảng chữ thư pháp/cổ điển ánh vàng kim giới thiệu tên & biệt danh nài đối thủ theo từng vòng Mùa Giải:
  - Vòng 1 (Tứ Kết Hội Làng): **ÚT TÈO RẪY CÁT** — *Nài Bò Trẻ Xã Châu Lăng*
  - Vòng 2 (Bán Kết Tri Tôn): **CHÚ SÁU SÓC XOÀI** — *Lão Nài Sình Lầy Tri Tôn*
  - Vòng 3 (Chung Kết Bảy Núi): **ÔNG TƯ TÀ PẠ** — *Đương Kim Vô Địch Bảy Núi*

---

## 3. Ba Phân Cảnh Cutscene Triển Khai Trong Game

| Cutscene | Thời lượng | Mục đích & Nhịp đạo diễn (Shot Breakdown) |
| :--- | :---: | :--- |
| **1. `INTRO_TRAN_DAU`** *(Trước giờ xuất phát)* | ~7.6 giây | **Shot 1 (0–2.3s)**: Dolly thấp sát mặt nước ngang 2 đôi bò dậm móng phì hơi mũi trước vạch đỏ-vàng.<br>**Shot 2 (2.3–5.1s)**: **Boss Intro Close-Up** cận mặt nài đối thủ + DoF xoá phông + Thẻ Danh Hiệu + lip-sync lời thách đấu + vung gậy xà-lul.<br>**Shot 3 (5.1–7.6s)**: **Hero Push-In Close-Up** cận mặt nài người chơi nhíu mày → chớp mắt → hô đáp trả, đôi bò hất đầu gầm → trượt mượt về Chase Cam đếm ngược `3-2-1 THẢ BÒ!`. |
| **2. `VONG_THA_MINI`** *(Chuyển Vòng Hô → Vòng Thả)* | ~1.6 giây | Slow-mo `0.45×`, letterbox mỏng, máy quay lia ngang cận mặt nài vung xà-lul & đôi bò tung bọt nước khi bước vào Vòng Thả quyết định. |
| **3. `OUTRO_CHIEN_THANG`** *(Sau khi Chạm Bừa / Cán Đích)* | ~4.2 giây | Góc quay thấp 3/4 đẩy vào **cận mặt nài chiến thắng mỉm cười (`grin`)**, giơ cao cây xà-lul, đôi bò hất đầu giữa ánh nắng chiều vàng & tiếng trống chiêng reo hò, rồi hiện thẻ kết quả chung cuộc. |

---

## 4. Quy chuẩn Tối ưu Hiệu năng trên GTX 1650
- **0 cấp phát trong vòng lặp Cutscene**, 1 đèn fill portrait không đổ bóng, 2 emitter hơi thở mũi tổng cộng 32 hạt.
- **Tắt DoF + đèn portrait ngay khi thoát Cutscene** → 0% ảnh hưởng lên FPS lúc đua.
- **Chơi lại bất kỳ lúc nào**: Phím `[K]` để xem Cutscene Intro bất kỳ lúc nào, `[SPACE]` hoặc `[ESC]` để bỏ qua tức thì vào thẳng vạch xuất phát.
