"""APK nachpacken: Texturen verdichten (Godot legt sie unverdichtet ab), dann ausrichten und signieren.
Aufruf: pack_apk.py EIN.apk AUS.apk BUILD_TOOLS   Schluessel: GODOT_ANDROID_KEYSTORE_RELEASE_PATH/_USER/_PASSWORD"""
import os, subprocess, sys, tempfile, zipfile, zlib
SRC, DST, BT = sys.argv[1:4]
E = os.environ; KEY, USER, PW = (E['GODOT_ANDROID_KEYSTORE_RELEASE_' + k] for k in ('PATH', 'USER', 'PASSWORD'))
def gain(b): return len(zlib.compress(b, 6)) < len(b) * .9
with tempfile.TemporaryDirectory() as t, zipfile.ZipFile(SRC) as zi:
    raw = os.path.join(t, 'a.apk'); al = os.path.join(t, 'b.apk')
    seen = set()
    with zipfile.ZipFile(raw, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as zo:
        for i in zi.infolist():
            if i.filename.startswith('META-INF/') and i.filename.rsplit('.', 1)[-1] in ('RSA', 'SF', 'MF', 'EC', 'DSA'): continue      # alte Signatur
            if i.filename in seen: raise SystemExit('doppelt: ' + i.filename)
            seen.add(i.filename); b = zi.read(i)
            n = zipfile.ZipInfo(i.filename, (1981, 1, 1, 1, 1, 2)); n.external_attr = i.external_attr
            # resources.arsc muss unverdichtet bleiben; Netze und Ton liest das Spiel sprunghaft, sie bleiben es auch
            squeeze = i.compress_type == zipfile.ZIP_DEFLATED or (i.filename.endswith(('.ctex', '.gdc', '.json', '.md', '.remap', '.import', '.gdshader')) and gain(b))
            n.compress_type = zipfile.ZIP_DEFLATED if squeeze and i.filename != 'resources.arsc' else zipfile.ZIP_STORED
            zo.writestr(n, b)
    subprocess.run([f'{BT}/zipalign', '-f', '-P', '16', '4', raw, al], check=True)
    env = {**E, 'APK_PW': PW}
    subprocess.run([f'{BT}/apksigner', 'sign', '--ks', KEY, '--ks-key-alias', USER, '--ks-pass', 'env:APK_PW', '--v4-signing-enabled', 'false', '--out', DST, al], check=True, env=env)
    subprocess.run([f'{BT}/apksigner', 'verify', '--min-sdk-version', '24', DST], check=True, env=env)
    subprocess.run([f'{BT}/zipalign', '-c', '-P', '16', '4', DST], check=True)
print(f'{SRC}: {os.path.getsize(SRC) / 1e6:.1f} MB -> {DST}: {os.path.getsize(DST) / 1e6:.1f} MB')
