class_name Sim extends RefCounted
## Fahrdynamik, Tueren, Signale, Fahrplan und Bewertung - ohne jede Grafik,
## damit der automatische Test die ganze Strecke im Zeitraffer fahren kann.

signal event(kind: String, data: Variant)

# Fahrzeugdaten DT 8.4. Leistung/Abmessungen: veroeffentlichte Werte der Baureihe DT 8;
# Masse und Beschleunigungen sind fahrdynamisch plausible Annahmen.
const POWER := 4.0 * 222000.0     # W je Einheit
const MASS_EMPTY := 56000.0       # kg je Einheit
const CAR_LEN := 18.4
const CAR_PITCH := 19.2
const V_MAX := 80.0 / 3.6
const A_MAX := 1.15
const B_SERVICE := 1.25
const B_EMERGENCY := 2.6
const JERK := 1.3
const PASS_KG := 75.0

const KEYS := {"Gerlingen": "gerlingen", "Gerlingen Siedlung": "siedlung", "Breitwiesen": "breitwiesen", "Giebel": "giebel",
	"Salamanderweg": "salamanderweg", "Bergheimer Hof": "bergheimer_hof", "Wolfbusch": "wolfbusch", "Rastatter Straße": "rastatter",
	"Weilimdorf Löwen-Markt": "loewenmarkt", "Landauer Straße": "landauer", "Feuerbach Pfostenwäldle": "pfostenwaeldle", "Sportpark Feuerbach": "sportpark",
	"Föhrich": "foehrich", "Wilhelm-Geiger-Platz": "wgp", "Feuerbach Bahnhof": "feuerbach_bf"}

var path: TrackPath
var stations: Array
var signals: Array
var limits: Array
var tunnels: Array
var units := 1
var east := true

var s := 0.0
var v := 0.0
var a := 0.0
var handle := 0.0                 # -1 Vollbremsung .. +1 volle Fahrt
var emergency := false
var forced := false               # Zwangsbremsung nach Signalueberfahrt
var door := {"l": 0.0, "r": 0.0}
var door_cmd := {"l": false, "r": false}
var closing := 0.0                # Warnton vor dem Schliessen
var time := 0.0                   # Betriebszeit in s ab Mitternacht
var idx := 0                      # naechste/aktuelle Haltestelle
var served := false               # Fahrgastwechsel an idx erfolgt
var at_station := true
var dwell := 0.0
var pax := 0
var pax_total := 0
var exchange := 0.0               # Restzeit Fahrgastwechsel
var finished := false
var score := 1000
var log: Array = []
var stats := {"stops": 0, "dev": 0.0, "speeding": 0.0, "late": 0.0, "harsh": 0}
var leg := ""                     # Fahrweg aus route.legs, "" = Stammstrecke
var turns := false                # am Linienende wenden statt Fahrtende
var n_real := 0                   # Zahl der Haltestellen ohne Wendeanlage
var gate := Callable()            # Fahrstrassenfreigabe: gate.call(signal) -> bool
var ann_t := 0.0                  # Restzeit der Durchsage vor dem Tuerschluss
var _ann_max := 0.0
var _beep := true
var _ended := false
var _turn_t := 0.0
var _over_t := 0.0
var _said := 0
var _closed_for := 0.0
var _harsh_cd := 0.0
var _rng := RandomNumberGenerator.new()

func setup(route: Dictionary, p_east: bool, p_units: int, start_time: float, p_leg := "") -> void:
	leg = p_leg
	east = p_east
	units = p_units
	var d: Dictionary = route["east" if east else "west"] if leg == "" else route.legs[leg]
	path = TrackPath.new(d)
	stations = d.stations.duplicate(true)
	signals = d.signals.duplicate(true)
	limits = d.limits
	tunnels = d.tunnel
	time = start_time
	_rng.randomize()
	for g in signals:
		g.go = false
		g.passed = false
		g.timer = -1.0
		g.cross = g.b > 0.0
	for st in stations:
		st.wait = _rng.randi_range(5, 24)
	stations[-1].wait = 0
	n_real = stations.size()
	if turns and east:
		var e: float = d.turn + 16.0 + length()
		stations.append({"name": "Wendeanlage", "a": e - 14.0, "b": e + 14.0, "stop": e, "side": "r", "wait": 0, "far": 0.0, "roof": true, "turn": true})
	s = stations[0].stop
	for g in signals: g.passed = g.s < s
	_timetable()

func length() -> float:
	return units * 2 * CAR_PITCH - (CAR_PITCH - CAR_LEN)

