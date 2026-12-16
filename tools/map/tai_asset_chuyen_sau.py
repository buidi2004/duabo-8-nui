#!/usr/bin/env python3
"""Tải bộ asset PBR CC0 chọn lọc từ ambientCG (bù đắp các vật liệu miền Tây / Khmer mà Poly Haven thiếu)
và các model quét 3D nhẹ (1K glTF, CC0) từ Poly Haven để nâng cấp độ chân thật của sân đua Bảy Núi.

Nguồn:
- ambientCG (CC0 1.0): Bamboo001A, CorrugatedSteel007A, CorrugatedSteel007B, ThatchedRoof001A,
  Rope001, RoofingTiles013A, PaintedPlaster017, Ground054
- Poly Haven (CC0 1.0): weed_plant_02, calathea_orbifolia_01, wicker_basket_01,
  wooden_bucket_01, ceramic_pot, wooden_stool_01, tree_stump_01
"""
import io, json, os, urllib.request, zipfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ACG_OUT = os.path.join(ROOT, "game", "assets", "map", "pbr_acg")
PH_OUT = os.path.join(ROOT, "game", "assets", "map", "props_cc0")
UA = {"User-Agent": "DuaBoBayNui-CC0-Fetch/1.0"}

ACG_LIST = [
    ("Bamboo001A", "tre_acg"),
    ("CorrugatedSteel007A", "ton_xanh"),
    ("CorrugatedSteel007B", "ton_cu"),
    ("ThatchedRoof001A", "mai_la"),
    ("Rope001", "day_thung"),
    ("RoofingTiles013A", "ngoi_khmer_acg"),
    ("PaintedPlaster017", "tuong_voi"),
    ("Ground054", "bun_phu_sa_acg"),
]

PH_MODELS = [
    "weed_plant_02",
    "calathea_orbifolia_01",
    "wicker_basket_01",
    "wooden_bucket_01",
    "ceramic_pot",
    "wooden_stool_01",
    "tree_stump_01",
]


def get_json(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=30) as r:
        return json.load(r)


def tai_acg(pair):
    aid, slug = pair
    dst_dir = os.path.join(ACG_OUT, slug)
    if os.path.exists(os.path.join(dst_dir, "color.jpg")) and os.path.exists(os.path.join(dst_dir, "nor_gl.jpg")):
        return f"ambientCG/{slug}: có sẵn"
    os.makedirs(dst_dir, exist_ok=True)
    d = get_json(f"https://ambientcg.com/api/v2/full_json?id={aid}&include=downloadData")
    dls = d["foundAssets"][0]["downloadFolders"]["default"]["downloadFiletypeCategories"]["zip"]["downloads"]
    link = None
    for pref in ("2K-JPG", "1K-JPG"):
        for item in dls:
            if item.get("attribute") == pref:
                link = item["downloadLink"]
                break
        if link:
            break
    if not link:
        return f"ambientCG/{slug}: không tìm thấy zip 2K/1K"
    with urllib.request.urlopen(urllib.request.Request(link, headers=UA), timeout=180) as r:
        zbytes = r.read()
    saved = []
    with zipfile.ZipFile(io.BytesIO(zbytes)) as zf:
        for name in zf.namelist():
            low = name.lower()
            out_name = None
            if "_color." in low:
                out_name = "color.jpg"
            elif "_normalgl." in low:
                out_name = "nor_gl.jpg"
            elif "_roughness." in low:
                out_name = "rough.jpg"
            elif "_ambientocclusion." in low:
                out_name = "ao.jpg"
            elif "_metalness." in low:
                out_name = "metal.jpg"
            if out_name:
                with open(os.path.join(dst_dir, out_name), "wb") as fo:
                    fo.write(zf.read(name))
                saved.append(out_name)
    return f"ambientCG/{slug} ({aid}, {len(zbytes)/1e6:.1f} MB): {saved}"


def tai_ph_model(aid):
    dst_dir = os.path.join(PH_OUT, aid)
    if os.path.exists(os.path.join(dst_dir, f"{aid}_1k.gltf")):
        return f"PolyHaven/{aid}: có sẵn"
    os.makedirs(dst_dir, exist_ok=True)
    f = get_json(f"https://api.polyhaven.com/files/{aid}")["gltf"]["1k"]["gltf"]
    files = [(f["url"], os.path.join(dst_dir, os.path.basename(f["url"])))]
    for rel, inc in f.get("include", {}).items():
        files.append((inc["url"], os.path.join(dst_dir, rel)))
    tot = 0
    for url, path in files:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120) as r:
            b = r.read()
        tot += len(b)
        with open(path + ".part", "wb") as fo:
            fo.write(b)
        os.replace(path + ".part", path)
    return f"PolyHaven/{aid} ({tot/1e6:.2f} MB, {len(files)} files)"


def main():
    os.makedirs(ACG_OUT, exist_ok=True)
    os.makedirs(PH_OUT, exist_ok=True)
    with ThreadPoolExecutor(4) as ex:
        for res in ex.map(tai_acg, ACG_LIST):
            print(" ", res, flush=True)
        for res in ex.map(tai_ph_model, PH_MODELS):
            print(" ", res, flush=True)
    # Ghi bổ sung nguồn CC0 & CC BY 4.0 vào CREDITS_CC0.txt
    cred = os.path.join(ROOT, "game", "assets", "map", "CREDITS_CC0.txt")
    with open(cred, "a") as fo:
        fo.write("\n--- Bổ sung tối ưu chân thật ---\n")
        fo.write("ambientCG (CC0 1.0, ambientcg.com): " + ", ".join(a for a, _ in ACG_LIST) + "\n")
        fo.write("Poly Haven 3D Scans (CC0 1.0, polyhaven.com): " + ", ".join(PH_MODELS) + "\n")
        fo.write("Vệ tinh Bảy Núi: Sentinel-2 cloudless - https://s2maps.eu by EOX IT Services GmbH "
                 "(Contains modified Copernicus Sentinel data 2021, CC BY 4.0)\n")
    print("Hoàn tất tải bộ asset CC0 chuyên sâu!")


if __name__ == "__main__":
    main()
