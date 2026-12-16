#!/usr/bin/env python3
"""Sinh và đóng gói toàn bộ texture PBR chất lượng cao cho Nài bò, Khán giả và Bò đua Bảy Núi.
Đầu ra:
  game/assets/nguoi/tex/  : da_nai_alb/nor, mat_nau_alb, toc_den_alb, may_den_alb,
                            khan_ran_alb/nor, vai_ao_nor/arm, vai_quan_nor/arm,
                            go_bua_alb/nor/arm, da_day_alb/nor
  game/assets/bo/tex/     : bo_long_nor, bo_long_detail, bo_sung_alb/nor,
                            bo_mom_nor, bo_le_hoi_alb/nor
"""
import os
import numpy as np
from PIL import Image, ImageFilter
from scipy.ndimage import gaussian_filter, sobel

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MH_SUB = os.path.join(ROOT, "art_source", "nhan_vat", "mh_cc0", "mh_system_subset", "assets")
MH_UPG = os.path.join(ROOT, "art_source", "nhan_vat", "mh_cc0", "upgrade_v2")
MH_DATA = os.path.join(ROOT, "tools", "bin", "makehuman", "makehuman", "data")
PH_DIR = os.path.join(ROOT, "art_source", "nhan_vat", "polyhaven")
OUT_NGUOI = os.path.join(ROOT, "game", "assets", "nguoi", "tex")
OUT_BO = os.path.join(ROOT, "game", "assets", "bo", "tex")
os.makedirs(OUT_NGUOI, exist_ok=True)
os.makedirs(OUT_BO, exist_ok=True)


