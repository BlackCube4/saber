# Finns Anpassungen an Saber

Persönlicher Patch-Satz auf Basis von Upstream-Commit `5c4cdc7` (22.10.2026).
Saber steht unter GPL-3.0, Änderungen sind also ausdrücklich erlaubt.

## 1. Schriftart für getippten Text wählbar

Vorher war die Schrift für getippten Text hart auf `Neucha` gesetzt
(eine Handschrift-Imitation).

- **neu** `packages/sbn/lib/canvas_text_font.dart` — Enum `CanvasTextFont` mit
  den mitgelieferten Fonts (Neucha, Dekko, Atkinson Hyperlegible, Fira Mono)
  und `system` für die Plattform-Schrift.
- `packages/sbn/lib/quill_styles.dart` — `SaberQuillStyles.get()` nimmt jetzt
  einen `font`-Parameter; dieser steckt auch im Cache-Key `_ArgRecord`,
  damit ein Wechsel sofort greift. Code-Blöcke bleiben absichtlich monospace.
- `lib/data/prefs.dart` — neue Einstellung `canvasTextFont`.
- `lib/components/canvas/inner_canvas.dart` — gibt die Einstellung weiter.

**JetBrains Mono** ist zusätzlich mitgeliefert (OFL, Variable Font mit
wght-Achse 100–900). Sie steht in der Auswahl ganz unten, weil
`CanvasTextFont` über den Enum-Index gespeichert wird — ein Einsortieren
in die Mitte würde gespeicherte Einstellungen stillschweigend verschieben.

Weitere Schrift hinzufügen: TTF unter `assets/google_fonts/<Name>/` ablegen,
in `pubspec.yaml` unter `fonts:` eintragen (Achtung: die Asset-Einträge
gehören unter die *richtige* `family`), Lizenzdatei in `lib/main.dart`
registrieren, Enum-Wert in `canvas_text_font.dart` **anhängen** und den
Namen in `test/fonts_test.dart` ergänzen, dann
`flutter test --update-goldens test/fonts_test.dart`.

## 2. Hintergrundmuster anpassbar

**Wichtig zur Farbe:** Das Muster wurde früher in der `primary`-Farbe des
Themes gezeichnet. Vorschaubilder und PDF-Exporte laufen aber durch
`EditorExporterTheme`, das bewusst ein eigenes, gerätunabhängiges Farbschema
setzt — und dieses liefert trotz `ColorScheme.light(primary: Colors.blue)`
in Wahrheit Material 3s Standard-Lila. Im Editor sah man also die
Akzentfarbe, in der Vorschau ein Lila, das niemand gewählt hatte. Das Muster
hat deshalb jetzt **feste Standardfarben** (`CanvasBackgroundPainter
.defaultPrimaryColor`), damit Editor, Vorschau und Export übereinstimmen;
wer eine andere Farbe will, stellt sie ein.

Vorher kam die Musterfarbe aus der Akzentfarbe der App, bei fest
einprogrammierten 20 % Deckkraft.

- `lib/data/prefs.dart` — `backgroundPatternColor`,
  `backgroundPatternSecondaryColor` (beide `null` = Akzentfarbe wie bisher),
  `backgroundPatternOpacity` (Prozent, Standard 20).
- `lib/components/canvas/_canvas_background_painter.dart` — neuer Parameter
  `patternOpacity` statt der festen 0.2; die Vorschau bleibt bei 0.5.
- `lib/components/canvas/inner_canvas.dart` — benutzt die Einstellungen,
  mit Fallback auf das Farbschema.
- `lib/components/canvas/canvas_background_preview.dart` — die Muster-Vorschauen
  in der Seitenauswahl zeigen dieselben Farben.

