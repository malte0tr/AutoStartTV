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
var npcs := []
var auto := false
var paused := false
var lights := true
var cam_mode := 0
var look := Vector2.ZERO
var fov := 62.0
var orbit := 22.0
var running := false
var opt := {"dir": 0, "units": 1, "tod": 0, "weather": 0, "vol": 0.8, "vol_voice": 1.0, "vol_train": 0.8, "vol_env": 0.7, "gfx": 0, "help": true}
var args := {}
var out_n := 0
var walk: Walk
var _view_wait := 0.0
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
	menu = MainMenu.new()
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
func _start_clicked(at := -1) -> void:
	if _loading: return
	_loading = true
	_save_cfg()
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(bg)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_child(c)
	UI.text(c, "Strecke wird geladen …" if at < 0 else "Haltestelle wird geladen …", 32, Color.WHITE, 700)
	await get_tree().process_frame
	await get_tree().process_frame
	if at < 0: start()
	else: start_view(at)
	_loading = false

# ---------------------------------------------------------------- Spielstart
func start() -> void:
	if menu:
		menu.queue_free()
		menu = null
	game = Node3D.new()
	add_child(game)
	sim = Sim.new()
	sim.setup(route, opt.dir == 0, opt.units + 1, START[opt.tod])
	sim.event.connect(_on_event)
	world = World.new()
	game.add_child(world)
	world.detail = 1.0 if opt.gfx == 0 else 0.6
	get_viewport().msaa_3d = Viewport.MSAA_4X if opt.gfx == 0 else Viewport.MSAA_DISABLED
	world.build(route, sim, TOD[opt.tod], WEATHER[opt.weather])
	sound = Sound.new()
	sound.night = opt.tod == 2
	game.add_child(sound)
	consist = _train(sim.units, "U6 Feuerbach Bf" if sim.east else "U6 Gerlingen", 3007, true)
	_npc_setup()
	cam = Camera3D.new()
	cam.near = 0.06
	cam.far = 3000.0
	cam.current = true
	game.add_child(cam)
	hud = Hud.new()
	hud.sim = sim
	hud.show_help = opt.help
	layer.add_child(hud)
	hud.help_toggled.connect(_toggle_help)
	sound.speaking.connect(func(k: String) -> void:
		if hud: hud.subtitle = k)
	auto = args.has("auto")
	lights = true
	paused = false
	_ending = false
	_fix = -1.0
	_hold = 0.0
	running = true
	cam_mode = 0
	look = Vector2.ZERO

## Rundgang als Fahrgast an Haltestelle i
func start_view(i: int) -> void:
	var d: int = opt.dir
	opt.dir = 0
	start()
	opt.dir = d
	hud.visible = false
	hud.show_help = false
	auto = true
	walk = Walk.new()
	walk.world = world
	walk.path = sim.path
	layer.add_child(walk)
	walk.leave.connect(func() -> void: stop_game())
	walk.go.connect(view_station)
	view_station(i)

func view_station(i: int) -> void:
	walk.set_station(i, route)
	_view_sim(i)
	for n in npcs: _view_npc(n, true)

## Zug auf die Haltestelle i zufahren lassen
func _view_sim(i: int) -> void:
	var st: Dictionary = sim.stations[i]
	sim.idx = i
	sim._said = i
	sim.served = false
	sim.finished = false
	sim.dwell = 0.0
	sim.exchange = 0.0
	sim.closing = 0.0
	sim.emergency = false
	sim.forced = false
	sim.door = {"l": 0.0, "r": 0.0}
	sim.door_cmd = {"l": false, "r": false}
	sim.s = st.stop if i == 0 else maxf(st.stop - 420.0, sim.stations[i - 1].b + 2.0)
	sim.v = 0.0 if i == 0 else 9.0
	sim.handle = 0.0
	sim.time = st.get("dep", sim.time + 60.0) - (30.0 if i == 0 else 75.0)
	for g in sim.signals:
		g.passed = g.s < sim.s
		g.go = false
		g.timer = -1.0
		world.signal_changed(g)
	_view_wait = 0.0

func _view(dt: float) -> void:
	var st: Dictionary = sim.stations[walk.i]
	if sim.finished: _view_wait += dt
	if sim.s > st.b + 420.0 or _view_wait > 45.0: _view_sim(walk.i)
	var near := 1e9
	for c in consist: near = minf(near, c.global_position.distance_to(cam.global_position))
	for n in npcs:
		if n.v > 0.5: near = minf(near, n.cars[0].global_position.distance_to(cam.global_position))
	var bus := AudioServer.get_bus_index("Fahrzeug")
	if bus >= 0: AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(opt.vol_train * clampf(14.0 / maxf(near, 1.0), 0.0, 1.0), 0.0001)))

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

