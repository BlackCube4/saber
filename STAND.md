# Saber-Fork — Stand und Einstieg

Für dich in einem halben Jahr. Was das hier ist, was dazugekommen ist,
wie man es wieder zum Laufen bringt und wo es weitergeht.

Stand: 26.10.2026.

---

## 1. Was Saber ist und was dieser Ordner ist

**Saber** ist eine quelloffene Notiz-App in Flutter (GPL-3.0), gebaut
fürs Mitschreiben mit dem Stift: Seiten mit Hintergrundmuster, Striche
mit Druckstärke, Bilder, PDF-Import, Synchronisierung über Nextcloud.
Sie läuft auf Linux, Windows, macOS, Android und iOS.

Dieser Ordner ist **dein Fork**, abgezweigt von Upstream-Commit
`5c4cdc7` (22.10.2026). Du schreibst damit Uni-Mitschriften auf dem
Android-Tablet mit Stift; der Rechner ist zum Bauen und Nacharbeiten.

Was du daran geändert hast, steht in zwei Dateien:

- **`ANPASSUNGEN.md`** — die einzelnen Änderungen, Datei für Datei.
  Dort steht auch, wie man auf eine neuere Saber-Version umzieht.
- **diese Datei** — der Überblick: Aufbau, Fallen, offene Punkte.

Beide sind nur für uns. Vor einem Pull Request an Upstream müssten sie
raus.

---

## 2. In fünf Minuten wieder arbeitsfähig

Flutter liegt als Submodul im Projekt (`submodules/flutter`, 3.47.7).
Es ist **nichts systemweit installiert**, und das SDK muss im PATH
liegen, sonst scheitert `version_test`, weil es `dart` in einer Shell
aufruft:

```bash
cd ~/Dokumente/Claude/saber && PATH="$PWD/submodules/flutter/bin:$PATH" flutter test
```

Linux bauen (schnell, zum Ausprobieren):

```bash
cd ~/Dokumente/Claude/saber && PATH="$PWD/submodules/flutter/bin:$PATH" flutter build linux --release
```

Android-APK: siehe `ANPASSUNGEN.md`, Abschnitt „Android-APK bauen" —
dort stehen JDK-Version, Signaturschlüssel und die Stolperfallen.

**Drei Fallen beim Wiedereinstieg:**

- Nach einem flachen Klon fehlen Flutters Git-Tags, dann meldet es sich
  als `0.0.0-unknown`: `git -C submodules/flutter fetch --depth 1 origin tag 3.47.7`
- Die Apple-Schriften für die Golden-Tests liegen im Pub-Cache. Fehlen
  sie, scheitern rund zwölf Tests: `dart run golden_screenshot:download_apple_fonts`
- `dart format lib` formatiert `lib/pages/home/settings.dart` jedes Mal
  um, ohne dass sich etwas geändert hätte (andere Formatter-Version).
  Vor dem Commit: `git checkout -- lib/pages/home/settings.dart`

Docker ist installiert; `./test.sh` wäre der Weg, falls du je exakt die
CI-Umgebung brauchst.

---

## 3. Was dazugekommen ist

Deine Wunschliste ist abgearbeitet. Die größeren Stücke, mit dem Commit
dazu:

| Was | Commit |
|---|---|
| Überall auf der Seite tippen | `13b498f4` |
| Bilder beschneiden, Bildoptionen in der Leiste | `1bbb2e09` |
| Malen endet am Seitenrand | `f48e71ba` |
| Textmarker liegt über der Tinte | `508464e5` |
| Vier weitere Schriften | `4a227b70` |
| Tab rückt bis zum nächsten Kästchen ein | `0b3412e9` |
| Hintergrundmuster pro Seite | `29b23efa` |
| Sprachnotizen | `471fa667` |
| Tabellen, Bilder stapeln | dieser Commit |

Die älteren Punkte (Formerkennung, Seite drehen, Ausschneiden zwischen
Seiten, Farbwähler, Textleiste) stehen in `ANPASSUNGEN.md`.

---

## 4. Wie die neuen Teile gebaut sind

Alles Getippte lebt in **Quill**, dem Texteditor, den Saber benutzt.
Ein Dokument ist dort eine Folge von Zeilen; was kein Text ist, ist ein
**Embed** — ein Fremdkörper in der Zeile. Tabstopp, Sprachnotiz und
Tabelle sind je ein Embed, und sie liegen alle unter
`lib/components/canvas/quill/`.

