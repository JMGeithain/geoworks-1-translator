TRANSLATOR - English-German dictionary for GeoWorks 1 (Ensemble 1.2 / 1.28)
===========================================================================
Version 1.4 (English edition)

FILES
  TRANSLEN.GEO       the program (name "Translator", icon: two flags)
                     - made with build.sh in the SDK pcgeos-1-sdk-v2
  TRANSLAT.DAT       the dictionary (about 52 MB, 393,000 translations);
                     the same file as for the German edition
  Umwandler\         translator_umwandeln.py (+ .bat) for new editions

INSTALLATION
  1. Quit GeoWorks.
  2. Copy TRANSLEN.GEO to GEOWORKS\WORLD.
  3. Create a folder TRANSLAT in GEOWORKS\DOCUMENT and copy TRANSLAT.DAT
     into it. (Translator also looks in GEOWORKS\DOCUMENT and in GEOWORKS.)
  4. Start GeoWorks and double-click "Translator" in GeoManager.

USE
  Typing                 search word; results appear at once (up to 60)
  Backspace / Esc        delete a character / everything
  Tab                    direction English>German / German>English
  Click on a result      its translation in the other direction
  Scroll bar, mouse wheel, arrow up/down, Page Up/Down,
  buttons Up/Down        scroll
  Tool bar               EN > DE, DE > EN, Clear, Up, Down, Copy, Info
                         (real GeoWorks buttons)
  File menu              English > German, German > English,
                         Copy results, About Translator, Exit
  Help menu              Translator Help
  About window           name, version, logo, dictionary and data date;
                         close with OK, Enter or Esc

  German umlauts: Haeuser, Hauser and the umlaut spelling find the same.
  "to" and articles may be left out (go finds "to go").

NEW DICTIONARY EDITION
  Get de-en.txt.gz from https://ftp.tu-chemnitz.de/pub/Local/urz/ding/de-en/
  (or de-en.txt from the package "trans-de-en"), put it into the folder
  Umwandler, run Translator-Umwandeln.bat (or in WSL/Linux:
  python3 translator_umwandeln.py de-en.txt) and copy the new TRANSLAT.DAT
  to GEOWORKS\DOCUMENT\TRANSLAT. It takes about a minute.
  To check it on the PC:  python3 translator_suche.py TRANSLAT.DAT en house

DICTIONARY AND LICENCE
  Ding / BEOLINGUS, (c) Frank Richter, TU Chemnitz, dict.tu-chemnitz.de,
  GNU General Public License version 2 or later. TRANSLAT.DAT is a converted
  edition of this file and is under the same licence.
  Translator itself (program, converter): MIT licence.
