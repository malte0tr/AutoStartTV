"""Erzeugt aus den Geodaten die Spielwelt: build/world.bin + route.json + Bodenkacheln."""
import os, sys, json, math
import numpy as np, shapely
from shapely.geometry import LineString, Point, Polygon, box
from shapely.strtree import STRtree
from scipy.spatial import cKDTree
from PIL import Image, ImageDraw
import mapbox_earcut as earcut
from route import *

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
OUT = os.path.join(ROOT, 'build', 'world'); TILES = os.path.join(ROOT, 'game', 'ground')
os.makedirs(OUT, exist_ok=True); os.makedirs(TILES, exist_ok=True)
rng = np.random.default_rng(6)
R = Route(); S, N = R.S, R.N; n = len(S.P)
kS = cKDTree(S.P)
TILE = 512.0; REACH = 520.0

# ---------- Stationen: (von, bis, Seite) je Gleis, Seite in Fahrtrichtung
def P_(a, b, side='r'): return dict(a=float(a), b=float(b), side=side)
ST = [ # Name, Gleis Sued (-> Feuerbach), Gleis Nord (-> Gerlingen); km = Projektion der OSM-Bahnsteige
 ('Gerlingen',              P_(4, 84, 'l'),  P_(4, 84, 'l')),
 ('Gerlingen Siedlung',     P_(659, 739),    P_(651, 731)),
 ('Breitwiesen',            P_(1318, 1398),  P_(1453, 1533)),
 ('Giebel',                 P_(1787, 1867),  P_(1781, 1861)),
 ('Salamanderweg',          P_(2175, 2255),  P_(2169, 2249)),
 ('Bergheimer Hof',         P_(2795, 2875),  P_(2787, 2867)),
 ('Wolfbusch',              P_(3294, 3374),  P_(3283, 3363)),
 ('Rastatter Straße',       P_(3648, 3732),  P_(3637, 3721)),
 ('Weilimdorf Löwen-Markt',            P_(4203, 4283),  P_(4196, 4276)),
 ('Landauer Straße',        P_(5008, 5088),  P_(5002, 5082)),
 ('Feuerbach Pfostenwäldle',P_(5857, 5937),  P_(5979, 6059)),
 ('Sportpark Feuerbach',    P_(6482, 6562),  P_(6478, 6558)),
 ('Föhrich',                P_(7114, 7194),  P_(7110, 7190)),
 ('Wilhelm-Geiger-Platz',   P_(7809, 7893),  P_(7801, 7885)),
 ('Feuerbach Bahnhof',      P_(8556, 8636),  P_(8552, 8632))]
PW = 3.6; PO = 1.42; PH = 0.96     # Bahnsteigbreite, Abstand Gleismitte, Hoehe ueber SO

# ---------- Korridor (Querachse bezogen auf Suedgleis; + = rechts/Sued)
d, jN = cKDTree(N.P).query(S.P)
gap = gaussian_filter(((N.P[jN] - S.P) * S.N).sum(1), 4)
hN2S = N.ref
def mask(a, b, t='S'):
    if t == 'N': a, b = np.interp([a, b], N.s, np.interp(N.ref, np.arange(n), S.s))
    return (S.s >= a) & (S.s <= b)
ER = np.full(n, 2.5); EL = gap - 2.5
for nm, ps, pn in ST:
    m = mask(ps['a'] - 3, ps['b'] + 3)
    if ps['side'] == 'r': ER[m] = PO + PW + .1
    m = mask(pn['a'] - 3, pn['b'] + 3, 'N')
    if pn['side'] == 'r': EL[m] = gap[m] - PO - PW - .1
# ---------- Nebengleise aus OSM: Gleis 3 Giebel (U16), Wendegleis Pfostenwaeldle (U13), Gleiswechsel
from types import SimpleNamespace
def side_track(ids, snap=True):
    c = np.vstack([np.array(seg(i)[0].coords) for i in ids]); l = LineString(c); m = max(int(l.length / STEP), 4)
    P = np.array([l.interpolate(u).coords[0] for u in np.linspace(0, l.length, m + 1)]); e = P[[0, -1]].copy(); P = gaussian_filter(P, (1.2, 0), mode='nearest'); P[[0, -1]] = e
    for k in (0, -1):          # Enden auf die geglaetteten Streckengleise ziehen
        cand = min((T.line for T in (S, N)), key=lambda q: q.distance(Point(P[k]))); d_ = cand.distance(Point(P[k]))
        if snap and d_ < 1.: q = np.array(cand.interpolate(cand.project(Point(P[k]))).coords[0]); w = np.clip(1 - np.arange(len(P)) * STEP / 18, 0, 1); P += (q - P[k]) * (w if k == 0 else w[::-1])[:, None]
    T = np.gradient(P, axis=0); T /= np.hypot(*T.T)[:, None]; pr = np.array([S.line.project(Point(q)) for q in P])
    return SimpleNamespace(P=P, T=T, N=np.column_stack([-T[:, 1], T[:, 0]]), s=np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))], h=np.interp(pr, S.s, S.h), pr=pr, line=LineString(P))
G3 = side_track(['6c4b6894']); W13 = side_track(['b0cf6606']); W13b = side_track(['80939ce4']); X16 = side_track(['86ccd9e3']); X13 = side_track(['7f107b27'])
# X-Weiche (doppelter Gleiswechsel) vor Gerlingen, km 0,184 bis 0,228; ersetzt dort die beiden einfachen Gleiswechsel aus OSM
XG0, XG1 = 184., 228.
def diag(down):
    u = np.arange(XG0, XG1 + .1, 2.); f = (u - XG0) / (XG1 - XG0); f = f * f * (3 - 2 * f); f = f if down else 1 - f; I_ = u / STEP; J_ = np.arange(n)
    P = np.column_stack([np.interp(I_, J_, S.P[:, k]) + np.interp(I_, J_, S.N[:, k]) * np.interp(I_, J_, gap) * f for k in (0, 1)]); T = np.gradient(P, axis=0); T /= np.hypot(*T.T)[:, None]
    return SimpleNamespace(P=P, T=T, N=np.column_stack([-T[:, 1], T[:, 0]]), s=np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))], h=np.interp(u, S.s, S.h), pr=u, line=LineString(P))
XA, XB = diag(True), diag(False)       # XA: Sued 184 <-> Nord 228, XB: Nord 184 <-> Sued 228
XF = side_track(['42522e26'])          # Gleiswechsel hinter Feuerbach Bahnhof
SIDE = [G3, W13, W13b, X16, X13, XA, XB, XF] + [side_track([i]) for i in ('dff44b73', '653cee41')]
for g_ in (G3, W13, W13b):
    q = ((g_.P - S.P[np.clip((g_.pr / STEP).astype(int), 0, n - 1)]) * S.N[np.clip((g_.pr / STEP).astype(int), 0, n - 1)]).sum(1)
    for u, v in zip(g_.pr, q):
        i = int(round(u / STEP)); J = slice(max(i - 1, 0), i + 2)
        if v < 0: EL[J] = np.minimum(EL[J], v - 2.2)
        else: ER[J] = np.maximum(ER[J], v + 2.2)
# Wilhelm-Geiger-Platz: breitere Halle mit offenem Lichthof (Lage von Treppen, Aufzuegen, Daechern aus OSM)
WQ = 12.; WA, WB = 7836., 7880.; hall = mask(WA, WB); ER[hall] = WQ; EL[hall] = -WQ
wq = np.linspace(0, math.pi / 2, 9)        # geschwungene Deckenkante: aussen bei km 7,851, zum Gleis hin bis 7,861
wsq = [(7838., -WQ), (7838., WQ), (7851., WQ)] + [(7851 + 10 * math.sin(t), WQ - 7.5 * (1 - math.cos(t))) for t in wq[1:]] + [(7861 - 4 * (1 - math.cos(t)), 0 - WQ * math.sin(t)) for t in wq[1:]]
def wpt(s_, q): i = min(max(s_ / STEP, 0), n - 1); I_ = np.arange(n); return tuple(float(np.interp(i, I_, S.P[:, k]) + np.interp(i, I_, S.N[:, k]) * q + min(s_, 0) * S.T[0, k]) for k in (0, 1))
wsq = [w for a, b in zip(wsq, wsq[1:] + wsq[:1]) for w in [tuple(np.array(a) + (np.array(b) - np.array(a)) * t) for t in np.linspace(0, 1, max(2, int(math.hypot(b[0] - a[0], b[1] - a[1]) / 2) + 1))[:-1]]]
WELL = Polygon([wpt(*w) for w in wsq]); wh = lambda s_: float(np.interp(s_ / STEP, np.arange(n), S.h))
assert WELL.is_valid
tun, bri = S.tunnel.copy(), S.bridge.copy()
short = np.zeros(n, bool)
for a, b in runs(bri):
    if (b - a) * STEP < 45: short[a:b+1] = True
rail = S.h
# ---------- Offene Haltestellen in Tieflage: Grubenumriss (Gleis-km, quer); Waende und Ausbau kommen von hier bzw. aus dem Spiel
t_ = [(float(S.s[a]), float(S.s[b])) for a, b in runs(tun)]; near_ = lambda v: min((x for q in t_ for x in q), key=lambda x: abs(x - v))
gE, lW, lE, fE = near_(37), near_(4199), near_(4262), near_(7154)
def dens(c): return [tuple(np.array(a) + (np.array(b) - np.array(a)) * t) for a, b in zip(c, c[1:] + c[:1]) for t in np.linspace(0, 1, max(2, int(math.hypot(b[0] - a[0], b[1] - a[1]) / 2) + 1))[:-1]]
PITS = {'Gerlingen': [(-27.3, -8.8), (-27.3, -3.2), (-10.2, -3.2), (-10.2, 5.5), (6.5, 5.5), (6.5, 9.), (gE, 9.), (gE, -9.2), (-1.5, -9.2), (-4.2, -12.2), (-8.0, -8.8)],
        'Weilimdorf Löwen-Markt': [(lW, -8.6), (4203, -10.6), (lE, -10.6), (lE, 12.5), (4250, 13.5), (4236, 14.), (4222, 14.2), (4208, 12.), (lW, 7.5)],
        'Föhrich': [(7110, -9.7), (fE, -9.7), (fE, 10.4), (7126, 10.4), (7119, 5.8), (7110, 5.8)]}
