"""Ansagen (Piper-TTS, Stimme "Kerstin", CC0) und synthetische Betriebsgeraeusche -> game/audio/*.wav"""
import os, sys, wave, unicodedata
import numpy as np
from scipy.signal import butter, sosfilt, resample_poly
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'game', 'audio'); os.makedirs(OUT, exist_ok=True)
SR = 22050; rng = np.random.default_rng(4)
def save(n, x, peak=.8):
    x = np.asarray(x, float); x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(f'{OUT}/{n}.wav', 'wb') as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo, hi], 'band', fs=SR, output='sos'), x)
def t(d): return np.arange(int(d * SR)) / SR
def noise(d): return rng.normal(0, 1, int(d * SR))
def loop(x, f=.25):
    k = int(f * SR); a = np.linspace(0, 1, k); y = x[:-k].copy(); y[:k] = y[:k] * np.sqrt(a) + x[-k:] * np.sqrt(1 - a); return y
def gong():
    y = np.zeros(int(1.5 * SR))
    for f, at in ((659.3, 0), (523.3, .38)):
        q = t(1.5 - at); e = np.exp(-q * 4.2) * np.minimum(1, q * 200); y[-len(q):] += e * (np.sin(2*np.pi*f*q) + .35*np.sin(4*np.pi*f*q) * np.exp(-q*4) + .12*np.sin(2*np.pi*f*3.01*q) * np.exp(-q*8))
    return y / np.abs(y).max() * .5

STOPS = {'gerlingen': 'Gerlingen', 'siedlung': 'Gerlingen Siedlung', 'breitwiesen': 'Breitwiesen', 'giebel': 'Giebel', 'salamanderweg': 'Salamanderweg', 'bergheimer_hof': 'Bergheimer Hof', 'wolfbusch': 'Wolfbusch',
  'rastatter': 'Rastatter Straße', 'loewenmarkt': 'Löwen-Markt', 'landauer': 'Landauer Straße', 'pfostenwaeldle': 'Feuerbach Pfostenwäldle', 'sportpark': 'Sportpark Feuerbach', 'foehrich': 'Föhrich', 'wgp': 'Wilhelm-Geiger-Platz', 'feuerbach_bf': 'Feuerbach Bahnhof'}
TXT = {f'next_{k}': f'Nächster Halt: {v}.' for k, v in STOPS.items()}
TXT |= {f'stop_{k}': f'Haltestelle {v}.' if k != 'feuerbach_bf' else f'{v}.' for k, v in STOPS.items()}
TXT |= {'exit_l': 'Ausstieg in Fahrtrichtung links.', 'exit_r': 'Ausstieg in Fahrtrichtung rechts.',
  'xfer_giebel': 'Umsteigemöglichkeit zur Linie U dreizehn.', 'xfer_feuerbach': 'Umsteigemöglichkeit zur S-Bahn und zum Busverkehr.',
  'line_east': 'Linie U sechs, in Richtung Flughafen, Messe.', 'line_west': 'Linie U sechs, in Richtung Gerlingen.',
  'terminus': 'Endstation. Bitte alle aussteigen. Wir verabschieden uns von Ihnen und wünschen einen schönen Tag.',
  'zurueck': 'Zurückbleiben bitte!', 'tuer_frei': 'Bitte die Türen freigeben.', 'verzoegerung': 'Sehr geehrte Fahrgäste, unsere Weiterfahrt verzögert sich um wenige Minuten. Wir bitten um Ihr Verständnis.',
  'notbremse': 'Bitte halten Sie sich gut fest.'}
def speech(voice):
    from piper import PiperVoice, SynthesisConfig
    import onnxruntime
    v = PiperVoice.load(voice); cfg = SynthesisConfig(length_scale=1.08, noise_scale=.5, noise_w_scale=.6)
    for k, s in TXT.items():
        takes = []
        for _ in range(5):          # NFC: espeak liefert "c"+Cedille, das Modell kennt nur das zusammengesetzte "ç"
            ph = [list(unicodedata.normalize('NFC', ''.join(q))) for q in v.phonemize(s)]
            miss = {c for q in ph for c in q if c not in v.config.phoneme_id_map}; assert not miss, miss
            y = [v.phoneme_ids_to_audio(v.phonemes_to_ids(q), cfg) for q in ph]
            takes.append(np.concatenate([y_[0] if isinstance(y_, tuple) else y_ for y_ in y]))
        x = sorted(takes, key=len)[3]; src = v.config.sample_rate
        x = resample_poly(x, 441, 320) if src == 16000 else x
        x = bp(x, 140, 7200, 1); x /= np.abs(x).max(); x = np.tanh(x * 1.6)
        g = np.abs(x) > .02; a, b = np.argmax(g), len(g) - np.argmax(g[::-1]); x = x[max(0, a - 400):b + 2500]
        if k.startswith('next_') or k in ('line_east', 'line_west', 'verzoegerung'): x = np.concatenate([gong() * .9, x])
        save(k, x, .85); print(k, round(len(x) / SR, 2), 's')
