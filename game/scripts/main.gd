extends Node3D
## U6 Stadtbahnsimulator: Hauptmenue, Spielablauf, Eingabe, Kameras.

var route: Dictionary
var sim: Sim
var world: World
var sound: Sound
var hud: Hud
var layer: CanvasLayer
var menu: MainMenu
var game: Node3D
var cam: Camera3D
var consist: Array[DT8Car] = []     # eigener Zug, Wagen 0 vorn
var auto := false
var paused := false
var lights := true
var cam_mode := 0
var look := Vector2.ZERO
var fov := 62.0
var orbit := 22.0
var running := false
var opt := {"dir": 0, "units": 1, "tod": 0, "weather": 0, "vol": 0.8, "vol_voice": 1.0, "vol_train": 0.8, "vol_env": 0.7, "gfx": 0, "help": true, "fps": 1, "side": 0}
var args := {}
var out_n := 0
var walk: Walk
var traffic: Traffic
var me := {}              # eigener Zug im Zugbetrieb
var legs_done := 0
var _zt := 0.0
var _ta := 0.0           # seit dem letzten Schritt des Zugbetriebs vergangene Zeit
var _refill := 0.0
var _shake := 0.0

const TOD := ["tag", "abend", "nacht"]
const WEATHER := ["klar", "regen", "nebel"]
const START := [14 * 3600 + 180.0, 20 * 3600 + 1080.0, 22 * 3600 + 780.0]
const CFG := "user://einstellungen.cfg"

func _ready() -> void:
	route = JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json"))
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("version"):
		print("U6 Stadtbahnsimulator ", ProjectSettings.get_setting("application/config/version"))
		get_tree().quit()
		return
	if args.has("selftest"):
		get_tree().quit(SelfTest.run(route))
		return
	Touch.setup(get_window(), args)
	if Touch.on: opt.gfx = 1
	_load_cfg()
	layer = CanvasLayer.new()
	add_child(layer)
	_volume()
	if args.has("shot"): _shots()
	elif args.has("auto"):       # Demofahrt: --auto [--dir=0|1] [--exit]
		opt.dir = int(args.get("dir", str(opt.dir)))
		start()
	else: _menu()

func _load_cfg() -> void:
	var c := ConfigFile.new()
	c.load(CFG)
	for k in opt:       # nur Werte des erwarteten Typs uebernehmen
		var v: Variant = c.get_value("spiel", k, opt[k])
		if typeof(v) == typeof(opt[k]): opt[k] = clampf(v, 0.0, 1.0) if v is float else clampi(v, 0, 2) if v is int else v
	opt.dir = mini(opt.dir, 1)
	opt.units = mini(opt.units, 1)
	Keys.load_cfg(c)

func _save_cfg() -> void:
	var c := ConfigFile.new()
	for k in opt: c.set_value("spiel", k, opt[k])
	Keys.save_cfg(c)
	c.save(CFG)

func _volume() -> void:
	Sound.volumes(opt)

# ---------------------------------------------------------------- Menue
func _menu(result := []) -> void:
	if menu: menu.queue_free()
	menu = MenuTouch.new() if Touch.on else MainMenu.new()
	if Touch.on:       # im Menue nur zeichnen, wenn sich etwas aendert
		Engine.max_fps = 60
		OS.low_processor_usage_mode = true
	menu.route = route
	menu.opt = opt
	menu.result = result
	layer.add_child(menu)
	menu.start.connect(_start_clicked)
	menu.view.connect(_start_clicked)
	menu.changed.connect(func() -> void:
		_volume()
		_save_cfg())

var _loading := false
## Laden in Schritten, dazwischen ein Bild fuer den Ladebalken
func _start_clicked(at := -1) -> void:
	if _loading: return
	_loading = true
	_save_cfg()
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.z_index = 100
	layer.add_child(bg)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	c.add_child(v)
	UI.text(v, "Strecke wird geladen …" if at < 0 else "Haltestelle wird geladen …", 32, Color.WHITE, 700)
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(420, 12)
	pb.add_theme_stylebox_override("background", UI.box(Color("2a2432"), 6, 0))
	pb.add_theme_stylebox_override("fill", UI.box(UI.LIGHT, 6, 0))
	v.add_child(pb)
	await get_tree().process_frame
	await get_tree().process_frame
	var todo := _steps(at)
	pb.max_value = todo.size()
	for t in todo:
		t.call()
		pb.value += 1
		await get_tree().process_frame
	await _warm()
	bg.queue_free()
	_loading = false

