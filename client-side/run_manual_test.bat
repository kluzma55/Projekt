@echo off
setlocal
cd /d "%~dp0"

where adb >nul 2>&1
if %errorlevel%==0 (
    echo Clearing Android app data for com.example.calculate...
    adb shell pm clear com.example.calculate >nul 2>&1
)

echo Launching manual test emulator build with frozen seed data and empty today...
flutter run -t lib\preview_today.dart --android-skip-build-dependency-validation --dart-define=WIPE_USER_DB=true %*
