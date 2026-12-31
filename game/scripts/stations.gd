class_name Stations extends RefCounted
## Ausstattung der Haltestellen nach Vorbild: Stadtbahn-Schilder, Wartehallen, Gelaender, Uhren
## und die Sonderbauten Gerlingen (Glasdach), Gerlingen Siedlung (Farbtafeln), Feuerbach Bahnhof (Tonnendach).

const COL := {"U6": Color("6f2f8c"), "U13": Color("e0308a"), "U16": Color("66731c")}
const Y0 := 0.96      # Bahnsteighoehe ueber Schiene

var w: World
var p: TrackPath
var dn: String
var tun: Array
var wgp: WGP
var clocks := []      # [Stunden-, Minutenzeiger]
var m := {}
var _rail := []; var _lamp := []; var _wall := []; var _can := []; var _ycol := []

func _init(world: World) -> void:
	w = world
	var n := w.night
	m = {"post": w._std(Color("7d8488"), 0.5), "dark": w._std(Color("3d4347"), 0.55), "white": w._std(Color("e9ebea"), 0.5, n * 0.25), "blue": w._std(Color("0d439a"), 0.8, n * 0.6),
		"board": w._std(Color("f2f2ee"), 0.8, n * 0.9), "orange": w._std(Color("d9541a"), 0.8, n * 0.3), "bin": w._std(Color("5b8fc4"), 0.7), "wood": w._std(Color("8a5a34"), 0.8), "yellow": w._std(Color("f0b400"), 0.5),
		"steel": w._std(Color("a8aeb0"), 0.35), "conc": w._std(Color("a5a298"), 0.95), "corr": w._std(Color("a39c8c"), 0.6), "stripe": w._std(Color("d9d64a"), 0.6, 0.1), "black": w._std(Color("1c1e20"), 0.6)}
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.62, 0.78, 0.80, 0.30)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.05
	g.metallic = 0.3
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	m["glass"] = g

## Linien je Halt und Richtung: [Linie, Ziel]
static func lines(name: String, east: bool) -> Array:
	var o: Array = Sim.KEYS.keys()
	var i := o.find(name)
	var r := []
	if east:
		r.append(["U6", "Flughafen/Messe"])
		if i >= o.find("Feuerbach Pfostenwäldle"): r.append(["U13", "Hedelfingen"])
		if i >= o.find("Giebel"): r.append(["U16", "Fellbach"])
	else:
		r.append(["U6", "Gerlingen"])
		if i > o.find("Feuerbach Pfostenwäldle"): r.append(["U13", "Pfostenwäldle"])
		if i > o.find("Giebel"): r.append(["U16", "Giebel"])
	return r

func _in(u: float) -> bool:
	for t in tun:
		if u >= t[0] and u <= t[1]: return true
	return false

func _node(u: float, q: float, mb: MB, end := 450.0) -> Node3D:
	var n := Node3D.new()
	n.transform = p.xf(u, q, Y0)
	w.add_child(n)
	var c := mb.node()
	c.visibility_range_end = end
	n.add_child(c)
	return n