## Hinter dem Ladebild einmal durch typische Ansichten schauen: Shader, Texturen und Schriften liegen
## danach bereit, und die Fahrt stockt nicht, wenn es zum ersten Mal aus dem Tunnel geht
func _warm() -> void:
	for k in 2: await get_tree().process_frame
	if not running or DisplayServer.get_name() == "headless": return
	running = false
	var s0 := sim.s
	var u := {}
	for q in sim.stations: u[q.name] = q.stop
	for v in [["Gerlingen Siedlung", 330.0, 0], ["Gerlingen Siedlung", 330.0, 1], ["Gerlingen Siedlung", 40.0, 2], ["Weilimdorf Löwen-Markt", 45.0, 0], ["Wilhelm-Geiger-Platz", 50.0, 0]]:
		var at := maxf(u[v[0]] - v[1], 1.0)
		var tn := sim.in_tunnel(at - 3.0)
		world.tun = 1.0 if tn else 0.0
		if walk:
			world.update(0.0, sim.path.pos(at), tn)
			cam.global_position = sim.path.pos(at) + Vector3.UP * 3.0
			cam.look_at(sim.path.pos(at + 60.0) + Vector3.UP * 2.0)
		else:
			sim.s = at
			cam_mode = v[2]
			refresh(0.0)
			_show_trains(0.0)
		for k in 2: await get_tree().process_frame
	sim.s = s0
	cam_mode = 0
	world.tun = 1.0 if sim.in_tunnel((walk.u if walk else s0) - 3.0) else 0.0
	if not walk: refresh(0.0)
	running = true

# ---------------------------------------------------------------- Spielstart
func start(view := -1) -> void:
	for t in _steps(view): t.call()

func _steps(view: int) -> Array[Callable]:
	var r: Array[Callable] = [_prepare.bind(view)]
	var east: bool = opt.dir == 0 or view >= 0
	sim = _new_sim(east, "E1" if east else "W1", START[opt.tod])
	world = World.new()
	world.detail = [1.0, 0.6, 0.4][opt.gfx]
	if Touch.on or opt.gfx == 2: world.far = [2600.0, 1500.0, 850.0][opt.gfx]
	r.append_array(world.steps(route, sim, TOD[opt.tod], WEATHER[opt.weather]))
	r.append(_equip.bind(view))
	r.append(_traffic.bind(view))
	r.append(_go.bind(view))
	return r

func _prepare(_view: int) -> void:
	OS.low_processor_usage_mode = false
	if menu:
		menu.queue_free()
		menu = null
	game = Node3D.new()
	add_child(game)
	legs_done = 0
	game.add_child(world)
	_quality(0)

func _equip(view: int) -> void:
	sound = Sound.new()
	sound.night = opt.tod == 2
	game.add_child(sound)
	consist = []
	if view < 0: consist = _train(sim.units, _dest(), 3007, true)

func _go(view: int) -> void:
	cam = Camera3D.new()
	cam.near = 0.06
	cam.current = true
	game.add_child(cam)
	_quality(0)
	hud = HudTouch.new() if Touch.on else Hud.new()
	hud.sim = sim
	hud.show_help = opt.help and not (Touch.on and args.has("auto"))       # am Handy haelt die Anleitung die Uhr an
	layer.add_child(hud)
	hud.help_toggled.connect(_toggle_help)
	if hud is HudTouch: _touch_hud(hud)
	sound.speaking.connect(func(k: String) -> void:
		if hud: hud.subtitle = k)
	auto = args.has("auto")
	lights = true
	paused = false
	_fix = -1.0
	_hold = 0.0
	running = true
	cam_mode = 0
	look = Vector2.ZERO
	if view >= 0: _enter_view(view)
	else:
		_sync_me()
		refresh(0.0)
		_show_trains(0.0)

func _dest() -> String: return "U6 Feuerbach Bf" if sim.east else "U6 Gerlingen"

func _new_sim(east: bool, leg: String, time: float) -> Sim:
	var r := Sim.new()
	r.turns = true
	r.setup(route, east, opt.units + 1, time, leg)
	r.gate = _gate
	r.event.connect(_on_event)
	return r

