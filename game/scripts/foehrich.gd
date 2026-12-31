class_name Foehrich extends Bau
## Föhrich: Hang-Haltestelle mit Empore, Rundstuetzen, blauem Glasvorbau und hellblauen Bogenleuchten.

const MZ := 5.7         # Emporenboden
const RF := 8.6         # Dachunterkante

func _init(halts: Stations, path: TrackPath, st: Dictionary, t: Dictionary) -> void:
	super(halts, path, 7140.0, -4.25)
	var b := MB.new()
	var lb := w._std(Color("86b4cf"), 0.5)
	var bl := w._std(Color("2747b4"), 0.45)
	var fE: float = t.fE
	floor_(b, pave, 7112.6, 7194.0, func(u: float) -> Array: return [2.57, 5.02 if u > fE else clampf(5.75 + (u - 7119.0) * 0.64, 5.75, 10.3)])
	floor_(b, pave, 7112.6, 7194.0, func(u: float) -> Array: return [gap - 5.0, gap - 2.57])
	for q in [2.7, gap - 2.85]: floor_(b, w._std(Color("5a5d5f"), 0.9), 7112.6, 7194.0, func(_u: float) -> Array: return [q, q + 0.12], Y0 + 0.012)
	# Suedwand aus Natursteinplatten, erst am Bahnsteig, dann zurueckgesetzt
	var u := 7110.0
	while u < 7126.0:
		var q0 := 5.7 if u < 7119.0 else 5.7 + (u - 7119.0) * 0.64; var q1 := 5.7 if u + 2.0 < 7119.0 else 5.7 + (u + 2.0 - 7119.0) * 0.64
		if u < 7124.0 or true: qd(b, stone, [u, minf(q0, 10.25), -0.6], [u + 2.0, minf(q1, 10.25), -0.6], [u + 2.0, minf(q1, 10.25), 5.9], [u, minf(q0, 10.25), 5.9], [u, 20, 2])
		qd(b, stone, [u, minf(q0, 10.25), 5.9], [u + 2.0, minf(q1, 10.25), 5.9], [u + 2.0, minf(q1, 10.25) + 0.35, 5.9], [u, minf(q0, 10.25) + 0.35, 5.9], [u, 6, 0])
		u += 2.0
	while u < fE - 0.1:
		var v := minf(u + 3.0, fE)
		qd(b, stone, [u, 10.3, Y0], [v, 10.3, Y0], [v, 10.3, RF], [u, 10.3, RF], [u, 20, 2])
		u = v
	plate(b, 7116.0, 5.66, 3.6, 5.0, false, "Föhrich", lb)
	plate(b, 7128.5, 10.24, 3.4, 3.0, false, "Föhrich", lb)
	# Nordseite: niedrige Mauer mit Stuetzenreihe, Gruen und gemauerten Pfeilern
	for i in 9:
		var a := 7137.0 + i * 2.0
		if a < fE - 1.5: rd(b, white, [a, gap - 4.4, Y0], [a, gap - 4.4, 3.7], 0.24, 14)
	bx(b, conc, 7135.5, fE, gap - 5.3, gap - 3.95, 3.7, 4.35)
	for i in 14: bush(b, 7122.0 + i * 2.2, gap - 5.9, 3.9 + 0.02 * i, rg.randf_range(0.5, 1.0))
	var brick := tiles(Color("a9a294"), 0.22, 0.11, 0.12)
	for a in [7111.0, 7114.6, 7118.2, 7121.8]:
		bx(b, brick, a - 0.5, a + 0.5, gap - 5.35, gap - 4.4, -0.7, 5.3)
		for e in [[-1, -1, 1, -1], [1, -1, 1, 1], [1, 1, -1, 1], [-1, 1, -1, -1]]: qd(b, brick, [a + e[0] * 0.5, gap - 4.875 + e[1] * 0.475, 5.3], [a + e[2] * 0.5, gap - 4.875 + e[3] * 0.475, 5.3], [a, gap - 4.875, 5.75], [a, gap - 4.875, 5.75], [a, gap - 4.875, 0])
		if a < 7121.0:
			bx(b, h.m.white, a + 1.0, a + 2.6, gap - 4.75, gap - 4.65, 1.5, 3.6)
			bx(b, w._std(Color("b4503c") if int(a) % 2 else Color("3f7ea6"), 0.6), a + 1.1, a + 2.5, gap - 4.655, gap - 4.63, 1.6, 3.5)
	plate(b, 7131.0, gap - 5.32, 2.9, 3.0, true, "Föhrich", lb)
	# Empore mit halbrundem Balkon und Bruecke ueber die Gleise
	var C := 7138.0; var R := 4.3
	bx(b, white, 7126.0, fE, 4.6, 7.0, MZ - 0.45, MZ)
	bx(b, white, 7146.0, fE, 7.0, 10.3, MZ - 0.45, MZ)
	bx(b, white, 7126.0, 7132.0, 7.0, 10.3, MZ - 0.45, MZ)
	bx(b, white, fE - 3.4, fE, gap - 5.3, 4.6, MZ - 0.42, MZ)
	var arc := []
	for i in 13:
		var a := PI + PI * i / 12.0
		arc.append([C + cos(a) * R * 1.25, 4.6 + sin(a) * R])
	for i in 12:
		var a: Array = arc[i]; var c: Array = arc[i + 1]
		for y in [MZ, MZ - 0.45]: qd(b, white if y == MZ else conc, [a[0], a[1], y], [c[0], c[1], y], [C, 4.6, y], [C, 4.6, y], [C, 4.6, 0.0 if y == MZ else 9.0])
		qd(b, white, [a[0], a[1], MZ - 0.45], [c[0], c[1], MZ - 0.45], [c[0], c[1], MZ + 0.08], [a[0], a[1], MZ + 0.08], [C, 4.6, MZ])
	var pr := [[7126.1, 10.2, MZ], [7126.1, 4.7, MZ], [arc[0][0], 4.7, MZ]]
	for a in arc: pr.append([a[0], a[1] + 0.06, MZ])
	pr.append_array([[fE - 3.35, 4.65, MZ], [fE - 3.35, gap - 5.2, MZ]])
	for i in pr.size() - 1:      # senkrechte Stabgelaender
		var a: Array = pr[i]; var c: Array = pr[i + 1]
		for y in [0.12, 1.05]: ln(b, steel, [a[0], a[1], MZ + y], [c[0], c[1], MZ + y], 0.025)
		var n := maxi(1, int(Vector2(c[0] - a[0], c[1] - a[1]).length() / 0.16))
		for k in n: ln(b, steel, [lerpf(a[0], c[0], float(k) / n), lerpf(a[1], c[1], float(k) / n), MZ + 0.12], [lerpf(a[0], c[0], float(k) / n), lerpf(a[1], c[1], float(k) / n), MZ + 1.05], 0.008 if k % 8 else 0.025)
	rail(b, steel, [[7132.0, 7.05, MZ], [7146.0, 7.05, MZ]], false, 1.5, 6)
	# Dach: Natursteinblende, begruent
	var roof := func(u0: float, u1: float, q0: float, q1: float) -> void:
		bx(b, conc, u0, u1, q0, q1, RF, RF + 0.3)
		bx(b, w._std(Color("55652f"), 1.0), u0 + 0.2, u1 - 0.2, q0 + 0.2, q1 - 0.2, RF + 0.3, RF + 1.25)
		for e in [[u0, q0, u1, q0], [u0, q0, u0, q1], [u1, q0, u1, q1], [u0, q1, u1, q1]]:
			qd(b, stone, [e[0], e[1], RF - 0.05], [e[2], e[3], RF - 0.05], [e[2], e[3], RF + 1.35], [e[0], e[1], RF + 1.35], [(u0 + u1) / 2, (q0 + q1) / 2, RF + 0.5], true)
	roof.call(7123.0, fE + 3.0, 4.0, 14.0)
	roof.call(fE - 5.0, fE + 3.0, gap - 6.5, 4.0)
	for i in 26: bush(b, rg.randf_range(7124.0, fE + 2.0), rg.randf_range(5.0, 13.0), RF + 1.1, rg.randf_range(0.5, 1.4))
	for i in 7: bush(b, rg.randf_range(fE - 4.0, fE + 2.0), rg.randf_range(gap - 5.5, 3.0), RF + 1.1, rg.randf_range(0.4, 1.0))
	qd(b, h.m.dark, [fE - 0.05, gap - 6.0, DECK], [fE - 0.05, 10.3, DECK], [fE - 0.05, 10.3, RF], [fE - 0.05, gap - 6.0, RF], [fE + 5, 0, 6])
	qd(b, stone, [7123.0, 10.4, 5.0], [7126.0, 10.4, 5.0], [7126.0, 10.4, RF], [7123.0, 10.4, RF], [7124, 20, 6], true)
	# Stuetzen: Bahnsteig, Gleismitte mit spitzem Kopf, im Tunnel weiter
	for a in [7128.5, 7139.0, 7149.0]:
		rd(b, white, [a, 5.7, Y0], [a, 5.7, RF], 0.42, 18)
		rd(b, white, [a, 5.7, MZ - 0.75], [a, 5.7, MZ - 0.4], 0.62, 18, true)
	for a in [7135.0, 7146.6]: rd(b, white, [a, 9.95, MZ], [a, 9.95, RF], 0.32, 14)
	rd(b, white, [fE - 4.6, gap - 4.6, Y0], [fE - 4.6, gap - 4.6, RF], 0.4, 16)
	var mid := gap / 2.0
	rd(b, white, [7143.0, mid, -0.3], [7143.0, mid, 5.1], 0.40, 14)
	bx(b, stone, 7142.5, 7143.5, mid - 0.45, mid + 0.45, 5.1, 7.6)
	for e in [[-1, -1, 1, -1], [1, -1, 1, 1], [1, 1, -1, 1], [-1, 1, -1, -1]]: qd(b, stone, [7143 + e[0] * 0.5, mid + e[1] * 0.45, 7.6], [7143 + e[2] * 0.5, mid + e[3] * 0.45, 7.6], [7143, mid, 8.3], [7143, mid, 8.3], [7143, mid, 0])
	var x := fE - 1.7
	while x < 7194.0:
		rd(b, white, [x, mid, -0.3], [x, mid, DECK - 0.4 if x < fE else DECK], 0.36, 14)
		x += 8.0
	# Blauer Glasvorbau
	for i in 13:
		var a: Array = arc[i]
		if i % 2 == 0: rd(b, bl, [a[0], a[1] + 0.1, MZ], [a[0], a[1] + 0.1, 8.9], 0.06, 8)
		if i == 12: break
		var c: Array = arc[i + 1]
		for y in [8.9, 9.35]: ln(b, bl, [a[0], a[1], y], [c[0], c[1], y], 0.05)
		for k in 3:       # Lochtraeger
			var qx := lerpf(a[0], c[0], (k + 0.5) / 3); var qy := lerpf(a[1], c[1], (k + 0.5) / 3)
			ln(b, bl, [qx, qy, 8.9], [qx, qy, 9.35], 0.045)
		var f := func(e: Array) -> Array: return [lerpf(e[0], C, 0.35), 4.0, RF + 1.4]
		qd(b, tint, [a[0], a[1], 9.4], [c[0], c[1], 9.4], f.call(c), f.call(a), [C, 4.6, 0], true)
		var fa: Array = f.call(a)
		ln(b, bl, [a[0], a[1], 9.4], fa, 0.04)
	# Treppe zur Empore, Moebel
	stairs(b, pave, 7132.6, 7145.8, 7.2, 9.6, Y0, MZ)
	for a in [7112.0 + 5.0, 7123.5]: bench(b, a, 4.6, 1.0)
	bench(b, 7129.5, 9.7, 1.0)
	bench(b, 7150.0, 9.7, 1.0)
	for q in [6.6, gap - 3.6]: sos(b, 7131.5 if q > 0 else 7140.0, q)
	for q in [4.7, gap - 4.4]: bx(b, h.m.bin, 7134.0, 7134.4, q - 0.18, q + 0.18, 1.25, 1.95)
	ticket(b, 7151.5, 8.6)
	ticket(b, 7134.0 - 2.0, gap - 4.4)
	display(b, 7136.0, 3.2, 3.5, MZ - 0.4, true, "U6  Flughafen/Messe")
	display(b, fE - 2.0, gap - 3.4, 3.5, MZ - 0.4, true, "U6  Gerlingen")
	for v in [7165.0, 7183.0]:
		plate(b, v, 5.0, 2.7, 3.0, false, "Föhrich", lb)
		plate(b, v, gap - 5.0, 2.7, 3.0, true, "Föhrich", lb)
	# Hellblaue Bogenleuchten
	for i in 6:
		var a := 7115.0 + i * 6.0
		_bow(b, lb, a, gap - 4.35, 1.0)
		if a < 7125.0: _bow(b, lb, a + 1.0, 5.2, -1.0)
	for i in 5:       # Leuchten unter Empore und Dach
		bx(b, lit, 7128.0 + i * 5.0, 7129.8 + i * 5.0, 3.4, 3.65, MZ - 0.62, MZ - 0.5) if i in [0, 4] else bx(b, lit, 7128.0 + i * 5.0, 7129.8 + i * 5.0, 5.1, 5.3, MZ - 0.62, MZ - 0.5)
		bx(b, lit, 7128.0 + i * 5.0, 7129.8 + i * 5.0, 7.6, 7.85, RF - 0.2, RF - 0.05)
	_put(b, 700.0)
	h._ceiling(st, 1.0)
	h._ceiling(st, -1.0, -gap)
	h.rim("Föhrich", self, steel, false, func(ux: float, q: float) -> bool: return ux > 7120.0 or ux < 7110.5)
	for a in [7131.0, 7148.0]: lamp(a, 5.0, 4.4, 1.0)
	if w.night > 0.2:
		for i in 4: lamp(7116.0 + i * 9.0, gap - 3.0, 3.9)
		lamp(7117.0, 3.6, 3.9)
		lamp(7138.0, 6.0, 8.0)

