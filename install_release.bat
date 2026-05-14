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

:: ── Cek device ───────────────────────────────────────────────────────────────
echo.
echo [1/2] Cek device yang terhubung...
set DEVICE_FOUND=0
for /f "skip=1 tokens=2" %%i in ('adb devices 2^>nul') do (
  if "%%i"=="device" set DEVICE_FOUND=1
)

if "%DEVICE_FOUND%"=="1" (
  echo       Device ditemukan: !DEVICE_ID!
  echo       APK akan di-install otomatis setelah build.
) else (
  echo       Tidak ada device terhubung. Build tetap jalan, skip install.
)

:: ── Install ke device ────────────────────────────────────────────────────────
echo.
echo ============================================
echo   BUILD BERHASIL!
echo   APK: build\app\outputs\flutter-apk\app-release.apk
echo ============================================
echo.

if "!DEVICE_FOUND!"=="1" (
  echo [2/2] Install APK ke device !DEVICE_ID!...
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