## Zugbetrieb aufstellen; view = Haltestelle des Rundgangs oder -1
func _traffic(view: int) -> void:
	traffic = Traffic.new(route)
	me = {}
	if view < 0:
		me = traffic.add("U6", sim.leg, sim.s, sim.units, true)
		if sim.east: traffic.plat[2] = me.id
	traffic.setup(-1.0 if view < 0 else traffic.loc(traffic.legs.E1, sim.stations[view].stop)[1])
	traffic.pa.connect(func(k: String, x: Dictionary) -> void:
		if cam: sound.far(k, cam.global_position.distance_to(traffic.L(x).path.pos(x.s - 19.0))))
	for x in traffic.trains:
		if not x.player: x.cars = _train(1, x.dest, 3021 + x.id * 14, false)
		x.shown = x.dest

## Fahrstrasse fuer das Signal g frei?
func _gate(g: Dictionary) -> bool:
	if me.is_empty(): return true
	match g.get("kind", ""):
		"gerlingen": return traffic.go_gerlingen(me)
		"abstellung": return traffic.go_tail(me)
		"wende": return traffic.go_back(me)
		"einfahrt":
			var w := traffic.enter_gerlingen(me)
			if w == "": return false
			if w != sim.leg:
				sim.reroute(route, w)
				me.leg = w
				world.set_sim(sim)
				for q in sim.signals: world.signal_changed(q)
			hud.say("Einfahrt Gerlingen Gleis %s" % w.right(1))
			return true
	return traffic.block_free(me) if g.exit else true

## Fuehrerstandswechsel: in Gerlingen am Bahnsteig, hinter Feuerbach in der Wendeanlage
func _turn() -> void:
	var old := sim
	var tl := traffic.tail(me)
	var east := not old.east
	var leg := "W1" if not east else "E2" if tl[0] == "N" else "E1"
	consist.reverse()
	sim = _new_sim(east, leg, old.time)
	sim.s = traffic.s_of(traffic.legs[leg], tl[0], tl[1])
	sim.score = old.score
	sim.stats = old.stats
	sim.pax_total = old.pax_total
	for g in sim.signals: g.passed = g.s < sim.s
	me.leg = leg
	me.s = sim.s
	world.set_sim(sim)
	hud.sim = sim
	if east:       # Tueren bleiben offen, neue Fahrgaeste steigen ein
		var sd: String = sim.stations[0].side
		sim.door[sd] = old.door[old.stations[old.idx].side]
		sim.door_cmd[sd] = true
		sim.shift(20.0)
		sim._serve()
	else:
		sim.shift(80.0)
		hud.say("Führerstand gewechselt – Fahrtrichtung Gerlingen")
	for c in consist: c.set_dest(_dest())
	look = Vector2.ZERO
	_fix = -1.0

## Rundgang als Fahrgast an Haltestelle i
func start_view(i: int) -> void: start(i)

func _enter_view(i: int) -> void:
	hud.visible = false
	hud.show_help = false
	auto = true
	walk = WalkTouch.new() if Touch.on else Walk.new()
	walk.world = world
	walk.path = sim.path
	layer.add_child(walk)
	walk.leave.connect(func() -> void: stop_game())
	walk.go.connect(view_station)
	walk.set_station(i, route)
	sound.speaking.connect(func(k: String) -> void:
		if walk: walk.say(k))

func view_station(i: int) -> void:
	world.refill(i)       # vor der Platzwahl, damit niemand direkt vor der Kamera steht
	walk.set_station(i, route)
	for x in traffic.trains:
		for c in x.cars: c.queue_free()
	_traffic(i)

