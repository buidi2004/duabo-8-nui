#!/usr/bin/env bash
# Bộ công cụ NHẸ (không Blender) cho dự án "Đua Bò Bảy Núi - An Giang"
# Linux Mint 22.3 / GTX 1650 4GB. Portable, không cần sudo.
set -uo pipefail
cd "$(dirname "$0")"
mkdir -p downloads bin addons

dl() { # url file
  if [ -f "downloads/$2" ]; then echo "[skip] $2"; else
    echo "[get ] $2"; wget -q -c -O "downloads/$2.part" "$1" && mv "downloads/$2.part" "downloads/$2"; fi
}

# 1) Engine + addon địa hình
dl "https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip" godot.zip
dl "https://github.com/TokisanGames/Terrain3D/releases/download/v1.1.0-stable/Terrain3D_v1.1.0-stable.zip" terrain3d.zip
# 2) Model bò / con vật (Dust3D ~ nặn khối + tự rig, rất nhẹ)
dl "https://github.com/huxingyi/dust3d/releases/download/1.1.6/dust3d-1.1.6.AppImage" dust3d.AppImage
# 3) Nhân vật người (MakeHuman 1.3 chạy bằng Python/PyQt5 có sẵn)
dl "https://github.com/makehumancommunity/makehuman/archive/refs/tags/v1.3.0.tar.gz" makehuman.tar.gz
# 4) Texture PBR thủ tục + vẽ tay
dl "https://github.com/RodZill4/material-maker/releases/download/1.8/material_maker_1_8_linux.tar.gz" material_maker.tar.gz
dl "https://download.kde.org/stable/krita/6.0.5/krita-6.0.5-x86_64.AppImage" krita.AppImage

echo "== Giải nén"
[ -x bin/godot ] || { unzip -oq downloads/godot.zip -d bin/ && mv bin/Godot_v*_linux.x86_64 bin/godot; }
[ -d addons/terrain3d_pkg ] || unzip -oq downloads/terrain3d.zip -d addons/terrain3d_pkg
[ -x bin/dust3d.AppImage ] || { cp downloads/dust3d.AppImage bin/ && chmod +x bin/dust3d.AppImage; }
[ -x bin/krita.AppImage ] || { cp downloads/krita.AppImage bin/ && chmod +x bin/krita.AppImage; }
[ -d bin/material_maker ] || { mkdir -p bin/material_maker && tar -xzf downloads/material_maker.tar.gz -C bin/material_maker --strip-components=1; }
[ -d bin/makehuman ] || { mkdir -p bin/makehuman && tar -xzf downloads/makehuman.tar.gz -C bin/makehuman --strip-components=1; }

# 5) Sculpt chi tiết nhẹ: SculptGL (chạy trong trình duyệt, offline)
[ -d bin/sculptgl ] || git clone -q --depth 1 -b gh-pages https://github.com/stephomi/sculptgl.git bin/sculptgl \
  || git clone -q --depth 1 https://github.com/stephomi/sculptgl.git bin/sculptgl

# 6) Wings 3D (model nhà, chùa, bừa, ách...) qua Flatpak user, không cần sudo
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user -y --noninteractive flathub com.wings3d.WINGS || echo "[warn] Wings3D flatpak lỗi"

echo "== XONG"
du -sh downloads bin addons
