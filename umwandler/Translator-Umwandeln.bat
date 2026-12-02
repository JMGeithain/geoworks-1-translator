@echo off
rem Translator - TRANSLAT.DAT aus de-en.txt erzeugen (Python 3 noetig:
rem Windows-Python "py"/"python" oder Python in WSL).
cd /d "%~dp0"
where py >nul 2>nul && (py -3 translator_umwandeln.py %* & goto ende)
where python >nul 2>nul && (python translator_umwandeln.py %* & goto ende)
wsl python3 translator_umwandeln.py %*
:ende
pause
