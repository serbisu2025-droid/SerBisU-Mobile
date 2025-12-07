@echo off
echo Generating keystore for app signing...
echo.

REM Navigate to the android/app directory
cd android\app

REM Generate keystore
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload

echo.
echo Keystore generated successfully!
echo File location: android\app\upload-keystore.jks
echo.
echo IMPORTANT: Remember the passwords you entered!
echo - Keystore password
echo - Key password
echo.
pause
