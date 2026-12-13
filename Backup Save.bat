@echo off
rem Copies the live save and its backup out of the project, so a test run that
rem writes the save can be undone. Run this BEFORE any probe or screenshot run.
set "SRC=%APPDATA%\Godot\app_userdata\FreeBun"
set "DST=%USERPROFILE%\FreeBun-save-backup"
if not exist "%DST%" mkdir "%DST%"
if exist "%SRC%\save.cfg" (
  copy /Y "%SRC%\save.cfg" "%DST%\save.cfg.before-test" >nul
  echo Backed up save.cfg
) else (
  echo No save.cfg found, nothing to back up.
)
if exist "%SRC%\save.cfg.bak" copy /Y "%SRC%\save.cfg.bak" "%DST%\save.cfg.before-test.bak" >nul
echo Backup folder: %DST%
pause