## Ein Schritt im Rundgang: Zuege, Ein- und Aussteigen, Signale, Geraeusche
func _walk_step(dt: float) -> void:
	sim.time += dt
	var tick := _tick(dt)
	_show_trains(dt)
	walk.update(dt, cam)
	var pos := cam.global_position
	var near: Dictionary = {}; var nd := 1e9
	var busy := false
	for x in traffic.trains:
		if x.st == "gone": continue
		var d := pos.distance_to(x.cars[0].global_position)
		if d < nd: nd = d; near = x
		var l := traffic.L(x)
		if l.east and x.st == "dwell" and l.sts[x.k - 1].name == sim.stations[walk.i].name:
			busy = true
			var km: float = traffic.front(x)[1]
			var doors := []
			for i in 2:
				for z in DT8Car.DOORS: doors.append(km - DT8Car.HALF - i * Sim.CAR_PITCH - z * (1.0 if i == 0 else -1.0))
			if traffic.front(x)[0] == "S": world.board(dt, walk.i, doors, x.door > 0.9, 6)
	_refill = 0.0 if busy else _refill + dt
	if _refill > 14.0 and _refill - dt <= 14.0: world.refill(walk.i)
	for g in sim.signals if tick else []:
		var go := false
		for x in traffic.trains:
			if x.st == "run" and traffic.L(x).east:
				var f := traffic.front(x)
				if f[0] == "S" and g.s - f[1] < 140.0 and g.s - f[1] > -traffic.length(x): go = true
		if go != g.go:
			g.go = go
			world.signal_changed(g)
	var tn := sim.in_tunnel(walk.u) and not walk.top
	world.update(dt, pos, tn)
	var ov := sim.v
	sim.v = near.v if not near.is_empty() else 0.0
	sim.cmd = clampf((sim.v - ov) / maxf(dt, 0.001), -1.1, 1.1)
	sim.at_station = true
	var bus := AudioServer.get_bus_index("Fahrzeug")
	if bus >= 0: AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(opt.vol_train * clampf(14.0 / maxf(nd, 1.0), 0.0, 1.0), 0.0001)))
	sound.update(dt, sim, 1.0, world.tun, world.rain != null, 0.0)

## Zugbetrieb: zehn Schritte je Sekunde genuegen, gezeigt wird mit s + v * _ta
func _tick(dt: float) -> bool:
	_ta += dt
	if _ta < 0.1: return false
	traffic.step(_ta)
	_ta = 0.0
	return true

## Zuege des Zugbetriebs zeigen, Anzeiger fortschreiben
func _show_trains(dt: float) -> void:
	world.others = []
	var pos := cam.global_position
	for x in traffic.trains:
		if x.st == "gone":
			for c in x.cars: c.visible = false
			continue
		var f: float = traffic.front(x)[1]; var r: float = traffic.tail(x)[1]
		world.others.append([r - 12.0, f + 120.0] if f > r else [f - 120.0, r + 12.0])
		if x.player: continue
		var l := traffic.L(x)
		var see: bool = l.path.pos(x.s).distance_to(pos) < 1500.0
		for c in x.cars: c.visible = see
		if not see: continue
		_place(x.cars, l.path, x.s + (x.v * _ta if x.st == "run" else 0.0))
		x.seen = move_toward(x.get("seen", x.door), x.door, dt / 1.4)
		if x.shown != x.dest:
			x.shown = x.dest
			for c in x.cars: c.set_dest(x.dest)
		x.cars[0].set_lights(true, 0.0, false)
		x.cars[1].set_lights(false, 0.0, true)
		for i in 2:
			var sd: float = (1.0 if x.side == "r" else -1.0) * (1.0 if i == 0 else -1.0)
			x.cars[i].set_door(sd, x.seen)
			x.cars[i].set_door(-sd, 0.0)
	_zt += dt
	if _zt > 0.5:
		_zt = 0.0
		for z in world.halts.zza:
			if z.pos.distance_to(pos) < 240.0 or z.txt == "": world.halts.zza_set(z, traffic.board_text(z.name, z.east, z.tr))
		if walk: traffic.fill(traffic.loc(traffic.legs.E1, sim.stations[walk.i].stop)[1])

func _train(units: int, d: String, num: int, fancy: bool) -> Array[DT8Car]:
	var r: Array[DT8Car] = []
	for i in units * 2:
		var c := DT8Car.new(str(num + i), fancy)
		game.add_child(c)
		c.set_dest(d)
		r.append(c)
	return r

func _place(cars: Array[DT8Car], p: TrackPath, s: float) -> void:
	for i in cars.size():
		var mid := s - DT8Car.HALF - i * Sim.CAR_PITCH
		var a := p.pos(mid + 5.9)
		var b := p.pos(mid - 5.9)
		var f := (a - b).normalized()
		if i % 2 == 1: f = -f
		var r := f.cross(Vector3.UP).normalized()
		cars[i].transform = Transform3D(Basis(r, r.cross(f), -f), (a + b) * 0.5)

func _result() -> Array:
	var q := sim.stats
	if q.stops == 0: return []
	return ["Punkte: %d" % sim.score, "Halte: %d  ·  mittlere Abweichung %.1f m" % [q.stops, q.dev / maxf(q.stops, 1)], "Wenden: %d  ·  Fahrgäste: %d  ·  Zu schnell: %d s" % [legs_done, sim.pax_total, int(q.speeding)]]

