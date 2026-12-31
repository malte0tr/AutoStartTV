class_name Loewenmarkt extends Bau
## Löwen-Markt: offener Einschnitt mit Natursteinwaenden, Glaspyramiden, Rampe, Terrasse mit Sonnenschirmen.

const G := 5.6

func bs(u: float) -> float:      # Suedrand der Grube
	var c := [[4199.0, 7.4], [4208.0, 11.9], [4222.0, 14.1], [4236.0, 13.9], [4250.0, 13.4], [4263.0, 12.4]]
	for i in c.size() - 1:
		if u <= c[i + 1][0]: return lerpf(c[i][1], c[i + 1][1], clampf((u - c[i][0]) / (c[i + 1][0] - c[i][0]), 0.0, 1.0))
	return 12.4
func bn(u: float) -> float: return lerpf(-8.5, -10.5, clampf((u - 4199.0) / 4.0, 0.0, 1.0))

func _init(halts: Stations, path: TrackPath, st: Dictionary, t: Dictionary) -> void:
	super(halts, path, 4230.0, -4.1)
	var b := MB.new()
	var gy := w._std(Color("3a3f44"), 0.5)
	var u0: float = t.lW + 0.05; var u1: float = t.lE - 0.05
	var blw := w._std(Color("a9b7c0"), 0.7)
	floor_(b, pave, u0, 4283.0, func(u: float) -> Array: return [2.57, 5.02 if u > u1 + 0.1 else bs(u)])
	floor_(b, pave, u0, 4283.0, func(u: float) -> Array: return [gap - 5.02 if u > u1 + 0.1 else bn(u), gap - 2.57])
	var strip := w._std(Color("55585a"), 0.9)
	for q in [2.9, gap - 3.0]: floor_(b, strip, u0, 4283.0, func(_u: float) -> Array: return [q, q + 0.1], Y0 + 0.012)
	# Natursteinwaende
	var u := u0
	while u < u1 - 0.1:
		var v := minf(u + 3.0, u1)
		qd(b, stone, [u, bs(u) - 0.05, Y0], [v, bs(v) - 0.05, Y0], [v, bs(v) - 0.05, G + 0.9], [u, bs(u) - 0.05, G + 0.9], [u, 20, 2])
		qd(b, stone, [u, bs(u) - 0.05, G + 0.9], [v, bs(v) - 0.05, G + 0.9], [v, bs(v) + 0.3, G + 0.9], [u, bs(u) + 0.3, G + 0.9], [u, bs(u), 0])
		qd(b, stone, [u, bs(u) + 0.3, G + 0.9], [v, bs(v) + 0.3, G + 0.9], [v, bs(v) + 0.3, G], [u, bs(u) + 0.3, G], [u, 0, G])
		qd(b, stone, [u, bn(u) + 0.05, Y0], [v, bn(v) + 0.05, Y0], [v, bn(v) + 0.05, G - 0.2], [u, bn(u) + 0.05, G - 0.2], [u, -20, 2])
		u = v
	# Terrasse ueber dem noerdlichen Bahnsteig
	bx(b, blw, 4219.0, 4248.5, -10.6, -5.95, 5.12, 5.66)
	bx(b, h.m.dark, 4219.2, 4248.3, -10.5, -6.1, 5.08, 5.13)
	rail(b, steel, [[4219.1, -10.4, 5.66], [4219.1, -6.05, 5.66], [4248.4, -6.05, 5.66], [4248.4, -10.4, 5.66]], true, 1.8)
	for i in 8:       # schraeges Glasvordach darunter
		var a := 4220.0 + i * 3.5
		qd(b, tint, [a, -6.2, 5.0], [a + 3.4, -6.2, 5.0], [a + 3.4, -8.7, 3.55], [a, -8.7, 3.55], [a, -8, 0], true)
		ln(b, gy, [a, -6.15, 5.02], [a, -8.75, 3.52], 0.04)
		ln(b, gy, [a, -8.7, 3.55], [a, -10.5, 4.2], 0.03)
	ln(b, gy, [4220, -8.72, 3.54], [4248, -8.72, 3.54], 0.045)
	for i in 6:       # Sonnenschirme und Tische
		var a := 4221.5 + i * 5.0
		_umbrella(b, a, -7.8, 5.66, [Color("e9e6df"), Color("c4354a"), Color("e9e6df"), Color("d85a6a")][i % 4])
	plate(b, 4226.0, -10.44, 3.0, 3.0, true, "Löwen-Markt")
	plate(b, 4256.0, bn(4256.0) + 0.06, 3.2, 3.0, true, "Löwen-Markt")
	plate(b, 4245.0, bs(4245.0) - 0.06, 5.2, 3.0, false, "Löwen-Markt")
	for i in 3:       # Vitrinen
		bx(b, steel, 4224.2 + i * 1.35, 4225.4 + i * 1.35, -10.5, -10.4, 1.5, 2.6)
		bx(b, w._std([Color("d8c7a2"), Color("a9c3b0"), Color("d9b48c")][i], 0.5), 4224.27 + i * 1.35, 4225.33 + i * 1.35, -10.45, -10.385, 1.57, 2.53)
	for a in [4231.5, 4214.0]: ticket(b, a, -9.9 if a > 4220 else 7.4)
	bx(b, h.m.orange, 4233.0, 4233.9, -10.5, -10.1, Y0, 2.9)
	# Treppen
	stairs(b, pave, 4217.5, 4205.5, -10.4, -8.3, Y0, 5.72)
	stairs(b, pave, 4250.0, 4261.0, -10.4, -8.3, Y0, 5.85)
	stairs(b, pave, 4250.0, 4261.0, 9.2, 11.6, Y0, 6.15)
	# Rampe: aussen hinab bis km 4,236, dann innen zurueck zum Bahnsteig
	var ya := func(x: float) -> float: return lerpf(6.0, 3.5, clampf((x - 4206.0) / 29.0, 0.0, 1.0))
	var yb := func(x: float) -> float: return lerpf(Y0 + 0.01, 3.5, clampf((x - 4210.0) / 25.0, 0.0, 1.0))
	var red := w._std(Color("c23a3a"), 0.7)
	for i in 11:
		var a := 4206.0 + i * 3.0; var c := a + 3.0
		var qa := bs(a) - 0.1; var qc := bs(c) - 0.1
		qd(b, pave, [a, qa, ya.call(a)], [c, qc, ya.call(c)], [c, qc - 2.4, ya.call(c)], [a, qa - 2.4, ya.call(a)], [a, qa, -9])
		if a >= 4209.0:
			qd(b, pave, [a, qa - 2.4, yb.call(a)], [c, qc - 2.4, yb.call(c)], [c, qc - 4.7, yb.call(c)], [a, qa - 4.7, yb.call(a)], [a, qa, -9])
			qd(b, stone, [a, qa - 4.7, Y0], [c, qc - 4.7, Y0], [c, qc - 4.7, yb.call(c) + 0.5], [a, qa - 4.7, yb.call(a) + 0.5], [a, qa, 2], true)
			ln(b, gy, [a, qa - 4.7, yb.call(a) + 0.95], [c, qc - 4.7, yb.call(c) + 0.95], 0.05)
			for k in 2: ln(b, gy, [lerpf(a, c, k / 2.0), lerpf(qa, qc, k / 2.0) - 4.7, lerpf(yb.call(a), yb.call(c), k / 2.0) + 0.4], [lerpf(a, c, k / 2.0), lerpf(qa, qc, k / 2.0) - 4.7, lerpf(yb.call(a), yb.call(c), k / 2.0) + 0.95], 0.025)
		for k in 6:   # rot-weiss gestreifte Wand unter der aeusseren Rampe
			var a1 := lerpf(a, c, k / 6.0); var c1 := lerpf(a, c, (k + 1) / 6.0)
			qd(b, red if k % 2 else h.m.board, [a1, lerpf(qa, qc, k / 6.0) - 2.42, Y0], [c1, lerpf(qa, qc, (k + 1) / 6.0) - 2.42, Y0], [c1, lerpf(qa, qc, (k + 1) / 6.0) - 2.42, lerpf(ya.call(a), ya.call(c), (k + 1) / 6.0) + 0.15], [a1, lerpf(qa, qc, k / 6.0) - 2.42, lerpf(ya.call(a), ya.call(c), k / 6.0) + 0.15], [a, 20, 2])
		ln(b, steel, [a, qa - 2.42, ya.call(a) + 1.05], [c, qc - 2.42, ya.call(c) + 1.05], 0.03)
		ln(b, steel, [a, qa - 2.42, ya.call(a) + 0.1], [a, qa - 2.42, ya.call(a) + 1.05], 0.025)
	qd(b, stone, [4239, bs(4239.0) - 4.8, Y0], [4239, bs(4239.0) - 0.1, Y0], [4239, bs(4239.0) - 0.1, 4.4], [4239, bs(4239.0) - 4.8, 4.4], [4230, 10, 2], true)
	# Glaspyramiden, Leuchten, Anzeiger
	_pyr(b, gy, 4218.0, 5.3, 3.4, 3.3, 5.7, true)
	_pyr(b, gy, 4245.5, 6.2, 3.3, 3.3, 5.6, true)
	for x in [4227.5, 4236.0, 4256.0]: _pyr(b, gy, x, 4.4, 1.9, 3.1, 4.3, false)
	_pyr(b, gy, 4204.5, -7.0, 1.7, 3.1, 4.2, false)
	rd(b, steel, [4218.0, 5.6, Y0], [4218.0, 5.6, 2.7], 0.75, 20, true)
	bench(b, 4218.0, 4.7, -1.0, gy)
	bench(b, 4245.5, 6.4, 1.0, gy)
	for x in [4203.5, 4212.5, 4223.0, 4232.0, 4241.0, 4251.0, 4259.0]:
		_plate_lamp(b, gy, x, 3.5)
		if x < 4218.0 or x > 4248.0: _plate_lamp(b, gy, x, gap - 3.5)
	for q in [4.3, gap - 3.6]:
		var x := 4211.0 if q > 0 else 4252.5
		rd(b, gy, [x, q, Y0], [x, q, 4.3], 0.07, 8)
		display(b, x + 0.2, q, 3.35, 3.9, true, "U6  Flughafen/Messe" if q > 0 else "U6  Gerlingen")
	sos(b, 4222.5, 3.4)
	sos(b, 4238.0, gap - 4.4)
	for x in [4230.0, 4254.0]: bx(b, h.m.bin, x, x + 0.4, 4.4, 4.75, 1.3, 1.95)
	# Tunnelmuender
	for x in [u0, u1]: bx(b, conc, x - 0.1, x + 0.1, bn(x), bs(x), DECK, G + 0.55)
	_put(b, 520.0)
	b = MB.new()      # Platz oben: verglastes Vordach und Uhrturm
	var y := 6.4
	for i in 8:
		var q := lerpf(-12.0, 13.0, i / 7.0)
		for k in [4265.4, 4268.2]: rd(b, gy, [k, q, y - 0.3], [k, q, y + 3.0], 0.09, 8)
		if i < 7:
			var q1 := lerpf(-12.0, 13.0, (i + 1) / 7.0)
			qd(b, tint, [4264.2, q, y + 3.15], [4269.4, q, y + 3.4], [4269.4, q1, y + 3.4], [4264.2, q1, y + 3.15], [4266, q, 0], true)
			qd(b, glass, [4264.3, q + 0.05, y + 3.3], [4264.3, q1 - 0.05, y + 3.3], [4264.3, q1 - 0.05, y + 4.1], [4264.3, q + 0.05, y + 4.1], [4270, q, y], true)
			ln(b, gy, [4264.2, q, y + 3.15], [4269.4, q, y + 3.4], 0.05)
	bx(b, gy, 4264.1, 4264.3, -12.2, 13.2, y + 3.0, y + 3.3)
	var tw := 4273.0
	for k in [[-0.6, 3.0], [0.6, 3.0], [-0.6, 4.2], [0.6, 4.2]]: rd(b, gy, [tw + k[0], k[1], y - 0.4], [tw + k[0], k[1], y + 11.5], 0.09, 8)
	bx(b, h.m.dark, tw - 0.55, tw + 0.55, 3.05, 4.15, y + 1.0, y + 6.5)
	bx(b, h.m.yellow, tw - 0.57, tw + 0.57, 3.3, 3.9, y + 6.8, y + 8.6)
	bx(b, h.m.board, tw - 0.6, tw + 0.6, 3.0, 4.2, y + 9.6, y + 11.0)
	bx(b, gy, tw - 0.75, tw + 0.75, 2.85, 4.35, y + 11.4, y + 11.6)
	var n := Node3D.new()
	n.transform = p.xf(tw, 3.6, y + 10.3)
	w.add_child(n)
	for f in [0.0, PI]:
		h._hands(n, Vector3(0, 0, 0.63 if f == 0.0 else -0.63), f, 0.5, 0.03)
	_put(b, 900.0)
	h.rim("Weilimdorf Löwen-Markt", self, steel, true, func(x: float, q: float) -> bool: return x < 4205.6 and q < -8.2 and x > 4200.0 or x < 4207.5 and q > 8.6 and x > 4200.0 or x > 4261.0 and (q > 9.0 and q < 11.8 or q < -8.1) or q > 7.0 and x > 4207.0 or q < -10.0 and x > 4205.0)
	if w.night > 0.2:
		for x in [4206.0, 4220.0, 4234.0, 4248.0, 4259.0]: lamp(x, 3.5, 3.6); lamp(x, gap - 3.6, 3.6)
	for x in [4268.0, 4278.0]: lamp(x, 3.0, 3.3); lamp(x, gap - 3.0, 3.3)