PSQ = {k: dens(v) for k, v in PITS.items()}; PITS = {k: Polygon([wpt(*w) for w in v]) for k, v in PSQ.items()}
for k, v in PITS.items(): assert v.is_valid, k
pitm = np.zeros(n, bool)
for v in PSQ.values(): pitm |= mask(min(q[0] for q in v), max(q[0] for q in v))
pitm &= ~tun
ALLPIT = shapely.union_all(list(PITS.values())); BUS90 = Polygon([wpt(*w) for w in ((1784, -17.5), (1829, -17.5), (1829, -8.6), (1784, -8.6))])      # Bussteig Giebel frei von Bewuchs

# ---------- Gelaende
def ground(x, z):
    """Hoehe inkl. Trassierung; liefert auch Zonenkennung (1 offen im Korridor, 2 Tunneldecke)."""
    sh = np.shape(x); x = np.ravel(x).astype(float); z = np.ravel(z).astype(float)
    g = R.dem(x, z); dist, i = kS.query(np.column_stack([x, z]))
    q = ((np.column_stack([x, z]) - S.P[i]) * S.N[i]).sum(1)
    beyond_end = np.abs(((np.column_stack([x, z]) - S.P[i]) * S.T[i]).sum(1)) > 6
    dd = np.maximum(np.maximum(EL[i] - .5 - q, q - ER[i] - .5), 0)
    dd = np.where(beyond_end, np.maximum(dd, dist), dd)
    zone = np.zeros(len(x), int); h = g.copy(); base = rail[i] - .75
    op = ~tun[i] & ~bri[i]; delta = g - base
    pit = pitm[i]; op &= ~pit; wall = op & (delta > 1.6)
    lo = op & ~wall
    h[lo] = base[lo] + np.sign(delta[lo]) * np.minimum(np.abs(delta[lo]), dd[lo] * .45)
    h[wall] = np.where(dd[wall] < 2.9, base[wall], g[wall])
    zone[op & (dd < .01)] = 1
    t = tun[i]; need = rail[i] + 6.5
    h[t] = np.maximum(g[t], need[t] - np.maximum(0, dd[t] - 2) * .5); zone[t & (dd < 1.5)] = 2
    b = bri[i]; under = rail[i] - np.where(short[i], 3.6, 5.2)
    h[b] = np.minimum(g[b], under[b] + dd[b] * .5)
    return h.reshape(sh), zone.reshape(sh), dist.reshape(sh)

# ---------- Mesh-Sammler
class Mesh:
    def __init__(s): s.v, s.n, s.uv, s.c, s.i, s.k = [], [], [], [], [], 0
    def add(s, v, nrm, uv, col, idx):
        v = np.asarray(v, np.float32).reshape(-1, 3); m = len(v)
        nrm = np.broadcast_to(np.asarray(nrm, np.float32), (m, 3)); col = np.asarray(col, np.float32)
        if col.shape[-1] == 3: col = np.concatenate([col, np.ones(col.shape[:-1] + (1,), np.float32)], -1)
        s.v.append(v); s.n.append(nrm); s.c.append(np.broadcast_to(col, (m, 4)))
        s.uv.append(np.broadcast_to(np.asarray(uv, np.float32), (m, 2)))
        s.i.append(np.asarray(idx, np.int64).reshape(-1, 3) + s.k); s.k += m
    def quad(s, a, b, c, d_, nrm, col, uv=((0, 0), (1, 0), (1, 1), (0, 1))):
        s.add([a, b, c, d_], nrm, uv, col, [[0, 1, 2], [0, 2, 3]])
    def done(s):
        v, nr, uv, c, i = map(np.concatenate, (s.v, s.n, s.uv, s.c, s.i))
        a, b, d_ = v[i[:, 0]], v[i[:, 1]], v[i[:, 2]]
        f = (np.cross(b - a, d_ - a) * nr[i].sum(1)).sum(1) > 0      # Godot: Vorderseite im Uhrzeigersinn
        i[f] = i[f][:, ::-1]; return v, nr, uv, c, i
meshes = {}
def M(mat, x, z, size=TILE):
    k = (mat, int(math.floor(x / size)), int(math.floor(z / size)), int(size)); return meshes.setdefault(k, Mesh())

def sweep(mat, idx, sec, col, T=None, uvs=None, closed=False, h=None):
    """Querschnitt [(quer, hoch)] (Arrays oder Skalare) entlang Gleisindizes ziehen, stueckweise 40 m."""
    T = T or S; h = T.h if h is None else h
    idx = np.asarray(idx)
    if len(idx) < 2: return
    for c0 in range(0, len(idx) - 1, 32):
        ii = idx[c0:c0 + 33]
        if len(ii) < 2: continue
        P = T.P[ii]; Nn = T.N[ii]; H = h[ii]
        ms = M(mat, *P[0], 256)
        pts = []
        for q, y in sec:
            q = np.broadcast_to(q if np.isscalar(q) else np.asarray(q)[ii], len(ii)); y = np.broadcast_to(y if np.isscalar(y) else np.asarray(y)[ii], len(ii))
            pts.append(np.column_stack([P[:, 0] + Nn[:, 0] * q, H + y, P[:, 1] + Nn[:, 1] * q]))
        rngk = range(len(sec) if closed else len(sec) - 1); m = len(ii)
        for k in rngk:
            a, b = pts[k], pts[(k + 1) % len(sec)]
            e = b - a; t3 = np.column_stack([T.T[ii][:, 0], np.gradient(H, STEP), T.T[ii][:, 1]])
            nr = np.cross(e, t3); nr /= np.linalg.norm(nr, axis=1)[:, None] + 1e-9
            u = T.s[ii]; w0 = 0 if uvs is None else uvs[k]; w1 = np.linalg.norm(e, axis=1) if uvs is None else uvs[k + 1]
            v = np.concatenate([a, b]); uv = np.column_stack([np.r_[u, u], np.r_[np.broadcast_to(w0, m), np.broadcast_to(w1, m)]])
            j = np.arange(m - 1); f = np.concatenate([np.column_stack([j, j + 1, j + m]), np.column_stack([j + 1, j + m + 1, j + m])])
            ms.add(v, np.concatenate([nr, nr]), uv, col, f)

GREY = (.55, .55, .53); CONC = (.62, .61, .58); DARK = (.2, .2, .21)
allI = np.arange(n)
# Schotterbett, Schienen
sweep('ballast', allI, [(gap - 2.6, -.75), (gap - 1.7, -.2), (1.7, -.2), (2.6, -.75)], (.42, .39, .36))
for T in (S, N):
    I = np.arange(len(T.P))
    for g_ in (-.7175, .7175):
        sweep('rail', I, [(g_ - .036, -.02), (g_ - .036, 0), (g_ + .036, 0), (g_ + .036, -.02)], (.72, .72, .74), T)
        sweep('rail', I, [(g_ - .07, -.17), (g_ - .012, -.13), (g_ - .012, -.03), (g_ - .036, -.02)], (.30, .20, .15), T)
        sweep('rail', I, [(g_ + .07, -.17), (g_ + .012, -.13), (g_ + .012, -.03), (g_ + .036, -.02)], (.30, .20, .15), T)
    # Fahrdraht + Tragseil
    sweep('wire', I, [(-.012, 5.0), (.012, 5.0)], (.12, .12, .12), T); sweep('wire', I, [(0., 4.99), (0., 5.02)], (.12, .12, .12), T)
