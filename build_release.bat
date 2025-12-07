@echo off
echo Building FixUp app for Play Store release...
echo.

REM Navigate to project directory
cd "C:\Users\Admin\Documents\CAPSTONE SYSTEM\homemaster"

echo Cleaning project...
flutter clean

echo Getting dependencies...
flutter pub get

echo Building release AAB for Play Store...
flutter build appbundle --release

echo.
if exist "build\app\outputs\bundle\release\app-release.aab" (
    echo ✅ SUCCESS: AAB file created successfully!
    echo.
    echo 📁 Location: build\app\outputs\bundle\release\app-release.aab
    echo.
    echo 🚀 Your app is ready for Play Store upload!
    echo.
    echo Next steps:
    echo 1. Go to Google Play Console
    echo 2. Create new app with package name: com.fixup.homemaster
    echo 3. Upload the AAB file
    echo 4. Complete store listing
    echo 5. Submit for review
) else (
    echo ❌ ERROR: AAB file was not created. Check the error messages above.
)

echo.
pause
