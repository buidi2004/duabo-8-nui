#!/usr/bin/env python3
"""Tải asset CC0 từ Poly Haven (https://polyhaven.com, giấy phép CC0) cho map Bảy Núi.
- HDRI bầu trời (4K .hdr) cho 4 mốc giờ + bản 1K để dò hướng mặt trời
- Texture PBR 2K cho các lớp địa hình (bùn ướt, đất bờ, cỏ, đá granite, đất rừng, đất đỏ)
- Model cây/cỏ (glTF 1K)
Chạy lại an toàn: file đã có thì bỏ qua.
"""
import json, os, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
G = os.path.join(ROOT, "game", "assets", "map")
SRC = os.path.join(ROOT, "art_source", "map", "polyhaven")
UA = {"User-Agent": "DuaBoBayNui-asset-fetch/1.0"}

HDRI = {  # mốc giờ -> asset
    "sang": "qwantani_morning_puresky",
    "trua": "kloofendal_48d_partly_cloudy_puresky",
    "chieu": "qwantani_late_afternoon_puresky",
    "u_am": "kloofendal_overcast_puresky",
}
TEX = {  # lớp địa hình -> asset
    "bun_uot": "brown_mud_02",
    "dat_bo": "muddy_tracks",
    "co": "leafy_grass",
    "da_granite": "rock_face",
    "dat_rung": "forest_leaves_02",
    "dat_do": "red_laterite_soil_stones",
    "bun_kho": "brown_mud_dry",
}
MODELS = ["grass_medium_01", "grass_medium_02", "grass_bermuda_01", "shrub_02", "fern_02",
          "island_tree_01", "island_tree_02", "pachira_aquatica_01"]


def get_json(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
        return json.load(r)


def tai(job):
    url, dst = job
    if os.path.exists(dst) and os.path.getsize(dst) > 0:
        return dst, "có sẵn"
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=300) as r:
        data = r.read()
    with open(dst + ".part", "wb") as f:
        f.write(data)
    os.replace(dst + ".part", dst)
    return dst, "%.1f MB" % (len(data) / 1e6)


def main():
    jobs, credits = [], []
    for moc, aid in HDRI.items():
        f = get_json(f"https://api.polyhaven.com/files/{aid}")["hdri"]
        jobs.append((f["4k"]["hdr"]["url"], os.path.join(G, "troi", f"{moc}_{aid}_4k.hdr")))
        jobs.append((f["1k"]["hdr"]["url"], os.path.join(SRC, "hdri_1k", f"{moc}.hdr")))
        credits.append(aid)
    for lop, aid in TEX.items():
        f = get_json(f"https://api.polyhaven.com/files/{aid}")
        for key, name in (("Diffuse", "diff"), ("nor_gl", "nor_gl"), ("Rough", "rough"), ("Displacement", "disp")):
            if key in f:
                fmt = "png" if key in ("nor_gl", "Displacement") and "png" in f[key]["2k"] else "jpg"
                jobs.append((f[key]["2k"][fmt]["url"], os.path.join(SRC, "tex", lop, f"{name}.{fmt}")))
        credits.append(aid)
    for aid in MODELS:
        f = get_json(f"https://api.polyhaven.com/files/{aid}")["gltf"]["1k"]["gltf"]
        d = os.path.join(G, "cay", aid)
        jobs.append((f["url"], os.path.join(d, os.path.basename(f["url"]))))
        for rel, inc in f.get("include", {}).items():
            jobs.append((inc["url"], os.path.join(d, rel)))
        credits.append(aid)
    print(f"{len(jobs)} file...")
    with ThreadPoolExecutor(6) as ex:
        for dst, st in ex.map(tai, jobs):
            print(" ", os.path.relpath(dst, ROOT), st)
    with open(os.path.join(G, "CREDITS_CC0.txt"), "w") as fo:
        fo.write("Asset CC0 từ Poly Haven (polyhaven.com) - không bắt buộc ghi công nhưng ghi để minh bạch:\n")
        fo.write("\n".join(sorted(credits)) + "\n")
        fo.write("Độ cao: AWS Terrain Tiles (Mapzen/SRTM, public domain)\n")


if __name__ == "__main__":
    main()
