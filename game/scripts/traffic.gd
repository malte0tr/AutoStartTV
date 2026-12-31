class_name Traffic extends RefCounted
## Zugbetrieb auf der ganzen Linie: U6-Umlaeufe mit Wenden in Gerlingen (X-Weiche, Gleis 1 und 2 im Wechsel)
## und hinter Feuerbach Bahnhof, dazu U16 und U13. Kein Grafikcode, damit er im Test im Zeitraffer laeuft.
## Orte: Gleiskennung (S/N Streckengleise, G Gleis 3 Giebel, W Wendegleis, D Weiche) und Sued-km.

signal pa(key: String, train: Dictionary)      # Durchsage / Melodie am Bahnsteig
signal flipped(train: Dictionary)              # Fahrtrichtung gewechselt

const F := "Feuerbach Bahnhof"
const G := "Gerlingen"
const T_ANN := 13.0        # Feuerbach: Sekunden nach Tueroeffnung bis zur Durchsage
const T_MEL := 21.0        # ... bis zur Melodie
const T_CLOSE := 28.2      # ... bis Tuerschluss
const DEST := {"E": "U6 Feuerbach Bf", "W": "U6 Gerlingen", "u16e": "U16 Fellbach", "u16w": "U16 Giebel", "u13e": "U13 Hedelfingen", "u13w": "U13 Pfostenwäldle"}

var legs := {}
var trains: Array[Dictionary] = []
var lock := {"GER": null, "FEU": null}
var plat := {1: null, 2: null}      # Gerlingen: 1 = Nordgleis, 2 = Suedgleis
var last_plat := 2
var last_dep := -999.0
var t := 0.0
var _id := 0

func _init(route: Dictionary) -> void:
	for k in route.legs:
		var d: Dictionary = route.legs[k]
		legs[k] = {"name": k, "path": TrackPath.new(d), "sts": d.stations, "tk": d.tk, "len": d.length, "limits": d.get("limits", []), "east": k.begins_with("E") or k.ends_with("e"), "turn": d.get("turn", 0.0), "sig": d.get("signals", [])}

func add(line: String, leg: String, s: float, units := 1, player := false) -> Dictionary:
	_id += 1
	var x := {"id": _id, "line": line, "leg": leg, "s": s, "v": 0.0, "k": 0, "st": "run", "t": 0.0, "units": units, "player": player, "dest": "", "el": 0.0, "door": 0.0, "side": "", "ph": 0, "cars": []}
	x.dest = _dest(x)
	_next(x)
	trains.append(x)
	return x

func _dest(x: Dictionary) -> String: return DEST[x.leg if x.leg.begins_with("u") else x.leg.left(1)]
func L(x: Dictionary) -> Dictionary: return legs[x.leg]
func length(x: Dictionary) -> float: return x.units * 38.4 - 0.8

func _next(x: Dictionary) -> void:
	x.k = 0
	var st: Array = L(x).sts
	while x.k < st.size() and st[x.k].stop < x.s - 0.6: x.k += 1

## Strecken-km -> Gleis
func loc(leg: Dictionary, s: float) -> Array:
	for q in leg.tk:
		if s <= q[2] or q == leg.tk[-1]: return [q[0], q[3] + (s - q[1]) / maxf(q[2] - q[1], 0.1) * (q[4] - q[3])]
	return ["S", 0.0]

## Umkehrung: Sued-km -> Weg im Fahrweg (erster passender Abschnitt)
func s_of(leg: Dictionary, code: String, km: float) -> float:
	for q in leg.tk:
		if q[0] == code and km >= minf(q[3], q[4]) - 0.5 and km <= maxf(q[3], q[4]) + 0.5: return q[1] + (km - q[3]) / (q[4] - q[3]) * (q[2] - q[1])
	return -1.0

func front(x: Dictionary) -> Array: return loc(L(x), x.s)
func tail(x: Dictionary) -> Array: return loc(L(x), x.s - length(x))

func _touches(x: Dictionary, code: String, a: float, b: float) -> bool:
	if x.st == "gone": return false
	var f := front(x); var r := tail(x)
	var lo := 1e9; var hi := -1e9
	for q in [f, r]:
		if q[0] == code: lo = minf(lo, q[1]); hi = maxf(hi, q[1])
	return hi >= a and lo <= b

## Kein anderer Zug auf dem Abschnitt?
func clear(me: Dictionary, code: String, a: float, b: float) -> bool:
	for x in trains:
		if x != me and _touches(x, code, a, b): return false
	return true

