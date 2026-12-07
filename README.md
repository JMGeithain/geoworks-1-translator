# Translator

*English edition: see [below](#english-edition).*

Ein klassisches **Wörterbuch Deutsch » Englisch und Englisch » Deutsch** für
das deutsche GeoWorks Ensemble 1.2 (Kernel 1.28), ganz ohne Internet.
Geschrieben in 8086-Assembler (NASM) mit dem SDK
[pcgeos-1-sdk-v2](https://github.com/dnesbitt142/pcgeos-1-sdk-v2), aufgebaut
wie GeoLosung.

![Translator in GeoWorks 1.28](bilder/translator-de.png)

- rund **393 000 Übersetzungen**, 756 000 deutsche und 608 000 englische Suchwörter
- Treffer erscheinen beim Tippen; Umlaute egal (Häuser = Hauser = Haeuser),
  Artikel und „to" dürfen fehlen
- Tab wechselt die Richtung, ein Klick auf einen Treffer schlägt die
  Übersetzung rückwärts nach
- Bildlaufleiste rechts (die Ansicht scrollt selbst, auch Mausrad und Bild auf/ab)
- echte GeoWorks-Knopfleiste (GenTrigger: DE » EN, EN » DE, Löschen, Hoch, Runter, Kopieren, Info)
- Treffer in die Zwischenablage, echtes Hilfefenster, Info-Fenster wie unter
  FreeGEOS (zentriert, JME-Logo, schließen mit OK, Enter oder Esc – nach der BeispielApp 2.4)

## Installation

1. `TRANSLAT.GEO` nach `GEOWORKS\WORLD` kopieren.
2. Ordner `GEOWORKS\DOCUMENT\TRANSLAT` anlegen, `TRANSLAT.DAT` hineinlegen.
3. GeoWorks starten, „Translator“ doppelklicken.

Anleitung: [`dist/LIESMICH.TXT`](dist/LIESMICH.TXT)

## Das Wörterbuch

Grundlage ist **Ding / BEOLINGUS** von Frank Richter, TU Chemnitz
([dict.tu-chemnitz.de](https://dict.tu-chemnitz.de/)), freie Software unter der
GNU GPL Version 2 oder später – darf also offline genutzt und weitergegeben
werden. `TRANSLAT.DAT` steht als umgewandelte Fassung unter derselben Lizenz.

```
python3 umwandler/translator_umwandeln.py de-en.txt   # -> TRANSLAT.DAT (~52 MB)
python3 umwandler/translator_suche.py TRANSLAT.DAT de Haus   # Probe auf dem PC
```

`de-en.txt.gz` gibt es unter <https://ftp.tu-chemnitz.de/pub/Local/urz/ding/de-en/>
(oder im Debian/Ubuntu-Paket `trans-de-en`). Das Dateiformat steht oben in
`translator_umwandeln.py`: Seitenverzeichnis (Binärsuche), Seiten mit
Suchwörtern zu 4 KB, Textbereich. Eine Suche liest etwa 15 kleine Stücke und
die Texte der Treffer.

## Bauen

```sh
SDK=/pfad/zu/pcgeos-1-sdk-v2 ./build.sh     # -> out/TRANSLAT.GEO (deutsch), out/TRANSLEN.GEO (englisch)
```

Beide Ausgaben entstehen aus demselben Quelltext; für die englische setzt
`build.sh` den Schalter `ENGLISH` (Ordner `app-en` wird dabei erzeugt).

| Datei | Inhalt |
|---|---|
| `app/translat.nasm` | das Programm |
| `app/foldtab.inc` | Umlaut-/Kleinschreibungstabelle (aus `tools/gen_foldtab.py`) |
| `app/g1clip.inc` | Text in die Zwischenablage (aus GeoLosung) |
| `tools/help_de.txt`, `tools/help_en.txt` | Hilfetext deutsch / englisch |
| `tools/postbuild.pl` | Menüs „Datei“ und „Hilfe“, Knopfleiste, Hilfefenster, Info-Fenster, Symbol |
| `app/bisonwidth.inc` | Zeichenbreiten der Systemschrift Bison (9/12/14 pt) für Eingabezeile, Treffer und Hinweise (aus `tools/gen_bison.py`) |
| `app/logo.inc`, `app/berkwidth.inc` | JME-Logo und Berkeley-Breiten für das Info-Fenster (aus der BeispielApp, `tools/logo/`) |
| `icon/make_icon.py` | Symbol: deutsche und britische Flagge |
| `test/t_vergleich.py` | 78 Suchen im Emulator gegen die Python-Suche |
| `test/t_bedienung.py` | Tippen, Klicks, Blättern, Kopieren |
| `test/t_info.py` | Info-Fenster öffnen, zeichnen, schließen |
| `test/t_scroll.py` | Bildlaufleiste: Dokumentgröße, Verschieben, neue Treffer von oben, Knöpfe Hoch/Runter |
| `test/t_bison.py` | Bison: alle Zeilen passen in die Breite, Eingabefeld groß genug |

Lizenz: MIT (Programm), GPL 2+ (Wörterbuchdaten).

## English edition

`TRANSLEN.GEO` is the same program with an English user interface, English
menus and an English help window. It starts in the direction
**English » German** and uses the same dictionary file `TRANSLAT.DAT`.

![English edition in GeoWorks 1.28](bilder/translator-en.png)

1. Copy `TRANSLEN.GEO` to `GEOWORKS\WORLD`.
2. Create `GEOWORKS\DOCUMENT\TRANSLAT` and put `TRANSLAT.DAT` into it.
3. Start GeoWorks and double-click “Translator”.

Instructions: [`dist/README.TXT`](dist/README.TXT). Both editions have their
own token (TRNS / TRNE) and may be installed side by side.