func limit_at(u: float) -> float:
	var r: float = limits[0][1]
	for l in limits:
		if l[0] > u: break
		r = l[1]
	return r

## Zulaessige Geschwindigkeit: gilt, bis das Zugende den Abschnitt verlassen hat
func limit_now() -> float:
	var r := limit_at(s)
	var tail := s - length()
	for i in limits.size():
		var e: float = limits[i + 1][0] if i + 1 < limits.size() else 1e9
		if e > tail and limits[i][0] <= s: r = minf(r, limits[i][1])
	return r

func in_tunnel(u: float) -> bool:
	for t in tunnels:
		if u >= t[0] and u <= t[1]: return true
	return false

func _timetable() -> void:
	# Fahrzeitrechnung: Vorwaerts-/Rueckwaertsrechnung ueber das Geschwindigkeitsband
	var ds := 5.0
	var t := time + 30.0
	stations[0].arr = time
	stations[0].dep = t
	for k in range(1, stations.size()):
		var a0: float = stations[k - 1].stop
		var a1: float = stations[k].stop
		var n := int((a1 - a0) / ds) + 1
		var vv := PackedFloat32Array()
		vv.resize(n + 1)
		for i in n + 1: vv[i] = limit_at(a0 + i * ds) / 3.6 * 0.92
		vv[0] = 0.0
		vv[n] = 0.0
		for i in range(1, n + 1): vv[i] = minf(vv[i], sqrt(vv[i - 1] ** 2 + 2.0 * 0.8 * ds))
		for i in range(n - 1, -1, -1): vv[i] = minf(vv[i], sqrt(vv[i + 1] ** 2 + 2.0 * 0.8 * ds))
		for i in n: t += ds / maxf((vv[i] + vv[i + 1]) / 2.0, 0.5)
		t += 8.0
		stations[k].arr = t
		t += 24.0
		stations[k].dep = t

func shift(dt: float) -> void:
	for i in n_real:
		stations[i].arr += dt
		stations[i].dep += dt

func points(n: int, why: String) -> void:
	score = maxi(0, score + n)
	log.append([time, n, why])
	event.emit("points", [n, why])

# ---------------------------------------------------------------- Bedienung
func doors_closed() -> bool:
	return door.l < 0.01 and door.r < 0.01 and not door_cmd.l and not door_cmd.r and closing <= 0.0

func at_end() -> bool: return idx == n_real - 1

func platform_ok() -> bool:
	if v > 0.05: return false
	var st: Dictionary = stations[idx]
	if st.has("turn"): return false
	return s <= st.b + 1.0 and s - length() >= st.a - 3.0

func toggle_door(side: String) -> void:
	if door_cmd[side]:
		if closing <= 0.0:
			if turns and east and at_end() and ann_t > 0.0:
				event.emit("msg", "Durchsage läuft noch")
				return
			if turns and east and at_end():      # Feuerbach: erst die Abfahrtsmelodie, dann der Warnton
				closing = 9.2
				_beep = false
				event.emit("melody", null)
			else:
				closing = 2.2
				event.emit("closing", side)
		return
	if closing > 0.0: return
	if v > 0.05:
		event.emit("msg", "Türfreigabe nur im Stillstand möglich")
		return
	if not platform_ok():
		event.emit("msg", "Zug steht nicht vollständig am Bahnsteig")
		return
	if stations[idx].side != side:
		points(-20, "Türfreigabe auf der falschen Seite")
		event.emit("msg", "Falsche Seite – kein Bahnsteig!")
		return
	door_cmd[side] = true
	event.emit("opening", side)
	if not served: _serve()

## Tueren auf der Bahnsteigseite auf bzw. offene Tueren zu
func toggle_platform_door() -> void:
	if door_cmd.l: toggle_door("l")
	elif door_cmd.r: toggle_door("r")
	else: toggle_door(stations[idx].side)

func set_emergency() -> void:
	if not emergency and not finished:
		emergency = true
		event.emit("emergency", null)

func _serve() -> void:
	served = true
	var st: Dictionary = stations[idx]
	if idx > 0:
		var dev: float = absf(s - st.stop)
		stats.stops += 1
		stats.dev += dev
		var p := 30 if dev < 0.5 else 20 if dev < 1.5 else 10 if dev < 4.0 else 0
		points(p, "Halt %s: %.1f m Abweichung" % [st.name, dev])
		var late: float = time - st.arr
		stats.late = late
		if absf(late) < 40.0: points(15, "Pünktlich")
		elif late > 120.0: points(-15, "Verspätung %d min" % int(late / 60.0))
	var last := at_end()
	var out := pax if last else int(pax * _rng.randf_range(0.05, 0.25)) if idx > 0 else 0
	var inn: int = st.wait
	pax += inn - out
	pax_total += inn
	exchange = 7.0 + (inn + out) * 0.35 / units
	event.emit("exchange", [inn, out])