### Das Raster

Der Kern, an dem sich alles ausrichtet: Eine Textzeile ist **genau ein
Kästchen** hoch (Schriftgröße 0,7 × Kästchen, Zeilenhöhe 1/0,7). Der
Seitenrand oben ist 1,2 Kästchen, die Rasterlinien liegen auf
Vielfachen der Kästchengröße — die Linie eines Textes liegt also
**0,8 Kästchen unter der Oberkante seiner Zeile**, immer, unabhängig
von der Schrift. Diese Zahl rechnet `grid_lines.dart` aus, und sowohl
der Sprachnotiz-Abspieler als auch die Tabelle hängen sich daran.

Was ich dabei dreimal falsch gemacht habe und was deshalb in den Tests
festgehalten ist:

- **Mit echten Schriften messen.** Die Schrift, mit der Widget-Tests
  standardmäßig rechnen, hat Metriken, die keine echte Schrift teilt.
  Ein grüner Test mit ihr sagt nichts.
- **Die gezeichnete Tinte messen, nicht die Kiste.** Beim Tabstopp war
  die Kiste richtig und die Schrift trotzdem drei Pixel zu tief. Der
  Test rendert die Zeile und tastet ab, wo Farbe liegt.
- Von den sechs Ausrichtungen eines Embeds in einer Zeile ist
  **`aboveBaseline` die einzige**, die nicht von den Metriken der
  gerade gewählten Schrift abhängt.

### Tabellen

`table_data.dart` ist das Modell und zugleich eine **Sicht auf die Map,
die das Dokument hält** — Tippen in einer Zelle ändert sie an Ort und
Stelle. Das ist Absicht: ginge es über das Dokument, wäre jeder
Tastendruck eine Änderung der ganzen Zeile und die Textfelder würden
unter dem Cursor neu gebaut. Der Preis: **Rückgängig greift innerhalb
einer Zelle nicht.**

`table_block.dart` ist die Darstellung. Zwei Dinge sind wichtig:

- Eine Tabelle hat **ein einziges Textfeld**, das sie der Zelle leiht,
  in der gerade geschrieben wird. Alle anderen Zellen sind schlichter
  Text. Das war die größte Verbesserung an der Geschwindigkeit
  (Abschnitt 6) und räumt zugleich den meisten Streit mit dem Editor
  ab.
- Zeilenhöhen rasten auf **ganze Kästchen** ein; ein umbrechender Text
  macht die Zeile um ein ganzes Kästchen höher, nicht um die Texthöhe.
  Dieselbe Rechnung gibt es zweimal — einmal beim Zeichnen
  (`_RowOnTheGrid`), einmal ohne Layout für den Editor
  (`TableData.heightInCells`). Ein Test hält beide gegeneinander;
  laufen sie auseinander, verschiebt sich alles unter der Tabelle.

### Warum ein Textfeld im Editor so viel Ärger macht

Diese drei Lektionen haben die meiste Zeit gekostet, und sie gelten für
jedes künftige Embed, das Eingaben annimmt:

1. **Fokus.** Eine Zelle sitzt in den Widgets des Editors, ihr Fokus
   hinge also unter seinem — und der Editor hält sich für fokussiert,
   solange irgendetwas unter ihm fokussiert ist. Er zeichnete dann
   seinen eigenen Cursor, hielt die Tastatur offen und schob seinen
   Text in die Zelle. Die Zellen hängen ihren Fokus deshalb
   **außerhalb** des Editors ein (`InnerCanvas._tableFocusParent`).
2. **Tastenbefehle.** Flutter erlaubt es, die Tastenbefehle eines
   Textfelds von außen zu übernehmen; der Editor tut das für sich
   selbst. Backspace in einer Zelle landete deshalb bei ihm und
   überschrieb die Zelle mit dem Dokumenttext. `_TheFieldsOwn` in
   `table_block.dart` gibt sie der Zelle zurück. Die beiden senkrechten
   Pfeiltasten lassen sich nicht zurückgeben (Flutter deklariert die
   Aktion breiter als die Taste) — die beantwortet die Tabelle selbst.
3. **Ein Feld, das umzieht, braucht einen neuen Fokusknoten.** Sonst
   wird es fertig fokussiert gebaut, hängt sich nie an die Tastatur und
   schluckt alles Getippte.

