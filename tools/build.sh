#!/bin/bash
# Baut Spielwelt, Spiel, RPM (Fedora) und APK (Android).
#   tools/build.sh          Welt, Tests, RPM       braucht python3, curl, unzip, rpmbuild (dnf install rpm-build)
#   tools/build.sh rpm      nur Tests + RPM        (Welt vorhanden)
#   tools/build.sh apk      nur Tests + APK        (Welt vorhanden) braucht Java 17+ und das Android-SDK (build-tools, platform-tools)
#   VOICE=1 tools/build.sh  zusaetzlich Ansagen und Geraeusche neu erzeugen
# APK: ANDROID_HOME und JAVA_HOME zeigen auf SDK und Java. Ohne GODOT_ANDROID_KEYSTORE_RELEASE_PATH/_USER/_PASSWORD wird
# einmalig ein eigener Signaturschluessel angelegt; er gehoert nicht ins Repository, und Updates brauchen denselben Schluessel.
set -euo pipefail
cd "$(dirname "$0")/.."; ROOT=$PWD; MODE=${1:-all}
VER=4.5.1; REL=https://github.com/godotengine/godot/releases/download/$VER-stable
C=$ROOT/build/cache; mkdir -p "$C" dist game/world game/ground
GODOT=${GODOT:-$C/Godot_v$VER-stable_linux.x86_64}
[ -x "$GODOT" ] || { curl -fL -o "$C/g.zip" "$REL/Godot_v$VER-stable_linux.x86_64.zip"; unzip -qo "$C/g.zip" -d "$C"; }
T=${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$VER.stable
TPL=linux_release.x86_64; [ "$MODE" != apk ] || TPL=android_release.apk
[ -f "$T/$TPL" ] || { mkdir -p "$T"; curl -fL -o "$C/t.tpz" "$REL/Godot_v$VER-stable_export_templates.tpz"; unzip -qoj "$C/t.tpz" "templates/$TPL" templates/version.txt -d "$T"; }
if [ "$MODE" = all ]; then
  PY=${PYTHON:-$C/venv/bin/python}
  [ -x "$PY" ] || { python3 -m venv "$C/venv"; "$PY" -m pip -q install -r tools/requirements.txt; }
  if [ -n "${VOICE:-}" ]; then
    mkdir -p "$C/voice"; curl -fL https://github.com/rhasspy/piper/releases/download/v0.0.2/voice-de-kerstin-low.tar.gz | tar xz -C "$C/voice"
    "$PY" tools/build_audio.py fx; "$PY" tools/build_audio.py speech "$C/voice/de-kerstin-low.onnx"; "$PY" tools/make_textures.py
  fi
  "$PY" tools/build_world.py
  U6_WORLD=$ROOT/build/world "$GODOT" --headless --path game -s import_world.gd
fi
cp packaging/LIZENZEN.md game/data/LIZENZEN.md
"$GODOT" --headless --path game --import
# Tests: Fahrsimulation, Tastatur, Touch-Bedienung. Auch Skriptfehler gelten als durchgefallen
L=$(mktemp -d); trap 'rm -rf "$L"' EXIT
"$GODOT" --headless --path game -- --selftest > "$L/selbsttest" 2>&1 & P1=$!
XDG_DATA_HOME=$L/k "$GODOT" --headless --fixed-fps 60 --path game -s "$ROOT/tools/keytest.gd" > "$L/tastatur" 2>&1 & P2=$!
XDG_DATA_HOME=$L/t "$GODOT" --headless --fixed-fps 60 --path game -s "$ROOT/tools/touchtest.gd" -- --touch --dpi=280 > "$L/touch" 2>&1 & P3=$!
OK=1; for p in $P1 $P2 $P3; do wait $p || OK=0; done
for t in selbsttest tastatur touch; do
  grep -E "BESTANDEN|FEHLER" "$L/$t" || OK=0
  if grep -A4 "SCRIPT ERROR" "$L/$t"; then OK=0; fi
done
[ $OK = 1 ] || { echo "Tests nicht bestanden" >&2; exit 1; }
VERSION=$(sed -n 's/^config\/version="\(.*\)"/\1/p' game/project.godot)
if [ "$MODE" = apk ]; then
  grep -q "^version/name=\"$VERSION\"" game/export_presets.cfg || { echo "version/name in game/export_presets.cfg passt nicht zu $VERSION" >&2; exit 1; }
  SDK=${ANDROID_HOME:-$HOME/Android/Sdk}; BT=$(ls -d "$SDK"/build-tools/*/ | sort -V | tail -1); BT=${BT%/}
  JAVA=${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")}
  if [ -z "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ]; then
    K=${XDG_DATA_HOME:-$HOME/.local/share}/u6-android-schluessel
    if [ ! -f "$K/u6-android.keystore" ]; then
      (umask 077; mkdir -p "$K"; head -c 18 /dev/urandom | base64 | tr -dc A-Za-z0-9 > "$K/passwort.txt"
      PW=$(cat "$K/passwort.txt") "$JAVA/bin/keytool" -genkeypair -keystore "$K/u6-android.keystore" -storetype PKCS12 -alias u6 -keyalg RSA -keysize 3072 -validity 18000 -storepass:env PW -dname "CN=U6 Stadtbahnsimulator")
    fi
    export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$K/u6-android.keystore GODOT_ANDROID_KEYSTORE_RELEASE_USER=u6 GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
    GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$(cat "$K/passwort.txt")
  fi
  mkdir -p "$L/cfg/godot" build/android       # eigene Editor-Einstellungen, die des Nutzers bleiben unberuehrt
  printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\nexport/android/java_sdk_path = "%s"\nexport/android/android_sdk_path = "%s"\nexport/android/shutdown_adb_on_exit = false\n' "$JAVA" "$SDK" > "$L/cfg/godot/editor_settings-${VER%.*}.tres"
  rm -f build/android/roh.apk dist/u6-stadtbahn-*.apk
  XDG_CONFIG_HOME=$L/cfg "$GODOT" --headless --path game --export-release Android "$ROOT/build/android/roh.apk"
  python3 tools/pack_apk.py build/android/roh.apk "dist/u6-stadtbahn-$VERSION.apk" "$BT"
else
  rm -rf build/export; mkdir -p build/export
  "$GODOT" --headless --path game --export-release Linux "$ROOT/build/export/u6-stadtbahnsimulator"
  rpmbuild -bb packaging/u6-stadtbahnsimulator.spec --target x86_64 --define "_topdir $ROOT/build/rpm" --define "u6src $ROOT" --define "u6ver $VERSION"
  rm -f dist/u6-stadtbahnsimulator-*.rpm; cp build/rpm/RPMS/x86_64/*.rpm dist/
fi
ls -la dist
