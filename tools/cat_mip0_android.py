#!/usr/bin/env python3
"""Cắt Mip 0 thừa riêng trong APK Android (không đụng 1 byte nào vào dự án PC Forward+!):
- Đọc trực tiếp header 52 byte chuẩn GST2 của các file .astc.ctex trong APK.
- Kiểm chứng toán học kích thước toàn bộ chuỗi mipmap khớp chính xác tới từng byte trước khi cắt.
- Giữ nguyên 100% độ phân giải gốc cho UI Banner 1080p, lông/mõm/sừng bò Hero, khăn rằn, gỗ bừa, mây.
- Cắt Mip 0 cho texture >=1500px (2K->1K, 4K HDRI->2K ASTC 8x8 HDR, 14 lớp Terrain3D đồng đều 2K->1K)
  và texture đạo cụ/cây bụi 1K CC0 (_1k.jpg, mi_den/may_den/mat_nau -> 512px) theo định lý Nyquist trên 1668x778.
- Xóa chữ ký META-INF cũ để dong_goi_android.sh chạy zipalign -p 4 + apksigner sign chuẩn Release v1+v2+v3.
"""
import os
import struct
import sys
import zipfile

# Bản đồ kích thước khối ASTC chuẩn Godot 4.8 Image.Format
FMT_BLK = {
    35: ("ASTC_4x4", 4, 4),
    36: ("ASTC_4x4_HDR", 4, 4),
    37: ("ASTC_8x8", 8, 8),
    38: ("ASTC_8x8_HDR", 8, 8),
    47: ("ASTC_6x6", 6, 6),
    48: ("ASTC_6x6_HDR", 6, 6),
}

# Tuyệt đối giữ 100% độ phân giải gốc (KHÔNG cắt Mip 0)
HERO_KEEP_PREFIXES = (
    "banner_",
    "bo_long_",
    "bo_mom_",
    "bo_sung_",
    "bo_le_hoi_",
    "khan_ran_",
    "go_bua_",
    "la_tre",
    "may_cumulus",
    "da_nai_sacmat",
    "suit06_",
)

# Nhóm 1024px đạo cụ / cây bụi / chi tiết nhỏ (chiếm <250px trên màn 6.9") cắt an toàn 1024 -> 512
PROP_1K_CUT_PREFIXES = (
    "mi_den_",
    "may_den_",
    "mat_nau_",
    "wooden_",
    "wicker_",
    "weed_",
    "tree_stump_",
    "shrub_",
    "rock_moss_",
    "painted_wooden_",
    "pachira_",
    "grass_",
    "fern_",
    "ceramic_pot_",
    "calathea_",
    "anthurium_",
)


def calc_astc_chain_bytes(w: int, h: int, mips: int, bw: int, bh: int) -> int:
    tot = 52
    cw, ch = w, h
    for _ in range(mips + 1):
        tot += ((cw + bw - 1) // bw) * ((ch + bh - 1) // bh) * 16
        cw = max(1, cw // 2)
        ch = max(1, ch // 2)
    return tot


def should_strip_mip0(base_name: str, w: int, h: int, mips: int) -> bool:
    if mips < 1:
        return False
    if any(base_name.startswith(p) for p in HERO_KEEP_PREFIXES):
        return False
    mx = max(w, h)
    # 1) Mọi texture >= 1500px (HDRI 4K->2K, Terrain3D 14 lớp đồng đều 2K->1K, PBR 2K->1K, da_nai 2K->1K, xa_albedo 3.5K->1.7K)
    if mx >= 1500:
        return True
    # 2) Texture đạo cụ / cây bụi CC0 1K (_1k.jpg) & chi tiết siêu nhỏ (mi/mày/mắt 1K -> 512px)
    if mx >= 1024 and (("_1k." in base_name) or any(base_name.startswith(p) for p in PROP_1K_CUT_PREFIXES)):
        return True
    return False


def strip_mip0_gst2(data: bytes, fname: str):
    if len(data) < 52 or data[:4] != b"GST2":
        return data, False
    magic, ver, w, h, flags, limit, r0, r1, r2, r3, dfmt_wh, mips, ifmt = struct.unpack(
        "<4sIIIIIIIIIIII", data[:52]
    )
    if ifmt not in FMT_BLK:
        return data, False
    _, bw, bh = FMT_BLK[ifmt]
    base_name = os.path.basename(fname).split("-")[0]
    if not should_strip_mip0(base_name, w, h, mips):
        return data, False
    # Kiểm chứng tuyệt đối kích thước chuỗi mipmap gốc khớp tới từng byte
    expected = calc_astc_chain_bytes(w, h, mips, bw, bh)
    if expected != len(data):
        raise ValueError(
            f"GST2 size mismatch on {fname}: got={len(data)} exp={expected} ({w}x{h} m={mips} fmt={ifmt})"
        )
    mip0_sz = ((w + bw - 1) // bw) * ((h + bh - 1) // bh) * 16
    nw = max(1, w // 2)
    nh = max(1, h // 2)
    npw = ((nw + bw - 1) // bw) * bw
    nph = ((nh + bh - 1) // bh) * bh
    ndfmt = (nph << 16) | npw
    new_hdr = struct.pack(
        "<4sIIIIIIIIIIII", magic, ver, nw, nh, flags, limit, r0, r1, r2, r3, ndfmt, mips - 1, ifmt
    )
    out = new_hdr + data[52 + mip0_sz :]
    # Kiểm chứng lại tệp đầu ra khớp tuyệt đối tới từng byte
    expected_new = calc_astc_chain_bytes(nw, nh, mips - 1, bw, bh)
    if expected_new != len(out):
        raise ValueError(f"Post-strip mismatch on {fname}: got={len(out)} exp={expected_new}")
    return out, True


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: cat_mip0_android.py <apk_path>", file=sys.stderr)
        return 2
    apk_path = sys.argv[1]
    tmp_path = apk_path + ".mip0tmp"
    stripped_cnt = 0
    saved_bytes = 0
    kept_cnt = 0

    with zipfile.ZipFile(apk_path, "r") as zin, zipfile.ZipFile(tmp_path, "w") as zout:
        for info in zin.infolist():
            fn = info.filename
            # Bỏ chữ ký cũ để apksigner ký lại sạch sau zipalign
            if fn.startswith("META-INF/") and (
                fn.endswith(".SF") or fn.endswith(".RSA") or fn.endswith(".DSA") or fn.endswith(".EC") or fn == "META-INF/MANIFEST.MF"
            ):
                continue
            raw = zin.read(fn)
            if fn.endswith(".astc.ctex"):
                new_raw, changed = strip_mip0_gst2(raw, fn)
                if changed:
                    stripped_cnt += 1
                    saved_bytes += len(raw) - len(new_raw)
                    raw = new_raw
                else:
                    kept_cnt += 1
            zi = zipfile.ZipInfo(fn, date_time=info.date_time)
            zi.compress_type = info.compress_type
            zi.external_attr = info.external_attr
            zi.flag_bits = info.flag_bits & ~0x8
            if info.compress_type == zipfile.ZIP_DEFLATED:
                zout.writestr(zi, raw, compress_type=zipfile.ZIP_DEFLATED, compresslevel=6)
            else:
                zout.writestr(zi, raw, compress_type=zipfile.ZIP_STORED)

    os.replace(tmp_path, apk_path)
    print(
        f"[cat_mip0_android] Đã cắt Mip 0 trên {stripped_cnt} file .astc.ctex "
        f"(giữ nguyên {kept_cnt} file Hero/UI), tiết kiệm {saved_bytes / 1048576.0:.1f} MB!"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
