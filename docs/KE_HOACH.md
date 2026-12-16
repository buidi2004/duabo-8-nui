# Kế hoạch game 3D "ĐUA BÒ BẢY NÚI – AN GIANG"
Nền tảng: Linux (Mint 22.3), NVIDIA GTX 1650 4 GB, driver 595, 16 luồng CPU, 22 GB RAM.

> [!IMPORTANT]
> Nói thẳng về chữ "3A": game AAA cần đội 100–500 người làm 3–5 năm. Với một người hoặc nhóm nhỏ, mục tiêu đúng là **hình ảnh đạt mức AA** ở một bản chơi thử (vertical slice): một đường đua, hai đôi bò, một nài bò được làm kỹ, đám đông khán giả và bùn nước nhìn thật. Mở rộng sau khi bản này chạy tốt.

---

## 1. Ý tưởng game
- **Bối cảnh**: Lễ Sene Dolta của đồng bào Khmer ở Tri Tôn và Tịnh Biên, vào khoảng tháng 8–9 âm lịch. Ruộng ngập bùn sau mùa mưa, nền là núi Cấm và núi Tô, hàng thốt nốt, chùa Khmer, khán giả đứng chật trên bờ ruộng.
- **Luật đua thật** (lấy làm cơ chế chính): mỗi lượt có 2 đôi bò kéo bừa, nài đứng trên bừa. Hai đôi xuất phát so le, đôi sau đuổi đôi trước. Bừa đôi sau chạm được bừa đôi trước thì thắng; nếu không thì đôi về đích trước thắng.
- **Lối chơi**: giữ thăng bằng trên bừa (vật lý), điều khiển hướng bằng cách kéo đuôi hoặc dây, quản lý sức bền của bò, chọn lúc thúc bò. Bùn sâu hay nông làm thay đổi tốc độ.
- **Các chế độ**: Đua nhanh → Mùa giải (nuôi và huấn luyện đôi bò) → 2 người chơi chung màn hình.

## 2. Công nghệ (chọn bản nhẹ nhất mà vẫn chi tiết nhất)

| Hạng mục | Công cụ (mã nguồn mở) | Lý do |
|---|---|---|
| Engine | **Godot 4.8** Forward+ (Vulkan), có sẵn Jolt Physics | Chỉ khoảng 120 MB, giấy phép MIT, chạy tốt trên Linux, có SDFGI, LightmapGI, sương thể tích, FSR2 |
| Địa hình | **Terrain3D 1.1** | Địa hình clipmap, vẽ được 32 lớp texture, rải cỏ/lúa bằng instancer, có sẵn shader nước |
| Model con bò (thân, khung xương, rig) | **Dust3D 1.1.6** (AppImage khoảng 60 MB) | Nặn hình con vật bằng các khối nút, tự sinh mesh quad và tự rig 4 chân. Rất nhẹ |
| Sculpt chi tiết | **SculptGL** (chạy offline trong trình duyệt) | Sculpt u vai, nếp da, cơ bắp rồi xuất .obj. Gần như không tốn RAM |
| Nhân vật người | **MakeHuman 1.3** (Python/PyQt5) | Thân người chuẩn giải phẫu, có rig sẵn (game_engine), xuất FBX/OBJ, asset CC0 |
| Model công trình, đạo cụ | **Wings 3D 2.4.1** (Flatpak) | Mô hình hoá low-poly cho chùa, rạp lễ, bừa, ách, nhà sàn. Rất nhẹ |
| Animation, lúa, cây | **Godot** (AnimationTree, SkeletonIK, MultiMesh, shader) | Làm chu kỳ chạy bằng IK thủ tục, lúa rải bằng shader gió, không cần phần mềm ngoài |
| Texture PBR thủ tục | **Material Maker 1.8** | Tạo bùn, đất, gỗ bừa, da bò dạng tile 4K, xuất thẳng ra Godot |
| Vẽ tay, sửa texture | **Krita 6** | Vẽ mask, decal, vẽ màu da và hoa văn khăn rằn |
| Tuỳ chọn | Meshroom (photogrammetry chạy CUDA), Audacity, git-lfs | Quét 3D bừa, cái ách, nồi đất thật; thu âm tiếng ruộng và trống |