func stop_game(result := []) -> void:
	running = false
	AudioServer.set_bus_mute(0, false)
	hud.queue_free()
	game.queue_free()
	hud = null
	if walk: walk.queue_free()
	walk = null
	_volume()
	_menu(result)

# ---------------------------------------------------------------- Ablauf
func _process(dt: float) -> void:
	if not running: return
	if Touch.on and not paused: _regulate(dt)
	dt = minf(dt, 0.1)
	hud.paused = paused
	hud.auto = auto
	if paused or (hud is HudTouch and hud.show_help): return       # die Anleitung verdeckt am Handy die Fahrt
	if walk:
		_walk_step(dt)
		return
	if auto: sim.autopilot(dt)
	else: _handle(dt)
	var s0 := sim.s
	var cur := sim
	for i in 4:
		if sim == cur: sim.step(dt / 4.0)
	if not running: return
	if sim == cur:
		for c in consist: c.roll((sim.s - s0) * (1.0 if consist.find(c) % 2 == 0 else -1.0))
	if sound.voice.playing or not sound.queue.is_empty(): sim.hold_doors()
	_sync_me()
	_tick(dt)
	refresh(dt)
	_show_trains(dt)

func _sync_me() -> void:
	me.s = sim.s
	me.v = sim.v
	me.k = mini(sim.idx + (1 if sim.served else 0), sim.n_real)
	me.st = "dwell" if sim.at_station else "run"

func refresh(dt: float) -> void:
	_place(consist, sim.path, sim.s)
	var tunnel := sim.in_tunnel(sim.s - 3.0)
	for i in consist.size():
		var even := i % 2 == 0
		consist[i].set_door(1.0 if even else -1.0, sim.door.r)
		consist[i].set_door(-1.0 if even else 1.0, sim.door.l)
		var e := 0.0
		if i == 0: e = 6.0 if world.night > 0.2 or tunnel or world.fog_on else 0.0
		consist[i].set_inner(world.night > 0.2 or tunnel)
		consist[i].set_lights(i == 0 and lights, e, i == consist.size() - 1)
	consist[0].set_cab(sim.v * 3.6, sim.handle, "U6  %s\n%s\nTÜREN %s" % [Hud.clock(sim.time), sim.stations[sim.idx].name.trim_prefix("Weilimdorf ").left(24), "ZU" if sim.doors_closed() else "OFFEN"])
	var doors := []
	for i in consist.size():
		for z in DT8Car.DOORS: doors.append(sim.s - DT8Car.HALF - i * Sim.CAR_PITCH - z * (1.0 if i % 2 == 0 else -1.0))
	if sim.at_station or sim.door.l + sim.door.r > 0.0: world.board(dt, sim.idx, doors, sim.door.l + sim.door.r > 0.9, out_n)
	_camera(dt)
	var cs := cam.global_position
	world.update(dt, cs, tunnel)
	var k := absf(sim.path.dir(sim.s - 5.0).signed_angle_to(sim.path.dir(sim.s + 5.0), Vector3.UP)) / 10.0
	sound.update(dt, sim, 1.0 if cam_mode in [1, 3] else 0.0, world.tun, world.rain != null, k)

## Hebel: Antippen = eine Raste (10 %), Halten = stufenlos; in der Nullstellung wird immer eingerastet
var _hold := 0.0
var _zero := false

func _handle(dt: float) -> void:
	var d := 0.0
	if Keys.held("power") or Input.is_physical_key_pressed(KEY_UP): d += 1.0
	if Keys.held("brake") or Input.is_physical_key_pressed(KEY_DOWN): d -= 1.0
	if d == 0.0:
		_hold = 0.0
		_zero = false
	else:
		_hold += dt
		if _hold > 0.28: _lever(d * dt * 0.8)
	var l := float(Keys.held("look_l")) - float(Keys.held("look_r"))
	if l != 0.0: look.x = wrapf(look.x + l * dt * 1.6, -PI, PI)

func _toggle_help() -> void:
	hud.show_help = not hud.show_help
	opt.help = hud.show_help
	_save_cfg()

func _notch(d: float) -> void:
	var o := roundf(sim.handle * 10.0) / 10.0
	_lever(clampf(o + d * 0.1, -1.0, 1.0) - sim.handle)
	sound.one("click", -16)