func take(z: String, x: Dictionary) -> bool:
	if lock[z] == null: lock[z] = x.id
	return lock[z] == x.id

func _release(x: Dictionary) -> void:
	var f: float = front(x)[1]; var r: float = tail(x)[1]
	var east: bool = L(x).east
	if lock.GER == x.id:
		if east and r > 240.0 or not east and f < 92.0 and x.v < 0.05: lock.GER = null
	for p in plat:
		if plat[p] == x.id and east and r > 95.0: plat[p] = null
	if lock.FEU == x.id and (x.st == "gone" or not east and f < 8640.0 and x.v < 0.05): lock.FEU = null

# ---------------------------------------------------------------- Fahrstrassen (auch fuer die Signale des Spielers)
## Ausfahrt Gerlingen
func go_gerlingen(x: Dictionary) -> bool:
	if t - last_dep < 60.0 and lock.GER != x.id: return false
	if not clear(x, "S", 180.0, 330.0) or not take("GER", x): return false
	last_dep = t
	return true

## Einfahrt Gerlingen: Gleis waehlen, abwechselnd; liefert "W1", "W2" oder ""
func enter_gerlingen(x: Dictionary) -> String:
	for p in plat:
		if plat[p] == x.id: return "W%d" % p
	var want := 3 - last_plat
	if plat[want] != null: want = 3 - want
	if plat[want] != null or not take("GER", x): return ""
	plat[want] = x.id
	last_plat = want
	return "W%d" % want

func go_tail(x: Dictionary) -> bool: return clear(x, "S", 8645.0, 9100.0) and take("FEU", x)
func go_back(x: Dictionary) -> bool: return clear(x, "N", 8530.0, 8800.0) and take("FEU", x)

## Blockabstand: frei bis hinter den naechsten Halt
func block_free(x: Dictionary) -> bool:
	var l := L(x); var i: int = x.k
	while i < l.sts.size() and l.sts[i].stop < x.s + 5.0: i += 1
	if i >= l.sts.size(): return true
	var f := front(x); var st: Dictionary = l.sts[i]
	var g := loc(l, st.stop + 8.0)
	if st.name == G: g = ["N", 250.0]
	if g[0] != f[0]: return true
	return clear(x, f[0], minf(f[1] + 2.0, g[1]) if l.east else g[1], g[1] if l.east else maxf(f[1] - 2.0, g[1]))

## Abfahrt an einem Zwischenhalt mit Weichenstrasse
func _go(x: Dictionary) -> bool:
	var name: String = L(x).sts[x.k - 1].name if x.k > 0 else ""
	match x.leg:
		"u16e":
			if name == "Giebel": return clear(x, "N", 1790.0, 2450.0) and clear(x, "S", 1450.0, 2090.0)
		"u13w":
			if name == "Feuerbach Pfostenwäldle": return clear(x, "S", 5330.0, 5880.0) and clear(x, "W", 5600.0, 5860.0)
		"u13e":
			if name == "Wendegleis": return clear(x, "S", 5250.0, 5880.0)
		"u16w":
			if name == "Salamanderweg": return clear(x, "G", 1700.0, 1920.0)
	if name == F and L(x).east: return go_tail(x)
	if name == G and L(x).east: return go_gerlingen(x)
	return true

# ---------------------------------------------------------------- Fahren
func _limit(x: Dictionary) -> float:
	var l := L(x)
	var r := 14.5
	var c := loc(l, x.s)
	if c[0] in ["D", "G", "W"] or loc(l, x.s - length(x))[0] == "D": r = 7.5
	if not l.limits.is_empty(): r = minf(r, _last_limit(l, x.s)[1] / 3.6)
	for q in l.limits:
		if q[0] > x.s and q[0] - x.s < 160.0: r = minf(r, sqrt((q[1] / 3.6) ** 2 + 1.6 * maxf(0.0, q[0] - x.s - 4.0)))
	for q in l.tk:      # rechtzeitig vor Weichen und Nebengleisen bremsen
		if q[0] in ["D", "G", "W"] and q[1] > x.s and q[1] - x.s < 160.0: r = minf(r, sqrt(7.5 * 7.5 + 1.6 * (q[1] - x.s)))
	return r

func _last_limit(l: Dictionary, s: float) -> Array:
	var r: Array = l.limits[0]
	for q in l.limits:
		if q[0] <= s: r = q
	return r

