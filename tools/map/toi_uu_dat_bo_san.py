#!/usr/bin/env python3
"""Tối ưu lớp đất/cỏ & độ nhám (roughness) vùng sân đua, khán đài, sân chùa và xóm làng trên Terrain3D.

Khắc phục triệt để 2 lỗi của dữ liệu cũ:
1. Kênh alpha của gan_color.png (wetness modifier trong Terrain3D) bị gắn 0.22 (-0.56 roughness)
   tràn cả lên bờ đê khô, bãi khán giả, sân rạp lễ và sân nhà làng -> gây bóng loáng như nhựa đường ướt.
2. Vùng bờ đê & xóm làng quanh sân đua (0 <= sd <= 38 m và quanh 10 nhà ven sân) chỉ phủ đất nâu/bùn (ID 0/1/6),
   thiếu mảng cỏ bờ đê tự nhiên (ID 2) xen kẽ lối mòn đất phù sa (ID 1/6).
"""
import json, math, os, shutil
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
DH = os.path.join(ROOT, "game", "assets", "map", "dia_hinh")
NG = os.path.join(DH, "nguon")


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def hash2(ix, iy, seed):
    h = (np.asarray(ix, np.int64) * 374761393 + np.asarray(iy, np.int64) * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    h = h ^ (h >> 16)
    return (h & 0xFFFFFF).astype(np.float32) / 16777216.0


def vnoise(x, y, seed):
    fx0 = np.floor(x)
    fy0 = np.floor(y)
    fx = (x - fx0).astype(np.float32)
    fy = (y - fy0).astype(np.float32)
    ix = fx0.astype(np.int64)
    iy = fy0.astype(np.int64)
    u = fx * fx * (3.0 - 2.0 * fx)
    v = fy * fy * (3.0 - 2.0 * fy)
    a = hash2(ix, iy, seed)
    b = hash2(ix + 1, iy, seed)
    c = hash2(ix, iy + 1, seed)
    d = hash2(ix + 1, iy + 1, seed)
    return (a * (1.0 - u) + b * u) * (1.0 - v) + (c * (1.0 - u) + d * u) * v


def fbm(x, y, octaves, seed):
    s, amp, tot = 0.0, 1.0, 0.0
    for i in range(octaves):
        s = s + vnoise(x * (2 ** i), y * (2 ** i), seed + i * 19) * amp
        tot += amp
        amp *= 0.5
    return s / tot


def main():
    meta = json.load(open(os.path.join(DH, "ban_do.json")))
    half = int(meta["gan"]["half"])
    n = half * 2
    goc = float(meta["san_dua"]["goc"])
    ct, st = math.cos(goc), math.sin(goc)

    f_h = os.path.join(NG, "gan_height.r32")
    f_c = os.path.join(NG, "gan_control.r32")
    f_col = os.path.join(NG, "gan_color.png")
    f_c_bak = os.path.join(NG, "gan_control.orig.r32")
    f_col_bak = os.path.join(NG, "gan_color.orig.png")

    if not os.path.exists(f_c_bak):
        shutil.copy2(f_c, f_c_bak)
    if not os.path.exists(f_col_bak):
        shutil.copy2(f_col, f_col_bak)

    H = np.fromfile(f_h, dtype="<f4").reshape(n, n)
    CTRL = np.fromfile(f_c_bak, dtype="<u4").reshape(n, n).copy()
    COL = np.array(Image.open(f_col_bak).convert("RGBA"), dtype=np.uint8)

    # Trích bit cũ từ control map
    base_id = (CTRL >> 27) & 0x1F
    over_id = (CTRL >> 22) & 0x1F
    blend_u8 = (CTRL >> 14) & 0xFF
    low_bits = CTRL & 0x3FFF  # giữ nguyên hole bit & các flag cũ!
    is_hole = ((CTRL >> 2) & 0x1) != 0

    # Toạ độ thế giới (khớp sinh_ban_do.py)
    X1 = np.arange(n, dtype=np.float32) - half + 0.5

    # Xử lý theo dải để tiết kiệm RAM
    B = 512
    # 10 ngôi nhà xóm làng ven sân (khớp chính xác xom_ven_san trong ban_do_bay_nui.gd)
    xom_uv = [
        (-118.0, -50.0), (-128.0, -34.0), (-116.0, 48.0), (-98.0, 66.0),
        (62.0, -64.0), (92.0, -58.0), (114.0, -36.0), (112.0, 38.0),
        (76.0, 68.0), (28.0, 74.0),
    ]
    chua_uv = (-86.0, -68.0)

    for r0 in range(0, n, B):
        sl = slice(r0, min(n, r0 + B))
        Zw = X1[sl][:, None]
        X = X1[None, :]
        h = H[sl]
        u = X * ct + Zw * st
        v = -X * st + Zw * ct

        fu = np.abs(u) - 75.0
        fv = np.abs(v) - 30.0
        sd = np.hypot(np.maximum(fu, 0.0), np.maximum(fv, 0.0)) + np.minimum(np.maximum(fu, fv), 0.0)

        n_sm = fbm(X / 9.0, Zw / 9.0, 3, 71)
        n_md = fbm(X / 28.0, Zw / 28.0, 3, 103)

        # ---- 1) Sửa TRIỆT ĐỂ kênh alpha (wetness/roughness) toàn bản đồ ----
        # Terrain3D: roughness = clamp(fma(color_map.a - 0.5, 2.0, normal_rough.a), 0, 1); SPECULAR = 1 - roughness
        # Đất khô / bờ đê / sân làng / đồi núi (h > 0.24 m): a = 0.58..0.66 -> 100% nhám tự nhiên, KHÔNG bóng nhựa!
        # Ruộng bằng ngoài xa (0.0 <= h <= 0.24 m): a = 0.50 (giữ nguyên độ nhám texture, nước phản chiếu đã có NuocRuong lo)
        # Lòng kênh sâu (h < -0.25 m): a = 0.36 (đất bờ kênh hơi ẩm)
        a_new = np.where(
            h > 0.24,
            0.57 + 0.09 * n_sm,
            np.where(h >= -0.20, 0.49 + 0.05 * n_sm, 0.36 + 0.06 * n_sm),
        )

        # Màu RGB cơ sở
        col_r = COL[sl, :, 0].astype(np.float32) / 255.0
        col_g = COL[sl, :, 1].astype(np.float32) / 255.0
        col_b = COL[sl, :, 2].astype(np.float32) / 255.0

        b_id = base_id[sl]
        o_id = over_id[sl]
        bl = blend_u8[sl].astype(np.float32) / 255.0
        hole = is_hole[sl]

        # ---- 2) Vùng đất khô cao (h > 0.30 m) trong bán kính 240 m quanh sân: nâng ID 0 (bùn ướt) thành cỏ/đất bờ ----
        near240 = (np.abs(u) < 240.0) & (np.abs(v) < 190.0) & (~hole)
        dry_mud = near240 & (h > 0.30) & (b_id == 0)
        if np.any(dry_mud):
            b_id = np.where(dry_mud, 2, b_id)
            o_id = np.where(dry_mud, 1, o_id)
            bl = np.where(dry_mud, 0.24 + 0.38 * n_sm, bl)

        # ---- 3) Bờ bao, bãi khán giả & thảm cỏ quanh sân đấu (0 <= sd <= 44 m) ----
        arena_ring = (sd >= -0.5) & (sd <= 44.0) & (~hole) & (h > 0.22)
        if np.any(arena_ring):
            # Mặc định: thảm cỏ bờ đê (ID 2) xen đất phù sa tự nhiên (ID 1)
            grass_bl = np.clip(0.16 + 0.36 * n_sm + 0.16 * (n_md - 0.5), 0.08, 0.58)

            # Lối đi dẫm mòn khán giả:
            # - Trước khán đài & rạp lễ bờ Bắc (u in [-64, 64], v in [-40, -31.5])
            path_north = smoothstep(42.5, 39.0, -v) * smoothstep(30.2, 32.0, -v) * smoothstep(68.0, 56.0, np.abs(u))
            # - Đường bờ Nam khán giả & rạp Nam (u in [-62, 62], v in [31.5, 38.8])
            path_south = smoothstep(40.5, 37.2, v) * smoothstep(30.4, 32.2, v) * smoothstep(66.0, 54.0, np.abs(u))
            # - Sân cổng chào Tây & lối vào (u in [-98, -74], v in [-12, 12])
            path_west = smoothstep(-98.0, -88.0, u) * smoothstep(-73.0, -76.0, u) * smoothstep(14.0, 7.0, np.abs(v))
            # - Lối mòn mỏng trên đỉnh bờ đê sát hàng rào (sd in [0.8, 3.8])
            path_crest = smoothstep(0.4, 1.4, sd) * smoothstep(4.6, 3.2, sd) * 0.42

            wear = np.clip(np.maximum.reduce([path_north * 0.78, path_south * 0.58, path_west * 0.85, path_crest]) + (n_sm - 0.5) * 0.28, 0.0, 1.0)

            # Vùng cỏ chiếm ưu thế vs vùng lối mòn đất phù sa chiếm ưu thế
            is_path = arena_ring & (wear > 0.52)
            is_lawn = arena_ring & (~is_path)

            b_id = np.where(is_lawn, 2, np.where(is_path, 1, b_id))
            o_id = np.where(is_lawn, 1, np.where(is_path, 2, o_id))
            bl = np.where(
                is_lawn,
                np.clip(grass_bl + wear * 0.35, 0.08, 0.65),
                np.where(is_path, np.clip(0.48 - (wear - 0.52) * 0.72 + (n_sm - 0.5) * 0.22, 0.08, 0.55), bl),
            )
            # Nhuộm tint màu tự nhiên (xanh rì ấm trên bãi cỏ, vàng đất phù sa nhẹ trên lối mòn)
            gt = 0.88 + 0.22 * n_md
            col_r = np.where(is_lawn, 0.90 * gt, np.where(is_path, 0.98 * gt, col_r))
            col_g = np.where(is_lawn, 0.96 * gt, np.where(is_path, 0.95 * gt, col_g))
            col_b = np.where(is_lawn, 0.80 * gt, np.where(is_path, 0.86 * gt, col_b))
            a_new = np.where(arena_ring, 0.62 + 0.08 * n_sm, a_new)

        # ---- 4) Khuôn viên Chùa Khmer (-86, -68) & lối vào chùa ----
        d_chua = np.hypot(u - chua_uv[0], v - chua_uv[1])
        in_chua = (d_chua < 34.0) & (~hole) & (h > 0.15)
        if np.any(in_chua):
            inner_yard = in_chua & (d_chua < 18.0)
            outer_garden = in_chua & (~inner_yard)
            b_id = np.where(inner_yard, 6, np.where(outer_garden, 2, b_id))
            o_id = np.where(inner_yard, 2, np.where(outer_garden, 4, o_id))
            bl = np.where(inner_yard, 0.18 + 0.25 * n_sm, np.where(outer_garden, 0.25 + 0.38 * n_sm, bl))
            a_new = np.where(in_chua, 0.64 + 0.06 * n_sm, a_new)

        # ---- 5) 10 ngôi nhà xóm làng ven sân (sân đất sạch + vườn cỏ xanh quanh nhà) ----
        for xu, xv in xom_uv:
            d_nha = np.hypot(u - xu, v - xv)
            in_garden = (d_nha < 23.0) & (~hole) & (h > 0.10)
            if not np.any(in_garden):
                continue
            in_yard = in_garden & (d_nha < 9.5 + (n_sm - 0.5) * 3.0)
            in_lawn_v = in_garden & (~in_yard)
            b_id = np.where(in_yard, 1, np.where(in_lawn_v, 2, b_id))
            o_id = np.where(in_yard, 6, np.where(in_lawn_v, 4, o_id))
            bl = np.where(
                in_yard,
                0.28 + 0.35 * n_sm,
                np.where(in_lawn_v, 0.22 + 0.40 * n_sm, bl),
            )
            gt = 0.88 + 0.20 * n_md
            col_r = np.where(in_yard, 0.98 * gt, np.where(in_lawn_v, 0.88 * gt, col_r))
            col_g = np.where(in_yard, 0.94 * gt, np.where(in_lawn_v, 0.96 * gt, col_g))
            col_b = np.where(in_yard, 0.85 * gt, np.where(in_lawn_v, 0.80 * gt, col_b))
            a_new = np.where(in_garden, 0.63 + 0.07 * n_sm, a_new)

        # Đóng gói lại control map & color map
        bl_u8 = np.clip(np.round(bl * 255.0), 0, 255).astype(np.uint32)
        CTRL[sl] = (b_id.astype(np.uint32) << 27) | (o_id.astype(np.uint32) << 22) | (bl_u8 << 14) | low_bits[sl]
        COL[sl, :, 0] = np.clip(np.round(col_r * 255.0), 0, 255).astype(np.uint8)
        COL[sl, :, 1] = np.clip(np.round(col_g * 255.0), 0, 255).astype(np.uint8)
        COL[sl, :, 2] = np.clip(np.round(col_b * 255.0), 0, 255).astype(np.uint8)
        COL[sl, :, 3] = np.clip(np.round(a_new * 255.0), 0, 255).astype(np.uint8)

    CTRL.astype("<u4").tofile(f_c)
    Image.fromarray(COL, "RGBA").save(f_col)

    # Thống kê nhanh vùng tâm 240x240 m quanh sân đấu
    csub = CTRL[n // 2 - 120 : n // 2 + 120, n // 2 - 120 : n // 2 + 120]
    bid = (csub >> 27) & 0x1F
    u_b, cnt_b = np.unique(bid, return_counts=True)
    asub = COL[n // 2 - 120 : n // 2 + 120, n // 2 - 120 : n // 2 + 120, 3]
    print("OK! Center 240x240m base_id:", dict(zip(u_b.tolist(), cnt_b.tolist())))
    print("OK! Center 240x240m alpha percentiles/255:", np.round(np.percentile(asub, [0, 10, 25, 50, 75, 90, 100]) / 255.0, 3))


if __name__ == "__main__":
    main()
