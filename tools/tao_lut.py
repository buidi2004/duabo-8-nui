#!/usr/bin/env python3
"""Tạo LUT màu (dải 1024x32 dùng cho game) từ ảnh chụp thật ở Tri Tôn.

Cách làm: chuyển màu kiểu Reinhard trong không gian Lab - lấy trung bình và độ lệch chuẩn màu
của ảnh tham chiếu áp lên ảnh chụp từ game, rồi "nướng" phép biến đổi đó vào LUT 32^3.

Quy trình:
  1. Trong game bấm F12 ở buổi cần chỉnh (ảnh lưu vào ~/.local/share/godot/app_userdata/...).
  2. Chọn 1 ảnh thật cùng buổi, cùng kiểu cảnh (ruộng, bầu trời, khán giả).
  3. tools/bin/gen_venv/bin/python tools/tao_lut.py chup_game.png anh_tri_ton.jpg \\
         -o game/assets/map/lut/chieu_vang.png --muc 0.6
     (tên file: sang.png | trua.png | chieu_vang.png - game tự nạp khi khởi động)
  4. Xoá file LUT để quay về LUT tự sinh.
"""
import argparse

import numpy as np
from PIL import Image

N = 32


def srgb_to_lin(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def lin_to_srgb(c):
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


M_XYZ = np.array([[0.4124, 0.3576, 0.1805], [0.2126, 0.7152, 0.0722], [0.0193, 0.1192, 0.9505]])
TRANG = np.array([0.95047, 1.0, 1.08883])


def rgb_to_lab(rgb):
    xyz = srgb_to_lin(rgb) @ M_XYZ.T / TRANG
    f = np.where(xyz > 0.008856, np.cbrt(xyz), 7.787 * xyz + 16 / 116)
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def lab_to_rgb(lab):
    fy = (lab[..., 0] + 16) / 116
    fx = fy + lab[..., 1] / 500
    fz = fy - lab[..., 2] / 200
    f = np.stack([fx, fy, fz], -1)
    xyz = np.where(f > 0.206893, f ** 3, (f - 16 / 116) / 7.787) * TRANG
    return lin_to_srgb(xyz @ np.linalg.inv(M_XYZ).T)


def thong_ke(img):
    lab = rgb_to_lab(img.reshape(-1, 3))
    # Bỏ vùng cháy sáng và quá tối để không bị bầu trời / bóng đen chi phối.
    giu = (lab[:, 0] > 4) & (lab[:, 0] < 97)
    return lab[giu].mean(0), lab[giu].std(0) + 1e-4


def doc(duong_dan, canh=512):
    im = Image.open(duong_dan).convert("RGB")
    im.thumbnail((canh, canh))
    return np.asarray(im, dtype=np.float64) / 255.0


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("anh_game")
    ap.add_argument("anh_that")
    ap.add_argument("-o", "--ra", required=True)
    ap.add_argument("--muc", type=float, default=0.6, help="mức áp dụng 0..1 (mặc định 0.6)")
    ap.add_argument("--giu_sang", action="store_true", help="chỉ chuyển màu, giữ nguyên độ sáng")
    a = ap.parse_args()

    tb_g, lc_g = thong_ke(doc(a.anh_game))
    tb_t, lc_t = thong_ke(doc(a.anh_that))
    # Giới hạn hệ số co giãn để tránh màu gắt khi hai ảnh khác bố cục.
    ti_le = np.clip(lc_t / lc_g, 0.7, 1.4)
    if a.giu_sang:
        ti_le[0], tb_t[0] = 1.0, tb_g[0]

    v = np.linspace(0, 1, N)
    b, g, r = np.meshgrid(v, v, v, indexing="ij")
    luoi = np.stack([r, g, b], -1)                       # [b][g][r] -> rgb
    lab = rgb_to_lab(luoi)
    lab2 = (lab - tb_g) * ti_le + tb_t
    ra = lab_to_rgb(lab2)
    ra = luoi + (ra - luoi) * a.muc

    # Dải 1024x32: x = r + b*32, y = g.
    dai = ra.transpose(1, 0, 2, 3).reshape(N, N * N, 3)
    Image.fromarray((np.clip(dai, 0, 1) * 255 + 0.5).astype(np.uint8)).save(a.ra)
    print("Đã ghi", a.ra, "| lệch Lab:", np.round(tb_t - tb_g, 2), "| co giãn:", np.round(ti_le, 2))


if __name__ == "__main__":
    main()