def save_rgb(arr01, path):
    a = np.clip(arr01 * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(a, "RGB").save(path, optimize=True)


def save_rgba(arr01, path):
    a = np.clip(arr01 * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(a, "RGBA").save(path, optimize=True)


def height_to_normal(h, strength=3.0, tile=True):
    """Chuyển bản đồ độ cao float [0..1] sang OpenGL normal map (R, G, B in [0..1])."""
    mode = "wrap" if tile else "nearest"
    dx = sobel(h, axis=1, mode=mode) * strength
    dy = sobel(h, axis=0, mode=mode) * strength
    nx = -dx
    ny = dy  # OpenGL: +Y lên (trong ảnh hàng giảm -> đảo dấu dy)
    nz = np.ones_like(h)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-12)
    return np.stack([nx * inv * 0.5 + 0.5, ny * inv * 0.5 + 0.5, nz * inv * 0.5 + 0.5], axis=-1)


def tileable_noise(n, scale, seed=0):
    rng = np.random.default_rng(seed)
    base = rng.standard_normal((n, n)).astype(np.float32)
    # Lọc Gaussian tuần hoàn để tạo nhiễu liền mạch không đường nối
    sig = max(0.5, n / float(scale))
    f = gaussian_filter(base, sigma=sig, mode="wrap")
    f = (f - f.min()) / max(f.max() - f.min(), 1e-6)
    return f


def _rasterize_mh_body_xyz(res=1024):
    """Chiếu chính xác toạ độ 3D khuôn mặt/cơ thể MakeHuman (đã morph asian-male-young) lên lưới UV [res x res].
    Trả về (xyz_map [res,res,3], mask [res,res] bool) đã lấp kín viền UV seam để vẽ sắc mặt chuẩn từng milimét!
    """
    from scipy.ndimage import distance_transform_edt

    obj_p = os.path.join(MH_DATA, "3dobjs", "base.obj")
    verts, uvs = [], []
    fv_list, fvt_list = [], []
    cur_g = None
    with open(obj_p, "r", encoding="utf-8", errors="ignore") as f:
        for line in f:
            if line.startswith("v "):
                p = line.split()
                verts.append((float(p[1]), float(p[2]), float(p[3])))
            elif line.startswith("vt "):
                p = line.split()
                uvs.append((float(p[1]), float(p[2])))
            elif line.startswith("g "):
                cur_g = line[2:].strip()
            elif line.startswith("f ") and cur_g == "body":
                toks = line.split()[1:]
                fv, fvt = [], []
                for tk in toks:
                    sp = tk.split("/")
                    fv.append(int(sp[0]) - 1)
                    fvt.append(int(sp[1]) - 1 if len(sp) >= 2 and sp[1] else 0)
                for k in range(1, len(fv) - 1):
                    fv_list.append((fv[0], fv[k], fv[k + 1]))
                    fvt_list.append((fvt[0], fvt[k], fvt[k + 1]))
    verts = np.asarray(verts, dtype=np.float32)
    uvs = np.asarray(uvs, dtype=np.float32)
    fv = np.asarray(fv_list, dtype=np.int32)
    fvt = np.asarray(fvt_list, dtype=np.int32)

    # Áp cùng bộ morph tỉ lệ vàng nam chính VN như tao_nhan_vat_mh.py để mốc mắt/môi/mũi/mày khớp 0.0mm!
    tdir = os.path.join(MH_DATA, "targets")
    for rel, w in (
        ("macrodetails/asian-male-young.target", 1.0),
        ("macrodetails/universal-male-young-maxmuscle-minweight.target", 0.78),
        ("macrodetails/universal-male-young-averagemuscle-minweight.target", 0.22),
        ("head/head-scale-vert-decr.target", 0.14),
        ("head/head-fat-decr.target", 0.38),
        ("head/head-oval.target", 0.16),
        ("head/head-rectangular.target", 0.14),
        ("head/head-angle-out.target", 0.22),
        ("chin/chin-bones-incr.target", 0.22),
        ("chin/chin-prominent-incr.target", 0.20),
        ("chin/chin-height-decr.target", 0.12),
        ("chin/chin-width-decr.target", 0.14),
        ("nose/nose-scale-vert-decr.target", 0.10),
        ("mouth/mouth-trans-up.target", 0.12),
        ("eyebrows/eyebrows-trans-down.target", 0.26),
    ):
        tp = os.path.join(tdir, rel)
        if os.path.exists(tp):
            with open(tp, "r", encoding="utf-8", errors="ignore") as f:
                for line in f:
                    s = line.strip()
                    if not s or s.startswith("#"):
                        continue
                    p = s.split()
                    if len(p) >= 4:
                        vi = int(p[0])
                        if 0 <= vi < len(verts):
                            verts[vi, 0] += float(p[1]) * w
                            verts[vi, 1] += float(p[2]) * w
                            verts[vi, 2] += float(p[3]) * w

    # Áp thêm morph cơ bắp tay chân khớp 100% tao_nhan_vat_mh.py!
    for rel, w in (
        ("armslegs/l-lowerarm-muscle-incr.target", 0.38),
        ("armslegs/r-lowerarm-muscle-incr.target", 0.38),
        ("armslegs/l-lowerarm-fat-decr.target", 0.42),
        ("armslegs/r-lowerarm-fat-decr.target", 0.42),
        ("armslegs/l-lowerleg-muscle-incr.target", 0.42),
        ("armslegs/r-lowerleg-muscle-incr.target", 0.42),
        ("armslegs/l-lowerleg-fat-decr.target", 0.44),
        ("armslegs/r-lowerleg-fat-decr.target", 0.44),
        ("armslegs/l-hand-fingers-diameter-incr.target", 0.14),
        ("armslegs/r-hand-fingers-diameter-incr.target", 0.14),
    ):
        tp = os.path.join(tdir, rel)
        if os.path.exists(tp):
            with open(tp, "r", encoding="utf-8", errors="ignore") as f:
                for line in f:
                    s = line.strip()
                    if not s or s.startswith("#"):
                        continue
                    p = s.split()
                    if len(p) >= 4:
                        vi = int(p[0])
                        if 0 <= vi < len(verts):
                            verts[vi, 0] += float(p[1]) * w
                            verts[vi, 1] += float(p[2]) * w
                            verts[vi, 2] += float(p[3]) * w

    # Tính pháp tuyến mượt từng đỉnh trong không gian MakeHuman (+Y lên, +Z trước) để tách chính xác mu tay/lòng bàn tay & mu chân/lòng bàn chân!
    a0, b0, c0 = verts[fv[:, 0]], verts[fv[:, 1]], verts[fv[:, 2]]
    fn = np.cross(b0 - a0, c0 - a0)
    vn = np.zeros_like(verts)
    for k in range(3):
        np.add.at(vn, fv[:, k], fn)
    vn /= np.maximum(np.linalg.norm(vn, axis=1, keepdims=True), 1e-8)

    # Rasterize tam giác UV -> toạ độ 3D + pháp tuyến 3D (Godot V = 1 - obj_v)
    xyz = np.zeros((res, res, 3), dtype=np.float32)
    nor = np.zeros((res, res, 3), dtype=np.float32)
    cov = np.zeros((res, res), dtype=bool)
    pu = uvs[fvt, 0] * (res - 1)
    pv = (1.0 - uvs[fvt, 1]) * (res - 1)
    p3 = verts[fv]  # [T, 3, 3]
    n3 = vn[fv]     # [T, 3, 3]

    x0_all = np.clip(np.floor(pu.min(axis=1)).astype(np.int32), 0, res - 1)
    x1_all = np.clip(np.ceil(pu.max(axis=1)).astype(np.int32), 0, res - 1)
    y0_all = np.clip(np.floor(pv.min(axis=1)).astype(np.int32), 0, res - 1)
    y1_all = np.clip(np.ceil(pv.max(axis=1)).astype(np.int32), 0, res - 1)

    for ti in range(len(fv)):
        x0, x1 = int(x0_all[ti]), int(x1_all[ti])
        y0, y1 = int(y0_all[ti]), int(y1_all[ti])
        u0, u1, u2 = float(pu[ti, 0]), float(pu[ti, 1]), float(pu[ti, 2])
        v0, v1, v2 = float(pv[ti, 0]), float(pv[ti, 1]), float(pv[ti, 2])
        den = (v1 - v2) * (u0 - u2) + (u2 - u1) * (v0 - v2)
        if abs(den) < 1e-6:
            continue
        inv_d = 1.0 / den
        xs = np.arange(x0, x1 + 1, dtype=np.float32)[None, :]
        ys = np.arange(y0, y1 + 1, dtype=np.float32)[:, None]
        w0 = ((v1 - v2) * (xs - u2) + (u2 - u1) * (ys - v2)) * inv_d
        w1 = ((v2 - v0) * (xs - u2) + (u0 - u2) * (ys - v2)) * inv_d
        w2 = 1.0 - w0 - w1
        inside = (w0 >= -1e-3) & (w1 >= -1e-3) & (w2 >= -1e-3)
        if not np.any(inside):
            continue
        sub_y, sub_x = np.nonzero(inside)
        ww0 = w0[sub_y, sub_x][:, None]
        ww1 = w1[sub_y, sub_x][:, None]
        ww2 = w2[sub_y, sub_x][:, None]
        xyz[y0 + sub_y, x0 + sub_x] = ww0 * p3[ti, 0] + ww1 * p3[ti, 1] + ww2 * p3[ti, 2]
        nv = ww0 * n3[ti, 0] + ww1 * n3[ti, 1] + ww2 * n3[ti, 2]
        nor[y0 + sub_y, x0 + sub_x] = nv / np.maximum(np.linalg.norm(nv, axis=-1, keepdims=True), 1e-6)
        cov[y0 + sub_y, x0 + sub_x] = True

    # Lấp kín biên UV seam bằng điểm lân cận gần nhất (không bao giờ hở viền đường may!)
    _, nearest = distance_transform_edt(~cov, return_indices=True)
    xyz = xyz[nearest[0], nearest[1]]
    nor = nor[nearest[0], nearest[1]]
    return xyz, nor, verts


def _smoothstep(a, b, x):
    d = b - a
    if np.ndim(d) == 0:
        d = 1e-6 if abs(d) < 1e-6 else d
    else:
        d = np.where(np.abs(d) < 1e-6, 1e-6, d)
    t = np.clip((x - a) / d, 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def build_human_textures():
    print("[tex] Xây bộ PBR 2048px chuyên sâu (sắc mặt 3 vùng, môi/mí/râu lún phún, nếp nhăn biểu cảm động)...")
    N = 2048
    p_y = os.path.join(MH_SUB, "skins/young_asian_male/young_lightskinned_male_diffuse3.png")
    p_m = os.path.join(MH_SUB, "skins/middleage_asian_male/middleage_lightskinned_male_diffuse2.png")
    img_y = np.asarray(Image.open(p_y).convert("RGB").resize((N, N), Image.LANCZOS), dtype=np.float32) / 255.0
    img_m = np.asarray(Image.open(p_m).convert("RGB").resize((N, N), Image.LANCZOS), dtype=np.float32) / 255.0

    # Pha 93% da trẻ thanh tú + 7% da trung niên: da nam chính điện ảnh Việt Nam 25-27 tuổi sạch mịn, sáng khỏe, KHÔNG vệt đốm già!
    skin = img_y * 0.93 + img_m * 0.07

    # Chiếu chính xác toạ độ 3D + pháp tuyến 3D cơ thể/tay/chân lên UV atlas (1024 -> upsample mượt sang 2048)
    xyz1k, nor1k, mh_verts = _rasterize_mh_body_xyz(1024)
    X1, Y1, Z1 = xyz1k[..., 0], xyz1k[..., 1], xyz1k[..., 2]
    NX1, NY1, NZ1 = nor1k[..., 0], nor1k[..., 1], nor1k[..., 2]
    ax1 = np.abs(X1)

    def up2k(arr1k):
        return np.asarray(
            Image.fromarray(np.clip(arr1k * 255.0, 0, 255).astype(np.uint8), "L").resize((N, N), Image.BILINEAR),
            dtype=np.float32,
        ) / 255.0

    # --- 1) XÂY CÁC MẶT NẠ GIẢI PHẪU KHUÔN MẶT (1024px chính xác theo mốc MakeHuman asian-male-young!) ---
    # Mốc đo thực tế: eye=(±0.294, 7.02, 1.38), brow=(±0.28, 7.22, 1.42), nose_tip=(0, 6.64, 1.54),
    # upper_lip=(0, 6.38, 1.49), lower_lip=(0, 6.24, 1.43), mouth_corner=(±0.27, 6.30, 1.34),
    # cheek=(±0.42, 6.72, 1.24), chin=(0, 5.88, 1.32), ear=(±0.84, 6.95, 0.30)
    is_head = _smoothstep(5.65, 6.05, Y1)
    is_face_front = is_head * _smoothstep(0.65, 1.05, Z1)

    # (a) Vùng Môi (vermilion border cân đối + cung Cupid sắc nét khớp mouth-trans-up!)
    mouth_cy = 6.332 + 0.012 * np.cos(np.clip(ax1 / 0.285, 0.0, 1.0) * np.pi)
    mouth_span = _smoothstep(0.305, 0.225, ax1) * _smoothstep(1.20, 1.34, Z1) * is_head
    cupid_top = 6.418 + 0.020 * np.exp(-((ax1 - 0.058) / 0.045) ** 2) - 0.013 * np.exp(-(ax1 / 0.032) ** 2)
    upper_lip = _smoothstep(mouth_cy - 0.012, mouth_cy + 0.015, Y1) * _smoothstep(cupid_top + 0.026, cupid_top - 0.012, Y1) * mouth_span
    lower_bot = 6.235 + 0.055 * (np.clip(ax1 / 0.28, 0.0, 1.0) ** 1.6)
    lower_lip = _smoothstep(lower_bot - 0.024, lower_bot + 0.018, Y1) * _smoothstep(mouth_cy + 0.012, mouth_cy - 0.014, Y1) * mouth_span
    lip_mask = np.clip(np.maximum(upper_lip, lower_lip), 0.0, 1.0)
    lip_seam = np.exp(-((Y1 - mouth_cy) / 0.013) ** 2) * _smoothstep(0.29, 0.16, ax1) * _smoothstep(1.24, 1.38, Z1) * is_head

    # (b) Vùng Sắc Mặt / Tuần hoàn máu (gò má, chóp mũi, vành tai, trán & cổ trên — phủ RỘNG & MỀM hoàn toàn tự nhiên!)
    cheek_flush = np.exp(-(((ax1 - 0.44) / 0.36) ** 2 + ((Y1 - 6.72) / 0.34) ** 2)) * _smoothstep(0.85, 1.25, Z1)
    nose_flush = np.exp(-((ax1 / 0.28) ** 2 + ((Y1 - 6.66) / 0.28) ** 2)) * _smoothstep(1.18, 1.46, Z1)
    ear_flush = _smoothstep(0.65, 0.80, ax1) * np.exp(-((Y1 - 6.88) / 0.42) ** 2) * np.exp(-((Z1 - 0.34) / 0.40) ** 2)
    brow_fore_flush = np.exp(-((ax1 / 0.68) ** 2 + ((Y1 - 7.36) / 0.36) ** 2)) * _smoothstep(0.95, 1.30, Z1) * 0.42
    neck_flush = np.exp(-((ax1 / 0.50) ** 2 + ((Y1 - 5.55) / 0.60) ** 2)) * _smoothstep(0.20, 0.72, Z1) * 0.35
    flush_raw = np.clip(
        np.maximum.reduce([cheek_flush * 0.88, nose_flush * 0.72, ear_flush * 0.90, brow_fore_flush, neck_flush])
        * (1.0 - lip_mask * 0.85),
        0.0,
        1.0,
    )
    # Làm mờ rộng Gaussian 18px để sắc mặt chuyển tông sinh học cực mượt — TUYỆT ĐỐI không còn đốm vệt đỏ sắc cạnh!
    flush_mask = np.clip(gaussian_filter(flush_raw, sigma=18.0), 0.0, 1.0)

    # (c) Vùng râu lún phún cực nhẹ thanh lịch (diễn viên cạo râu gọn: chỉ phớt nhẹ mát cằm & nhân trung, gò má sạch sáng!)
    stubble_stache = np.exp(-((ax1 / 0.22) ** 2 + ((Y1 - 6.465) / 0.050) ** 2)) * _smoothstep(1.28, 1.42, Z1)
    stubble_chin = np.exp(-((ax1 / 0.20) ** 2 + ((Y1 - 5.96) / 0.14) ** 2)) * _smoothstep(1.02, 1.26, Z1)
    stubble_mask = np.clip(
        np.maximum(stubble_stache * 0.28, stubble_chin * 0.32)
        * (1.0 - lip_mask)
        * is_head,
        0.0,
        1.0,
    )

    # (d) Quầng mắt, nếp mí trên, viền chân mi & khoé mắt (làm đôi mắt sâu hút & có hồn!)
    eye_dx = ax1 - 0.294
    eye_dy = Y1 - 7.015
    # Viền chân mi sát mí mắt trên & dưới (neo lông mi 3D)
    lash_line = (
        np.exp(-((eye_dx / 0.16) ** 2 + ((Y1 - 7.058 + 0.08 * (eye_dx / 0.16) ** 2) / 0.022) ** 2))
        * _smoothstep(1.22, 1.35, Z1)
    )
    # Nếp mí mắt trên (eyelid fold) & hốc mắt trên tạo khối 3D
    lid_crease = (
        np.exp(-((eye_dx / 0.19) ** 2 + ((Y1 - 7.115 + 0.04 * (eye_dx / 0.19) ** 2) / 0.036) ** 2))
        * _smoothstep(1.18, 1.33, Z1)
    )
    # Bóng nhẹ hốc dưới mắt (tear trough) rất tự nhiên
    under_eye = (
        np.exp(-(((eye_dx + 0.02) / 0.21) ** 2 + ((Y1 - 6.895) / 0.068) ** 2))
        * _smoothstep(1.18, 1.34, Z1)
    )
    # Bóng nhẹ chân mày mềm trên da dưới cung lông mày 3D -> hoà nhập lông mày 100% không viền dán sticker!
    brow_y_arc = 7.165 + 0.042 * np.sin(np.clip((ax1 - 0.10) / 0.42, 0.0, 1.0) * np.pi)
    brow_under_sh = (
        np.exp(-((Y1 - brow_y_arc) / 0.046) ** 2)
        * _smoothstep(0.08, 0.16, ax1)
        * _smoothstep(0.56, 0.44, ax1)
        * _smoothstep(1.18, 1.34, Z1)
    )
    # Bóng chuyển mềm vùng mai tóc 2 bên thái dương
    sideburn_sh = (
        _smoothstep(0.62, 0.72, ax1)
        * _smoothstep(6.65, 6.95, Y1)
        * _smoothstep(7.45, 7.15, Y1)
        * _smoothstep(0.52, 0.78, Z1)
        * _smoothstep(1.10, 0.88, Z1)
    )
    # Hốc mũi & cánh mũi
    nostril_ao = (
        np.exp(-(((ax1 - 0.095) / 0.055) ** 2 + ((Y1 - 6.595) / 0.045) ** 2))
        * _smoothstep(1.30, 1.44, Z1)
    )

    # (e) Vùng Rám Nắng Tự Nhiên (nắng táp trán, sống mũi, gò má, gáy, cẳng tay, bắp chân; nhạt hơn dưới cằm & lòng bàn tay)
    sun_face = (
        np.exp(-((ax1 / 0.60) ** 2 + ((Y1 - 7.45) / 0.34) ** 2)) * 0.72
        + np.exp(-((ax1 / 0.14) ** 2 + ((Y1 - 6.82) / 0.26) ** 2)) * 0.85
        + cheek_flush * 0.55
    ) * _smoothstep(0.95, 1.28, Z1)
    under_chin_pale = _smoothstep(6.05, 5.72, Y1) * _smoothstep(5.30, 5.65, Y1) * _smoothstep(0.50, 1.05, Z1) * _smoothstep(0.55, 0.22, ax1)
    forearm_tan = _smoothstep(2.8, 4.4, ax1) * _smoothstep(4.2, 2.2, Y1)  # cẳng tay/bàn tay ngoài trời
    shin_tan = _smoothstep(-1.5, -3.5, Y1)  # cẳng chân/bàn chân dưới quần xắn gối
    tan_mask = np.clip(sun_face * 0.75 + forearm_tan * 0.55 + shin_tan * 0.50 - under_chin_pale * 0.45, -0.35, 1.0)

    # (f) Bản đồ Nếp Nhăn Biểu Cảm Động SIÊU MẢNH (wrinkle_mask -> kênh B của da_nai_sacmat.png — sắc nét KHÔNG bệt má!)
    glab_11 = (
        (np.exp(-((ax1 - 0.055) / 0.011) ** 2) + 0.65 * np.exp(-((ax1 - 0.105) / 0.010) ** 2))
        * np.exp(-((Y1 - 7.21) / 0.10) ** 2)
        * _smoothstep(1.30, 1.42, Z1)
    )
    fore_wave = 0.5 - 0.5 * np.cos((Y1 - 7.38) * 62.0 + 0.55 * np.cos(ax1 * 5.0))
    fore_lines = (
        (fore_wave ** 5.0)
        * _smoothstep(7.32, 7.38, Y1)
        * _smoothstep(7.64, 7.54, Y1)
        * _smoothstep(0.48, 0.28, ax1)
        * _smoothstep(1.20, 1.36, Z1)
    )
    cf_x = ax1 - 0.445
    cf_y = Y1 - 7.005
    cf_ang = np.arctan2(cf_y, np.maximum(cf_x, 0.001))
    cf_r = np.hypot(cf_x, cf_y)
    crows_feet = (
        (0.5 + 0.5 * np.cos(cf_ang * 10.5)) ** 6.0
        * _smoothstep(0.018, 0.055, cf_x)
        * _smoothstep(0.20, 0.12, cf_r)
        * _smoothstep(0.98, 1.20, Z1)
    )
    # Rãnh cười mũi-má mảnh gọn (0.013 thay vì 0.032) để mặt vẫn sáng đẹp trai khi hét/nghiến răng!
    nl_x_line = 0.175 + 0.40 * np.clip(6.62 - Y1, 0.0, 0.46)
    nasolabial = (
        np.exp(-((ax1 - nl_x_line) / 0.013) ** 2)
        * _smoothstep(6.20, 6.32, Y1)
        * _smoothstep(6.68, 6.54, Y1)
        * _smoothstep(1.22, 1.38, Z1)
    )
    bunny_lines = (
        (0.5 - 0.5 * np.cos((Y1 - 6.84) * 76.0)) ** 5.0
        * np.exp(-((ax1 / 0.12) ** 2 + ((Y1 - 6.92) / 0.11) ** 2))
        * _smoothstep(1.34, 1.46, Z1)
    )
    wrinkle_mask = np.clip(
        np.maximum.reduce([glab_11 * 0.90, fore_lines * 0.65, crows_feet * 0.72, nasolabial * 0.68, bunny_lines * 0.55]),
        0.0,
        1.0,
    )

    # (g) Độ nhám vùng da biểu bì thật mịn lì (0.55..0.72 — HẾT 100% bóng sáp/nhựa trên trán & mũi dưới nắng gắt!)
    t_zone = np.clip(
        np.exp(-((ax1 / 0.48) ** 2 + ((Y1 - 7.42) / 0.30) ** 2)) * 0.65
        + np.exp(-((ax1 / 0.16) ** 2 + ((Y1 - 6.80) / 0.30) ** 2)) * 0.72
        + cheek_flush * 0.35,
        0.0,
        1.0,
    ) * _smoothstep(1.00, 1.28, Z1)
    # (i) MẶT NẠ GIẢI PHẪU TAY & CHÂN 2048px (MÓNG TAY/CHÂN BÓNG SỪNG, LÒNG BÀN TAY/BÀN CHÂN SÁNG HỒNG, ĐỐT NGÓN, GÂN MU TAY/CHÂN & GỐI/KHUỶU!)
    import json
    mh_skel = json.load(open(os.path.join(MH_DATA, "rigs", "default.mhskel"), "r", encoding="utf-8"))
    jnts = mh_skel["joints"]; bdef = mh_skel["bones"]

    def _jp(bn, end="tail"):
        return mh_verts[jnts[bdef[bn][end]]].mean(axis=0).astype(np.float32)

    # 1) Móng tay & móng chân (vùng đỉnh mu mặt trên của 5 đầu ngón tay & 5 đầu ngón chân -> độ bóng keratin 0.25!)
    nail_mask = np.zeros_like(X1, dtype=np.float32)
    for fi in (1, 2, 3, 4, 5):
        bn = f"finger{fi}-3.L"
        if bn in bdef:
            p_h = _jp(bn, "head"); p_t = _jp(bn, "tail")
            p_n = p_h * 0.42 + p_t * 0.58
            r_n = 0.085 if fi == 1 else (0.068 if fi in (2, 3) else 0.056)
            d2 = ((ax1 - abs(p_n[0])) / r_n) ** 2 + ((Y1 - p_n[1]) / (r_n * 1.35)) ** 2 + ((Z1 - p_n[2]) / (r_n * 1.35)) ** 2
            nail_mask = np.maximum(nail_mask, np.exp(-d2 * 1.8) * _smoothstep(0.18, 0.55, NY1))
    for ti in (1, 2, 3, 4, 5):
        bn = f"toe{ti}-2.L" if f"toe{ti}-2.L" in bdef else f"toe{ti}-1.L"
        if bn in bdef:
            p_h = _jp(bn, "head"); p_t = _jp(bn, "tail")
            p_n = p_h * 0.35 + p_t * 0.65
            r_n = 0.115 if ti == 1 else 0.068
            d2 = ((ax1 - abs(p_n[0])) / r_n) ** 2 + ((Y1 - p_n[1]) / 0.10) ** 2 + ((Z1 - p_n[2]) / (r_n * 1.25)) ** 2
            nail_mask = np.maximum(nail_mask, np.exp(-d2 * 1.6) * _smoothstep(0.35, 0.72, NY1))
    nail_mask = np.clip(_smoothstep(0.26, 0.58, nail_mask), 0.0, 1.0)

    # 2) Lòng bàn tay & lòng bàn chân sáng hồng tự nhiên (tương phản rõ với mu tay/chân rám nắng nông dân!)
    is_hand = _smoothstep(4.25, 4.60, ax1) * _smoothstep(1.95, 1.50, Y1) * _smoothstep(1.65, 2.05, Z1)
    palm_mask = is_hand * _smoothstep(0.05, -0.45, NY1)
    is_foot = _smoothstep(-7.35, -7.75, Y1)
    sole_mask = is_foot * np.clip(_smoothstep(0.05, -0.45, NY1) + _smoothstep(-7.96, -8.12, Y1) * 0.75, 0.0, 1.0)
    pale_limb_mask = np.clip(np.maximum(palm_mask, sole_mask) * (1.0 - nail_mask), 0.0, 1.0)

    # 3) Đốt khớp ngón tay (knuckle creases), vùng khuỷu tay, đầu gối & gân mu bàn tay/bàn chân/gân Achilles!
    knuckle_mask = np.zeros_like(X1, dtype=np.float32)
    for fi in (2, 3, 4, 5):
        for seg in (1, 2):
            bn = f"finger{fi}-{seg}.L"
            if bn in bdef:
                pk = _jp(bn, "head")
                d2 = ((ax1 - abs(pk[0])) / 0.10) ** 2 + ((Y1 - pk[1]) / 0.10) ** 2 + ((Z1 - pk[2]) / 0.10) ** 2
                knuckle_mask = np.maximum(knuckle_mask, np.exp(-d2 * 1.5) * _smoothstep(-0.1, 0.45, NY1))
    elbow_m = np.exp(-(((ax1 - 3.33) / 0.42) ** 2 + ((Y1 - 2.87) / 0.42) ** 2 + ((Z1 + 0.12) / 0.45) ** 2))
    knee_m = np.exp(-(((ax1 - 1.38) / 0.45) ** 2 + ((Y1 + 3.66) / 0.48) ** 2 + ((Z1 - 0.55) / 0.45) ** 2))
    joint_tan_mask = np.clip(np.maximum.reduce([knuckle_mask * 0.65, elbow_m * 0.75, knee_m * 0.65]), 0.0, 1.0)

    # Gân & mạch máu mảnh dọc cẳng tay + mu bàn tay + mu bàn chân + gân Achilles
    forearm_dors = _smoothstep(3.15, 3.60, ax1) * _smoothstep(5.05, 4.55, ax1) * _smoothstep(3.10, 2.55, Y1) * _smoothstep(0.95, 1.50, Y1) * _smoothstep(-0.1, 0.45, NY1)
    shin_tendon = _smoothstep(-4.2, -5.2, Y1) * _smoothstep(-8.0, -7.2, Y1) * _smoothstep(0.25, 0.75, NZ1)
    achilles_m = _smoothstep(-5.8, -6.4, Y1) * _smoothstep(-7.9, -7.5, Y1) * _smoothstep(-0.15, -0.65, NZ1)
    vein_wave = np.exp(-((np.sin((ax1 * 9.5 + Y1 * 3.2) * 3.14) ** 2) * 14.0)) * forearm_dors
    foot_tendon = is_foot * _smoothstep(0.30, 0.75, NY1) * _smoothstep(0.45, 0.95, Z1) * _smoothstep(1.65, 1.25, Z1) * (0.5 + 0.5 * np.cos(ax1 * 26.0)) ** 3.0
    limb_vein_mask = np.clip(vein_wave * 0.85 + foot_tendon * 0.75 + achilles_m * 0.45 + shin_tendon * 0.25, 0.0, 1.0)

    # Độ nhám: giữ da mặt & thân lì mịn 0.54..0.72, riêng MÓNG TAY & MÓNG CHÂN bóng sừng keratin tự nhiên 0.26!
    oil_rough = np.clip(0.70 - 0.10 * t_zone - 0.10 * lip_mask - 0.03 * is_face_front, 0.54, 0.72)
    oil_rough = oil_rough * (1.0 - nail_mask) + 0.26 * nail_mask

    # (h) Mặt nạ xuyên sáng SSS sinh học rộng (vành tai, cánh mũi, môi, gò má & đầu ngón tay/chân mỏng!)
    sss_mask = np.clip(
        0.46 + 0.54 * ear_flush + 0.42 * nose_flush + 0.32 * lip_mask + 0.24 * cheek_flush
        + 0.16 * is_face_front + 0.30 * is_hand + 0.20 * is_foot,
        0.42,
        1.0,
    )

    # Lưu bản đồ điều khiển Sắc Mặt + Độ Nhám Vùng + Nếp Nhăn Động + SSS (1024x1024 RGBA)
    sacmat_rgba = np.stack([flush_mask, oil_rough, wrinkle_mask, sss_mask], axis=-1)
    save_rgba(sacmat_rgba, os.path.join(OUT_NGUOI, "da_nai_sacmat.png"))

    # --- 2) KẾT XUẤT ALBEDO DA 2048x2048 (TÔNG NÂU Ô-LIU KHMER / VIỆT NAM TỰ NHIÊN, KHÔNG CAM ĐÀO SÁP!) ---
    lin = np.power(np.clip(skin, 1e-4, 1.0), 2.2)
    # Khử mạnh ánh đèn flash nướng sẵn trên trán/mũi/má của ảnh gốc MakeHuman!
    lum_src = lin[..., 0] * 0.3 + lin[..., 1] * 0.59 + lin[..., 2] * 0.11
    hi_comp = np.where(lum_src > 0.36, (0.36 + (lum_src - 0.36) * 0.34) / np.maximum(lum_src, 1e-5), 1.0)
    lin *= hi_comp[..., None]
    # Tông da nâu đồng pha ánh ô-liu ấm tự nhiên người Việt/Khmer (giảm bão hòa cam-đào nhựa!)
    lin[..., 0] *= 0.495
    lin[..., 1] *= 0.415
    lin[..., 2] *= 0.335
    # Tăng độ nổi vi chi tiết da thật nhẹ nhàng (giữ nguyên sắc thái lỗ chân lông 2048px, không lóa vệt sáng!)
    blur = gaussian_filter(lin, sigma=(9.0, 9.0, 0.0))
    lin = np.clip(lin + (lin - blur) * 0.26, 0.0, 1.0)

    # Biến thiên vi sắc tố melanin & hemoglobin hữu cơ nhẹ nhàng tự nhiên
    mel = (tileable_noise(N, 22, seed=17) - 0.5) * 0.065 + (tileable_noise(N, 64, seed=18) - 0.5) * 0.035
    hem = (tileable_noise(N, 28, seed=19) - 0.5) * 0.035
    lin[..., 0] = np.clip(lin[..., 0] * (1.0 + mel + hem), 0.0, 1.0)
    lin[..., 1] = np.clip(lin[..., 1] * (1.0 + mel - hem * 0.35), 0.0, 1.0)
    lin[..., 2] = np.clip(lin[..., 2] * (1.0 + mel * 1.10 - hem * 0.45), 0.0, 1.0)

    # Upsample các mặt nạ giải phẫu sang 2048px
    m_lip = up2k(lip_mask)
    m_seam = up2k(lip_seam)
    m_flush = up2k(flush_mask)
    m_stub = up2k(stubble_mask)
    m_lash = up2k(lash_line)
    m_lid = up2k(lid_crease)
    m_ueye = up2k(under_eye)
    m_nost = up2k(nostril_ao)
    m_brow_u = up2k(brow_under_sh)
    m_sburn = up2k(sideburn_sh)
    m_tan = up2k(np.clip(tan_mask * 0.5 + 0.5, 0.0, 1.0)) * 2.0 - 1.0
    m_wrink = up2k(wrinkle_mask)
    m_nail = up2k(nail_mask)
    m_pale_limb = up2k(pale_limb_mask)
    m_joint_tan = up2k(joint_tan_mask)
    m_vein = up2k(limb_vein_mask)

    # Áp dải rám nắng tự nhiên hài hòa (kèm hiệu ứng tay chân nông dân rám nắng ngoài trời, lòng bàn tay/bàn chân sáng hồng!)
    lin[..., 0] *= (1.0 - 0.07 * m_tan)
    lin[..., 1] *= (1.0 - 0.10 * m_tan)
    lin[..., 2] *= (1.0 - 0.13 * m_tan)

    # Lòng bàn tay & lòng bàn chân sáng ấm hồng sinh học (tương phản rõ nét với mu bàn tay/bàn chân rám nắng!)
    palm_col = np.stack([
        np.full((N, N), 0.34, dtype=np.float32),
        np.full((N, N), 0.245, dtype=np.float32),
        np.full((N, N), 0.195, dtype=np.float32),
    ], axis=-1)
    lin = lin * (1.0 - m_pale_limb[..., None] * 0.42) + palm_col * (m_pale_limb[..., None] * 0.42)
    # Khớp ngón tay, khuỷu tay & đầu gối trầm ấm tự nhiên
    lin[..., 0] *= (1.0 - m_joint_tan * 0.08)
    lin[..., 1] *= (1.0 - m_joint_tan * 0.13)
    lin[..., 2] *= (1.0 - m_joint_tan * 0.15)
    # Gân & tĩnh mạch dưới da tay/chân thoảng sắc xanh-nâu dịu cực tinh tế
    lin[..., 0] *= (1.0 - m_vein * 0.06)
    lin[..., 1] *= (1.0 - m_vein * 0.03)
    lin[..., 2] *= (1.0 + m_vein * 0.03)
    # Móng tay & móng chân (sắc ngà hồng tự nhiên của sừng keratin)
    nail_col = np.stack([
        np.full((N, N), 0.44, dtype=np.float32),
        np.full((N, N), 0.31, dtype=np.float32),
        np.full((N, N), 0.25, dtype=np.float32),
    ], axis=-1)
    lin = lin * (1.0 - m_nail[..., None] * 0.72) + nail_col * (m_nail[..., None] * 0.72)

    # Sắc mặt hồng ấm sinh lý rất dịu trên gò má, chóp mũi, vành tai (không loang cam!)
    lin[..., 0] *= (1.0 + 0.055 * m_flush)
    lin[..., 1] *= (1.0 - 0.025 * m_flush)
    lin[..., 2] *= (1.0 - 0.035 * m_flush)

    # Bóng nền chân lông mày & mai tóc siêu mịn giúp lông mày alpha mượt hoà hoàn hảo vào da mặt!
    lin *= (1.0 - m_brow_u[..., None] * 0.24 - m_sburn[..., None] * 0.26)

    # Vùng quai hàm/cằm nam giới trầm sắc lạnh + hạt chân râu lún phún 2048px chân thật!
    follicle_n = tileable_noise(N, 480, seed=41) * 0.65 + tileable_noise(N, 260, seed=42) * 0.35
    follicle_dots = _smoothstep(0.54, 0.78, follicle_n)
    stub_cool = m_stub * 0.16
    stub_dot_dark = m_stub * follicle_dots * 0.34
    lin[..., 0] *= (1.0 - stub_cool * 1.18 - stub_dot_dark)
    lin[..., 1] *= (1.0 - stub_cool * 0.92 - stub_dot_dark * 0.98)
    lin[..., 2] *= (1.0 - stub_cool * 0.72 - stub_dot_dark * 0.92)

    # Môi nam rám nắng tự nhiên (tông nâu hồng đất ấm, lì mềm không lóa trắng!)
    lip_grain = 0.94 + 0.12 * tileable_noise(N, 220, seed=44)
    lip_col = np.stack([
        np.full((N, N), 0.210, dtype=np.float32),
        np.full((N, N), 0.098, dtype=np.float32),
        np.full((N, N), 0.078, dtype=np.float32),
    ], axis=-1) * lip_grain[..., None]
    lin = lin * (1.0 - m_lip[..., None] * 0.52) + lip_col * (m_lip[..., None] * 0.52)
    lin *= (1.0 - m_seam[..., None] * 0.52)

    # Viền chân mi, nếp mí trên, bóng quầng dưới mắt & hốc mũi (tạo chiều sâu gương mặt điện ảnh!)
    lin *= (1.0 - m_lash[..., None] * 0.52)
    lin[..., 0] *= (1.0 - m_lid * 0.18 - m_ueye * 0.11)
    lin[..., 1] *= (1.0 - m_lid * 0.22 - m_ueye * 0.14)
    lin[..., 2] *= (1.0 - m_lid * 0.24 - m_ueye * 0.12)
    lin *= (1.0 - m_nost[..., None] * 0.72)
    # Gợi nét rãnh biểu cảm cực mảnh (nền tĩnh 4% để mặt nghỉ hoàn toàn trong sáng!)
    lin *= (1.0 - m_wrink[..., None] * 0.04)

    skin_srgb = np.power(np.clip(lin, 0.0, 1.0), 1.0 / 2.2)
    save_rgb(skin_srgb, os.path.join(OUT_NGUOI, "da_nai_alb.png"))

    # --- 3) BẢN ĐỒ NORMAL DA 2048x2048 (LỖ CHÂN LÔNG VI MÔ DƯỚI 1mm — HẾT SẦN VỎ CAM TRÊN MŨI & MÁ!) ---
    lum = skin[..., 0] * 0.3 + skin[..., 1] * 0.59 + skin[..., 2] * 0.11
    detail = lum - gaussian_filter(lum, sigma=5.0)
    # Chỉ dùng lỗ chân lông tần số siêu mịn (680 & 360), bỏ hoàn toàn nhiễu gồ ghề tần số thấp!
    pores = (
        (tileable_noise(N, 680, seed=11) - 0.5) * 0.085
        + (tileable_noise(N, 360, seed=12) - 0.5) * 0.045
    )
    lip_creases = (tileable_noise(N, 280, seed=46) - 0.5) * 0.13 * m_lip
    stubble_bumps = follicle_dots * m_stub * 0.04
    # Nổi khối gân tay/mu bàn chân, viền rãnh móng tay/chân & nếp nhăn khớp ngón/khuỷu/gối trong normal map 2048px!
    joint_creases = (tileable_noise(N, 320, seed=53) - 0.5) * 0.11 * m_joint_tan
    nail_ridge = m_nail * 0.08 - (gaussian_filter(m_nail, sigma=2.5) - m_nail) * 0.22
    h_skin = np.clip(
        0.5 + detail * 0.95 + pores + lip_creases + stubble_bumps + joint_creases
        + m_vein * 0.045 + nail_ridge - m_lid * 0.09 - m_seam * 0.14 - m_wrink * 0.03,
        0.0,
        1.0,
    )
    sn = height_to_normal(h_skin, strength=1.32, tile=False)
    hide_n_path = os.path.join(PH_DIR, "hide", "nor_gl.png")
    if os.path.exists(hide_n_path):
        hn = np.asarray(Image.open(hide_n_path).convert("RGB").resize((N, N), Image.LANCZOS), dtype=np.float32) / 255.0
        sn = sn * 0.84 + hn * 0.16
        v = sn * 2.0 - 1.0
        sn = (v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-6)) * 0.5 + 0.5
    save_rgb(sn, os.path.join(OUT_NGUOI, "da_nai_nor.png"))

    # Mắt nâu hổ phách-hạt dẻ châu Á photoreal 1024x1024 từ MakeHuman CC0 brown_eye_02.png:
    # Giữ vòng mống mắt nâu ấm có sợi tia sâu sáng có hồn (KHÔNG bị bệt chấm đen chết!) & tròng trắng ngà mềm!
    eye_src = os.path.join(MH_UPG, "realistic_eyes/assets/eyes/brown_eye_02/brown_eye_02.png")
    if not os.path.exists(eye_src):
        eye_src = os.path.join(MH_DATA, "eyes/materials/brown_eye.png")
    eye = np.asarray(Image.open(eye_src).convert("RGBA").resize((1024, 1024), Image.LANCZOS), dtype=np.float32) / 255.0
    rgb = eye[..., :3]
    lum_e = rgb.mean(axis=-1, keepdims=True)
    # Vùng mống mắt trung gian (0.09 < lum < 0.68): tăng sắc nâu hạt dẻ hổ phách rạng rỡ có sợi tia rõ nét dưới giác mạc ướt!
    iris_mid = _smoothstep(0.08, 0.20, lum_e) * _smoothstep(0.68, 0.42, lum_e)
    eye[..., 0:1] = np.clip(rgb[..., 0:1] * (1.0 + 0.42 * iris_mid), 0.0, 1.0)
    eye[..., 1:2] = np.clip(rgb[..., 1:2] * (1.0 + 0.18 * iris_mid), 0.0, 1.0)
    eye[..., 2:3] = np.clip(rgb[..., 2:3] * (1.0 - 0.08 * iris_mid), 0.0, 1.0)
    save_rgba(eye, os.path.join(OUT_NGUOI, "mat_nau_alb.png"))

    # Lông mi 3D nam tính (giữ nguyên độ chuyển alpha mượt của MakeHuman CC0 cho shader nhan_vat_long.gdshader!)
    lash_src = os.path.join(MH_UPG, "mh_system/assets/eyelashes/eyelashes01/eyelashes01.png")
    if os.path.exists(lash_src):
        la = np.asarray(Image.open(lash_src).convert("RGBA").resize((1024, 1024), Image.LANCZOS), dtype=np.float32) / 255.0
        la[..., 3] = np.clip(la[..., 3] * 0.82, 0.0, 1.0)
        save_rgba(la, os.path.join(OUT_NGUOI, "mi_den_alb.png"))

    # Tóc nam ngắn tỉa tầng 2048x2048 NGUYÊN BẢN từ MakeHuman short01_diffuse.png (giữ nguyên độ sắc sợi tóc!)
    hair_src = os.path.join(MH_SUB, "hair/short01/short01_diffuse.png")
    hair_img = Image.open(hair_src).convert("RGBA").resize((2048, 2048), Image.LANCZOS)
    ha = np.asarray(hair_img, dtype=np.float32) / 255.0
    lum_h = ha[..., 0] * 0.3 + ha[..., 1] * 0.59 + ha[..., 2] * 0.11
    # Sắc tóc đen nhánh ánh nâu espresso tự nhiên (có dải sáng sợi rõ nét dưới nắng, không bệt đen đặc!)
    ha[..., 0] = np.clip(lum_h * 0.20 + 0.018, 0.0, 1.0)
    ha[..., 1] = np.clip(lum_h * 0.165 + 0.014, 0.0, 1.0)
    ha[..., 2] = np.clip(lum_h * 0.145 + 0.012, 0.0, 1.0)
    save_rgba(ha, os.path.join(OUT_NGUOI, "toc_den_alb.png"))

    # Lông mày 1024x1024 nam tính dày mượt (mở rộng bề dày lông mày rậm nam tính + vẽ sợi tơ đa hướng tự nhiên trên khung eyebrow004!)
    brow_src = os.path.join(MH_SUB, "eyebrows/eyebrow004/eyebrow004.png")
    br = np.asarray(Image.open(brow_src).convert("RGBA").resize((1024, 1024), Image.LANCZOS), dtype=np.float32) / 255.0
    from scipy.ndimage import maximum_filter
    orig_a = br[..., 3]
    # Mở rộng bề dày chân mày lên trên & xuống nhẹ tạo dáng lông mày kiếm dày nam tính (thay vì nét mảnh 3mm!)
    thick_env = gaussian_filter(maximum_filter(orig_a, size=(22, 10)), sigma=(4.5, 3.0))
    # Tổng hợp sợi lông mày nghiêng xéo tự nhiên (đầu mày dựng nhẹ, thân mày xuôi ngang sang đuôi)
    yy_b, xx_b = np.mgrid[0:1024, 0:1024].astype(np.float32)
    rng_b = np.random.default_rng(88)
    raw_s = rng_b.standard_normal((1024, 1024)).astype(np.float32)
    # Hai lớp sợi mảnh chéo xuôi theo chiều mọc lông mày (đối xứng 2 bên UV X=512)
    s_diag1 = gaussian_filter(raw_s, sigma=(1.2, 6.5))
    s_diag2 = gaussian_filter(rng_b.standard_normal((1024, 1024)).astype(np.float32), sigma=(2.2, 3.8))
    strands = np.clip(0.55 + 1.8 * s_diag1 + 1.2 * s_diag2, 0.15, 1.0)
    # Làm nhạt mềm đầu mày trong & đuôi mày ngoài bằng chính độ đậm gốc + envelope mượt
    full_a = np.clip(np.maximum(orig_a * 1.15, thick_env * 0.92 * strands), 0.0, 1.0)
    # Feather mềm viền ngoài để hòa tan hoàn toàn vào da 2048px
    full_a = np.clip(gaussian_filter(full_a, sigma=0.9), 0.0, 1.0)
    br[..., 0] = 0.24 * strands
    br[..., 1] = 0.19 * strands
    br[..., 2] = 0.16 * strands
    br[..., 3] = full_a
    save_rgba(br, os.path.join(OUT_NGUOI, "may_den_alb.png"))


def build_khan_ran_textures():
    print("[tex] Sinh texture dệt vải Khăn rằn Nam Bộ / Krama Khmer (1024x1024)...")
    N = 1024
    y, x = np.mgrid[0:N, 0:N].astype(np.float32)
    # 16 chu kỳ sọc caro trên 1024px (64px / ô caro) — đúng tỉ lệ dệt khăn rằn thật
    period = 64.0
    ux = (x % period) / period
    uy = (y % period) / period

    # Mẫu dệt Krama/Khăn rằn truyền thống: băng đậm chính + băng đôi mảnh tạo ô đan xen
    def stripe_pattern(u):
        # 0 = trắng sợi mộc, 1 = đen chàm
        s = ((u < 0.44) | ((u >= 0.52) & (u < 0.60)) | ((u >= 0.68) & (u < 0.76))).astype(np.float32)
        return s

    wx = stripe_pattern(ux)  # sợi dọc (warp)
    wy = stripe_pattern(uy)  # sợi ngang (weft)

    # Cấu trúc sợi dệt thoi (plain weave 2x2) ở tần số cao: mỗi sợi rộng ~4px
    tx = np.floor(x / 4.0)
    ty = np.floor(y / 4.0)
    warp_over = ((tx + ty) % 2.0 == 0).astype(np.float32)
    # Độ cong nổi của từng sợi chỉ
    fx = np.sin(np.pi * ((x % 4.0) / 4.0))
    fy = np.sin(np.pi * ((y % 4.0) / 4.0))
    thread_h = warp_over * (0.45 + 0.55 * fx) + (1.0 - warp_over) * (0.45 + 0.55 * fy)

    # Sợi dọc hay sợi ngang nổi lên quyết định màu điểm ảnh -> tạo đúng ô đen / xám đan / trắng kem!
    dyed = warp_over * wx + (1.0 - warp_over) * wy
    slub = tileable_noise(N, 48, seed=31) * 0.10 + tileable_noise(N, 140, seed=32) * 0.06
    c_white = np.array([0.89, 0.85, 0.77], dtype=np.float32)
    c_black = np.array([0.055, 0.052, 0.058], dtype=np.float32)
    alb = c_white * (1.0 - dyed[..., None]) + c_black * dyed[..., None]
    alb = alb * (0.86 + 0.22 * thread_h[..., None] - 0.06 + slub[..., None])
    save_rgb(alb, os.path.join(OUT_NGUOI, "khan_ran_alb.png"))

    h_cloth = thread_h * 0.75 + slub * 1.4
    kr_n = height_to_normal(h_cloth, strength=2.6, tile=True)
    linen_n_path = os.path.join(PH_DIR, "linen", "nor_gl.png")
    if os.path.exists(linen_n_path):
        ln = np.asarray(Image.open(linen_n_path).convert("RGB").resize((N, N), Image.LANCZOS), dtype=np.float32) / 255.0
        v = (kr_n * 2.0 - 1.0) * 0.72 + (ln * 2.0 - 1.0) * 0.35
        kr_n = (v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-6)) * 0.5 + 0.5
    save_rgb(kr_n, os.path.join(OUT_NGUOI, "khan_ran_nor.png"))


