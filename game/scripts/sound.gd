class_name Sound extends Node
## Betriebsgeraeusche in Bussen (Fahrzeug / Umgebung / Ansagen) mit Innenraum-Daempfung und Tunnelhall.

signal speaking(text: String)

var loops := {}
var vol := {}                  # geglaettete Lautstaerken
var queue: Array = []
var voice: AudioStreamPlayer
var last_played: Array = []
var texts: Dictionary
var night := false
var _joint := 8.0
var _bogie := -1.0
var _t := 0.0
static var _lp := {}
static var _rev: AudioEffectReverb
static var _duck: Array = []        # Absenkung waehrend der Ansagen

const OWN := "user://ansagen/"      # eigene Aufnahmen: <schluessel>.ogg oder .wav

static func buses() -> void:
	if AudioServer.get_bus_index("Fahrzeug") >= 0: return
	for n in ["Fahrzeug", "Umgebung", "Ansagen"]:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, n)
		AudioServer.set_bus_send(i, "Master")
		if n != "Ansagen":
			var lp := AudioEffectLowPassFilter.new()
			lp.cutoff_hz = 12000.0
			AudioServer.add_bus_effect(i, lp)
			_lp[n] = lp
		if n == "Fahrzeug":
			_rev = AudioEffectReverb.new()
			_rev.room_size = 0.75
			_rev.damping = 0.45
			_rev.wet = 0.0
			AudioServer.add_bus_effect(i, _rev)
		if n != "Ansagen":
			var amp := AudioEffectAmplify.new()
			AudioServer.add_bus_effect(i, amp)
			_duck.append(amp)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, lim)

static func volumes(o: Dictionary) -> void:
	buses()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(o.vol, 0.0001)))
	for q in [["Ansagen", "vol_voice"], ["Fahrzeug", "vol_train"], ["Umgebung", "vol_env"]]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(q[0]), linear_to_db(maxf(o[q[1]], 0.0001)))

func _ready() -> void:
	buses()
	texts = JSON.parse_string(FileAccess.get_file_as_string("res://data/ansagen.json"))
	voice = AudioStreamPlayer.new()
	voice.bus = "Ansagen"
	add_child(voice)
	voice.finished.connect(_next)
	for q in [["Fahrzeug", ["motor_low", "motor_mid", "motor_high", "inverter", "roll", "roll_hi", "tunnel", "squeal", "brake", "compressor", "hvac"]], ["Umgebung", ["wind", "ambience", "ambience_night", "rain", "crowd"]]]:
		for n in q[1]:
			var p := AudioStreamPlayer.new()
			var s: AudioStreamWAV = load("res://audio/%s.wav" % n).duplicate()
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = int(s.get_length() * s.mix_rate)
			p.stream = s
			p.bus = q[0]
			p.volume_db = -80.0
			add_child(p)
			p.play(randf() * s.get_length() * 0.9)
			loops[n] = p
			vol[n] = 0.0

