class_name WGP extends RefCounted
## Wilhelm-Geiger-Platz: Tunnelhalle mit offenem Lichthof, rot-blauem Stahltragwerk, Treppe mit
## Rolltreppe, Aufzuegen und durchgehenden Roehrenleuchten. Koordinaten: u = Gleis-km (Ost), q = quer, y = ueber Schiene.

const DECK := 5.75      # Unterkante Tunneldecke
const Y0 := 0.96

var h: Stations
var w: World
var p: TrackPath
var o: Vector3
var gap := 0.0
var g0 := 7.1           # Platzhoehe am Lichthof
var red: Material; var blue: Material; var granite: Material; var glass: Material; var tint: Material; var tube: Material; var lit: Material; var dark: Material

func _init(halts: Stations, path: TrackPath, d: Dictionary, st: Dictionary) -> void:
	h = halts
	w = h.w
	p = path
	gap = d.gap
	o = p.pos(7858.0)
	red = w._std(Color("c02a38"), 0.45)
	blue = w._std(Color("2c3fa8"), 0.45)
	granite = _granite()
	glass = h.m.glass
	var t := (glass as StandardMaterial3D).duplicate()
	t.albedo_color = Color(0.45, 0.72, 0.95, 0.45)
	tint = t
	tube = w._std(Color("9aa0a2"), 0.35)
	lit = w._std(Color(1, 0.93, 0.74), 0.5, 1.3)
	dark = w._std(Color("4a4a48"), 0.9)
	var rim: Array = d.rim
	g0 = rim[1] - p.pos(7838.0).y
	_walls(st)
	_stairs()
	for s in [1.0, -1.0]: _lift(s)
	_steel()
	_rim(rim)
	_furniture(st)
	_light()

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

func _granite() -> StandardMaterial3D:
	var im := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for y in 128:
		for x in 128:
			var v := 0.68 + r.randf_range(-0.05, 0.05) + (0.025 if (x / 64 + y / 32) % 2 == 0 else -0.015)
			if y % 32 == 0 or (x + (32 if (y / 32) % 2 else 0)) % 64 == 0: v = 0.52
			im.set_pixel(x, y, Color(v, v * 0.985, v * 0.95))
	im.generate_mipmaps()
	var m := w._std(Color.WHITE, 0.6)
	m.albedo_texture = ImageTexture.create_from_image(im)
	m.uv1_scale = Vector3(0.5, 0.5, 1.0)
	return m

