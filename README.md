# AutoStartTV

## U6 Stadtbahnsimulator

Fahrsimulator für die Stuttgarter Stadtbahnlinie **U6 zwischen Gerlingen und Feuerbach Bahnhof** mit dem
Fahrzeug **DT 8.4**, für Fedora Linux (x86_64) und Android-Handys und -Tablets. Kein offizielles Produkt der Stuttgarter Straßenbahnen AG.

### Installieren auf Fedora

    sudo dnf install ./u6-stadtbahnsimulator-*.x86_64.rpm
    u6-stadtbahnsimulator

Bitte `dnf` verwenden: Das Paket ist nicht signiert, neuere Fedora-Versionen lehnen es mit `rpm -i` ab.
Danach liegt das Spiel auch im Anwendungsmenü. Entfernen: `sudo dnf remove u6-stadtbahnsimulator`.
Nötig ist eine Grafikkarte mit OpenGL 3.3. Läuft es ruckelig: im Hauptmenü *Grafik → Niedrig*.

### Installieren auf Android

1. `u6-stadtbahn-….apk` auf das Gerät laden und in *Dateien* oder in den Downloads antippen.
2. Android fragt nach der Erlaubnis, aus dieser Quelle Apps zu installieren: *Einstellungen → Aus dieser Quelle zulassen*, dann *Installieren*.
   Play Protect warnt, weil die App nicht aus dem Play Store kommt.

Nötig sind Android 7.0 oder neuer und OpenGL ES 3.0. Die App verlangt keine Berechtigungen und öffnet keine Netzwerkverbindung.
Geprüft ist die App im Android-11-Emulator, nicht auf echten Geräten. Auf iPhone und iPad läuft eine APK nicht. Ruckelt es: *Einstellungen → Grafik → Niedrig*; Bildschärfe und Sichtweite senkt das Spiel bei Bedarf auch selbst.

**Fahren mit dem Finger** (Querformat)

| Bedienung | Funktion |
|---|---|
| Hebel rechts ziehen | nach oben fahren, Mitte rollen, nach unten bremsen; kurz antippen = eine Raste (10 %) |
| *Türen* | auf der Bahnsteigseite öffnen und schließen; leuchtet gelb, wenn sie an der Reihe ist |
| *Glocke*, *Horn*, *GEFAHR* | Signale, Gefahrenbremsung |
| Wischen auf freier Fläche | umsehen; zwei Finger = Zoom, doppelt tippen = geradeaus |
| Tasten oben rechts | Kamera, weitere Tasten (Ansagen, Licht, Autopilot, Türen links/rechts, Anzeigen aus), Pause |
| Zurück-Geste | Pause; im Hauptmenü App verlassen |

Im Rundgang *Haltestellen* geht es links mit dem Joystick (weit ziehen = schneller), rechts wischend zum Umsehen.
Der Hebel lässt sich unter *Einstellungen* auf die linke Seite legen.

### Bedienung am PC

| Taste | Funktion |
|---|---|
| W / S oder ↑ / ↓ | Fahr-/Bremshebel vor / zurück: antippen = eine Raste (10 %), halten = stufenlos, rastet bei null ein |
| X / B | Hebel auf Rollen / volle Betriebsbremse |
| Leertaste | Gefahrenbremsung |
| T | Türen auf der Bahnsteigseite öffnen und schließen (Q / E: gezielt links / rechts) |
| K / H / L | Glocke / Horn / Scheinwerfer |
| N / Z / M | Haltestellenansage / „Bitte zurückbleiben“ / „Verzögerung“ |
| 1 2 3 4, C | Führerstand, außen, Fahrgastraum, Strecke; nächste Kamera |
| ← / →, rechte Maustaste, Mausrad | Umsehen, Zoom |
| F1 / F2 / F5 / F11 | Bedienschild auf und zu / Anzeigen / Autopilot / Vollbild |
| P / Esc | Pause / Bedienschild schließen, dann Pause, dann Hauptmenü |

Das Bedienschild lässt sich auch mit der Maus schließen (*✕ Schließen*) und oben über *Bedienung (F1)* wieder öffnen; die Wahl bleibt gespeichert.

Alle Tasten außer 1–4, ↑/↓, Esc und den F-Tasten lassen sich im Hauptmenü unter *Tastatur* umbelegen, die Lautstärken unter *Ton und Bild* einzeln regeln.

**Wenden an den Endhaltestellen:** Die Fahrt endet nicht mehr am Ziel. In Gerlingen fahren die Bahnen über die X-Weiche abwechselnd
auf Gleis 1 und 2 ein, die Anzeige wechselt, und es geht zurück. Am Feuerbach Bahnhof folgt nach dem Aussteigen die Durchsage zur Abstellung,
Zug und Anzeiger zeigen „Nicht einsteigen“; beim Türschluss (T) erklingt erst die Abfahrtsmelodie. Danach bei grünem Signal in die Wendeanlage
fahren und an der Tafel H halten: Der Führerstand wechselt von selbst. Beenden: zweimal Esc.

**Haltestellen ansehen** (Hauptmenü): jede der 15 Haltestellen zu Fuß erkunden, während Züge ein- und ausfahren.
W A S D gehen, Umschalt schneller, Maustaste halten oder ←/→ umsehen, Q anderer Bahnsteig, V Blick von oben,
N / B nächste / vorige Haltestelle, F2 Anzeigen aus, Esc Hauptmenü. Treppen, Rampen und Emporen sind teilweise begehbar.

