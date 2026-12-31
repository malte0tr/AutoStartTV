float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
// Gitterindex begrenzen, sonst geht bei grossen Koordinaten die Genauigkeit verloren (Webmuster)
float g21(vec2 i) { return h21(mod(i, 251.0) + 0.5); }
float n21(vec2 x) { vec2 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(mix(g21(i), g21(i + vec2(1, 0)), f.x), mix(g21(i + vec2(0, 1)), g21(i + vec2(1, 1)), f.x), f.y); }
// LITE: Handy-Fassung mit weniger Rechenschritten
#ifdef LITE
float fbm(vec2 p) { float s = 0.0, a = 0.553; for (int i = 0; i < 3; i++) { s += a * n21(p); p = p * 2.03 + 17.1; a *= 0.5; } return s; }
#else
float fbm(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { s += a * n21(p); p = p * 2.03 + 17.1; a *= 0.5; } return s; }
#endif
