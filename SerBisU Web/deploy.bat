@echo off
echo Deploying SerBisU Admin Portal to Firebase...
echo.

REM Navigate to the fix_up_web directory
cd /d "%~dp0"

REM Check if Firebase CLI is installed
firebase --version >nul 2>&1
if %errorlevel% neq 0 (
    echo Firebase CLI is not installed. Please install it first.
    echo Run: npm install -g firebase-tools
    pause
    exit /b 1
)

REM Login to Firebase (if not already logged in)
echo Checking Firebase authentication...
firebase projects:list >nul 2>&1
if %errorlevel% neq 0 (
    echo Please login to Firebase first...
    firebase login
)

REM Deploy to Firebase Hosting
echo.
echo Deploying to Firebase Hosting...
firebase deploy --only hosting:serbisu-admin

if %errorlevel% equ 0 (
    echo.
    echo ✅ SerBisU Admin Portal deployed successfully!
    echo.
    echo Your site is now live at:
    firebase hosting:sites:list
) else (
    echo.
    echo ❌ Deployment failed. Please check the error messages above.
)

echo.
pause