# Tunnel (Innenseite), Laenge der Raender leicht ueberlappend
TOP = 5.75
for a, b in runs(tun):
    I = np.arange(a, b + 1)
    tc = (.5, .49, .47); h0, h1 = np.flatnonzero(hall)[[0, -1]]
    if not a < h0 < b: sweep('tunnel', I, [(EL, -.75), (EL, TOP), (ER, TOP), (ER, -.75)], tc); continue
    for J in (np.arange(a, h0 + 1), np.arange(h1, b + 1)): sweep('tunnel', J, [(EL, -.75), (EL, TOP), (ER, TOP), (ER, -.75)], tc)
    J = np.arange(h0, h1 + 1)
    for q in (EL, ER): sweep('tunnel', J, [(q, -.75), (q, TOP)], tc)
    for q0, q1 in ((PO + PW - .02, ER), (EL, gap - PO - PW + .02)): sweep('platform', J, [(q0, PH), (q1, PH)], (.70, .69, .66))
    ce = Polygon([wpt(s_, WQ) for s_ in np.arange(h0, h1 + 1) * STEP] + [wpt(s_, -WQ) for s_ in np.arange(h0, h1 + 1)[::-1] * STEP]).difference(WELL)      # Decke mit Ausschnitt
    for g in getattr(ce, 'geoms', [ce]):
        c = np.array(shapely.segmentize(g, 2.).exterior.coords)[:-1]; s_ = np.array([S.line.project(Point(q)) for q in c]); t = earcut.triangulate_float64(c, np.array([len(c)], np.uint32)).reshape(-1, 3)
        M('vcol', *c[0], 256).add(np.column_stack([c[:, 0], [wh(q) + TOP for q in s_], c[:, 1]]), (0, -1, 0), (0, 0), (.66, .645, .61), t)
    # Deckenstirn bis zum Platz und Pflasterrand, der die Gelaendekante deckt
    c = np.array(WELL.exterior.coords); s_ = np.array([S.line.project(Point(q)) for q in c]); gy = ground(c[:, 0], c[:, 1])[0]; mid = np.array(WELL.centroid.coords[0])
    for k in range(len(c) - 1):
        e = c[k + 1] - c[k]; nr = np.array([e[1], -e[0]]) / (np.hypot(*e) + 1e-9); nr *= np.sign(nr @ (mid - c[k])); lo = [wh(q) + (PH if abs(abs(w) - WQ) < .3 else TOP) for q, w in ((s_[k], ((c[k] - S.P[int(s_[k] / STEP)]) @ S.N[int(s_[k] / STEP)])), (s_[k + 1], ((c[k + 1] - S.P[int(s_[k + 1] / STEP)]) @ S.N[int(s_[k + 1] / STEP)])))]
        lo = [max(lo)] * 2
        M('concrete', *c[0], 256).quad((c[k, 0], lo[0], c[k, 1]), (c[k + 1, 0], lo[1], c[k + 1, 1]), (c[k + 1, 0], gy[k + 1] + .18, c[k + 1, 1]), (c[k, 0], gy[k] + .18, c[k, 1]), (nr[0], 0, nr[1]), (.74, .73, .69), ((k * 2, 0), (k * 2 + 2, 0), (k * 2 + 2, 1.4), (k * 2, 1.4)))
    ring = shapely.segmentize(WELL.buffer(3.1, join_style='mitre'), 2.); rc = [np.array(ring.exterior.coords)[:-1], np.array(WELL.exterior.coords)[:-1]]; V = np.concatenate(rc); t = earcut.triangulate_float64(V, np.array([len(rc[0]), len(V)], np.uint32)).reshape(-1, 3)
    M('platform', *V[0], 256).add(np.column_stack([V[:, 0], ground(V[:, 0], V[:, 1])[0] + np.r_[np.full(len(rc[0]), .02), np.full(len(rc[1]), .18)], V[:, 1]]), (0, 1, 0), (0, 0), (.66, .64, .60), t)
# Nebengleise: Schotter, Schienen, Prellboecke im Spiel
for T in SIDE:
    I = np.arange(len(T.P)); sweep('ballast', I, [(-2.3, -.75), (-1.7, -.208), (1.7, -.208), (2.3, -.75)], (.42, .39, .36), T)
    for g_ in (-.7175, .7175):
        sweep('rail', I, [(g_ - .036, -.02), (g_ - .036, 0), (g_ + .036, 0), (g_ + .036, -.02)], (.72, .72, .74), T)
        for e in (-1, 1): sweep('rail', I, [(g_ + e * .07, -.17), (g_ + e * .012, -.13), (g_ + e * .012, -.03), (g_ + e * .036, -.02)], (.30, .20, .15), T)
    if any(T is q for q in (G3, W13, W13b)): sweep('wire', I, [(-.012, 5.0), (.012, 5.0)], (.12, .12, .12), T); sweep('wire', I, [(0., 4.99), (0., 5.02)], (.12, .12, .12), T)
# Gruben: Waende bis zum Gelaende, Stirnwand ueber den Tunnelmuendern, Pflasterrand
def poly_add(mat, g, hf, col, up=1):
    for g in getattr(g, 'geoms', [g]):
        if g.geom_type != 'Polygon' or g.area < .05: continue
        g = shapely.segmentize(g, 2.); rs = [np.array(g.exterior.coords)[:-1]] + [np.array(r.coords)[:-1] for r in g.interiors]; V = np.concatenate(rs)
        t = earcut.triangulate_float64(V, np.cumsum([len(r) for r in rs]).astype(np.uint32)).reshape(-1, 3); M(mat, *V[0], 256).add(np.column_stack([V[:, 0], hf(V[:, 0], V[:, 1]), V[:, 1]]), (0, up, 0), (0, 0), col, t)
PCOL = {'Gerlingen': (.64, .63, .60), 'Weilimdorf Löwen-Markt': (.70, .66, .60), 'Föhrich': (.66, .62, .54)}
for k, sq_ in PSQ.items():
    pg = PITS[k]; c = np.array(pg.exterior.coords)[:-1]; gy = ground(c[:, 0], c[:, 1])[0] + .04; mid = np.array(pg.representative_point().coords[0]); ccw = pg.exterior.is_ccw
    for j in range(len(c)):
        a, b = j, (j + 1) % len(c); (sa, qa), (sb, qb) = sq_[a], sq_[b]; qm = (qa + qb) / 2; sm = (sa + sb) / 2; ii = int(np.clip(sm / STEP, 0, n - 1)); lo = -.8
        if abs(sa - sb) < .3 and EL[ii] - .3 < qm < ER[ii] + .3 and sm > -5:
            if any(abs(sm - x) < .5 for x in (gE, lW, lE, fE)): lo = TOP
            elif k == 'Föhrich': continue
        if k == 'Gerlingen' and qm < -9.1 and sm > -1.6 and abs(qa - qb) < .1: lo = TOP
        e = c[b] - c[a]; nr = np.array([-e[1], e[0]]) / (np.hypot(*e) + 1e-9) * (1 if ccw else -1); y0 = [wh(sa) + lo, wh(sb) + lo]; ln = np.hypot(*e)
        M('concrete', *c[a], 256).quad((c[a, 0], y0[0], c[a, 1]), (c[b, 0], y0[1], c[b, 1]), (c[b, 0], gy[b], c[b, 1]), (c[a, 0], gy[a], c[a, 1]), (nr[0], 0, nr[1]), PCOL[k], ((j * 2, lo), (j * 2 + ln, lo), (j * 2 + ln, gy[b] - wh(sb)), (j * 2, gy[a] - wh(sa))))
    ring = pg.buffer(3.1, join_style='mitre').difference(pg)
    if k == 'Föhrich': ring = ring.difference(Polygon([wpt(7100, -10.3), wpt(7110, -10.3), wpt(7110, 5.8), wpt(7100, 5.8)]))
    poly_add('platform', ring, lambda x, z: ground(x, z)[0] + .04, (.42, .50, .30) if k == 'Föhrich' else (.66, .64, .60))
# Gerlingen: noerdliches Gleis liegt unter einer auskragenden Decke
J = np.arange(0, int(round(gE / STEP)) + 1); sweep('tunnel', J, [(EL, -.75), (EL, TOP)], (.5, .49, .47)); sweep('concrete', J, [(EL, TOP), (np.full(n, -9.2), TOP)], (.55, .54, .52))
# Bruecken
for a, b in runs(bri):
    I = np.arange(max(a - 2, 0), b + 3)
    sweep('concrete', I, [(EL - .3, .9), (EL - .3, -1.7), (ER + .3, -1.7), (ER + .3, .9), (ER + .1, .9), (ER + .1, -.76), (EL - .1, -.76), (EL - .1, .9)], CONC, closed=True)
    if not short[a]:
        for i in range(a + 6, b - 4, 9):
            for q in (EL[i] + .8, ER[i] - .8):
                p = S.P[i] + S.N[i] * q; y1 = rail[i] - 1.7; y0 = y1 - 8
                for an in range(8):
                    a0, a1 = an * math.pi / 4, (an + 1) * math.pi / 4; r_ = .45
                    p0, p1 = [(p[0] + r_ * math.cos(t), p[1] + r_ * math.sin(t)) for t in (a0, a1)]; am = (a0 + a1) / 2
                    M('concrete', *p, 256).quad((p0[0], y0, p0[1]), (p1[0], y0, p1[1]), (p1[0], y1, p1[1]), (p0[0], y1, p0[1]), (math.cos(am), 0, math.sin(am)), CONC)
# Stuetzmauern im Trog
for a, b in runs(~tun & (-gap > 3.3)):
    if b - a > 4: I = np.arange(a, b + 1); sweep('concrete', I, [(gap / 2 - .32, -.24), (gap / 2 - .32, -.13), (gap / 2 + .32, -.13), (gap / 2 + .32, -.24)], (.60, .585, .55))
gdem = {sd: R.dem(*(S.P + S.N * (e + o)[:, None]).T) for sd, e, o in (('r', ER, 2.), ('l', EL, -2.))}
for sd, E, sg in (('r', ER, 1), ('l', EL, -1)):
    top = np.maximum(gdem[sd] - rail, R.ground - rail) + .5
    m = ~tun & ~bri & ~pitm & (gdem[sd] - rail > .7)
    for a, b in runs(m):
        if b - a < 3: continue
        I = np.arange(max(a - 1, 0), min(b + 2, n))
        sweep('concrete', I, [(E, -.8), (E, top), (E + sg * 5.2, top - .45), (E + sg * 5.6, top - 2.)], CONC)
        sweep('metal', I, [(E + sg * .3, top + .95), (E + sg * .3, top + 1.0)], (.45, .47, .46)); sweep('metal', I, [(E + sg * .3, top + .5), (E + sg * .3, top + .54)], (.45, .47, .46))
