# AutoStartTV

## U6 Stadtbahnsimulator

Fahrsimulator für die Stuttgarter Stadtbahnlinie **U6 zwischen Gerlingen und Feuerbach Bahnhof** mit dem
Fahrzeug **DT 8.4**, für Fedora Linux (x86_64). Kein offizielles Produkt der Stuttgarter Straßenbahnen AG.

### Installieren

    sudo dnf install ./u6-stadtbahnsimulator-1.0.0-1.x86_64.rpm
    u6-stadtbahnsimulator

Bitte `dnf` verwenden: Das Paket ist nicht signiert, neuere Fedora-Versionen lehnen es mit `rpm -i` ab.
Danach liegt das Spiel auch im Anwendungsmenü. Entfernen: `sudo dnf remove u6-stadtbahnsimulator`.
Nötig ist eine Grafikkarte mit OpenGL 3.3. Läuft es ruckelig: im Hauptmenü *Grafik → Niedrig*.

### Bedienung

| Taste | Funktion |
|---|---|
| W / S | Fahr-/Bremshebel vor / zurück |
| X | Hebel auf Rollen |
| Leertaste | Gefahrenbremsung |
| Q / E | Türen links / rechts öffnen und schließen |
| K / H | Glocke / Horn |
| N / M | Ansage wiederholen / Durchsage „Verzögerung“ |
| L | Scheinwerfer |
| C | Kamera: Führerstand, außen, Fahrgastraum, Strecke |
| Rechte Maustaste, Mausrad | Umsehen, Zoom |
| F1 / F2 / F5 / F11 | Hilfe / Anzeigen / Autopilot / Vollbild |
| P / Esc | Pause / Hauptmenü |

Ablauf an der Haltestelle: an der Tafel **H** halten, Türen auf der Bahnsteigseite öffnen, Fahrgastwechsel abwarten,
Türen schließen, Fahrtsignal (senkrechter Balken, im Tunnel grün) abwarten, abfahren. Punkte gibt es für genaues Halten und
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
Tunneltiefen, Fahrzeugmasse, Beschleunigungen, Fassaden, Aussehen von Führerstand und Innenraum sowie der Wortlaut der Ansagen.
Bei Breitwiesen, Sportpark Feuerbach und Gerlingen fehlen Bahnsteige in den Kartendaten; ihre Lage folgt den Haltepunkten.
Die Ansagen spricht eine freie Computerstimme, nicht die Originalstimme der SSB; alle Geräusche sind synthetisch.

### Selbst bauen

    sudo dnf install python3 curl unzip rpm-build
    tools/build.sh            # Ergebnis: dist/*.rpm

| Pfad | Inhalt |
|---|---|
| `geodata/` | Kartenausschnitt und Höhenkacheln |
| `tools/` | Trassierung, Weltgenerator, Audioerzeugung, Build |
| `game/` | Godot-4.5-Projekt (`scripts/sim.gd` Fahrdynamik, `dt8.gd` Fahrzeugmodell, `world.gd` Umgebung) |
| `packaging/` | RPM-Spec, Startmenüeintrag, Lizenzen |

`u6-stadtbahnsimulator --headless -- --selftest` fährt beide Richtungen im Zeitraffer ab und prüft Halte, Ansagen und
Schutzfunktionen. Lizenzen: [packaging/LIZENZEN.md](packaging/LIZENZEN.md).