func one(n: String, db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://audio/%s.wav" % n)
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = "Fahrzeug"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func announce(k: String) -> void:
	if queue.has(k) or (voice.playing and not last_played.is_empty() and last_played[-1] == k): return
	queue.append(k)
	if Sim.ENGLISH.has(k): queue.append(Sim.ENGLISH[k])
	last_played.append(k)
	if not voice.playing: _next()

## Durchsage am Bahnsteig, leiser mit der Entfernung (m)
func far(k: String, d: float) -> void:
	if d > 130.0: return
	var p := AudioStreamPlayer.new()
	p.stream = _stream(k)
	p.volume_db = linear_to_db(clampf(18.0 / maxf(d, 18.0), 0.05, 1.0))
	p.bus = "Ansagen"
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	if d < 70.0 and texts.has(k):
		speaking.emit(texts[k])
		p.finished.connect(func() -> void: speaking.emit(""))

func _stream(k: String) -> AudioStream:
	if FileAccess.file_exists(OWN + k + ".ogg"):
		var o := AudioStreamOggVorbis.load_from_file(OWN + k + ".ogg")
		if o: return o
	if FileAccess.file_exists(OWN + k + ".wav"):
		var w := AudioStreamWAV.load_from_file(OWN + k + ".wav")
		if w: return w
	return load("res://audio/%s.wav" % k)

func _next() -> void:
	if queue.is_empty():
		speaking.emit("")
		return
	var k: String = queue.pop_front()
	voice.stream = _stream(k)
	voice.play()
	speaking.emit(texts.get(k, ""))

func _level(n: String, lin: float, dt: float, speed := 5.0) -> void:
	vol[n] = lerpf(vol[n], lin, 1.0 - exp(-dt * speed))
	var p: AudioStreamPlayer = loops[n]
	var quiet: bool = vol[n] < 0.0008 and lin < 0.0008       # Unhoerbares gar nicht erst mischen, spart am Handy Strom
	if p.stream_paused != quiet: p.stream_paused = quiet
	if not quiet: p.volume_db = linear_to_db(clampf(vol[n], 0.0001, 1.2))

## outside: 0 = im Fahrzeug, 1 = Aussenkamera; tunnel 0..1; curve = Kruemmung 1/m
func update(dt: float, sim: Sim, outside: float, tunnel: float, raining: bool, curve: float) -> void:
	_t += dt
	for a in _duck: a.volume_db = lerpf(a.volume_db, -7.0 if voice.playing else 0.0, 1.0 - exp(-dt * 6.0))
	var v := sim.v
	var k := clampf(v / Sim.V_MAX, 0.0, 1.0)
	var doors := maxf(sim.door.l, sim.door.r)
	var open := maxf(outside, doors * 0.8)       # offene Tueren lassen Aussengeraeusche herein
	_lp["Fahrzeug"].cutoff_hz = lerpf(_lp["Fahrzeug"].cutoff_hz, lerpf(2600.0, 13000.0, outside), 1.0 - exp(-dt * 6.0))
	_lp["Umgebung"].cutoff_hz = lerpf(_lp["Umgebung"].cutoff_hz, lerpf(850.0, 14000.0, open), 1.0 - exp(-dt * 4.0))
	_rev.wet = lerpf(_rev.wet, 0.32 * tunnel, 1.0 - exp(-dt * 3.0))
	var hall := _rev.wet > 0.002
	var bus := AudioServer.get_bus_index("Fahrzeug")
	if AudioServer.is_bus_effect_enabled(bus, 1) != hall: AudioServer.set_bus_effect_enabled(bus, 1, hall)
	# Motor: drei Lagen, Grundton steigt mit der Drehzahl
	var f := 28.0 + v * 46.0                      # Hz
	var load_ := clampf(absf(sim.cmd) / 1.1, 0.0, 1.0) if v > 0.03 or sim.cmd > 0.05 else 0.0
	if sim.emergency: load_ *= 0.4
	var g := (0.10 + 0.55 * load_) * clampf(v * 0.8 + 0.25 * load_, 0.0, 1.0)
	var lay := {"motor_low": [110.0, 0.0, 170.0, 420.0], "motor_mid": [230.0, 130.0, 330.0, 700.0], "motor_high": [420.0, 330.0, 620.0, 5000.0]}
	for n in lay:
		var l: Array = lay[n]
		loops[n].pitch_scale = clampf(f / l[0], 0.2, 4.0)
		_level(n, g * 0.75 * (smoothstep(l[1] - 60.0, l[1] + 90.0, f) if l[1] > 0.0 else 1.0) * (1.0 - smoothstep(l[2], l[3], f)), dt, 9.0)
	# Stromrichter: Taktstufen beim Anfahren und beim elektrischen Bremsen
	var steps := [[0.0, 1.0, 1.0], [2.2, 0.8, 1.5], [5.0, 0.75, 1.35], [8.5, 0.7, 1.15], [12.5, 0.9, 1.05]]
	for i in steps.size():
		if v >= steps[i][0]:
			var hi: float = steps[i + 1][0] if i + 1 < steps.size() else 22.3
			loops.inverter.pitch_scale = lerpf(steps[i][1], steps[i][2], clampf((v - steps[i][0]) / (hi - steps[i][0]), 0.0, 1.0))
	_level("inverter", load_ * 0.16 * (1.0 - k * 0.75), dt, 12.0)
	loops.roll.pitch_scale = 0.72 + k * 0.5
	loops.roll_hi.pitch_scale = 0.7 + k * 0.6
	_level("roll", 0.62 * pow(k, 0.7), dt)
	_level("roll_hi", 0.22 * k * k * (0.4 + 0.6 * outside), dt)
	_level("tunnel", 0.55 * pow(k, 0.9) * tunnel, dt, 2.5)
	_level("wind", 0.30 * k * k, dt)
	_level("squeal", clampf((curve - 0.0065) * 40.0, 0.0, 0.20) * clampf(v / 5.0, 0.0, 1.0) * (0.55 + 0.45 * sin(_t * 0.7)), dt, 2.0)
	_level("brake", (0.35 if sim.emergency and v > 0.3 else 0.13 * clampf(-sim.cmd, 0.0, 1.0) * clampf(1.6 - v / 3.0, 0.0, 1.0) if v > 0.15 else 0.0), dt, 10.0)
	_level("compressor", 0.09 if fmod(sim.time, 110.0) < 16.0 else 0.0, dt, 1.5)
	_level("hvac", 0.11 * (1.0 - outside * 0.7), dt)
	var amb := lerpf(0.35, 0.6, outside) * (1.0 - tunnel) * (1.0 - k * 0.5)
	_level("ambience", 0.0 if night else amb, dt)
	_level("ambience_night", amb if night else 0.0, dt)
	_level("rain", (0.42 if raining else 0.0) * (1.0 - tunnel), dt, 2.0)
	_level("crowd", 0.30 * clampf(1.0 - v / 4.0, 0.0, 1.0) if sim.at_station else 0.0, dt, 1.5)
	# Schienenstoesse: zwei Drehgestelle im Abstand von 11,8 m
	if v > 0.8:
		_joint -= v * dt
		_bogie -= v * dt
		if _joint <= 0.0:
			_joint = randf_range(28.0, 64.0)
			_bogie = 11.8
			_hit(k)
		elif _bogie <= 0.0 and _bogie > -900.0:
			_bogie = -1000.0
			_hit(k * 0.8)

func _hit(k: float) -> void:
	one("joint%d" % (randi() % 3), linear_to_db(0.12 + 0.30 * k), randf_range(0.92, 1.08))
