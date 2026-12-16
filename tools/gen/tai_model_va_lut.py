#!/usr/bin/env python3
"""Tải model 3D quét ảnh thật (CC0 Poly Haven 1K GLTF) + sinh bảng màu điện ảnh 3D LUT (256x16 PNG) cho Godot 4.8.
- island_tree_01, island_tree_02: cây nhiệt đới quét ảnh thật
- rock_moss_set_01: cụm đá rêu nhiệt đới quét ảnh thật
- lut_chieu_vang.png: LUT 16x16x16 (256x16) tăng chiều sâu điện ảnh (bóng mát xanh lam nhẹ, nắng chiều vàng ấm, lá lúa xanh đậm)
"""
import json, os, urllib.request
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../game/thu_tuc/pbr")
MOD_OUT = os.path.join(OUT, "models")
os.makedirs(MOD_OUT, exist_ok=True)

def get_json(url):
    req = urllib.request.Request(url, headers={"User-Agent": "duabo-models/1.0"})
    with urllib.request.urlopen(req, timeout=20) as r:
        return json.loads(r.read())

def dl(url, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if os.path.exists(path) and os.path.getsize(path) > 200:
        return
    req = urllib.request.Request(url, headers={"User-Agent": "duabo-models/1.0"})
    with urllib.request.urlopen(req, timeout=30) as r, open(path + ".part", "wb") as f:
        f.write(r.read())
    os.replace(path + ".part", path)

for mid in ["island_tree_01", "island_tree_02", "rock_moss_set_01"]:
    files = get_json(f"https://api.polyhaven.com/files/{mid}")
    g = files.get("gltf", {}).get("1k", {}).get("gltf")
    if not g:
        print("SKIP", mid); continue
    mdir = os.path.join(MOD_OUT, mid)
    os.makedirs(mdir, exist_ok=True)
    dl(g["url"], os.path.join(mdir, f"{mid}_1k.gltf"))
    for rel, info in g.get("include", {}).items():
        dl(info["url"], os.path.join(mdir, rel))
    print("OK model", mid, flush=True)

# Sinh bảng màu 3D LUT (16x16x16 dạng dải ngang 256x16 chuẩn Godot ColorCorrection)
# Đường cong kiểu Kodak 2383 cho cảnh chiều miền Tây:
# - Vùng tối ngả xanh lam mát nhẹ (tách sâu núi Bảy Núi & bóng râm)
# - Trung tính giữ màu da/lông bò & màu xanh lục lúa tự nhiên
# - Vùng sáng ngả vàng mật ong ấm áp, S-curve nhẹ tăng độ nổi khối
S = 16
lut = np.zeros((S, S * S, 3), dtype=np.float32)
for b in range(S):
    bf = b / (S - 1.0)
    for g in range(S):
        gf = g / (S - 1.0)
        for r in range(S):
            rf = r / (S - 1.0)
            rgb = np.array([rf, gf, bf], dtype=np.float32)
            # S-curve tương phản nhẹ nhàng (giữ chi tiết vùng tối & sáng)
            sc = rgb * rgb * (3.0 - 2.0 * rgb)
            rgb = rgb * 0.82 + sc * 0.18
            lum = float(0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2])
            # Tách tông: bóng râm hơi mát xanh lam, vùng sáng ấm vàng
            shad = np.clip(1.0 - lum * 2.2, 0.0, 1.0)
            high = np.clip((lum - 0.45) * 1.8, 0.0, 1.0)
            rgb += shad * np.array([-0.018, 0.002, 0.026], dtype=np.float32)
            rgb += high * np.array([0.026, 0.008, -0.022], dtype=np.float32)
            # Tăng nhẹ độ bão hòa tự nhiên (vibrance) tránh xám xịt
            rgb = lum + (rgb - lum) * 1.12
            lut[g, b * S + r] = np.clip(rgb, 0.0, 1.0)

Image.fromarray((lut * 255.0).round().astype(np.uint8), mode="RGB").save(os.path.join(OUT, "lut_chieu_vang.png"))
print("OK lut_chieu_vang.png (256x16)", flush=True)
