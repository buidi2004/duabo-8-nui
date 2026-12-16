#!/usr/bin/env python3
"""Vẽ các bộ texture PBR (Albedo + Normal OpenGL) chân thật cho bản đồ Bảy Núi:
- Lá quạt thốt nốt (xanh | khô) + normal nếp gấp hình quạt
- Vỏ thân thốt nốt có ngấn vòng đặc trưng + normal
- Thẻ lúa An Giang (lá dày + bông lúa hạt tự nhiên) + normal
- Tán cây nhiệt đới (dùng cho cây nền & hàng cây xa) + normal dạng khối cầu
- Ngói vảy cá chùa Khmer + normal
- Tre nứa hàng rào sân đua + normal
Chạy: python3 tools/map/ve_texture_bo_sung.py
"""
import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_CAY = os.path.join(ROOT, "game", "assets", "map", "cay", "thu_tuc")
OUT_KT = os.path.join(ROOT, "game", "assets", "map", "kien_truc")

IMP_RGB = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=false
compress/normal_map=0
mipmaps/generate=true
detect_3d/compress_to=0
process/fix_alpha_border={fab}
"""

IMP_NOR = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality=true
compress/normal_map=1
mipmaps/generate=true
detect_3d/compress_to=0
"""


def luu(img, path, is_normal=False, alpha_border=False):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    tpl = IMP_NOR if is_normal else IMP_RGB.format(fab=str(alpha_border).lower())
    with open(path + ".import", "w") as f:
        f.write(tpl)


def dilate_rgba(img, radius=10):
    """Đẩy màu RGB ra vùng trong suốt để mipmap alpha-cutout không bị viền đen."""
    a = np.asarray(img, dtype=np.float32)
    al = a[..., 3:4] / 255.0
    cur = a.copy()
    for r in (2, 6, radius):
        bl = np.asarray(Image.fromarray(cur.astype(np.uint8), "RGBA").filter(ImageFilter.GaussianBlur(r)), np.float32)
        w = np.maximum(bl[..., 3:4] / 255.0, 1e-4)
        fill = np.clip(bl[..., :3] / w, 0, 255)
        cur[..., :3] = np.where(cur[..., 3:4] > 12, cur[..., :3], fill)
        cur[..., 3:4] = np.maximum(cur[..., 3:4], bl[..., 3:4])
    out = np.dstack([a[..., :3] * al + cur[..., :3] * (1 - al), a[..., 3:4]])
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


def height_to_normal(h, strength=4.0, wrap=True):
    """Chuyển bản đồ chiều cao [0..1] sang normal map OpenGL (+X phải, +Y lên trên)."""
    if wrap:
        gx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5 * strength
        gy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5 * strength
    else:
        gy, gx = np.gradient(h)
        gx *= strength
        gy *= strength
    # Trong OpenGL normal map: R = -dh/dx, G = +dh/dy (vì trục y ảnh hướng xuống), B = 1
    nx, ny, nz = -gx, gy, np.ones_like(gx)
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.dstack([(nx * inv * 0.5 + 0.5), (ny * inv * 0.5 + 0.5), (nz * inv * 0.5 + 0.5)])
    return Image.fromarray(np.clip(rgb * 255, 0, 255).astype(np.uint8), "RGB")


