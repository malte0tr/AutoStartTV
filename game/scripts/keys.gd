class_name Keys extends RefCounted
## Tastenbelegung: Aktionen, Voreinstellung, Umbelegen, Speichern.
## Gespeichert werden physische Tasten, damit die Lage auf jeder Tastatur gleich bleibt.

const LIST := [
	["power", "Hebel vor: fahren", KEY_W], ["brake", "Hebel zurück: bremsen", KEY_S], ["coast", "Hebel auf Rollen", KEY_X], ["full", "Volle Betriebsbremse", KEY_B],
	["emergency", "Gefahrenbremsung", KEY_SPACE], ["doors", "Türen am Bahnsteig auf / zu", KEY_T], ["door_l", "Türen links auf / zu", KEY_Q], ["door_r", "Türen rechts auf / zu", KEY_E],
	["bell", "Glocke", KEY_K], ["horn", "Horn", KEY_H], ["light", "Scheinwerfer", KEY_L], ["announce", "Haltestellenansage wiederholen", KEY_N], ["stand_back", "Durchsage „Bitte zurückbleiben“", KEY_Z], ["delay", "Durchsage „Verzögerung“", KEY_M],
	["camera", "Nächste Kamera", KEY_C], ["look_l", "Nach links sehen", KEY_LEFT], ["look_r", "Nach rechts sehen", KEY_RIGHT], ["pause", "Pause", KEY_P]]
## Zusaetzlich fest belegt
const FIXED := {KEY_ESCAPE: "Pause / Menü", KEY_F1: "Hilfe", KEY_F2: "Anzeigen", KEY_F5: "Autopilot", KEY_F11: "Vollbild", KEY_UP: "Hebel vor", KEY_DOWN: "Hebel zurück", KEY_1: "Führerstand", KEY_2: "Außen", KEY_3: "Fahrgastraum", KEY_4: "Strecke"}

static var map := {}

static func reset() -> void:
	map = {}
	for a in LIST: map[a[0]] = a[2]

static func load_cfg(c: ConfigFile) -> void:
	reset()
	var used := {}
	var m := {}
	for a in LIST:
		var v: Variant = c.get_value("tasten", a[0], a[2])
		if not (v is int) or v <= 0 or FIXED.has(v) or used.has(v): return      # unbrauchbare Datei: Voreinstellung behalten
		used[v] = true
		m[a[0]] = v
	map = m

static func save_cfg(c: ConfigFile) -> void:
	for a in map: c.set_value("tasten", a, map[a])

## Weist eine Taste zu. Liefert "" oder den Grund der Ablehnung. Doppelt belegte Tasten werden getauscht.
static func assign(action: String, key: int) -> String:
	if FIXED.has(key): return "%s ist fest belegt (%s)" % [label(key), FIXED[key]]
	if key in [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_NONE]: return "Diese Taste ist nicht möglich"
	for a in map:
		if map[a] == key and a != action: map[a] = map[action]
	map[action] = key
	return ""

static func action(key: int) -> String:
	for a in map:
		if map[a] == key: return a
	return ""

static func label(key: int) -> String:
	var k := key
	if DisplayServer.get_name() != "headless":
		var q := DisplayServer.keyboard_get_keycode_from_physical(key as Key)
		if q != KEY_NONE: k = q
	return {KEY_SPACE: "Leertaste", KEY_LEFT: "←", KEY_RIGHT: "→", KEY_UP: "↑", KEY_DOWN: "↓", KEY_ENTER: "Eingabe", KEY_BACKSPACE: "Rücktaste", KEY_TAB: "Tab", KEY_ESCAPE: "Esc"}.get(k, OS.get_keycode_string(k))

static func name_of(a: String) -> String: return label(map[a])
static func held(a: String) -> bool: return Input.is_physical_key_pressed(map[a])