func _walls(st: Dictionary) -> void:
	var b := MB.new()
	var face := func(u0: float, q0: float, u1: float, q1: float, top: float, inu: float, inq: float) -> void:
		b.quad(granite, P(u0, q0, Y0 - 0.02), P(u1, q1, Y0 - 0.02), P(u1, q1, top), P(u0, q0, top), P(inu, inq, 2.0))
	for s in [1.0, -1.0]:
		var qn := X(s, 4.98); var qw: float = 11.92 * s; var out: float = 40.0 * s
		var u: float = st.a - 1.0
		while u < 7834.0:
			face.call(u, qn, u + 6.0 if u + 6.0 < 7834.0 else 7834.9, qn, DECK - 0.02, u, out)
			u += 6.0
		face.call(7837.6, qn, 7837.6, qw, DECK - 0.02, 7800.0, qn)
		u = 7837.6
		while u < 7878.0:
			var v := minf(u + 6.0, 7878.4)
			face.call(u, qw, v, qw, (g0 - 0.1 if v < 7852.0 else DECK - 0.02), u, out)
			u = v
			if v >= 7878.4: break
		face.call(7878.4, qw, 7878.4, qn, DECK - 0.02, 7920.0, qn)
		u = 7881.0
		while u < st.b + 1.0:
			face.call(u, qn, minf(u + 6.0, st.b + 1.2), qn, DECK - 0.02, u, out)
			u += 6.0
		# Wandbild: gezackte Dreiecke in Schwarz, Weiss und Grau
		var r := RandomNumberGenerator.new()
		r.seed = 7 if s > 0 else 9
		var cols := [w._std(Color("2b2d2f"), 0.6), w._std(Color("e6e4de"), 0.6), w._std(Color("77797a"), 0.6)]
		for k in 26:
			var c := r.randf_range(7853.0, 7877.0) if k < 18 else r.randf_range(st.a + 2.0, 7832.0)
			var q: float = qw - 0.03 * s - k * 0.0015 * s if k < 18 else qn - 0.03 * s - k * 0.0015 * s
			var a := P(c, q, Y0 + r.randf_range(0.0, 0.6)); var e := P(c + r.randf_range(-0.7, 0.7), q, r.randf_range(4.2, 5.6))
			b.quad(cols[k % 3], a, P(c + r.randf_range(0.5, 1.5), q, Y0 + r.randf_range(0.2, 1.6)), e, a, P(c, out, 2.0))
		# Dreiecke und Leitstreifen im Boden
		for k in 12:
			var c := r.randf_range(7853.0, 7876.0); var q0: float = X(s, r.randf_range(5.0, 9.0))
			b.quad(cols[k % 2 * 2], P(c, q0, Y0 + 0.008), P(c + r.randf_range(1.0, 2.6), q0 + s * 0.3, Y0 + 0.008), P(c + r.randf_range(-0.6, 1.0), q0 + s * r.randf_range(0.8, 1.7), Y0 + 0.008), P(c, q0, Y0 + 0.008), P(c, q0, 0.0))
		u = st.a
		while u < st.b:
			bx(b, cols[2], u, minf(u + 7.0, st.b), X(s, 3.0), X(s, 3.25), Y0 - 0.01, Y0 + 0.007)
			u += 7.0
		# Rundstuetzen unter der Decke
		for c in [7864.5, 7873.5]:
			b.cyl(dark, P(c, X(s, 6.6), Y0), P(c, X(s, 6.6), DECK), 0.6, 20, false)
			b.cyl(dark, P(c, X(s, 6.6), DECK - 0.35), P(c, X(s, 6.6), DECK), 0.85, 20)
			b.cyl(h.m.black, P(c, X(s, 6.6), Y0), P(c, X(s, 6.6), Y0 + 0.12), 0.63, 20)
	_put(b)

func _stairs() -> void:
	var b := MB.new()
	var ub := 7850.0; var ut := 7838.2; var n := 36
	var top := g0 + 0.02
	var Y := func(u: float) -> float: return lerpf(Y0, top, (ub - u) / (ub - ut))
	for i in n:       # Granitstufen
		var u1 := lerpf(ub, ut, float(i) / n); var u0 := lerpf(ub, ut, float(i + 1) / n)
		bx(b, h.m.board if i % 9 == 0 else granite, u0, u1, 8.6, 10.3, Y.call(u1) - 0.25, Y.call(u0))
		bx(b, h.m.black, u0, u1, 10.75, 11.55, Y.call(u1) - 0.35, Y.call(u0) - 0.04)
	var steps := 6
	for i in steps:   # Wangen, Bruestungen, Handlaeufe
		var u0 := lerpf(ut, ub, float(i) / steps); var u1 := lerpf(ut, ub, float(i + 1) / steps)
		var a: float = Y.call(u0); var c: float = Y.call(u1)
		b.quad(granite, P(u0, 8.55, Y0), P(u1, 8.55, Y0), P(u1, 8.55, c + 0.12), P(u0, 8.55, a + 0.12), P(u0, 9.5, 1.0))
		b.quad(granite, P(u0, 8.62, a + 0.12), P(u1, 8.62, c + 0.12), P(u1, 8.55, c + 0.12), P(u0, 8.55, a + 0.12), P(u0, 8.6, 0.0))
		for q in [8.6, 10.35]:
			b.bar(blue, P(u1, q, c), P(u1, q, c + 1.0), 0.03)
			for y in [0.3, 0.55, 0.8]: b.bar(h.m.steel, P(u0, q, a + y), P(u1, q, c + y), 0.012)
			b.bar(h.m.steel, P(u0, q, a + 1.0), P(u1, q, c + 1.0), 0.028)
		for q in [10.62, 11.68]:
			b.quad(tint, P(u0, q, a), P(u1, q, c), P(u1, q, c + 0.9), P(u0, q, a + 0.9), P(u0, 11.1, a))
			b.bar(h.m.black, P(u0, q, a + 0.93), P(u1, q, c + 0.93), 0.04)
			b.quad(h.m.steel, P(u0, q, a - 0.35), P(u1, q, c - 0.35), P(u1, q, c + 0.12), P(u0, q, a + 0.12), P(u0, 11.1 if q < 11 else 20.0, a))
	for q in [10.62, 11.68]:      # Umlenkung unten
		b.cyl(h.m.black, P(ub + 0.35, q - 0.04, Y0 + 0.5), P(ub + 0.35, q + 0.04, Y0 + 0.5), 0.47, 16)
		bx(b, h.m.steel, ub, ub + 0.8, q - 0.05, q + 0.05, Y0, Y0 + 0.5)
	bx(b, h.m.steel, ub, ub + 1.6, 10.68, 11.62, Y0 - 0.01, Y0 + 0.012)
	b.quad(granite, P(ut + 0.05, 8.55, Y0), P(ut + 0.05, 11.9, Y0), P(ut + 0.05, 11.9, g0 - 0.2), P(ut + 0.05, 8.55, g0 - 0.2), P(7830.0, 10.0, 2.0))
	_put(b)

