#!/usr/bin/env python3
"""Tải độ cao thật (SRTM qua AWS Terrain Tiles / Terrarium, miễn phí, không cần tài khoản)
cho vùng Bảy Núi (Thất Sơn) - An Giang, ghép lại thành 1 mảng độ cao float32 (mét).

Nguồn dữ liệu: https://registry.opendata.aws/terrain-tiles/  (SRTM, public domain; ghi công
"Mapzen / AWS Terrain Tiles" trong credits của game).
Kết quả: art_source/map/dem_bay_nui.npy + dem_bay_nui.json (toạ độ góc, mét/pixel).
"""
import io, json, math, os, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "art_source", "map")
CACHE = os.path.join(ROOT, "tools", "downloads", "terrarium")
Z = 13
# Bảy Núi: núi Cấm, núi Dài, núi Cô Tô, núi Tượng, núi Két, núi Sam (phía bắc)
LON0, LON1 = 104.84, 105.14
LAT0, LAT1 = 10.30, 10.66


def tile_xy(lon, lat, z):
    n = 2 ** z
    x = (lon + 180.0) / 360.0 * n
    y = (1.0 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2.0 * n
    return x, y


def tai(xy):
    x, y = xy
    p = os.path.join(CACHE, f"{Z}_{x}_{y}.png")
    if not os.path.exists(p):
        url = f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{Z}/{x}/{y}.png"
        with urllib.request.urlopen(url, timeout=60) as r:
            data = r.read()
        with open(p, "wb") as f:
            f.write(data)
    a = np.asarray(Image.open(p).convert("RGB"), dtype=np.float32)
    return xy, a[..., 0] * 256.0 + a[..., 1] + a[..., 2] / 256.0 - 32768.0


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(CACHE, exist_ok=True)
    fx0, fy0 = tile_xy(LON0, LAT1, Z)
    fx1, fy1 = tile_xy(LON1, LAT0, Z)
    tx0, ty0, tx1, ty1 = int(fx0), int(fy0), int(fx1), int(fy1)
    ds = [(x, y) for y in range(ty0, ty1 + 1) for x in range(tx0, tx1 + 1)]
    print(f"Tải {len(ds)} tile z{Z}...")
    W, H = (tx1 - tx0 + 1) * 256, (ty1 - ty0 + 1) * 256
    big = np.zeros((H, W), np.float32)
    with ThreadPoolExecutor(8) as ex:
        for (x, y), h in ex.map(tai, ds):
            big[(y - ty0) * 256:(y - ty0 + 1) * 256, (x - tx0) * 256:(x - tx0 + 1) * 256] = h
    # cắt đúng khung
    px0, py0 = int((fx0 - tx0) * 256), int((fy0 - ty0) * 256)
    px1, py1 = int((fx1 - tx0) * 256), int((fy1 - ty0) * 256)
    dem = big[py0:py1, px0:px1].copy()
    lat_mid = (LAT0 + LAT1) / 2
    m_px = 40075016.686 * math.cos(math.radians(lat_mid)) / (256 * 2 ** Z)
    np.save(os.path.join(OUT, "dem_bay_nui.npy"), dem)
    meta = dict(lon0=LON0, lon1=LON1, lat0=LAT0, lat1=LAT1, zoom=Z, m_per_px=m_px,
                shape=list(dem.shape), tile_origin=[tx0, ty0], px_origin=[px0, py0],
                nguon="AWS Terrain Tiles (Terrarium, SRTM) - public domain")
    json.dump(meta, open(os.path.join(OUT, "dem_bay_nui.json"), "w"), indent=1)
    print("DEM", dem.shape, "m/px=%.2f" % m_px, "min/max=%.1f/%.1f" % (dem.min(), dem.max()))
    # ảnh xem nhanh
    v = np.clip(dem / 400.0, 0, 1) ** 0.6
    Image.fromarray((v * 255).astype(np.uint8)).save(os.path.join(OUT, "dem_preview.png"))


if __name__ == "__main__":
    main()
