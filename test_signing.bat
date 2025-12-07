@echo off
echo Testing app signing setup...
echo.

REM Navigate to project directory
cd "C:\Users\Admin\Documents\CAPSTONE SYSTEM\homemaster"

echo Cleaning project...
flutter clean

echo Getting dependencies...
flutter pub get

echo Building release AAB...
flutter build appbundle --release

echo.
if exist "build\app\outputs\bundle\release\app-release.aab" (
    echo SUCCESS: AAB file created successfully!
    echo Location: build\app\outputs\bundle\release\app-release.aab
) else (
    echo ERROR: AAB file was not created. Check the error messages above.
)

echo.
pause
