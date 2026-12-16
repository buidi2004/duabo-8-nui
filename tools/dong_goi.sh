#!/usr/bin/env bash
# Đóng gói bản chạy độc lập (Linux x86_64 Release) cho "Đua Bò 8 Núi · Tỉnh Mèo"
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="$ROOT/build/linux"
GODOT="$ROOT/tools/bin/godot"

mkdir -p "$OUT_DIR"
rm -f "$OUT_DIR/DuaBo8Nui.x86_64" "$OUT_DIR/DuaBo8Nui.pck" "$OUT_DIR/DuaBo8Nui.sh"

echo "== Đóng gói Linux x86_64 Release -> $OUT_DIR/DuaBo8Nui.x86_64 =="
"$GODOT" --headless --path "$ROOT/game" --export-release "Linux x86_64" "$OUT_DIR/DuaBo8Nui.x86_64"

chmod +x "$OUT_DIR/DuaBo8Nui.x86_64"

cat > "$OUT_DIR/chay_game.sh" <<'EOF'
#!/usr/bin/env bash
DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"
exec "$DIR/DuaBo8Nui.x86_64" "$@"
EOF
chmod +x "$OUT_DIR/chay_game.sh"

echo "== Hoàn tất đóng gói =="
ls -lh "$OUT_DIR"