func _bow(b: MB, m: Material, u: float, q: float, e: float) -> void:
	rd(b, m, [u, q, Y0], [u, q, 3.7], 0.045, 8)
	var pts := [[q, 3.7], [q + 0.1 * e, 4.05], [q + 0.35 * e, 4.3], [q + 0.7 * e, 4.38], [q + 2.7 * e, 4.38], [q + 2.95 * e, 4.45], [q + 3.05 * e, 4.7]]
	for i in pts.size() - 1: ln(b, m, [u, pts[i][0], pts[i][1]], [u, pts[i + 1][0], pts[i + 1][1]], 0.035)
	ln(b, m, [u, q, 3.75], [u, q + 0.7 * e, 4.36], 0.025)
	for k in [0.9, 2.4]: ln(b, m, [u, q + k * e, 4.38], [u, q + k * e, 4.15], 0.025)
	bx(b, h.m.white, u - 0.16, u + 0.16, minf(q + 0.8 * e, q + 2.5 * e), maxf(q + 0.8 * e, q + 2.5 * e), 3.9, 4.15)
	bx(b, lit, u - 0.13, u + 0.13, minf(q + 0.85 * e, q + 2.45 * e), maxf(q + 0.85 * e, q + 2.45 * e), 3.87, 3.9)

func zones() -> Array:
	return [[7114.6, 7193.5, 1.8, 4.9, Y0, Y0], [7126.5, 7153.0, 4.9, 7.0, Y0, Y0], [7126.5, 7132.8, 7.0, 9.9, Y0, Y0], [7147.0, 7153.0, 7.0, 9.9, Y0, Y0], [7132.5, 7146.0, 7.4, 9.4, Y0, MZ],
		[7145.8, 7153.3, 4.9, 9.9, MZ, MZ], [7126.4, 7153.3, 4.9, 6.8, MZ, MZ], [7134.0, 7142.0, 1.4, 5.0, MZ, MZ], [7150.8, 7153.3, gap - 5.0, 5.0, MZ, MZ], [7114.6, 7193.5, gap - 4.3, gap - 1.8, Y0, Y0]]
