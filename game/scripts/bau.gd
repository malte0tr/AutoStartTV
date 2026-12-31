class_name Bau extends RefCounted
## Bausteine fuer Haltestellen in Gleiskoordinaten: u = Gleis-km (Ost), q = quer (+ = Sued), y = ueber Schiene.

const DECK := 5.75      # Unterkante Tunneldecke
const Y0 := 0.96

var h: Stations
var w: World
var p: TrackPath
var o: Vector3
var u0 := 0.0
var gap := 0.0          # Querlage des Gleises Richtung Gerlingen
var glass: Material; var tint: Material; var lit: Material; var dark: Material; var pave: Material; var stone: Material; var conc: Material; var steel: Material; var white: Material
var rg := RandomNumberGenerator.new()

func _init(halts: Stations, path: TrackPath, at: float, g: float) -> void:
	h = halts
	w = h.w
	p = path
	gap = g
	u0 = at
	o = p.pos(at)
	rg.seed = int(at)
	glass = h.m.glass
	var t := (glass as StandardMaterial3D).duplicate()
	t.albedo_color = Color(0.45, 0.72, 0.95, 0.45)
	tint = t
	lit = w._std(Color(1, 0.95, 0.82), 0.5, 0.5 + w.night * 2.0)
	dark = w._std(Color("4a4a48"), 0.9)
	conc = w._std(Color("9f9c93"), 0.95)
	steel = h.m.steel
	white = w._std(Color("dcdcd4"), 0.8)
	pave = tiles(Color("a5a095"), 0.5, 0.5, 0.04)
	stone = tiles(Color("b5a88f"), 0.5, 1.0, 0.10)

## Platten mit Fugen (sx, sy = Kachelmass in m)
func tiles(c: Color, sx: float, sy: float, vary: float) -> StandardMaterial3D:
	var im := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var tone := []
	for i in 8: tone.append(r.randf_range(-vary, vary))
	for y in 128:
		for x in 128:
			var off := 16 if (y / 32) % 2 else 0
			var v: float = 1.0 + tone[((x + off) / 32 % 4 + (y / 32) * 3) % 8] + r.randf_range(-0.03, 0.03)
			if y % 32 == 0 or (x + off) % 32 == 0: v *= 0.72
			im.set_pixel(x, y, Color(c.r * v, c.g * v, c.b * v))
	im.generate_mipmaps()
	var m := w._std(Color.WHITE, 0.85)
	m.albedo_texture = ImageTexture.create_from_image(im)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.25 / sx, 0.25 / sy, 0.25 / sx)
	return m

## Seite s (+1 = Richtung Feuerbach rechts), x = Abstand von der eigenen Gleismitte
func X(s: float, x: float) -> float: return x if s > 0.0 else gap - x

func P(u: float, q: float, y: float) -> Vector3:
	var f := p.dir(u)
	return p.pos(u) + f.cross(Vector3.UP).normalized() * q + Vector3.UP * y - o

func _put(b: MB, end := 420.0) -> MeshInstance3D:
	var n := b.node()
	n.position = o
	n.visibility_range_end = end
	w.add_child(n)
	return n

## Quader in Gleiskoordinaten
func bx(b: MB, m: Material, u0: float, u1: float, q0: float, q1: float, y0: float, y1: float) -> void:
	var c := []
	for i in 8: c.append(P(u1 if i & 1 else u0, q1 if i & 2 else q0, y1 if i & 4 else y0))
	var mid: Vector3 = (c[0] + c[7]) / 2.0
	for f in [[0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5], [0, 1, 3, 2], [4, 5, 7, 6]]: b.quad(m, c[f[0]], c[f[1]], c[f[2]], c[f[3]], mid)