# Portale
portals = []
for a, b in runs(tun):
    for i, inw in ((a, 1), (b, -1)):
        if i < 3 or i > n - 4 or pitm[min(i + 1, n - 1)] or pitm[max(i - 1, 0)]: continue
        p, nr, t = S.P[i], S.N[i], S.T[i] * inw; y = rail[i]
        gtop = max(R.ground[i] - y, 6.5) + 1.1
        W = lambda q, h_, l=0.: (p[0] + nr[0] * q + t[0] * l, y + h_, p[1] + nr[1] * q + t[1] * l)
        ms = M('concrete', *p, 256); nn = (-t[0], 0, -t[1]); l, r_ = EL[i], ER[i]
        uvp = ((0, 0), (9, 0), (9, gtop), (0, gtop)); ms.quad(W(l - 9, -1), W(l, -1), W(l, gtop), W(l - 9, gtop - 2.5), nn, CONC, uvp); ms.quad(W(r_, -1), W(r_ + 9, -1), W(r_ + 9, gtop - 2.5), W(r_, gtop), nn, CONC, uvp)
        ms.quad(W(l, TOP), W(r_, TOP), W(r_, gtop), W(l, gtop), nn, CONC, ((0, 0), (r_ - l, 0), (r_ - l, gtop - TOP), (0, gtop - TOP)))
        ms.quad(W(l - 1, gtop), W(r_ + 1, gtop), W(r_ + 1, gtop, .6), W(l - 1, gtop, .6), (0, 1, 0), CONC)
        ms.quad(W(l - 1.5, 6.45, -.0), W(r_ + 1.5, 6.45, 0), W(r_ + 1.5, 6.6, 7), W(l - 1.5, 6.6, 7), (0, 1, 0), CONC)
        portals.append(float(S.s[i]))

# ---------- Bahnsteige
def tidx(T, a, b): return np.flatnonzero((T.s >= a - 1.3) & (T.s <= b + 1.3))
under = lambda s_: bool(tun[int(np.clip(s_ / STEP, 0, n - 1))])
for nm, ps, pn in ST:
    for T, p, tr in ((S, ps, 1), (N, pn, -1)):
        I = tidx(T, p['a'], p['b']); right = (p['side'] == 'r') == (tr == 1); sg = 1 if right else -1
        far = PW
        if p['side'] == 'l':     # Mittelbahnsteig
            far = None
            O = N if T is S else S; dO = np.array([O.line.distance(Point(q)) for q in T.P])
            far = np.maximum(dO / 2 - PO, .6)
        if nm == 'Giebel' and T is N:      # Mittelbahnsteig zu Gleis 3: Rueckkante folgt dem Bogen
            jj = np.array([cKDTree(G3.P).query(q)[0] for q in N.P[I]]); inr = np.array([G3.line.project(Point(q)) for q in N.P[I]]) < G3.s[-1] - .5
            far = np.full(len(N.P), PW); far[I] = np.where(inr, np.minimum(PW, jj - 2 * PO), PW)
        q0, q1 = sg * PO, sg * (PO + far)
        if nm == 'Giebel' and T is N: sweep('platform', I[inr], [(q1 + .28, PH + .004), (q1, PH + .004)], (.86, .86, .84), T)
        sweep('platform', I, [(q0, -.75), (q0, PH - .12)], (.56, .55, .53), T)
        sweep('platform', I, [(q0, PH - .12), (q0 - sg * .04, PH), (sg * (PO + .28), PH)], (.86, .86, .84), T)
        sweep('platform', I, [(sg * (PO + .28), PH), (sg * (PO + .85), PH)], (.66, .66, .64), T)
        sweep('platform', I, [(sg * (PO + .85), PH + .004), (sg * (PO + 1.15), PH + .004)], (.93, .93, .9), T)
        sweep('platform', I, [(sg * (PO + 1.15), PH), (q1, PH), (q1, -.9)], (.70, .69, .66), T)
        for e in (I[0], I[-1]):       # Stirnseiten
            f = far if np.isscalar(far) else far[e]; t = T.T[e] * (-1 if e == I[0] else 1)
            pt = lambda q, y: (T.P[e, 0] + T.N[e, 0] * q, T.h[e] + y, T.P[e, 1] + T.N[e, 1] * q)
            M('platform', *T.P[e], 256).quad(pt(q0, -.8), pt(sg * (PO + f), -.8), pt(sg * (PO + f), PH), pt(q0, PH), (t[0], 0, t[1]), (.58, .57, .55))
        k = (T.s[I[0]] + T.s[I[-1]]) / 2; p['far'] = float(far if np.isscalar(far) else far[I].mean()); p['roof'] = not under(np.interp(k, T.s, S.s[np.clip(np.round(T.ref).astype(int), 0, n-1)] if T is N else S.s))

# ---------- Strassen
roads = []; W_ = dict(motorway=11, trunk=11, primary=10, secondary=9, tertiary=7.5, unclassified=6.5, residential=6, living_street=5, unknown=4, service=3.6, pedestrian=5, track=2.6, cycleway=2, footway=1.8, path=1.4, steps=1.6)
corr = S.line.buffer(REACH)
for r in table('segment'):
    if r['subtype'] != 'road': continue
    g = geom(r['geometry'])
    if not g.intersects(corr): continue
    lv = {'is_bridge': [], 'is_tunnel': []}
    for f in r['road_flags'] or []:
        for v in f['values']:
            if v in lv: lv[v].append(tuple(f['between'] or (0, 1)))
    roads.append(dict(g=g, c=r['class'], b=lv['is_bridge'], t=lv['is_tunnel'], n=(r['names'] or {}).get('primary')))
print('Strassen', len(roads))
# Bahnuebergaenge
cross = []
for r in roads:
    if r['c'] in ('steps', 'path') : continue
    x = r['g'].intersection(S.line)
    for p in getattr(x, 'geoms', [x]):
        if p.is_empty: continue
        p = p.centroid; s_ = S.line.project(p); i = min(int(round(s_ / STEP)), n - 1); f = r['g'].project(p, normalized=True)
        if tun[max(i-2,0):i+3].any() or bri[max(i-4,0):i+5].any() or any(a <= f <= b for a, b in r['b'] + r['t']): continue
        cross.append((s_, W_[r['c']], r['c'], i))
cross.sort(); car = [c for c in cross if c[2] not in ('footway', 'cycleway', 'track', 'pedestrian')]
for s_, w, c, i in cross:
    if any(p['a'] + 6 < s_ < p['b'] - 6 for _, p, _ in ST): continue
    k = max(1, int(round((w / 2 + 1.0) / STEP))); I = np.arange(max(i - k, 0), min(i + k + 1, n))
    col = (.44, .44, .45) if c not in ('footway', 'cycleway') else (.62, .60, .57)
    for q0, q1 in ((EL - 1.2, gap - .79), (gap - .655, gap + .655), (gap + .79, -.79), (-.655, .655), (.79, ER + 1.2)):
        sweep('platform', I, [(q0, -.012), (q1, -.012)], col)
groups = []
for c in car:
    if groups and c[0] - groups[-1][1] < 45: groups[-1][1] = c[0]
    else: groups.append([c[0], c[0]])
print('Uebergaenge', len(cross), 'Kfz-Gruppen', [(round(a), round(b)) for a, b in groups])

# ---------- Bodenkarte (Textur)
LU = {('horticulture', None): (112, 128, 72), ('agriculture', None): (150, 146, 88), ('residential', None): (112, 122, 88), ('developed', None): (138, 136, 130),
      ('park', None): (96, 126, 62), ('managed', None): (98, 130, 62), ('recreation', 'pitch'): (84, 134, 66), ('recreation', None): (120, 130, 84), ('education', None): (132, 134, 116),
      ('horticulture', 'allotments'): (104, 122, 66), ('horticulture', 'vineyard'): (124, 126, 66), ('agriculture', 'meadow'): (110, 138, 66), ('cemetery', None): (92, 116, 64), ('pedestrian', None): (158, 152, 144),
      ('transportation', None): (128, 122, 112), ('recreation', 'track'): (160, 84, 62), ('construction', None): (150, 130, 104)}
polys = []
for tb in ('land_use', 'land', 'water'):
    for f in table(tb):
        g = geom(f['geometry'])
        if g.geom_type not in ('Polygon', 'MultiPolygon') or not g.intersects(corr): continue
        col = {'water': (66, 88, 92)}.get(tb) or LU.get((f['subtype'], f['class'])) or LU.get((f['subtype'], None))
        if tb == 'land': col = {'forest': (62, 88, 44), 'shrub': (84, 106, 56), 'grass': (104, 132, 64)}.get(f['subtype'])
        if col: polys.append((g, col, f['subtype'], tb))
order = {'land_use': 0, 'land': 1, 'water': 2}
polys.sort(key=lambda p: (order[p[3]], -p[0].area))
blds = []
for f in table('building'):
    g = geom(f['geometry'])
    if g.is_empty or not g.intersects(corr) or f['is_underground']: continue
    if g.geom_type == 'MultiPolygon': g = max(g.geoms, key=lambda q: q.area)
    blds.append((g, f))
PX = .25
ptree = STRtree([p[0] for p in polys]); rtree = STRtree([r['g'] for r in roads]); btree = STRtree([b[0] for b in blds])
RC = dict(footway=(150, 146, 140), path=(140, 124, 96), steps=(140, 138, 134), track=(142, 128, 104), cycleway=(136, 118, 112), pedestrian=(158, 152, 146))
blocked = {}; tiles = []; green = {}
inst = {'lamp': []}
for f in table('infrastructure'):
    if f['class'] == 'street_lamp':
        g = geom(f['geometry']).centroid
        if S.line.distance(g) < 300 and S.line.distance(g) > 4: inst['lamp'].append((g.x, float(ground([g.x], [g.y])[0][0]), g.y, 1., rng.uniform(0, 6.28)))
have = cKDTree([(l[0], l[2]) for l in inst['lamp']] or [(0, 0)])
for r in roads:
    if r['c'] in ('residential', 'tertiary', 'secondary', 'primary') and r['g'].distance(S.line) < 220:
        for u in np.arange(12, r['g'].length, 34):
            p = np.array(r['g'].interpolate(u).coords[0]); q = np.array(r['g'].interpolate(u - 1).coords[0]); t = p - q; t /= np.hypot(*t) + 1e-9
            p = p + np.array([-t[1], t[0]]) * (W_[r['c']] / 2 + 1.2)
            if have.query(p)[0] > 28 and kS.query(p)[0] > 7: inst['lamp'].append((p[0], float(ground([p[0]], [p[1]])[0][0]), p[1], 1., math.atan2(-t[0], -t[1]) + math.pi))