func _pyr(b: MB, m: Material, u: float, q: float, r: float, ye: float, yp: float, four: bool) -> void:
	var c := [[u - r, q - r], [u + r, q - r], [u + r, q + r], [u - r, q + r]]
	for i in 4:
		var a: Array = c[i]; var d: Array = c[(i + 1) % 4]
		var mu: float = (a[0] + d[0]) / 2; var mq: float = (a[1] + d[1]) / 2
		qd(b, tint, [a[0], a[1], ye], [d[0], d[1], ye], [u, q, yp], [u, q, yp], [u, q, 0], true)
		ln(b, m, [a[0], a[1], ye], [d[0], d[1], ye], 0.06)
		ln(b, m, [a[0], a[1], ye], [u, q, yp], 0.05)
		ln(b, m, [mu, mq, ye], [u, q, yp], 0.03)
		ln(b, m, [lerpf(a[0], u, 0.5), lerpf(a[1], q, 0.5), (ye + yp) / 2], [lerpf(d[0], u, 0.5), lerpf(d[1], q, 0.5), (ye + yp) / 2], 0.03)
		if four: rd(b, m, [lerpf(a[0], u, 0.2), lerpf(a[1], q, 0.2), Y0], [lerpf(a[0], u, 0.2), lerpf(a[1], q, 0.2), ye + 0.2 * (yp - ye)], 0.06, 8)
	if not four:
		rd(b, m, [u, q, Y0], [u, q, yp], 0.09, 10)
		for i in 4: ln(b, m, [u, q, ye - 0.5], [lerpf(c[i][0], u, 0.45), lerpf(c[i][1], q, 0.45), ye + 0.4 * (yp - ye)], 0.03)

