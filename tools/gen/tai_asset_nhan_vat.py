#!/usr/bin/env python3
"""Tải chọn lọc tài nguyên CC0 cho nhân vật & bò (MakeHuman CC0 + Poly Haven CC0).
Dùng HTTP Range trên gói MakeHuman CC0 để chỉ tải đúng những file cần (~10 MB thay vì 387 MB).
Chạy lại an toàn: file đã tồn tại sẽ bỏ qua.
"""
import io, json, os, urllib.request, zipfile
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC_MH = os.path.join(ROOT, "art_source", "nhan_vat", "mh_cc0")
SRC_PH = os.path.join(ROOT, "art_source", "nhan_vat", "polyhaven")
DL_MH = os.path.join(ROOT, "tools", "downloads", "mh_cc0")
UA = {"User-Agent": "DuaBoBayNui-char-fetch/1.0"}

MH_SYS_URL = "https://github.com/Makehuman-2/MH2_Asset_Repository_CCO/releases/download/CC0/hm08-mh_system_CC0.zip"
MH_KEEP_PREFIXES = (
    "assets/skins/young_asian_male/",
    "assets/skins/middleage_asian_male/",
    "assets/skins/young_asian_female/",
    "assets/hair/short01/",
    "assets/hair/short03/",
    "assets/hair/short04/",
    "assets/hair/ponytail01/",
    "assets/hair/bob02/",
    "assets/eyebrows/eyebrow004/",
    "assets/eyebrows/eyebrow001/",
    "assets/clothes/male_casualsuit01/",
    "assets/clothes/male_casualsuit02/",
    "assets/clothes/male_worksuit01/",
)

PH_TEX = {
    "cotton": "cotton_jersey",
    "denim": "denim_fabric",
    "leather": "brown_leather",
    "wood": "medieval_wood",
}


class HttpRangeFile(io.RawIOBase):
    def __init__(self, url: str):
        req = urllib.request.Request(url, method="HEAD", headers=UA)
        with urllib.request.urlopen(req, timeout=60) as r:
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
        if n == -1 or self.pos + n > self.size:
            n = self.size - self.pos
        if n <= 0:
            return b""
        req = urllib.request.Request(
            self.url, headers={**UA, "Range": f"bytes={self.pos}-{self.pos + n - 1}"}
        )
        with urllib.request.urlopen(req, timeout=120) as r:
            data = r.read()
        self.pos += len(data)
        return data


def unpack_local_zips():
    os.makedirs(SRC_MH, exist_ok=True)
    for name in (
        "hm08-MH1_and_2_rigs_CC0.zip",
        "hm08-crude_kit_CC0.zip",
        "legacy-proxy_set_CC0.zip",
        "hm08-mh_system_expressions_CC0.zip",
    ):
        zp = os.path.join(DL_MH, name)
        if not os.path.exists(zp):
            continue
        sub = os.path.join(SRC_MH, name.replace(".zip", ""))
        if os.path.isdir(sub) and os.listdir(sub):
            print(f"[skip] {name}")
            continue
        os.makedirs(sub, exist_ok=True)
        with zipfile.ZipFile(zp) as zf:
            for info in zf.infolist():
                if info.filename.endswith(".thumb"):
                    continue
                zf.extract(info, sub)
        print(f"[unpack] {name} -> {os.path.relpath(sub, ROOT)}")


def fetch_mh_system_subset():
    dst_root = os.path.join(SRC_MH, "mh_system_subset")
    os.makedirs(dst_root, exist_ok=True)
    marker = os.path.join(dst_root, ".done_v1")
    if os.path.exists(marker):
        print("[skip] mh_system_subset")
        return
    print("[range-fetch] hm08-mh_system_CC0.zip ...")
    zf = zipfile.ZipFile(HttpRangeFile(MH_SYS_URL))
    total_bytes = 0
    count = 0
    for info in zf.infolist():
        fn = info.filename
        if fn.endswith("/") or fn.endswith(".thumb"):
            continue
        if "/materials/" in fn:
            continue
        if not any(fn.startswith(p) for p in MH_KEEP_PREFIXES):
            continue
        out = os.path.join(dst_root, fn)
        os.makedirs(os.path.dirname(out), exist_ok=True)
        if not os.path.exists(out):
            data = zf.read(info)
            with open(out, "wb") as f:
                f.write(data)
            total_bytes += len(data)
            count += 1
            print(f"  + {fn} ({len(data)/1024:.0f} KB)")
    with open(marker, "w") as f:
        f.write("ok\n")
    print(f"[done] Extracted {count} files ({total_bytes/1e6:.2f} MB) from MakeHuman CC0 system pack.")


def fetch_polyhaven_pbr():
    os.makedirs(SRC_PH, exist_ok=True)
    jobs = []
    for key, aid in PH_TEX.items():
        with urllib.request.urlopen(urllib.request.Request(f"https://api.polyhaven.com/files/{aid}", headers=UA), timeout=60) as r:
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
        with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120) as r:
            data = r.read()
        with open(dst + ".part", "wb") as f:
            f.write(data)
        os.replace(dst + ".part", dst)
        return os.path.relpath(dst, ROOT), f"{len(data)/1024:.0f} KB"

    with ThreadPoolExecutor(6) as ex:
        for rel, st in ex.map(dl, jobs):
            print(f"  [ph] {rel}: {st}")


if __name__ == "__main__":
    unpack_local_zips()
    fetch_mh_system_subset()
    fetch_polyhaven_pbr()
    print("ALL CC0 CHARACTER/OX SOURCE ASSETS READY.")
