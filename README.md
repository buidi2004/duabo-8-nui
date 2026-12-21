<div align="center">

# 🐂 Đua Bò 8 Núi · Tỉnh Mèo

**Game 3D mô phỏng Lễ hội Đua Bò Bảy Núi (Sene Dolta · Tri Tôn, An Giang) trên Godot Engine 4.8**  
*Động lực học bùn Bekker 60 Hz · Dây cương XPBD 17 nút · Bò 41 xương IK · Chuồng Bò Miền Tây 3D · Vulkan Forward+ & Mobile*

[![Godot 4.8](https://img.shields.io/badge/Godot-4.8_Vulkan-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Android APK v1.4.0](https://img.shields.io/badge/Android_APK-v1.4.0_(206_MB)-3DDC84?style=for-the-badge&logo=android&logoColor=black)](https://github.com/buidi2004/duabo-8-nui/releases/tag/v1.4.0)
[![Windows x86_64](https://img.shields.io/badge/Windows_PC-v1.1.0_(558_MB)-0078D6?style=for-the-badge&logo=windows&logoColor=white)](https://github.com/buidi2004/duabo-8-nui/releases/tag/v1.1.0)
[![60+ FPS Mobile](https://img.shields.io/badge/Note_20_Ultra-60+_FPS_TBDR-F5B82E?style=for-the-badge)](https://github.com/buidi2004/duabo-8-nui/releases/tag/v1.4.0)

<br/>

<img src="docs/media/02_dua_bo_can_canh.jpg" alt="Đua Bò 8 Núi · Cận cảnh đôi bò phi nước đại trên ruộng bùn hoàng hôn" width="100%" />

*Hai đôi bò đua Bảy Núi rượt đuổi sát nút trong nắng chiều vàng — sóng bùn Kelvin, phản chiếu SSR bùn ướt và 566 khán giả hò reo quanh bờ đê.*

</div>

---

## 🎬 Video Gameplay Trailer & Xem Trước Trực Tiếp

<div align="center">

### ▶️ Xem nhanh trực tiếp (4 cảnh thực tế ghi từ Godot 4.8 Forward+)
<img src="docs/media/gameplay_preview.gif" alt="Đua Bò 8 Núi - Gameplay Preview GIF (Đua bùn 60Hz, Chuồng Bò Miền Tây & Tự tay dắt bò ra sân)" width="88%" />

<br/><br/>

### 🎞️ Trailer Gameplay HD (`1280×720 · 30 FPS · H.264 MP4`)
Bấm trực tiếp vào khung bên dưới để xem / tải trọn bộ video mượt **30 FPS HD**:

<a href="https://github.com/buidi2004/duabo-8-nui/releases/download/v1.4.0/DuaBo8Nui_Gameplay_Trailer_720p.mp4">
  <img src="docs/media/video_trailer_poster.jpg" alt="Bấm để xem Video Gameplay Trailer 720p 30 FPS (MP4)" width="88%" />
</a>

> **[⬇️ Tải / Xem Video Trailer 720p 30 FPS (`DuaBo8Nui_Gameplay_Trailer_720p.mp4` · 12.5 MB)](https://github.com/buidi2004/duabo-8-nui/releases/download/v1.4.0/DuaBo8Nui_Gameplay_Trailer_720p.mp4)**

</div>

---

## 📥 Tải Game Ngay (Android & PC)

| Nền tảng | Phiên bản mới nhất | Dung lượng | Backend đồ họa | Liên kết tải trực tiếp |
| :--- | :---: | :---: | :--- | :--- |
| **📱 Android (`arm64-v8a`)** | **`v1.4.0`** | **`206 MB`** | Vulkan Forward Mobile (TBDR FP16 · ASTC 3 tầng) | [**⬇️ Tải APK Release `v1.4.0`**](https://github.com/buidi2004/duabo-8-nui/releases/download/v1.4.0/DuaBo8Nui_Note20U_arm64.apk) · [Chi tiết](https://github.com/buidi2004/duabo-8-nui/releases/tag/v1.4.0) |
| **🪟 Windows (`x86_64`)** | **`v1.1.0`** | **`558 MB`** | Vulkan Forward+ (FSR2 · AMD CAS · SSR · VolFog) | [**⬇️ Tải Windows ZIP `v1.1.0`**](https://github.com/buidi2004/duabo-8-nui/releases/download/v1.1.0/DuaBo8Nui-Windows-x86_64.zip) · [Chi tiết](https://github.com/buidi2004/duabo-8-nui/releases/tag/v1.1.0) |
| **🐧 Linux (`x86_64`)** | `main` | Build tại chỗ | Vulkan Forward+ (chạy `./tools/dong_goi_linux.sh`) | Xem mục [Tự chạy & đóng gói từ mã nguồn](#️-tự-chạy--đóng-gói-từ-mã-nguồn) |

<details>
<summary><b>📲 Hướng dẫn cài đặt nhanh trên điện thoại Android (Galaxy Note 20 Ultra / ARM64)</b></summary>

1. Bấm link **[Tải APK Release `v1.4.0` (206 MB)](https://github.com/buidi2004/duabo-8-nui/releases/download/v1.4.0/DuaBo8Nui_Note20U_arm64.apk)** trên điện thoại Android và mở file để cài đặt *(cho phép cài từ nguồn không xác định nếu Android yêu cầu)*.
2. Hoặc cài qua máy tính bằng ADB:
   ```bash
   adb install -r DuaBo8Nui_Note20U_arm64.apk
   ```
3. **Mẹo giữ 60+ FPS mát máy trên Exynos 990 / Note 20 Ultra**: Rút cáp sạc (hoặc bật *Pause USB Power Delivery* trong *Samsung Game Booster*) khi chơi lâu để GPU Mali-G77 giữ xung nhịp cao `455–572 MHz`.

</details>

---

## 📸 Thư Viện Hình Ảnh Thực Tế Trong Game

### 1. Sảnh Vào Kính Mờ 3D & Đua Bò Bùn Thực Chiến (PC Forward+ `1600×900`)

<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/media/01_sanh_vao_3d.jpg" alt="Sảnh Vào Game Kính Mờ 3D" width="100%" />
      <br/><b>Sảnh Vào Game Kính Mờ 3D</b> — 5 chế độ chơi, 4 bộ tranh Bát Sơn hòa cảnh 3D trực tiếp & chỉnh đồ họa nhanh.
    </td>
    <td width="50%" align="center">
      <img src="docs/media/03_dua_bo_hud_pc.jpg" alt="Góc Thứ 3 Tự Cầm Lái + HUD PC" width="100%" />
      <br/><b>Cầm Lái Góc Thứ 3 & HUD Thực Chiến</b> — Thanh nhịp vàng thúc xà-lul, thăng bằng bừa, khoảng cách rượt đuổi & radar.
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="docs/media/04_nguoc_nang_thot_not.jpg" alt="Hoàng hôn ngược nắng rừng thốt nốt" width="100%" />
      <br/><b>Ngược Nắng Rừng Thốt Nốt Chiều Vàng</b> — Ánh nắng xiên qua tán thốt nốt, cổng Khmer & bùn văng tung tóe.
    </td>
    <td width="50%" align="center">
      <img src="docs/media/05_toan_canh_le_hoi.jpg" alt="Toàn cảnh trường đua và dãy 8 Núi" width="100%" />
      <br/><b>Toàn Cảnh Lễ Hội 8 Núi</b> — Lòng chảo ruộng bùn, khán đài, 566 khán giả, cờ ngũ sắc & địa hình thật 3×3 km.
    </td>
  </tr>
</table>

### 2. Khu Chuồng Bò Miền Tây, Dắt Bò Ra Sân & Khám Phá Chùa Miêu Tiên

<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/media/06_chuong_bo_mien_tay.jpg" alt="Toàn cảnh Chuồng Bò 3 gian Miền Tây" width="100%" />
      <br/><b>Chuồng Bò 3 Gian Chuẩn Miền Tây</b> — Mái lá dừa, bảng đèn lồng, 6 bò & bê con, xe bò bánh gỗ, xe máy chở cỏ voi.
    </td>
    <td width="50%" align="center">
      <img src="docs/media/07_ban_tra_bep_cui_chuong_bo.jpg" alt="Góc sinh hoạt bàn trà Ông Hai và bếp củi" width="100%" />
      <br/><b>Góc Sinh Hoạt Nam Bộ</b> — Ông Hai bên bàn trà, bếp củi 3 ông táo nấu cháo cám bốc khói, lu nước da bò & gà thả vườn.
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="docs/media/08_dat_bo_ra_san.jpg" alt="Tự tay dắt đôi bò kéo bừa từ Chuồng ra Sân đấu" width="100%" />
      <br/><b>Tự Tay Dắt Đôi Bò Ra Sân Đấu</b> — Vác xà-lul, cầm dây mũi lò xo dẫn đôi bò kéo bừa gỗ qua bờ đê xuống lòng sân bùn.
    </td>
    <td width="50%" align="center">
      <img src="docs/media/09_chua_mieu_tien_di_bo.jpg" alt="Đi bộ khám phá Chùa Miêu Tiên Khmer" width="100%" />
      <br/><b>Đi Bộ Khám Phá Chùa Miêu Tiên</b> — Kiến trúc chùa Khmer mái 3 tầng uốn cong, tháp vàng đôi & xóm làng Tri Tôn.
    </td>
  </tr>
</table>

### 3. Trải Nghiệm Android Mobile (`19.3:9` Galaxy Note 20 Ultra · `v1.4.0`)

<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/media/10_mobile_dua_bo_note20u.jpg" alt="Giao diện Đua Bò Android Note 20 Ultra" width="100%" />
      <br/><b>Đua Bò Cảm Ứng 2 Ngón (`19.3:9`)</b> — Cần gạt lái trái + cụm nút phải (Thúc Xà-Lul, Ghìm, Chọc Trái/Phải, Núp Gió, Hô Hây).
    </td>
    <td width="50%" align="center">
      <img src="docs/media/11_mobile_dat_bo_note20u.jpg" alt="Dắt Bò Từ Chuồng Ra Sân trên Android" width="100%" />
      <br/><b>Dắt Bò Ra Sân Trên Điện Thoại</b> — Đầy đủ nút Dắt/Thả Dây, Lên Bừa, Đổi góc nhìn, tỉ lệ chữ to rõ dễ bấm, 60+ FPS.
    </td>
  </tr>
</table>

---

## ✨ Tính Năng Nổi Bật & Công Nghệ 3D

- **⚙️ Vật lý Đua Bò Bùn Chuyên Sâu (60 Hz)**:
  - Mô phỏng đất lún theo cơ học **Bekker 60 Hz**, lực cản thủy động bùn phi tuyến, lướt nước (*hydroplaning*) và 10 răng bừa cày rãnh thực vào bản đồ vệt lún động (`VetLunDong`) đồng bộ 1-1 với shader mặt bùn sóng chữ V Kelvin.
  - Khớp nối cơ khí thực giữa **ách gỗ nghiêng theo bước chạy lệch pha**, cán bừa cứng, trượt văng đuôi ly tâm khi ôm cua, cùng **dây cương & dây mũi XPBD 17 nút** co giãn theo nhịp chạy.
  - Luật đua chuẩn lễ hội Sene Dolta: **Vòng 1 (*Vòng Hô*)** giữ đội hình & nhịp đều, **Vòng 2 (*Vòng Thả*)** bứt tốc rượt đuổi chạm bừa đôi trước hoặc về đích trước để chiến thắng.
- **🦴 Giải Phẫu & Gắn Xương Thế Hệ Mới**:
  - **Bò đua Zebu Bảy Núi (41 xương)**: khóa móng chống trượt (*Zero-Slide Foot-Locking*) bằng **TwoBoneIK3D**, lò xo cột sống/cổ theo lực phản đất (GRF), tai cụp/yếm cổ/đuôi 4 đốt chạy **SpringBoneSimulator3D**, kèm 6 trạng thái biểu cảm & hành vi đứng nghỉ/đi chậm/nhai cỏ.
  - **Nài bò & Nhân vật MakeHuman (36 xương)**: giải Leg IK giữ 2 bàn chân dính chặt trên ván bừa đang xóc, con lắc ngược giữ thăng bằng theo gia tốc dọc & lực ly tâm, 12 xương khăn rằn bay theo gió.
- **🏡 Chuồng Bò 3 Gian Miền Tây & Thế Giới Mở Thu Nhỏ**:
  - Đầy đủ vòng đời trước trận: chăm bò trong chuồng → phụ tá khiêng ách & móc bừa → người chơi tự cầm dây mũi dắt đôi bò từ Chuồng qua bờ đê xuống lòng sân bùn rồi leo lên bừa khai cuộc ngay!
  - Xuống bừa đi bộ khám phá tự do **Chùa Miêu Tiên Khmer**, khán đài, xóm nhà sàn và rặng thốt nốt dưới **3 buổi ánh sáng thiên văn thực** (Sáng bình minh · Trưa nắng · Chiều vàng, vĩ độ `10.38°B` Tri Tôn).
- **🏆 6 Chế Độ Chơi**: Đua 2 Vòng Truyền Thống · Mùa Giải 4 Vòng (chăm & nâng cấp tốc độ / sức bền / bám bùn) · Bấm Giờ Ghost · Lôi Đài · Đối Kháng 2 Người (chia đôi màn hình) · Khám Phá & Dắt Bò.

---

## 🚀 Tiến Trình Tối Ưu Chuyên Sâu Android (`v1.0.0 → v1.4.0`)

Giữ nguyên **100% cảnh vật, công trình, 588 khán giả, Chuồng Bò & độ sắc nét hiển thị** — không đụng chạm bản PC Forward+:

| Chỉ số đo (Forward Mobile `19.3:9`) | `v1.0.0` (Gốc) | `v1.2.0` | `v1.3.0` | **`v1.4.0` (Hiện tại)** | Mức cải thiện |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Dung lượng APK Release (`arm64-v8a`)** | `460 MB` *(613 MB thô)* | `450 MB` | `329 MB` | **`206 MB`** | **-55.2%** *(-66.4% so với gốc)* |
| **Khối texture `.ctex` trong APK** | `~320 MB` | `309.8 MB` | `188.5 MB` | **`66.1 MB`** | **-79.3%** băng thông VRAM |
| **Tam giác Đua Bò (`vis_tri`)** | `504,189 tris` | `349,784 tris` | `253,318 tris` | **`248,327 tris`** | **-50.7%** tải Tiler Mali-G77 |
| **Tam giác bóng đổ Đua Bò (`sh_tri`)** | `106,316 tris` | `45,958 tris` | `43,838 tris` | **`25,544 tris`** | **-76.0%** lượt shadow pass |
| **GPU Vertex Buffer VRAM (`buf`)** | `110 MB` | `110 MB` | `110 MB` | **`58 MB`** | **-47.3%** (rút gọn lưới `bo`/`nai` Mobile) |
| **FPS Đua Bò / Dắt Bò / Chuồng Bò** *(capture)* | — | `— / — / 35` | `33 / 47 / 47` | **`73 / 73 / 59 FPS`** | **+121% Đua Bò · +69% Chuồng Bò** |

<details>
<summary><b>🔬 Chi tiết kỹ thuật tối ưu Vulkan Mobile TBDR (Mali-G77 Valhall & Exynos 990)</b></summary>

- **13 Shader nhánh Mobile riêng (`*_mobile.gdshader`)**: FP16 `mediump`, `varying mediump vec4` 64-bit packing, đẩy tính UV lên `vertex()` tránh Dependent Texture Read, `Terrain3D` Coherent Single-Layer Early-Out (`id_w < 0.02`) + bỏ normal map ở xa `> 65 m`, mái lá Chuồng Bò Opaque kích hoạt Early-ZS/FPK.
- **Bảo vệ Vulkan Subpass Tonemap & Độ sắc nét `0.72×`**: Bù `texture_mipmap_bias = -0.38` + AF `4×`, tắt Kawase Glow ở mức Thấp/Trung Bình (0 MB Tile Flush ra LPDDR5), làm nóng 10 Vulkan PSO ngay sau màn hình tải (`man_hinh_tai_game.gd`).
- **Đa luồng & Nén phần cứng ASTC 3 tầng + Cắt `Mip 0` riêng APK**: `thread_model = 2` tránh đánh thức nhân nóng Exynos M5, chia nhịp 30 Hz xen kẽ cho AI IK/XPBD ở xa, ASTC `4×4 / 6×6 / 8×8` + [tools/cat_mip0_android.py](tools/cat_mip0_android.py) cắt `Mip 0` trên 115 texture tầm trung/xa trong APK (giữ nguyên 100% độ nét 53 texture Hero/UI và PC BC7).

</details>

---

## 🎮 Điều Khiển Nhanh (PC & Mobile)

| Chức năng | PC (Bàn phím & Chuột) | Android Mobile (Cảm ứng ngang) |
| :--- | :--- | :--- |
| **Lái đôi bò / Di chuyển đi bộ** | `W / A / S / D` hoặc phím mũi tên | Cần gạt cảm ứng bên trái (đa chạm 2 ngón) |
| **Thúc xà-lul (canh Nhịp Vàng)** | `Space` hoặc `W` | Nút đỏ **`THÚC XÀ-LUL`** góc dưới phải |
| **Ghìm bừa / Chọc mông bò Trái–Phải** | `S` (Ghìm) · `Q` / `X` (Chọc làn) | Nút **`GHÌM`**, **`CHỌC T`**, **`CHỌC P`** |
| **Núp gió ôm cua / Hô Hây cổ vũ** | `Shift` (Núp gió) · `H` (Hô Hây) | Nút **`NÚP GIÓ`** · **`HÔ HÂY`** |
| **Dắt đôi bò từ Chuồng / Lên–Xuống bừa** | `F` (Dắt/Thả dây) · `E` (Lên/Xuống bừa) | Nút **`DẮT BÒ`** / **`LÊN BỪA`** / **`ĐI BỘ`** |
| **Camera, Chuồng Bò & Ẩn Trỏ Chuột** | `C` (5 góc) · `V` (FP/TP) · `B` (Chuồng Bò) · **`Tab`** (Tắt/Bật trỏ chuột 360°) · giữ **`Alt`** (tạm hiện trỏ) | Vuốt vùng trống xoay 360° · chụm 2 ngón zoom · thanh công cụ góc trên phải |
| **Đồ họa nhanh & Thời gian trong ngày** | `F1/F2/F3` (Thấp/Vừa/Cao) · `F10` (FSR2/Native) · `F11` (CAS) · `1/2/3` (Sáng/Trưa/Chiều) · `U` (Ẩn HUD) | Menu cài đặt nhanh góc trên (hoặc trong Sảnh Vào Game) |

---

## 🛠️ Tự Chạy & Đóng Gói Từ Mã Nguồn

### Cấu trúc mã nguồn
```text
duabo/
├── game/
│   ├── scenes/               # man_hinh_tai_game.tscn (Loading Landscape) & duong_dua_thu.tscn (Sân chính)
│   ├── scripts/              # Luật đua, vật lý sân bùn, camera 360°, ánh sáng thiên văn, UI PC/Mobile
│   ├── shaders/              # Shader bùn Kelvin, bầu trời HDRI, Terrain3D Mobile, kính mờ UI
│   └── thu_tuc/              # Bò 41 xương IK, Đôi bò + bừa + XPBD, Chuồng Bò Miền Tây 3D, kiến trúc Khmer
├── tools/
│   ├── mo.sh                 # Chạy nhanh bản demo / mở Godot Editor
│   ├── dong_goi_android.sh   # Xuất APK Release arm64-v8a + cắt Mip 0 + zipalign + ký apksigner
│   ├── cat_mip0_android.py   # Công cụ cắt Mip 0 chuẩn GST2 riêng cho APK Android (0 ảnh hưởng PC)
│   ├── dong_goi_linux.sh     # Đóng gói bản phát hành PC Linux x86_64
│   └── dong_goi_windows.sh   # Đóng gói bản phát hành PC Windows x86_64
└── docs/
    ├── media/                # 11 ảnh thực tế + GIF xem trước + Poster Trailer Video cho README
    ├── KE_HOACH.md           # Tài liệu thiết kế game
    └── CAM_NANG_3A_TAI_NGUYEN.md
```

### Lệnh chạy nhanh (Linux + Godot 4.8)
```bash
# 1. Chạy thử trực tiếp bằng Godot 4.8
./tools/mo.sh demo

# 2. Đóng gói bản phát hành Android APK Release (arm64-v8a, ~206 MB)
./tools/dong_goi_android.sh

# 3. Đóng gói bản phát hành PC Linux / Windows
./tools/dong_goi_linux.sh
./tools/dong_goi_windows.sh
```

> **Lưu ý về tài nguyên nhị phân:** Các gói tài nguyên 3D gốc (`art_source/`, `game/assets/`, `game/thu_tuc/gen/`, `game/thu_tuc/pbr/`) và bộ cài `.apk` / `.zip` dung lượng lớn được lưu tách khỏi lịch sử Git (giới hạn 100 MB/file của GitHub) và phát hành đầy đủ trong mục **[GitHub Releases](https://github.com/buidi2004/duabo-8-nui/releases)**.