func _lift(s: float) -> void:
	var b := MB.new()
	var u0 := 7840.0; var u1 := 7842.2; var q0 := X(s, 5.6); var q1 := X(s, 7.8)
	var top := g0 + 3.1
	for u in [u0, u1]:
		for q in [q0, q1]:
			b.bar(blue, P(u, q, Y0), P(u, q, top), 0.09)
			b.bar(blue, P(u + (0.3 if u == u0 else -0.3), q, Y0), P(u + (0.3 if u == u0 else -0.3), q, top), 0.05)
	var y := Y0
	while y < top + 0.1:
		for q in [q0, q1]: b.bar(blue, P(u0, q, y), P(u1, q, y), 0.055)
		for u in [u0, u1]: b.bar(blue, P(u, q0, y), P(u, q1, y), 0.055)
		y += (top - Y0) / 7.0
	for f in [[u0, q0, u1, q0], [u1, q0, u1, q1], [u1, q1, u0, q1], [u0, q1, u0, q0]]:
		b.quad(tint, P(f[0], f[1], Y0), P(f[2], f[3], Y0), P(f[2], f[3], top), P(f[0], f[1], top), P((u0 + u1) / 2, (q0 + q1) / 2, 4.0))
	bx(b, h.m.steel, u0 + 0.15, u1 - 0.12, minf(q0, q1) + 0.15, maxf(q0, q1) - 0.15, Y0 + 0.02, Y0 + 2.4)      # Kabine
	bx(b, h.m.dark, u1 - 0.12, u1 + 0.03, minf(q0, q1) + 0.5, maxf(q0, q1) - 0.5, Y0, Y0 + 2.2)
	for e in [-1.0, 1.0]: bx(b, h.m.steel, u1 + 0.02, u1 + 0.05, (q0 + q1) / 2 + minf(e * 0.02, e * 0.5), (q0 + q1) / 2 + maxf(e * 0.02, e * 0.5), Y0 + 0.05, Y0 + 2.1)
	bx(b, blue, u0 - 0.15, u1 + 0.15, minf(q0, q1) - 0.15, maxf(q0, q1) + 0.15, top, top + 0.18)
	bx(b, h.m.conc, 7837.8, u0, minf(q0, q1) - 0.1, maxf(q0, q1) + 0.1, g0 - 0.3, g0 + 0.01)        # Bruecke vom Platz
	for q in [q0, q1]:
		b.quad(tint, P(7838, q, g0), P(u0, q, g0), P(u0, q, g0 + 1.05), P(7838, q, g0 + 1.05), P(7839, (q0 + q1) / 2, g0))
		b.bar(blue, P(7838, q, g0 + 1.08), P(u0, q, g0 + 1.08), 0.03)
	# blaues Glasvordach mit Gitterbindern
	var a0 := X(s, 5.0); var a1: float = 11.9 * s
	b.quad(tint, P(7836.5, a0, g0 + 2.75), P(7840.0, a0, g0 + 2.45), P(7840.0, a1, g0 + 2.45), P(7836.5, a1, g0 + 2.75), P(7838, a0, 0))
	for k in 5:
		var q := lerpf(a0, a1, k / 4.0)
		b.bar(blue, P(7836.4, q, g0 + 2.7), P(7840.2, q, g0 + 2.4), 0.05)
		b.bar(blue, P(7836.4, q, g0 + 0.1), P(7836.4, q, g0 + 2.7), 0.04)
	_put(b)

