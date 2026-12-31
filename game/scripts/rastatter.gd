class_name Rastatter extends Bau
## Rastatter Straße: rotbraune Waende, blau-gelbe Gittertuerme mit orangefarbenen Dachhauben.

func _init(halts: Stations, path: TrackPath, st: Dictionary) -> void:
	super(halts, path, 3690.0, -4.1)
	var red := tiles(Color("9b7a6e"), 0.9, 1.6, 0.05)
	var bl := w._std(Color("3f86c4"), 0.6)
	var ye := w._std(Color("dfe07a"), 0.6)
	var orr := w._std(Color("c2623a"), 0.8)
	var top := func(u: float) -> float: return lerpf(3.4, 4.6, clampf((u - 3644.0) / 92.0, 0.0, 1.0))
	for s in [1.0, -1.0]:
		var b := MB.new()
		var qw := X(s, 4.95); var out := X(s, 5.25)
		floor_(b, pave, st.a - 0.8, st.b + 0.8, func(_u: float) -> Array: return [minf(X(s, 2.57), qw), maxf(X(s, 2.57), qw)])
		floor_(b, w._std(Color("4a4d50"), 0.9), st.a, st.b, func(_u: float) -> Array: return [minf(X(s, 2.6), X(s, 2.85)), maxf(X(s, 2.6), X(s, 2.85))], Y0 + 0.012)
		var u := 3643.0
		while u < 3737.0:
			var v := u + 4.0
			var a: float = top.call(u); var c: float = top.call(v)
			qd(b, red, [u, qw, -0.6], [v, qw, -0.6], [v, qw, c], [u, qw, a], [u, out, 1])
			qd(b, red, [u, out, 0.5], [v, out, 0.5], [v, out, c], [u, out, a], [u, qw, 1])
			qd(b, red, [u, qw, a], [v, qw, c], [v, out, c], [u, out, a], [u, qw, 0])
			ln(b, ye, [u, X(s, 5.1), a + 0.28], [v, X(s, 5.1), c + 0.28], 0.05)
			ln(b, bl, [u, X(s, 4.98), a + 0.02], [v, X(s, 4.98), c + 0.02], 0.10)
			ln(b, orr, [u, X(s, 5.1), a], [u, X(s, 5.1), a + 0.28], 0.025)
			u = v
		for i in 9:       # Gittertuerme
			var c := 3650.5 + i * 10.2
			if c > 3702.0 and c < 3722.0: continue
			_tower(b, bl, ye, orr, c, X(s, 4.3), s)
		_shelter(b, bl, ye, orr, 3705.0, 3720.0, s)
		for c in [3656.0, 3677.0, 3727.0]: plate(b, c, X(s, 4.93), 2.95, 2.8, s < 0, "Rastatter Straße", bl)
		for c in [3696.0]:
			bx(b, h.m.white, c - 0.65, c + 0.65, minf(qw, X(s, 4.87)), maxf(qw, X(s, 4.87)), 1.5, 3.3)
			bx(b, w._std(Color("d8b030"), 0.6), c - 0.58, c + 0.58, minf(qw, X(s, 4.85)), maxf(qw, X(s, 4.85)), 1.57, 3.23)
		sos(b, 3700.0, X(s, 4.4))
		bench(b, 3712.5, X(s, 4.3), s)
		ticket(b, 3708.0, X(s, 4.4))
		bx(b, h.m.wood, 3685.5, 3686.3, minf(X(s, 4.2), X(s, 4.8)), maxf(X(s, 4.2), X(s, 4.8)), Y0, Y0 + 0.9)
		var dq := X(s, 3.2)
		for e in [-1.2, 1.2]: rd(b, ye, [3701.5, dq + e, Y0], [3701.5, dq + e, 3.8], 0.035, 8) if absf(dq + e - (0.0 if s > 0 else gap)) > 3.5 else ln(b, ye, [3701.5, dq - e, 3.8], [3701.5, dq + e, 3.8], 0.04)
		display(b, 3701.5, dq, 3.3, 3.8, true, "U6  Flughafen/Messe" if s > 0 else "U6  Gerlingen")
		_put(b, 520.0)
	if w.night > 0.2:
		for i in 5: lamp(3656.0 + i * 17.0, 3.4, 4.2); lamp(3656.0 + i * 17.0, gap - 3.4, 4.2)