func _lab(n: Node3D, pos: Vector3, yaw: float, t: String, h: float, maxw: float, c: Color, bold := false, al := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var f := UI.font(700 if bold else 500)
	var l := Label3D.new()
	l.font = f
	l.font_size = 72
	l.text = t
	l.outline_size = 0
	l.horizontal_alignment = al
	l.pixel_size = minf(h / 72.0, maxw / maxf(f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x, 1.0))
	l.modulate = c
	l.shaded = w.night < 0.5
	l.double_sided = false
	l.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	if al == HORIZONTAL_ALIGNMENT_LEFT: l.offset.x = 0.0
	l.visibility_range_end = 160.0
	n.add_child(l)

const NO_SIGN := ["Gerlingen", "Weilimdorf Löwen-Markt", "Föhrich", "Wilhelm-Geiger-Platz"]
const VIA := {"Flughafen/Messe": "über Hauptbahnhof - Degerloch", "Hedelfingen": "über Bad Cannstatt", "Fellbach": "über Bad Cannstatt", "Gerlingen": "über Weilimdorf", "Giebel": "über Weilimdorf", "Pfostenwäldle": "über Feuerbach"}

## Standort des Stadtbahn-Schilds in Fahrtrichtung der jeweiligen Seite; < 0 = Haltestelle ohne Schild
static func sign_pos(st: Dictionary, east: bool) -> float:
	if st.name in NO_SIGN: return -1.0
	var end := true                                    # in der Regel das Bahnsteigende in Fahrtrichtung
	if st.name == "Gerlingen Siedlung": end = east     # beide am Ende Richtung Stuttgart
	if st.name == "Giebel": end = not east             # beide am Ende Richtung Gerlingen
	return st.b - 1.6 if end else st.a + 1.6

## Schild "U Stadtbahn" am Leuchtenmast wie am Olgaeck: Name, Tarifzone, Linien mit Ziel; von beiden Seiten lesbar
func _sign(u: float, q: float, name: String, east: bool) -> void:
	var rows := lines(name, east)
	var b := MB.new()
	var W := 0.56; var RH := 0.165
	var bot := 2.86 - 0.17 - RH * (rows.size() + 1)
	b.cyl(m.post, Vector3(0.67, 0, 0), Vector3(0.67, 4.15, 0), 0.055, 12, false)
	b.cyl(m.steel, Vector3(0.62, 4.27, 0), Vector3(0.12, 4.33, 0), 0.17, 16)       # Leuchtenkopf
	b.cyl(w.lampmat, Vector3(0.40, 4.16, 0), Vector3(0.40, 4.13, 0), 0.15, 16)
	b.bar(m.post, Vector3(0.67, 4.1, 0), Vector3(0.6, 4.28, 0), 0.05)
	for y in [bot + 0.12, 3.66]:       # Rohrschellen
		b.cyl(m.steel, Vector3(0.67, y - 0.05, 0), Vector3(0.67, y + 0.05, 0), 0.068, 12)
		b.box(m.steel, Vector3(W, y - 0.05, -0.02), Vector3(0.67, y + 0.05, 0.02))
	b.box(m.post, Vector3(-W - 0.015, bot - 0.015, -0.045), Vector3(W + 0.015, 3.80, 0.045))
	b.box(m.blue, Vector3(-W, 3.05, -0.05), Vector3(W, 3.785, 0.05))
	b.box(m.board, Vector3(-W, 2.875, -0.05), Vector3(W, 3.04, 0.05))
	b.box(m.board, Vector3(-W, 2.70, -0.05), Vector3(W, 2.86, 0.05))
	for f in [-1.0, 1.0]:
		var z0 := minf(0.0, 0.053 * f); var z1 := maxf(0.0, 0.053 * f)
		b.box(m.orange, Vector3(minf(-0.31 * f, W * f), 2.70, z0), Vector3(maxf(-0.31 * f, W * f), 2.86, z1))
	for i in rows.size() + 1:
		var y := 2.69 - i * RH
		b.box(m.board, Vector3(-W, y - RH + 0.01, -0.05), Vector3(W, y, 0.05))
		if i == rows.size(): continue
		for f in [-1.0, 1.0]:
			b.box(w._std(COL[rows[i][0]], 0.8, w.night * 0.6), Vector3(minf(-W * f, -0.33 * f), y - RH + 0.01, minf(0.0, 0.053 * f)), Vector3(maxf(-W * f, -0.33 * f), y, maxf(0.0, 0.053 * f)))
	var n := _node(u, q, b)
	for f in [1.0, -1.0]:
		var yaw := 0.0 if f > 0 else PI
		var z: float = 0.056 * f
		_lab(n, Vector3(0, 3.475, z), yaw, "U", 0.66, 0.7, Color.WHITE, true)
		_lab(n, Vector3(0, 3.115, z), yaw, "STADTBAHN", 0.13, 0.76, Color.WHITE, true)
		_lab(n, Vector3(0, 2.955, z), yaw, name.trim_prefix("Feuerbach ") if name.length() > 20 else name, 0.165, 1.04, Color(0.05, 0.05, 0.06), true)
		_lab(n, Vector3(-0.435 * f, 2.78, z), yaw, "vvs", 0.12, 0.2, Color("d9541a"), true)
		_lab(n, Vector3(-0.27 * f, 2.78, z), yaw, "Tarifzone " + ("2" if name.begins_with("Gerlingen") or name == "Breitwiesen" else "1"), 0.10, 0.6, Color.WHITE, true, HORIZONTAL_ALIGNMENT_LEFT)
		for i in rows.size():
			var y := 2.69 - (i + 0.5) * RH
			_lab(n, Vector3(-0.445 * f, y, z), yaw, "U " + rows[i][0].substr(1) if rows[i][0].length() < 3 else rows[i][0], 0.145, 0.2, Color.WHITE, true)
			var via: String = VIA.get(rows[i][1], "")
			if rows[i][1] == "Gerlingen" and name in ["Gerlingen Siedlung", "Breitwiesen", "Giebel"]: via = ""
			_lab(n, Vector3(-0.27 * f, y + (0.032 if via else 0.0), z), yaw, rows[i][1], 0.085, 0.8, Color(0.08, 0.08, 0.1), true, HORIZONTAL_ALIGNMENT_LEFT)
			if via: _lab(n, Vector3(-0.27 * f, y - 0.040, z), yaw, via, 0.075, 0.8, Color(0.12, 0.12, 0.14), false, HORIZONTAL_ALIGNMENT_LEFT)

func _board(u: float, q: float, name: String, posts := true) -> void:
	var b := MB.new()
	if posts:
		for z in [-1.25, 1.25]: b.cyl(m.post, Vector3(0, 0, z), Vector3(0, 2.72, z), 0.035, 7, false)
	b.box(m.board, Vector3(-0.03, 2.22, -1.4), Vector3(0.03, 2.66, 1.4))
	var n := _node(u, q, b)
	for f in [-1.0, 1.0]: _lab(n, Vector3(f * 0.04, 2.44, 0), f * PI / 2, name, 0.34, 2.6, Color(0.05, 0.05, 0.06), true)

func _clock(u: float, q: float) -> void:
	var b := MB.new()
	b.box(m.yellow, Vector3(-0.09, 0, -0.09), Vector3(0.09, 2.3, 0.09))
	b.box(m.board, Vector3(-0.34, 2.3, -0.34), Vector3(0.34, 2.95, 0.34))
	b.box(m.blue, Vector3(-0.342, 1.7, -0.342), Vector3(0.342, 2.28, 0.342))
	b.box(m.steel, Vector3(-0.36, 2.94, -0.36), Vector3(0.36, 2.99, 0.36))
	for f in [-1.0, 1.0]:
		for i in 12:
			var d := Vector3(sin(TAU * i / 12), cos(TAU * i / 12), 0)
			b.bar(m.black, Vector3(0, 2.625, f * 0.347) + d * 0.22, Vector3(0, 2.625, f * 0.347) + d * 0.27, 0.007)
	var n := _node(u, q, b, 250.0)
	for f in [0.0, PI]:
		_hands(n, Vector3(0, 2.625, 0.355 if f == 0.0 else -0.355), f, 0.24, 0.012)
		_lab(n, Vector3(0, 1.99, 0.35 if f == 0.0 else -0.35), f, "U", 0.42, 0.5, Color.WHITE, true)

func _hands(par: Node3D, pos: Vector3, yaw: float, r: float, th: float) -> void:
	var pair := []
	for k in [0.62, 1.0]:
		var h := MB.new()
		h.box(m.black, Vector3(-th, -r * 0.15, -0.004), Vector3(th, r * k, 0.004))
		var c := Node3D.new()
		c.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
		var a := h.node()
		a.visibility_range_end = 220.0
		c.add_child(a)
		par.add_child(c)
		pair.append(a)
	clocks.append(pair)

var _min := -1
func tick(t: float) -> void:
	var mi := int(t / 60.0)
	if mi == _min: return
	_min = mi
	for c in clocks:
		c[0].rotation.z = -TAU * fmod(mi / 720.0, 1.0)
		c[1].rotation.z = -TAU * fmod(mi / 60.0, 1.0)

## Wartehalle: weisses Flachdach mit Haltestellennamen, Glaswaende, Fahrkartenautomat, Bank
func _shelter(u: float, sg: float, far: float, name: String, dark: bool) -> void:
	var b := MB.new()
	var bx := func(mt: Material, x0: float, y0: float, z0: float, x1: float, y1: float, z1: float) -> void:
		b.box(mt, Vector3(minf(x0 * sg, x1 * sg), y0, z0), Vector3(maxf(x0 * sg, x1 * sg), y1, z1))
	# x: 0 = Rueckseite, negativ = zum Gleis
	bx.call(m.dark if dark else m.white, -2.35, 2.55, -3.4, 0.1, 2.68 if dark else 2.98, 3.4)
	bx.call(m.dark, -2.2, 2.52, -3.25, 0.0, 2.55, 3.25)
	for z in [-2.6, -0.9, 0.9, 2.6]: bx.call(m.dark, -0.06, 0, z - 0.05, 0.04, 2.55, z + 0.05)
	for z in [-2.6, 2.6]: bx.call(m.dark, -1.35, 0, z - 0.05, -1.25, 2.55, z + 0.05)
	for z in [-2.6, 2.6]: b.quad(m.glass, Vector3(-1.25 * sg, 0.2, z), Vector3(-0.06 * sg, 0.2, z), Vector3(-0.06 * sg, 2.45, z), Vector3(-1.25 * sg, 2.45, z), Vector3(0, 1, 0))
	b.quad(m.glass, Vector3(0, 0.2, -2.6), Vector3(0, 0.2, 2.6), Vector3(0, 2.45, 2.6), Vector3(0, 2.45, -2.6), Vector3(-9, 1, 0))
	bx.call(m.wood, -0.6, 0.42, -2.3, -0.15, 0.48, 0.3)
	for z in [-2.0, 0.0]: bx.call(m.dark, -0.42, 0, z - 0.04, -0.34, 0.42, z + 0.04)
	bx.call(m.orange, -0.72, 0.0, 1.2, -0.1, 1.95, 2.1)      # Fahrkartenautomat
	bx.call(m.board, -0.735, 1.05, 1.32, -0.72, 1.75, 1.98)
	bx.call(m.black, -0.74, 1.4, 1.4, -0.735, 1.66, 1.7)
	bx.call(m.bin, -0.5, 0.3, 3.0, -0.12, 0.95, 3.35)
	bx.call(m.orange, -0.52, 0.95, 2.98, -0.1, 1.05, 3.37)
	bx.call(w.lampmat, -1.15, 2.49, -2.6, -1.0, 2.52, 2.6)
	var n := _node(u, sg * (far - 0.2), b, 600.0)
	if not dark:
		_lab(n, Vector3(-2.36 * sg, 2.765, 0), -sg * PI / 2, name, 0.36, 5.8, Color(0.04, 0.04, 0.05), true)
		for f in [-1.0, 1.0]: _lab(n, Vector3(-1.12 * sg, 2.765, f * 3.41), 0.0 if f > 0 else PI, name, 0.30, 2.2, Color(0.04, 0.04, 0.05), true)

func build(d: String, path: TrackPath, stations: Array, tunnels: Array) -> void:
	dn = d
	p = path
	tun = tunnels
	for st in stations:
		var sg := 1.0 if st.side == "r" else -1.0
		var far: float = 1.42 + st.far
		var nm: String = st.name
		if nm == "Gerlingen":
			if dn == "east": _gerlingen(st, sg)
			continue
		var back := sg * (far - 0.45)
		var su := sign_pos(st, dn == "east")
		if su >= 0.0: _sign(su, sg * (far - 1.15), nm, dn == "east")
		if nm == "Wilhelm-Geiger-Platz" and w.route.has("wgp"):
			if dn == "east": wgp = WGP.new(self, p, w.route.wgp, st)
			continue
		if not st.roof:       # Tunnelbahnhof
			for k in 4: _board(lerpf(st.a + 11.0, st.b - 11.0, k / 3.0), sg * (far - 0.12), nm, false)
			_ceiling(st, sg)
			continue
		var bf := nm == "Feuerbach Bahnhof"
		var sied := nm == "Gerlingen Siedlung"
		_clock(st.a + 8.0, back)
		var u: float = st.a + 2.0
		while u < st.b - 1.0:
			(_wall if sied else _rail).append(p.xf(u, sg * (far - 0.05), Y0))
			u += 4.0
		u = st.a + 12.0
		while u < st.b - 6.0:
			var t := p.xf(u, back, Y0)
			if sg < 0: t.basis = t.basis.rotated(Vector3.UP, PI)
			_lamp.append(t)
			u += 14.0
		if bf:
			u = st.a + 14.0
			while u < st.b - 12.0:
				_can.append(p.xf(u, sg * 3.45, Y0))
				if int((u - st.a - 14.0) / 4.0) % 2 == 0: _ycol.append(p.xf(u, sg * 3.45, Y0))
				u += 4.0
			for k in 2: _board(lerpf(st.a, st.b, 0.3 + 0.4 * k), sg * (far - 0.3), nm)
			for k in [0.42, 0.58]: _bench(lerpf(st.a, st.b, k), sg * (far - 1.0))
		else:
			for k in [0.3, 0.68]: _shelter(lerpf(st.a, st.b, k), sg, far, nm, sied)
			_board(lerpf(st.a, st.b, 0.49), sg * (far - 0.3), nm)
		if sied and dn == "west":
			var cols := ["7a4a9c", "4f9fd6", "44b07a", "d9c93a", "e89a2c", "4f9fd6"]
			for i in cols.size():
				var b := MB.new()
				b.box(w._std(Color(cols[i]), 0.7), Vector3(-0.06, 1.5, -1.3), Vector3(0.06, 2.7, 1.3))
				_node(st.a + 8.0 + i * 13.0, sg * (far - 0.2), b)
	if dn == "west": _flush()

func _bench(u: float, q: float) -> void:
	var b := MB.new()
	for s in [-1.0, 1.0]:
		b.box(m.dark, Vector3(minf(s * 0.05, s * 0.5), 0.42, -0.9), Vector3(maxf(s * 0.05, s * 0.5), 0.47, 0.9))
		b.quad(m.dark, Vector3(s * 0.05, 0.47, -0.9), Vector3(s * 0.05, 0.47, 0.9), Vector3(0, 0.95, 0.9), Vector3(0, 0.95, -0.9), Vector3(-s, 0.6, 0))
	for z in [-0.6, 0.6]: b.box(m.dark, Vector3(-0.05, 0, z - 0.05), Vector3(0.05, 0.45, z + 0.05))
	_node(u, q, b, 200.0)

func _omni(n: Node3D, y: float) -> void:
	var o := OmniLight3D.new()
	o.omni_range = 16.0
	o.light_energy = 1.4
	o.light_color = Color(1, 0.96, 0.88)
	o.position = Vector3(0, y, 0)
	o.distance_fade_enabled = true
	o.distance_fade_begin = 110.0
	n.add_child(o)

func _ceiling(st: Dictionary, sg: float) -> void:
	var lm := w._std(Color(1, 0.97, 0.88), 0.5, 2.0)
	for k in 10:
		var u := lerpf(st.a + 4, st.b - 4, k / 9.0)
		if not _in(u): continue
		var b := MB.new()
		b.box(lm, Vector3(-0.08, 3.62, -2.6), Vector3(0.08, 3.70, 2.6))
		var n := _node(u, sg * 2.6, b)
		if k % 3 == 1: _omni(n, 3.2)

## Gerlingen: Mittelbahnsteig mit Glasdach, Portalrahmen, Zielanzeigern
func _gerlingen(st: Dictionary, sg: float) -> void:
	var mid: float = sg * (1.42 + st.far / 2.0)
	var lm := w._std(Color(1, 0.98, 0.9), 0.5, 0.6 + w.night * 2.0)
	var u: float = st.a + 5.0
	var k := 0
	while u < st.b - 3.0:
		var b := MB.new()
		b.box(m.post, Vector3(-0.09, 0, -0.09), Vector3(0.09, 3.6, 0.09))
		b.box(m.post, Vector3(-2.2, 3.5, -0.06), Vector3(2.2, 3.62, 0.06))
		for s in [-1.0, 1.0]: b.box(lm, Vector3(minf(s * 1.3, s * 2.3), 3.42, -0.09), Vector3(maxf(s * 1.3, s * 2.3), 3.5, 0.09))
		var txt := k % 2 == 1
		if txt:
			b.box(m.dark, Vector3(-1.75, 2.93, -0.05), Vector3(1.75, 2.99, 0.05))
			for s in [-1.0, 1.0]:
				b.box(m.board, Vector3(minf(s * 0.15, s * 1.7), 2.45, -0.06), Vector3(maxf(s * 0.15, s * 1.7), 2.9, 0.06))
				for f in [-1.0, 1.0]: b.box(w._std(COL.U6, 0.8, w.night * 0.5), Vector3(s * 0.925 - 0.55 * f - 0.14, 2.62, minf(0, f * 0.066)), Vector3(s * 0.925 - 0.55 * f + 0.14, 2.8, maxf(0, f * 0.066)))
		var n := _node(u, mid, b, 300.0)
		if txt:
			for s in [-1.0, 1.0]:
				for f in [-1.0, 1.0]:
					var yaw := 0.0 if f > 0 else PI
					_lab(n, Vector3(s * 0.925 - 0.55 * f, 2.71, f * 0.07), yaw, "U6", 0.17, 0.25, Color.WHITE, true)
					_lab(n, Vector3(s * 0.925 - 0.36 * f, 2.71, f * 0.07), yaw, "Flughafen/Messe", 0.17, 1.0, Color(0.05, 0.05, 0.06), true, HORIZONTAL_ALIGNMENT_LEFT)
		else: _bench(u + 1.2, mid)
		if _in(u) and k % 2 == 1 or w.night > 0.2: _omni(n, 3.1)
		u += 9.0
		k += 1
	for z in [0.22, 0.5, 0.78]: _board(lerpf(st.a, st.b, z), mid, st.name)
	_clock(st.a + 27.0, mid)
	# Glasdach ueber dem offenen Teil: geneigte Scheiben auf Rohrrahmen
	var g := MB.new()
	var len_ := 30.0
	var hy := func(x: float) -> float: return 6.5 + (x + 4.2) * 0.17
	for i in 7:
		var z := -len_ / 2 + i * len_ / 6
		g.bar(m.dark, Vector3(-4.2, hy.call(-4.2) - 0.12, z), Vector3(4.2, hy.call(4.2) - 0.12, z), 0.06)
	for i in 5:
		var x := -4.2 + i * 2.1
		g.bar(m.dark, Vector3(x, hy.call(x) - 0.06, -len_ / 2), Vector3(x, hy.call(x) - 0.06, len_ / 2), 0.035)
	g.quad(m.glass, Vector3(-4.3, hy.call(-4.3), -len_ / 2 - 0.3), Vector3(4.3, hy.call(4.3), -len_ / 2 - 0.3), Vector3(4.3, hy.call(4.3), len_ / 2 + 0.3), Vector3(-4.3, hy.call(-4.3), len_ / 2 + 0.3), Vector3.ZERO)
	for z in [-12.5, 0.0, 12.5]: g.cyl(m.steel, Vector3(0, 0, z), Vector3(0, hy.call(0.0) - 0.12, z), 0.09, 10, false)
	_node(st.a + len_ / 2 - 1.0, mid, g, 600.0)

## Reihenbauteile als Instanzen
func _flush() -> void:
	var b := MB.new()      # Gelaender, 4 m
	for z in [-2.0, 0.0]: b.cyl(m.steel, Vector3(0, 0, z), Vector3(0, 1.08, z), 0.025, 6, false)
	for y in [0.55, 1.08]: b.bar(m.steel, Vector3(0, y, -2.0), Vector3(0, y, 2.0), 0.024)
	w._chunks(b.mesh(), _rail, 260.0)
	b = MB.new()           # Betonwand, 4 m
	b.box(m.conc, Vector3(-0.1, -0.5, -2.03), Vector3(0.1, 3.1, 2.03))
	w._chunks(b.mesh(), _wall, 500.0)
	b = MB.new()           # Bahnsteigleuchte, Teller zum Gleis (+x = Rueckseite)
	b.cyl(m.post, Vector3.ZERO, Vector3(0, 4.3, 0), 0.05, 8, false)
	b.bar(m.post, Vector3(0, 4.1, 0), Vector3(-0.75, 4.2, 0), 0.025)
	b.cyl(m.steel, Vector3(-0.8, 4.2, 0), Vector3(-0.8, 4.32, 0), 0.24, 14)
	b.cyl(w.lampmat, Vector3(-0.8, 4.17, 0), Vector3(-0.8, 4.2, 0), 0.19, 14)
	w._chunks(b.mesh(), _lamp, 420.0)
	b = MB.new()           # Tonnendach Feuerbach, 4 m
	var arc := func(x: float) -> float: return 3.15 + 1.25 * (1.0 - pow(x / 2.3, 2.0))
	for i in 16:
		var x0 := -2.3 + i * 4.6 / 16; var x1 := x0 + 4.6 / 16
		var glassy := i in [7, 8]
		for z in [-2.0, -1.0, 0.0, 1.0]:
			var yell: bool = z == 0.0 and i in [5, 6, 7, 8, 9, 10]
			for f in [0.0, 0.05]:
				if glassy and f > 0.0: continue
				b.quad(m.stripe if yell else m.glass if glassy else m.corr, Vector3(x0, arc.call(x0) + f, z), Vector3(x1, arc.call(x1) + f, z), Vector3(x1, arc.call(x1) + f, z + 1.0), Vector3(x0, arc.call(x0) + f, z + 1.0), Vector3(x0, 0.0 if f > 0 else 99.0, 0))
			if not glassy: b.bar(m.post, Vector3(x0, arc.call(x0) - 0.02, z), Vector3(x1, arc.call(x1) - 0.02, z), 0.022)
	for x in [-2.3, 2.3]: b.bar(m.dark, Vector3(x, arc.call(x), -2.0), Vector3(x, arc.call(x), 2.0), 0.05)
	w._chunks(b.mesh(), _can, 700.0, true)
	b = MB.new()           # Y-Stuetze
	b.cyl(m.dark, Vector3.ZERO, Vector3(0, 2.95, 0), 0.1, 10, false)
	for s in [-1.0, 1.0]:
		b.bar(m.dark, Vector3(0, 2.85, 0), Vector3(s * 1.95, arc.call(1.95) - 0.06, 0), 0.06)
		b.bar(m.dark, Vector3(s * 0.05, 2.5, 0), Vector3(s * 1.1, 3.2, 0), 0.03)
	b.bar(w.lampmat, Vector3(-0.5, 3.0, -1.4), Vector3(-0.5, 3.0, 1.4), 0.05)
	w._chunks(b.mesh(), _ycol, 500.0)

# ---------------------------------------------------------------- Empfangsgebaeude Feuerbach
func bahnhof(l: Dictionary) -> void:
	var root := Node3D.new()
	root.transform = Transform3D(Basis(Vector3.UP, l.yaw), Vector3(l.x, l.y, l.z))
	w.add_child(root)
	var b := MB.new()
	var wall := w._std(Color("ead9b6"), 0.9); var stone := w._std(Color("b8935c"), 0.9); var roof := w._std(Color("6d4835"), 0.9)
	var dome := w._std(Color("b4bcc0"), 0.4); var win := w._std(Color("2c3238"), 0.15); var fr := w._std(Color("f1efe8"), 0.7)
	var lit := w._std(Color(1, 0.85, 0.55), 0.6, w.night * 1.2)
	var D: float = l.dep; var h := float(l.len) / 2.0
	var ctr := func(x: float, y: float) -> Vector3: return Vector3(x, y, -D / 2)
	var idx := 0
	# ein Baukoerper: x0..x1, Vorsprung, Traufhoehe, Geschosse
	var body := func(x0: float, x1: float, fz: float, H: float, hip: float) -> void:
		b.box(wall, Vector3(x0, -1.5, -D), Vector3(x1, H, fz))
		b.box(stone, Vector3(x0 - 0.05, -1.5, -D - 0.05), Vector3(x1 + 0.05, 1.3, fz + 0.06))
		for x in [x0, x1]: b.box(stone, Vector3(x - (0.06 if x == x0 else 0.55), 1.3, fz - 0.5), Vector3(x + (0.55 if x == x0 else 0.06), H, fz + 0.05))
		b.box(stone, Vector3(x0 - 0.3, H - 0.3, -D - 0.3), Vector3(x1 + 0.3, H, fz + 0.3))
		var o := 0.5; var yr := H + hip; var zc := (fz - D) / 2.0; var run := minf((x1 - x0) / 2.0 - 0.3, (fz + D) / 2.0)
		if hip < 4.0: run = 0.0
		var A := Vector3(x0 - o, H, fz + o); var B := Vector3(x1 + o, H, fz + o); var C := Vector3(x1 + o, H, -D - o); var E := Vector3(x0 - o, H, -D - o)
		var R1 := Vector3(x0 - o + run, yr, zc); var R2 := Vector3(x1 + o - run, yr, zc)
		var ins := Vector3((x0 + x1) / 2, H, zc)
		b.quad(roof, A, B, R2, R1, ins)
		b.quad(roof, E, C, R2, R1, ins)
		b.quad(roof if run > 0.0 else wall, A, E, R1, R1, ins)
		b.quad(roof if run > 0.0 else wall, B, C, R2, R2, ins)
	var window := func(x: float, y: float, z: float, ww: float, hh: float, on: bool) -> void:
		b.box(stone, Vector3(x - ww / 2 - 0.16, y - 0.18, z - 0.1), Vector3(x + ww / 2 + 0.16, y + hh + 0.18, z + 0.04))
		b.box(fr, Vector3(x - ww / 2, y, z), Vector3(x + ww / 2, y + hh, z + 0.055))
		for s in [-1.0, 1.0]:
			for q in [[0.05, 0.62], [0.67, 0.95]]: b.box(lit if on and w.night > 0.2 else win, Vector3(x + s * ww / 4 - ww / 4 + 0.05, y + hh * q[0], z), Vector3(x + s * ww / 4 + ww / 4 - 0.05, y + hh * q[1], z + 0.065))
	var arch := func(x: float, z: float, r: float, hh: float) -> void:       # Rundbogentor
		for k in [[r + 0.28, stone, 0.05], [r, fr, 0.07], [r - 0.12, win, 0.08]]:
			b.box(k[1], Vector3(x - k[0], 0.0, z - 0.1), Vector3(x + k[0], hh, z + k[2]))
			for i in 10:
				var t0 := PI * i / 10; var t1 := PI * (i + 1) / 10
				var c := Vector3(x, hh, z + k[2])
				b.quad(k[1], c, c + Vector3(cos(t0), sin(t0), 0) * k[0], c + Vector3(cos(t1), sin(t1), 0) * k[0], c, Vector3(x, hh, z - 5))
		b.box(fr, Vector3(x - r + 0.08, 0.0, z), Vector3(x + r - 0.08, hh * 0.82, z + 0.09))
		b.box(win, Vector3(x - 0.02, 0.0, z), Vector3(x + 0.02, hh * 0.82, z + 0.1))
	body.call(-h, -h + 16.0, 0.8, 12.6, 5.2)
	body.call(-h + 16.0, h - 17.0, 0.0, 7.6, 3.4)
	body.call(h - 17.0, h, 0.6, 10.6, 5.0)
	for i in 3: arch.call(-h + 3.6 + i * 4.4, 0.8, 1.35, 2.9)
	for f in 2:
		for i in 3: window.call(-h + 3.6 + i * 4.4, 5.4 + f * 3.6, 0.8, 1.5, 2.1, (i + f) % 2 == 0)
	var tx := h - 27.0       # Uhrturm
	var x := -h + 18.6
	while x < h - 18.0:
		if absf(x - tx) > 4.6:
			arch.call(x, 0.0, 1.05, 2.3)
			window.call(x, 4.7, 0.0, 1.25, 1.8, int(x) % 3 == 0)
		x += 3.7
	for f in 3:
		for i in 4: window.call(h - 14.8 + i * 4.2, 1.6 + f * 3.0, 0.6, 1.2, 1.7, (i * 3 + f) % 4 < 2)
	b.box(roof, Vector3(-h + 16.0, 4.05, 0.0), Vector3(tx - 3.6, 4.25, 1.1))
	b.box(roof, Vector3(tx + 3.6, 4.05, 0.0), Vector3(h - 17.0, 4.25, 1.1))
	b.box(stone, Vector3(tx - 4.2, -1.5, -1.0), Vector3(tx + 4.2, 4.5, 2.4))      # Eingangsvorbau mit Balustrade
	b.box(stone, Vector3(tx - 4.3, 5.15, 2.15), Vector3(tx + 4.3, 5.35, 2.5))
	for i in 15: b.box(stone, Vector3(tx - 4.1 + i * 0.57, 4.5, 2.2), Vector3(tx - 3.9 + i * 0.57, 5.15, 2.42))
	for s in [-2.6, 0.0, 2.6]: arch.call(tx + s, 2.4, 1.0, 2.4)
	var oct := []
	for i in 8: oct.append(Vector3(tx + 3.2 * cos(PI / 8 + i * PI / 4), 0, -1.6 + 3.2 * sin(PI / 8 + i * PI / 4)))
	var ax := Vector3(tx, 0, -1.6)
	for i in 8:
		var q0: Vector3 = oct[i]; var q1: Vector3 = oct[(i + 1) % 8]
		b.quad(stone, q0, q1, q1 + Vector3(0, 11.4, 0), q0 + Vector3(0, 11.4, 0), ax + Vector3(0, 5, 0))
		var prev := [q0 + (q0 - ax) * 0.12 + Vector3(0, 11.4, 0), q1 + (q1 - ax) * 0.12 + Vector3(0, 11.4, 0)]
		for k in [[1.02, 12.1], [0.86, 13.1], [0.55, 14.1], [0.16, 14.8], [0.03, 16.0]]:
			var r0: Vector3 = ax + (q0 - ax) * k[0] + Vector3(0, k[1], 0); var r1: Vector3 = ax + (q1 - ax) * k[0] + Vector3(0, k[1], 0)
			b.quad(dome, prev[0], prev[1], r1, r0, ax + Vector3(0, 10, 0))
			prev = [r0, r1]
	var zf := -1.6 + 3.2 * cos(PI / 8)
	window.call(tx, 6.0, zf, 1.5, 1.9, true)
	b.cyl(fr, Vector3(tx, 9.7, zf), Vector3(tx, 9.7, zf + 0.12), 1.05, 28)
	for i in 12:
		var d := Vector3(sin(TAU * i / 12), cos(TAU * i / 12), 0)
		b.bar(m.black, Vector3(tx, 9.7, zf + 0.125) + d * 0.8, Vector3(tx, 9.7, zf + 0.125) + d * 0.97, 0.03)
	var n := b.node()
	n.visibility_range_end = 1200.0
	root.add_child(n)
	_hands(root, Vector3(tx, 9.7, zf + 0.15), 0.0, 0.85, 0.045)
	for pr in clocks[-1]: pr.visibility_range_end = 400.0
	_lab(root, Vector3(tx, 4.05, 2.5), 0.0, "Feuerbach", 0.6, 5.0, Color(0.15, 0.12, 0.1), true)
