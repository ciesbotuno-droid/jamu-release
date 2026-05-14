@echo off
setlocal enabledelayedexpansion
title Jamu Moris - DEV
color 0E

cd /d "%~dp0"

set "PATH=%PATH%;C:\flutter\bin"
set "PATH=%PATH%;%LOCALAPPDATA%\Android\Sdk\platform-tools"

echo ============================================
echo   JAMU MORIS - MODE DEV
echo ============================================
echo.

where flutter >nul 2>&1
if errorlevel 1 (
  echo [ERROR] Flutter tidak ditemukan di PATH!
  pause
  exit /b 1
)

:: ── Set environment ke DEV ────────────────────────────────────────────────────
echo Set environment ke DEV...
powershell -NoProfile -Command "(Get-Content 'lib\env\app_env.dart' -Raw) -replace '(?m)^const _active = Env\.production;', 'const _active = Env.dev;' | Set-Content 'lib\env\app_env.dart' -Encoding UTF8"
echo OK
echo.

:: ── Pilih mode ───────────────────────────────────────────────────────────────
echo Pilih mode:
echo   [1] flutter run      - debug langsung ke HP via USB
echo   [2] Build APK DEV    - build release pakai Firebase DEV, bisa dikirim ke HP lain
echo   [3] Install APK      - install APK yang sudah ada ke HP (tanpa build ulang)
echo.
set /p MODE=Pilihan (1/2/3):
echo.

if "!MODE!"=="2" goto :build_apk
if "!MODE!"=="3" goto :install_only

:: ══════════════════════════════════════════════════════════════════════════════
:: MODE 1 — flutter run
:: ══════════════════════════════════════════════════════════════════════════════
echo Cek device...
call :cek_device

if "!DEVICE_FOUND!"=="1" (
  echo Device ditemukan: !DEVICE_ID!
  echo.
  echo flutter run...
  echo.
  flutter run
) else (
  echo Tidak ada device terhubung.
  echo Hubungkan HP via USB lalu jalankan ulang, atau pilih mode 2.
)
goto :done

:: ══════════════════════════════════════════════════════════════════════════════
:: MODE 2 — Build APK Release (env DEV)
:: ══════════════════════════════════════════════════════════════════════════════
:build_apk
echo Build APK release ^(Firebase: DEV^)...
echo Ini bisa memakan waktu 1-3 menit...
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

echo.
echo ============================================
echo   BUILD BERHASIL! ^(Firebase: DEV^)
echo   APK: build\app\outputs\flutter-apk\app-release.apk
echo ============================================
echo.

:: Tawarkan install jika ada device
call :cek_device
if "!DEVICE_FOUND!"=="1" (
  echo Device ditemukan: !DEVICE_ID!
  set /p DO_INSTALL=Install sekarang ke device ini? ^(Y/N^):
  if /i "!DO_INSTALL!"=="Y" (
    adb -s "!DEVICE_ID!" install -r "build\app\outputs\flutter-apk\app-release.apk"
    if errorlevel 1 (
      echo [WARN] Install gagal. Kirim APK manual ke HP lain.
    ) else (
      echo Install berhasil!
    )
  )
) else (
  echo Tidak ada device - kirim APK manual ke HP lain.
)

echo.
set /p DO_OPEN=Buka folder APK? ^(Y/N^):
if /i "!DO_OPEN!"=="Y" (
  explorer "build\app\outputs\flutter-apk"
)
goto :done

:: ══════════════════════════════════════════════════════════════════════════════
:: MODE 3 — Install APK yang sudah ada (tanpa build)
:: ══════════════════════════════════════════════════════════════════════════════
:install_only
set APK_PATH=build\app\outputs\flutter-apk\app-release.apk
if not exist "%APK_PATH%" (
  echo [ERROR] APK tidak ditemukan di %APK_PATH%
  echo Jalankan mode 2 dulu untuk build APK.
  goto :done
)

echo Cek device...
call :cek_device

if "!DEVICE_FOUND!"=="0" (
  echo Tidak ada device terhubung. Hubungkan HP via USB lalu coba lagi.
  goto :done
)

echo Device ditemukan: !DEVICE_ID!
echo Install APK ke device...
adb -s "!DEVICE_ID!" install -r "%APK_PATH%"
if errorlevel 1 (
  echo [WARN] Install gagal.
) else (
  echo Install berhasil!
)
goto :done

:: ══════════════════════════════════════════════════════════════════════════════
:: Subroutine cek device
:: ══════════════════════════════════════════════════════════════════════════════
:cek_device
set "DEVICE_FOUND=0"
set "DEVICE_ID="
where adb >nul 2>&1
if errorlevel 1 exit /b
for /f "skip=1 tokens=1,2" %%a in ('adb devices 2^>nul') do (
  if "%%b"=="device" (
    set "DEVICE_FOUND=1"
    set "DEVICE_ID=%%a"
  )
)
exit /b

:: ══════════════════════════════════════════════════════════════════════════════
:done
echo.
echo Selesai. Tekan sembarang tombol untuk tutup.
pause
endlocal