# ---------------------------------------------------------------- Zeitschritt
func step(dt: float) -> void:
	time += dt
	_doors(dt)
	_signals(dt)
	_drive(dt)
	_stations(dt)
	_rate(dt)

func _doors(dt: float) -> void:
	if closing > 0.0:
		closing -= dt
		if not _beep and closing <= 2.2:
			_beep = true
			event.emit("closing", "")
		if closing <= 0.0:
			door_cmd.l = false
			door_cmd.r = false
			event.emit("door_move", null)
	for k in ["l", "r"]:
		door[k] = move_toward(door[k], 1.0 if door_cmd[k] else 0.0, dt / 1.5)
	_closed_for = _closed_for + dt if doors_closed() else 0.0
	if door.l + door.r > 0.9: exchange = maxf(0.0, exchange - dt)

func _signals(dt: float) -> void:
	for g in signals:
		if g.passed:
			if g.go and s - length() > maxf(g.s, g.b) + 3.0:
				g.go = false
				event.emit("signal", g)
			continue
		var d: float = g.s - s
		if not g.go and d < 320.0:
			# Ausfahrsignale erst nach abgeschlossenem Fahrgastwechsel
			var ready: bool = (served and _closed_for > 0.5 and d < 120.0) if g.exit else d < 260.0
			if ready:
				if g.timer < 0.0: g.timer = _rng.randf_range(1.0, 3.0) if g.exit else _rng.randf_range(0.5, 9.0)
				g.timer -= dt
				if g.timer <= 0.0 and (not gate.is_valid() or gate.call(g)):
					g.go = true
					event.emit("signal", g)
		if d < -0.5:
			g.passed = true
			if not g.go:
				points(-100, "Haltsignal überfahren")
				forced = true
				set_emergency()
				event.emit("msg", "ZWANGSBREMSUNG – Haltsignal überfahren")
				g.go = true

func next_signal() -> Dictionary:
	for g in signals:
		if not g.passed: return g
	return {}

func _drive(dt: float) -> void:
	var h := handle
	if not doors_closed() and h > 0.0: h = 0.0
	var m := MASS_EMPTY * units + pax * PASS_KG
	var want := 0.0
	if emergency: want = -B_EMERGENCY
	elif h > 0.0: want = minf(h * A_MAX, POWER * units * h / (m * maxf(v, 1.0))) if v < V_MAX else 0.0
	else: want = h * B_SERVICE
	# Ruck: Kommandobeschleunigung folgt begrenzt
	cmd = move_toward(cmd, want, dt * (JERK * (4.0 if emergency else 1.0)))
	var res := 0.018 + 0.00016 * v * v
	var g := 9.81 * path.grade(s - length() / 2.0)
	var hold := v < 0.02 and (h <= 0.0 or not doors_closed())
	if hold:
		v = 0.0
		a = 0.0
		if emergency and handle <= 0.0:
			emergency = false
			forced = false
			event.emit("released", null)
	else:
		var acc := cmd - g - (res if v > 0.0 else 0.0)
		var nv := v + acc * dt
		if nv <= 0.0:
			nv = 0.0
		a = (nv - v) / dt
		s += (v + nv) / 2.0 * dt
		v = nv
	if s > path.length - 6.0:
		s = path.length - 6.0
		v = 0.0

var cmd := 0.0

