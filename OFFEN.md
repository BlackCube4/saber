# Saber-Fork — Stand und offene Punkte

Stand: 25.10.2026. HEAD = `471fa667`. Alles bestätigt und committet,
der Arbeitsbaum ist sauber.

---

## 1. Erledigt

Deine Wunschliste von der Nacht auf den 24. ist bis auf einen Punkt
abgearbeitet.

| Wunsch | Commit |
|---|---|
| Überall auf der Seite tippen | `13b498f4` |
| Bilder beschneiden | `1bbb2e09` |
| Ausschneiden statt nur Kopieren | `0013ec74` |
| Elemente zwischen Seiten verschieben | `0013ec74` |
| Falsche Hintergrundfarben in Vorschauen | `26510579`, `2c74b9ab` |
| Inline-Code- und Hoch-Tiefstell-Knöpfe entfernen | `6265cd16` |
| Seite um 90° drehen | `6e0d08ab` |
| Markdown-Unterstützung | **verworfen** — passt wie es ist |

Dazu später hinzugekommen und ebenfalls fertig:

| Was | Commit |
|---|---|
| Formen geometrisch erkennen (n-Ecke) | `3565b9e1` |
| Malen endet am Seitenrand | `f48e71ba` |
| Textmarker liegt über der Tinte | `508464e5` |
| Bildoptionen in der Leiste statt im Dialog | `1bbb2e09` |
| Vier weitere Schriften | `4a227b70` |
| Tab rückt bis zum nächsten Kästchen ein | `0b3412e9` |
| Hintergrund pro Seite | `29b23efa` |
| Sprachnotizen | `471fa667` |

---

## 2. Was noch offen ist

| Wunsch | Einschätzung |
|---|---|
| **Echte Tabellen** | Am größten. Quill hat keine brauchbaren Tabellen; das wird ein eigener Knotentyp mit eigener Darstellung und Bedienung. |

---

## 3. Was Sprachnotizen auf Linux brauchen

Aufnahme und Wiedergabe stützen sich auf Systemprogramme, die nicht im
Projekt stecken:

- **Aufnahme:** `parecord`, `pactl` (aus `libpulse`) und `ffmpeg`.
- **Wiedergabe:** GStreamer mit `gst-plugins-good` — darin steckt
  `qtdemux`, der den MP4/M4A-Container öffnet, und `scaletempo`, das
  die Tonhöhe bei schnellerer Wiedergabe hält. Ohne das Paket nimmt
  Saber zwar auf, kann aber nichts abspielen.

Auf Android, iOS, Windows und macOS brauchen beide Pakete nichts
Zusätzliches.

### Gepatchtes `audioplayers_linux`

`third_party/audioplayers_linux` ist die Fassung 4.3.0 von pub.dev mit
einer Änderung, eingehängt über `dependency_overrides`. Upstream spielt
auf Linux schneller ab, indem es die Samples unverändert schneller an
die Soundkarte gibt — die Stimme klingt dann höher. Der Patch hängt
`scaletempo` in die Kette. Nur Linux ist betroffen; alle anderen
Plattformen halten die Tonhöhe von selbst. Details in
`third_party/audioplayers_linux/SABER-PATCH.md`. Sobald upstream das
übernimmt, können Ordner und Override weg.

---

## 3b. Bekannte Grenzen

- **Tabstopps und automatischer Zeilenumbruch.** Die Breite eines
  Tabstopps wird berechnet, als wäre die Zeile eine einzige
  Bildschirmzeile. Bricht sie von selbst um, sitzt ein Tabstopp
  dahinter falsch.
- **Zeilen-Ausgleich und Tabstopps.** Die Messung, die Text weiter
  unten an Ort und Stelle hält, rechnet einen Tabstopp wie ein
  gewöhnliches Zeichen. Bei vielen Tabstopps in einer Zeile kann der
  Umbruch deshalb daneben liegen.
- **Eigener Knotentyp.** Notizen mit Tabstopps und Sprachnotizen öffnen
  sich in einem unveränderten Saber nicht richtig.
- **Drei Warnungen beim Beenden.** `Attempted to set message handler on
  an FlBinaryMessenger without an engine` kommt aus `file_selector_linux`
  (einmal) und `url_launcher_linux` (zweimal): beide räumen ihre
  Pigeon-Kanäle erst ab, wenn die Engine schon weg ist. Beides sind
  Plugins des Flutter-Teams, nichts aus Saber löst es aus, und es stand
  schon vor den Sprachnotizen im Log. Nachgewiesen mit einem Breakpoint
  auf `g_logv`. Still zu bekommen wäre es nur über einen eigenen
  `g_log_set_writer_func` im Linux-Runner — der würde dann aber auch
  echte Warnungen verschlucken.

---

## 4. Womit du Tests laufen lässt

Das SDK muss im PATH liegen, sonst scheitert `version_test`, weil es
`dart` in einer Shell aufruft:

```bash
cd /home/finn/Dokumente/Claude/saber && PATH="$PWD/submodules/flutter/bin:$PATH" ./submodules/flutter/bin/flutter test
```

Dann laufen **alle** Tests grün. Zwei Dinge dazu:

- Die Apple-Schriften liegen einmalig im Pub-Cache. Wird `.pub-cache`
  gelöscht, holt `dart run golden_screenshot:download_apple_fonts` sie
  zurück — sonst scheitern rund zwölf Golden-Tests.
- Die Screenshot-Tests teilen sich Zustand und zeichnen je nachdem
  anders, was vorher lief. Golden-Bilder deshalb immer aus einem Lauf
  der **ganzen Datei** erneuern, nie aus einem einzelnen Test.
- Docker ist installiert; `./test.sh` wäre der Weg, falls du je exakt
  die CI-Umgebung brauchst.

---

## 5. Arbeitsweise

- **Erst bestätigen, dann committen** — grüne Tests reichen nicht.
- **Stiller Fehlschlag bei `audioplayers`.** Das Plugin gibt die
  Aufnahme beim Erreichen des Endes frei (`ReleaseMode.release`, der
  Standard) und läuft danach bei jedem Aufruf in ein `if
  (!_isInitialized) return;` — ohne Fehler, ohne Log. Deshalb ließ sich
  eine Aufnahme nur einmal abspielen. `setReleaseMode(ReleaseMode.stop)`
  behält sie und spult am Ende zurück.
- **Im Editor messen, nicht herleiten.** Wo ein Widget in einer Zeile
  landet, hängt an den Metriken der gewählten Schrift; die Schrift, mit
  der Widget-Tests standardmäßig rechnen, hat eigene. Deshalb laden die
  Tests zu den Sprachnotizen echte Schriftdateien und prüfen mit
  mehreren.
- Zum Testen nur Linux bauen (`flutter build linux --release`), das
  spart viel Zeit gegenüber Android.
- Diese Datei und `ANPASSUNGEN.md` sind nur für uns; vor einem PR raus.
- `dart format lib` formatiert `lib/pages/home/settings.dart` jedes Mal
  um, obwohl dort nichts geändert wurde — die committete Fassung stammt
  aus einer anderen Formatter-Version. Die Änderung gehört in keinen
  Commit, also vorher `git checkout -- lib/pages/home/settings.dart`.
