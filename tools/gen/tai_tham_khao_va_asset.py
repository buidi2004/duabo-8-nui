#!/usr/bin/env python3
"""Tải chọn lọc tài nguyên CC0 nâng cao từ mạng để học hỏi, phân tích so sánh và tối ưu sâu:
1. MakeHuman CC0 (GitHub MH2_Asset_Repository_CCO — HTTP Range, siêu nhẹ):
   - Lông mi 3D (eyelashes01/02)
   - Bộ quần áo chuẩn cắt may (male_casualsuit03..06, bth_football_kit_CC0) thay thế crude_kit
   - Mắt realistic (brown_eye_02 từ hm08-realistic_eyes_CC0)
   - Tóc ngắn nam có normal map (short_messy_hair từ legacy-community_hair_pack1_CC0)
2. Poly Haven CC0 PBR bổ sung:
   - scuba_suede (vi cấu trúc lông bò ngắn mịn)
   - hessian_380 (dây thừng bện thô thật cho dây cương & dây mũi)
   - rough_linen (thớ vải dệt thô cho khăn rằn & áo)
   - fabric_leather_02 (vi hạt da hữu cơ)
3. Mô hình 3D & ảnh đối chiếu bò/Zebu mở trên mạng (art_source/tham_khao/):
   - cow.obj (Alec Jacobson Common 3D Test Models — Public Domain)
   - cow.gltf (CUDA-Rasterizer — open test asset)
   - Quaternius / Poly Pizza / Sketchfab public metadata & preview thumbnails (chỉ học tỉ lệ giải phẫu & vật liệu!)
"""
import io, json, os, urllib.request, urllib.parse, zipfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC_MH = os.path.join(ROOT, "art_source", "nhan_vat", "mh_cc0", "upgrade_v2")
SRC_PH = os.path.join(ROOT, "art_source", "nhan_vat", "polyhaven")
REF_DIR = os.path.join(ROOT, "art_source", "tham_khao")
UA = {"User-Agent": "DuaBoBayNui-ref-study/1.0"}

MH_BASE = "https://github.com/Makehuman-2/MH2_Asset_Repository_CCO/releases/download/CC0/"


class HttpRangeFile(io.RawIOBase):
    def __init__(self, url: str):
        req = urllib.request.Request(url, method="HEAD", headers=UA)
        with urllib.request.urlopen(req, timeout=45) as r:
            self.url = r.geturl()
            self.size = int(r.headers["Content-Length"])
        self.pos = 0
    def readable(self): return True
    def seekable(self): return True
    def tell(self): return self.pos
    def seek(self, offset, whence=0):
        if whence == 0: self.pos = offset
        elif whence == 1: self.pos += offset
        elif whence == 2: self.pos = self.size + offset
        return self.pos
    def read(self, n=-1):
        if n == -1 or self.pos + n > self.size: n = self.size - self.pos
        if n <= 0: return b""
        req = urllib.request.Request(self.url, headers={**UA, "Range": f"bytes={self.pos}-{self.pos+n-1}"})
        with urllib.request.urlopen(req, timeout=120) as r:
            d = r.read()
        self.pos += len(d)
        return d


def range_extract(zip_url: str, prefixes, out_root: str, tag: str):
    os.makedirs(out_root, exist_ok=True)
    print(f"[range-fetch] {tag} ...")
    zf = zipfile.ZipFile(HttpRangeFile(zip_url))
    cnt, total = 0, 0
    for info in zf.infolist():
        fn = info.filename
        if fn.endswith("/") or fn.endswith(".thumb"):
            continue
        if prefixes and not any(fn.startswith(p) for p in prefixes):
            continue
        dst = os.path.join(out_root, fn)
        if os.path.exists(dst) and os.path.getsize(dst) > 0:
            continue
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        data = zf.read(info)
        with open(dst, "wb") as f:
            f.write(data)
        cnt += 1
        total += len(data)
    print(f"  -> {tag}: +{cnt} files ({total/1e6:.2f} MB)")


def fetch_polyhaven_extra():
    extra = {
        "suede": "scuba_suede",
        "hessian": "hessian_380",
        "linen": "rough_linen",
        "hide": "fabric_leather_02",
    }
    jobs = []
    for key, aid in extra.items():
        with urllib.request.urlopen(urllib.request.Request(f"https://api.polyhaven.com/files/{aid}", headers=UA), timeout=45) as r:
            meta = json.load(r)
        for mkey, outname in (("Diffuse", "diff"), ("nor_gl", "nor_gl"), ("Rough", "rough"), ("arm", "arm")):
            if mkey not in meta:
                continue
            res = "1k" if "1k" in meta[mkey] else "2k"
            fmt = "png" if mkey == "nor_gl" and "png" in meta[mkey][res] else ("jpg" if "jpg" in meta[mkey][res] else "png")
            url = meta[mkey][res][fmt]["url"]
            dst = os.path.join(SRC_PH, key, f"{outname}.{fmt}")
            jobs.append((url, dst))

    def dl(job):
        url, dst = job
        if os.path.exists(dst) and os.path.getsize(dst) > 0:
            return os.path.relpath(dst, ROOT), "skip"
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=90) as r:
            data = r.read()
        with open(dst + ".part", "wb") as f:
            f.write(data)
        os.replace(dst + ".part", dst)
        return os.path.relpath(dst, ROOT), f"{len(data)/1024:.0f} KB"

    with ThreadPoolExecutor(6) as ex:
        for rel, st in ex.map(dl, jobs):
            print(f"  [ph] {rel}: {st}")


