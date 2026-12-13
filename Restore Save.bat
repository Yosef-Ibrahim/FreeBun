@echo off
rem Puts the saved copy back and shows whether it matches, so a test can never
rem leave the player's progress changed.
set "SRC=%APPDATA%\Godot\app_userdata\FreeBun"
set "DST=%USERPROFILE%\FreeBun-save-backup"
if not exist "%DST%\save.cfg.before-test" (
  echo No backup found. Run "Backup Save.bat" first.
  pause
  exit /b 1
)
copy /Y "%DST%\save.cfg.before-test" "%SRC%\save.cfg" >nul
if exist "%DST%\save.cfg.before-test.bak" copy /Y "%DST%\save.cfg.before-test.bak" "%SRC%\save.cfg.bak" >nul
fc /b "%SRC%\save.cfg" "%DST%\save.cfg.before-test" >nul
if errorlevel 1 (
  echo Restore FAILED, the files differ.
  pause
  exit /b 1
)
echo Save restored and verified.
pause