> [!WARNING]
> Theo yêu cầu, đã **bỏ Blender** vì máy đang dùng 17/22 GB RAM. Hệ quả: không có công cụ bake normal map high→low mạnh. Cách bù: sculpt chi tiết vừa phải trong SculptGL, còn chi tiết nhỏ (lỗ chân lông, nếp da, vân gỗ) đưa vào **detail normal tile** làm bằng Material Maker và chồng lên trong shader Godot. Sau này nếu cần bake hay animation phức tạp, có thể mở Blender tạm rồi tắt (khoảng 1 GB RAM khi mở cảnh nhẹ).
| Nguồn asset CC0 | Poly Haven, ambientCG | HDRI bầu trời, texture đá, đất, cỏ |

Pipeline:
- Bò: `Dust3D (khối + rig) → .glb → SculptGL (chi tiết) → .obj → Godot`, giữ lại skeleton từ Dust3D.
- Người: `MakeHuman (proxy low-poly + rig game_engine) → .fbx → Godot` (Godot 4.8 import FBX trực tiếp bằng ufbx).
- Đạo cụ, công trình: `Wings 3D → .obj/.glb → Godot`. Texture: `Material Maker / Krita → .png → Godot`.

## 3. Ngân sách hiệu năng cho GTX 1650 (mục tiêu 1080p, 60 fps)

| Mục | Ngân sách |
|---|---|
| Độ phân giải render | 1080p, dùng FSR2 ở scale 0.77 (Quality) + TAA |
| VRAM | ≤ 3.2 GB tổng, texture ≤ 2 GB, nén BPTC/S3TC |
| Số tam giác trên màn hình | ≤ 3 triệu |
| Draw call | ≤ 1.500 (dùng MultiMesh cho lúa và khán giả) |
| Bò chính (LOD0) | 35k tam giác, texture 2K (Albedo, Normal, ORM) + detail map tile |
| Nài bò chính | 30k tam giác, texture 2K, tóc dạng card |
| Khán giả | 300–1.000 người: VAT (Vertex Animation Texture) + MultiMesh, mỗi người 2–4k tam giác, ở xa thì dùng impostor |
| Bóng | 1 directional light, 2 cascade, 2048 px |
| GI | **LightmapGI bake sẵn** cho cảnh tĩnh + ReflectionProbe; SDFGI để tắt (ở mức Ultra mới bật) |

## 4. Kỹ thuật làm nhìn thật

### Ánh sáng
- Bầu trời: HDRI CC0 + PhysicalSky, có 3 mốc giờ (sáng, trưa, chiều vàng) để chọn.
- Sương thể tích thấp sát mặt ruộng, kèm god-rays chiếu qua hàng thốt nốt.
- Tonemap AgX, auto-exposure, bloom nhẹ. LUT màu lấy theo ảnh chụp thật ở Tri Tôn.

### Nước và bùn (phần quan trọng nhất)
- **Shader bùn ướt**: trộn bùn khô và bùn ướt theo heightmap. Chỗ ướt có roughness thấp và phản chiếu bằng SSR.
- **Bùn biến dạng**: một SubViewport camera nhìn từ trên xuống vẽ "vết bánh/chân" vào một render-target heightmap, rồi dùng nó để làm lún vertex và nối normal trên mesh ruộng (đã tessellate quanh đường đua).
- **Nước đọng**: plane nước có normal động, độ sâu theo depth, màu đục phù sa, gợn sóng lan ra quanh chân bò.
- **Văng bùn**: GPUParticles3D có va chạm, decal vệt bùn lên mặt đất, và mask "dính bùn" tích luỹ dần trên da bò và người (vẽ vào texture theo UV).

### Bò (giống bò vàng và bò trắng Khmer)
1. Dựng khối trong Dust3D: thân, u vai, yếm, 4 chân, đầu, sừng. Dust3D tự rig.
2. Xuất mesh sang SculptGL để sculpt cơ bắp và nếp da, giữ ở mức khoảng 35k tam giác (không retopo nặng).
3. Lỗ chân lông, nếp da nhỏ và vết bùn khô đi vào detail normal tile làm bằng Material Maker.
4. Material: da có subsurface scattering, lông ngắn làm bằng normal và anisotropy, có mask bùn và mask ướt.
5. Rig: 4 chân IK, cột sống, đuôi dùng xương vật lý (SpringBone), ách gỗ nối hai con.
6. Animation: đi, chạy nước kiệu, phi, trượt bùn. Làm bằng IK thủ tục trong Godot (chân đặt theo bước, thân nhún theo tốc độ). Blend theo tốc độ, dùng foot IK để chân bám mặt bùn.