func _lever(d: float) -> void:
	if _zero: return
	var o := sim.handle
	sim.handle = clampf(o + d, -1.0, 1.0)
	if o * sim.handle < 0.0 or (absf(sim.handle) < 0.005 and absf(o) > 0.005):
		sim.handle = 0.0
		_zero = true

func _set_pause(p: bool) -> void:
	paused = p
	if Touch.on: Engine.max_fps = 20 if p else _fps       # in der Pause Strom sparen
	AudioServer.set_bus_mute(0, p)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: _back()
	if walk or not running or args.has("shot"): return
	# Fenster verliert den Fokus: gehaltene Tasten gelten nicht weiter; Handy: App im Hintergrund
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not auto: _set_pause(true)
	if what == NOTIFICATION_APPLICATION_PAUSED: _set_pause(true)

## Zurueck-Geste von Android
func _back() -> void:
	if _loading: return
	if walk: stop_game()
	elif running:
		if hud.show_help: _toggle_help()
		else: _set_pause(not paused)
	elif menu is MenuTouch: menu.back()

# ---------------------------------------------------------------- Handy und Tablet
var _q := 0              # Stufe der Selbstregelung, 0 = volle Aufloesung
var _qt := -4.0
var _qn := 0
var _fps := 60

## Aufloesung der 3D-Ansicht und Sichtweite. Stufe 0 bis 4: immer sparsamer
func _quality(q: int) -> void:
	_q = q
	_qt = -4.0 if q == 0 else -1.0
	_qn = 0
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_DISABLED if opt.gfx > 0 else Viewport.MSAA_2X if Touch.on else Viewport.MSAA_4X
	if cam: cam.far = maxf(world.far * [1.0, 1.0, 1.0, 0.8, 0.6][q], 500.0)
	if q > 2 and world.env: world.haze(world.far * [1.0, 1.0, 1.0, 0.8, 0.6][q])
	if not Touch.on: return
	var h := float(mini(get_window().size.x, get_window().size.y))
	vp.scaling_3d_scale = clampf([1080.0, 760.0, 560.0][opt.gfx] / maxf(h, 1.0), 0.3, 1.0) * [1.0, 0.85, 0.72, 0.72, 0.62][q]
	_fps = 60 if opt.fps == 1 else 30
	Engine.max_fps = _fps

## Reicht die Leistung nicht, Bildschaerfe und Sichtweite stufenweise senken
func _regulate(dt: float) -> void:
	if dt > 0.5: return         # Nachladen, Wechsel der App
	_qt += dt
	if _qt < 0.0: return
	_qn += 1
	if _qt < 3.0: return
	var want := minf(_fps, 45.0) * 0.92
	if _qn / _qt < want and not args.has("shot"):
		if _q < 4: _quality(_q + 1)
		else:
			_fps = 30       # gleichmaessige 30 sind angenehmer als schwankende 35
			Engine.max_fps = _fps
			_qt = -30.0
			_qn = 0
	else:
		_qt = 0.0
		_qn = 0

func _touch_hud(h: HudTouch) -> void:
	h.left = opt.side == 1
	h.lit = true
	h.cmd.connect(_cmd)
	h.lever.connect(_touch_lever)
	h.pad.look = func(d: Vector2) -> void:
		look.x = wrapf(look.x - d.x * 0.0045, -PI, PI)
		look.y = clampf(look.y - d.y * 0.0045, -1.2, 1.2)
	h.pad.zoom = func(k: float) -> void:
		if cam_mode == 1: orbit = clampf(orbit / k, 6.0, 90.0)
		else: fov = clampf(fov / k, 25.0, 85.0)
	h.pad.home = func() -> void:
		look = Vector2.ZERO
		fov = 62.0
		orbit = 22.0

func _touch_lever(v: float) -> void:
	if auto:
		auto = false
		hud.note("Autopilot aus")
	if roundf(v * 10.0) != roundf(sim.handle * 10.0): sound.one("click", -16)
	sim.handle = v

func _cmd(id: String) -> void:
	match id:
		"pause": _set_pause(not paused)
		"menu":
			_set_pause(false)
			stop_game(_result())
		"auto":
			auto = not auto
			hud.note("Autopilot fährt" if auto else "Autopilot aus")
		"doors", "door_l", "door_r":
			if auto: hud.note("Der Autopilot bedient die Türen")
			else: _action(id)
		_:
			_action(id)
			if id == "camera": hud.note(["Führerstand", "Außenansicht", "Fahrgastraum", "An der Strecke"][cam_mode])
			if id == "light": hud.lit = lights

