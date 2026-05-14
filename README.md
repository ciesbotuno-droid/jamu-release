# 📱 Inventori Jamu - Flutter App

Aplikasi manajemen stok toko jamu berbasis Flutter dengan Firebase Firestore sebagai backend realtime.

## ✅ Fitur Lengkap

- 🔐 **Login dengan PIN** — Owner & Karyawan dengan sistem role
- 📊 **Dashboard** — Summary stok, rekap pengambilan (hari ini/bulanan/tahunan), jam realtime
- 📦 **Daftar Stok** — CRUD item dengan kategori, filter, search, tambah stok
- 🛒 **Ambil Stok** — Grid produk, keranjang belanja, konfirmasi pengambilan batch
- 📋 **Laporan** — Riwayat per user/periode, detail per transaksi (session grouping)
- ⚙️ **Pengaturan** — Kelola karyawan, ganti PIN owner, reset data (dengan konfirmasi PIN)
- ⚠️ **Alert stok menipis** — Badge di header, sheet detail
- 🔄 **Sync realtime** — Indikator sync (titik hijau/kuning di header)
- 🌿 **Splash screen** — Animasi float + particle effect
- 📱 **Full mobile-first UI** — Desain mengikuti tampilan web asli

---

## 🚀 Setup & Build APK

### 1. Prasyarat

```bash
# Install Flutter (jika belum)
# https://flutter.dev/docs/get-started/install

flutter --version  # pastikan ≥ 3.19
java -version      # pastikan Java 11 atau 17
```

### 2. Clone & Setup Project

```bash
# Ekstrak project ini lalu masuk ke folder
cd jamu_flutter

# Install dependencies
flutter pub get
```

### 3. Setup Firebase Android

**PENTING: Kamu perlu menambahkan app Android di Firebase Console.**

1. Buka [Firebase Console](https://console.firebase.google.com)
2. Pilih project `inventoryjamu`
3. Klik ⚙️ → **Project Settings** → Tab **General**
4. Scroll ke bawah → **Your apps** → Klik **Add app** → pilih **Android** 🤖
5. Isi:
   - Android package name: `com.jamumoris.app`
   - App nickname: `Jamu Moris Android`
6. Klik **Register app**
7. Download file `google-services.json`
8. **Pindahkan** file tersebut ke folder: `android/app/google-services.json`

### 4. Update firebase_options.dart

Buka file `lib/firebase_options.dart` dan update nilai `appId` untuk Android:

```dart
static const FirebaseOptions android = FirebaseOptions(
  apiKey: 'AIzaSyDuBwjjq3OngzIbO0hjCSLN0UngUo41gp4',
  appId: '1:512151197441:android:NILAI_DARI_GOOGLE_SERVICES_JSON',  // <-- update ini
  ...
);
```

Nilai `appId` bisa kamu temukan di `google-services.json` pada key `mobilesdk_app_id`.

### 5. Copy logo.png ke assets

```bash
# Copy logo dari web app ke folder assets Flutter
cp /path/ke/logo.png assets/logo.png
```

### 6. Setup Firestore Rules (jika belum)

Di Firebase Console → Firestore → Rules, pastikan rules mengizinkan read/write:

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /{document=**} {
      allow read, write: if true;  // untuk development
    }
  }
}
```

### 7. Build APK

```bash
# Build APK debug (untuk testing)
flutter build apk --debug

# Build APK release (untuk distribusi)
flutter build apk --release

# APK tersimpan di:
# build/app/outputs/flutter-apk/app-debug.apk
# build/app/outputs/flutter-apk/app-release.apk
```

### 8. Install ke HP Android

```bash
# Via USB (pastikan USB debugging aktif)
flutter install

# Atau transfer file APK ke HP dan install manual
```

---

## 📁 Struktur Project

```
jamu_flutter/
├── lib/
│   ├── main.dart                    # Entry point
│   ├── firebase_options.dart        # Firebase config
│   ├── models/
│   │   └── models.dart              # Data models
│   ├── services/
│   │   ├── app_state.dart           # State management (Provider)
│   │   └── firebase_service.dart    # Firebase CRUD operations
│   ├── utils/
│   │   └── theme.dart               # Colors & theme
│   ├── widgets/
│   │   └── shared_widgets.dart      # Reusable widgets
│   └── screens/
│       ├── splash_screen.dart       # Splash dengan animasi
│       ├── login_screen.dart        # Login PIN
│       ├── main_screen.dart         # Shell + Drawer navigation
│       ├── dashboard_screen.dart    # Dashboard + rekap
│       ├── daftar_stok_screen.dart  # Inventory management
│       ├── ambil_stok_screen.dart   # Ambil stok + keranjang
│       ├── laporan_screen.dart      # Laporan riwayat
│       └── pengaturan_screen.dart   # Settings
├── android/
│   └── app/
│       ├── google-services.json     # ← TAMBAHKAN FILE INI
│       ├── build.gradle
│       └── src/main/AndroidManifest.xml
├── assets/
│   └── logo.png                     # ← TAMBAHKAN FILE INI
└── pubspec.yaml
```

---

## 🔑 Default Credentials

- **Owner PIN**: `1234` (bisa diubah di Pengaturan)
- Karyawan dibuat di menu Pengaturan → tambah karyawan

---

## 🛠️ Troubleshooting

### Error: `google-services.json` tidak ditemukan
→ Download dari Firebase Console dan taruh di `android/app/`

### Error: `minSdkVersion` terlalu rendah
→ Edit `android/app/build.gradle`, ubah `minSdkVersion` ke `21`

### Error: Firestore permission denied
→ Update Firestore Security Rules di Firebase Console

### Build gagal karena NDK
→ Install NDK di Android Studio: SDK Manager → SDK Tools → NDK (Side by side)

### Logo tidak muncul di splash
→ Pastikan `assets/logo.png` ada dan sudah declare di `pubspec.yaml`

---

## 📦 Dependencies

```yaml
firebase_core: ^3.6.0          # Firebase initialization
cloud_firestore: ^5.4.4        # Realtime database
google_fonts: ^6.2.1           # Syne + DM Sans fonts
intl: ^0.19.0                  # Date formatting (Bahasa Indonesia)
uuid: ^4.4.0                   # UUID generation
provider: ^6.1.2               # State management
```

---

## 🤝 Credits

Converted from web app (HTML/CSS/JS + Firebase) to Flutter by Claude.
Original design: Jamu Moris © 2026
