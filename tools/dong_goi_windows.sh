#!/usr/bin/env bash
# Đóng gói bản chạy độc lập Windows x86_64 Release (.exe + .pck + Terrain3D DLL + ZIP) cho "Đua Bò 8 Núi · Tỉnh Mèo"
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="$ROOT/build/windows"
GODOT="$ROOT/tools/bin/godot"
ZIP_PATH="$OUT_DIR/DuaBo8Nui-Windows-x86_64.zip"

mkdir -p "$OUT_DIR"
rm -f "$OUT_DIR/DuaBo8Nui.exe" "$OUT_DIR/DuaBo8Nui.pck" "$OUT_DIR/DuaBo8Nui.console.exe" "$OUT_DIR"/*.dll "$ZIP_PATH"

echo "== Đóng gói Windows x86_64 Release -> $OUT_DIR/DuaBo8Nui.exe =="
"$GODOT" --headless --path "$ROOT/game" --export-release "Windows Desktop" "$OUT_DIR/DuaBo8Nui.exe"

# Đảm bảo DLL Terrain3D Windows nằm cùng thư mục với .exe
if [ ! -f "$OUT_DIR/libterrain.windows.release.x86_64.dll" ]; then
	cp "$ROOT/game/addons/terrain_3d/bin/libterrain.windows.release.x86_64.dll" "$OUT_DIR/"
fi

# Script fallback DirectX 12 cho máy Windows chưa có driver Vulkan mới
cat > "$OUT_DIR/Chay_DirectX12.bat" <<'EOF'
@echo off
cd /d "%~dp0"
start "" "%~dp0DuaBo8Nui.exe" --rendering-driver d3d12
EOF

cat > "$OUT_DIR/HUONG_DAN_CHAY_WINDOWS.txt" <<'EOF'
DUA BO 8 NUI - TINH MEO (Windows x86_64 Release)
================================================
1. Giai nen TOAN BO file trong goi .zip vao cung 1 thu muc (giu nguyen
   DuaBo8Nui.exe, DuaBo8Nui.pck va libterrain.windows.release.x86_64.dll cung nhau).
2. Click dup DuaBo8Nui.exe de choi (mac dinh Vulkan Forward+ sieu muot).
3. Neu may bao loi Vulkan / driver cu, hay click dup Chay_DirectX12.bat de chay bang DirectX 12.

PHIM NHANH TRONG GAME:
- ENTER         : Vao Dua 2 Vong Ngay
- F (tu Sanh)   : Tu tay dat doi bo tu Chuong ra San dau
- W A S D       : Dieu khien bo / di bo / dat bo
- SPACE / Click : Thuc xa-lul / danh gay
- TAB           : An / Hien tro chuot xoay 360 do (Giu ALT de tam hien tro bam HUD)
- F1 / F2 / F3  : Do hoa Thap / Trung binh / Cao (bat SSR phan chieu bun nuoc)
- F10 / F11     : Doi FSR2 <-> Native 1080p / Bat tat AMD CAS
- 1 / 2 / 3     : Doi buoi Sang / Trua / Chieu Vang
- V / C         : Goc nhin thu 1 <-> thu 3 / Doi goc may dien anh
- ESC           : Ve Sanh / Hien tro chuot
EOF

echo "== Nén gói phát hành Windows (.zip) -> $ZIP_PATH =="
(cd "$OUT_DIR" && zip -q -1 "$ZIP_PATH" DuaBo8Nui.exe DuaBo8Nui.pck libterrain.windows.release.x86_64.dll Chay_DirectX12.bat HUONG_DAN_CHAY_WINDOWS.txt)

echo "== Hoàn tất đóng gói Windows x86_64 =="
ls -lh "$OUT_DIR"