def fetch_reference_cattle():
    os.makedirs(REF_DIR, exist_ok=True)
    direct = [
        ("cow_alec.obj", "https://raw.githubusercontent.com/alecjacobson/common-3d-test-models/master/data/cow.obj"),
    ]
    for name, url in direct:
        dst = os.path.join(REF_DIR, name)
        if not os.path.exists(dst):
            try:
                with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=45) as r:
                    data = r.read()
                with open(dst, "wb") as f:
                    f.write(data)
                print(f"  [ref-3d] {name}: {len(data)/1024:.0f} KB")
            except Exception as e:
                print(f"  [ref-3d] {name} err: {e}")

    # Tải ảnh preview công khai & thông số lưới (polycount, tỉ lệ, vật liệu) của các mẫu Zebu/Brahman hàng đầu trên Sketchfab để đối chiếu giải phẫu!
    sf_meta = []
    for q in ("zebu bull", "brahman bull"):
        try:
            u = f"https://api.sketchfab.com/v3/search?type=models&q={urllib.parse.quote(q)}&downloadable=true&count=4"
            with urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=30) as r:
                d = json.loads(r.read().decode("utf-8", "ignore"))
            for idx, m in enumerate(d.get("results", [])):
                imgs = (m.get("thumbnails") or {}).get("images") or []
                best_img = sorted(imgs, key=lambda x: x.get("width", 0), reverse=True)[0] if imgs else None
                entry = {
                    "query": q,
                    "name": m.get("name"),
                    "uid": m.get("uid"),
                    "verts": m.get("vertexCount"),
                    "faces": m.get("faceCount"),
                    "anims": m.get("animationCount"),
                    "url": m.get("viewerUrl"),
                }
                if best_img and best_img.get("url"):
                    img_fn = f"sf_{q.replace(' ', '_')}_{idx}.jpg"
                    img_dst = os.path.join(REF_DIR, img_fn)
                    if not os.path.exists(img_dst):
                        with urllib.request.urlopen(urllib.request.Request(best_img["url"], headers=UA), timeout=30) as ir:
                            with open(img_dst, "wb") as f:
                                f.write(ir.read())
                    entry["thumb"] = img_fn
                sf_meta.append(entry)
        except Exception as e:
            print(f"  [sf-ref] {q} err: {e}")
    with open(os.path.join(REF_DIR, "sketchfab_zebu_refs.json"), "w", encoding="utf-8") as f:
        json.dump(sf_meta, f, indent=2, ensure_ascii=False)
    print(f"  [sf-ref] Saved {len(sf_meta)} Zebu/Brahman reference specs + thumbnails -> art_source/tham_khao/")


if __name__ == "__main__":
    range_extract(
        MH_BASE + "hm08-mh_system_CC0.zip",
        (
            "assets/eyelashes/eyelashes01/",
            "assets/eyelashes/eyelashes02/",
            "assets/clothes/male_casualsuit03/",
            "assets/clothes/male_casualsuit04/",
            "assets/clothes/male_casualsuit05/",
            "assets/clothes/male_casualsuit06/",
        ),
        os.path.join(SRC_MH, "mh_system"),
        "mh_system_eyelashes_suits",
    )
    range_extract(
        MH_BASE + "hm08-bth_football_kit_CC0.zip",
        None,
        os.path.join(SRC_MH, "bth_football_kit"),
        "bth_football_kit",
    )
    range_extract(
        MH_BASE + "hm08-realistic_eyes_CC0.zip",
        ("assets/eyes/brown_eye_02/", "assets/eyes/diffuse_amber_eyes/"),
        os.path.join(SRC_MH, "realistic_eyes"),
        "realistic_eyes_brown02",
    )
    range_extract(
        MH_BASE + "legacy-community_hair_pack1_CC0.zip",
        ("short_messy_hair/",),
        os.path.join(SRC_MH, "comm_hair"),
        "short_messy_hair",
    )
    fetch_polyhaven_extra()
    fetch_reference_cattle()
    print("DONE FETCHING UPGRADE & REFERENCE ASSETS.")
