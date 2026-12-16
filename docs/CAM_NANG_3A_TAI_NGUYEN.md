# Cẩm nang Tài nguyên 3A & Tối ưu Chuyên sâu cho GTX 1650 (4 GB VRAM)
Dự án: **Đua Bò Bảy Núi – An Giang** · Engine: **Godot 4.8 Forward+ (Vulkan, Linux)** · GPU đích: **NVIDIA GTX 1650 4 GB (TU117, ~3 TFLOPS, 128 GB/s, không có RT cores)**.

> [!IMPORTANT]
> Để đạt chất lượng tiệm cận AAA trên một card tầm phổ thông như GTX 1650 mà vẫn chạy mượt 60 FPS, không có "phép màu" trong shader đơn thuần — sức mạnh đến từ **2 trụ cột bắt buộc**:
> 1. **Tài nguyên quét ảnh thật (Photogrammetry / Photoscanned PBR)** cho vật liệu & mô hình nhân vật chính thay vì bề mặt trơn thủ tục.
> 2. **Kỹ thuật tối ưu cấp engine** (cắt nhỏ không gian MultiMesh, proxy/impostor cho cây xa, nướng nhiễu thành texture LUT thay vì tính FBM mỗi pixel, nén VRAM BPTC/S3TC, Occlusion Culling, LightmapGI tĩnh, FSR2).

---

## 1. So sánh chuyên sâu các nguồn tài nguyên 3D / PBR miễn phí trên mạng (cho dự án Đua Bò An Giang trên GTX 1650)

| Tiêu chí | **Poly Haven** | **ambientCG** | **Quixel Megascans (Fab)** | **Sketchfab (lọc Free)** | **Quaternius / Kenney** | **Tự quét (Meshroom + ĐT)** |
|---|---|---|---|---|---|---|
| **Bản quyền thương mại** | **CC0** (tự do 100%, không cần ghi nguồn) | **CC0** (tự do 100%) | **Fab Standard License** (miễn phí mọi engine kể cả Godot, không bán lại file gốc) | **Hỗn hợp** (`CC0`, `CC-BY` cần ghi tác giả; **tránh `CC-BY-NC`**) | **CC0** | **100% sở hữu** |
| **Độ chân thật (3A)** | ★★★★★ (rất cao, đã tối ưu sẵn cho game) | ★★★★☆ (PBR rất tốt, 1K–8K) | ★★★★★+ (đỉnh cao photogrammetry AAA) | ★★☆☆☆ – ★★★★★ (rất chênh lệch) | ★★☆☆☆ (low-poly stylized) | ★★★★★ (đúng 100% đồ vật An Giang) |
| **Nhẹ máy / Hợp GTX 1650** | Rất tốt (tải bản `1K` JPEG/GLTF nhẹ VRAM) | Rất tốt (tải `1K-JPG`/`2K-JPG`) | Cần chọn **LOD2/LOD3 + texture 1K/2K** (bản RAW/8K dễ tràn 4 GB VRAM!) | Phải kiểm tra `faceCount` (<35k cho hero) & nén texture lại | Cực nhẹ | Cần decimate xuống 5k–30k + bake normal |
| **Hợp nhất cho mảng nào trong Đua Bò?** | **HDRI 4K, PBR mặt đất/bùn/ngói/vỏ cây/vải/da, cây nhiệt đới & cỏ/đá rêu 3D** | Bổ sung **PBR bùn, rêu, dây thừng, vải, kim loại cổ** còn thiếu | **Đá núi Bảy Núi, bờ bùn, bụi cây/cỏ nhiệt đới, gỗ mục, tàn tích đá** chuẩn điện ảnh | **Nhân vật đặc thù**: **bò u Zebu, người miền Tây, nón lá, chùa Khmer, trâu, nhà tre** | **Không dùng cho bản 3A** (chỉ hợp prototype nhanh) | **Cái bừa gỗ, cái ách, lục lạc đồng, khăn rằn, cây thốt nốt thật** |
| **Kết luận chọn dùng** | **Nguồn chính #1** (đã tải thẳng qua API vào dự án) | **Nguồn bổ sung #2** (tải không cần tài khoản) | **Nguồn nâng cấp #3** (đăng nhập Fab miễn phí tải gói cây & đá) | **Nguồn nhân vật/kiến trúc #4** (chọn đúng file `CC-BY`/`CC0`) | Bỏ qua cho đồ hoạ thật | **Vũ khí bí mật** cho bản sắc Việt Nam không kho nào có |