## Viereck in Gleiskoordinaten, Punkte [u, q, y]; von beiden Seiten sichtbar, wenn both
func qd(b: MB, m: Material, a: Array, c: Array, d: Array, e: Array, ins: Array, both := false) -> void:
	var i := P(ins[0], ins[1], ins[2])
	var v := [P(a[0], a[1], a[2]), P(c[0], c[1], c[2]), P(d[0], d[1], d[2]), P(e[0], e[1], e[2])]
	b.quad(m, v[0], v[1], v[2], v[3], i)
	if both: b.quad(m, v[0], v[1], v[2], v[3], (v[0] + v[2]) - i)

func ln(b: MB, m: Material, a: Array, c: Array, r := 0.03) -> void: b.bar(m, P(a[0], a[1], a[2]), P(c[0], c[1], c[2]), r)
func rd(b: MB, m: Material, a: Array, c: Array, r: float, n := 12, caps := false) -> void: b.cyl(m, P(a[0], a[1], a[2]), P(c[0], c[1], c[2]), r, n, caps)

## Doppel-T-Traeger
func beam(b: MB, m: Material, u0: float, q0: float, y0: float, u1: float, q1: float, y1: float, r: float) -> void:
	var a := P(u0, q0, y0); var c := P(u1, q1, y1)
	var up := Vector3.UP * r; var f := (c - a).normalized(); var sd := f.cross(Vector3.UP).normalized() * r * 0.6
	for k in [up, -up]: b.quad(m, a + k + sd, c + k + sd, c + k - sd, a + k - sd, a)
	for k in [0.02, -0.02]: b.quad(m, a + up + sd * k, c + up + sd * k, c - up + sd * k, a - up + sd * k, a - sd * k * 50.0)
	for k in [sd, -sd]:
		b.quad(m, a + up + k, c + up + k, c + up * 0.8 + k, a + up * 0.8 + k, a)
		b.quad(m, a - up + k, c - up + k, c - up * 0.8 + k, a - up * 0.8 + k, a)

## Boden in 3-m-Stuecken, damit er dem Bogen folgt; f(u) -> [q0, q1]
func floor_(b: MB, m: Material, u0: float, u1: float, f: Callable, y := Y0 + 0.008) -> void:
	var k := maxi(1, int(ceil((u1 - u0) / 3.0)))
	for i in k:
		var a := lerpf(u0, u1, float(i) / k); var c := lerpf(u0, u1, float(i + 1) / k)
		var x: Array = f.call(a); var z: Array = f.call(c)
		qd(b, m, [a, x[0], y], [c, z[0], y], [c, z[1], y], [a, x[1], y], [a, x[0], y - 1.0])

## Gelaender entlang eines Zugs von Punkten [u, q, y]
func rail(b: MB, m: Material, pts: Array, glazed := false, gap_ := 2.0, bars := 4) -> void:
	for i in pts.size() - 1:
		var a := P(pts[i][0], pts[i][1], pts[i][2]); var c := P(pts[i + 1][0], pts[i + 1][1], pts[i + 1][2])
		var k := maxi(1, int(round(a.distance_to(c) / gap_)))
		b.bar(m, a + Vector3.UP * 1.05, c + Vector3.UP * 1.05, 0.03)
		for j in k + 1: b.bar(m, a.lerp(c, float(j) / k), a.lerp(c, float(j) / k) + Vector3.UP * 1.05, 0.024)
		if glazed:
			var n := (c - a).cross(Vector3.UP).normalized()
			b.quad(glass, a + Vector3.UP * 0.1, c + Vector3.UP * 0.1, c + Vector3.UP * 0.96, a + Vector3.UP * 0.96, a - n)
		else:
			for y in bars: b.bar(m, a + Vector3.UP * (0.2 + y * 0.8 / bars), c + Vector3.UP * (0.2 + y * 0.8 / bars), 0.01)