func _unhandled_input(e: InputEvent) -> void:
	if Touch.on and (e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag): return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F11: MainMenu.fullscreen(self)
	if not running: return
	if walk:
		walk.input(e)
		return
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		look.x = wrapf(look.x - e.relative.x * 0.004, -PI, PI)
		look.y = clampf(look.y - e.relative.y * 0.004, -1.2, 1.2)
	if e is InputEventMouseButton and e.pressed:
		var z := -1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else 0.0
		if cam_mode == 1: orbit = clampf(orbit + z * 2.0, 6.0, 90.0)
		else: fov = clampf(fov + z * 3.0, 25.0, 85.0)
	if not (e is InputEventKey) or not e.pressed or e.echo: return
	var k: int = e.physical_keycode
	match k:
		KEY_ESCAPE:
			if paused:
				_set_pause(false)
				stop_game(_result())
			elif hud.show_help: _toggle_help()
			else: _set_pause(true)
			return
		KEY_F1:
			_toggle_help()
			return
		KEY_F2:
			hud.visible = not hud.visible
			return
	var a := Keys.action(k)
	if a == "pause": _set_pause(not paused)
	if paused or a == "pause": return
	if k == KEY_F5: auto = not auto
	if k in [KEY_1, KEY_2, KEY_3, KEY_4]: _cam(k - KEY_1)
	if not auto:       # Fahrbefehle gehoeren sonst dem Autopiloten
		match a:
			"power": _notch(1.0)
			"brake": _notch(-1.0)
			"coast", "full":
				sim.handle = 0.0 if a == "coast" else -1.0
				sound.one("click", -10)
		if k == KEY_UP: _notch(1.0)
		if k == KEY_DOWN: _notch(-1.0)
	_action(a)

## Befehle, die Tasten und Touch-Bedienung gemeinsam haben
func _action(a: String) -> void:
	match a:
		"doors": if not auto: sim.toggle_platform_door()
		"door_l": if not auto: sim.toggle_door("l")
		"door_r": if not auto: sim.toggle_door("r")
		"emergency":
			auto = false
			sim.set_emergency()
		"bell": sound.one("bell", -4)
		"horn": sound.one("horn", -6)
		"announce": sound.announce(sim.announcement(sim.idx))
		"stand_back": sound.announce("zurueck")
		"delay": sound.announce("verzoegerung")
		"light":
			lights = not lights
			sound.one("click", -8)
		"camera": _cam((cam_mode + 1) % 4)

func _cam(i: int) -> void:
	cam_mode = i
	look = Vector2.ZERO
	_fix = -1.0

func _on_event(k: String, d: Variant) -> void:
	match k:
		"announce":
			sound.announce(d)
		"closing":
			sound.one("door_beep", -9)
		"opening", "door_move": sound.one("door_move", -5)
		"signal": world.signal_changed(d)
		"abstellung":
			sound.announce("abstellung")
			me.dest = "Nicht einsteigen"
			for c in consist: c.set_dest(me.dest)
		"melody": sound.announce("melodie")
		"turn": _turn.call_deferred()
		"leg_end":
			legs_done += 1
			if args.has("exit") and legs_done >= int(args.get("legs", "1")):
				print("FAHRT BEENDET  Punkte %d  Halte %d  Ansagen %d  Fahrgaeste %d  Fahrten %d" % [sim.score, sim.stats.stops, sound.last_played.size(), sim.pax_total, legs_done])
				get_tree().quit()
		"msg":
			hud.say(d)
			sound.one("warn", -10)
		"points": hud.pts.append([d, 5.0])
		"exchange": out_n = d[1]
		"emergency": sound.one("magnet", -4)
		"released": sound.one("brake_rel", -8)