xs = S.P[:, 0]; zs = S.P[:, 1]
for tx in range(int((xs.min() - REACH) // TILE), int((xs.max() + REACH) // TILE) + 1):
    for tz in range(int((zs.min() - REACH) // TILE), int((zs.max() + REACH) // TILE) + 1):
        bx = box(tx * TILE, tz * TILE, (tx + 1) * TILE, (tz + 1) * TILE)
        if S.line.distance(bx) > REACH: continue
        near = S.line.distance(bx) < 160; px = PX if near else .5; sz = int(TILE / px)
        im = Image.new('RGB', (sz, sz), (112, 124, 84)); d_ = ImageDraw.Draw(im); mk = Image.new('L', (512, 512), 0); md = ImageDraw.Draw(mk)
        tr = lambda c, s_=1 / px: [((x - tx * TILE) * s_, (z - tz * TILE) * s_) for x, z in np.asarray(c)[:, :2]]
        ebx = bx.buffer(20)
        for k in sorted(ptree.query(ebx)):
            for g in getattr(polys[k][0], 'geoms', [polys[k][0]]):
                g = g.intersection(ebx)
                for q in getattr(g, 'geoms', [g]):
                    if q.geom_type == 'Polygon' and not q.is_empty:
                        d_.polygon(tr(q.exterior.coords), fill=polys[k][1])
        rs = sorted((k for k in rtree.query(ebx)), key=lambda k: W_[roads[k]['c']])
        def line(dr, g, w, fill, s_=1 / px):
            for q in getattr(g, 'geoms', [g]):
                c = tr(q.coords, s_); wi = max(1, int(round(w * s_))); dr.line(c, fill=fill, width=wi, joint='curve')
                r_ = wi / 2 - .5
                if wi > 3:
                    for p in (c[0], c[-1]): dr.ellipse([p[0] - r_, p[1] - r_, p[0] + r_, p[1] + r_], fill=fill)
        def parts(r):
            if not r['t']: return r['g']
            t0 = shapely.union_all([shapely.ops.substring(r['g'], a, b, normalized=True).buffer(.05) for a, b in r['t']]); return r['g'].difference(t0)
        ok = [(roads[k], parts(roads[k])) for k in rs]; ok = [(r, g) for r, g in ok if not g.is_empty]
        CARR = ('primary', 'secondary', 'tertiary', 'unclassified', 'residential', 'living_street')
        for r, g in ok:
            if r['c'] in CARR: line(d_, g, W_[r['c']] + 4.4, (124, 122, 118))
        for r, g in ok: line(d_, g, W_[r['c']], RC.get(r['c'], (74, 75, 78))); line(md, g, W_[r['c']] + 2, 255, 1.)
        for r, g in ok:
            if r['c'] in ('primary', 'secondary', 'tertiary'):
                for q in getattr(g, 'geoms', [g]):
                    for u in np.arange(2, q.length - 3, 9): line(d_, shapely.ops.substring(q, u, u + 3), .16, (165, 165, 160))
        for k in btree.query(ebx):
            md.polygon(tr(blds[k][0].exterior.coords, 1.), fill=255); d_.polygon(tr(blds[k][0].buffer(.8).exterior.coords), fill=(120, 118, 112))
        for a, b in runs(~tun):
            q = LineString(S.P[a:b+1] + S.N[a:b+1] * (gap[a:b+1] / 2)[:, None]); line(d_, q, 9.5, (118, 110, 98)) ; line(md, q, 13, 255, 1.)
        a_ = np.asarray(im.resize((1024, 1024), Image.LANCZOS)).astype(float)
        nz = rng.normal(0, 1, (1024, 1024)); nz = gaussian_filter(nz, 1) * 7 + gaussian_filter(nz, 14) * 110
        a_ = np.clip(a_ + nz[..., None], 0, 255); glow = np.zeros((1024, 1024)); yy, xx = np.mgrid[0:1024, 0:1024]
        for l in inst['lamp']:
            lx, lz = l[0] - math.sin(l[4]) * 1.2, l[2] - math.cos(l[4]) * 1.2; u, v = (lx - tx * TILE) * 2, (lz - tz * TILE) * 2
            if -20 < u < 1044 and -20 < v < 1044:
                x0, x1, y0, y1 = max(int(u) - 22, 0), min(int(u) + 23, 1024), max(int(v) - 22, 0), min(int(v) + 23, 1024)
                r2 = ((xx[y0:y1, x0:x1] - u) ** 2 + (yy[y0:y1, x0:x1] - v) ** 2) / 4; glow[y0:y1, x0:x1] = np.maximum(glow[y0:y1, x0:x1], 235 / (1 + r2 / 14) ** 2 * np.clip(1.4 - r2 / 85, 0, 1))
        Image.fromarray(np.dstack([a_, np.clip(glow, 0, 255)]).astype(np.uint8), 'RGBA').save(f'{TILES}/g_{tx}_{tz}.png')
        green[tx, tz] = (a_[::2, ::2, 1] - np.maximum(a_[::2, ::2, 0], a_[::2, ::2, 2])) > 6
        blocked[tx, tz] = np.asarray(mk) > 0; tiles.append((tx, tz))
print('Kacheln', len(tiles))
def free(x, z):
    k = (int(x // TILE), int(z // TILE))
    return k in blocked and not blocked[k][min(int(z - k[1] * TILE), 511), min(int(x - k[0] * TILE), 511)]

# ---------- Gelaendenetz
HOLES = shapely.union_all([WELL, *PITS.values()])
def terrain(x0, z0, size, res, tx, tz):
    m = int(size / res) + 1; X, Z = np.meshgrid(x0 + np.arange(m) * res, z0 + np.arange(m) * res)
    H, Zn, _ = ground(X, Z)
    gx = np.gradient(H, res, axis=1); gz = np.gradient(H, res, axis=0); nr = np.stack([-gx, np.ones_like(H), -gz], -1); nr /= np.linalg.norm(nr, axis=-1)[..., None]
    V = np.stack([X, H, Z], -1).reshape(-1, 3); uv = np.stack([(X - tx * TILE) / TILE, (Z - tz * TILE) / TILE], -1).reshape(-1, 2)
    j, i = np.meshgrid(np.arange(m - 1), np.arange(m - 1), indexing='ij'); a = (j * m + i).ravel()
    f = np.concatenate([np.column_stack([a, a + 1, a + m]), np.column_stack([a + 1, a + m + 1, a + m])]); zf = Zn.ravel()[f]
    f = f[~((zf == 1).any(1) & (zf == 2).any(1))]
    for pg in (WELL, *PITS.values()):
        if len(f) and pg.intersects(box(x0, z0, x0 + size, z0 + size)): tp = np.stack([X, Z], -1).reshape(-1, 2)[f]; f = f[~np.array([pg.intersects(Polygon(q)) for q in tp])]
    # ferne Kacheln zu groesseren Netzen zusammenfassen: weniger Zeichenaufrufe
    g = 512 if res > 8 else 256 if res > 4 else int(size); ms = meshes.setdefault((f'ground_{tx}_{tz}', int(x0 // g * g), int(z0 // g * g), g), Mesh()); ms.add(V, nr.reshape(-1, 3), uv, (1, 1, 1), f)
    for e in (np.arange(m), np.arange(m) + m * (m - 1), np.arange(m) * m, np.arange(m) * m + m - 1):     # Schuerzen gegen Spalten
        lo = V[e].copy(); lo[:, 1] -= np.where(Zn.ravel()[e] == 2, .3, 2.5 if res < 5 else 9); k = np.arange(m - 1)      # ueber Tunneln nicht in die Roehre ragen
        ed = LineString(V[e][:, [0, 2]])
        if ed.intersects(HOLES): k = k[~np.array([LineString(V[e][j:j + 2][:, [0, 2]]).intersects(HOLES) for j in k])]
        ms.add(np.concatenate([V[e], lo]), (0, 1, 0), np.concatenate([uv[e], uv[e]]), (1, 1, 1), np.concatenate([np.column_stack([k, k + 1, k + m]), np.column_stack([k + 1, k + m + 1, k + m])]))
for tx, tz in tiles:
    for a in range(4):
        for b in range(4):
            x0, z0 = tx * TILE + a * 128, tz * TILE + b * 128; dd = S.line.distance(box(x0, z0, x0 + 128, z0 + 128))
            terrain(x0, z0, 128, 2 if dd < 45 else 8 if dd < 250 else 16, tx, tz)

# ---------- Gebaeude
WALLS = [(.93, .90, .82), (.90, .86, .76), (.95, .94, .90), (.86, .80, .70), (.82, .78, .74), (.93, .85, .70), (.80, .84, .82), (.88, .76, .66)]
ROOFS = [(.52, .27, .19), (.45, .24, .18), (.38, .24, .20), (.34, .32, .32), (.56, .33, .23)]
openline = shapely.union_all([LineString(S.P[a:b+1] + S.N[a:b+1] * (gap[a:b+1] / 2)[:, None]).buffer(6.5, cap_style='flat') for a, b in runs(~tun) if b > a])
nb = 0
for g, f in blds:
    if f['id'].startswith('b20ad550'):         # Empfangsgebaeude Feuerbach: eigenes Modell (world.gd), Lage aus dem Grundriss
        rc = np.array(g.minimum_rotated_rectangle.exterior.coords)[:4]; e_ = [(rc[k], rc[(k + 1) % 4]) for k in range(4)]; e_ = sorted(e_, key=lambda q: -np.hypot(*(q[1] - q[0])))[:2]
        a, b = min(e_, key=lambda q: S.line.distance(Point((q[0] + q[1]) / 2))); nv = (a + b) / 2 - np.array(g.centroid.coords[0]); nv /= np.hypot(*nv)
        landmark = dict(x=round(float((a + b)[0] / 2), 2), z=round(float((a + b)[1] / 2), 2), y=round(float(ground(rc[:, 0], rc[:, 1])[0].min()), 2), yaw=round(math.atan2(nv[0], nv[1]), 4), len=round(float(np.hypot(*(b - a))), 1), dep=round(float(g.area / np.hypot(*(b - a))) + 1, 1)); print('Bahnhof', landmark); continue
    if g.intersects(openline) or g.intersects(WELL) or g.intersection(ALLPIT).area > 1.: continue
    g = g.simplify(.4); A = g.area
    if A < 9 or g.geom_type != 'Polygon': continue
    cl = f['class']; st_ = f['subtype']; c = g.centroid
    H = f['height'] or (f['num_floors'] and f['num_floors'] * 3.0 + .8)
    if not H: H = {'garage': 2.6, 'garages': 2.6, 'carport': 2.6, 'shed': 2.4, 'hut': 2.4, 'allotment_house': 2.5, 'apartments': 11.5, 'industrial': 9, 'house': 6.4, 'church': 14, 'office': 14}.get(cl) or (2.6 if A < 45 else 6.4 if A < 220 else 10 if A < 900 else 8.5)
    HOCH = 0
    if st_ == 'residential' or cl == 'apartments':       # Hochhaeuser Giebel, Wohnbloecke Siedlung: Hoehe, Farbe und Balkone nach Ansicht
        u_ = S.line.project(c); i_ = int(np.clip(u_ / STEP, 0, n - 1)); q_ = float((np.array([c.x, c.y]) - S.P[i_]) @ S.N[i_])
        if 1700 < u_ < 2010 and 10 < q_ < 45 and H > 19: HOCH = 1; H = 37.
        elif 640 < u_ < 830 and 8 < q_ < 50 and A > 150: HOCH = 2; H = 14.
    H *= rng.uniform(.94, 1.06); ext = np.array(shapely.geometry.polygon.orient(g).exterior.coords)[:-1]
    base = float(ground(ext[:, 0], ext[:, 1])[0].min()) ; mr = g.minimum_rotated_rectangle; rect = mr.geom_type == 'Polygon' and A / mr.area > .86
    rs_ = f['roof_shape']; gable = rect and H < 16 and A > 50 and (rs_ in ('gabled', 'hipped', 'half_hipped', 'gambrel') or (rs_ is None and A < 420 and (st_ in ('residential', None))))
    wc = (.42, .62, .64) if (f['names'] or {}).get('primary') == 'VHS' else WALLS[rng.integers(8)] if st_ in (None, 'residential') else [(.80, .80, .78), (.72, .74, .75), (.87, .84, .78)][rng.integers(3)]
    if HOCH: gable = False; wc = [(.76, .67, .52), (.90, .89, .76)][HOCH - 1]
    seed = rng.random(); ms = M('building', c.x, c.y, 256); L = 0.; small = H < 3.2 or cl in ('greenhouse',)
    if gable:
        rc = np.array(shapely.geometry.polygon.orient(mr).exterior.coords)[:4]
        if np.hypot(*(rc[1] - rc[0])) < np.hypot(*(rc[2] - rc[1])): rc = np.roll(rc, -1, 0)
        ext = rc
    for k in range(len(ext)):
        p, q = ext[k], ext[(k + 1) % len(ext)]; e = q - p; ln = np.hypot(*e)
        if ln < .05: continue
        nr = np.array([e[1], 0, -e[0]]) / ln
        ms.quad((p[0], base - 1.5, p[1]), (q[0], base - 1.5, q[1]), (q[0], base + H, q[1]), (p[0], base + H, p[1]), nr, (*wc, 0. if small else .1 + .9 * seed), ((0, -1.5), (ln, -1.5), (ln, H), (0, H)))
    if HOCH:       # Balkone an den laengeren Fassaden
        bm = M('vcol', c.x, c.y, 256); bc = [(.93, .93, .91), (.84, .66, .62)][HOCH - 1]
        for k in range(len(ext)):
            p, q = ext[k], ext[(k + 1) % len(ext)]; e = q - p; ln = np.hypot(*e)
            if ln < 9: continue
            e = e / ln; nn = np.array([e[1], -e[0]])
            for fr in ((.25, .75) if ln > 17 else (.5,)):
                for fl in range(1, int(H / 2.85)):
                    y0 = base + fl * 2.85; a = p + e * (ln * fr - 1.7); b = p + e * (ln * fr + 1.7); a2, b2 = a + nn * 1.3, b + nn * 1.3; W3 = lambda v, y: (v[0], y, v[1])
                    bm.quad(W3(a2, y0), W3(b2, y0), W3(b2, y0 + 1.15), W3(a2, y0 + 1.15), (nn[0], 0, nn[1]), bc)
                    for v, v2, sg_ in ((a, a2, -1), (b, b2, 1)): bm.quad(W3(v, y0), W3(v2, y0), W3(v2, y0 + 1.15), W3(v, y0 + 1.15), (e[0] * sg_, 0, e[1] * sg_), bc)
                    for y, sg_ in ((y0, -1), (y0 + .12, 1)): bm.quad(W3(a, y), W3(b, y), W3(b2, y), W3(a2, y), (0, sg_, 0), bc)
    rcoll = np.array(ROOFS[rng.integers(5)]) if gable or rs_ in ('gabled', 'hipped') else np.array((.42, .41, .40)) * rng.uniform(.8, 1.2)
    rm = M('vcol', c.x, c.y, 256)
    if gable:
        a, b, c_, d4 = rc; w = np.hypot(*(c_ - b)); len_ = np.hypot(*(b - a)); rh = min(w * .5 * .85, 5.2); u = (b - a) / np.hypot(*(b - a)); v = (c_ - b) / w; o = .45; y = base + H; yo = y - o * rh / (w / 2)
        m1, m2 = (a + d4) / 2 - u * o * .6, (b + c_) / 2 + u * o * .6; a1, b1, c1, d1 = a - v*o - u*o*.6, b - v*o + u*o*.6, c_ + v*o + u*o*.6, d4 + v*o - u*o*.6
        n1 = np.array([-v[0] * rh, w / 2, -v[1] * rh]); n2 = np.array([v[0] * rh, w / 2, v[1] * rh]); P3 = lambda p, h_: (p[0], h_, p[1])
        rm.quad(P3(a1, yo), P3(b1, yo), P3(m2, y + rh), P3(m1, y + rh), n1 / np.linalg.norm(n1), (*rcoll, .5), ((0, 0), (len_, 0), (len_, w * .65), (0, w * .65))); rm.quad(P3(c1, yo), P3(d1, yo), P3(m1, y + rh), P3(m2, y + rh), n2 / np.linalg.norm(n2), (*rcoll, .5), ((0, 0), (len_, 0), (len_, w * .65), (0, w * .65)))
        for p, q, sgn in ((a, d4, -1), (b, c_, 1)):
            ms.add([P3(p, y), P3(q, y), P3((p + q) / 2, y + rh)], (u[0] * sgn, 0, u[1] * sgn), (0, -5), (*wc, 0.), [[0, 1, 2]])
    else:
        t = earcut.triangulate_float64(ext, np.array([len(ext)], np.uint32)).reshape(-1, 3)
        rm.add(np.column_stack([ext[:, 0], np.full(len(ext), base + H), ext[:, 1]]), (0, 1, 0), (0, 0), rcoll, t)
    nb += 1
print('Gebaeude', nb)

# ---------- Baeume, Laternen, Masten, Schwellen als Instanzen
inst |= {'tree_a': [], 'tree_b': [], 'sleeper': [], 'mast': [], 'tunnel_lamp': [], 'grass': []}
cand = []
for f in table('land'):
    g = geom(f['geometry'])
    if not g.intersects(corr): continue
    if f['class'] == 'tree': cand.append((g.x, g.y, 1.))
    elif f['class'] == 'tree_row':
        for q in getattr(g, 'geoms', [g]):
            if q.geom_type == 'LineString': cand += [(*q.interpolate(u).coords[0], 1.) for u in np.arange(0, q.length, 9)]
    elif f['subtype'] in ('forest', 'shrub') and 'Polygon' in g.geom_type:
        g = g.intersection(S.line.buffer(330))
        if g.is_empty: continue
        x0, y0, x1, y1 = g.bounds; k = int((x1 - x0) * (y1 - y0) / (75 if f['subtype'] == 'forest' else 55)); q = np.column_stack([rng.uniform(x0, x1, k), rng.uniform(y0, y1, k)])
        q = q[shapely.contains_xy(g, q[:, 0], q[:, 1])]; cand += [(*p, 1.05 if f['subtype'] == 'forest' else .4) for p in q]
for k in range(16000):         # Gaerten
    i = rng.integers(n); a = rng.uniform(-170, 170); p = S.P[i] + S.N[i] * a
    cand.append((*p, rng.uniform(.3, .75)))
seen = set()
for x, z, sc in cand:
    k = (int(x // 3), int(z // 3))
    if k in seen or not free(x, z): continue
    seen.add(k); h = float(ground([x], [z])[0][0]); dd, i = kS.query((x, z))
    if dd < 8 and not tun[i] or WELL.distance(Point(x, z)) < 3.5 or ALLPIT.distance(Point(x, z)) < 2.5 or BUS90.contains(Point(x, z)) or G3.line.distance(Point(x, z)) < 5 or W13.line.distance(Point(x, z)) < 5: continue
    inst['tree_b' if rng.random() < .2 else 'tree_a'].append((x, h - .15, z, sc * rng.uniform(.75, 1.25), rng.uniform(0, 6.28)))
for u in np.arange(1836, 1932, 6.5):      # Baumreihe zwischen Gleis 3 und Engelbergstrasse
    q = np.interp(u, [1836, 1891, 1932], [-12.6, -8.3, -7.2]); x, z = wpt(u, q); inst['tree_a'].append((x, float(ground([x], [z])[0][0]) - .1, z, rng.uniform(.62, .8), rng.uniform(0, 6.28)))
for T in (S, N):
    for u in np.arange(.3, T.L, .65):
        x, z = (np.interp(u, T.s, T.P[:, k]) for k in (0, 1)); i = min(int(u / STEP), len(T.P) - 1)
        inst['sleeper'].append((x, float(np.interp(u, T.s, T.h)) - .21, z, 1., math.atan2(-T.T[i, 0], -T.T[i, 1])))
for T in SIDE:
    for u in np.arange(.3, T.s[-1], .65):
        x, z, y = np.interp(u, T.s, T.P[:, 0]), np.interp(u, T.s, T.P[:, 1]), np.interp(u, T.s, T.h); i = min(int(u / STEP), len(T.P) - 1)
        inst['sleeper'].append((x, y - .212, z, 1., math.atan2(-T.T[i, 0], -T.T[i, 1])))
for i in range(0, n, 1):
    if tun[i] or bri[i] or pitm[i]: continue
    for sd, E in ((1, ER[i]), (-1, -EL[i])):
        for _ in range(6):
            q = E + .9 + rng.exponential(3.2); p = S.P[i] + sd * S.N[i] * q + S.T[i] * rng.uniform(-1.3, 1.3)
            if q > 16 or not free(*p) or BUS90.contains(Point(*p)): continue
            k = (int(p[0] // TILE), int(p[1] // TILE))
            if green[k][min(int(p[1] - k[1] * TILE), 511), min(int(p[0] - k[0] * TILE), 511)]: inst['grass'].append((p[0], float(ground([p[0]], [p[1]])[0][0]) - .03, p[1], rng.uniform(.5, 1.25), rng.uniform(0, 6.28)))
u = 20.; plats = [(p['a'], p['b']) for _, p, _ in ST]
while u < S.L - 5:
    i = int(u / STEP); yaw = math.atan2(-S.T[i, 0], -S.T[i, 1])
    if not tun[i] and u > gE:
        if any(abs(u - c[0]) < 7 for c in cross): u += 7; continue
        q_ = S.P[i] + S.N[i] * ER[i]; inst['mast'].append((q_[0], rail[i], q_[1], ER[i], EL[i], gap[i], yaw))
    u += 38
for a, b in runs(tun):
    for i in range(a + 2, b, 6): inst['tunnel_lamp'].append((S.P[i, 0] + S.N[i, 0] * (EL[i] + .1), rail[i] + 3.6, S.P[i, 1] + S.N[i, 1] * (EL[i] + .1), 1., math.atan2(-S.T[i, 0], -S.T[i, 1])))
print({k: len(v) for k, v in inst.items()}); print('Gleisabstand an Masten', np.percentile([-m[5] for m in inst['mast']], [0, 10, 25, 50, 75, 100]).round(2))

# ---------- Fahrdaten je Richtung
def direction(T, rev, idx_p):
    o = -1 if rev else 1; P = T.P[::o]; H = T.h[::o]; s = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; L = s[-1]; f = (lambda u: L - u) if rev else (lambda u: u)
    k = np.abs(gaussian_filter(T.k, 7))[::o]; tn = np.interp(T.ref, np.arange(n), tun.astype(float))[::o] > .5
    own = np.interp(np.interp(T.ref, np.arange(n), S.s), [0, 5090, 5100, 7060, 7070, 1e5], [0, 0, 1, 1, 0, 0])[::o]
    v = np.where(tn | (own > .5), 70, 60).astype(float); v = np.minimum(v, np.sqrt(1.35 / np.maximum(k, 1e-5)) * 3.6)
    to_T = lambda u: np.interp(np.interp(u, S.s, np.arange(n)), T.ref, T.s)
    for a, b in groups:
        a, b = sorted((f(float(to_T(a))), f(float(to_T(b))))); v[(s > a - 45) & (s < b + 15)] = np.minimum(v[(s > a - 45) & (s < b + 15)], 50)
    v = np.floor(v / 10) * 10; v = np.maximum(v, 20)
    from scipy.ndimage import minimum_filter1d, maximum_filter1d
    v = minimum_filter1d(v, 21)
    lim = []       # Abschnitte mind. 70 m, sonst mit niedrigerem Nachbarn verschmelzen
    r_ = [[0, v[0]]]
    for i in range(1, len(v)):
        if v[i] != r_[-1][1]: r_.append([i, v[i]])
    ch = True
    while ch:
        ch = False
        for j in range(1, len(r_) - 1):
            if (r_[j+1][0] - r_[j][0]) * STEP < 200 and r_[j][1] > min(r_[j-1][1], r_[j+1][1]):
                r_[j][1] = max(min(r_[j][1], r_[j-1][1]), min(r_[j][1], r_[j+1][1])) if r_[j][1] > max(r_[j-1][1], r_[j+1][1]) else min(r_[j-1][1], r_[j+1][1]); ch = True; break
        r2 = [r_[0]]
        for q in r_[1:]:
            if q[1] != r2[-1][1]: r2.append(q)
        r_ = r2
    lim = [[float(s[i]), float(x)] for i, x in r_]
    st = []
    for e in (ST[::-1] if rev else ST):
        p = e[idx_p]; a, b = sorted((f(p['a']), f(p['b']))); st.append(dict(name=e[0], a=round(a, 1), b=round(b, 1), stop=round(b - 3, 1), side=p['side'], far=round(p['far'], 2), roof=p['roof']))
    sig = []
    for a, b in groups:
        a, b = sorted((f(float(to_T(a))), f(float(to_T(b))))); x = a - 14; ex = False
        for q in st:
            if q['a'] - 25 < x < q['b'] + 6: x = q['b'] + 1.5; ex = True
        if x < a - 3 and x > 30: sig.append(dict(s=round(float(x), 1), a=round(a, 1), b=round(b, 1), exit=ex))
    for q in st[:-1]:       # Ausfahrsignal in jeder Station
        if not any(abs(g['s'] - q['b'] - 1.5) < 30 for g in sig): sig.append(dict(s=q['b'] + 1.5, a=0, b=0, exit=True))
    sig.sort(key=lambda g: g['s'])
    return dict(p=np.column_stack([P[:, 0], H, P[:, 1]]).round(3).ravel().tolist(), s=s.round(3).tolist(), length=float(L), tunnel=[[float(s[a]), float(s[b])] for a, b in runs(tn)], limits=lim, stations=st, signals=sig, xs=[round(f(float(to_T(c[0]))), 1) for c in cross])
data = dict(east=direction(S, False, 1), west=direction(N, True, 2), portals=portals, landmark=landmark, wgp=dict(a=WA, b=WB, q=WQ, gap=round(float(gap[hall].mean()), 2), rim=np.column_stack([np.array(WELL.exterior.coords)[:, 0], ground(*np.array(WELL.exterior.coords).T)[0] + .18, np.array(WELL.exterior.coords)[:, 1]]).round(2).ravel().tolist()))
def joined(parts):
    P = np.concatenate([p for p, _ in parts]); H = np.concatenate([h for _, h in parts]); k = np.r_[True, np.hypot(*np.diff(P, axis=0).T) > .6]; P, H = P[k], H[k]
    P = np.column_stack([gaussian_filter(P[:, i], 1.0, mode='nearest') for i in (0, 1)]); s = np.r_[0, np.cumsum(np.hypot(*np.diff(P, axis=0).T))]; return P, H, s
def cut(T, a, b):            # Abschnitt zwischen Sued-km a -> b
    pr = getattr(T, 'pr', None); pr = np.interp(T.ref, np.arange(n), S.s) if pr is None else pr; i = np.flatnonzero((pr >= min(a, b)) & (pr <= max(a, b))); i = i if (pr[i[-1]] > pr[i[0]]) == (b > a) else i[::-1]; return T.P[i], T.h[i]
S.ref = np.arange(n) if not hasattr(S, 'ref') else S.ref
def leg(parts):              # parts: [(Kennung, Gleis, von km, bis km)] -> Punkte, Laenge, Abschnitte
    pt_ = [cut(T, a, b) for _, T, a, b in parts]; P, H, s_ = joined(pt_); l = LineString(P); tk = []
    for (c_, T, a, b), (q, _) in zip(parts, pt_):
        k0, k1 = S.line.project(Point(q[0])), S.line.project(Point(q[-1])); tk.append([c_, round(l.project(Point(q[0])), 1), round(l.project(Point(q[-1])), 1), round(k0, 1), round(k1, 1)])
    return P, H, s_, l, tk
def pack(P, H, s_, tk): return dict(p=np.column_stack([P[:, 0], H, P[:, 1]]).round(3).ravel().tolist(), s=s_.round(3).tolist(), length=float(s_[-1]), tk=tk)
def overlay(lim, a, b, v):   # Abschnitt a..b auf hoechstens v begrenzen
    at = lambda u: [x for x in lim if x[0] <= u][-1][1]; end = at(b); cutp = sorted({q[0] for q in lim if a < q[0] < b}); out = [q for q in lim if q[0] < a] + [[a, min(v, at(a))]] + [[c, min(v, at(c))] for c in cutp] + [[b, end]] + [q for q in lim if q[0] > b]
    r = []
    for q in out:
        if not r or r[-1][1] != q[1]: r.append([round(float(q[0]), 1), float(q[1])])
    return r
E_, inf = S.L, 9e9; kF = XF.pr.max(); kf = XF.pr.min()
LEG = dict(E1=([('S', S, 0, E_)], 'east'), E2=([('N', N, 0, XG0), ('D', XB, 0, inf), ('S', S, XG1, E_)], 'east'),
           W1=([('S', S, E_, kF), ('D', XF, inf, 0), ('N', N, kf, 0)], 'west'), W2=([('S', S, E_, kF), ('D', XF, inf, 0), ('N', N, kf, XG1), ('D', XA, inf, 0), ('S', S, XG0, 0)], 'west'))
data['legs'] = {}
for k, (parts, d_) in LEG.items():
    P, H, s_, l, tk = leg(parts); base = data[d_]; bp = np.array(base['p']).reshape(-1, 3); bs_ = np.array(base['s']); f = lambda u: float(l.project(Point(np.interp(u, bs_, bp[:, 0]), np.interp(u, bs_, bp[:, 2]))))
    q = pack(P, H, s_, tk); k2 = lambda km: min((max(min(c, d) - km, km - max(c, d), 0), a + (km - c) / (d - c) * (b - a)) for _, a, b, c, d in tk)[1]
    st = []
    for x in base['stations']:
        a, b = f(x['a']), f(x['b']); y = dict(x, a=round(a, 1), b=round(b, 1), stop=round(b - 3, 1))
        if x['name'] == 'Gerlingen' and k in ('E2', 'W2'): y['side'] = 'r'
        if x['name'] == 'Gerlingen' and k != 'E1':       # Doppelzug passt nach dem Wenden in beide Fahrwege
            en = q['length']; y |= dict(E2=dict(a=-8., b=80.5, stop=79.), W1=dict(a=round(en - 82.5, 1), b=round(en - .5, 1), stop=round(en - 3.5, 1)), W2=dict(a=round(en - 86, 1), b=round(en - 4, 1), stop=round(en - 7, 1)))[k]
        st.append(y)
    lim = [[round(f(a), 1) if a > 0 else 0., v] for a, v in base['limits']]; sig = [dict(g, s=round(f(g['s']), 1), a=round(f(g['a']), 1) if g['b'] else 0, b=round(f(g['b']), 1) if g['b'] else 0, kind='') for g in base['signals']]
    if d_ == 'east':
        lim = overlay(lim, st[-1]['b'] + 2, q['length'] - .1, 30); sig = [g for g in sig if not (g['exit'] and abs(g['s'] - st[-1]['b']) < 25)] + [dict(s=round(st[-1]['b'] + 1.5, 1), a=0, b=0, exit=True, kind='abstellung')]
        if k == 'E2': lim = overlay(lim, 0, k2(XG1) + 5, 30)
        for g in sig:
            if g['exit'] and g['s'] < 110: g['kind'] = 'gerlingen'; g['s'] = 82.5 if k == 'E2' else g['s']
        q['turn'] = round(k2(kF), 1)
    else:
        lim = overlay(lim, 0., k2(kf) + 5, 30); sig = [dict(s=round(k2(kF + 7), 1), a=0, b=0, exit=False, kind='wende')] + [g for g in sig if abs(g['s'] - k2(290)) > 60] + [dict(s=round(k2(290), 1), a=0, b=0, exit=False, kind='einfahrt')]
        lim = overlay(lim, k2(XG1 + 6), q['length'] - .1, 30 if k == 'W2' else 40)
    sig.sort(key=lambda g: g['s']); q |= dict(stations=st, limits=lim, signals=sig, tunnel=[[f(a) if a > 0 else 0., f(b)] for a, b in base['tunnel']], xs=[round(f(x), 1) for x in base['xs']])
    data['legs'][k] = q; print(k, round(q['length']), [(t[0], t[1], t[2]) for t in tk], 'Sprung', round(float(np.diff(s_).max()), 1), 'Halte', [x['stop'] for x in st][:2], st[-1]['stop'], lim[-3:], [(g['s'], g['kind']) for g in sig if g['kind']])
BR = dict(u16w=([('N', N, S.L, G3.pr.max()), ('G', G3, inf, 0)], 'west', 'Giebel'), u16e=([('G', G3, 0, inf), ('N', N, G3.pr.max(), X16.pr.min()), ('D', X16, 0, inf), ('S', S, X16.pr.max(), E_)], 'east', 'Giebel'),
          u13w=([('N', N, S.L, X13.pr.max()), ('D', X13, inf, 0), ('S', S, X13.pr.min(), W13.pr.max()), ('W', W13, inf, 0)], 'west', None), u13e=([('W', W13, 0, inf), ('S', S, W13.pr.max(), E_)], 'east', None))
for k, (parts, d_, own_) in BR.items():
    P, H, s_, l, tk = leg(parts); st = []; full = np.array(data[d_]['p']).reshape(-1, 3)
    for q in data[d_]['stations']:
        i = int(np.argmin(np.abs(np.array(data[d_]['s']) - q['stop']))); x = Point(full[i, 0], full[i, 2])
        if l.distance(x) < .6 and q['name'] != own_: st.append(dict(name=q['name'], stop=round(float(l.project(x)), 1), side=q['side']))
    if own_: st = st + [dict(name=own_, stop=round(float(s_[-1]) - 3, 1), side='l')] if d_ == 'west' else [dict(name=own_, stop=41., side='r')] + st
    else: st = st + [dict(name='Wendegleis', stop=round(float(s_[-1]) - 4, 1), side='')] if d_ == 'west' else [dict(name='Wendegleis', stop=45., side='')] + st
    data['legs'][k] = pack(P, H, s_, tk) | dict(stations=st); print(k, round(s_[-1]), 'Sprung', round(float(np.diff(s_).max()), 1), len(st))
data['pits'] = {k: np.column_stack([np.array(v.exterior.coords)[:, 0], ground(*np.array(v.exterior.coords).T)[0] + .04, np.array(v.exterior.coords)[:, 1]]).round(2).ravel().tolist() for k, v in PITS.items()}
data['tends'] = dict(gE=gE, lW=lW, lE=lE, fE=fE)
data['buffers'] = [[float(T.P[e, 0]), float(T.h[e]), float(T.P[e, 1]), math.atan2(*(T.T[e] * d__))] for T, e, d__ in ((G3, -1, 1), (W13, -1, 1), (W13b, -1, 1), (S, 0, -1), (N, 0, -1))]
data['g3'] = np.column_stack([G3.P[:, 0], G3.h, G3.P[:, 1]]).round(2).ravel().tolist()
ways = []
for r in roads:
    if r['c'] in ('primary', 'secondary', 'tertiary', 'residential', 'unclassified') and not r['b'] and not r['t'] and r['g'].distance(S.line) < 160 and r['g'].length > 60:
        g = r['g']; c = np.array([g.interpolate(u).coords[0] for u in np.linspace(0, g.length, max(2, int(g.length / 6)))]); h, zn, _ = ground(c[:, 0], c[:, 1]); _, i = kS.query(c)
        h = np.where(zn == 1, rail[i], h); xs_ = []
        x = g.intersection(S.line)
        for p in getattr(x, 'geoms', [x]):
            if not p.is_empty and not tun[min(int(S.line.project(p.centroid) / STEP), n - 1)]: xs_.append([round(g.project(p.centroid), 1), round(S.line.project(p.centroid), 1)])
        ways.append(dict(c=r['c'], w=W_[r['c']], p=np.column_stack([c[:, 0], h, c[:, 1]]).round(2).ravel().tolist(), x=xs_))
data['ways'] = ways; data['tiles'] = tiles
json.dump(data, open(os.path.join(ROOT, 'game', 'data', 'route.json'), 'w'), ensure_ascii=False, separators=(',', ':'))
json.dump({k: np.asarray(v).round(3).ravel().tolist() for k, v in inst.items()}, open(os.path.join(OUT, 'inst.json'), 'w'), separators=(',', ':'))
for w in ('east', 'west'):
    print(w, 'Limits', [(int(a), int(b)) for a, b in data[w]['limits']], 'Signale', [(q['s'], q['exit']) for q in data[w]['signals']])
# KML zur Kontrolle in Google Earth
kml = ['<?xml version="1.0" encoding="UTF-8"?><kml xmlns="http://www.opengis.net/kml/2.2"><Document><name>U6 Gerlingen - Feuerbach Bahnhof</name>']
for nm, T, col in (('Gleis Richtung Feuerbach', S, 'ff00d7ff'), ('Gleis Richtung Gerlingen', N, 'ff0080ff')):
    lo, la = xz2ll(*T.P.T); kml.append(f'<Placemark><name>{nm}</name><Style><LineStyle><color>{col}</color><width>3</width></LineStyle></Style><LineString><tessellate>1</tessellate><coordinates>' + ' '.join(f'{a:.6f},{b:.6f},0' for a, b in zip(lo, la)) + '</coordinates></LineString></Placemark>')
for nm, p, _ in ST:
    q = S.line.interpolate((p['a'] + p['b']) / 2); lo, la = xz2ll(q.x, q.y); kml.append(f'<Placemark><name>{nm}</name><Point><coordinates>{lo:.6f},{la:.6f},0</coordinates></Point></Placemark>')
open(os.path.join(ROOT, 'packaging', 'u6-strecke.kml'), 'w').write(''.join(kml) + '</Document></kml>')
# Binaerausgabe
hdr = []; off = 0; tot = 0
with open(os.path.join(OUT, 'world.bin'), 'wb') as fo:
    for k, ms in meshes.items():
        v, nr, uv, c, i = ms.done(); o = v.mean(0).round(); v = v - o
        rec = dict(mat=k[0], o=o.tolist(), nv=len(v), ni=i.size, off=off); 
        for a in (v.astype('<f4'), nr.astype('<f4'), uv.astype('<f4'), c.astype('<f4'), i.astype('<i4')): b = a.tobytes(); fo.write(b); off += len(b)
        hdr.append(rec); tot += len(i)
json.dump(hdr, open(os.path.join(OUT, 'world.json'), 'w')); print('Netze', len(hdr), 'Dreiecke', tot, 'MB', off / 1e6)
