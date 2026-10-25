# Saber-Fork — Stand und offene Punkte

Stand: 26.10.2026. HEAD = `0b3412e9`. Alles bestätigt und committet,
der Arbeitsbaum ist sauber.

---

## 1. Erledigt

Deine Wunschliste von der Nacht auf den 24. ist bis auf drei Punkte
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

---

## 2. Was noch offen ist

| Wunsch | Einschätzung |
|---|---|
| **Hintergrund pro Seite** | Mittel. `backgroundPattern` hängt heute am ganzen Dokument; es braucht eine Überschreibung pro Seite, im Dateiformat und in der Bedienung. |
| **Sprachnotizen** | Groß. Aufnahme, Ablage als Anhang neben der Notiz, Abspieler auf der Seite. Braucht eine neue Abhängigkeit und Rechte auf Android. |
| **Echte Tabellen** | Am größten. Quill hat keine brauchbaren Tabellen; das wird ein eigener Knotentyp mit eigener Darstellung und Bedienung. |

---

## 3. Bekannte Grenzen

- **Tabstopps und automatischer Zeilenumbruch.** Die Breite eines
  Tabstopps wird berechnet, als wäre die Zeile eine einzige
  Bildschirmzeile. Bricht sie von selbst um, sitzt ein Tabstopp
  dahinter falsch.
- **Zeilen-Ausgleich und Tabstopps.** Die Messung, die Text weiter
  unten an Ort und Stelle hält, rechnet einen Tabstopp wie ein
  gewöhnliches Zeichen. Bei vielen Tabstopps in einer Zeile kann der
  Umbruch deshalb daneben liegen.
- **Eigener Knotentyp.** Notizen mit Tabstopps öffnen sich in einem
  unveränderten Saber nicht richtig.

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
- Zum Testen nur Linux bauen (`flutter build linux --release`), das
  spart viel Zeit gegenüber Android.
- Diese Datei und `ANPASSUNGEN.md` sind nur für uns; vor einem PR raus.
- `dart format lib` formatiert `lib/pages/home/settings.dart` jedes Mal
  um, obwohl dort nichts geändert wurde — die committete Fassung stammt
  aus einer anderen Formatter-Version. Die Änderung gehört in keinen
  Commit, also vorher `git checkout -- lib/pages/home/settings.dart`.