def pack_polyhaven():
    print("[tex] Đóng gói texture PBR Poly Haven (vải cotton, denim, da thuộc, gỗ cổ)...")
    def copy_resize(src_rel, dst_path, size):
        p = os.path.join(PH_DIR, src_rel)
        if not os.path.exists(p):
            # thử đổi đuôi jpg/png
            alt = p[:-4] + (".png" if p.endswith(".jpg") else ".jpg")
            p = alt
        Image.open(p).convert("RGB").resize((size, size), Image.LANCZOS).save(dst_path, optimize=True)

    copy_resize("cotton/nor_gl.png", os.path.join(OUT_NGUOI, "vai_ao_nor.png"), 512)
    copy_resize("cotton/arm.jpg", os.path.join(OUT_NGUOI, "vai_ao_arm.png"), 512)
    copy_resize("denim/nor_gl.png", os.path.join(OUT_NGUOI, "vai_quan_nor.png"), 512)
    copy_resize("denim/arm.jpg", os.path.join(OUT_NGUOI, "vai_quan_arm.png"), 512)
    # Gói baked normal (nếp gấp vải thật!) & baked AO từ MakeHuman male_casualsuit06 kết hợp thớ vải Poly Haven!
    s06_dir = os.path.join(MH_UPG, "mh_system/assets/clothes/male_casualsuit06")
    s06_nor = os.path.join(s06_dir, "male_casualsuit06_normal.png")
    s06_ao = os.path.join(s06_dir, "male_casualsuit06_ao.png")
    if os.path.exists(s06_nor) and os.path.exists(s06_ao):
        sn_base = np.asarray(Image.open(s06_nor).convert("RGB").resize((1024, 1024), Image.LANCZOS), dtype=np.float32) / 255.0
        ao_base = np.asarray(Image.open(s06_ao).convert("L").resize((1024, 1024), Image.LANCZOS), dtype=np.float32) / 255.0
        # Trộn micro-weave Poly Haven cotton (lặp 6x6 trên áo) & denim (lặp 6x6 trên quần) vào baked macro fold normal!
        def tile_norm(ph_rel, rep=8):
            im = Image.open(os.path.join(PH_DIR, ph_rel)).convert("RGB").resize((1024 // rep, 1024 // rep), Image.LANCZOS)
            arr = np.asarray(im, dtype=np.float32) / 255.0
            return np.tile(arr, (rep, rep, 1))
        def blend_n(n_macro, n_micro, w_micro=0.45):
            a = n_macro * 2.0 - 1.0
            b = n_micro * 2.0 - 1.0
            c = np.stack([a[..., 0] + b[..., 0] * w_micro, a[..., 1] + b[..., 1] * w_micro, np.maximum(a[..., 2], 0.25)], axis=-1)
            c /= np.maximum(np.linalg.norm(c, axis=-1, keepdims=True), 1e-6)
            return c * 0.5 + 0.5
        save_rgb(blend_n(sn_base, tile_norm("cotton/nor_gl.png", 8), 0.42), os.path.join(OUT_NGUOI, "suit06_ao_nor.png"))
        save_rgb(blend_n(sn_base, tile_norm("denim/nor_gl.png", 8), 0.52), os.path.join(OUT_NGUOI, "suit06_quan_nor.png"))
        # Đóng gói ARM (R = baked suit06 AO, G = roughness cotton/denim, B = 0)
        c_arm = np.asarray(Image.open(os.path.join(PH_DIR, "cotton/arm.jpg")).convert("RGB").resize((256, 256), Image.LANCZOS), dtype=np.float32) / 255.0
        c_arm_t = np.tile(c_arm, (4, 4, 1))
        d_arm = np.asarray(Image.open(os.path.join(PH_DIR, "denim/arm.jpg")).convert("RGB").resize((256, 256), Image.LANCZOS), dtype=np.float32) / 255.0
        d_arm_t = np.tile(d_arm, (4, 4, 1))
        save_rgb(np.stack([np.clip(ao_base * (0.85 + 0.15 * c_arm_t[..., 0]), 0.25, 1.0), np.clip(c_arm_t[..., 1] * 0.95, 0.55, 0.96), np.zeros_like(ao_base)], axis=-1), os.path.join(OUT_NGUOI, "suit06_ao_arm.png"))
        save_rgb(np.stack([np.clip(ao_base * (0.85 + 0.15 * d_arm_t[..., 0]), 0.22, 1.0), np.clip(d_arm_t[..., 1] * 0.98, 0.68, 0.98), np.zeros_like(ao_base)], axis=-1), os.path.join(OUT_NGUOI, "suit06_quan_arm.png"))

    # Dây thừng bện thô thật từ Poly Haven hessian_380 (dùng cho dây cương, dây mũi bò & dây buộc bừa!)
    if os.path.exists(os.path.join(PH_DIR, "hessian/nor_gl.png")):
        copy_resize("hessian/diff.jpg", os.path.join(OUT_NGUOI, "da_day_alb.png"), 512)
        copy_resize("hessian/nor_gl.png", os.path.join(OUT_NGUOI, "da_day_nor.png"), 512)
    else:
        copy_resize("leather/diff.jpg", os.path.join(OUT_NGUOI, "da_day_alb.png"), 512)
        copy_resize("leather/nor_gl.png", os.path.join(OUT_NGUOI, "da_day_nor.png"), 512)
    copy_resize("wood/diff.jpg", os.path.join(OUT_NGUOI, "go_bua_alb.png"), 1024)
    copy_resize("wood/nor_gl.png", os.path.join(OUT_NGUOI, "go_bua_nor.png"), 1024)
    copy_resize("wood/arm.jpg", os.path.join(OUT_NGUOI, "go_bua_arm.png"), 1024)


def _load_ph_rgb(rel_path, size):
    p = os.path.join(PH_DIR, rel_path)
    if not os.path.exists(p):
        alt = p[:-4] + (".png" if p.endswith(".jpg") else ".jpg")
        p = alt
    return np.asarray(Image.open(p).convert("RGB").resize((size, size), Image.LANCZOS), dtype=np.float32) / 255.0


def build_ox_textures():
    print("[tex] Sinh bộ PBR chuyên sâu v2 cho Bò đua Bảy Núi (lông mịn đa tầng suede/hide, sừng hữu cơ, móng dọc thớ, mõm mềm, thổ cẩm Khmer, dây bện)...")
    # 1) Lông bò ngắn định hướng (anisotropic short tropical zebu coat) 1024x1024 seamless
    N = 1024
    rng = np.random.default_rng(77)

    def norm01(a):
        return (a - a.min()) / max(a.max() - a.min(), 1e-6)

    # Sợi lông mảnh chạy theo luồng uốn lượn tự nhiên (domain-warped directional strands — KHÔNG sọc kẻ thẳng!)
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    warp_x = (tileable_noise(N, 12, seed=71) - 0.5) * 18.0 + (tileable_noise(N, 28, seed=72) - 0.5) * 6.0
    warp_y = (tileable_noise(N, 10, seed=73) - 0.5) * 12.0

    def sample_wrap(arr, sx, sy):
        ix0 = np.floor(sx).astype(np.int32) % N
        iy0 = np.floor(sy).astype(np.int32) % N
        ix1 = (ix0 + 1) % N
        iy1 = (iy0 + 1) % N
        fx = sx - np.floor(sx)
        fy = sy - np.floor(sy)
        return (
            arr[iy0, ix0] * (1.0 - fx) * (1.0 - fy)
            + arr[iy0, ix1] * fx * (1.0 - fy)
            + arr[iy1, ix0] * (1.0 - fx) * fy
            + arr[iy1, ix1] * fx * fy
        )

    fine_raw = gaussian_filter(rng.standard_normal((N, N)).astype(np.float32), sigma=(4.8, 0.55), mode="wrap")
    med_raw = gaussian_filter(rng.standard_normal((N, N)).astype(np.float32), sigma=(11.0, 1.25), mode="wrap")
    clump_raw = gaussian_filter(rng.standard_normal((N, N)).astype(np.float32), sigma=(24.0, 3.8), mode="wrap")
    wrinkle_raw = gaussian_filter(rng.standard_normal((N, N)).astype(np.float32), sigma=(3.5, 22.0), mode="wrap")

    s1 = norm01(sample_wrap(fine_raw, xx + warp_x * 0.55, yy + warp_y * 0.45))
    s2 = norm01(sample_wrap(med_raw, xx + warp_x * 0.85, yy + warp_y * 0.65))
    cl = norm01(sample_wrap(clump_raw, xx + warp_x, yy + warp_y))
    wr = norm01(wrinkle_raw)

    suede_p = os.path.join(PH_DIR, "suede", "nor_gl.png")
    hide_p = os.path.join(PH_DIR, "hide", "nor_gl.png")
    suede_r_p = os.path.join(PH_DIR, "suede", "rough.jpg")
    suede_n = _load_ph_rgb("suede/nor_gl.png", N) if os.path.exists(suede_p) else None
    hide_n = _load_ph_rgb("hide/nor_gl.png", N) if os.path.exists(hide_p) else _load_ph_rgb("leather/nor_gl.png", N)
    suede_r = np.asarray(Image.open(suede_r_p).convert("L").resize((N, N), Image.LANCZOS), dtype=np.float32) / 255.0 if os.path.exists(suede_r_p) else np.full((N, N), 0.70, dtype=np.float32)

    fur_h = s1 * 0.46 + s2 * 0.30 + cl * 0.16 + wr * 0.08
    fur_nor = height_to_normal(fur_h, strength=2.8, tile=True)
    v_fur = fur_nor * 2.0 - 1.0
    v_hide = hide_n * 2.0 - 1.0
    if suede_n is not None:
        v_suede = suede_n * 2.0 - 1.0
        nv = np.stack([
            v_fur[..., 0] * 0.68 + v_suede[..., 0] * 0.22 + v_hide[..., 0] * 0.14,
            v_fur[..., 1] * 0.68 + v_suede[..., 1] * 0.22 + v_hide[..., 1] * 0.14,
            np.maximum(v_fur[..., 2], 0.30),
        ], axis=-1)
    else:
        nv = np.stack([
            v_fur[..., 0] * 0.80 + v_hide[..., 0] * 0.20,
            v_fur[..., 1] * 0.80 + v_hide[..., 1] * 0.20,
            np.maximum(v_fur[..., 2], 0.30),
        ], axis=-1)
    nv /= np.maximum(np.linalg.norm(nv, axis=-1, keepdims=True), 1e-6)
    save_rgb(nv * 0.5 + 0.5, os.path.join(OUT_BO, "bo_long_nor.png"))

    # Chi tiết đóng gói RGBA:
    # R = sắc sợi lông, G = độ nhám sợi (nhung mượt tự nhiên, không bóng nhựa!),
    # B = micro-AO khe lông / nếp da, A = độ dịch ánh lụa dọc sợi lông
    strand_val = np.clip(s1 * 0.58 + s2 * 0.32 + cl * 0.10, 0.0, 1.0)
    detail = np.stack([
        np.clip(0.32 + 0.68 * strand_val, 0.0, 1.0),
        np.clip(suede_r * 0.45 + (0.46 + 0.36 * (1.0 - strand_val * 0.65 - cl * 0.35)) * 0.55, 0.44, 0.88),
        np.clip(0.55 + 0.30 * cl + 0.15 * wr, 0.0, 1.0),
        np.clip(0.5 + (s1 - s2) * 0.85, 0.0, 1.0),
    ], axis=-1)
    save_rgba(detail, os.path.join(OUT_BO, "bo_long_detail.png"))

    # 2) Sừng bò hữu cơ (HẾT vằn ngựa vằn!): gốc màu xương nâu-xám có vòng gờ dịu 42% gốc -> ngọn đen mun bóng mịn!
    S = 512
    yy_s, xx_s = np.mgrid[0:S, 0:S].astype(np.float32) / S
    n_low = tileable_noise(S, 10, seed=41)
    n_med = tileable_noise(S, 26, seed=43)
    long_fib = norm01(gaussian_filter(rng.standard_normal((S, S)).astype(np.float32), sigma=(18.0, 0.9), mode="wrap"))
    ring_env = np.clip(1.0 - yy_s / 0.48, 0.0, 1.0) ** 1.6
    rings = (0.5 + 0.5 * np.sin(yy_s * 54.0 + n_low * 3.8 + n_med * 1.4)) * ring_env
    cracks = np.clip((long_fib - 0.72) / 0.28, 0.0, 1.0) * np.clip(1.0 - yy_s * 1.15, 0.0, 1.0)
    horn_h = rings * 0.42 + long_fib * 0.44 - cracks * 0.25 + n_med * 0.14
    save_rgb(height_to_normal(norm01(horn_h), strength=2.6, tile=True), os.path.join(OUT_BO, "bo_sung_nor.png"))

    root_col = np.array([0.42, 0.36, 0.28], dtype=np.float32)
    mid_col = np.array([0.22, 0.17, 0.13], dtype=np.float32)
    tip_col = np.array([0.045, 0.040, 0.038], dtype=np.float32)
    t1 = np.clip((yy_s - 0.05) / 0.45, 0.0, 1.0)
    t2 = np.clip((yy_s - 0.42) / 0.42, 0.0, 1.0)
    horn_alb = root_col * (1.0 - t1[..., None]) + mid_col * t1[..., None]
    horn_alb = horn_alb * (1.0 - t2[..., None]) + tip_col * t2[..., None]
    horn_alb *= (0.88 + 0.14 * rings[..., None] + 0.12 * (long_fib[..., None] - 0.5) - 0.14 * cracks[..., None])
    save_rgb(np.clip(horn_alb, 0.0, 1.0), os.path.join(OUT_BO, "bo_sung_alb.png"))

    # 3) Móng bò RIÊNG BIỆT (bo_mong_nor.png: thớ sừng mọc DỌC từ vành móng xuống đế, KHÔNG vằn ngang!)
    hoof_vert = norm01(gaussian_filter(rng.standard_normal((S, S)).astype(np.float32), sigma=(22.0, 0.85), mode="wrap"))
    hoof_band = (0.5 + 0.5 * np.sin(yy_s * 18.0 + tileable_noise(S, 12, seed=48) * 2.2)) * 0.16
    hoof_h = hoof_vert * 0.72 + hoof_band + tileable_noise(S, 45, seed=49) * 0.12
    save_rgb(height_to_normal(norm01(hoof_h), strength=2.2, tile=True), os.path.join(OUT_BO, "bo_mong_nor.png"))

    # 4) Mõm bò ướt hạt đệm da tròn mềm (nasolabial cobblestone làm mịn tròn đỉnh, KHÔNG gai đá sỏi!)
    M = 512
    rng_m = np.random.default_rng(55)
    n_pts = 720
    pts = rng_m.uniform(0, M, (n_pts, 2)).astype(np.float32)
    tiled = np.concatenate([pts + np.array([dx * M, dy * M]) for dx in (-1, 0, 1) for dy in (-1, 0, 1)], axis=0)
    from scipy.spatial import cKDTree
    tree = cKDTree(tiled)
    gy, gx = np.mgrid[0:M, 0:M].astype(np.float32)
    grid = np.stack([gx.ravel(), gy.ravel()], axis=-1)
    dists, _ = tree.query(grid, k=2)
    d1 = dists[:, 0].reshape(M, M)
    d2 = dists[:, 1].reshape(M, M)
    cell = np.clip((d2 - d1) / 4.2, 0.0, 1.0)
    cobble = gaussian_filter(np.power(cell, 0.42), sigma=1.1, mode="wrap") * 0.88 + tileable_noise(M, 64, seed=56) * 0.12
    save_rgb(height_to_normal(norm01(cobble), strength=2.1, tile=True), os.path.join(OUT_BO, "bo_mom_nor.png"))

    # 5) Thổ cẩm lễ hội Sene Dolta Khmer (nền gấm đỏ son dệt vải lanh + hoa văn Kbach hình thoi vàng kim + viền xanh ngọc!)
    K = 512
    ky, kx = np.mgrid[0:K, 0:K].astype(np.float32) / K
    u = (kx * 10.0) % 1.0 - 0.5
    v = (ky * 10.0) % 1.0 - 0.5
    diam = np.abs(u) + np.abs(v)
    motif_outer = (np.abs(diam - 0.36) < 0.048).astype(np.float32)
    motif_inner = (diam < 0.135).astype(np.float32)
    dot_corner = ((np.abs(np.abs(u) - 0.46) < 0.05) & (np.abs(np.abs(v) - 0.46) < 0.05)).astype(np.float32)
    motif = np.clip(motif_outer + motif_inner + dot_corner * 0.8, 0.0, 1.0)
    border_gold = ((ky < 0.095) | (ky > 0.905) | ((ky > 0.135) & (ky < 0.175)) | ((ky > 0.825) & (ky < 0.865))).astype(np.float32)
    border_jade = (((ky >= 0.095) & (ky <= 0.135)) | ((ky >= 0.865) & (ky <= 0.905))).astype(np.float32)
    gold_mask = np.clip(np.maximum(motif * 0.92, border_gold), 0.0, 1.0)

    linen_n = _load_ph_rgb("linen/nor_gl.png", K) if os.path.exists(os.path.join(PH_DIR, "linen/nor_gl.png")) else None
    weave = 0.88 + 0.12 * np.sin(kx * K * 1.6) * np.sin(ky * K * 1.6)
    c_red = np.array([0.62, 0.055, 0.048], dtype=np.float32)
    c_jade = np.array([0.05, 0.28, 0.20], dtype=np.float32)
    c_gold = np.array([0.94, 0.74, 0.19], dtype=np.float32)
    brocade = c_red * (1.0 - border_jade[..., None]) + c_jade * border_jade[..., None]
    brocade = (brocade * (1.0 - gold_mask[..., None]) + c_gold * gold_mask[..., None]) * weave[..., None]
    save_rgb(np.clip(brocade, 0.0, 1.0), os.path.join(OUT_BO, "bo_le_hoi_alb.png"))

    broc_nor = height_to_normal(gold_mask * 0.65 + weave * 0.35, strength=2.6, tile=True)
    if linen_n is not None:
        vb = (broc_nor * 2.0 - 1.0) * 0.78 + (linen_n * 2.0 - 1.0) * 0.28
        vb[..., 2] = np.maximum(vb[..., 2], 0.3)
        vb /= np.maximum(np.linalg.norm(vb, axis=-1, keepdims=True), 1e-6)
        broc_nor = vb * 0.5 + 0.5
    save_rgb(broc_nor, os.path.join(OUT_BO, "bo_le_hoi_nor.png"))

    # 6) Dây cương / dây mũi bện thừng đay thật (Poly Haven hessian_380 + thớ xoắn 3 tao!)
    H_sz = 512
    hy, hx = np.mgrid[0:H_sz, 0:H_sz].astype(np.float32) / H_sz
    strand_twist = 0.5 + 0.5 * np.sin((hx * 3.0 + hy * 9.0) * 2.0 * np.pi)
    micro_fiber = norm01(gaussian_filter(rng.standard_normal((H_sz, H_sz)).astype(np.float32), sigma=(6.0, 0.8), mode="wrap"))
    if os.path.exists(os.path.join(PH_DIR, "hessian/diff.jpg")):
        hess_alb = _load_ph_rgb("hessian/diff.jpg", H_sz)
        hess_nor = _load_ph_rgb("hessian/nor_gl.png", H_sz)
        rope_alb = np.clip(hess_alb * (0.76 + 0.36 * strand_twist[..., None]), 0.0, 1.0)
        twist_nor = height_to_normal(strand_twist * 0.75 + micro_fiber * 0.25, strength=3.2, tile=True)
        vr = (twist_nor * 2.0 - 1.0) * 0.70 + (hess_nor * 2.0 - 1.0) * 0.40
        vr[..., 2] = np.maximum(vr[..., 2], 0.25)
        vr /= np.maximum(np.linalg.norm(vr, axis=-1, keepdims=True), 1e-6)
        rope_nor = vr * 0.5 + 0.5
    else:
        rope_alb = np.tile(np.array([0.56, 0.45, 0.31], dtype=np.float32), (H_sz, H_sz, 1)) * (0.72 + 0.42 * strand_twist[..., None])
        rope_nor = height_to_normal(strand_twist * 0.75 + micro_fiber * 0.25, strength=3.4, tile=True)
    save_rgb(rope_alb, os.path.join(OUT_BO, "bo_day_alb.png"))
    save_rgb(rope_nor, os.path.join(OUT_BO, "bo_day_nor.png"))


if __name__ == "__main__":
    build_human_textures()
    build_khan_ran_textures()
    pack_polyhaven()
    build_ox_textures()
    print("DONE ALL PBR TEXTURES.")