Ablauf an der Haltestelle: an der Tafel **H** halten, Türen auf der Bahnsteigseite öffnen, Fahrgastwechsel abwarten,
Türen schließen, grünes Fahrtsignal abwarten, abfahren. Punkte gibt es für genaues Halten und
Pünktlichkeit, Abzüge für zu hohe Geschwindigkeit, Gefahrenbremsungen, ausgelassene Halte und überfahrene Haltsignale.

### Woher die Daten stammen

| | Quelle |
|---|---|
| Beide Gleise, Tunnel, Brücken, Bahnsteiglagen, Straßen, Gebäude, Bäume | OpenStreetMap über Overture Maps |
| Geländehöhen | Terrain Tiles (AWS Open Data) |
| Fahrzeugmaße, 4 × 222 kW | veröffentlichte Werte der Baureihe DT 8 |

**Google Earth** ist keine Datenquelle: Die Nutzungsbedingungen verbieten es, Geodaten daraus zu entnehmen und weiterzugeben.
`packaging/u6-strecke.kml` (installiert unter `/usr/share/doc/u6-stadtbahnsimulator/`) enthält Gleise und Haltestellen des Spiels
und lässt sich in Google Earth öffnen, um die Lage mit dem Luftbild zu vergleichen.

**Angenommen statt belegt** sind: zulässige Geschwindigkeiten (aus Bogenradien berechnet), Signalstandorte, Fahrplan,
Tunneltiefen, Fahrzeugmasse, Beschleunigungen, Fassaden und Aussehen des Führerstands.
Bei Breitwiesen, Sportpark Feuerbach und Gerlingen fehlen Bahnsteige in den Kartendaten; ihre Lage folgt den Haltepunkten.
Fahrzeug, Innenraum, Haltestellen und das Empfangsgebäude Feuerbach sind nach Fotos frei nachgebaut; die Fotos selbst sind nicht enthalten.
Auf den Stadtbahn-Schildern angenommen: U13 ab Pfostenwäldle (Richtung Hedelfingen), U16 ab Giebel (Richtung Fellbach) die Tarifzonen, die Zwischenziele
(„über …“) und die genauen Farbtöne. Die X-Weiche vor Gerlingen fasst die beiden dort eingetragenen einfachen Gleiswechsel zusammen. Jingle und Abfahrtsmelodie sind eigene
Kompositionen. Gleis 3 und der Bussteig in Giebel, das Wendegleis am Pfostenwäldle sowie Umrisse, Treppen und Rampen von Gerlingen,
Löwen-Markt und Föhrich folgen OpenStreetMap; Höhen und Einzelmaße sind geschätzt. Am Wilhelm-Geiger-Platz stammt die Lage von Treppe, Aufzügen und Dächern aus OpenStreetMap, die Maße sind geschätzt.

Die Ansagen folgen dem Aufbau der SSB-Ansagen (Name, Umstieg, „Bitte links aussteigen“ nur bei Ausstieg links, eigene Texte an beiden Endhaltestellen,
am Feuerbach Bahnhof zusätzlich auf Englisch), gesprochen von
einer freien Computerstimme, nicht von der Originalstimme. Alle Geräusche sind synthetisch. Eigene Aufnahmen, an denen man die Rechte hat,
ersetzen einzelne Ansagen, wenn sie als `ans_<halt>.ogg` oder `.wav` in `~/.local/share/u6-stadtbahnsimulator/ansagen/` liegen;
die Schlüssel stehen in `game/data/ansagen.json`.

### Selbst bauen

    sudo dnf install python3 curl unzip rpm-build
    tools/build.sh            # Welt, Tests, RPM: dist/*.rpm
    tools/build.sh apk        # danach die Android-Fassung: dist/*.apk (Java 17+, Android-SDK in ANDROID_HOME)

Die APK wird mit einem eigenen Schlüssel signiert, der nicht im Repository liegt. Ein Update lässt sich nur über eine
vorhandene Installation legen, wenn es denselben Schlüssel trägt (Ablage und Umgebungsvariablen: siehe `tools/build.sh`).
Am PC zeigt `godot --path game -- --touch` die Touch-Fassung, die Maus ersetzt dabei den Finger.

| Pfad | Inhalt |
|---|---|
| `geodata/` | Kartenausschnitt und Höhenkacheln |
| `tools/` | Trassierung, Weltgenerator, Audioerzeugung, Build |
| `game/` | Godot-4.5-Projekt (`scripts/sim.gd` Fahrdynamik, `traffic.gd` Zugbetrieb und Wenden, `dt8.gd` Fahrzeugmodell, `world.gd` Umgebung, `stations.gd` Haltestellen, `bau.gd` mit `gerlingen.gd` usw. die eigens nachgebauten, `walk.gd` Rundgang, `touch.gd`, `pad.gd` und `*_touch.gd` Bedienung auf Handy und Tablet) |
| `packaging/` | RPM-Spec, Startmenüeintrag, Lizenzen |

`u6-stadtbahnsimulator --headless -- --selftest` fährt beide Richtungen im Zeitraffer ab und prüft Halte, Ansagen und
Schutzfunktionen; `tools/keytest.gd` und `tools/touchtest.gd` prüfen Tastatur und Fingerbedienung. Das Spiel öffnet keine Netzwerkverbindungen und startet keine anderen Programme.
Lizenzen: [packaging/LIZENZEN.md](packaging/LIZENZEN.md).