Dazu `backgroundPatternFillTopMargin`: Normalerweise beginnt jedes Muster
zwei Zeilenhöhen unterhalb des Seitenrands, oben bleibt also ein leerer
Streifen. Mit der Option startet das Muster eine Zeilenhöhe weiter oben —
die vorhandenen Linien behalten ihre Position, es kommt nur eine dazu, damit
ältere Notizen weiter auf dem Raster sitzen. Beim Karo-Muster laufen die
senkrechten Linien dann bis an die Oberkante, sonst stünde dort ein leerer
Streifen über dem Raster. Noten-, Tabulatur- und Cornell-Muster bleiben
unberührt, weil deren oberer Bereich Teil des Musters ist.

`_InnerCanvasState` hört jetzt auf diese fünf Einstellungen, damit Änderungen
ohne Neuöffnen der Notiz sichtbar werden.

## 3. Formerkennung komplett neu

Die ursprüngliche Erkennung lief über den $1-Erkenner aus
`one_dollar_unistroke_recognizer`: Er vergleicht den Strich mit fünf
Schablonen (Linie, Rechteck, Kreis, Dreieck, Stern) und liefert dann eine
verzerrte Schablone zurück. Das hatte drei unabhängige Fehler — zu wenige
Rohpunkte wurden gar nicht erkannt, Kanten liefen beim Zeichnen spitz zu,
und die Figur saß verschoben und verdreht.

`lib/data/tools/shape_fitting.dart` entscheidet jetzt rein geometrisch:

- **Ecken** findet `detectCorners`, indem es die Richtung vor und nach
  jedem Punkt vergleicht; über 30° Knick gilt als Ecke. Daraus wird ein
  n-Eck mit beliebig vielen Ecken, offen oder geschlossen.
- **Kein Knick, offen und gerade** → Linie zwischen Anfang und Ende.
- **Kein Knick, geschlossen** → Kreis, mit der bisherigen Formel
  (Mittelpunkt der Bounding-Box, Radius = (Breite + Höhe) / 4).
- **Sonst** bleibt der Strich, wie er gezeichnet wurde. `fitError` misst
  dafür, wie weit der Strich von der gefundenen Form abweicht, damit aus
  einem Gekritzel kein Zufalls-Polygon wird.

`regularize` richtet Kanten innerhalb von 8° exakt waagerecht oder
senkrecht aus und rastet Ecken innerhalb von 30 % einer Rasterzelle aufs
Raster. Beides zusammen über eine Union-Find-Struktur, damit das Einrasten
eine ausgerichtete Kante nicht wieder zerstört.

`ShapePen.densifyPolygon` setzt zusätzlich Punkte entlang der Kanten:
perfect_freehand lässt die Strichbreite entarten, wenn Punkte sehr weit
auseinanderliegen — daher die spitz zulaufende Kante.

Die Rasterweite kommt über `ShapePen.gridSize`, das der Editor beim
Strichbeginn aus `coreInfo.lineHeight` setzt. Die Vorschau während des
Zeichnens benutzt dieselbe Entscheidung, zeigt also genau das, was beim
Loslassen entsteht.

Der $1-Erkenner wird vom Form-Stift nicht mehr benutzt. `detectShape()` in
`_stroke.dart` und die beiden Überschreibungen in `_circle_stroke.dart` und
`_rectangle_stroke.dart` sind deshalb entfallen — damit hängt im ganzen
Projekt nur noch `isStraightLine()` am Erkenner, für das automatische
Geradeziehen.

## 4. Getippter Text richtet sich am Muster aus

Getippter Text begann immer eine halbe Zeilenhöhe vom linken Rand — also
mitten in der ersten Karo-Spalte und links von der Randlinie der
Ränder-Muster. `InnerCanvas.quillPadding` berechnet den Einzug jetzt aus
dem Muster: eine volle Zeilenhöhe bei Karo und Punkten (exakt ein Kästchen
frei), knapp hinter der Randlinie bei den Ränder-Mustern, spiegelverkehrt
bei der Rechts-nach-links-Variante. Übrige Muster unverändert.

