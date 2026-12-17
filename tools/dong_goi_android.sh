#!/usr/bin/env bash
# Đóng gói APK Release arm64-v8a (Vulkan Mobile TBDR FP16 + ASTC + Scale 0.72x + PSSM 2-Splits + 0 MSAA) tối ưu 60 FPS cho Samsung Galaxy Note 20 Ultra
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="$ROOT/build/android"
APK="$OUT_DIR/DuaBo8Nui_Note20U_arm64.apk"
GODOT="$ROOT/tools/bin/godot"

export JAVA_HOME="/usr/lib/jvm/java-17-openjdk-amd64"
export PATH="$JAVA_HOME/bin:/opt/android-sdk/platform-tools:$PATH"

mkdir -p "$OUT_DIR"
rm -f "$APK" "$APK.idsig"

echo "== [1/3] Xuất APK Android Release arm64-v8a -> $APK =="
"$GODOT" --headless --path "$ROOT/game" --export-release "Android Note 20 Ultra" "$APK"

echo "== [2/3] Kiểm tra chữ ký APK (apksigner) =="
APKSIGNER="$(ls -1 /opt/android-sdk/build-tools/*/apksigner 2>/dev/null | sort -V | tail -n 1 || true)"
if [ -n "$APKSIGNER" ]; then
    "$APKSIGNER" verify --print-certs "$APK"
fi

echo "== [3/3] Kiểm tra thư viện native & dung lượng APK =="
ls -lh "$APK"
unzip -l "$APK" | grep -E 'lib/arm64-v8a/.*\.so$' || true
echo "== Hoàn tất! Cài lên Samsung Note 20 Ultra bằng lệnh: adb install -r \"$APK\" =="
