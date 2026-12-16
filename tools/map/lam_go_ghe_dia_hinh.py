#!/usr/bin/env python3
"""Điêu khắc chuyên sâu địa hình gồ ghề, lồi lõm tự nhiên toàn bản đồ Bảy Núi - An Giang:
- Phá phẳng toàn bộ 4 mặt bờ đê sân đấu (Bắc, Nam, Tây, Đông), sau khán đài & lối vào cổng chào.
- Dùng soft-floor lồi lõm thay vì chặn cứng 0.14 m -> lòng mương thoát nước & sân vườn không bao giờ phẳng lì.
- Dùng mặt nạ nước chính xác từ o_ruong / kenh / ao trong ban_do.json: bảo vệ lòng nước ngập, đồng thời
  đắp bờ ruộng (bờ thửa) & bờ kênh lồi lõm tự nhiên, còn mọi vùng đất khô Đông/Tây/Nam/Bắc đều gồ ghề rõ khối.
- Đắp gò nền nhà không đều + mương vườn + rãnh xe bò cho cả 16 nhà xóm ven sân lẫn toàn bộ nhà làng gần (<650 m).
- Nâng gò chùa Bắc (khớp đúng lõi tường sân chùa xoay) + gò chùa Nam + mô gốc cây/thốt nốt ven sân.
- Tuyệt đối giữ nguyên lòng ruộng bùn đua (sd < -1.6) để bảo toàn vật lý đua bò.

Chạy:
  python3 tools/map/toi_uu_dat_bo_san.py
  python3 tools/map/lam_go_ghe_dia_hinh.py
  tools/bin/godot --headless --path game --script res://scripts/ban_do/cap_nhat_heightmap.gd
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


def soft_lower(h, floor_h, k=0.18):
    """Ép đáy mượt C-vô-cực theo mặt đáy lồi lõm floor_h -> KHÔNG BAO GIỜ tạo sàn phẳng 0.14m!"""
    z = (h - floor_h) / k
    # log(1 + exp(z)) ổn định số học
    sp = np.where(z > 18.0, z, np.log1p(np.exp(np.clip(z, -30.0, 18.0))))
    return floor_h + k * sp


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
        s = s + vnoise(x * (2 ** i), y * (2 ** i), seed + i * 23) * amp
        tot += amp
        amp *= 0.5
    return s / tot


def ridged(x, y, seed):
    n = vnoise(x, y, seed)
    return 1.0 - np.abs(n * 2.0 - 1.0)


def build_water_and_bund_masks(meta, n, half, ct, st):
    """Xây mặt nạ chính xác lòng nước (o_ruong + kenh + ao) và viền bờ ruộng/bờ kênh (bund_mask)."""
    water = np.zeros((n, n), dtype=np.float32)
    bund = np.zeros((n, n), dtype=np.float32)

    # 1) Ô ruộng ngập nước (o_ruong) + viền bờ ruộng đắp nổi rộng ~2.4 m quanh mép mỗi ô!
    for pl in meta.get("o_ruong", []):
        cx, cz, hu, hv, wy, stt, _ = pl
        if math.hypot(cx, cz) > 1520.0:
            continue
        rmax = math.hypot(hu, hv) + 5.0
        x0 = max(0, int(math.floor(cx - rmax + half)))
        x1 = min(n, int(math.ceil(cx + rmax + half)) + 1)
        z0 = max(0, int(math.floor(cz - rmax + half)))
        z1 = min(n, int(math.ceil(cz + rmax + half)) + 1)
        if x0 >= x1 or z0 >= z1:
            continue
        xs = (np.arange(x0, x1, dtype=np.float32) - half + 0.5) - cx
        zs = (np.arange(z0, z1, dtype=np.float32) - half + 0.5) - cz
        dx = xs[None, :]
        dz = zs[:, None]
        lu = dx * ct + dz * st
        lv = -dx * st + dz * ct
        du = np.abs(lu) - hu
        dv = np.abs(lv) - hv
        d_edge = np.maximum(du, dv)  # < 0 bên trong ô ruộng, > 0 bên ngoài
        # Lòng ruộng (vào sâu > 0.4 m so với mép) là mặt nước phẳng cần bảo vệ
        w_in = smoothstep(0.6, -1.8, d_edge)
        # Bờ ruộng đất nhô gồ ghề ngay rìa ô ruộng (che mép nước phẳng không lộ viền trắng cạnh nhà!)
        b_rim = np.exp(-0.5 * ((d_edge - 1.5) / 1.95) ** 2)
        water[z0:z1, x0:x1] = np.maximum(water[z0:z1, x0:x1], w_in)
        bund[z0:z1, x0:x1] = np.maximum(bund[z0:z1, x0:x1], b_rim)

    # 2) Kênh rạch (kenh) + bờ đê ven kênh gồ ghề
    for kn in meta.get("kenh", []):
        hw = float(kn["w"]) * 0.5
        pts = kn["p"]
        for i in range(len(pts) - 1):
            ax, az = float(pts[i][0]), float(pts[i][1])
            bx, bz = float(pts[i + 1][0]), float(pts[i + 1][1])
            if min(math.hypot(ax, az), math.hypot(bx, bz)) > 1520.0:
                continue
            pad = hw + 9.0
            x0 = max(0, int(math.floor(min(ax, bx) - pad + half)))
            x1 = min(n, int(math.ceil(max(ax, bx) + pad + half)) + 1)
            z0 = max(0, int(math.floor(min(az, bz) - pad + half)))
            z1 = min(n, int(math.ceil(max(az, bz) + pad + half)) + 1)
            if x0 >= x1 or z0 >= z1:
                continue
            xs = np.arange(x0, x1, dtype=np.float32) - half + 0.5
            zs = np.arange(z0, z1, dtype=np.float32) - half + 0.5
            px = xs[None, :] - ax
            pz = zs[:, None] - az
            vx, vz = bx - ax, bz - az
            l2 = max(vx * vx + vz * vz, 1e-4)
            t = np.clip((px * vx + pz * vz) / l2, 0.0, 1.0)
            dist = np.hypot(px - t * vx, pz - t * vz)
            w_in = smoothstep(hw + 1.5, hw - 1.5, dist)
            levee = np.exp(-0.5 * ((dist - (hw + 3.6)) / 2.4) ** 2) * 1.45
            water[z0:z1, x0:x1] = np.maximum(water[z0:z1, x0:x1], w_in)
            bund[z0:z1, x0:x1] = np.maximum(bund[z0:z1, x0:x1], levee)

    # 3) Ao hồ (ao)
    for ao in meta.get("ao", []):
        pts = ao["p"]
        if len(pts) < 3:
            continue
        cx = sum(p[0] for p in pts) / len(pts)
        cz = sum(p[1] for p in pts) / len(pts)
        rad = max(math.hypot(p[0] - cx, p[1] - cz) for p in pts)
        x0 = max(0, int(math.floor(cx - rad - 10 + half)))
        x1 = min(n, int(math.ceil(cx + rad + 10 + half)) + 1)
        z0 = max(0, int(math.floor(cz - rad - 10 + half)))
        z1 = min(n, int(math.ceil(cz + rad + 10 + half)) + 1)
        if x0 < x1 and z0 < z1:
            xs = (np.arange(x0, x1, dtype=np.float32) - half + 0.5) - cx
            zs = (np.arange(z0, z1, dtype=np.float32) - half + 0.5) - cz
            dist = np.hypot(xs[None, :], zs[:, None])
            water[z0:z1, x0:x1] = np.maximum(water[z0:z1, x0:x1], smoothstep(rad + 2.0, rad - 8.0, dist))

    return water, bund


def main():
    meta = json.load(open(os.path.join(DH, "ban_do.json")))
    half = int(meta["gan"]["half"])
    n = half * 2
    goc = float(meta["san_dua"]["goc"])
    ct, st = math.cos(goc), math.sin(goc)

    f_h = os.path.join(NG, "gan_height.r32")
    f_h_bak = os.path.join(NG, "gan_height.orig.r32")
    f_c = os.path.join(NG, "gan_control.r32")
    f_col = os.path.join(NG, "gan_color.png")

    if not os.path.exists(f_h_bak):
        shutil.copy2(f_h, f_h_bak)
        print("Đã sao lưu gan_height.orig.r32")

    H0 = np.fromfile(f_h_bak, dtype="<f4").reshape(n, n)
    H = H0.copy()

    print("Đang dựng mặt nạ chính xác cho ô ruộng ngập nước, kênh rạch & bờ ruộng...")
    WATER, BUND_MASK = build_water_and_bund_masks(meta, n, half, ct, st)

    # 16 ngôi nhà xóm làng ven sân (khớp 100% xom_ven_san trong ban_do_bay_nui.gd!)
    xom_uv = [
        (41.0, -56.0), (-94.0, -45.0), (-114.0, -48.0), (-128.0, -34.0),
        (-112.0, 48.0), (-94.0, 62.0), (62.0, -58.0), (76.0, -60.0),
        (92.0, -54.0), (112.0, -34.0), (110.0, 38.0), (72.0, 62.0),
        (44.0, 66.0), (16.0, 70.0), (-52.0, 62.0), (-68.0, -84.0),
    ]
    # Thêm toàn bộ nhà làng gần trong ban_do.json (< 620 m, ngoài vùng lõi sân đua) -> mỗi nhà đều có gò nền gồ ghề!
    outer_houses = []
    for nh in meta.get("nha", []):
        wx, wy_h, wz = float(nh[0]), float(nh[1]), float(nh[2])
        d_c = math.hypot(wx, wz)
        if d_c > 620.0:
            continue
        uu = wx * ct + wz * st
        vv = -wx * st + wz * ct
        if abs(uu) < 102.0 and abs(vv) < 62.0:
            continue
        outer_houses.append((wx, wz, uu, vv))
    print(f"Tổng số nhà được đắp gò nền gồ ghề: {len(xom_uv)} nhà ven sân + {len(outer_houses)} nhà làng lân cận (<620m)")

    # Gốc thốt nốt & cây cổ thụ gần sân (< 210 m) -> tạo mô đất rễ cây tự nhiên
    tree_mounds = []
    for src_key in ("thot_not", "cay"):
        for pt in meta.get(src_key, []):
            wx, wz = float(pt[0]), float(pt[2])
            if math.hypot(wx, wz) > 210.0:
                continue
            uu = wx * ct + wz * st
            vv = -wx * st + wz * ct
            if abs(uu) < 77.0 and abs(vv) < 32.5:
                continue
            tree_mounds.append((wx, wz))

    chua_bac_uv = (-86.0, -68.0)
    chua_nam_list = [(float(ch[0]), float(ch[2])) for ch in meta.get("chua", [])]

    X1 = np.arange(n, dtype=np.float32) - half + 0.5
    B = 512

    # Tạo sẵn mảng gò nền cho nhà làng ngoài + mô rễ cây (gộp bằng maximum -> KHÔNG cộng dồn thành chóp nhọn khi 2 nhà sát nhau!)
    EXTRA_MOUND = np.zeros((n, n), dtype=np.float32)
    EXTRA_DITCH = np.zeros((n, n), dtype=np.float32)
    EXTRA_CORE = np.zeros((n, n), dtype=np.float32)

    # Xóa mặt nạ nước tại gò chùa Bắc & 16 nền nhà ven sân (tránh ô ruộng chồng mép làm mất gò chùa/nhà!)
    for (cu, cv, crad) in [(-86.0, -68.0, 28.0)] + [(xu, xv, 11.5) for (xu, xv) in xom_uv]:
        cwx = cu * ct - cv * st
        cwz = cu * st + cv * ct
        x0 = max(0, int(math.floor(cwx - crad - 4 + half)))
        x1 = min(n, int(math.ceil(cwx + crad + 4 + half)) + 1)
        z0 = max(0, int(math.floor(cwz - crad - 4 + half)))
        z1 = min(n, int(math.ceil(cwz + crad + 4 + half)) + 1)
        if x0 < x1 and z0 < z1:
            dx = (np.arange(x0, x1, dtype=np.float32) - half + 0.5)[None, :] - cwx
            dz = (np.arange(z0, z1, dtype=np.float32) - half + 0.5)[:, None] - cwz
            d = np.hypot(dx, dz)
            WATER[z0:z1, x0:x1] *= smoothstep(crad - 4.0, crad + 3.0, d)

    for idx, (wx, wz, uu, vv) in enumerate(outer_houses):
        rad = 22.0
        x0 = max(0, int(math.floor(wx - rad + half)))
        x1 = min(n, int(math.ceil(wx + rad + half)) + 1)
        z0 = max(0, int(math.floor(wz - rad + half)))
        z1 = min(n, int(math.ceil(wz + rad + half)) + 1)
        if x0 >= x1 or z0 >= z1:
            continue
        dx = (np.arange(x0, x1, dtype=np.float32) - half + 0.5)[None, :] - wx
        dz = (np.arange(z0, z1, dtype=np.float32) - half + 0.5)[:, None] - wz
        d = np.hypot(dx, dz)
        ang = np.arctan2(dz, dx)
        wob = np.sin(ang * 2.0 + idx * 1.9) * 1.9 + np.cos(ang * 3.0 - idx * 2.7) * 1.2
        r_eff = d + wob
        mh = 0.58 + 0.22 * math.sin(idx * 2.41)
        m = smoothstep(14.5, 4.8, r_eff) * mh * (1.0 - WATER[z0:z1, x0:x1])
        swale = np.exp(-0.5 * ((r_eff - 15.2) / 2.6) ** 2) * smoothstep(-0.1, 0.6, np.cos(ang - idx * 1.3)) * 0.36 * (1.0 - WATER[z0:z1, x0:x1])
        EXTRA_MOUND[z0:z1, x0:x1] = np.maximum(EXTRA_MOUND[z0:z1, x0:x1], m)
        EXTRA_DITCH[z0:z1, x0:x1] = np.maximum(EXTRA_DITCH[z0:z1, x0:x1], swale)
        EXTRA_CORE[z0:z1, x0:x1] = np.maximum(EXTRA_CORE[z0:z1, x0:x1], smoothstep(5.0, 2.8, d))

    # Mô đất nhỏ dưới gốc thốt nốt & cây già ven sân (+0.22..0.36 m, gộp bằng maximum)
    for idx, (wx, wz) in enumerate(tree_mounds):
        rad = 7.0
        x0 = max(0, int(math.floor(wx - rad + half)))
        x1 = min(n, int(math.ceil(wx + rad + half)) + 1)
        z0 = max(0, int(math.floor(wz - rad + half)))
        z1 = min(n, int(math.ceil(wz + rad + half)) + 1)
        if x0 >= x1 or z0 >= z1:
            continue
        dx = (np.arange(x0, x1, dtype=np.float32) - half + 0.5)[None, :] - wx
        dz = (np.arange(z0, z1, dtype=np.float32) - half + 0.5)[:, None] - wz
        d = np.hypot(dx, dz)
        ang = np.arctan2(dz, dx)
        r_eff = d + np.sin(ang * 3.0 + idx) * 0.65
        tm = smoothstep(5.2, 0.9, r_eff) * (0.22 + 0.12 * (idx % 3) * 0.5) * (1.0 - WATER[z0:z1, x0:x1])
        EXTRA_MOUND[z0:z1, x0:x1] = np.maximum(EXTRA_MOUND[z0:z1, x0:x1], tm)

    # Chùa Khmer Nam (nếu nằm ngoài sân) -> nâng gò chùa gồ ghề
    for cx_c, cz_c in chua_nam_list:
        rad = 48.0
        x0 = max(0, int(math.floor(cx_c - rad + half)))
        x1 = min(n, int(math.ceil(cx_c + rad + half)) + 1)
        z0 = max(0, int(math.floor(cz_c - rad + half)))
        z1 = min(n, int(math.ceil(cz_c + rad + half)) + 1)
        if x0 < x1 and z0 < z1:
            dx = (np.arange(x0, x1, dtype=np.float32) - half + 0.5)[None, :] - cx_c
            dz = (np.arange(z0, z1, dtype=np.float32) - half + 0.5)[:, None] - cz_c
            d = np.hypot(dx, dz)
            ang = np.arctan2(dz, dx)
            r_eff = d + np.sin(ang * 3.0) * 3.2
            cm = smoothstep(42.0, 18.0, r_eff) * 0.88 * (1.0 - WATER[z0:z1, x0:x1])
            EXTRA_MOUND[z0:z1, x0:x1] = np.maximum(EXTRA_MOUND[z0:z1, x0:x1], cm)
            EXTRA_CORE[z0:z1, x0:x1] = np.maximum(EXTRA_CORE[z0:z1, x0:x1], smoothstep(18.0, 14.0, d))

    print("Đang điêu khắc toàn bộ đê bao 4 mặt, mương thoát nước, nền nhà, gò chùa & vùng ven...")
    for r0 in range(0, n, B):
        sl = slice(r0, min(n, r0 + B))
        Zw = X1[sl][:, None]
        X = X1[None, :]
        h0 = H0[sl]
        w_mask = WATER[sl]
        b_mask = BUND_MASK[sl]
        # Đất khô/bán khô thực sự = mọi nơi KHÔNG phải lòng ruộng ngập hay lòng kênh sâu
        land_mask = (1.0 - w_mask) * smoothstep(-0.75, -0.25, h0)

        # Toạ độ cục bộ sân đua (u dọc sân ±75, v ngang sân ±30)
        u = X * ct + Zw * st
        v = -X * st + Zw * ct
        fu = np.abs(u) - 75.0
        fv = np.abs(v) - 30.0
        sd = np.hypot(np.maximum(fu, 0.0), np.maximum(fv, 0.0)) + np.minimum(np.maximum(fu, fv), 0.0)

        # Tuyệt đối bảo toàn lòng ruộng đua bùn (sd < -1.6)
        outside_track = smoothstep(-1.6, 1.4, sd)
        dist_c = np.hypot(X, Zw)
        region_fade = smoothstep(1480.0, 720.0, dist_c)

        # Nhiễu địa hình đa tần (tăng cường biên độ trung/vi mô để phá sạch bề mặt phẳng trên lưới 1 m!)
        n_hill = fbm(X / 62.0, Zw / 62.0, 3, 131) - 0.50       # gò đồi lớn ~60 m
        n_wave = fbm(X / 22.0, Zw / 22.0, 3, 211) - 0.50       # sóng đất đê/ruộng ~22 m
        n_lump = fbm(X / 9.2, Zw / 9.2, 3, 307) - 0.50         # ụ đất & hố nông ~9 m
        n_bump = fbm(X / 4.0, Zw / 4.0, 2, 409) - 0.50         # gồ ghề thô ~4 m
        n_clod = vnoise(X / 2.2, Zw / 2.2, 521) - 0.50         # mô đất sần sùi ~2.2 m
        n_micro = vnoise(X / 1.35, Zw / 1.35, 733) - 0.50      # hạt đất gồ nhỏ ngay chân ~1.35 m
        r_gully = ridged(X / 10.5 + n_lump * 0.45, Zw / 10.5 - n_lump * 0.45, 613)
        r_ridge = ridged(X / 16.0 - n_wave * 0.35, Zw / 16.0 + n_wave * 0.35, 829)

        dh = np.zeros_like(h0)

        # ---- 1) BỜ ĐÊ 4 MẶT (BẮC, NAM, TÂY, ĐÔNG) & KHU KHÁN GIẢ (sd in [0..56 m]) ----
        # Tăng mạnh biên độ trung & vi mô -> xóa sạch các dải phẳng 26-51% ở đê Tây, đê Đông, đê Nam & sau khán đài!
        dike_band = smoothstep(-0.4, 2.0, sd) * smoothstep(58.0, 34.0, sd)
        dh_dike = (
            n_wave * 1.48        # sóng cao thấp dọc sống đê
            + n_lump * 1.28      # mô đất gồ & vùng bị người/bò giẫm lún rõ rệt
            + n_bump * 0.92      # gồ ghề cận cảnh nổi bóng dưới nắng xiên
            + n_clod * 0.42      # u đất nhỏ liên tục phá mặt phẳng lưới 1m
            + n_micro * 0.16     # hạt đất thô sần
        )
        # Rãnh xói mưa chạy xiên từ sườn đê xuống chân đê (cả 4 mặt!)
        slope_zone = smoothstep(2.2, 7.5, sd) * smoothstep(46.0, 26.0, sd)
        gully_cut = -smoothstep(0.60, 0.90, r_gully) * 0.52 * slope_zone

        # Mương thoát nước uốn lượn bao quanh đê Nam, đê Bắc (cả sau khán đài!), đê Tây và bờ kênh Đông
        ditch_s_c = 44.0 + np.sin(u * 0.052) * 2.8 + n_wave * 4.8
        ditch_s = np.exp(-0.5 * ((v - ditch_s_c) / 3.4) ** 2) * smoothstep(86.0, 62.0, np.abs(u))
        berm_s = np.exp(-0.5 * ((v - (ditch_s_c + 5.4)) / 3.5) ** 2) * smoothstep(86.0, 62.0, np.abs(u)) * (0.56 + n_bump * 0.42)

        ditch_n_c = -45.5 + np.cos(u * 0.056) * 2.6 + n_wave * 4.2
        ditch_n = np.exp(-0.5 * ((v - ditch_n_c) / 3.2) ** 2) * smoothstep(82.0, 58.0, np.abs(u))
        berm_n = np.exp(-0.5 * ((v - (ditch_n_c - 5.0)) / 3.4) ** 2) * smoothstep(82.0, 58.0, np.abs(u)) * (0.48 + n_bump * 0.38)

        # Mương & gò chắn đê Tây (tránh cắt ngang giữa lối xe bò vào cổng chào |v| < 5.5)
        ditch_w_c = -90.5 + np.sin(v * 0.085) * 2.4 + n_wave * 3.8
        ditch_w = np.exp(-0.5 * ((u - ditch_w_c) / 3.2) ** 2) * smoothstep(38.0, 24.0, np.abs(v)) * smoothstep(4.5, 9.5, np.abs(v))
        berm_w = np.exp(-0.5 * ((u - (ditch_w_c - 5.2)) / 3.6) ** 2) * smoothstep(38.0, 24.0, np.abs(v)) * smoothstep(4.5, 9.5, np.abs(v)) * (0.52 + n_bump * 0.35)

        # Đường đất hằn 2 vệt bánh xe bò gập ghềnh rõ nét dẫn từ làng Tây vào cổng chào (-140..-74, v ~ 0)
        gate_road_center = np.sin(u * 0.065) * 1.9 + n_lump * 1.1
        dv_road = v - gate_road_center
        in_gate_road = smoothstep(-73.5, -78.0, u) * smoothstep(-142.0, -118.0, u)
        road_corridor = in_gate_road * smoothstep(5.4, 2.4, np.abs(dv_road))
        rut_left = np.exp(-0.5 * ((dv_road - 1.15) / 0.72) ** 2)
        rut_right = np.exp(-0.5 * ((dv_road + 1.15) / 0.72) ** 2)
        road_crown = np.exp(-0.5 * (dv_road / 0.85) ** 2) * 0.22
        road_shoulder = np.exp(-0.5 * ((np.abs(dv_road) - 3.6) / 1.35) ** 2) * 0.40
        gate_ruts = (-(rut_left + rut_right) * 0.42 + road_crown + road_shoulder + n_clod * 0.16) * in_gate_road

        # Đê Đông (u ~ 76..106) nổi sống đất gồ ghề rõ rệt ôm ven đồng Đông
        berm_e_c = 83.5 + np.cos(v * 0.08) * 2.4 + n_wave * 3.5
        berm_e = np.exp(-0.5 * ((u - berm_e_c) / 4.2) ** 2) * smoothstep(42.0, 26.0, np.abs(v)) * (0.48 + n_lump * 0.55 + n_bump * 0.35)
        ditch_e = np.exp(-0.5 * ((u - (berm_e_c + 6.5)) / 3.2) ** 2) * smoothstep(42.0, 26.0, np.abs(v)) * 0.44

        dh += (
            (dh_dike * (1.0 - road_corridor * 0.62) + gully_cut * (1.0 - road_corridor * 0.85)) * dike_band
            - ditch_s * 0.66 + berm_s
            - ditch_n * 0.58 + berm_n
            - ditch_w * 0.54 + berm_w
            + gate_ruts
            + berm_e - ditch_e
        ) * (1.0 - w_mask * 0.85)

        # ---- 2) GÒ CHÙA KHMER BẮC (-86, -68) — CHỈ PHẲNG TRONG LÕI SÂN GẠCH XOAY, NGOÀI TƯỜNG DỐC GỒ GHỀ! ----
        du_c = u - chua_bac_uv[0]
        dv_c = v - chua_bac_uv[1]
        d_chua = np.hypot(du_c, dv_c)
        # Xoay theo góc đặt chùa (PI * 0.42) để khớp đúng sân gạch 36x47.5 m (bán kính ~16x22 m)
        ang_chua = math.pi * 0.42
        cc_a, ss_a = math.cos(ang_chua), math.sin(ang_chua)
        cx_loc = du_c * cc_a + dv_c * ss_a
        cz_loc = -du_c * ss_a + dv_c * cc_a
        d_chua_box = np.maximum(np.abs(cx_loc) - 16.5, np.abs(cz_loc - 1.5) - 21.5)
        chua_mound = smoothstep(24.0 + n_lump * 7.5, -1.5, d_chua_box) * 0.92
        chua_skirt_rough = smoothstep(28.0, 10.0, d_chua_box) * smoothstep(-2.0, 4.0, d_chua_box) * (n_lump * 1.15 + n_bump * 0.78 + n_clod * 0.32)
        dh += (chua_mound + chua_skirt_rough) * (1.0 - w_mask)

        # ---- 3) ĐẤT NỀN 16 NGÔI NHÀ XÓM VEN SÂN — GỘP GÒ BẰNG MAXIMUM (KHÔNG CỘNG DỒN THÀNH CHÓP DỐC!) ----
        house_core_mask = EXTRA_CORE[sl].copy()
        xom_mound = np.zeros_like(h0)
        xom_yard_m = np.zeros_like(h0)
        xom_ditch = np.zeros_like(h0)
        xom_rut = np.zeros_like(h0)
        for idx, (xu, xv) in enumerate(xom_uv):
            du_h = u - xu
            dv_h = v - xv
            d_nha = np.hypot(du_h, dv_h)
            if not np.any(d_nha < 30.0):
                continue
            ang_h = np.arctan2(dv_h, du_h)
            wob_r = np.sin(ang_h * 2.0 + idx * 1.7) * 2.0 + np.cos(ang_h * 3.0 - idx * 2.3) * 1.3 + n_lump * 4.2
            r_eff = d_nha + wob_r
            mound_h = 0.78 + 0.24 * math.sin(idx * 2.13)
            mound = smoothstep(16.0, 4.8, r_eff) * mound_h
            xom_mound = np.maximum(xom_mound, mound)
            xom_yard_m = np.maximum(xom_yard_m, smoothstep(25.0, 8.5, d_nha))
            side_sign = 1.0 if (idx % 2 == 0) else -1.0
            ditch_h = np.exp(-0.5 * ((r_eff - 15.8) / 2.8) ** 2) * smoothstep(-0.2, 0.55, np.cos(ang_h - side_sign * 0.7)) * 0.48
            xom_ditch = np.maximum(xom_ditch, ditch_h)
            path_rut = np.exp(-0.5 * ((du_h - np.sin(dv_h * 0.35) * 1.2) / 1.55) ** 2) * smoothstep(3.2, 6.2, dv_h) * smoothstep(16.5, 9.5, dv_h) * 0.26
            xom_rut = np.maximum(xom_rut, path_rut)
            house_core_mask = np.maximum(house_core_mask, smoothstep(8.2, 5.2, d_nha))

        yard_rough = xom_yard_m * (n_lump * 0.88 + n_bump * 0.62 + n_clod * 0.28 + n_micro * 0.12)
        house_mound_keep = np.maximum(xom_mound, EXTRA_MOUND[sl]) * (1.0 - w_mask * 0.85)
        dh += house_mound_keep + (yard_rough - np.maximum(xom_ditch, EXTRA_DITCH[sl]) - xom_rut) * (1.0 - w_mask * 0.85)

        # ---- 4) VÙNG NGOÀI & ĐỒNG RUỘNG (sd > 22 m): ĐẤT KHÔ NHẤP NHÔ TOÀN DIỆN + BỜ RUỘNG/BỜ KÊNH NỔI KHỐI ----
        outer_field = smoothstep(20.0, 46.0, sd) * region_fade
        dh_outer = (
            n_hill * 4.20        # ±1.4 m gò đồi đất chân núi Bảy Núi nhấp nhô tự nhiên
            + n_wave * 1.85      # ±0.6 m sóng đất uốn lượn
            + n_lump * 1.22      # ụ đất gồ ghề trung bình
            + n_bump * 0.74      # gồ ghề tầm gần
            + n_clod * 0.30
            + (r_ridge - 0.5) * 0.65  # sống gờ đất thấp tự nhiên
        ) * land_mask * outer_field

        # Bờ ruộng thực sự dọc rìa các ô o_ruong & bờ đê dọc kênh (nhô cao gồ ghề +0.42..0.75 m ngay cả ở vùng trũng Đông!)
        bund_real = b_mask * (0.46 + 0.32 * (n_bump + 0.5) + n_clod * 0.22) * region_fade * (1.0 - w_mask * 0.75)
        # Bờ thửa phụ nhẹ trên đất khô bán ngập ngoài sân
        bund_u = smoothstep(0.90, 0.99, np.abs(np.cos((u + n_wave * 8.0) * 0.095)))
        bund_v = smoothstep(0.90, 0.99, np.abs(np.cos((v + n_wave * 8.0) * 0.115)))
        bund_dry = np.maximum(bund_u, bund_v) * (0.38 + 0.28 * (n_bump + 0.5)) * land_mask * outer_field
        dh += dh_outer + np.maximum(bund_real, bund_dry)

        # ---- 5) GIỮ ĐỆM ỔN ĐỊNH GỌN SÁT LÕI CỨNG (KHÁN ĐÀI, TRỤ CỔNG CHÀO, SÀN GẠCH CHÙA) ----
        # Thu gọn kd_pad chỉ đúng nền gỗ khán đài (|u|<18.5, v in [-38.0..-33.2]) -> toàn bộ vùng sau & hai bên vẫn gồ ghề!
        kd_pad = smoothstep(20.5, 17.5, np.abs(u)) * smoothstep(-39.2, -37.2, v) * smoothstep(-31.8, -33.4, v)
        # Thu gọn cg_pad chỉ đúng chân hai trụ cổng chào (-u in [76.5..80.8], |v| < 6.4)
        cg_pad = smoothstep(81.5, 79.5, -u) * smoothstep(75.5, 77.2, -u) * smoothstep(7.2, 5.0, np.abs(v))
        # Chỉ giảm chấn trong lòng tường gạch sân chùa (d_chua_box < -1.5)
        chua_core = smoothstep(1.5, -2.5, d_chua_box)

        # Giữ nguyên gò chùa & gò nền nhà đắp cao, chỉ làm phẳng nhiễu nhọn ngay bên trong lõi sàn nhà (r < 5.2m) để đất không đội xuyên hiên/cửa!
        keep_mounds = chua_mound * (1.0 - w_mask) + house_mound_keep
        dh_rough_only = dh - keep_mounds
        damp = np.maximum.reduce([kd_pad * 0.82, cg_pad * 0.72, chua_core * 0.82, house_core_mask * 0.92])
        dh_final = (dh_rough_only * (1.0 - damp) + keep_mounds) * outside_track

        # Giới hạn biên độ tự nhiên đất phù sa quanh sân (-0.95..+1.75 m) để sườn dốc thật tự nhiên (không bị vách nhọn > 1.0!)
        dh_lim = np.where(sd < 180.0, np.clip(dh_final, -0.95, 1.75), np.clip(dh_final, -1.65, 2.35))
        h_new = h0 + dh_lim

        # Bảo vệ mép đỉnh bờ đê sát sân (sd in [1.0..6.5]) luôn khô ráo >= 0.88 m (gồ ghề 0.88..1.85 m) để khán giả không bị trũng xuống nước!
        rim_safe = smoothstep(0.6, 2.0, sd) * smoothstep(8.5, 5.2, sd)
        fl_rim = 0.88 + n_lump * 0.22 + n_bump * 0.14
        h_new = np.where(rim_safe > 0.15, soft_lower(h_new, fl_rim * rim_safe + (1.0 - rim_safe) * 0.10, k=0.14), h_new)

        # Ép đáy mềm lồi lõm cho vùng đất khô quanh sân & vùng trũng ven sân (KHÔNG kẹt sàn phẳng 0.14m & không đào hố sâu quá mức!)
        fl_bumpy = np.where(h0 > 0.22, 0.08, h0 - 0.48) + n_lump * 0.24 + n_bump * 0.16 + n_clod * 0.09
        need_soft_floor = (sd > 2.2) & (w_mask < 0.25)
        h_new = np.where(need_soft_floor, soft_lower(h_new, fl_bumpy, k=0.18), h_new)

        H[sl] = h_new.astype(np.float32)

    H.astype("<f4").tofile(f_h)
    print("Đã ghi gan_height.r32 mới!")

    # ---- 6) PHỐI MÀU & VẬT LIỆU ĐẤT/ĐÁ/BÙN THEO ĐỘ DỐC & ĐỘ LỒI LÕM THỰC TẾ ----
    gy, gx = np.gradient(H)
    slope = np.hypot(gx, gy)
    pad_h = np.pad(H, 4, mode="edge")
    h_avg = (
        pad_h[:-8, 4:-4] + pad_h[8:, 4:-4] + pad_h[4:-4, :-8] + pad_h[4:-4, 8:]
        + pad_h[:-8, :-8] + pad_h[:-8, 8:] + pad_h[8:, :-8] + pad_h[8:, 8:]
    ) * 0.125
    curv = H - h_avg  # > 0 đỉnh gò/mô đất, < 0 lòng mương/hố trũng/rãnh xe bò

    CTRL = np.fromfile(f_c, dtype="<u4").reshape(n, n).copy()
    COL = np.array(Image.open(f_col).convert("RGBA"), dtype=np.uint8)

    base_id = (CTRL >> 27) & 0x1F
    over_id = (CTRL >> 22) & 0x1F
    blend_u8 = (CTRL >> 14) & 0xFF
    low_bits = CTRL & 0x3FFF
    is_hole = ((CTRL >> 2) & 0x1) != 0

    for r0 in range(0, n, B):
        sl = slice(r0, min(n, r0 + B))
        Zw = X1[sl][:, None]
        X = X1[None, :]
        u = X * ct + Zw * st
        v = -X * st + Zw * ct
        fu = np.abs(u) - 75.0
        fv = np.abs(v) - 30.0
        sd = np.hypot(np.maximum(fu, 0.0), np.maximum(fv, 0.0)) + np.minimum(np.maximum(fu, fv), 0.0)

        h = H[sl]
        slp = slope[sl]
        cv = curv[sl]
        hole = is_hole[sl]
        w_m = WATER[sl]
        in_mod = (sd >= -0.4) & (np.hypot(X, Zw) < 1050.0) & (~hole) & (w_m < 0.45)
        if not np.any(in_mod):
            continue

        b_id = base_id[sl]
        o_id = over_id[sl]
        bl = blend_u8[sl].astype(np.float32) / 255.0
        cr = COL[sl, :, 0].astype(np.float32) / 255.0
        cg = COL[sl, :, 1].astype(np.float32) / 255.0
        cb = COL[sl, :, 2].astype(np.float32) / 255.0
        ca = COL[sl, :, 3].astype(np.float32) / 255.0

        # Sườn dốc gồ ghề: lộ đất sét/đất phù sa khô (ID 1/6) và đá granite phong hoá (ID 3) ở vách dốc
        steep_dirt = in_mod & (slp > 0.16)
        steep_rock = in_mod & (slp > 0.36)
        # Hố trũng, lòng mương, rãnh bánh xe bò (cv < -0.07): tối ẩm bùn/đất sét tối
        cavity_wet = in_mod & (cv < -0.07)
        # Vệt bánh xe bò lối vào Cổng Tây (-140..-74, v ~ sin(u*0.065)*1.9): sơn rõ 2 vệt bùn/đất mòn chạy thẳng qua cổng!
        n_lump_c = fbm(X / 9.2, Zw / 9.2, 3, 307) - 0.50
        dv_rc = v - (np.sin(u * 0.065) * 1.9 + n_lump_c * 1.1)
        in_r_c = (u < -74.0) & (u > -140.0)
        rut_paint = in_mod & in_r_c & ((np.abs(dv_rc - 1.15) < 0.85) | (np.abs(dv_rc + 1.15) < 0.85))
        # Đỉnh ụ đất, gờ đê, bờ ruộng nổi (cv > +0.07): đất khô bạc nắng nhẹ nổi khối 3D
        crest_dry = in_mod & (cv > 0.07)

        b_id = np.where(rut_paint, 0, np.where(steep_rock, 3, np.where(steep_dirt, 1, b_id)))
        o_id = np.where(rut_paint, 6, np.where(steep_rock, 1, np.where(steep_dirt, 6, o_id)))
        bl = np.where(rut_paint, 0.52, np.where(steep_rock, 0.40, np.where(steep_dirt, np.clip(0.30 + slp * 1.15, 0.28, 0.76), bl)))

        o_id = np.where(cavity_wet & (~steep_rock) & (~rut_paint), 6, o_id)
        bl = np.where(cavity_wet & (~steep_rock) & (~rut_paint), np.maximum(bl, np.clip(-cv * 2.6, 0.28, 0.82)), bl)

        # Tăng tương phản nổi khối AO theo độ lồi lõm & độ dốc (hố tối ~30%, đỉnh gò sáng khô ~+10%, vệt bánh xe tối ẩm)
        shade = np.clip(1.0 + cv * 1.05 - smoothstep(0.14, 0.45, slp) * 0.16, 0.64, 1.12)
        shade = np.where(rut_paint, np.minimum(shade, 0.72), shade)
        cr = np.where(in_mod, np.clip(cr * shade, 0.0, 1.0), cr)
        cg = np.where(in_mod, np.clip(cg * shade, 0.0, 1.0), cg)
        cb = np.where(in_mod, np.clip(cb * shade, 0.0, 1.0), cb)
        ca = np.where(cavity_wet, np.clip(ca - 0.12, 0.42, 0.72), np.where(crest_dry, np.clip(ca + 0.06, 0.56, 0.76), ca))

        bl_u8 = np.clip(np.round(bl * 255.0), 0, 255).astype(np.uint32)
        CTRL[sl] = (b_id.astype(np.uint32) << 27) | (o_id.astype(np.uint32) << 22) | (bl_u8 << 14) | low_bits[sl]
        COL[sl, :, 0] = np.clip(np.round(cr * 255.0), 0, 255).astype(np.uint8)
        COL[sl, :, 1] = np.clip(np.round(cg * 255.0), 0, 255).astype(np.uint8)
        COL[sl, :, 2] = np.clip(np.round(cb * 255.0), 0, 255).astype(np.uint8)
        COL[sl, :, 3] = np.clip(np.round(ca * 255.0), 0, 255).astype(np.uint8)

    CTRL.astype("<u4").tofile(f_c)
    Image.fromarray(COL, "RGBA").save(f_col)

    # Báo cáo kiểm định độ gồ ghề sau điêu khắc
    c = H[half - 150 : half + 150, half - 150 : half + 150]
    s = slope[half - 150 : half + 150, half - 150 : half + 150]
    print(f"OK! Vùng 300x300m quanh sân: h min={c.min():.2f}m, p10={np.percentile(c,10):.2f}m, med={np.median(c):.2f}m, p90={np.percentile(c,90):.2f}m, max={c.max():.2f}m")
    print(f"OK! Độ dốc trung bình={s.mean():.3f}, p90={np.percentile(s,90):.3f}, max={s.max():.3f}")
    for lbl, uu, vv in [
        ("center", 0, 0), ("dikeN_0", 0, -32), ("dikeN_35", 35, -32),
        ("dikeS_0", 0, 32), ("dikeS_30", 30, 32), ("ditchS", 20, 44),
        ("dikeW", -80, 12), ("gateRoad", -96, 0), ("dikeE", 83, 0),
        ("houseNE", 41, -56), ("houseYard", 41, -49), ("pagoda", -86, -68),
    ]:
        wx = uu * ct - vv * st
        wz = uu * st + vv * ct
        ix = int(round(wx + half))
        iz = int(round(wz + half))
        print(f"  {lbl:10s} uv=({uu:4d},{vv:4d}) -> h0={H0[iz,ix]:.2f}m -> h_new={H[iz,ix]:.2f}m (slope={slope[iz,ix]:.2f})")


if __name__ == "__main__":
    main()