`test/canvas_text_inset_test.dart` prüft den Einzug gegen die tatsächliche
Position der Randlinie aus `getPatternElements`, nicht gegen eine fest
eingetippte Zahl.

## 5. Bugfix: Kreuzungen des Hintergrundmusters waren dunkler

Jede Linie des Musters wurde einzeln mit 20 % Deckkraft gezeichnet. Wo sich
zwei Linien kreuzen, mischt sich die Transparenz zweimal — beim karierten
Hintergrund saß deshalb auf jeder Kreuzung ein dunkles Quadrat.

`_canvas_background_painter.dart` zeichnet das Muster jetzt deckend in eine
Transparenzebene (`saveLayer`) und blendet diese als Ganzes ab. Nebenbei
wird für `CanvasBackgroundPattern.none` früh abgebrochen, was die Ebene auf
leeren Seiten spart. Ebenfalls ein Upstream-Kandidat.

## 6. Bugfix: Farbwähler schrieb immer in die Akzentfarbe

`lib/components/settings/settings_color.dart` setzte in `onColorChanged`
fest `stows.accentColor.value` statt `pref.value` — jede weitere
Farbeinstellung hätte beim Ziehen am Farbrad die Akzentfarbe verändert.
Das ist ein echter Upstream-Bug (fiel nicht auf, weil es bisher nur eine
Farbeinstellung gab) und wäre als Pull Request sinnvoll.

## 7. Oberfläche

`lib/pages/home/settings.dart` — vier neue Einträge unter „Darstellung".
Die Beschriftungen sind **direkt auf Deutsch eingetragen**, nicht über das
i18n-System (slang). Für einen Upstream-PR müssten sie als Übersetzungs-
schlüssel in `lib/i18n/` wandern und englisch sein.

## 8. Ausschneiden, Einfügen und Verschieben zwischen Seiten

Saber konnte eine Auswahl nur duplizieren oder löschen — es gab gar keine
Zwischenablage, und das vorhandene `paste()` holte ausschließlich Bilder aus
der System-Zwischenablage.

`lib/data/editor/editor_clipboard.dart` ist Sabers eigene Ablage: Sie nimmt
beim Schreiben **Kopien** der Striche und Bilder auf, behält sie nach dem
Einfügen und hängt sie beim Lesen auf die Zielseite um (`pageIndex`, `page`,
neue Bild-Id). Genau dadurch lassen sich Elemente zwischen Seiten bewegen:
ausschneiden, Seite wechseln, einfügen.

Strg+V bevorzugt diese Ablage und fällt auf die System-Zwischenablage
zurück, wenn sie leer ist. Beide Aktionen hängen an der Undo-Historie.

## 9. Seite drehen

`EditorPage.size` ist jetzt veränderbar, `rotate()` tauscht Breite und Höhe.
Die Seitengröße stand ohnehin schon pro Seite im Dateiformat (`'w'`, `'h'`),
es war also kein Formateingriff nötig. Inhalte behalten ihre Koordinaten —
Bilder und Text haben keine eigene Ausrichtung, die mitgedreht werden
könnte. Da Drehen seine eigene Umkehrung ist, besteht das Undo schlicht aus
einem erneuten Aufruf.

## 10. Textleiste ausgedünnt

Inline-Code, Code-Block, Hoch- und Tiefstellen sind ausgeblendet
(`showInlineCode` und Geschwister in der `QuillSimpleToolbarConfig`). Das
sind Überbleibsel aus Quills Markdown-Herkunft.

## 11. Überall auf der Seite tippen, Tabstopps

`lib/data/editor/saber_quill_controller.dart` und
`lib/data/editor/text_padding.dart`: ein Tippen auf eine leere Stelle
füllt die Zeilen bis dorthin mit Leerzeilen auf, und Text weiter unten
bleibt liegen, wo er liegt. Tab setzt einen eigenen Knoten in die Zeile
(`lib/components/canvas/quill/tab_embed.dart`), keine Leerzeichen und
keinen Absatz-Einzug.

