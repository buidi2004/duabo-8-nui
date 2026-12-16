#!/usr/bin/env bash
# Mở công cụ: ./tools/mo.sh godot|dust3d|makehuman|sculptgl|material|krita|wings
T="$(cd "$(dirname "$0")" && pwd)"
case "${1:-}" in
  godot)     exec "$T/bin/godot" --path "$T/../game" -e ;;
  demo)      exec "$T/bin/godot" --path "$T/../game" res://thu_tuc/san_dua_bay_nui.tscn ;;
  dust3d)    exec "$T/bin/dust3d.AppImage" ;;
  makehuman) cd "$T/bin/makehuman/makehuman" && exec "$T/bin/mh_venv/bin/python" makehuman.py ;;
  sculptgl)  cd "$T/bin/sculptgl/app" && (python3 -m http.server 8765 >/dev/null 2>&1 &) && sleep 1 && exec xdg-open http://localhost:8765 ;;
  material)  exec "$T"/bin/material_maker/material_maker*.x86_64 ;;
  krita)     exec "$T/bin/krita.AppImage" ;;
  wings)     exec flatpak run --user com.wings3d.WINGS ;;
  *) echo "Dùng: $0 demo|godot|dust3d|makehuman|sculptgl|material|krita|wings" ;;
esac
