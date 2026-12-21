@echo off
cd /d "%~dp0"
where py >nul 2>nul
if not errorlevel 1 (
  py -3 server.py
  goto :eof
)
where python >nul 2>nul
if not errorlevel 1 (
  python server.py
  goto :eof
)
echo Python was not found. Opening index.html directly in your browser...
start "" "%~dp0index.html"
