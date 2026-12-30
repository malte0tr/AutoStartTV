"""Trasse der U6 Gerlingen - Feuerbach Bf aus Overture/OSM-Daten + Hoehenmodell.

Koordinaten: x = Ost, z = Sued (Meter, Ursprung LON0/LAT0), y = Hoehe.
"""
import os, math, io, urllib.request, functools
import numpy as np, shapely, pyarrow.parquet as pq
from shapely.geometry import LineString, Point
from shapely.ops import linemerge
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.sparse import diags
from scipy.sparse.linalg import spsolve

GEO = os.environ.get('U6_GEODATA', os.path.join(os.path.dirname(__file__), '..', 'geodata'))
LON0, LAT0 = 9.115, 48.807
MX = 111320 * math.cos(math.radians(LAT0)) * 1.00112
MY = 111206.0
STEP = 2.5
# Bahnsteigbereiche (Suedgleis-km): hier hoechstens 2,0 % Neigung
FLAT = [(0, 90), (645, 745), (1310, 1530), (1780, 1875), (2170, 2260), (2790, 2880), (3280, 3380), (3640, 3740), (4182, 4276),
        (5000, 5095), (5850, 6065), (6475, 6570), (7063, 7156), (7800, 7900), (8550, 8642)]
NAMES = ['Gerlingen', 'Gerlingen Siedlung', 'Breitwiesen', 'Giebel', 'Salamanderweg', 'Bergheimer Hof',
         'Wolfbusch', 'Rastatter Straße', 'Weilimdorf Löwen-Markt', 'Landauer Straße', 'Feuerbach Pfostenwäldle',
         'Sportpark Feuerbach', 'Föhrich', 'Wilhelm-Geiger-Platz', 'Feuerbach Bahnhof']

def ll2xz(lon, lat): return (np.asarray(lon) - LON0) * MX, -(np.asarray(lat) - LAT0) * MY
def xz2ll(x, z): return np.asarray(x) / MX + LON0, -np.asarray(z) / MY + LAT0
def geom(b):
    return shapely.transform(shapely.from_wkb(b), lambda c: np.column_stack(ll2xz(c[:, 0], c[:, 1])))
@functools.lru_cache(None)
def table(n): return pq.read_table(os.path.join(GEO, n + '.parquet')).to_pylist()

