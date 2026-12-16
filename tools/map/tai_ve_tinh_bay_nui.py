#!/usr/bin/env python3
"""Tải ảnh vệ tinh thật không mây EOX Sentinel-2 Cloudless (CC BY 4.0 - https://s2maps.eu)
cho đúng khung địa hình Bảy Núi (104.84..105.14 E, 10.30..10.66 N, zoom 13),
ghép khít pixel với SRTM DEM và hoà với mặt nạ nước OSM thật để thay thế màu vẽ tay trên xa_albedo.png!

Ghi công: "Sentinel-2 cloudless - https://s2maps.eu by EOX IT Services GmbH
(Contains modified Copernicus Sentinel data 2021)" (CC BY 4.0).
"""
import json, math, os, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image, ImageEnhance

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = os.path.join(ROOT, "art_source", "map")
CACHE = os.path.join(ROOT, "tools", "downloads", "s2cloudless")
OUT = os.path.join(ROOT, "game", "assets", "map", "dia_hinh")
UA = {"User-Agent": "DuaBoBayNui-Sentinel2-Fetch/1.0"}


def tai_tile(args):
    z, x, y = args
    p = os.path.join(CACHE, f"{z}_{x}_{y}.jpg")
    if not os.path.exists(p) or os.path.getsize(p) < 500:
        url = f"https://tiles.maps.eox.at/wmts/1.0.0/s2cloudless-2021_3857/default/g/{z}/{y}/{x}.jpg"
        req = urllib.request.Request(url, headers=UA)
        with urllib.request.urlopen(req, timeout=60) as r:
            data = r.read()
        with open(p + ".part", "wb") as f:
            f.write(data)
        os.replace(p + ".part", p)
    return (x, y), np.asarray(Image.open(p).convert("RGB"), dtype=np.uint8)


def tile_xy(lon, lat, z):
    n = 2 ** z
    x = (lon + 180.0) / 360.0 * n
    y = (1.0 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2.0 * n
    return x, y


def main():
    os.makedirs(CACHE, exist_ok=True)
    meta = json.load(open(os.path.join(SRC, "dem_bay_nui.json")))
    Z = int(meta["zoom"])  # 13
    lon0, lon1 = meta["lon0"], meta["lon1"]
    lat0, lat1 = meta["lat0"], meta["lat1"]
    fx0, fy0 = tile_xy(lon0, lat1, Z)
    fx1, fy1 = tile_xy(lon1, lat0, Z)
    tx0, ty0, tx1, ty1 = int(fx0), int(fy0), int(fx1), int(fy1)
    jobs = [(Z, x, y) for y in range(ty0, ty1 + 1) for x in range(tx0, tx1 + 1)]
    print(f"Tải {len(jobs)} mảnh vệ tinh Sentinel-2 Cloudless z{Z} vùng Bảy Núi...")
    W, H = (tx1 - tx0 + 1) * 256, (ty1 - ty0 + 1) * 256
    big = np.zeros((H, W, 3), dtype=np.uint8)
    with ThreadPoolExecutor(8) as ex:
        for (x, y), rgb in ex.map(tai_tile, jobs):
            big[(y - ty0) * 256:(y - ty0 + 1) * 256, (x - tx0) * 256:(x - tx0 + 1) * 256] = rgb

    px0, py0 = int((fx0 - tx0) * 256), int((fy0 - ty0) * 256)
    px1, py1 = int((fx1 - tx0) * 256), int((fy1 - ty0) * 256)
    crop = big[py0:py1, px0:px1]
    sat_im = Image.fromarray(crop, "RGB")
    sat_im.save(os.path.join(SRC, "sentinel2_bay_nui_raw.jpg"), quality=92)
    print("Ảnh vệ tinh thô:", sat_im.size)

    # Giữ nguyên kích thước và kênh Alpha (mặt nạ nước OSM + ruộng ngập) của xa_albedo.png
    xa_path = os.path.join(OUT, "xa_albedo.png")
    old = Image.open(xa_path).convert("RGBA")
    FW, FH = old.size
    old_arr = np.asarray(old, dtype=np.float32)
    water_alpha = old_arr[..., 3]

    # Nâng kích thước ảnh vệ tinh lên đúng lưới xa_albedo (3494x4266) và cân chỉnh màu albedo tự nhiên
    # (khử mù khí quyển xanh xám nhẹ trong ảnh vệ tinh để khớp ánh sáng PBR trong Godot!)
    sat_up = sat_im.resize((FW, FH), Image.LANCZOS)
    sat_up = ImageEnhance.Contrast(sat_up).enhance(1.12)
    sat_up = ImageEnhance.Color(sat_up).enhance(1.18)
    s_arr = np.asarray(sat_up, dtype=np.float32) / 255.0

    # Trừ lớp mù khí quyển vệ tinh nhẹ ở kênh xanh dương (de-haze dark channel) và kéo tối nhẹ về albedo PBR thật
    s_arr[..., 0] = np.clip((s_arr[..., 0] - 0.03) * 1.06, 0.02, 0.92)
    s_arr[..., 1] = np.clip((s_arr[..., 1] - 0.035) * 1.08, 0.03, 0.92)
    s_arr[..., 2] = np.clip((s_arr[..., 2] - 0.055) * 1.02, 0.02, 0.85)

    # Hoà 86% ảnh vệ tinh thật + 14% sắc độ ruộng/làng từ OSM để đồng lúa Tri Tôn sắc nét cả ở biên kênh
    blend = s_arr * 0.86 + (old_arr[..., :3] / 255.0) * 0.14
    out_arr = np.dstack([np.clip(blend * 255.0, 0, 255), water_alpha]).astype(np.uint8)
    Image.fromarray(out_arr, "RGBA").save(xa_path)
    Image.fromarray(out_arr[..., :3]).resize((FW // 4, FH // 4), Image.LANCZOS).save(
        os.path.join(SRC, "xa_sentinel2_preview.jpg"), quality=88
    )
    print("Đã cập nhật xa_albedo.png bằng ảnh vệ tinh Sentinel-2 Cloudless thật vùng Bảy Núi!")


if __name__ == "__main__":
    main()
