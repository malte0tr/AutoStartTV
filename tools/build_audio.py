"""Ansagen und Betriebsgeraeusche -> game/audio/*.wav, game/data/ansagen.json

Die Ansagen folgen dem Aufbau der SSB-Haltestellenansagen (Name - Umstieg - Ausstiegsseite nur links),
gesprochen von der freien Piper-Stimme "Kerstin" (CC0). Es werden keine fremden Aufnahmen verwendet.
Alle Geraeusche werden hier berechnet."""
import json, os, sys, unicodedata, wave
import numpy as np
from scipy.signal import butter, fftconvolve, resample_poly, sosfilt
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game')
OUT = os.path.join(ROOT, 'audio'); os.makedirs(OUT, exist_ok=True)
SR = 22050; rng = np.random.default_rng(4); TAU = 2 * np.pi
def save(n, x, peak=.8):
    x = np.asarray(x, float); x = x - x.mean(); x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(f'{OUT}/{n}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo, hi], 'band', fs=SR, output='sos'), x)
def lp(x, f, o=2): return sosfilt(butter(o, f, 'low', fs=SR, output='sos'), x)
def t(d): return np.arange(int(round(d * SR))) / SR
def noise(d): return rng.normal(0, 1, int(round(d * SR)))
def loop(x, f=.25):
    """nahtlose Schleife: Ende gleichleistungs-ueberblendet auf den Anfang"""
    k = int(f * SR); a = np.linspace(0, 1, k); y = x[:-k].copy(); y[:k] = y[:k] * np.sqrt(a) + x[-k:] * np.sqrt(1 - a); return y
def tone(hz, d, amps, base_phase=True):
    """exakt periodische Schleife der Laenge d (alle Frequenzen auf ganze Perioden gerundet)"""
    n = int(round(d * SR)); q = np.arange(n) / n; x = np.zeros(n)
    for h, a in amps: x += a * np.sin(TAU * round(hz * h * d) * q + (rng.uniform(0, TAU) if base_phase else 0))
    return x

# ---------------------------------------------------------------- Ansagen: [(Sprechtext, Anzeigetext, Pause danach), ...]
U = 'bitte umsteigen.'
Z = {'53': 'dreiundfünfzig', '90': 'neunzig', '91': 'einundneunzig', '501': 'fünfhundert-eins', '502': 'fünfhundert-zwei', '503': 'fünfhundert-drei', '504': 'fünfhundert-vier',
     '635': 'sechshundertfünfunddreißig', '638': 'sechshundertachtunddreißig', 'U13': 'U dreizehn'}
def P(txt, pause=.5):           # Anzeigetext -> (Sprechtext, Anzeigetext, Pause danach)
    say = txt
    for k in sorted(Z, key=len, reverse=True): say = say.replace(k, Z[k])
    return say, txt, pause
def N(txt, say=None): return say or txt, txt, .5
END = [P('Bitte aussteigen.', .35), P('Diese Fahrt endet hier.')]
ANS = {
 'gerlingen': [N('Gerlingen.'), P('Zu den Linien 635 und 638 ' + U), P('Bitte links aussteigen.')],
 'siedlung': [N('Gerlingen, Siedlung.'), P('Zur Linie 635 ' + U)],
 'breitwiesen': [N('Breitwiesen.')],
 'giebel': [N('Giebel.'), P('Zur Linie 90 ' + U)],
 'salamanderweg': [N('Salamanderweg.'), P('An der Haltestelle Ernst-Reuter-Platz besteht Anschluss zur Linie 90.')],
 'bergheimer_hof': [N('Bergheimer Hof.')],
 'wolfbusch': [N('Wolfbusch.')],
 'rastatter': [N('Rastatter Straße.')],
 'loewenmarkt': [N('Weilimdorf, Löwen-Markt.', 'Weilimdorf, Löwenmarkt.'), P('Zur Linie 90 ' + U)],
 'landauer': [N('Landauer Straße.')],
 'pfostenwaeldle': [N('Feuerbach, Pfostenwäldle.'), P('Zur Linie U13 ' + U)],
 'sportpark': [N('Sportpark Feuerbach.')],
 'foehrich': [N('Föhrich.'), P('Zur Linie 91 ' + U)],
 'wgp': [N('Wilhelm-Geiger-Platz.'), P('Zur Linie 91 ' + U)],
 'feuerbach_bf': [N('Feuerbach Bahnhof.', 'Feuerbach, Bahnhof.'), P('Zur S-Bahn und zu den Linien 53, 91, 501, 502, 503 und 504 ' + U)],
 'end_gerlingen': [N('Endhaltestelle Gerlingen.', 'Endhaltestelle, Gerlingen.'), P('Zu den Linien 635 und 638 ' + U, 1.2)] + END,
 'end_feuerbach_bf': [N('Endhaltestelle Feuerbach Bahnhof.', 'Endhaltestelle, Feuerbach, Bahnhof.'), P('Zur S-Bahn und zu den Linien 53, 91, 501, 502, 503 und 504 ' + U, 1.0)] + END + [P('Zur Weiterfahrt in Richtung Stadtmitte nutzen Sie bitte die S-Bahnen.')],
 'verzoegerung': [N('Sehr geehrte Fahrgäste,', 'Sehr geehrte Fahrgäste.'), N('unsere Weiterfahrt verzögert sich um wenige Minuten.', 'Unsere Weiterfahrt verzögert sich um wenige Minuten.'), N('Wir bitten um Ihr Verständnis.')],
 'zurueck': [N('Bitte zurückbleiben.')],
 'abstellung': [P('Bitte aussteigen,', .15), P('dieser Zug fährt in die Abstellung.')]}
PLAIN = ('verzoegerung', 'zurueck', 'abstellung')
# Englisch: eigene Stimme, laeuft im Spiel direkt nach der deutschen Ansage. Namen in englischer Lautumschrift
EN_NAME = {'Feuerbach Bahnhof': 'Foyerbach Bahn-hohf', '53': 'fifty-three', '91': 'ninety-one', '501': 'five oh one', '502': 'five oh two', '503': 'five oh three', '504': 'five oh four'}
EN_LINES = 'Please change here for S-Bahn trains and for lines 53, 91, 501, 502, 503 and 504.'
EN = {
 'en_feuerbach_bf': ['This is Feuerbach Bahnhof.', EN_LINES],
 'en_end_feuerbach_bf': ['This is Feuerbach Bahnhof, the final stop.', EN_LINES, 'All passengers, please leave the train. This service terminates here.', 'To continue towards the city centre, please use the S-Bahn.']}
def speech_en(voice):
    from piper import PiperVoice, SynthesisConfig
    v = PiperVoice.load(voice); assert v.config.sample_rate == SR
    for k, parts in EN.items():
        x = [np.zeros(int(.6 * SR))]
        for a in parts:
            for b in sorted(EN_NAME, key=len, reverse=True): a = a.replace(b, EN_NAME[b])
            y = np.concatenate([q.audio_float_array for q in v.synthesize(a, SynthesisConfig(length_scale=1.1, noise_scale=.5, noise_w_scale=.6))])
            y = bp(y, 85, 7600, 1); x += [y / np.sqrt(np.mean(y[np.abs(y) > .05 * np.abs(y).max()] ** 2)), np.zeros(int(.45 * SR))]
        x = np.concatenate(x); save(k, np.tanh(x * .2), .9); print(k, round(len(x) / SR, 2), 's', flush=True)
def speech(voice, asr=None, only=None):
    """Je Textteil mehrere Sprechproben. Mit asr (Ordner sherpa-onnx-whisper-small) gewinnt die am besten
    erkannte Probe, sonst die mittlere Laenge."""
    import difflib, re
    from piper import PiperVoice, SynthesisConfig
    v = PiperVoice.load(voice); sr = v.config.sample_rate; rec = None
    if asr:
        import sherpa_onnx
        r_ = sherpa_onnx.OfflineRecognizer.from_whisper(encoder=asr + '/small-encoder.int8.onnx', decoder=asr + '/small-decoder.int8.onnx', tokens=asr + '/small-tokens.txt', language='de', num_threads=1)
        def rec(x):
            q = r_.create_stream(); q.accept_waveform(16000, np.concatenate([np.zeros(5000), x, np.zeros(9000)]).astype('f')); r_.decode_stream(q); return q.result.text
    def P2(s):
        for k in sorted(Z, key=lambda k: -len(Z[k])): s = s.replace(Z[k].lower(), k.lower())
        return s
    norm = lambda s: re.sub('[^a-zäöüß0-9]', '', P2(s.lower()))
    def synth(s, ls, carrier):
        cfg = SynthesisConfig(length_scale=ls, noise_scale=.45, noise_w_scale=.5); txt = 'Wir fahren jetzt weiter nach, ' + s if carrier else s
        # NFC: espeak liefert "c"+Cedille, das Modell kennt nur das zusammengesetzte "ç"
        ph = [list(unicodedata.normalize('NFC', ''.join(q)).replace('hˌalt', 'hˌɑːlt').replace('hˈalt', 'hˈɑːlt')) for q in v.phonemize(txt)]      # sonst klingt "halt" wie "heit"
        miss = {c for q in ph for c in q if c not in v.config.phoneme_id_map}; assert not miss, miss
        y = [v.phoneme_ids_to_audio(v.phonemes_to_ids(q), cfg) for q in ph]
        y = np.concatenate([a[0] if isinstance(a, tuple) else a for a in y])
        full = y
        if carrier:             # an der Kommapause trennen
            w = 160; e = np.sqrt(np.mean(y[:len(y) // w * w].reshape(-1, w) ** 2, 1)); q = e < .02 * e.max(); best = (0, 0); i = int(.9 * sr / w)
            while i < len(q) - 25:
                j = i
                while j < len(q) and q[j]: j += 1
                if j - i > best[0]: best = (j - i, j)
                i = max(j, i + 1)
            if best[0] < 4: return None
            y = y[max(0, best[1] * w - 400):]
        g = np.abs(y) > .015 * np.abs(y).max()
        return y[max(0, np.argmax(g) - 300):len(g) - np.argmax(g[::-1]) + 900], full
    def hf(y):                  # 20-ms-Rahmen: Pegel, Zischanteil
        h = sosfilt(butter(4, 2600, 'high', fs=sr, output='sos'), y); f = lambda q: np.sqrt((q[:len(q) // 320 * 320].reshape(-1, 320) ** 2).mean(1)); return f(y), f(h)
    def ich_laut():
        """[ç] derselben Stimme aus "nicht": das Modell verschluckt ihn am Satzende"""
        best = np.zeros(0)
        for _ in range(8):
            y = synth('Ich möchte nicht, wirklich wichtig.', 1.25, False)[0]; r, h = hf(y); q = (h > .012) & (h > .55 * r); i = 0
            while i < len(q):
                j = i
                while j < len(q) and q[j]: j += 1
                if (j - i) * 320 > len(best) and j - i < 12: best = y[i * 320:j * 320]
                i = max(j, i + 1)
        return best
    def add_ich(y):
        r, h = hf(y)
        if ((h > .012) & (h > .55 * r))[-12:].sum() >= 3: return y
        c = ich_laut(); print('   ich-Laut ergaenzt', round(len(c) / sr, 3), 's', flush=True); on = np.nonzero(r > .12 * r.max())[0][-1] * 320 + 160
        y = y[:on].copy(); k = int(.03 * sr); a = np.linspace(0, 1, k); c = c * .16 * r.max() / np.sqrt((c ** 2).mean()); c[-k * 2:] *= np.linspace(1, 0, k * 2)
        y[-k:] = y[-k:] * (1 - a) + c[:k] * a; return np.concatenate([y, c[k:], np.zeros(600)])
    def say(s):
        takes = []
        for ls in (1.08, 1.16, 1.25) * (6 if rec else 2):
            for carrier in (len(s) < 24 and 'itte' not in s,):       # Einzelnamen nur im Satz: allein verschluckt das Modell sie
                r = synth(s, ls, carrier)
                if r is None or len(r[0]) < .45 * sr: continue
                y, full = r; score = 0
                if rec:         # Trägersatz als Ganzes erkennen, nur das Ende vergleichen
                    a, b = norm(s), norm(rec(full)); score = difflib.SequenceMatcher(None, a, b[-len(a):] if carrier else b).ratio()
                takes.append((score, len(y), y))
                if score >= .999: break
            if takes and takes[-1][0] >= .999: break
        if not rec: takes.sort(key=lambda q: q[1]); x = takes[len(takes) // 2]
        else: x = max(takes, key=lambda q: q[0])
        print('   %.2f' % x[0], s, flush=True); x = add_ich(x[2]) if s.endswith('ich.') else x[2]
        x = resample_poly(x, 1410, 1000)        # 16 -> 22,05 kHz, dabei gut 2 % tiefer
        x = bp(x, 85, 7600, 1); k = int(.012 * SR); x[:k] *= np.linspace(0, 1, k); x[-k:] *= np.linspace(1, 0, k)
        return x / np.sqrt(np.mean(x[np.abs(x) > .05 * np.abs(x).max()] ** 2))
    for k, parts in ANS.items():
        if only and k not in only: continue
        x = np.concatenate([np.concatenate([say(a), np.zeros(int(q * SR))]) for a, _, q in parts])
        if k == 'abstellung': x = np.concatenate([jingle() * 4.2, x])
        save(k if k in PLAIN else 'ans_' + k, np.tanh(x * .2), .9); print(k, round(len(x) / SR, 2), 's', flush=True)
json.dump({(k if k in PLAIN else 'ans_' + k): ' '.join(b for _, b, _ in p) for k, p in ANS.items()} | {k: ' '.join(p) for k, p in EN.items()}, open(os.path.join(ROOT, 'data', 'ansagen.json'), 'w'), ensure_ascii=False, indent=1)

# ---------------------------------------------------------------- Jingle und Abfahrtsmelodie (eigene Kompositionen)
def bell(f, d, dec=3.2):        # weicher Glockenton
    q = t(d); return sum(a * np.exp(-q * dec * r) * np.sin(TAU * f * h * q) for h, a, r in ((1, 1, 1), (2, .42, 1.5), (3, .16, 2.2), (4.02, .10, 3.4))) * np.minimum(1, q * 220)
def tune(notes, beat, tail, dec=3.2):   # [(Schlag, MIDI-Ton, Lautstaerke)]
    x = np.zeros(int((max(b for b, _, _ in notes) * beat + tail) * SR) + 2)
    for b, m, a in notes: y = bell(440 * 2 ** ((m - 69) / 12), tail, dec) * a; i = int(b * beat * SR); x[i:i + len(y)] += y[:len(x) - i]
    for d, g in ((.11, .28), (.23, .16)): k = int(d * SR); x[k:] += x[:-k] * g      # kleiner Raumklang
    return x / np.abs(x).max()
def jingle(): return tune([(0, 67, .8), (1, 72, .8), (2, 76, .85), (3, 79, .95), (4.5, 76, .6), (4.5, 84, .75), (4.5, 72, .5)], .19, 1.35, 2.6)
def melody():
    lead = [(0, 74), (.5, 78), (1, 81), (1.5, 86), (2.5, 85), (3, 81), (4, 79), (4.5, 83), (5, 86), (5.5, 88), (6.5, 86), (7, 83), (8, 81), (8.5, 78), (9, 81), (9.5, 85), (10, 88), (11, 86), (12, 90)]
    bass = [(0, 50, 57), (2, 57, 61), (4, 55, 62), (6, 52, 59), (8, 50, 57), (10, 57, 64), (12, 62, 66)]
    return tune([(b, m, .8) for b, m in lead] + [(b, m, .42) for b, *c in bass for m in c] + [(b + 1, c[1] + 12, .22) for b, *c in bass[:-1]], .42, 1.6, 2.3)
# ---------------------------------------------------------------- Geraeusche
def modes(d, fs, dec, amps):
    q = t(d); return sum(a * np.exp(-q * r) * np.sin(TAU * f * q + rng.uniform(0, 1)) for f, r, a in zip(fs, dec, amps))
def fx():
    # Fahrmotor + Getriebe: drei Lagen, im Spiel nach Geschwindigkeit ueberblendet und in der Tonhoehe gefuehrt
    save('motor_low', tone(110, 4, ((1, 1), (2, .7), (3, .45), (4, .25), (6, .2), (9, .1))) + .25 * loop(bp(noise(4.25), 60, 500)), .6)
    save('motor_mid', tone(230, 4, ((1, .7), (2, .8), (3, .35), (5, .3), (5.03, .25), (8, .12))) + .2 * loop(bp(noise(4.25), 200, 1200)), .6)
    save('motor_high', tone(420, 4, ((1, .5), (2, .8), (2.02, .5), (3, .35), (4, .25), (6, .1))) + .25 * loop(bp(noise(4.25), 400, 2600)), .5)
    save('inverter', tone(400, 2, ((1, .7), (2, .6), (3, .5), (5, .22), (7, .12))) * (1 + .12 * np.sin(TAU * 16 * np.arange(2 * SR) / (2 * SR))), .5)
    # Rollen: Fahrzeugkasten (tief), Schiene (mittel), Zischen (hoch), langsam moduliert
    n = noise(8.25); wob = 1 + .18 * np.sin(TAU * t(8.25) * .5) + .1 * np.sin(TAU * t(8.25) * 1.25)
    save('roll', loop((bp(n, 38, 140) * 2.2 + bp(n, 160, 520) + .28 * bp(n, 700, 1900)) * wob), .7)
    save('roll_hi', loop(bp(noise(6.25), 900, 5200) * (1 + .15 * np.sin(TAU * t(6.25) * .8))), .5)
    save('tunnel', loop(bp(noise(6.25), 55, 420) + .9 * bp(noise(6.25), 95, 150) + .3 * bp(noise(6.25), 500, 1500)), .6)
    save('wind', loop(lp(bp(noise(6.25), 250, 2600, 1), 1800) * (1 + .3 * np.sin(TAU * t(6.25) / 3))), .5)
    for i in range(3):          # Schienenstoss / Weiche: Doppelschlag eines Drehgestells
        def hit(g): return g * (modes(.4, (58 + 6 * i, 127, 240, 610), (22, 30, 45, 80), (1, .7, .35, .15)) + .5 * np.exp(-t(.4) * 90) * bp(noise(.4), 250, 2600))
        y = np.zeros(int(.6 * SR)); a = hit(1); y[:len(a)] += a; k = int(.13 * SR); y[k:k + len(a)] += hit(.8)[:len(y) - k]; save(f'joint{i}', y, .8)
    # Glocke: angeschlagene Schale mit Schwebung, zwei Schlaege
    b = modes(1.6, (1046, 1052, 2140, 2875, 3920, 5230), (3, 3.2, 5, 6.5, 9, 13), (1, .6, .7, .5, .35, .2)) + .5 * np.exp(-t(1.6) * 220) * noise(1.6)
    y = np.zeros(int(1.95 * SR)); y[:len(b)] += b; k = int(.33 * SR); y[k:k + len(b)] += .9 * b[:len(y) - k]; save('bell', y, .75)
    q = t(1.0); e = np.minimum(1, q * 30) * np.minimum(1, (1.0 - q) * 14)
    save('horn', lp(np.tanh(1.8 * (np.sin(TAU * 370 * q + .4 * np.sin(TAU * 370 * q)) + .9 * np.sin(TAU * 466 * q + .4 * np.sin(TAU * 466 * q)))), 3200) * e, .75)
    q = t(2.1); save('door_beep', lp(np.tanh(2 * np.sin(TAU * 1250 * q)), 4500) * np.clip(np.minimum((q * 3 % 1) * 60, (.5 - q * 3 % 1) * 60), 0, 1), .45)
    # Schwenkschiebetuer: Entriegeln, Antrieb, Endlage
    y = np.zeros(int(1.9 * SR)); c = modes(.25, (180, 420, 900, 1700), (30, 40, 60, 90), (1, .6, .5, .3)) + .4 * np.exp(-t(.25) * 70) * noise(.25)
    y[:len(c)] += .6 * c; q = t(1.35); run = (np.sin(TAU * np.cumsum(90 + 55 * np.sin(np.pi * q / 1.35)) / SR) * .35 + .35 * bp(noise(1.35), 300, 1600)) * np.minimum(1, q * 10) * np.minimum(1, (1.35 - q) * 6)
    k = int(.12 * SR); y[k:k + len(run)] += run; k = int(1.45 * SR); m = min(len(c), len(y) - k); y[k:k + m] += 1.1 * c[:m]; save('door_move', y, .65)
    q = t(3.0); save('squeal', loop(sum(a * np.sin(TAU * f * t(3.25) + 1.5 * np.sin(TAU * r * t(3.25))) for f, a, r in ((1830, 1, 6.3), (2710, .55, 4.1), (3960, .25, 7.7))) * (1 + .4 * np.sin(TAU * 3 * t(3.25))) + .8 * bp(noise(3.25), 1500, 4500)), .4)
    save('brake', loop(bp(noise(3.25), 350, 2200) * (1 + .35 * np.sin(TAU * 9 * t(3.25))) + .5 * bp(noise(3.25), 90, 240)), .5)
    save('brake_rel', bp(noise(.8), 1200, 7500) * np.exp(-t(.8) * 6) * np.minimum(1, t(.8) * 80), .45)
    save('magnet', modes(.6, (95, 210, 480, 1100), (9, 14, 22, 40), (1, .8, .5, .3)) + .3 * np.exp(-t(.6) * 25) * noise(.6), .8)
    save('compressor', tone(47, 2, ((1, .6), (2, 1), (3, .5), (4, .5), (6, .25), (9, .15))) + .35 * loop(bp(noise(2.25), 150, 900)), .5)
    save('hvac', loop(bp(noise(6.25), 70, 700, 1)) + tone(100, 6, ((1, .12), (2, .08))), .5)
    save('rain', loop(bp(noise(6.25), 1200, 8500, 1) + .25 * bp(noise(6.25), 200, 900)), .5)
    y = lp(noise(16.25), 420, 1) * .35 * (1 + .4 * np.sin(TAU * t(16.25) / 8))
    for _ in range(22):         # Vogelrufe: kurze Triller
        a, f0, c = rng.uniform(0, 14.5), rng.uniform(2600, 4600), rng.integers(2, 6); g = rng.uniform(.03, .13)
        for j in range(c):
            q = t(rng.uniform(.05, .11)); w = np.sin(np.pi * q / q[-1]) ** 2 * np.sin(TAU * np.cumsum(f0 + rng.uniform(-700, 900) * q / q[-1]) / SR) * g; i = int((a + j * .13) * SR); y[i:i + len(w)] += w
    save('ambience', loop(y), .5)
    y = lp(noise(16.25), 300, 1) * .35 * (1 + .3 * np.sin(TAU * t(16.25) / 8))      # Nacht: Grillen
    q = t(16.25); y += .05 * np.sin(TAU * 4300 * q) * (np.sin(TAU * 22 * q) > .2) * (np.sin(TAU * .75 * q) > .1); save('ambience_night', loop(y), .4)
    q = t(3.25); y = np.zeros(len(q))
    for _ in range(16): f0 = rng.uniform(110, 230); y += bp(np.sign(np.sin(TAU * f0 * q)) + noise(3.25) * .3, rng.uniform(300, 500), rng.uniform(900, 1700)) * np.clip(np.sin(TAU * rng.uniform(2, 5) * q + rng.uniform(0, 6)), 0, 1)
    save('crowd', loop(y), .4)
    save('click', modes(.08, (900, 2100, 3600), (70, 90, 120), (1, .7, .4)), .5)
    q = t(.55); save('warn', np.sin(TAU * 700 * q) * ((q * 5.4) % 1 < .55) * np.minimum(1, (.55 - q) * 40), .5)
def tones(): save('melodie', melody(), .75)
if __name__ == '__main__':      # build_audio.py [fx] [speech <stimme.onnx> [asr-ordner] [schluessel,...]] [speech_en <stimme.onnx>]
    if len(sys.argv) < 2 or sys.argv[1] == 'fx': fx(); tones()
    elif sys.argv[1] == 'tones': tones()
    elif sys.argv[1] == 'speech_en': speech_en(sys.argv[2])
    elif sys.argv[1] == 'speech': speech(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else None, sys.argv[4].split(',') if len(sys.argv) > 4 else None)