func _tower(b: MB, bl: Material, ye: Material, orr: Material, u: float, q: float, s: float) -> void:
	var r := 0.45; var H := 6.9
	var c := [[u - r, q - r], [u + r, q - r], [u + r, q + r], [u - r, q + r]]
	for i in 4:
		var a: Array = c[i]; var d: Array = c[(i + 1) % 4]
		ln(b, bl, [a[0], a[1], Y0], [a[0], a[1], H], 0.06)
		for k in 6:
			var y0 := lerpf(Y0 + 0.2, H, k / 6.0); var y1 := lerpf(Y0 + 0.2, H, (k + 1) / 6.0)
			ln(b, bl, [a[0], a[1], y1], [d[0], d[1], y1], 0.05)
			ln(b, ye, [a[0], a[1], y0], [d[0], d[1], y1], 0.012)
			ln(b, ye, [a[0], a[1], y1], [d[0], d[1], y0], 0.012)
		for k in 5: ln(b, ye, [lerpf(a[0], d[0], (k + 0.5) / 5), lerpf(a[1], d[1], (k + 0.5) / 5), H], [lerpf(a[0], d[0], (k + 0.5) / 5), lerpf(a[1], d[1], (k + 0.5) / 5), H + 0.62], 0.024)
		var e := 1.25
		qd(b, orr, [u + (a[0] - u) * e, q + (a[1] - q) * e, H + 0.72], [u + (d[0] - u) * e, q + (d[1] - q) * e, H + 0.72], [u, q, H + 1.15], [u, q, H + 1.15], [u, q, 0])
		qd(b, orr, [u + (a[0] - u) * e, q + (a[1] - q) * e, H + 0.6], [u + (d[0] - u) * e, q + (d[1] - q) * e, H + 0.6], [u + (d[0] - u) * e, q + (d[1] - q) * e, H + 0.72], [u + (a[0] - u) * e, q + (a[1] - q) * e, H + 0.72], [u, q, H + 0.66])
	qd(b, orr, [u - 0.55, q - 0.55, H + 0.61], [u + 0.55, q - 0.55, H + 0.61], [u + 0.55, q + 0.55, H + 0.61], [u - 0.55, q + 0.55, H + 0.61], [u, q, 20])
	rd(b, h.m.conc, [u, q, Y0], [u, q, Y0 + 0.3], 0.95, 16, true)
	for k in 5: bush(b, u + cos(k * 1.3) * 0.65, q + sin(k * 1.3) * 0.6, Y0 + 0.28, 0.26)
	# Ausleger mit blauem Leuchtenkasten
	var q1 := q - s * 0.45; var q2 := q - s * 2.6
	ln(b, ye, [u, q1, 2.9], [u, q1, 4.7], 0.05)
	ln(b, ye, [u, q1, 4.7], [u, q2, 4.95], 0.045)
	qd(b, bl, [u - 0.2, q1 - s * 0.35, 4.62], [u + 0.2, q1 - s * 0.35, 4.62], [u + 0.2, q2, 4.84], [u - 0.2, q2, 4.84], [u, q, 0])
	for k in [-0.2, 0.2]: qd(b, bl, [u + k, q1 - s * 0.35, 4.45], [u + k, q2, 4.67], [u + k, q2, 4.84], [u + k, q1 - s * 0.35, 4.62], [u, q1, 4.6], true)
	qd(b, lit, [u - 0.18, q1 - s * 0.35, 4.46], [u + 0.18, q1 - s * 0.35, 4.46], [u + 0.18, q2, 4.68], [u - 0.18, q2, 4.68], [u, q, 9])

func _shelter(b: MB, bl: Material, ye: Material, orr: Material, u0: float, u1: float, s: float) -> void:
	var a := X(s, 1.95); var c := X(s, 4.9); var ye0 := 3.45
	for u in [u0 + 0.4, (u0 + u1) / 2, u1 - 0.4]:
		for x in [2.9, 4.7]: ln(b, bl, [u, X(s, x), Y0], [u, X(s, x), ye0], 0.06)
	for y in [ye0, ye0 + 0.42]:
		for e in [[u0, a, u1, a], [u0, a, u0, c], [u1, a, u1, c]]: ln(b, ye, [e[0], e[1], y], [e[2], e[3], y], 0.045)
	for i in 31: ln(b, ye, [lerpf(u0, u1, i / 30.0), a, ye0], [lerpf(u0, u1, i / 30.0), a, ye0 + 0.42], 0.022)
	for i in 7:
		for u in [u0, u1]: ln(b, ye, [u, lerpf(a, c, i / 6.0), ye0], [u, lerpf(a, c, i / 6.0), ye0 + 0.42], 0.022)
	var m := (a + c) / 2; var y1 := ye0 + 0.45; var y2 := ye0 + 1.35
	qd(b, orr, [u0 - 0.2, a - s * 0.2, y1], [u1 + 0.2, a - s * 0.2, y1], [u1 - 2.0, m, y2], [u0 + 2.0, m, y2], [(u0 + u1) / 2, m, 0], true)
	qd(b, orr, [u0 - 0.2, c, y1], [u1 + 0.2, c, y1], [u1 - 2.0, m, y2], [u0 + 2.0, m, y2], [(u0 + u1) / 2, m, 0], true)
	for e in [[u0 - 0.2, u0 + 2.0], [u1 + 0.2, u1 - 2.0]]: qd(b, orr, [e[0], a - s * 0.2, y1], [e[0], c, y1], [e[1], m, y2], [e[1], m, y2], [(u0 + u1) / 2, m, 0], true)
	bx(b, h.m.white, u0, u1, minf(a, c), maxf(a, c), ye0 + 0.4, ye0 + 0.44)
	bx(b, lit, u0 + 1, u1 - 1, m - 0.1, m + 0.1, ye0 + 0.32, ye0 + 0.4)
	qd(b, glass, [u0 + 0.4, X(s, 2.95), 1.2], [u0 + 0.4, X(s, 4.7), 1.2], [u0 + 0.4, X(s, 4.7), 3.2], [u0 + 0.4, X(s, 2.95), 3.2], [u0, a, 1], true)

func zones() -> Array:
	return [[3647.0, 3733.0, 1.9, 4.75, Y0, Y0], [3647.0, 3733.0, gap - 4.75, gap - 1.9, Y0, Y0]]