func _plate_lamp(b: MB, m: Material, u: float, q: float) -> void:
	for e in [-0.07, 0.07]: rd(b, m, [u + e, q, Y0], [u + e, q, 4.0], 0.035, 8)
	for e in [-1.0, 1.0]:
		qd(b, h.m.white, [u + e * 0.1, q - 0.5, 3.75], [u + e * 0.95, q - 0.5, 3.5], [u + e * 0.95, q + 0.5, 3.5], [u + e * 0.1, q + 0.5, 3.75], [u, q, 0])
		qd(b, lit, [u + e * 0.1, q - 0.5, 3.74], [u + e * 0.95, q - 0.5, 3.49], [u + e * 0.95, q + 0.5, 3.49], [u + e * 0.1, q + 0.5, 3.74], [u, q, 9])

func _umbrella(b: MB, u: float, q: float, y: float, c: Color) -> void:
	var m := w._std(c, 0.85)
	rd(b, h.m.white, [u, q, y], [u, q, y + 2.6], 0.03, 6)
	for i in 8:
		var a := TAU * i / 8; var d := TAU * (i + 1) / 8
		qd(b, m, [u + cos(a) * 1.7, q + sin(a) * 1.25, y + 2.1], [u + cos(d) * 1.7, q + sin(d) * 1.25, y + 2.1], [u, q, y + 2.65], [u, q, y + 2.65], [u, q, 0], true)
	for e in [-1.0, 1.0]:
		rd(b, h.m.wood, [u + e * 1.1, q, y + 0.7], [u + e * 1.1, q, y + 0.74], 0.4, 10, true)
		rd(b, h.m.dark, [u + e * 1.1, q, y], [u + e * 1.1, q, y + 0.7], 0.03, 6)
		for k in [-0.7, 0.7]: bx(b, h.m.wood, u + e * 1.1 - 0.2, u + e * 1.1 + 0.2, q + k - 0.2, q + k + 0.2, y + 0.42, y + 0.46)

func zones() -> Array:
	return [[4200.0, 4282.5, 1.8, 4.9, Y0, Y0], [4200.0, 4239.0, 4.9, 8.2, Y0, Y0], [4239.5, 4261.5, 4.9, 9.0, Y0, Y0], [4239.5, 4249.8, 9.0, 12.8, Y0, Y0], [4249.8, 4261.2, 9.4, 11.4, Y0, 6.15], [4261.0, 4275.0, -11.0, 12.0, 6.4, 6.5],
		[4200.0, 4282.5, gap - 4.9, gap - 1.8, Y0, Y0], [4217.5, 4250.0, -10.0, gap - 4.8, Y0, Y0], [4205.3, 4217.6, -10.2, -8.5, 5.72, Y0], [4249.9, 4261.2, -10.2, -8.5, Y0, 5.85]]