func _stations(dt: float) -> void:
	var st: Dictionary = stations[idx]
	var last := at_end()
	at_station = platform_ok()
	ann_t = maxf(0.0, ann_t - dt)
	_ann_max -= dt
	if at_station: dwell += dt
	if last and served and exchange <= 0.0 and not finished:
		if not turns:
			if doors_closed():
				finished = true
				event.emit("finished", null)
		elif not _ended:
			_ended = true
			event.emit("leg_end", null)
			if east:
				ann_t = 7.0
				_ann_max = 60.0
				event.emit("abstellung", null)
			else: event.emit("turn", null)      # Gerlingen: am Bahnsteig wenden, Tueren bleiben offen
	if st.has("turn") and v < 0.05 and absf(s - st.stop) < 12.0 and _turn_t < 3.0:
		_turn_t += dt
		if _turn_t >= 3.0: event.emit("turn", null)
	# Abfahrt bzw. Durchfahrt
	if s > st.b + 12.0 and idx < stations.size() - 1:
		if not served:
			points(-60, "Haltestelle %s ausgelassen" % st.name)
			event.emit("msg", "Haltestelle %s ausgelassen!" % st.name)
		else:
			var early: float = st.dep - time
			if early > 20.0: points(-10, "%d s zu früh abgefahren" % int(early))
		idx += 1
		served = false
		dwell = 0.0
		st = stations[idx]
	elif last and not turns and s > st.b + 12.0 and not finished:
		points(-60, "Endhalt überfahren")
		finished = true
		event.emit("finished", null)
	# Eine Ansage je Halt, wie bei der SSB waehrend der Annaeherung
	if idx > _said and idx > 0 and idx < n_real and not served and s > stations[idx - 1].b + 35.0 and st.stop - s < (640.0 if ENGLISH.has(announcement(idx)) else 340.0):
		_said = idx
		event.emit("announce", announcement(idx))

## Ansagen, auf die eine englische folgt (dauern laenger, beginnen daher frueher)
const ENGLISH := {"ans_end_feuerbach_bf": "en_end_feuerbach_bf", "ans_feuerbach_bf": "en_feuerbach_bf"}

func announcement(i: int) -> String:
	return ("ans_end_" if i == n_real - 1 else "ans_") + KEYS[stations[i].name]

func _rate(dt: float) -> void:
	var over := v * 3.6 - limit_now()
	if over > 3.0:
		_over_t += dt
		stats.speeding += dt
		if _over_t > 2.5:
			_over_t = 0.0
			points(-5, "Zu schnell: +%d km/h" % int(over))
	else: _over_t = maxf(0.0, _over_t - dt)
	_harsh_cd -= dt
	if emergency and v > 1.0 and _harsh_cd <= 0.0 and not forced:
		_harsh_cd = 20.0
		stats.harsh += 1
		points(-15, "Gefahrenbremsung")

# ---------------------------------------------------------------- Autopilot
func autopilot(_dt: float) -> void:
	if finished: return
	var st: Dictionary = stations[idx]
	if v < 0.05 and platform_ok() and not served and absf(s - st.stop) < 4.0:
		handle = -1.0
		toggle_door(st.side)
		return
	if not doors_closed():
		handle = -1.0
		var last := at_end()
		if door_cmd[st.side] and closing <= 0.0 and exchange <= 0.0 and ann_t <= 0.0 and (last or time >= st.dep - 5.0): toggle_door(st.side)
		return
	var target := limit_now() / 3.6 - 0.6
	var b := 0.75
	for l in limits:
		if l[0] > s and l[0] < s + 400.0: target = minf(target, sqrt((l[1] / 3.6 - 0.6) ** 2 + 2.0 * b * maxf(0.0, l[0] - s - 5.0)))
	var stop := 1e9
	if not served: stop = st.stop - s
	var g := next_signal()
	if served and v < 0.05 and not g.is_empty() and not g.go and g.s - s < 15.0:
		handle = -1.0       # am Bahnsteig auf das Ausfahrsignal warten
		return
	if not g.is_empty() and not g.go: stop = minf(stop, g.s - s - 3.0)
	if stop < 1e8: target = minf(target, sqrt(2.0 * b * maxf(0.0, stop - 0.15)) if stop > 0.0 else 0.0)
	if stop < 0.25 and v < 0.6: handle = -1.0
	else:
		var need := (target - v) * 1.2
		if stop < 500.0 and target < v + 0.8 and v > 0.0 and target < limit_now() / 3.6 - 1.0: need -= v * v / (2.0 * maxf(stop, 0.3)) / B_SERVICE * 0.9
		need += 9.81 * path.grade(s) * 0.8
		handle = clampf(need, -1.0, 1.0)
		if v < 0.3 and stop > 0.4: handle = maxf(handle, 0.25)

## Einfahrt Gerlingen: Fahrweg wechseln, der Weg bis zur Weiche ist derselbe
func reroute(route: Dictionary, p_leg: String) -> void:
	leg = p_leg
	var d: Dictionary = route.legs[leg]
	path = TrackPath.new(d)
	limits = d.limits
	tunnels = d.tunnel
	for k in ["a", "b", "stop", "side"]: stations[n_real - 1][k] = d.stations[-1][k]

## Solange noch gesprochen wird, Tuerschluss am Endhalt zurueckhalten (hoechstens 60 s)
func hold_doors() -> void:
	if _ann_max > 0.0 and ann_t > 0.0: ann_t = maxf(ann_t, 0.6)