def fbm2(H, W, base_freq, octaves=4, seed=1):
    rng = np.random.default_rng(seed)
    acc = np.zeros((H, W), np.float32)
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        fh = max(2, int(base_freq * (2 ** o)))
        fw = max(2, int(base_freq * (W / H) * (2 ** o)))
        g = rng.random((fh, fw), dtype=np.float32)
        up = np.asarray(Image.fromarray((g * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC), np.float32) / 255.0
        acc += up * amp
        tot += amp
        amp *= 0.5
    return acc / tot


# ============================================================ 1. LÁ QUẠT THỐT NỐT
def ve_la_thot_not(S=1024):
    """Vẽ toán học lá quạt Borassus flabellifer mượt, không răng cưa bậc thang + normal nếp gấp."""
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    cx, cy = S * 0.5, S * 0.94
    dx = (xx - cx) / (S * 0.48)
    dy = (cy - yy) / (S * 0.90)  # hướng lên trên
    r = np.hypot(dx, dy)
    ang = np.arctan2(dx, dy)     # 0 là thẳng đứng lên trên, [-pi, pi]

    span = math.radians(212)     # xòe rộng ~212°
    n_seg = 44                   # 44 thùy quạt rõ nét
    # Đường biên ngoài hình quạt tự nhiên (hơi oval, ngọn mềm)
    ang_norm = ang / (span * 0.5)
    in_span = np.abs(ang_norm) <= 1.0
    # Dao động nhẹ chiều dài từng thùy
    seg_f = (ang / span + 0.5) * n_seg
    seg_i = np.floor(seg_f).astype(np.int32)
    seg_t = seg_f - seg_i        # [0..1] trong từng thùy
    rng = np.random.default_rng(42)
    seg_len = rng.uniform(0.91, 1.02, n_seg + 4)[np.clip(seg_i, 0, n_seg + 3)]
    seg_hue = rng.uniform(-0.08, 0.08, n_seg + 4)[np.clip(seg_i, 0, n_seg + 3)]

    r_outer = (0.76 + 0.24 * np.cos(np.clip(ang_norm, -1, 1) * math.pi * 0.48)) * seg_len
    # Nếp gấp chữ V (costapalmate pleat): giữa thùy (seg_t = 0.5) là sống gân, biên (0/1) là khe xẻ
    d_mid = np.abs(seg_t - 0.5) * 2.0  # 0 ở giữa thùy, 1 ở khe
    # Độ rộng thùy thuôn nhọn dần từ r_split (~0.48 * r_outer) đến r_outer
    r_split = 0.46 * r_outer
    t_tip = np.clip((r - r_split) / np.maximum(r_outer - r_split, 1e-4), 0.0, 1.0)
    # Đường xẻ hình chữ V mượt, thùy nhọn dần ở chóp
    half_width = np.where(r < r_split, 1.02, (1.0 - t_tip ** 1.15) * 0.92)
    # Mặt nạ trong cuống
    in_leaf = in_span & (r > 0.05) & (r < r_outer) & (d_mid < half_width)
    # Cuống ngắn dưới đáy
    in_petiole = (np.abs(dx) < 0.055 * (1.0 + np.clip(-dy, 0, 0.15) * 3.0)) & (dy > -0.07) & (dy < 0.10)
    mask = in_leaf | in_petiole

    # Chiều cao nếp gấp quạt (cho normal map ánh sáng cực đẹp!)
    pleat = (1.0 - d_mid) * (0.4 + 0.6 * np.sin(np.clip(r / np.maximum(r_outer, 1e-4), 0, 1) * math.pi))
    vein = np.exp(-((d_mid * 9.0) ** 2)) * 0.25  # sống gân giữa thùy
    tex_noise = fbm2(S, S, 12, 4, seed=11)
    hmap = np.where(in_leaf, pleat * 0.75 + vein + tex_noise * 0.08, 0.0)
    hmap = np.where(in_petiole, 0.65, hmap)

    # Làm mềm viền nhẹ anti-alias
    alpha = np.where(mask, 255.0, 0.0)
    alpha_img = Image.fromarray(alpha.astype(np.uint8), "L").filter(ImageFilter.GaussianBlur(0.8))
    alpha_arr = np.asarray(alpha_img, np.float32)

    # ---- Bản lá xanh tươi ----
    rt = np.clip(r / np.maximum(r_outer, 1e-4), 0, 1)
    # Gốc lá xanh sẫm hơn, ngọn vàng xanh nhạt hơn do nắng An Giang, nếp gấp tạo sắc độ tự nhiên
    shade = 0.80 + 0.22 * (1.0 - d_mid) + (tex_noise - 0.5) * 0.14
    dry_tip = np.clip((rt - 0.84) / 0.16, 0.0, 1.0) ** 1.5
    gr_r = (58 + 38 * rt + 55 * dry_tip + 18 * seg_hue) * shade
    gr_g = (96 + 32 * rt + 10 * dry_tip + 22 * seg_hue) * shade
    gr_b = (42 + 12 * rt - 6 * dry_tip + 10 * seg_hue) * shade
    # Sống gân sáng hơn một chút
    gr_r += vein * 34; gr_g += vein * 42; gr_b += vein * 14
    # Cuống xanh vàng nâu
    gr_r = np.where(in_petiole & ~in_leaf, 118, gr_r)
    gr_g = np.where(in_petiole & ~in_leaf, 110, gr_g)
    gr_b = np.where(in_petiole & ~in_leaf, 62, gr_b)
    im_xanh = Image.fromarray(np.dstack([
        np.clip(gr_r, 0, 255), np.clip(gr_g, 0, 255), np.clip(gr_b, 0, 255), alpha_arr
    ]).astype(np.uint8), "RGBA")

    # ---- Bản lá khô rủ dưới tán ----
    dr_r = (132 + 28 * rt + 22 * seg_hue) * shade
    dr_g = (102 + 22 * rt + 18 * seg_hue) * shade
    dr_b = (62 + 14 * rt + 10 * seg_hue) * shade
    im_kho = Image.fromarray(np.dstack([
        np.clip(dr_r, 0, 255), np.clip(dr_g, 0, 255), np.clip(dr_b, 0, 255), alpha_arr
    ]).astype(np.uint8), "RGBA")

    atlas = Image.new("RGBA", (S * 2, S))
    atlas.paste(im_xanh, (0, 0))
    atlas.paste(im_kho, (S, 0))
    atlas = dilate_rgba(atlas, 10)
    luu(atlas, os.path.join(OUT_CAY, "la_thot_not.png"), is_normal=False, alpha_border=True)

    nor_one = height_to_normal(hmap, strength=7.5, wrap=False)
    nor_atlas = Image.new("RGB", (S * 2, S))
    nor_atlas.paste(nor_one, (0, 0))
    nor_atlas.paste(nor_one, (S, 0))
    luu(nor_atlas, os.path.join(OUT_CAY, "la_thot_not_nor.png"), is_normal=True)
    print("Đã vẽ lá thốt nốt + normal (2048x1024)")


# ============================================================ 2. VỎ THÂN THỐT NỐT
def ve_vo_thot_not(S=512):
    """Vỏ thân cây thốt nốt: các vòng sẹo lá ngang tối màu + nứt dọc xám nâu."""
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / S
    n_warp = fbm2(S, S, 6, 4, seed=21)
    n_fine = fbm2(S, S, 24, 4, seed=22)
    n_crack = fbm2(S, S, 16, 4, seed=23)
    # 18 vòng sẹo lá ngang lặp liền mạch theo trục Y
    phase = (yy * 18.0 + (n_warp - 0.5) * 0.45) * 2.0 * math.pi
    ring = 0.5 + 0.5 * np.sin(phase)
    scar = np.power(ring, 2.2)  # rãnh sẹo lá ngang sắc hơn
    # Nứt dọc nhỏ (kéo dài theo Y)
    vert = np.asarray(Image.fromarray((fbm2(S // 4, S, 12, 3, seed=24) * 255).astype(np.uint8)).resize((S, S), Image.BILINEAR), np.float32) / 255.0
    h = np.clip(0.55 * scar + 0.25 * vert + 0.20 * n_fine, 0, 1)

    # Màu thân thốt nốt: gốc xám nâu đậm, rãnh đen nâu, mảng rêu/địa y nhẹ
    lichen = np.clip((n_crack - 0.66) * 4.0, 0, 1) * 0.35
    r = (62 + 52 * scar + 22 * (n_fine - 0.5)) * (1 - lichen) + 122 * lichen
    g = (56 + 46 * scar + 20 * (n_fine - 0.5)) * (1 - lichen) + 126 * lichen
    b = (48 + 38 * scar + 16 * (n_fine - 0.5)) * (1 - lichen) + 96 * lichen
    alb = Image.fromarray(np.dstack([np.clip(r, 0, 255), np.clip(g, 0, 255), np.clip(b, 0, 255)]).astype(np.uint8), "RGB")
    nor = height_to_normal(h, strength=8.0, wrap=True)
    luu(alb, os.path.join(OUT_CAY, "vo_thot_not.png"))
    luu(nor, os.path.join(OUT_CAY, "vo_thot_not_nor.png"), is_normal=True)
    print("Đã vẽ vỏ thân thốt nốt + normal (512x512)")


# ============================================================ 3. THẺ LÚA AN GIANG
def ve_the_lua(S=1024):
    """Khóm lúa nước dày, lá mảnh cong tự nhiên + bông lúa chín vừa có hạt chồng khít."""
    rng = np.random.default_rng(99)
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    hm = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(im)
    dh = ImageDraw.Draw(hm)

    # 130 lá lúa nhiều lớp (từ sẫm phía sau đến sáng phía trước)
    for k in range(130):
        layer = k / 130.0
        x0 = S * rng.uniform(0.06, 0.94)
        h = S * rng.uniform(0.50, 0.94)
        lean = rng.uniform(-0.34, 0.34) * S
        droop = rng.uniform(0.0, 0.14) * S
        w0 = rng.uniform(6.0, 13.0)
        bright = 0.65 + 0.50 * layer + rng.uniform(-0.08, 0.08)
        base = np.array([36, 72, 20]) * bright
        tip = np.array([105, 148, 38]) * bright
        pts_l, pts_r = [], []
        n = 16
        for j in range(n + 1):
            t = j / n
            x = x0 + lean * (t ** 1.65)
            y = S - h * t + droop * (t ** 3.2)
            w = w0 * ((1.0 - t) ** 0.72) + 0.8
            pts_l.append((x - w * 0.5, y))
            pts_r.append((x + w * 0.5, y))
        hv = int(70 + 150 * layer)
        for j in range(n):
            t = j / n
            c = tuple(int(np.clip(v, 0, 255)) for v in (base * (1 - t) + tip * t)) + (255,)
            poly = [pts_l[j], pts_l[j + 1], pts_r[j + 1], pts_r[j]]
            d.polygon(poly, fill=c)
            dh.polygon(poly, fill=hv)

    # 11 bông lúa rủ tự nhiên (có cuống mảnh nối từ gốc + chùm hạt lúa nhỏ thuôn nhọn)
    for k in range(11):
        x_base = S * rng.uniform(0.18, 0.82)
        h_stem = S * rng.uniform(0.68, 0.86)
        dirx = rng.choice([-1.0, 1.0])
        lean = dirx * S * rng.uniform(0.06, 0.16)
        # Thân cuống bông
        stem_pts = []
        for j in range(12):
            t = j / 11.0
            sx = x_base + lean * (t ** 1.6)
            sy = S - h_stem * t
            stem_pts.append((sx, sy))
        d.line(stem_pts, fill=(92, 126, 40, 255), width=4)
        dh.line(stem_pts, fill=190, width=4)
        # Bông rủ từ đỉnh cuống
        px0, py0 = stem_pts[-1]
        pan_len = S * rng.uniform(0.15, 0.22)
        for j in range(28):
            t = j / 27.0
            px = px0 + dirx * t * pan_len * 0.85
            py = py0 - pan_len * 0.12 * math.sin(t * math.pi) + (t ** 1.9) * pan_len * 0.95
            # Vẽ 2-3 hạt lúa hình thoi nhỏ ôm sát nhánh bông
            for sub in range(2):
                ox = rng.uniform(-5, 5)
                oy = rng.uniform(-3, 5)
                gx, gy = px + ox, py + oy
                gw, gh = rng.uniform(3.2, 4.5), rng.uniform(6.0, 8.2)
                c = (int(182 + 32 * t + rng.uniform(-10, 10)),
                     int(166 + 24 * t + rng.uniform(-10, 10)),
                     int(62 + 12 * t), 255)
                d.ellipse([gx - gw, gy - gh, gx + gw, gy + gh], fill=c)
                dh.ellipse([gx - gw, gy - gh, gx + gw, gy + gh], fill=230)

    im_small = dilate_rgba(im.resize((512, 512), Image.LANCZOS), 8)
    h_arr = np.asarray(hm.resize((512, 512), Image.LANCZOS), np.float32) / 255.0
    nor = height_to_normal(h_arr, strength=4.5, wrap=False)
    luu(im_small, os.path.join(OUT_CAY, "the_lua.png"), alpha_border=True)
    luu(nor, os.path.join(OUT_CAY, "the_lua_nor.png"), is_normal=True)
    print("Đã vẽ thẻ lúa + normal (512x512)")


# ============================================================ 4. TÁN CÂY NHIỆT ĐỚI (cho cây xa & bụi cây)
def ve_tan_cay(S=512):
    """Tán lá rậm dạng cụm tròn tự nhiên (xoài/me/bồ đề/tre xa) + normal dạng khối cầu lồi."""
    rng = np.random.default_rng(303)
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # 5 cụm tán chính (dưới tối hơn, trên sáng nắng)
    lobes = [(0.50, 0.44, 0.28), (0.30, 0.56, 0.22), (0.70, 0.54, 0.23),
             (0.38, 0.34, 0.20), (0.63, 0.36, 0.21), (0.50, 0.65, 0.22)]
    for lx, ly, lr in lobes:
        for _ in range(180):
            ang = rng.uniform(0, 2 * math.pi)
            rad = math.sqrt(rng.random()) * lr * S
            x = lx * S + math.cos(ang) * rad
            y = ly * S + math.sin(ang) * rad
            rx = rng.uniform(8, 22)
            ry = rng.uniform(5, 14)
            # Đỉnh tán sáng, đáy tán tối (AO giả lập)
            v_shade = 0.58 + 0.55 * (1.0 - y / S) + rng.uniform(-0.10, 0.12)
            c = (int(np.clip(54 * v_shade, 18, 175)),
                 int(np.clip(92 * v_shade, 32, 210)),
                 int(np.clip(36 * v_shade, 12, 130)), 255)
            d.ellipse([x - rx, y - ry, x + rx, y + ry], fill=c)

    # Normal dạng bán cầu + nhiễu lá để nhận ánh sáng mặt trời 3D thật
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / S
    dx = (xx - 0.5) * 2.0
    dy = (0.5 - yy) * 2.0  # +Y lên trên
    r2 = np.clip(dx * dx + dy * dy, 0.0, 0.96)
    nz = np.sqrt(1.0 - r2)
    nf = fbm2(S, S, 18, 3, seed=304) - 0.5
    nf2 = fbm2(S, S, 18, 3, seed=305) - 0.5
    nx = dx * 0.7 + nf * 0.55
    ny = dy * 0.7 + nf2 * 0.55
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-6)
    nor = Image.fromarray(np.clip(np.dstack([
        nx * inv * 0.5 + 0.5, ny * inv * 0.5 + 0.5, nz * inv * 0.5 + 0.5
    ]) * 255, 0, 255).astype(np.uint8), "RGB")

    im = dilate_rgba(im, 8)
    luu(im, os.path.join(OUT_CAY, "tan_cay_xa.png"), alpha_border=True)
    luu(nor, os.path.join(OUT_CAY, "tan_cay_xa_nor.png"), is_normal=True)
    print("Đã vẽ tán cây nhiệt đới + normal (512x512)")


# ============================================================ 5. NGÓI VẢY CÁ CHÙA KHMER
def ve_ngoi_khmer(S=512):
    """Ngói mũi hài / vảy cá cam đất nung đậm đặc trưng chùa Khmer Nam Bộ."""
    cols, rows = 12, 16
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
    u = xx / S * cols
    v = yy / S * rows
    ri = np.floor(v)
    u_shift = u + (ri % 2) * 0.5
    ci = np.floor(u_shift)
    fu = u_shift - ci         # [0..1]
    fv = v - ri               # [0..1]

    # Ngói hình mũi nhọn (chóp dưới của viên ngói hàng trên)
    # Viên ngói bo nhọn ở fv > 0.55
    edge = 0.55 + 0.42 * (1.0 - np.abs(fu - 0.5) * 2.0)
    upper = fv < edge
    # Màu từng viên hơi lệch nhẹ (đất nung + rêu mốc nhẹ)
    h_tile = ((ci * 37 + ri * 91) % 100) / 100.0
    n_wear = fbm2(S, S, 10, 4, seed=501)
    # Bậc độ cao của lớp ngói chồng
    tile_h = np.where(upper, 0.55 + 0.40 * (fv / np.maximum(edge, 0.1)), 0.25 + 0.25 * fv)
    seam = np.exp(-((fv - edge) * 26.0) ** 2)
    tile_h = np.clip(tile_h - seam * 0.35 + (n_wear - 0.5) * 0.08, 0, 1)

    shade = (0.82 + 0.22 * h_tile) * (0.85 + 0.25 * n_wear) * (1.0 - seam * 0.42)
    r = 192 * shade
    g = 86 * shade
    b = 34 * shade
    alb = Image.fromarray(np.dstack([np.clip(r, 0, 255), np.clip(g, 0, 255), np.clip(b, 0, 255)]).astype(np.uint8), "RGB")
    nor = height_to_normal(tile_h, strength=6.5, wrap=True)
    luu(alb, os.path.join(OUT_KT, "ngoi_khmer.png"))
    luu(nor, os.path.join(OUT_KT, "ngoi_khmer_nor.png"), is_normal=True)
    print("Đã vẽ ngói chùa Khmer + normal (512x512)")


# ============================================================ 6. TRE NỨA HÀNG RÀO
def ve_tre(S=512):
    """Vỏ tre vàng xanh hơi cũ có mắt đốt (cho hàng rào sân đua)."""
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / S
    n_fiber = np.asarray(Image.fromarray((fbm2(S // 8, S, 16, 3, seed=601) * 255).astype(np.uint8)).resize((S, S), Image.BILINEAR), np.float32) / 255.0
    n_spot = fbm2(S, S, 10, 4, seed=602)
    # 4 đốt tre theo trục Y
    node_d = np.abs(((yy * 4.0) % 1.0) - 0.5)
    node_ring = np.exp(-((node_d / 0.028) ** 2))
    h = np.clip(0.5 + 0.38 * node_ring + 0.14 * (n_fiber - 0.5), 0, 1)

    # Màu tre vàng ô-liu phơi nắng, đốt sẫm hơn
    r = (146 + 24 * (n_fiber - 0.5) + 18 * (n_spot - 0.5)) * (1.0 - 0.28 * node_ring)
    g = (134 + 20 * (n_fiber - 0.5) + 14 * (n_spot - 0.5)) * (1.0 - 0.30 * node_ring)
    b = (74 + 14 * (n_fiber - 0.5) + 10 * (n_spot - 0.5)) * (1.0 - 0.32 * node_ring)
    alb = Image.fromarray(np.dstack([np.clip(r, 0, 255), np.clip(g, 0, 255), np.clip(b, 0, 255)]).astype(np.uint8), "RGB")
    nor = height_to_normal(h, strength=5.0, wrap=True)
    luu(alb, os.path.join(OUT_KT, "tre_hang_rao.png"))
    luu(nor, os.path.join(OUT_KT, "tre_hang_rao_nor.png"), is_normal=True)
    print("Đã vẽ tre hàng rào + normal (512x512)")


if __name__ == "__main__":
    ve_la_thot_not()
    ve_vo_thot_not()
    ve_the_lua()
    ve_tan_cay()
    ve_ngoi_khmer()
    ve_tre()