## Rotes Tragwerk ueber dem Lichthof mit Wellblechdach und blauen Fachwerktraegern
func _steel() -> void:
	var b := MB.new()
	var qa := X(1.0, 6.9); var qb := X(-1.0, 6.9); var hi := g0 + 4.6
	var us := [7843.5, 7850.5, 7857.5]
	var beam := func(u0: float, q0: float, y0: float, u1: float, q1: float, y1: float, r: float) -> void:      # Doppel-T
		var a := P(u0, q0, y0); var c := P(u1, q1, y1)
		var up := Vector3.UP * r; var f := (c - a).normalized(); var sd := f.cross(Vector3.UP).normalized() * r * 0.6
		for k in [up, -up]: b.quad(red, a + k + sd, c + k + sd, c + k - sd, a + k - sd, a)
		for k in [0.02, -0.02]: b.quad(red, a + up + sd * k, c + up + sd * k, c - up + sd * k, a - up + sd * k, a - sd * k * 50.0)
		for k in [sd, -sd]:
			b.quad(red, a + up + k, c + up + k, c + up * 0.8 + k, a + up * 0.8 + k, a)
			b.quad(red, a - up + k, c - up + k, c - up * 0.8 + k, a - up * 0.8 + k, a)
	for u in us:
		for q in [qa, qb]: bx(b, red, u - 0.12, u + 0.12, q - 0.12, q + 0.12, Y0, hi)
		beam.call(u, qa, g0 + 0.55, u, qb, g0 + 0.55, 0.22)
		beam.call(u, qa + 0.8, hi, u, qb - 0.8, hi, 0.26)
		for q in [qa, qb]:
			var e := -1.0 if q > 0 else 1.0
			b.bar(red, P(u, q, hi - 1.9), P(u, q + e * 1.9, hi - 0.2), 0.08)
	for q in [qa, qb, gap / 2.0]:
		beam.call(us[0], q, hi, us[2], q, hi, 0.2)
		if q != gap / 2.0: beam.call(us[0], q, g0 + 0.55, us[2], q, g0 + 0.55, 0.2)
	for q in [qa - 1.6, qb + 1.6]:      # blaues Fachwerk
		b.bar(blue, P(us[0], q, hi - 0.5), P(us[2], q, hi - 0.5), 0.05)
		b.bar(blue, P(us[0], q, hi - 1.5), P(us[2], q, hi - 1.5), 0.05)
		for i in 10:
			var u0 := lerpf(us[0], us[2], i / 10.0); var u1 := lerpf(us[0], us[2], (i + 0.5) / 10.0); var u2 := lerpf(us[0], us[2], (i + 1) / 10.0)
			b.bar(blue, P(u0, q, hi - 0.5), P(u1, q, hi - 1.5), 0.035)
			b.bar(blue, P(u1, q, hi - 1.5), P(u2, q, hi - 0.5), 0.035)
	var sheet := w._std(Color("a7abab"), 0.5)        # Wellblech
	var nq := 46
	for i in nq:
		var q0 := lerpf(qb - 0.8, qa + 0.8, float(i) / nq); var q1 := lerpf(qb - 0.8, qa + 0.8, float(i + 1) / nq)
		var y0 := hi + 0.32 + (0.07 if i % 2 else 0.0); var y1 := hi + 0.32 + (0.0 if i % 2 else 0.07)
		for f in [0.0, 0.03]: b.quad(sheet, P(us[1], q0, y0 + f), P(us[2] + 0.6, q0, y0 + f), P(us[2] + 0.6, q1, y1 + f), P(us[1], q1, y1 + f), P(7854, q0, 0.0 if f > 0 else 60.0))
	for i in 10:      # Gelaender oben
		var q := lerpf(qb - 0.8, qa + 0.8, i / 9.0)
		b.bar(blue, P(us[1], q, hi - 0.2), P(us[1], q, hi + 1.5), 0.045)
	for y in [0.7, 1.1, 1.5]: b.bar(blue if y > 1.4 else red, P(us[1], qa + 0.8, hi + y), P(us[1], qb - 0.8, hi + y), 0.035)
	_put(b, 700.0)