### Sprachnotizen

Aufnahme über `record`, Wiedergabe über `audioplayers`. Die Aufnahme
liegt als numerierter Anhang neben der Notiz, wie ein Bild; im Text
steht nur die Nummer. Zwei Dinge, die nicht offensichtlich sind:

- Die **Länge** wird aus dem MP4-Container gelesen
  (`voice_note_length.dart`), nicht vom Abspieler erfragt: sonst müsste
  für jede Sprachnotiz eine Tonpipeline aufgehen, auch in den
  Seitenvorschauen.
- `setReleaseMode(ReleaseMode.stop)` ist **nicht optional**. Der
  Standard gibt die Aufnahme am Ende frei, und danach läuft jeder
  Aufruf ins Leere — ohne Fehler, ohne Log. Das war der Grund, warum
  sich eine Aufnahme nur einmal abspielen ließ.
- Unter `third_party/audioplayers_linux` liegt eine gepatchte Fassung
  des Linux-Plugins (`scaletempo` in der GStreamer-Kette), sonst steigt
  beim schnelleren Abspielen die Tonhöhe. Begründung liegt daneben.

### Dateiformat

Alles Getippte landet als Quill-Delta im `.sbn2` (BSON). Zwei Fallen,
beide schon eingetreten:

- Was aus einer Datei zurückkommt, ist **nach `dynamic` typisiert**.
  Quill verweigert das rundweg. `delta_json.dart` typisiert das Delta
  beim Laden durchgehend um; ein Test hält fest, dass Quill es ohne
  diese Umschreibung tatsächlich wirft.
- Notizen mit Tabstopps, Sprachnotizen oder Tabellen öffnen sich in
  einem **unveränderten Saber nicht richtig** — es sind eigene
  Knotentypen.

---

## 5. Was Sprachnotizen auf Linux brauchen

Aufnahme und Wiedergabe stützen sich auf Systemprogramme:

- **Aufnahme:** `parecord`, `pactl` (aus `libpulse`) und `ffmpeg`.
- **Wiedergabe:** GStreamer mit `gst-plugins-good` — darin stecken
  `qtdemux` (öffnet den MP4/M4A-Container) und `scaletempo` (hält die
  Tonhöhe). Ohne das Paket nimmt Saber zwar auf, spielt aber nichts ab.

Android, iOS, Windows und macOS brauchen nichts Zusätzliches.

---

## 6. Geschwindigkeit

Gemessen mit einer Seite aus drei Tabellen (je 3×3), 120 Bilder lang
geschoben, in der Testumgebung — Verhältnisse sind aussagekräftig,
absolute Zeiten nicht:

| | vorher | nachher |
|---|---|---|
| Eingabefelder auf der Seite | 27 | **0** |
| Render-Objekte | 851 | **257** |
| Zeit pro Bild | 3,83 ms | **2,49 ms** |

Die Ursache war strukturell: jede Zelle war ein vollwertiges Textfeld.
Jetzt gibt es eines pro Tabelle, geliehen an die Zelle, in der
geschrieben wird.

**Zwei Dinge wurden gemessen und verworfen**, weil die Zahlen sie nicht
hergaben: eine eigene Zeichenfläche (`RepaintBoundary`) um die Tabelle
(langsamer — jede Seite ist bereits eine), und der Umbau des
Sprachnotiz-Widgets von `Material` auf einen einfachen Hintergrund
(kein messbarer Unterschied; behalten, weil es ein Widget weniger ist).

### Was nachgesehen und als erledigt befunden wurde

Drei naheliegende Verdächtige sind in Saber bereits abgeräumt — nachgesehen,
bevor daran gebaut wurde:

- **Striche werden nicht bei jedem Bild neu gezeichnet.**
  `CanvasPainter.shouldRepaint` gibt false zurück, solange sich nichts
  ändert, und jede Seite ist eine eigene Zeichenfläche. Beim Schieben
  wird die fertige Ebene wiederverwendet.
- **Seiten außerhalb des Sichtfelds** werden schon als Platzhalter
  gebaut (`_PagesBuilder` in `canvas_gesture_detector.dart`).
- **Große Bilder** werden beim Einfügen auf `stows.maxImageSize`
  verkleinert (`png_editor_image.dart`), nicht in voller Auflösung
  gehalten.