## Freie Laenge bis zum naechsten Zug auf demselben Gleis
func gap(x: Dictionary) -> float:
	var f := front(x)
	var d := 1.0 if L(x).east else -1.0
	var best := 1e9
	for o in trains:
		if o == x or o.st == "gone": continue
		for q in [front(o), tail(o)]:
			if q[0] == f[0]:
				var g: float = (q[1] - f[1]) * d
				if g > 0.0: best = minf(best, g)
	return best

func step(dt: float) -> void:
	t += dt
	for x in trains:
		if x.player:
			x.el += dt
			_release(x)
			continue
		match x.st:
			"gone": _gone(x, dt)
			"dwell": _dwell(x, dt)
			"turn":
				x.t -= dt
				if x.t <= 0.0:
					flip(x, "W1")
					x.st = "back"
			"back":
				if go_back(x): x.st = "run"
			"run": _run(x, dt)
		_release(x)

func _run(x: Dictionary, dt: float) -> void:
	var l := L(x)
	var stop := 1e9
	if x.k < l.sts.size(): stop = l.sts[x.k].stop - x.s
	elif l.name in ["E1", "E2"]: stop = l.turn + 16.0 + length(x) - x.s      # Wendeanlage
	var hold := 1e9
	if l.name in ["W1", "W2"] and plat[1] != x.id and plat[2] != x.id:      # Einfahrsignal Gerlingen
		var e: float = s_of(l, "N", 288.0) - x.s
		if e < 170.0 and e > -3.0:
			var w := enter_gerlingen(x)
			if w == "": hold = e
			else: x.leg = w; l = L(x); stop = l.sts[x.k].stop - x.s
	hold = minf(hold, gap(x) - 14.0)
	var vm := minf(_limit(x), sqrt(1.5 * maxf(0.0, minf(stop, hold) - 0.02)))
	x.v = move_toward(x.v, vm, dt * (1.0 if vm > x.v else 2.6))
	x.s += x.v * dt
	if stop - x.v * dt < 0.15 and stop < 1e8:
		x.v = 0.0
		if x.k < l.sts.size():
			x.s = l.sts[x.k].stop
			x.side = l.sts[x.k].side
			x.k += 1
			x.st = "dwell"
			x.el = 0.0
			x.ph = 0
		else:
			x.st = "turn"
			x.t = 14.0
	elif x.s >= l.len - 3.0:      # Netzgrenze: U16 und U13 fahren weiter in die Stadt
		x.st = "gone"
		x.t = randf_range(70.0, 200.0)

func _gone(x: Dictionary, dt: float) -> void:
	x.t -= dt
	if x.t > 0.0: return
	x.t = 5.0
	if not clear(x, "N", 8530.0, 9100.0) or lock.FEU != null: return
	x.leg = x.leg.left(3) + "w"
	x.s = 45.0
	x.v = 7.0
	x.st = "run"
	x.dest = _dest(x)
	take("FEU", x)
	_next(x)
	flipped.emit(x)

func _dwell(x: Dictionary, dt: float) -> void:
	x.el += dt
	var l := L(x)
	var name: String = l.sts[x.k - 1].name
	var close := 17.0
	var end_f: bool = name == F and x.leg in ["E1", "E2"]
	if end_f:
		close = T_CLOSE
		if x.ph == 0 and x.el > 5.0: x.ph = 1; x.dest = "Nicht einsteigen"
		if x.ph == 1 and x.el > T_ANN: x.ph = 2; pa.emit("abstellung", x)
		if x.ph == 2 and x.el > T_MEL: x.ph = 3; pa.emit("melodie", x)
	elif name == G or name == "Giebel" and x.leg.begins_with("u16") or name == "Wendegleis":
		close = 75.0 if name == G else 60.0
		if x.ph == 0 and x.el > 12.0 and not l.east:      # Fahrtrichtung und Anzeige wechseln
			x.ph = 1
			flip(x, "E%d" % (3 - x.leg.right(1).to_int()) if name == G else x.leg.left(3) + "e")
			l = L(x)
	x.door = move_toward(x.door, 1.0 if x.el < close and x.side != "" else 0.0, dt / 1.5)
	if x.el > close + 2.0 and x.door <= 0.0 and gap(x) > 60.0 and _go(x): x.st = "run"

## Fuehrerstandswechsel: das bisherige Zugende wird Zugspitze
func flip(x: Dictionary, leg: String) -> void:
	var q := tail(x)
	x.leg = leg
	var l := L(x)
	x.s = s_of(l, q[0], q[1])
	x.cars.reverse()
	x.dest = _dest(x)
	x.v = 0.0
	_next(x)
	if x.st == "dwell":
		x.k = 1
		x.side = l.sts[0].side
	flipped.emit(x)

