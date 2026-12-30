class_name Sound extends Node
## Betriebsgeraeusche und Ansagewarteschlange.

var loops := {}
var queue: Array = []
var voice: AudioStreamPlayer
var last_played: Array = []        # fuer Untertitel/Test
var _joint := 0.0

signal speaking(key: String)

const TEXT := {"exit_l": "Ausstieg in Fahrtrichtung links.", "exit_r": "Ausstieg in Fahrtrichtung rechts.", "xfer_giebel": "Umsteigemöglichkeit zur Linie U13.",
	"xfer_feuerbach": "Umsteigemöglichkeit zur S-Bahn und zum Busverkehr.", "line_east": "Linie U6 in Richtung Flughafen/Messe.", "line_west": "Linie U6 in Richtung Gerlingen.",
	"terminus": "Endstation. Bitte alle aussteigen.", "zurueck": "Zurückbleiben bitte!", "verzoegerung": "Unsere Weiterfahrt verzögert sich um wenige Minuten. Wir bitten um Ihr Verständnis."}

func _ready() -> void:
	voice = AudioStreamPlayer.new()
	voice.volume_db = 2.0
	add_child(voice)
	voice.finished.connect(_next)
	for n in ["motor", "inverter", "roll", "tunnel", "wind", "squeal", "compressor", "ambience", "rain", "crowd"]:
		var p := AudioStreamPlayer.new()
		var s: AudioStreamWAV = load("res://audio/%s.wav" % n)
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
		p.stream = s
		p.volume_db = -80.0
		add_child(p)
		p.play()
		loops[n] = p

func one(n: String, db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://audio/%s.wav" % n)
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func announce(keys: Array) -> void:
	queue.append_array(keys)
	last_played.append_array(keys)
	if not voice.playing: _next()

func _next() -> void:
	if queue.is_empty():
		speaking.emit("")
		return
	var k: String = queue.pop_front()
	voice.stream = load("res://audio/%s.wav" % k)
	voice.play()
	speaking.emit(k)

static func text(k: String) -> String:
	if TEXT.has(k): return TEXT[k]
	for n in Sim.KEYS:
		if k == "next_" + Sim.KEYS[n]: return "Nächster Halt: %s." % n
		if k == "stop_" + Sim.KEYS[n]: return "%s." % n
	return ""

func _vol(n: String, lin: float) -> void:
	loops[n].volume_db = linear_to_db(clampf(lin, 0.0001, 1.5))

func update(dt: float, sim: Sim, outside: float, tunnel: float, raining: bool, curve: float) -> void:
	var v := sim.v
	var k := v / Sim.V_MAX
	var pull := clampf(absf(sim._cmd) / 1.1, 0.0, 1.0) * (1.0 if v > 0.05 else 0.0)
	loops.motor.pitch_scale = maxf(0.15, 0.2 + k * 3.4)
	_vol("motor", (0.05 + pull * 0.32) * minf(1.0, v * 0.7))
	# Stromrichterton: taktet beim Anfahren in Stufen hoch
	var st := fmod(v, 4.2) / 4.2 if v < 12.6 else 1.0
	loops.inverter.pitch_scale = 0.75 + st * 0.75
	_vol("inverter", pull * 0.13 * clampf(1.25 - k, 0.0, 1.0))
	loops.roll.pitch_scale = 0.6 + k * 0.7
	_vol("roll", 0.55 * pow(k, 0.8))
	_vol("tunnel", 0.5 * k * tunnel)
	_vol("wind", 0.22 * k * k)
	_vol("squeal", clampf((curve - 0.007) * 45.0, 0.0, 0.25) * clampf(v / 6.0, 0.0, 1.0) + (0.12 if sim._cmd < -0.5 and v > 0.3 and v < 3.0 else 0.0) + (0.4 if sim.emergency and v > 0.5 else 0.0))
	_vol("compressor", 0.1 if fmod(sim.time, 95.0) < 14.0 else 0.0)
	_vol("ambience", lerpf(0.10, 0.45, outside) * (1.0 - tunnel) * (1.0 - k * 0.6))
	_vol("rain", (0.32 if raining else 0.0) * (1.0 - tunnel))
	_vol("crowd", 0.22 * clampf(1.0 - v / 4.0, 0.0, 1.0) if sim.at_station else 0.0)
	_joint -= v * dt
	if _joint <= 0.0 and v > 1.0:
		_joint = [12.0, 1.8][randi() % 2] + 6.0 * randf()
		one("joint", linear_to_db(0.10 + 0.18 * k), randf_range(0.9, 1.1))
