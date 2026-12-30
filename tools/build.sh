#!/bin/bash
# Baut Spielwelt, Spiel und RPM.  Voraussetzungen: python3, curl, unzip, rpmbuild (dnf install rpm-build)
#   tools/build.sh          alles
#   tools/build.sh rpm      nur Export + RPM (Welt vorhanden)
#   VOICE=1 tools/build.sh  zusaetzlich Ansagen und Geraeusche neu erzeugen
set -euo pipefail
cd "$(dirname "$0")/.."; ROOT=$PWD
VER=4.5.1; REL=https://github.com/godotengine/godot/releases/download/$VER-stable
C=$ROOT/build/cache; mkdir -p "$C" dist game/world game/ground
GODOT=${GODOT:-$C/Godot_v$VER-stable_linux.x86_64}
[ -x "$GODOT" ] || { curl -fL -o "$C/g.zip" "$REL/Godot_v$VER-stable_linux.x86_64.zip"; unzip -qo "$C/g.zip" -d "$C"; }
T=${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$VER.stable
[ -f "$T/linux_release.x86_64" ] || { mkdir -p "$T"; curl -fL -o "$C/t.tpz" "$REL/Godot_v$VER-stable_export_templates.tpz"; unzip -qoj "$C/t.tpz" templates/linux_release.x86_64 templates/version.txt -d "$T"; }
if [ "${1:-all}" != rpm ]; then
  PY=${PYTHON:-$C/venv/bin/python}
  [ -x "$PY" ] || { python3 -m venv "$C/venv"; "$PY" -m pip -q install -r tools/requirements.txt; }
  if [ -n "${VOICE:-}" ]; then
    mkdir -p "$C/voice"; curl -fL https://github.com/rhasspy/piper/releases/download/v0.0.2/voice-de-kerstin-low.tar.gz | tar xz -C "$C/voice"
    "$PY" tools/build_audio.py fx; "$PY" tools/build_audio.py speech "$C/voice/de-kerstin-low.onnx"; "$PY" tools/make_textures.py
  fi
  "$PY" tools/build_world.py
  U6_WORLD=$ROOT/build/world "$GODOT" --headless --path game -s import_world.gd
fi
"$GODOT" --headless --path game --import
"$GODOT" --headless --path game -- --selftest & ST=$!
XDG_DATA_HOME=$(mktemp -d) "$GODOT" --headless --fixed-fps 60 --path game -s "$ROOT/tools/keytest.gd"      # Tastatureingaben
wait $ST
rm -rf build/export; mkdir -p build/export
"$GODOT" --headless --path game --export-release Linux "$ROOT/build/export/u6-stadtbahnsimulator"
VERSION=$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot)
rpmbuild -bb packaging/u6-stadtbahnsimulator.spec --target x86_64 --define "_topdir $ROOT/build/rpm" --define "u6src $ROOT" --define "u6ver $VERSION"
rm -f dist/u6-stadtbahnsimulator-*.rpm; cp build/rpm/RPMS/x86_64/*.rpm dist/; ls -la dist