class DEM:
    Z = 14
    def __init__(s):
        n = 2 ** s.Z
        f = lambda lon, lat: ((lon + 180) / 360 * n, (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n)
        x0, y0 = f(9.045, 48.835); x1, y1 = f(9.19, 48.78)
        s.x0, s.y0 = int(x0), int(y0); W, H = int(x1) - s.x0 + 1, int(y1) - s.y0 + 1
        a = np.zeros((H * 256, W * 256))
        os.makedirs(os.path.join(GEO, 'dem'), exist_ok=True)
        for i in range(W):
            for j in range(H):
                p = os.path.join(GEO, 'dem', f'{s.Z}_{s.x0+i}_{s.y0+j}.png')
                if not os.path.exists(p):
                    u = f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{s.Z}/{s.x0+i}/{s.y0+j}.png'
                    open(p, 'wb').write(urllib.request.urlopen(u).read())
                t = np.asarray(Image.open(p).convert('RGB')).astype(float)
                a[j*256:j*256+256, i*256:i*256+256] = t[..., 0]*256 + t[..., 1] + t[..., 2]/256 - 32768
        s.a = gaussian_filter(a, 4)
    def __call__(s, x, z):
        lon, lat = xz2ll(x, z); n = 2 ** s.Z
        px = ((lon + 180) / 360 * n - s.x0) * 256 - .5
        py = ((1 - np.arcsinh(np.tan(np.radians(lat))) / math.pi) / 2 * n - s.y0) * 256 - .5
        return map_coordinates(s.a, [py, px], order=1, mode='nearest')

def seg(pref):
    for r in table('segment'):
        if r['id'].startswith(pref):
            g = geom(r['geometry'])
            rng = {'tunnel': [], 'bridge': []}
            for f in r['rail_flags'] or []:
                a, b = f['between'] or (0, 1)
                for v in f['values']:
                    k = {'is_tunnel': 'tunnel', 'is_covered': 'tunnel', 'is_bridge': 'bridge'}.get(v)
                    if k: rng[k].append(shapely.ops.substring(g, a, b, normalized=True))
            return g, rng
    raise KeyError(pref)

# suedliches Gleis (Fahrtrichtung Feuerbach) / noerdliches Gleis (Fahrtrichtung Gerlingen)
SOUTH = ['bc3659e0', 'da7279be', 'ba16ac55', 'a93db40b', '74fd6107', '4dfc146a']
NORTH = ['527b30af', 'cf3942ef', 'c58ccc33', '9e30f656', 'bd4af6f8', 'e99eeff4']

def chain(ids):
    pts = []; flags = {'tunnel': [], 'bridge': []}
    for i in ids:
        g, r = seg(i)
        for k in r: flags[k] += r[k]
        c = np.array(g.coords)
        if c[0, 0] > c[-1, 0]: c = c[::-1]
        if pts: 
            gap = np.hypot(*(pts[-1][-1] - c[0])); assert gap < 1, (i, gap)
            c = c[1:]
        pts.append(c)
    return LineString(np.vstack(pts)), flags

def smooth_line(l, end):
    """Aequidistant abtasten und OSM-Polygonzug zu fahrbaren Boegen glaetten."""
    L = l.project(end); n = int(L / STEP)
    P = np.array([l.interpolate(i * STEP).coords[0] for i in range(n + 1)])
    D = diags([1, -2, 1], [0, 1, 2], shape=(n - 1, n + 1), dtype=float); lam = 60.
    w = np.ones(n + 1); w[:3] = w[-3:] = 1e4
    A = diags(w) + lam * (D.T @ D)
    Q = np.column_stack([spsolve(A.tocsc(), w * P[:, k]) for k in (0, 1)])
    return Q

def spread(A, B, dmin=3.3):
    """OSM-Gleise liegen stellenweise zu eng - auf Mindestgleisabstand spreizen."""
    from scipy.spatial import cKDTree
    from scipy.ndimage import maximum_filter1d
    out = []
    for P, Q in ((A, B), (B, A)):
        d, j = cKDTree(Q).query(P); T = np.gradient(P, axis=0); T /= np.hypot(*T.T)[:, None]
        N = np.column_stack([-T[:, 1], T[:, 0]]); sg = np.sign(np.median(((P - Q[j]) * N).sum(1)))
        lat = np.abs(((P - Q[j]) * N).sum(1))
        push = gaussian_filter(maximum_filter1d(np.maximum(0, dmin - lat) / 2, 25), 6)
        out.append(P + N * (sg * push)[:, None])
    return out

class Track:
    def __init__(s, ids, P=None):
        l, s.flags = chain(ids)
        if P is None:
            s.P = smooth_line(l, Point(*ll2xz(9.1738, 48.8113))); return
        s.P = P
        s.line = LineString(s.P)
        d = np.hypot(*np.diff(s.P, axis=0).T); s.s = np.r_[0, np.cumsum(d)]; s.L = s.s[-1]
        T = np.gradient(s.P, axis=0); T /= np.hypot(*T.T)[:, None]; s.T = T
        s.N = np.column_stack([-T[:, 1], T[:, 0]])      # rechts in Fahrtrichtung Ost (Sueden)
        h = np.unwrap(np.arctan2(T[:, 1], T[:, 0])); s.k = np.gradient(h, s.s)
        for k in s.flags:
            m = np.zeros(len(s.P), bool)
            for g in s.flags[k]:
                a, b = sorted((s.line.project(Point(g.coords[0])), s.line.project(Point(g.coords[-1]))))
                if b - a > 1: m |= (s.s >= a) & (s.s <= b)
            setattr(s, k, m)

def runs(m):
    e = np.flatnonzero(np.diff(np.r_[0, m.astype(int), 0])); return list(zip(e[::2], e[1::2] - 1))

class Route:
    def __init__(r):
        r.dem = DEM(); P = spread(Track(SOUTH).P, Track(NORTH).P); r.S, r.N = S, N = Track(SOUTH, P[0]), Track(NORTH, P[1])
        g = r.dem(*S.P.T)
        n = len(g); t = g.copy(); w = np.full(n, .02)
        for a, b in runs(S.tunnel):
            i = np.arange(a, b + 1); depth = np.minimum(7.4, 6.2 + .06 * np.minimum(i - a, b - i) * STEP)
            t[i] = g[i] - depth; w[i] = .3
        for a, b in runs(S.bridge):
            long = (b - a) * STEP > 45
            i = np.arange(a, b + 1); t[i] = g[i] + (5.5 if long else 2.5); w[i] = .5
        # auf Bahnsteigen eben
        D2 = diags([1, -2, 1], [0, 1, 2], shape=(n - 2, n), dtype=float); D1 = diags([-1, 1], [0, 1], shape=(n - 1, n), dtype=float)
        W1 = np.full(n - 1, .5); lam = 3000.
        gmax = np.full(n - 1, .068 * STEP)
        for a, b in FLAT: gmax[(S.s[1:] > a) & (S.s[1:] < b)] = .02 * STEP
        for it in range(90):
            A = diags(w) + lam * (D2.T @ D2) + D1.T @ diags(W1) @ D1
            h = spsolve(A.tocsc(), w * t); gr = np.abs(np.diff(h))
            W1 = np.where(gr > gmax, W1 * 1.6, np.maximum(W1 * .97, .5))
        S.h = h; r.ground = g; S.ref = np.arange(n, dtype=float)
        N.ref = np.interp([S.line.project(Point(p)) for p in N.P], S.s, np.arange(n))
        N.h = np.interp(N.ref, np.arange(n), h)
        r.stations()
    def stations(r):
        inf = table('infrastructure'); r.st = []
        for nm in NAMES:
            pl, sp = [], []
            for f in inf:
                n = (f['names'] or {}).get('primary')
                if n != nm: continue
                g = geom(f['geometry']); 
                if f['class'] == 'platform' : pl.append(g)
                if f['class'] == 'stop_position': sp.append(g)
            r.st.append((nm, pl, sp))

if __name__ == '__main__':
    r = Route()
    for nm, T in (('S', r.S), ('N', r.N)):
        print(nm, 'Laenge', round(T.L), 'min R', round(1/np.abs(T.k).max()), 'max Steig %', round(100*np.abs(np.gradient(T.h, T.s)).max(), 1))
        for k in ('tunnel', 'bridge'): print(k, [(int(T.s[a]), int(T.s[b]), round(float((T.h-r.dem(*T.P.T))[a:b+1].mean()), 1)) for a, b in runs(getattr(T, k))])
    print('Hoehe', r.S.h[::80].round(1)); print('Diff ', (r.S.h - r.ground)[::40].round(1))
    for nm, pl, sp in r.st:
        out = []
        for lab, T in (('S', r.S), ('N', r.N)):
            for g in sp: 
                d = T.line.distance(g)
                if d < 1.2: out.append(f'{lab}stop {T.line.project(g):.0f}')
            i = int(T.line.project(sp[0]) / STEP); o = (r.N if lab == 'S' else r.S)
            out.append(f'gap{o.line.distance(Point(T.P[i])):.1f}')
            for g in pl:
                c = np.array(g.exterior.coords if g.geom_type == 'Polygon' else g.coords)
                pr = [T.line.project(Point(p)) for p in c]; lat = []
                for p, q in zip(c, pr):
                    j = min(int(q / STEP), len(T.P) - 1); lat.append(np.dot(p - T.P[j], T.N[j]))
                out.append(f'{lab}pl[{min(pr):.0f}-{max(pr):.0f} lat {min(lat):.1f}..{max(lat):.1f}]')
        print(nm, *out)
