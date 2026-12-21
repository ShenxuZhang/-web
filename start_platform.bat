@echo off
chcp 65001 >nul
cd /d "%~dp0"
where node >nul 2>nul
if errorlevel 1 (
  echo [YI JING Platform] Node.js 18+ was not found. Please install Node.js first.
  echo ^(https://nodejs.org/^)
  pause
  exit /b 1
)
echo.
echo Starting YI JING Go Platform ...  (press Ctrl+C to stop)
echo Docs: platform\API.md   Stats: /api/v1/stats   OpenAPI: /openapi.json
echo.
node platform\server.js %*
if errorlevel 1 pause
