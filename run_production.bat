@echo off
setlocal enabledelayedexpansion
title Jamu Moris - PRODUCTION BUILD
color 0A

:: Pindah ke folder project
cd /d "%~dp0"

:: Tambah PATH Flutter dan Android SDK
set "PATH=%PATH%;C:\flutter\bin"
set "PATH=%PATH%;%LOCALAPPDATA%\Android\Sdk\platform-tools"

echo ============================================
echo   JAMU MORIS - BUILD PRODUCTION (RELEASE)
echo ============================================
echo.
echo Folder project: %CD%
echo.

:: ── Cek Flutter tersedia ──────────────────────────────────────────────────────
where flutter >nul 2>&1
if errorlevel 1 (
  echo [ERROR] Flutter tidak ditemukan di PATH!
  echo Pastikan Flutter ada di C:\flutter\bin atau tambahkan ke PATH Windows.
  echo.
  pause
  exit /b 1
)
echo [OK] Flutter ditemukan.

:: ── Set environment ke PRODUCTION ────────────────────────────────────────────
echo.
echo [1/4] Set environment ke PRODUCTION...
powershell -NoProfile -Command "(Get-Content 'lib\env\app_env.dart' -Raw) -replace '(?m)^const _active = Env\.dev;', 'const _active = Env.production;' | Set-Content 'lib\env\app_env.dart' -Encoding UTF8"
echo       OK

:: ── Cek device ───────────────────────────────────────────────────────────────
echo.
echo [2/4] Cek device yang terhubung...
set "DEVICE_FOUND=0"
set "DEVICE_ID="

where adb >nul 2>&1
if errorlevel 1 (
  echo       [SKIP] ADB tidak ditemukan - skip cek device.
  goto :build
)

for /f "skip=1 tokens=1,2" %%a in ('adb devices 2^>nul') do (
  if "%%b"=="device" (
    set "DEVICE_FOUND=1"
    set "DEVICE_ID=%%a"
  )
)

if "!DEVICE_FOUND!"=="1" (
  echo       Device ditemukan: !DEVICE_ID!
  echo       APK akan di-install otomatis setelah build.
) else (
  echo       Tidak ada device terhubung. Build tetap jalan, skip install.
)

:: ── Build APK Release ─────────────────────────────────────────────────────────
:build
echo.
echo [3/4] Build APK release...
echo       Ini bisa memakan waktu 1-3 menit...
echo.

call flutter build apk --release
set BUILD_RESULT=%ERRORLEVEL%

if %BUILD_RESULT% NEQ 0 (
  echo.
  echo ============================================
  echo   BUILD GAGAL ^(exit code: %BUILD_RESULT%^)
  echo   Scroll ke atas untuk lihat error.
  echo ============================================
  echo.
  pause
  exit /b 1
)

:: ── Install ke device ────────────────────────────────────────────────────────
echo.
echo ============================================
echo   BUILD BERHASIL!
echo   APK: build\app\outputs\flutter-apk\app-release.apk
echo ============================================
echo.

if "!DEVICE_FOUND!"=="1" (
  echo [4/4] Install APK ke device !DEVICE_ID!...
  adb -s "!DEVICE_ID!" install -r "build\app\outputs\flutter-apk\app-release.apk"
  if errorlevel 1 (
    echo [WARN] Install gagal. Coba install manual dari folder output.
  ) else (
    echo       Install berhasil!
  )
) else (
  echo [4/4] Skip install - tidak ada device.
)

echo.
echo Buka folder APK? (Y/N)
set /p open=
if /i "!open!"=="Y" (
  explorer "build\app\outputs\flutter-apk"
)

echo.
echo Selesai. Tekan sembarang tombol untuk tutup.
pause >nul
endlocal