func stop_game(result := []) -> void:
	running = false
	_ending = false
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
	dt = minf(dt, 0.1)
	hud.paused = paused
	hud.auto = auto
	if paused: return
	if auto: sim.autopilot(dt)
	else: _handle(dt)
	var s0 := sim.s
	for i in 4: sim.step(dt / 4.0)
	if walk: _view(dt)
	elif sim.finished and not _ending: _end()
	if not running: return
	for c in consist: c.roll((sim.s - s0) * (1.0 if consist.find(c) % 2 == 0 else -1.0))
	_npc(dt)
	refresh(dt)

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
	if walk: tunnel = sim.in_tunnel(walk.u) and not walk.top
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
	AudioServer.set_bus_mute(0, p)

func _notification(what: int) -> void:
	if walk: return
	# Fenster verliert den Fokus: gehaltene Tasten gelten nicht weiter
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and running and not auto and not args.has("shot"): _set_pause(true)

func _unhandled_input(e: InputEvent) -> void:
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
				stop_game()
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
	if not auto:       # Fahr- und Tuerbefehle gehoeren sonst dem Autopiloten
		match a:
			"power": _notch(1.0)
			"brake": _notch(-1.0)
			"coast", "full":
				sim.handle = 0.0 if a == "coast" else -1.0
				sound.one("click", -10)
			"doors": sim.toggle_platform_door()
			"door_l": sim.toggle_door("l")
			"door_r": sim.toggle_door("r")
		if k == KEY_UP: _notch(1.0)
		if k == KEY_DOWN: _notch(-1.0)
	match a:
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
			if not walk: sound.announce(d)
		"closing":
			sound.one("door_beep", -9)
		"opening", "door_move": sound.one("door_move", -5)
		"signal": world.signal_changed(d)
		"msg":
			hud.say(d)
			sound.one("warn", -10)
		"points": hud.pts.append([d, 5.0])
		"exchange": out_n = d[1]
		"emergency": sound.one("magnet", -4)
		"released": sound.one("brake_rel", -8)

var _ending := false
func _end() -> void:
	_ending = true
	hud.say("Fahrt beendet")
	var g := game
	await get_tree().create_timer(6.0).timeout
	for i in 40:       # Endansage ausreden lassen
		if game != g or not running or not (sound.voice.playing or not sound.queue.is_empty()): break
		await get_tree().create_timer(1.0).timeout
	if not running or game != g: return       # inzwischen beendet oder neu gestartet
	_ending = false
	var st := sim.stats
	if args.has("exit"):
		print("FAHRT BEENDET  Punkte %d  Halte %d  Ansagen %d  Fahrgaeste %d" % [sim.score, st.stops, sound.last_played.size(), sim.pax_total])
		get_tree().quit()
		return
	stop_game(["Punkte: %d" % sim.score, "Halte: %d  ·  mittlere Abweichung %.1f m" % [st.stops, st.dev / maxf(st.stops, 1)],
		"Ankunft: %s" % ("pünktlich" if st.late < 40 else "+%d min" % int(ceil(st.late / 60.0))), "Fahrgäste: %d  ·  Zu schnell: %d s" % [sim.pax_total, int(st.speeding)]])

# ---------------------------------------------------------------- Gegenzuege
## U6 auf dem Gegengleis, U16 ab/bis Giebel Gleis 3, U13 ab/bis Wendegleis Pfostenwäldle
func _npc_setup() -> void:
	npcs = []
	var d := "w" if sim.east else "e"
	var main: Array = route["west" if sim.east else "east"].stations
	for k in ["U6", "U6", "U16", "U13"]:
		var br: Dictionary = {} if k == "U6" or not route.has("branches") else route.branches[k.to_lower() + d]
		if k != "U6" and br.is_empty(): continue
		var n := {"kind": k, "path": world._opp if br.is_empty() else TrackPath.new(br), "sts": main if br.is_empty() else br.stations, "s": 0.0, "v": 0.0, "wait": 0.0, "k": 0, "off": 0.0, "parked": false}
		var dest: String = {"U6": "U6 Gerlingen" if sim.east else "U6 Feuerbach Bf", "U16": "U16 Giebel" if sim.east else "U16 Fellbach", "U13": "U13 Pfostenwäldle" if sim.east else "U13 Hedelfingen"}[k]
		n.cars = _train(1, dest, 3021 + npcs.size() * 14, false)
		if br.is_empty(): n.s = 1500.0 if npcs.is_empty() else 5600.0
		else:
			var last: Dictionary = n.sts[-1 if sim.east else 1]      # gemeinsamer Halt -> Versatz zur Hauptstrecke
			var ref: Dictionary = n.sts[0 if sim.east else 1]
			for q in main:
				if q.name == ref.name: n.off = q.stop - ref.stop
			n.parked = true
			n.s = last.stop if sim.east else (n.sts[0].stop if k == "U16" else 45.0)
			n.side = n.path.length - 95.0 if k == "U16" and sim.east else n.path.length - 185.0 if sim.east else 150.0
		npcs.append(n)
		_npc_station(n)