# ---------------------------------------------------------------- Aufstellung
## Startaufstellung im laufenden Betrieb; near: Sued-km, um den dichter gefahren wird (Rundgang), sonst < 0
func setup(near := -1.0) -> void:
	var L_ := func(leg: String, km: float) -> float: return s_of(legs[leg], "S" if leg.begins_with("E") else "N", km)
	if near < 0.0:
		for q in [["E1", 3560.0], ["E1", 6750.0], ["W1", 7550.0], ["W1", 4650.0], ["W1", 1700.0]]: add("U6", q[0], L_.call(q[0], q[1]))
	else:
		var n := 0
		for d in [330.0, 1500.0, 2900.0, 4500.0]:
			for leg in ["E1", "W1"]:
				var km: float = near - d if leg == "E1" else near + d + 260.0
				if km < 700.0 or km > 8450.0: km = fposmod(km * 1.37 + n * 1900.0, 7000.0) + 900.0
				if _free(leg, km): add("U6", leg, L_.call(leg, km))
				n += 1
		if near < 1000.0:      # in Gerlingen steht schon ein Zug bereit
			var g := add("U6", "E1", 45.0)
			g.k = 1
			g.st = "dwell"
			g.el = 45.0
			g.door = 1.0
			g.side = legs.E1.sts[0].side
			plat[2] = g.id
	for c in [["U16", "u16e", 41.0], ["U13", "u13e", 45.0]]:
		var x := add(c[0], c[1], c[2])
		x.k = 1
		x.st = "dwell"
		x.el = 25.0
		x.side = legs[c[1]].sts[0].side
	for c in [["U16", "u16e", 95.0], ["U13", "u13e", 20.0]]:
		var y := add(c[0], c[1], 45.0)
		y.st = "gone"
		y.t = c[2]

func _free(leg: String, km: float) -> bool:
	for x in trains:
		if absf(front(x)[1] - km) < 260.0 and L(x).east == legs[leg].east: return false
	return true

## Rundgang: naht laengere Zeit kein Zug, einen weit entfernten U6-Zug heranholen
func fill(km: float) -> void:
	for leg in ["E1", "W1"]:
		var d := 1.0 if leg == "E1" else -1.0
		var at := km - d * 900.0
		if at < 750.0 or at > 8400.0: continue
		var near := false; var far: Dictionary = {}; var fd := 1800.0
		for x in trains:
			if x.st == "gone" or x.player: continue
			var g: float = (km - front(x)[1]) * d
			if L(x).east == (leg == "E1") and g > -60.0 and g < 1700.0: near = true
			if x.line == "U6" and x.st == "run" and absf(front(x)[1] - km) > fd and front(x)[1] > 700.0 and front(x)[1] < 8450.0: fd = absf(front(x)[1] - km); far = x
		if near or far.is_empty() or not _free(leg, at): continue
		if L(far).east != (leg == "E1"): far.cars.reverse()
		far.leg = leg
		far.s = s_of(legs[leg], "S" if leg == "E1" else "N", at)
		far.v = 11.0
		far.dest = _dest(far)
		_next(far)
		flipped.emit(far)

# ---------------------------------------------------------------- Zugzielanzeiger
func board_text(name: String, east: bool, tr := 0) -> String:
	var best: Dictionary = {}; var bd := 1e9
	for x in trains:
		if x.st == "gone": continue
		if tr > 0:       # Gerlingen: Gleis 1/2
			if plat[tr] == x.id and (x.st == "dwell" or x.player): best = x; bd = 0.0
			continue
		var l := L(x)
		if l.east != east: continue
		for i in l.sts.size():
			if l.sts[i].name == name:
				var d: float = l.sts[i].stop - x.s
				if d > -12.0 and d < bd: bd = d; best = x
	if best.is_empty(): return "U6  " + ("Feuerbach Bf" if east or name == G else "Gerlingen")
	if best.dest == "Nicht einsteigen": return "Nicht einsteigen!" if int(t / 2.5) % 2 else "Fahrtende"
	if tr > 0 and not L(best).east: return "Endstation"
	return best.dest.replace(" ", "  ") if best.dest.count(" ") == 1 else best.dest.left(best.dest.find(" ")) + "  " + best.dest.substr(best.dest.find(" ") + 1)