def fx():
    save('gong', gong())
    q = t(4.25)                                  # Fahrmotor: Grundton 200 Hz (Tonhoehe per pitch_scale)
    save('motor', loop(sum(a * np.sin(2*np.pi*200*h*q + p) for h, a, p in ((1,1,0),(2,.55,1),(3,.3,2),(5,.22,.5),(7,.14,1.3),(12,.1,0),(12.5,.07,0))) + .12 * bp(noise(4.25), 200, 1500)), .6)
    save('inverter', loop(sum(a * np.sin(2*np.pi*f*q) for f, a in ((400,.8),(800,.5),(1200,.45),(2000,.2),(2800,.12))) * (1 + .15*np.sin(2*np.pi*8*q))), .5)
    n = noise(6.25); save('roll', loop(bp(n, 45, 380) * 1.6 + .35 * bp(n, 500, 2600) + .5 * bp(noise(6.25), 30, 90)), .7)
    save('tunnel', loop(bp(noise(6.25), 60, 900) + .6 * bp(noise(6.25), 110, 190)), .6)
    save('wind', loop(bp(noise(6.25), 250, 3000, 1) * (1 + .3 * np.sin(2*np.pi*t(6.25)/3))), .5)
    q = t(.32); save('joint', (np.exp(-q * 38) * (np.sin(2*np.pi*72*q) + .5*np.sin(2*np.pi*190*q)) + .4*np.exp(-q*70)*bp(noise(.32), 300, 2500)), .8)
    q = t(1.4); save('bell', np.exp(-q * 3.6) * sum(a*np.sin(2*np.pi*f*q) for f, a in ((1180,1),(2370,.6),(3190,.45),(4710,.3),(1187,.6))) * np.minimum(1, q * 900), .8)
    q = t(1.1); save('horn', np.minimum(1, q*25) * np.minimum(1, (1.1-q)*12) * (np.sign(np.sin(2*np.pi*370*q))*.3 + np.sin(2*np.pi*370*q) + .9*np.sin(2*np.pi*466*q) + .3*np.sin(2*np.pi*740*q)), .8)
    q = t(2.0); save('door_beep', (np.sin(2*np.pi*1950*q) + .3*np.sin(2*np.pi*3900*q)) * ((q * 4) % 1 < .5), .4)
    q = t(1.5); e = np.minimum(1, q*8) * np.minimum(1, (1.5-q)*8); d = bp(noise(1.5), 250, 1800)*.5*e + .5*e*np.sin(2*np.pi*(120+25*np.sin(q*2))*q); d[-1800:] += 3*np.exp(-np.arange(1800)/SR*60)*bp(noise(.2), 60, 900)[:1800]; save('door_move', d, .6)
    q = t(3.25); save('squeal', loop(sum(np.sin(2*np.pi*f*q + 2*np.sin(2*np.pi*5*q)) * a for f, a in ((2150,1),(3280,.5),(4350,.3))) + .5*bp(noise(3.25), 1800, 5000)), .4)
    save('brake_rel', bp(noise(.9), 900, 7000) * np.exp(-t(.9) * 5), .5)
    q = t(2.25); save('compressor', loop(np.sign(np.sin(2*np.pi*48*q))*.4 + np.sin(2*np.pi*96*q) + .5*bp(noise(2.25), 100, 800)), .5)
    save('rain', loop(bp(noise(5.25), 900, 8000, 1) + .3 * bp(noise(5.25), 200, 900)), .5)
    y = bp(noise(12.25), 80, 500, 1) * .25                    # Stadtatmosphaere mit Voegeln
    for _ in range(26):
        a = rng.uniform(0, 11); q = t(rng.uniform(.08, .2)); f0 = rng.uniform(2800, 4800); w = np.sin(np.pi*q/q[-1])**2*np.sin(2*np.pi*(f0 + rng.uniform(-900, 900)*np.sin(q*70))*q)*rng.uniform(.05, .22); i = int(a*SR); y[i:i+len(w)] += w
    save('ambience', loop(y), .5)
    q = t(.09); save('click', np.exp(-q*90)*bp(noise(.09), 500, 5000), .6); q = t(.5); save('warn', np.sin(2*np.pi*(880)*q)*((q*8)%1<.6), .5)
    q = t(3.0); y = np.zeros(len(q))                        # Murmeln am Bahnsteig
    for _ in range(14): y += np.roll(bp(noise(3.0), 180, 900) * np.clip(np.sin(2*np.pi*rng.uniform(2, 5)*q + rng.uniform(0, 6)), 0, 1), int(rng.integers(len(q))))
    save('crowd', loop(y), .4)
fx()
if len(sys.argv) > 1: speech(sys.argv[1])
