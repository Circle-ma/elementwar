@echo off
setlocal EnableDelayedExpansion
set "ROOT_DIR=%~dp0"
set "GODOT_DIR=%ROOT_DIR%godot"
set "GODOT_EXE="

if defined GODOT_BIN if exist "%GODOT_BIN%" set "GODOT_EXE=%GODOT_BIN%"

if not defined GODOT_EXE (
  for %%G in (godot4.exe godot.exe Godot_v4*.exe) do (
    where %%G >nul 2>nul && for /f "delims=" %%P in ('where %%G') do if not defined GODOT_EXE set "GODOT_EXE=%%P"
  )
)

if not defined GODOT_EXE (
  for %%D in ("%ProgramFiles%\Godot" "%LOCALAPPDATA%\Godot" "%USERPROFILE%\Downloads") do (
    for /f "delims=" %%F in ('dir /b /s "%%~D\*Godot*.exe" 2^>nul') do (
      if not defined GODOT_EXE echo "%%F" | findstr /i /v "console" >nul && set "GODOT_EXE=%%F"
    )
  )
)

if not defined GODOT_EXE (
  echo.
  echo [ELEMENT WARS v4] 尚未找到 Godot 4.7+ 執行檔！
  echo 請先至 https://godotengine.org/download/windows/ 下載 Godot 4.7 (免安裝單檔)，
  echo 放進 Downloads 或設定 GODOT_BIN 後再雙擊 play_win.bat 即可遊玩。
  echo.
  pause
  exit /b 1
)

start "" "%GODOT_EXE%" --path "%GODOT_DIR%"
