#!/usr/bin/env bash
# Đóng gói APK Release arm64-v8a (Vulkan Mobile TBDR FP16 + ASTC 3 tầng + Android-only Mip 0 Stripper + Scale 0.72x + PSSM 2-Splits + 0 MSAA) tối ưu 60+ FPS cho Samsung Galaxy Note 20 Ultra
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="$ROOT/build/android"
APK="$OUT_DIR/DuaBo8Nui_Note20U_arm64.apk"
GODOT="$ROOT/tools/bin/godot"
PRESETS="$ROOT/game/export_presets.cfg"
KS="$(awk -F'"' '/^keystore\/release=/{print $2; exit}' "$PRESETS")"
KS_ALIAS="$(awk -F'"' '/^keystore\/release_user=/{print $2; exit}' "$PRESETS")"
KS_PASS="$(awk -F'"' '/^keystore\/release_password=/{print $2; exit}' "$PRESETS")"

export JAVA_HOME="/usr/lib/jvm/java-17-openjdk-amd64"
export PATH="$JAVA_HOME/bin:/opt/android-sdk/platform-tools:$PATH"

BUILD_TOOLS_DIR="$(ls -1d /opt/android-sdk/build-tools/* 2>/dev/null | sort -V | tail -n 1 || true)"
ZIPALIGN="$BUILD_TOOLS_DIR/zipalign"
APKSIGNER="$BUILD_TOOLS_DIR/apksigner"

mkdir -p "$OUT_DIR"
rm -f "$APK" "$APK.idsig" "$APK.aligned"

echo "== [1/4] Xuất APK Android Release arm64-v8a -> $APK =="
"$GODOT" --headless --path "$ROOT/game" --export-release "Android Note 20 Ultra" "$APK"

echo "== [2/4] Cắt Mip 0 thừa riêng trong APK Android (0 ảnh hưởng bản PC Forward+) =="
python3 "$ROOT/tools/cat_mip0_android.py" "$APK"

echo "== [3/4] Căn chỉnh trang 4096B (zipalign -p 4) & ký lại Release APK (apksigner) =="
"$ZIPALIGN" -p -f 4 "$APK" "$APK.aligned"
mv -f "$APK.aligned" "$APK"
"$APKSIGNER" sign --ks "$KS" --ks-key-alias "$KS_ALIAS" --ks-pass "pass:$KS_PASS" --key-pass "pass:$KS_PASS" "$APK"
"$ZIPALIGN" -c 4 "$APK"
"$APKSIGNER" verify --print-certs "$APK"

echo "== [4/4] Kiểm tra thư viện native & dung lượng APK =="
ls -lh "$APK"
unzip -l "$APK" | grep -E 'lib/arm64-v8a/.*\.so$' || true
echo "== Hoàn tất! Cài lên Samsung Note 20 Ultra bằng lệnh: adb install -r \"$APK\" =="