func _rim(rim: Array) -> void:
	var b := MB.new()
	var c := []
	for i in range(0, rim.size(), 3): c.append(Vector3(rim[i], rim[i + 1], rim[i + 2]) - o)
	for i in c.size() - 1:
		var a: Vector3 = c[i]; var e: Vector3 = c[i + 1]
		var u := (((a + e) / 2.0 + o) - p.pos(7838.0)).dot(p.dir(7845.0))
		var q := (((a + e) / 2.0 + o) - p.pos(7845.0)).dot(p.dir(7845.0).cross(Vector3.UP).normalized())
		if u < 1.0 and (q > 8.4 and q < 11.9 or q > 5.4 and q < 8.0 or q < gap - 5.4 and q > gap - 8.0): continue      # Treppe, Aufzugsbruecken
		b.bar(blue, a, a + Vector3.UP * 1.1, 0.035)
		b.bar(blue, a + Vector3.UP * 1.1, e + Vector3.UP * 1.1, 0.03)
		b.quad(tint, a + Vector3.UP * 0.12, e + Vector3.UP * 0.12, e + Vector3.UP * 1.0, a + Vector3.UP * 1.0, Vector3.ZERO)
	_put(b, 500.0)

func _furniture(st: Dictionary) -> void:
	var b := MB.new()
	for s in [1.0, -1.0]:
		var q := X(s, 2.75)
		var u: float = st.a + 1.0
		while u < st.b - 1.0:       # Roehrenleuchte ueber dem Bahnsteig
			var v := minf(u + 3.5, st.b - 1.0)
			b.cyl(tube, P(u, q, 3.62), P(v, q, 3.62), 0.13, 10, false)
			b.quad(lit, P(u + 0.1, q - 0.07, 3.485), P(v - 0.1, q - 0.07, 3.485), P(v - 0.1, q + 0.07, 3.485), P(u + 0.1, q + 0.07, 3.485), P(u, q, 9.0))
			for e in [-1.0, 1.0]: b.quad(lit, P(u + 0.1, q + 0.07 * e, 3.485), P(v - 0.1, q + 0.07 * e, 3.485), P(v - 0.1, q + 0.125 * e, 3.56), P(u + 0.1, q + 0.125 * e, 3.56), P(u, q, 3.8))
			if u < 7837.0 or u > 7861.0: b.bar(tube, P(u, q, 3.7), P(u, q, DECK), 0.025)
			u = v
		# Zugzielanzeiger mit Uhr
		var c := 7846.5
		var qz := X(s, 3.9)
		bx(b, blue, c - 0.09, c + 0.09, qz - 1.3, qz + 1.3, 3.0, 3.62)
		for k in [-0.7, 0.7]: b.bar(blue, P(c, qz + k, 3.6), P(c, qz + k, g0 + 0.4), 0.03)
		for f in [-1.0, 1.0]:
			bx(b, h.m.black, minf(c, c + 0.1 * f), maxf(c, c + 0.1 * f), qz - 1.22 if f > 0 else qz - 0.62, qz + 0.62 if f > 0 else qz + 1.22, 3.07, 3.55)
			bx(b, h.m.board, minf(c, c + 0.1 * f), maxf(c, c + 0.1 * f), qz + (0.7 if f > 0 else -1.22), qz + (1.22 if f > 0 else -0.7), 3.05, 3.57)
		# Notrufsaeule, Abfallbehaelter, Baenke, Werbung
		b.cyl(h.m.board, P(7852.5, X(s, 5.3), Y0), P(7852.5, X(s, 5.3), 2.0), 0.05, 8)
		for y in [1.15, 1.55]: b.cyl(h.m.orange, P(7852.5, X(s, 5.3), y), P(7852.5, X(s, 5.3), y + 0.2), 0.053, 8, false)
		bx(b, h.m.orange, 7852.35, 7852.65, X(s, 5.3) - 0.15, X(s, 5.3) + 0.15, 1.95, 2.45)
		bx(b, h.m.bin, 7852.2, 7852.6, X(s, 6.2) - 0.18, X(s, 6.2) + 0.18, 1.35, 2.0)
		for v in [7824.0, 7886.0, 7868.0]:
			var qs := X(s, 4.55) if v != 7868.0 else X(s, 8.0)
			bx(b, red, v - 1.1, v + 1.1, minf(qs, qs + 0.42 * s), maxf(qs, qs + 0.42 * s), Y0 + 0.42, Y0 + 0.48)
			bx(b, red, v - 1.1, v + 1.1, minf(qs + 0.36 * s, qs + 0.42 * s), maxf(qs + 0.36 * s, qs + 0.42 * s), Y0 + 0.5, Y0 + 0.95)
			for k in [-0.8, 0.8]: bx(b, h.m.dark, v + k - 0.04, v + k + 0.04, minf(qs, qs + 0.4 * s), maxf(qs, qs + 0.4 * s), Y0, Y0 + 0.42)
		for v in [7815.0, 7830.0, 7889.0]:
			var qp := X(s, 4.93)
			bx(b, h.m.steel, v - 0.7, v + 0.7, qp - 0.03, qp + 0.03, 1.75, 3.7)
			bx(b, w._std([Color("b5533c"), Color("3b6f8f"), Color("c9a23a")][int(v) % 3], 0.6), v - 0.62, v + 0.62, qp - 0.045, qp + 0.045, 1.83, 3.62)
	_put(b)
	for s in [1.0, -1.0]:
		for v in [7820.0, 7884.0]: h._board(v, X(s, 4.86), st.name, false)
		h._board(7858.0, X(s, 5.6), st.name)
		var c := 7846.5; var qz := X(s, 3.9)
		for f in [-1.0, 1.0]:
			var n := Node3D.new()
			n.transform = p.xf(c, qz, 0.0)
			w.add_child(n)
			# +z zeigt gegen die Fahrtrichtung Ost
			h._lab(n, Vector3(-0.3 * f, 3.31, -0.11 * f), PI if f > 0 else 0.0, "U6  " + ("Flughafen/Messe" if s > 0 else "Gerlingen"), 0.26, 1.7, Color(1.0, 0.62, 0.1), true)
			h._hands(n, Vector3(0.96 * f, 3.31, -0.115 * f), PI if f > 0 else 0.0, 0.2, 0.012)
	h._board(7843.6, 8.47, st.name, false)

func _light() -> void:
	var n := Node3D.new()
	n.position = o
	w.add_child(n)
	for s in [1.0, -1.0]:
		for u in ([7815.0, 7829.0, 7868.0, 7886.0] if w.night < 0.2 else [7815.0, 7829.0, 7843.0, 7856.0, 7869.0, 7886.0]):
			var q := Node3D.new()
			q.position = P(u, X(s, 3.6), 0.0)
			n.add_child(q)
			h._omni(q, 3.3)
	if w.night < 0.9:       # Himmelslicht im Lichthof
		for u in [7843.0, 7855.0]:
			var l := OmniLight3D.new()
			l.position = P(u, gap / 2.0, 5.2)
			l.omni_range = 17.0
			l.light_energy = 1.6 * (1.0 - w.night)
			l.light_color = Color(0.86, 0.93, 1.0)
			l.light_specular = 0.1
			l.distance_fade_enabled = true
			l.distance_fade_begin = 140.0
			n.add_child(l)