## Treppe laengs des Gleises: unten bei ub, oben bei ut
func stairs(b: MB, m: Material, ub: float, ut: float, q0: float, q1: float, yb: float, yt: float) -> void:
	var n := int(round((yt - yb) / 0.165))
	for i in n:
		var a := lerpf(ub, ut, float(i) / n); var c := lerpf(ub, ut, float(i + 1) / n)
		bx(b, m, minf(a, c), maxf(a, c), q0, q1, lerpf(yb, yt, float(i) / n) - 0.3, lerpf(yb, yt, float(i + 1) / n))
	for q in [q0 + 0.06, q1 - 0.06]:
		ln(b, steel, [ub, q, yb + 0.95], [ut, q, yt + 0.95], 0.026)
		for i in 5: ln(b, steel, [lerpf(ub, ut, i / 4.0), q, lerpf(yb, yt, i / 4.0)], [lerpf(ub, ut, i / 4.0), q, lerpf(yb, yt, i / 4.0) + 0.95], 0.02)

func escalator(b: MB, ub: float, ut: float, q0: float, q1: float, yb: float, yt: float) -> void:
	var n := 30
	for i in n:
		var a := lerpf(ub, ut, float(i) / n); var c := lerpf(ub, ut, float(i + 1) / n)
		bx(b, h.m.black, minf(a, c), maxf(a, c), q0 + 0.15, q1 - 0.15, lerpf(yb, yt, float(i) / n) - 0.3, lerpf(yb, yt, float(i + 1) / n) - 0.04)
	var e := signf(ub - ut)
	for q in [q0, q1]:
		qd(b, tint, [ub, q, yb], [ut, q, yt], [ut, q, yt + 0.9], [ub, q, yb + 0.9], [ub, q - 1.0, yb], true)
		qd(b, steel, [ub, q, yb - 0.3], [ut, q, yt - 0.3], [ut, q, yt + 0.12], [ub, q, yb + 0.12], [ub, q - 1.0, yb], true)
		ln(b, h.m.black, [ub, q, yb + 0.93], [ut, q, yt + 0.93], 0.04)
		rd(b, h.m.black, [ub + 0.35 * e, q - 0.04, yb + 0.48], [ub + 0.35 * e, q + 0.04, yb + 0.48], 0.46, 16, true)