Der eine Posten, der wirklich dastand, war selbstgemacht: die 27
Textfelder der Tabellen.

### Wie man echte Zahlen bekommt

`lib/data/frame_times.dart` meldet in einer Profile-Version jedes Bild,
das über sein Zeitbudget läuft, aufgeteilt in `build` (was Dart rechnet)
und `raster` (was die Grafikkarte tut). Welche der beiden Hälften über
dem Budget liegt, sagt, wo zu suchen ist.

```bash
cd ~/Dokumente/Claude/saber && PATH="$PWD/submodules/flutter/bin:$PATH" flutter build linux --profile
build/linux/x64/profile/bundle/saber
```

Solange die Bilder schnell genug sind, steht da nichts. Alles andere —
auch die Tabelle oben — ist in einer Testumgebung ohne Grafikkarte
gemessen und taugt nur zum Vergleichen, nicht als absolute Zeit.

Noch offen und klein: das Sprachnotiz-Widget baute beim Abspielen
zehnmal pro Sekunde neu; inzwischen bauen nur noch der Balken und die
Zeit daneben neu.

---

## 7. Bekannte Grenzen

- **Der Cursor auf einer Tabellenzeile** ist so hoch wie die Tabelle.
  Der Editor zeichnet ihn so hoch wie die Zeile, und die Zeile *ist*
  die Tabelle (Quill macht das mit Bildern genauso). Ihn dort
  fernzuhalten wäre ein Verband gewesen und hätte Einrücken und Löschen
  gekostet — bewusst nicht gemacht. Ein eigener, ein Kästchen hoher
  Cursor in der Tabelle wäre der saubere Weg.
- **Tabstopps und automatischer Zeilenumbruch.** Die Breite eines
  Tabstopps wird berechnet, als wäre die Zeile eine einzige
  Bildschirmzeile. Bricht sie von selbst um, sitzt ein Tabstopp
  dahinter falsch.
- **Rückgängig in Tabellenzellen** greift nicht (Abschnitt 4).
- **Bilder liegen über getipptem Text**, aber hinter Strichen. Falls du
  sie auch hinter den Text willst: die Reihenfolge im `Stack` in
  `inner_canvas.dart`.
- **Drei Warnungen beim Beenden** (`Attempted to set message handler on
  an FlBinaryMessenger without an engine`) kommen aus
  `file_selector_linux` und `url_launcher_linux`, eine vierte beim
  Start (`Unable to load from the cursor theme`) aus Flutters
  Linux-Engine, die nach einem Zeiger ohne Namen fragt. Nichts davon
  stammt aus Saber; alle vier sind zurückverfolgt.

---

## 8. Was offen ist

Von deiner Liste nichts mehr. Was sich beim Bauen als nächster
sinnvoller Schritt gezeigt hat:

- Spaltenbreiten **pro Tabelle** sind da, aber es gibt keinen Weg,
  eine Tabelle **über einen Seitenumbruch** zu führen.
- **Formatierung in Zellen** (fett, kursiv) gibt es nicht; Zellen
  halten reinen Text.
- Der **eigene Cursor** für die Tabellenzeile, siehe Abschnitt 7.
- Falls du je upstream beitragen willst: `ANPASSUNGEN.md` listet, was
  dafür aufzuräumen wäre.

---

## 9. Arbeitsweise

- **Erst bestätigen, dann committen** — grüne Tests reichen nicht.
- **Messen statt herleiten.** Jede Vermutung über Layout, Fokus oder
  Geschwindigkeit in diesem Projekt, die ich nicht gemessen habe, war
  falsch. Die Tests in `test/table_in_the_grid_test.dart`,
  `test/tab_in_the_line_test.dart` und `test/voice_note_in_line_test.dart`
  sind so geschrieben, dass sie den Fehler wirklich fangen — jeder
  wurde gegen die alte Fassung geprüft.
- **Keine Verbände.** Lieber die Ursache suchen, auch wenn sie tiefer
  liegt; drei der hartnäckigsten Fehler dieses Patch-Satzes hatten
  dieselbe Wurzel (Abschnitt 4).
- Zum Ausprobieren nur Linux bauen, das spart viel Zeit gegenüber
  Android.
- Die Screenshot-Tests teilen sich Zustand. Golden-Bilder deshalb immer
  aus einem Lauf der **ganzen Datei** erneuern.
