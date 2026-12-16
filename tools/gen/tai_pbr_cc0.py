#!/usr/bin/env python3
"""Tải các bộ texture PBR CC0 (Poly Haven 1K JPEG nhẹ VRAM cho GTX 1650) + sinh texture nhiễu prebake 4 kênh.
Lưu toàn bộ vào game/thu_tuc/pbr/ (tách biệt, không đụng file khác).
"""
import json, os, urllib.request
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../game/thu_tuc/pbr")
os.makedirs(OUT, exist_ok=True)

ASSETS = [
    "bark_brown_02",       # vỏ cây thốt nốt & cây làng
    "clay_roof_tiles_02",  # ngói đất nung mái chùa Khmer & khán đài
    "clay_plaster",        # tường vữa chùa & tháp
    "brown_planks_04",     # gỗ bừa, ách, nhà sàn
    "brown_leather",       # lỗ chân lông & vân da bò thật
    "cotton_jersey",       # thớ vải áo nài & khăn rằn
]

def get_json(url):
    req = urllib.request.Request(url, headers={"User-Agent": "duabo-pbr/1.0"})
    with urllib.request.urlopen(req, timeout=20) as r:
        return json.loads(r.read())

def dl(url, path):
    if os.path.exists(path) and os.path.getsize(path) > 1000:
        return
    req = urllib.request.Request(url, headers={"User-Agent": "duabo-pbr/1.0"})
    with urllib.request.urlopen(req, timeout=30) as r, open(path + ".part", "wb") as f:
        f.write(r.read())
    os.replace(path + ".part", path)

for aid in ASSETS:
    d = os.path.join(OUT, aid)
    os.makedirs(d, exist_ok=True)
    files = get_json(f"https://api.polyhaven.com/files/{aid}")
    for kind, outname in [("Diffuse", "diff.jpg"), ("nor_gl", "nor.jpg"), ("Rough", "rough.jpg")]:
        block = files.get(kind, {})
        res = block.get("1k") or block.get("2k") or {}
        fmt = res.get("jpg") or res.get("png")
        if fmt and "url" in fmt:
            ext = ".png" if "png" in fmt["url"].lower() else ".jpg"
            dst = os.path.join(d, outname.replace(".jpg", ext))
            dl(fmt["url"], dst)
    print("OK", aid, sorted(os.listdir(d)), flush=True)

# Sinh texture nhiễu seamless 512x512 prebake 4 kênh (thay cho fbm2() tính mỗi pixel trên GPU!)
# R = FBM 5 tầng tần số thấp, G = FBM tần số trung, B = nhiễu hạt mịn, A = sọc dọc (lông/lúa/vải)
N = 512
rng = np.random.default_rng(2026)

def tile_noise(freq):
    g = rng.random((freq, freq))
    xs = np.linspace(0, freq, N, endpoint=False)
    ix = np.floor(xs).astype(int)
    fx = xs - ix
    u = fx * fx * (3 - 2 * fx)
    ix1 = (ix + 1) % freq
    a = g[ix[:, None], ix[None, :]]
    b = g[ix1[:, None], ix[None, :]]
    c = g[ix[:, None], ix1[None, :]]
    d = g[ix1[:, None], ix1[None, :]]
    return (a + (b - a) * u[:, None]) * (1 - u[None, :]) + (c + (d - c) * u[:, None]) * u[None, :]

def tile_fbm(base_f, octv=4):
    s = np.zeros((N, N))
    amp, tot, f = 0.5, 0.0, base_f
    for _ in range(octv):
        s += amp * tile_noise(f)
        tot += amp
        amp *= 0.5
        f = min(f * 2, 256)
    return s / tot

r = tile_fbm(4, 5)
g = tile_fbm(16, 4)
b = tile_noise(96) * 0.65 + tile_noise(192) * 0.35
# sọc mảnh định hướng (dùng cho sợi lúa / vân lông)
a_raw = tile_noise(32)
a = np.clip(0.5 * a_raw + 0.5 * np.roll(tile_noise(128), 3, axis=0), 0, 1)
rgba = np.stack([r, g, b, a], axis=-1)
img = Image.fromarray(np.clip(rgba * 255.0, 0, 255).astype(np.uint8), mode="RGBA")
img.save(os.path.join(OUT, "nhieu_bake.png"))
print("OK nhieu_bake.png (512x512 RGBA seamless)", flush=True)