## 12. Sprachnotizen

`lib/components/canvas/quill/audio_embed.dart`,
`audio_player_chip.dart`, `lib/data/editor/voice_notes.dart`,
`voice_note_length.dart`, `lib/components/editor/recording_banner.dart`.
Neue Abhängigkeiten: `record` und `audioplayers`. Unter
`third_party/audioplayers_linux` liegt eine gepatchte Fassung des
Linux-Plugins, eingehängt über `dependency_overrides`.

## 13. Tabellen

`lib/components/canvas/quill/table_data.dart`, `table_block.dart`,
`table_embed.dart`, dazu `grid_lines.dart` und `delta_json.dart`.
Spalten in ganzen Rasterkästchen, Zeilenhöhen auf Kästchen gerundet.

## 14. Bilder stapeln

`EditorPage.restackImage` plus zwei Knöpfe in
`lib/components/toolbar/image_bar.dart` und zwei neue Einträge im
Verlauf (`imageForward`, `imageBackward`).

Zum Aufbau der Punkte 11 bis 14 und zu den Fallen dabei: `STAND.md`.

## Bauen

Flutter liegt als Submodul im Projekt (`submodules/flutter`, Version 3.47.7),
es ist also nichts systemweit installiert. Wichtig: nach einem flachen Klon
fehlen die Git-Tags, dann meldet sich Flutter als `0.0.0-unknown` und die
Abhängigkeiten lassen sich nicht auflösen. Fix:

    git -C submodules/flutter fetch --depth 1 origin tag 3.47.7

Build (benötigt `cmake`):

    export PUB_CACHE="$PWD/.pub-cache"
    ./submodules/flutter/bin/flutter pub get
    ./submodules/flutter/bin/flutter build linux --release

## Android-APK bauen

Einmalige Voraussetzungen (alle erledigt): Android-SDK in `~/Android/Sdk`
(Platform 37.0, Build-Tools 37.0.0, Platform-Tools, NDK 28.2.13676358),
`jdk21-openjdk` (Gradle 9.5 läuft nicht auf JDK 27!), `rustup` mit der
gepinnten Toolchain 1.97.1 und den Android-Targets. Flutter zeigt per
`flutter config --jdk-dir /usr/lib/jvm/java-21-openjdk` auf das JDK 21.

    export PUB_CACHE="$PWD/.pub-cache"
    export ANDROID_HOME="$HOME/Android/Sdk"
    ./submodules/flutter/bin/flutter build apk --release --split-per-abi

Signiert wird mit dem eigenen Schlüssel aus `android/key.properties`
(zeigt auf `~/.local/share/saber-signing/finn-saber.jks`), nicht mit dem
öffentlichen `fallback-key.jks` aus dem Repo. **Keystore und
key.properties nicht verlieren** — ohne sie lässt sich keine APK mehr
als Update über die vorhandene Installation legen.

Signatur prüfen:

    ~/Android/Sdk/build-tools/37.0.0/apksigner verify --print-certs \
      build/app/outputs/flutter-apk/app-arm64-v8a-release.apk

Stolperfallen, die hier aufgetreten sind:
- Der `sdkmanager` kann beim NDK-Download ohne Timeout hängen bleiben.
  Prozess beenden, `~/Android/Sdk/.temp` löschen, neu starten.
- Gradle kann beim ersten Lauf `org.gradle.kotlin.kotlin-dsl` nicht
  auflösen, obwohl das Artefakt existiert. Einfach nochmal bauen.

## Auf eine neuere Saber-Version umziehen

    git stash            # eigene Änderungen beiseite
    git pull
    git stash pop        # Konflikte in den oben genannten Dateien lösen

Sauberer wäre ein eigener Branch mit Commit und `git rebase` auf den
Upstream-Stand.