# ---------------------------------------------------------------- Kameras
func _camera(dt: float) -> void:
	var c := consist[0]
	cam.fov = fov
	_shake += sim.v * dt
	var sh := Vector3(sin(_shake * 0.9) * 0.004, sin(_shake * 1.7) * 0.003, 0) * clampf(sim.v / 15.0, 0.0, 1.0)
	match cam_mode:
		0:
			cam.global_transform = c.global_transform * Transform3D(Basis.from_euler(Vector3(look.y - 0.045, look.x, 0)), Vector3(0.0, 2.38, -DT8Car.HALF + 1.62) + sh)
		1:
			var t := c.global_position + Vector3.UP * 2.0
			var yaw := c.global_rotation.y + 0.55 + look.x
			cam.global_position = t + Vector3(sin(yaw) * -1.0, 0.22 - look.y * 0.5, -cos(yaw)).normalized() * orbit if not world.tun > 0.5 else c.global_transform * Vector3(0.0, 3.2, -DT8Car.HALF - 9.0)
			cam.look_at(t)
		2:
			cam.global_transform = c.global_transform * Transform3D(Basis.from_euler(Vector3(look.y - 0.06, look.x + PI, 0)), Vector3(0.24, 2.62, -6.3) + sh)
		3:
			var u := sim.s + 38.0
			if _fix < 0.0 or _fix < sim.s - 55.0 or _fix > sim.s + 90.0: _fix = u
			var tn := sim.in_tunnel(_fix)
			var x := sim.path.xf(_fix, 2.1, 2.4 if tn else 2.8)
			cam.global_position = x.origin
			cam.look_at(sim.path.pos(clampf(_fix, sim.s - 30.0, sim.s - 3.0)) + Vector3.UP * 1.9)

var _fix := -1.0

# ---------------------------------------------------------------- Bildschirmfotos fuer Tests
func _shots() -> void:
	# --shot=km:kamera[:yaw],... --out=DIR
	opt.dir = int(args.get("dir", "0"))
	opt.tod = int(args.get("tod", "0"))
	opt.weather = int(args.get("weather", "0"))
	opt.units = int(args.get("units", "1"))
	opt.gfx = int(args.get("gfx", "0"))
	opt.help = args.has("hilfe")
	if args.has("fov"): fov = float(args.fov)
	if args.has("walk"):       # --shot=Haltestelle:u:quer:yaw[:pitch[:y]],...  bzw. Haltestelle:oben
		start_view(0)
		running = false
		var k := 0
		for q in String(args.shot).split(","):
			var a := q.split(":")
			view_station(int(a[0]))
			if a.size() > 1 and a[1] == "oben": walk.toggle_top()
			elif a.size() > 3:
				walk.u = float(a[1])
				walk.q = float(a[2])
				var f := sim.path.dir(walk.u)
				walk.yaw = atan2(-f.x, -f.z) + float(a[3])
				walk.pitch = float(a[4]) if a.size() > 4 else -0.03
				walk.y = float(a[5]) if a.size() > 5 else 0.96
			walk.visible = not args.has("nohud")
			for z in int(float(args.get("fwd", "0")) * 10.0): traffic.step(0.1)
			for z in 3:
				_walk_step(0.03)
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			print("km ", q, "  Draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			get_viewport().get_texture().get_image().save_png("%s/s%02d.png" % [args.get("out", "."), k])
			k += 1
		get_tree().quit()
		return
	start()
	running = false
	var i := 0
	for q in String(args.shot).split(","):
		var a := q.split(":")
		sim.s = float(a[0])
		sim.v = 8.0 if a[0].to_float() > 90 else 0.0
		for k in sim.stations.size():
			if sim.stations[k].b + 5.0 >= sim.s:
				sim.idx = k
				break
		for g in sim.signals: g.passed = g.s < sim.s
		cam_mode = int(a[1]) if a.size() > 1 else 0
		look = Vector2(float(a[2]) if a.size() > 2 else 0.0, float(a[3]) if a.size() > 3 else 0.0)
		_fix = -1.0
		if a.size() > 4: sim.door[sim.stations[sim.idx].side] = 1.0
		hud.visible = not args.has("nohud")
		world.tun = 1.0 if sim.in_tunnel(sim.s - 3.0) else 0.0
		for k in 3:
			_sync_me()
			traffic.step(0.03)
			refresh(0.03)
			_show_trains(0.03)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		print("km ", a[0], "  Draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "  Prim ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		get_viewport().get_texture().get_image().save_png("%s/s%02d.png" % [args.get("out", "."), i])
		i += 1
	if args.has("menu"):
		stop_game()
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/menu.png" % args.get("out", "."))
		menu.show_page(1)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/menu2.png" % args.get("out", "."))
	get_tree().quit()