### A. Tài nguyên **100% CC0** đã tải & tích hợp sẵn vào dự án (`game/thu_tuc/pbr/` + `game/assets/map/`)
| Nguồn | Dùng cho hạng mục nào trong Đua Bò An Giang | Ghi chú kỹ thuật & Đã tải |
|---|---|---|
| **[Poly Haven](https://polyhaven.com)** (API mở `api.polyhaven.com`) | **HDRI 4K bầu trời** (Sáng/Trưa/Chiều vàng), **PBR đất bùn/cỏ/đá granite/vỏ cây/ngói đất nung/vữa chùa/gỗ ván/da bò/vải cotton**, **cỏ & dương xỉ & bụi cây 3D** | **Đã tải thẳng vào dự án** (`game/thu_tuc/pbr/` + `game/assets/map/`): `brown_mud_02`, `brown_mud_dry`, `muddy_tracks`, `leafy_grass`, `rock_face`, `forest_leaves_02`, `bark_brown_02`, `clay_roof_tiles_02`, `clay_plaster`, `brown_planks_04`, `brown_leather`, `cotton_jersey`, `grass_medium_01`, `fern_02`, 4 HDRI 4K |
| **[ambientCG](https://ambientcg.com)** | Bổ sung hàng ngàn PBR 2K–4K: mái tranh/lá dừa (`Thatch`), bùn lầy có vệt nước (`Mud`), rêu tường chùa (`Moss`), kim loại đồng/vàng cổ (`Metal`/`Gold`), dây thừng (`Rope`), vải bố (`Fabric`) | Tải định dạng `2K-JPG` (nhẹ ổ cứng), tự đóng gói thành ORM để tiết kiệm VRAM |
| **[TextureCan](https://www.texturecan.com)** | Texture tường vữa cũ nhiệt đới, gỗ cũ, ngói âm dương, tre nứa | Đa số CC0, kiểm tra nhãn từng gói |
| **AWS Terrain Tiles (SRTM / Mapzen)** | **Độ cao thật dãy Bảy Núi An Giang** (Núi Cấm 701 m, Núi Cô Tô 599 m, Núi Dài 592 m, Núi Tà Pạ) | **Đã tích hợp thẳng** từ `art_source/map/dem_bay_nui.npy` vào lưới `nui.bin` |
| **OpenStreetMap (Overpass API)** | Bản đồ vị trí thật đường, kênh, chùa Tà Pạ, ranh giới ô ruộng huyện Tri Tôn & Tịnh Biên | Đã có dữ liệu gốc `art_source/map/osm_bay_nui.json` |
| **[Freesound.org](https://freesound.org)** (lọc `Creative Commons 0`) | Tiếng bùn nước bắn tung tóe (`mud splash`, `water gallop`), tiếng bò thở/rống (`bull snort`, `cow moo`), tiếng hò reo đám đông (`crowd cheer`), tiếng trống/nhạc ngũ âm, gió đồng lúa | Bắt buộc lọc license `CC0` để sạch bản quyền |

### B. Mô hình 3D Nhân vật, Bò U (Zebu) & Kiến trúc Khmer trên **Sketchfab** (tải trực tiếp định dạng `.glb/.gltf` — kiểm tra giấy phép)
Các đường dẫn sau đã được kiểm chứng còn sống qua API công khai của Sketchfab (cần đăng nhập Sketchfab miễn phí để tải file `.glb` gốc; nhớ ghi công tác giả với giấy phép `CC-BY`):

| Hạng mục | Mô hình tìm thấy | Mặt (faces) | Giấy phép | Link trực tiếp |
|---|---|---|---|---|
| **Bò u / Bò Bảy Núi (Zebu Bull)** | `Zebu Bull` | 23.376 | CC-BY | https://sketchfab.com/3d-models/none-8de29dda35fb4b4296a60908c9ff97c4 |
| **Bò u chi tiết cao** | `Brahman bull Zebu` | 33.804 | CC-BY | https://sketchfab.com/3d-models/none-3e2254015caa4c878347e2985a927edd |
| **Bò u high-poly (để bake normal)** | `Boi Zebu / bull Zebu` | 59.208 | CC-BY | https://sketchfab.com/3d-models/none-edcd0d2bd8ba4294b49cb9092c21a30e |
| **Bò u nhẹ cho LOD/AI** | `Zebu Cattle Bull animal` | 19.386 | CC-BY | https://sketchfab.com/3d-models/none-42130d7b6a0f4d54ab4ca6027122da7a |
| **Người miền Tây (Việt Nam)** | `Mẹ Miền Tây _ Lowpoly Female` | 19.098 | CC-BY | https://sketchfab.com/3d-models/none-819867da29104ba5895249ce3990858b |
| **Nón lá Việt Nam** | `Asian Conical Hat` | 3.234 | CC-BY | https://sketchfab.com/3d-models/none-4eed68df8fb84284a91f42a6c6e4569c |
| **Nhà tre / sàn nông thôn** | `Bamboo House` | 25.638 | CC-BY | https://sketchfab.com/3d-models/none-adb2010fd66f4f06b97c6e9ac5dfd713 |
| **Kiến trúc Khmer / Chùa** | `Ruin Ancient Temple - Khmer` | 5.000 | CC-BY | https://sketchfab.com/3d-models/none-26378463180d4dc1848dc0d758850d66 |
| **Trâu nước (bối cảnh ruộng)** | `Water Buffalo` | 30.200 | CC-BY | https://sketchfab.com/3d-models/none-52704a4f28eb437694affaed27dec3cb |
| **Xe gỗ nông thôn** | `Wooden cart` | 5.234 | CC-BY | https://sketchfab.com/3d-models/none-40d064c5b6a44eb395f56c5594e45ef9 |

> [!TIP]
> **Tránh `CC-BY-NC` (NonCommercial)** nếu bạn dự định bán game trên Steam/itch.io! Chỉ chọn **`CC0`** hoặc **`CC-BY`** (chỉ cần ghi tên tác giả trong phần Credits).

### C. Nguồn nâng chất lượng lên chuẩn Studio (Miễn phí / Open-Source)
1. **Chuyển động nhân vật (Mocap):**
   - **[Mixamo](https://www.mixamo.com)** (miễn phí, thương mại được): nạp model người từ `MakeHuman` lên, auto-rig + lấy hàng trăm động tác đứng thăng bằng, vỗ tay, hò reo, giơ tay, nhảy mừng, xuất `.fbx` thả thẳng vào Godot 4.8 (`ufbx` tích hợp sẵn).
   - **CMU Graphics Lab Mocap** & **Bandai Namco Research Motion Dataset** (mã nguồn mở cho nghiên cứu/tham chiếu).
2. **Photogrammetry tự quét đồ thật Việt Nam (không cần máy mạnh):**
   - Dùng điện thoại chụp 60–100 ảnh quanh cái bừa gỗ, cái ách, lục lạc đồng, nón lá, cây thốt nốt thật → quét bằng **Meshroom** (chạy CUDA trên chính GTX 1650!) hoặc **KIRI Engine / Polycam** (free tier xuất `.glb`) → cho ra mô hình 3D thật 100% đúng văn hóa An Giang.
3. **Thư viện cây & đá chất lượng điện ảnh:**
   - **[Fab.com](https://www.fab.com)** (Quixel Megascans): theo dõi mục **Limited-Time Free** hàng tháng (đôi khi có gói cây nhiệt đới, đá, bùn, lá cọ miễn phí dùng được trên mọi engine theo Fab Standard License — đọc kỹ điều khoản từng gói).
   - **Global Digital Heritage (GDH)** & **Wikimedia Commons**: lưu trữ nhiều bản quét 3D di sản Đông Nam Á (tượng Naga, phù điêu Khmer, tháp cổ) dạng CC0 / CC-BY.

---

## 2. Kiến trúc tối ưu chuyên sâu cho NVIDIA GTX 1650 (4 GB VRAM)

GTX 1650 mạnh về **rasterization + FP32 shader vừa phải**, nhưng có 3 điểm nghẽn chí mạng:
1. **Băng thông bộ nhớ chỉ 128 GB/s & 4 GB VRAM** → quá nhiều texture 4K không nén hoặc render native 1080p với nhiều pass hậu kỳ sẽ tụt FPS ngay.
2. **Fill-rate & Fragment ALU hạn chế** → tính nhiễu `fbm2()`/`fbm3()` nhiều vòng lặp trực tiếp trong fragment shader (đặc biệt trên mặt đất/bùn phủ kín màn hình) tốn 5–10 ms/khung hình.
3. **Không có Ray Tracing cores** → tuyệt đối tránh SDFGI mặc định, tránh quá nhiều đèn đổ bóng động.

### 6 kỹ thuật AAA đã áp dụng trực tiếp vào dự án (`game/thu_tuc/`)
| # | Nút cổ chai phát hiện | Giải pháp AAA đã cài đặt | Tác động |
|---|---|---|---|
| 1 | **MultiMesh khổng lồ không bị Frustum Cull** (25.787 bụi lúa, 683 cây thốt nốt, 850 khán giả nằm trong vài AABB khổng lồ bao trùm camera → vẽ hết cả sau lưng!) | **Chia lưới không gian (`_tao_mm_theo_o`)**: chia lúa thành ô `48×48 m`, khán giả `42×42 m`, cây xa `180×180 m` | Frustum + `visibility_range_end` cắt bỏ **70–85% tam giác** ngoài tầm nhìn |
| 2 | **683 cây thốt nốt × 5.176 tam giác** ở khoảng cách 200–1.200 m | **Proxy LOD 3 tầng**: `<108 m` full 3D + đổ bóng tạo god rays; `108–190 m` full 3D không bóng; `>190 m` **proxy 56 tam giác/cây** (`KT.thot_not_xa()`) | Giảm **>2 triệu tam giác** trên toàn đồng ruộng |
| 3 | **Tính `fbm2()` 25 lần/pixel** trong shader bùn (`bun_san_dua.gdshader`) và địa hình | **Nướng trước (Prebake) texture nhiễu 4 kênh `nhieu_bake.png` (`512×512` RGBA seamless)** → đổi vòng lặp toán học thành 1 lệnh đọc phần cứng `texture()` | Giảm mạnh chi phí fragment shader trên GTX 1650 |
| 4 | **Vẽ ẩn sau chùa & khán đài** | Bật **Occlusion Culling** (`use_occlusion_culling = true`) + đặt `BoxOccluder3D` bên trong Chùa Khmer và 2 khán đài | Bỏ qua pixel/mesh bị che khuất |
| 5 | **Bóng đổ trải rộng `185 m`** làm mềm bóng gần & tốn shadow pass | Thu hẹp `directional_shadow_max_distance = 138 m`, chỉ bật đổ bóng cho bò, nài, chùa, khán đài và hàng thốt nốt `<108 m` | Bóng gần sắc hơn ~32%, nhẹ shadow pass |
| 6 | **Vật liệu thủ tục trông như nhựa** | Nạp **6 bộ PBR quét ảnh thật CC0 Poly Haven (1K JPEG nén S3TC/BPTC)**: `clay_roof_tiles_02` (ngói chùa), `clay_plaster` (tường chùa), `brown_planks_04` (gỗ bừa/ách/nhà sàn), `bark_brown_02` (vỏ cây thốt nốt), `brown_leather` (lỗ chân lông da bò), `cotton_jersey` (thớ vải áo/khăn rằn) | Tăng mạnh độ chân thật cận cảnh mà chỉ thêm **~11 MB** dung lượng |

---

## 3. Lộ trình nâng cấp từ bản hiện tại lên "Chuẩn 3A thật" (4 bước thực chiến)
1. **Thay 2 nhân vật chính bằng mesh sculpt/scan chuẩn (tác động thị giác lớn nhất):**
   - Tải **Zebu Bull** (`CC-BY`, ~23k–33k mặt từ bảng Sketchfab trên) + **MakeHuman 1.3** (đã cài sẵn trong `tools/mo.sh makehuman`) xuất `.fbx` cho nài bò → ghép texture bùn & khăn rằn + bộ động tác Mixamo / IK chân bám mặt bùn.
2. **Bake LightmapGI cho kiến trúc tĩnh (Chùa Khmer, khán đài, nhà sàn):**
   - Trong Godot 4.8 đặt 1 node `LightmapGI` (`bounces = 3`, `directional = true`, `texel_scale = 0.5`) rồi nhấn **Bake Lightmaps** → có ánh sáng gián tiếp nảy từ mặt bùn & mái ngói đỏ lên cột chùa như phim điện ảnh mà **tốn 0 ms GPU thời gian thực** (thay cho SSIL).
3. **Octahedral Impostor cho cây thốt nốt & cây làng xa (`>150 m`):**
   - Dùng addon mã nguồn mở **Godot 4 Octahedral Impostors** để chụp 8×8 góc nhìn thật của cây thốt nốt thành 1 atlas texture (albedo + normal) → cây xa nhìn giống hệt 3D kể cả khi xoay camera, mà chỉ tốn **2 tam giác/cây**.
4. **Âm thanh 3D không gian (AudioStreamPlayer3D):**
   - Tải 5 âm thanh CC0 từ Freesound (tiếng móng bò dậm nước, tiếng bừa rẽ bùn, tiếng hò reo đám đông theo khoảng cách, tiếng trống lễ hội, tiếng gió thốt nốt) → cảm giác "thật" tăng gấp đôi ngay lập tức.

---

## 4. Kết quả đo thực tế trên máy (GTX 1650 4 GB, Linux Mint 22.3, 1280×720 mức Trung bình)

| Chỉ số (FSR2 0.77 + SSR + SSAO + Sương thể tích + 3D LUT + Bóng 2048px) | Đợt v1 (trước tối ưu) | Đợt v6c (Xóa góc vuông 90°) | Đợt v7c (5 kiểu nhà PBR & chuối) | **Đợt v8b (Tán thẻ lá thật, chuối rách gió, thốt nốt trĩu trái, xe máy, bàn thờ Thiên, Chùa Núi Cấm)** |
|---|---|---|---|---|
| **FPS cận cảnh đua bò (`01`)** | 12–27 FPS | 92 FPS | 92 FPS | **87 FPS** |
| **FPS toàn cảnh Bảy Núi (`02`)** | 28 FPS | 62 FPS | 92 FPS | **55 FPS** |
| **FPS đường làng & Chùa Khmer (`03`)** | — | 62 FPS | 62 FPS | **55 FPS** |
| **Tam giác trung bình** | 1.965k–2.154k tris | 526k–1.023k tris | 621k–999k tris | **642k–1.051k tris** |
| **VRAM sử dụng** | 874 MB | 1.302 MB | 1.537 MB | **1.559 MB (~38% / 4 GB)** |
| **Lỗi render** | 0 | 0 | 0 | **0** |

> [!TIP]
> **Năm bài học tối ưu đắt giá nhất đo trực tiếp trên GTX 1650:**
> 1. **Tránh từ khóa `TIME` trong `shader_type sky`:** Chỉ 1 biến `TIME` trong sky shader khiến Godot nướng lại radiance cubemap `256×256×6` mỗi khung hình (tụt từ **60 → 17–20 FPS**). Bỏ `TIME` + dùng `Sky.PROCESS_MODE_INCREMENTAL` lấy lại ngay **+40 FPS**!
> 2. **Tán cây 2-surface dùng thẻ nhánh lá alpha-cutout thật (`tan_la_card.gdshader`):** Thay khối tán SDF nặng `6.104 tris` bằng **72–63 thẻ cành lá uốn vòm (`738–854 tris/cây` — nhẹ hơn 7 lần!)** vừa cho rìa tán cây xoài/bụi tre xuyên nắng cực chân thật, vừa giữ vững **55–87 FPS**.
> 3. **Cắt lưới không gian MultiMesh + chọn đúng mesh nhẹ trong gói GLTF:** Chọn `grass_medium_02` mesh 4 (`1,6k tris`), `rock_moss_set_01` mesh 2 (`5k`), `shrub_02` mesh 2 tán rộng và giữ gọn 3 bộ đạo cụ siêu nhẹ (`painted_wooden_bench`, `wooden_table_02`, `ceramic_pot`) tránh nghẽn băng thông VRAM GTX 1650.
> 4. **Xóa sạch cảm giác "hộp vuông 90°" (`v6c`):** SDF đấu trường oval (`R = 21 m`), nội suy cao độ mặt đất `_do_cao_dat()`, ách gỗ cong `_ong_cong()`, khán đài gỗ giằng chéo + băng-rôn lễ hội đọc xuôi sắc nét, rạp bạt võng catenary, đường đất chữ S.
> 5. **Bản sắc Bảy Núi – An Giang chiều sâu (`v8b`):** 5 kiểu nhà PBR đa vật liệu + xà gồ/cửa lá sách + hoa giấy rủ dưới hiên, lán nghỉ bò mái lá Sene Dolta, **bụi chuối lá rách tơi theo gió (`la_chuoi.gdshader`)**, **thốt nốt cổ bẹ đan + buồng trái + cọc tre leo mật**, cỏ năng mép nước, **bàn thờ Ông Thiên**, **xe máy 2-PBR chống nghiêng**, và **vách đá granite + khe rừng + quần thể Chùa Vạn Linh trên sườn cao Bảy Núi**.

![Cận cảnh đua bò v8b — 87 FPS, băng-rôn khán đài đọc rõ, cỏ năng mép bờ & bò đua mượt](/home/buidi/.gemini/antigravity/brain/deaf9384-e7e7-4794-9ce5-e30e3554b7e2/anh_ket_qua_v8b/01_can_canh_dua_bo.png)

![Toàn cảnh Bảy Núi v8b — 55 FPS, cây xoài/bụi tre tán lá thật, băng-rôn khán đài & Chùa Vạn Linh sườn núi](/home/buidi/.gemini/antigravity/brain/deaf9384-e7e7-4794-9ce5-e30e3554b7e2/anh_ket_qua_v8b/02_toan_canh_bay_nui.png)

![Xóm làng An Giang v8b — 55 FPS, lá chuối rách gió, thốt nốt trĩu trái, bàn thờ Ông Thiên, xe máy & Cổng Tam Quan](/home/buidi/.gemini/antigravity/brain/deaf9384-e7e7-4794-9ce5-e30e3554b7e2/anh_ket_qua_v8b/03_xom_lang_chua_tia_nang.png)



