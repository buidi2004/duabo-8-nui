#!/usr/bin/env python3
"""Chuẩn bị texture cho Godot/Terrain3D:
1. Đóng gói texture PBR Poly Haven theo chuẩn Terrain3D:
   albedo_height (RGB = albedo, A = height), normal_rough (RGB = normal OpenGL, A = roughness).
2. Dò hướng + màu mặt trời trong từng HDRI (đọc .hdr RGBE) -> troi_mat_troi.json.
3. Vẽ thủ tục texture cây: lá thốt nốt (atlas xanh | khô), thẻ lúa (rice card).
Chạy: python3 tools/map/dong_goi_texture.py
"""
import json, math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = os.path.join(ROOT, "art_source", "map", "polyhaven")
G = os.path.join(ROOT, "game", "assets", "map")
LOPS = ["bun_uot", "dat_bo", "co", "da_granite", "dat_rung", "dat_do", "bun_kho"]  # id 0..6

IMPORT_TEX = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=2
compress/high_quality={hq}
compress/normal_map=2
mipmaps/generate={mip}
detect_3d/compress_to=0
process/fix_alpha_border={fab}
"""


def viet_import(path, hq=False, mip=True, fab=False):
    with open(path + ".import", "w") as f:
        f.write(IMPORT_TEX.format(hq=str(hq).lower(), mip=str(mip).lower(), fab=str(fab).lower()))


def doc8(p):
    im = Image.open(p)
    if im.mode in ("I", "I;16"):
        a = np.asarray(im, dtype=np.float32)
        a = (a - a.min()) / max(1.0, a.max() - a.min())
        return (a * 255).astype(np.uint8)
    return np.asarray(im.convert("L"))


def dong_goi_terrain():
    out = os.path.join(G, "dia_hinh", "tex")
    os.makedirs(out, exist_ok=True)
    for i, lop in enumerate(LOPS):
        d = os.path.join(SRC, "tex", lop)
        alb = np.asarray(Image.open(os.path.join(d, "diff.jpg")).convert("RGB"))
        h = doc8(os.path.join(d, "disp.png"))
        nor = np.asarray(Image.open(os.path.join(d, "nor_gl.png")).convert("RGB"))
        r = doc8(os.path.join(d, "rough.jpg"))
        a = np.dstack([alb, h])
        n = np.dstack([nor, r])
        pa = os.path.join(out, f"{i}_{lop}_albedo_height.png")
        pn = os.path.join(out, f"{i}_{lop}_normal_rough.png")
        Image.fromarray(a, "RGBA").save(pa, optimize=False, compress_level=6)
        Image.fromarray(n, "RGBA").save(pn, optimize=False, compress_level=6)
        viet_import(pa)
        viet_import(pn)
        print("Terrain3D tex", i, lop)


# ---------------------------------------------------------------- HDRI
def doc_hdr(path):
    data = open(path, "rb").read()
    pos = 0
    while True:
        end = data.index(b"\n", pos)
        line = data[pos:end]
        pos = end + 1
        if line.strip() == b"":
            break
    end = data.index(b"\n", pos)
    parts = data[pos:end].split()
    pos = end + 1
    H, W = int(parts[1]), int(parts[3])
    img = np.zeros((H, W, 4), np.uint8)
    buf = np.frombuffer(data, np.uint8)
    for y in range(H):
        if buf[pos] == 2 and buf[pos + 1] == 2:
            pos += 4
            for c in range(4):
                x = 0
                row = img[y, :, c]
                while x < W:
                    n = int(buf[pos]); pos += 1
                    if n > 128:
                        n -= 128
                        row[x:x + n] = buf[pos]; pos += 1
                    else:
                        row[x:x + n] = buf[pos:pos + n]; pos += n
                    x += n
        else:
            img[y] = buf[pos:pos + W * 4].reshape(W, 4); pos += W * 4
    e = img[..., 3].astype(np.int32)
    f = np.where(e > 0, np.ldexp(1.0, e - 136), 0.0).astype(np.float32)
    return img[..., :3].astype(np.float32) * f[..., None]


def phan_tich_troi():
    res = {}
    for moc in ["sang", "trua", "chieu", "u_am"]:
        rgb = doc_hdr(os.path.join(SRC, "hdri_1k", f"{moc}.hdr"))
        H, W, _ = rgb.shape
        lum = rgb @ np.array([0.2126, 0.7152, 0.0722], np.float32)
        top = lum[: H // 2]
        thr = np.percentile(top, 99.97)
        m = top >= thr
        ys, xs = np.nonzero(m)
        wgt = top[m]
        # trung bình hướng (tránh lỗi quấn u)
        u = (xs + 0.5) / W
        v = (ys + 0.5) / H
        phi = u * 2 * math.pi
        cx, sx = np.sum(np.cos(phi) * wgt), np.sum(np.sin(phi) * wgt)
        u_sun = (math.atan2(sx, cx) / (2 * math.pi)) % 1.0
        v_sun = float(np.sum(v * wgt) / np.sum(wgt))
        sun_rgb = (rgb[: H // 2][m] * wgt[:, None]).sum(0) / wgt.sum()
        # năng lượng mặt trời ~ tổng lum vùng sáng so với tổng bầu trời
        sky_mean = float(lum[: H // 2][~m].mean())
        sun_power = float((top[m] - sky_mean).sum() / (W * H / 2))
        res[moc] = dict(u=u_sun, v=v_sun, elev_deg=90 - v_sun * 180,
                        sun_color=(sun_rgb / sun_rgb.max()).round(4).tolist(),
                        sky_mean=sky_mean, sun_ratio=sun_power / max(sky_mean, 1e-6),
                        peak=float(top.max()))
        print(moc, {k: (round(x, 3) if isinstance(x, float) else x) for k, x in res[moc].items()})
    json.dump(res, open(os.path.join(G, "troi", "troi_mat_troi.json"), "w"), indent=1)
    # HDRI: không mipmap (tránh đường nối ở chỗ quấn u), nén BC6H
    for f in os.listdir(os.path.join(G, "troi")):
        if f.endswith(".hdr"):
            with open(os.path.join(G, "troi", f + ".import"), "w") as fo:
                fo.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'
                         'compress/mode=2\ncompress/hdr_compression=2\nmipmaps/generate=false\n'
                         'detect_3d/compress_to=0\n')


# ---------------------------------------------------------------- Cây
def dilate_rgb(img):
    """Tô màu RGB vào vùng trong suốt để mipmap không bị viền đen."""
    a = np.asarray(img).astype(np.float32)
    al = a[..., 3:4] / 255.0
    bl = np.asarray(img.filter(ImageFilter.GaussianBlur(12))).astype(np.float32)
    wsum = np.maximum(bl[..., 3:4] / 255.0, 1e-4)
    fill = bl[..., :3] / wsum
    rgb = a[..., :3] * al + np.clip(fill, 0, 255) * (1 - al)
    return Image.fromarray(np.dstack([rgb, a[..., 3:4]]).astype(np.uint8), "RGBA")


def la_thot_not(rng, kho=False, S=1024):
    """Lá quạt thốt nốt (Borassus flabellifer): cuống ở đáy giữa, ~56 thùy toả ~220 độ."""
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx, cy = S * 0.5, S * 0.97
    R = S * 0.93
    nseg = 56
    span = math.radians(225)
    for i in range(nseg):
        t = (i + 0.5) / nseg
        a0 = -span / 2 + span * (i / nseg)
        a1 = -span / 2 + span * ((i + 1) / nseg)
        am = (a0 + a1) / 2
        rr = R * (0.82 + 0.18 * math.sin(t * math.pi)) * rng.uniform(0.9, 1.02)
        split = rr * rng.uniform(0.45, 0.62)  # thùy xẻ từ khoảng nửa lá
        gap = 0.18 * (a1 - a0)
        if kho:
            base = np.array([118, 92, 58]) + rng.integers(-18, 18, 3)
        else:
            base = np.array([78, 104, 70]) + rng.integers(-12, 12, 3)
        col_in = tuple(int(c) for c in base * 0.8) + (255,)
        col_out = tuple(int(np.clip(c, 0, 255)) for c in base * 1.12) + (255,)
        def P(a, r):
            return (cx + math.sin(a) * r, cy - math.cos(a) * r)
        # phần liền
        d.polygon([P(a0, S * 0.04), P(a0, split), P(a1, split), P(a1, S * 0.04)], fill=col_in)
        # thùy rời, nhọn dần, hơi rủ
        tip_a = am + rng.uniform(-0.02, 0.02)
        d.polygon([P(a0 + gap, split), P(am - gap * 0.2, rr * 0.97), P(tip_a, rr),
                   P(am + gap * 0.2, rr * 0.97), P(a1 - gap, split)], fill=col_out)
        # gân giữa thùy
        d.line([P(am, S * 0.05), P(am, rr * 0.98)], fill=tuple(int(c * 0.7) for c in base) + (255,), width=2)
    # cuống
    d.ellipse([cx - S * 0.05, cy - S * 0.06, cx + S * 0.05, cy + S * 0.02],
              fill=(90, 80, 55, 255) if not kho else (100, 80, 50, 255))
    return im


def the_lua(rng, S=1024):
    """Thẻ lúa: ~70 lá lúa mảnh cong + vài bông lúa đang ngậm sữa."""
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    for k in range(70):
        x0 = S * rng.uniform(0.1, 0.9)
        h = S * rng.uniform(0.55, 0.97)
        lean = rng.uniform(-0.35, 0.35) * S
        w0 = rng.uniform(5, 11)
        g = rng.uniform(0, 1)
        base = np.array([40, 75, 22]) * (1 - g) + np.array([90, 130, 35]) * g
        tip = base + np.array([55, 45, 10])
        pts_l, pts_r = [], []
        n = 14
        for j in range(n + 1):
            t = j / n
            x = x0 + lean * t * t
            y = S - h * t
            w = w0 * (1 - t) ** 0.8 + 0.6
            pts_l.append((x - w / 2, y)); pts_r.append((x + w / 2, y))
        # tô theo đoạn để có gradient
        for j in range(n):
            t = j / n
            c = tuple(int(v) for v in base * (1 - t) + tip * t) + (255,)
            d.polygon([pts_l[j], pts_l[j + 1], pts_r[j + 1], pts_r[j]], fill=c)
    for k in range(9):  # bông lúa rủ
        x0 = S * rng.uniform(0.2, 0.8)
        y0 = S * rng.uniform(0.08, 0.3)
        dirx = rng.choice([-1, 1])
        for j in range(16):
            t = j / 15
            x = x0 + dirx * t * S * 0.12
            y = y0 + t * t * S * 0.18
            c = (int(170 + 40 * t), int(160 + 20 * t), 70, 255)
            d.ellipse([x - 5, y - 8, x + 5, y + 8], fill=c)
    return im


def ve_cay():
    out = os.path.join(G, "cay", "thu_tuc")
    os.makedirs(out, exist_ok=True)
    rng = np.random.default_rng(7)
    atlas = Image.new("RGBA", (2048, 1024))
    atlas.paste(la_thot_not(rng, False), (0, 0))
    atlas.paste(la_thot_not(rng, True), (1024, 0))
    atlas = dilate_rgb(atlas)
    p = os.path.join(out, "la_thot_not.png")
    atlas.save(p)
    viet_import(p, fab=True)
    lua = dilate_rgb(the_lua(rng).resize((512, 512), Image.LANCZOS))
    p = os.path.join(out, "the_lua.png")
    lua.save(p)
    viet_import(p, fab=True)
    print("Đã vẽ lá thốt nốt + thẻ lúa")


if __name__ == "__main__":
    dong_goi_terrain()
    phan_tich_troi()
    ve_cay()