### Người (nài bò, khán giả)
- Lấy MakeHuman làm thân gốc (chỉnh slider cho dáng người Khmer Nam Bộ), dùng proxy low-poly và rig game_engine, skin shader có SSS trong Godot.
- Trang phục: khăn rằn, áo bà ba, xà rông. Dùng quần áo của MakeHuman rồi vẽ lại texture bằng Krita. Vạt khăn và xà rông dùng SoftBody3D hoặc xương lò xo trong Godot.
- Khán giả dùng VAT với 6–8 kiểu động tác (vỗ tay, hò reo, giơ tay), random màu áo trên shader.

### Bản đồ
- Ruộng đua khoảng 150 × 60 m, bờ đất cao, khu khán giả, vùng nền 2 × 2 km có núi Cấm làm bằng mesh xa (impostor).
- Lúa và cỏ: dùng mesh card đơn giản (tạo bằng Wings 3D) + shader gió, rải bằng Terrain3D instancer. Thốt nốt có 3 biến thể, làm LOD và billboard.
- Chùa Khmer, cờ ngũ sắc, rạp lễ: dùng chung trim-sheet để giảm số texture.

## 5. Lộ trình

```mermaid
flowchart LR
  A["0. Tiền kỳ<br/>2–4 tuần"] --> B["1. Greybox<br/>4–6 tuần"]
  B --> C["2. Vertical slice<br/>3–4 tháng"]
  C --> D["3. Sản xuất<br/>6–12 tháng"]
  D --> E["4. Tối ưu &<br/>phát hành"]
```

| Giai đoạn | Việc chính | Xong khi |
|---|---|---|
| 0. Tiền kỳ | Đi thực tế hoặc gom ảnh, video lễ đua; moodboard; viết GDD; thống nhất quy ước file | Có thư mục tham chiếu và GDD |
| 1. Greybox | Làm ruộng bằng khối hộp, vật lý đôi bò + bừa (Jolt), luật đuổi bắt, camera, điều khiển | Chơi hết 1 lượt đua với khối hộp |
| 2. Vertical slice | Bò và nài bò bản hoàn chỉnh, shader bùn nước, đường đua Tri Tôn, 300 khán giả, âm thanh | Đạt 60 fps trên GTX 1650 và nhìn ra được chất "thật" |
| 3. Sản xuất | Chế độ mùa giải, thêm 3–4 đường đua, AI đối thủ, tuỳ biến bò | Nội dung đủ cho bản Early Access |
| 4. Phát hành | Profiling, menu cấu hình đồ hoạ, build Linux/Windows | Đưa lên itch.io hoặc Steam |

## 6. Cấu trúc dự án đã dựng
```
duabo/
├─ tools/            # công cụ portable (godot, blender, krita, material maker) + script cài
├─ game/             # Godot project (Forward+, đã chỉnh sẵn cho GTX 1650)
│  ├─ addons/        # terrain3d
│  ├─ assets/{bo,nguoi,map,props,vfx,audio}
│  ├─ scenes/  scripts/  shaders/
├─ art_source/       # file gốc .ds3 (Dust3D), .wings, .kra, .ptex, .mhm (dùng git-lfs)
└─ docs/             # kế hoạch, GDD, ảnh tham chiếu
```

Mở công cụ: `./tools/mo.sh godot | dust3d | makehuman | sculptgl | material | krita | wings`.
Cảnh thử bùn ruộng: `game/scenes/duong_dua_thu.tscn` (F1, F2, F3 để đổi mức đồ hoạ, góc màn hình hiện FPS).

## 7. Bước tiếp theo đề xuất
1. Gom 50–100 ảnh tham chiếu: bò đua, bừa, nài bò, ruộng, khán giả.
2. Làm greybox: một đôi bò bằng khối hộp kéo bừa trên ruộng phẳng, tôi có thể viết code vật lý và điều khiển.
3. Làm thử shader bùn ướt và bùn biến dạng trên Terrain3D (đây là phần rủi ro kỹ thuật lớn nhất).