## Schrift; f = Blickrichtung der Schrift: "s" quer (lesbar vom Gleis aus nach +q), "n" nach -q, "o"/"w" laengs
func lab(u: float, q: float, y: float, f: String, t: String, ht: float, mw: float, c: Color, bold := true, al := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var n := Node3D.new()
	n.transform = p.xf(u, q, y)
	w.add_child(n)
	h._lab(n, Vector3.ZERO, {"s": PI / 2, "n": -PI / 2, "w": 0.0, "o": PI}[f], t, ht, mw, c, bold, al)

## Namenstafel an einer Wand; s = Blick nach +q (Wand auf der Nordseite) oder -q
func plate(b: MB, u: float, q: float, y: float, len_: float, to_south: bool, t: String, frame: Material = null) -> void:
	var e := 0.05 if to_south else -0.05
	if frame: bx(b, frame, u - len_ / 2 - 0.06, u + len_ / 2 + 0.06, minf(q, q + e * 0.8), maxf(q, q + e * 0.8), y - 0.36, y + 0.36)
	bx(b, h.m.board, u - len_ / 2, u + len_ / 2, minf(q, q + e), maxf(q, q + e), y - 0.3, y + 0.3)
	lab(u, q + e * 1.2, y, "s" if to_south else "n", t, 0.34, len_ * 0.9, Color(0.05, 0.05, 0.06))

## Blauer Zugzielanzeiger mit Uhr, quer zum Gleis
func display(b: MB, u: float, q: float, y: float, top: float, east: bool, txt: String) -> void:
	var bl := w._std(Color("1f3f9a"), 0.5)
	bx(b, bl, u - 0.09, u + 0.09, q - 1.3, q + 1.3, y - 0.31, y + 0.31)
	for k in [-0.7, 0.7]: ln(b, h.m.dark, [u, q + k, y + 0.3], [u, q + k, top], 0.03)
	for f in [-1.0, 1.0]:
		bx(b, h.m.black, minf(u, u + 0.1 * f), maxf(u, u + 0.1 * f), q - (1.22 if f > 0 else 0.62), q + (0.62 if f > 0 else 1.22), y - 0.24, y + 0.24)
		bx(b, h.m.board, minf(u, u + 0.1 * f), maxf(u, u + 0.1 * f), q + (0.7 if f > 0 else -1.22), q + (1.22 if f > 0 else -0.7), y - 0.26, y + 0.26)
		var n := Node3D.new()
		n.transform = p.xf(u, q, 0.0)
		w.add_child(n)
		h._lab(n, Vector3(-0.3 * f, y, -0.11 * f), PI if f > 0 else 0.0, txt, 0.26, 1.7, Color(1.0, 0.62, 0.1), true)
		h._hands(n, Vector3(0.96 * f, y, -0.115 * f), PI if f > 0 else 0.0, 0.2, 0.012)

func bench(b: MB, u: float, q: float, back: float, m: Material = null) -> void:
	var c: Material = m if m else h.m.wood
	bx(b, c, u - 0.95, u + 0.95, minf(q, q + 0.42 * back), maxf(q, q + 0.42 * back), Y0 + 0.42, Y0 + 0.48)
	bx(b, c, u - 0.95, u + 0.95, minf(q + 0.38 * back, q + 0.42 * back), maxf(q + 0.38 * back, q + 0.42 * back), Y0 + 0.5, Y0 + 0.92)
	for k in [-0.7, 0.7]: bx(b, h.m.dark, u + k - 0.04, u + k + 0.04, minf(q, q + 0.4 * back), maxf(q, q + 0.4 * back), Y0, Y0 + 0.42)

func sos(b: MB, u: float, q: float) -> void:
	rd(b, h.m.board, [u, q, Y0], [u, q, 2.0], 0.05, 8, true)
	for y in [1.15, 1.55]: rd(b, h.m.orange, [u, q, y], [u, q, y + 0.2], 0.053, 8)
	bx(b, h.m.orange, u - 0.15, u + 0.15, q - 0.15, q + 0.15, 1.95, 2.45)

func ticket(b: MB, u: float, q: float) -> void:
	bx(b, h.m.board, u - 0.4, u + 0.4, q - 0.3, q + 0.3, Y0, Y0 + 1.95)
	bx(b, h.m.orange, u - 0.41, u + 0.41, q - 0.31, q + 0.31, Y0, Y0 + 0.35)
	bx(b, h.m.black, u - 0.41, u + 0.41, q - 0.15, q + 0.15, Y0 + 1.2, Y0 + 1.5)

func bush(b: MB, u: float, q: float, y: float, r: float) -> void:
	var c := P(u, q, y)
	var gr := w._std([Color("3f5a2b"), Color("4d6b34"), Color("35502a")][rg.randi() % 3], 1.0)
	for i in 6:
		for j in 3:
			var f := func(a: float, e: float) -> Vector3: return c + Vector3(cos(a) * cos(e), sin(e) * 0.9, sin(a) * cos(e)) * r * (0.9 + 0.2 * sin(a * 3.0 + e * 5.0 + u))
			var a0 := TAU * i / 6; var a1 := TAU * (i + 1) / 6; var e0 := PI / 2 * j / 3; var e1 := PI / 2 * (j + 1) / 3
			b.quad(gr, f.call(a0, e0), f.call(a1, e0), f.call(a1, e1), f.call(a0, e1), c)

func lamp(u: float, q: float, y: float, e := 1.4) -> void:
	var n := Node3D.new()
	n.position = P(u, q, 0.0) + o
	w.add_child(n)
	h._omni(n, y)
	(n.get_child(0) as OmniLight3D).light_energy = e
