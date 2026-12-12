# AutoStartTV

<img src="docs/logo.png" width="96" alt="Logo">

Android-TV-App, die nach dem Einschalten des Fernsehers automatisch eine gewählte App öffnet.
Sprachen: Deutsch und Englisch (folgt der Systemsprache).

Gestaltung im Swiss Style, dunkel: Schwarz, Weiß, ein grüner Akzent, Grotesk-Schrift (Inter), klares Raster.
Das Layout passt sich an: zwei Spalten auf Fernsehern und im Querformat,
eine Spalte im Hochformat. Bedienbar mit Fernbedienung und Touch.

<img src="docs/screenshot-tv.png" width="560" alt="AutoStartTV auf dem Fernseher">
<img src="docs/screenshot-phone.png" width="200" alt="AutoStartTV auf dem Handy">

## Bedienung

1. AutoStartTV öffnen.
2. **App** wählen und die gewünschte App auswählen.
3. **Autostart** steht dann auf *Ein* (umschalten mit OK).
4. **Einstellungen →** öffnen (grün hervorgehoben, solange etwas fehlt):
   - **Verzögerung** einstellen – empfohlen 5–10 Sekunden, damit die Startseite des Sticks
     die gewünschte App nicht wieder überdeckt,
   - **Nach Standby öffnen** einschalten (auf Fernsehern schon an),
   - „Über anderen Apps einblenden“ erteilen.

### Wann öffnet sich die App?

- **Nach einem Neustart** des Geräts. AutoStartTV reagiert dabei schon auf die frühe
  Startmeldung von Android (`LOCKED_BOOT_COMPLETED`), die viel früher ankommt als die
  normale. Trifft die normale Meldung später ein, holt AutoStartTV die App noch einmal
  nach vorn, falls die Startseite des Sticks sie überdeckt hat.
- **Nach dem Einschalten aus dem Standby** (Option *Nach Standby öffnen*).
  Die meisten TV-Sticks fahren beim Ausschalten nicht herunter, sondern gehen in den Standby.
  Ein kleiner Hintergrunddienst bemerkt das Einschalten und öffnet dann die App.

Sicherung: Startet das Gerät zweimal hintereinander kurz nach dem Öffnen der App neu
(innerhalb von 3 Minuten), setzt AutoStartTV beim nächsten Start einmal aus. So kann
eine Ziel-App das Gerät nie am Hochfahren hindern.

Wichtig: AutoStartTV nach der Installation **einmal öffnen** – vorher führt Android
den Autostart nicht aus. Ab Android 10 ist außerdem „Über anderen Apps einblenden“
nötig, weil Apps aus dem Hintergrund sonst keine anderen Apps öffnen dürfen.

Feedback: **Feedback ↗** öffnet die E-Mail-App an feedback@maltethier.de mit dem Betreff „Feedback AutoStartTV“.
   Ab Android 10 darf eine App nur mit dieser Berechtigung andere Apps im Hintergrund starten.
   Hat der Fernseher dafür keine Einstellung, per Computer:
   ```
   adb shell appops set de.autostarttv SYSTEM_ALERT_WINDOW allow
   ```
6. Mit **Test** prüfen, ob die App startet.

Hilfe: https://maltethier.de/autostarttv/Help.html  
Impressum: https://maltethier.de/impressum.html

## Bauen

```
./gradlew assembleRelease
```
Die APK liegt danach unter `app/build/outputs/apk/release/` und heißt
`AutoStartTV_<JJJJMMTT><Versionsnummer>-<Zwischennummer>.apk`,
z. B. `AutoStartTV_202611261-3.apk` (gebaut am 26.11.2026, Version 1.3).
Die Version wird in `app/build.gradle.kts` über `versionMajor` und `versionMinor` gesetzt.
Bei jedem Push baut GitHub Actions die APK automatisch (Reiter *Actions* → Artefakt *AutoStartTV*).

Installation auf dem Fernseher z. B. per `adb install AutoStartTV_202611261-3.apk`.

---

# AutoStartTV (English)

Android TV app that automatically opens a chosen app after the TV has booted.
Choose the app, enable autostart, optionally set a delay, and grant the
"Display over other apps" permission (required on Android 10+).

## Lizenzen

Schrift Inter: SIL Open Font License 1.1, siehe `LICENSE-Inter.txt`.