func _npc_station(n: Dictionary) -> void:
	n.k = 0
	while n.k < n.sts.size() and n.sts[n.k].stop < n.s - 0.5: n.k += 1

## Darf der abgestellte Zug losfahren bzw. neu eingesetzt werden?
func _npc_go(n: Dictionary) -> bool:
	if walk: return true
	var km := sim.s if sim.east else sim.path.length - sim.s
	if sim.east: return km > (2600.0 if n.kind == "U16" else 6700.0)
	return km < (1830.0 if n.kind == "U16" else 7000.0)

## Weichenstrasse frei? (U13 kreuzt das Gleis nach Feuerbach, U16 das nach Gerlingen)
func _npc_clear(n: Dictionary) -> bool:
	var km := sim.s if sim.east else sim.path.length - sim.s
	if n.kind == "U13" and sim.east: return km < 5450.0 or km - sim.length() > 5870.0
	if n.kind == "U16" and not sim.east: return km < 1830.0 or km > 2500.0
	return true

func _on_main(n: Dictionary) -> bool: return not n.has("side") or (n.s < n.side if sim.east else n.s > n.side)

func _view_npc(n: Dictionary, first: bool) -> void:
	var name: String = sim.stations[walk.i].name
	for q in n.sts:
		if q.name == name:
			n.s = maxf(q.stop - (260.0 if first else 620.0) - 420.0 * npcs.find(n), 45.0)
			n.v = 10.0
			n.wait = 0.0
			n.parked = false
			_npc_station(n)
			return

func _npc(dt: float) -> void:
	world.others = []
	for n in npcs:
		if walk:       # Pendelverkehr rund um die betrachtete Haltestelle
			var at := -1.0
			for q in n.sts:
				if q.name == sim.stations[walk.i].name: at = q.stop
			if at >= 0.0 and (n.s > at + 520.0 or n.parked and n.wait <= 0.0): _view_npc(n, false)
		if n.parked:
			n.wait = maxf(n.wait - dt, 0.0)
			if not walk and _npc_go(n) and (sim.east or n.k < n.sts.size()):       # am Ziel Feuerbach stehen bleiben
				if sim.east:
					n.s = 45.0
					n.k = 0
					n.wait = 5.0
					n.parked = false
				elif n.kind == "U16" or n.kind == "U13":
					n.parked = not _npc_clear(n)
					n.wait = 0.0
					if n.kind == "U16": n.k = 1
		elif n.wait > 0.0: n.wait -= dt
		elif n.k == 0 or _npc_clear(n) or n.v > 0.5 or not (n.sts[n.k - 1].name in ["Feuerbach Pfostenwäldle", "Giebel"]):
			var t := 14.0 if _on_main(n) else 6.5
			if n.k < n.sts.size(): t = minf(t, sqrt(2.0 * 0.8 * maxf(0.0, n.sts[n.k].stop - n.s)))
			if sim.east and n.has("side") and n.s < n.side: t = minf(t, sqrt(6.5 * 6.5 + 1.6 * (n.side - n.s)))
			for x in npcs:      # Abstand zum vorausfahrenden Zug
				var d: float = x.s + x.off - n.s - n.off
				if x != n and d > 0.0 and d < 300.0 and _on_main(x) and _on_main(n): t = minf(t, sqrt(1.6 * maxf(0.0, d - 62.0)))
			n.v = move_toward(n.v, t, dt * 1.0)
			n.s += n.v * dt
			if n.k < n.sts.size() and n.sts[n.k].stop - n.s < 0.2:
				n.wait = 18.0
				n.v = 0.0
				n.s = n.sts[n.k].stop + 0.3
				n.k += 1
				if n.k >= n.sts.size():       # am Linienende
					if n.kind == "U6":
						if not walk:
							n.s = 45.0
							n.k = 0
							n.wait = 5.0
						else: n.parked = true
					else:
						n.parked = true
						n.wait = 21.0
		_place(n.cars, n.path, n.s)
		n.cars[0].set_lights(true, 0.0, false)
		n.cars[1].set_lights(false, 0.0, true)
		var sd: String = n.sts[n.k - 1].side if n.k > 0 else ""
		var side: float = 1.0 if sd == "r" else -1.0
		var o := clampf(minf(18.0 - n.wait, n.wait - 1.0) / 1.5, 0.0, 1.0) if n.wait > 0.0 and n.wait < 18.0 and sd != "" else 0.0
		n.cars[0].set_door(side, o)
		n.cars[1].set_door(-side, o)
		var km: float = n.s + n.off
		world.others.append(world._opp.length - km if sim.east else km)

# ---------------------------------------------------------------- Kameras
func _camera(dt: float) -> void:
	if walk:
		walk.update(dt, cam)
		return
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
			sim.s += float(args.get("fwd", "0"))
			for z in 3:
				_npc(0.03)
				refresh(0.03)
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
			_npc(0.03)
			refresh(0.03)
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
