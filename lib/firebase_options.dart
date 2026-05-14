// File ini berisi config Firebase untuk 2 environment: dev dan production.
// Untuk ganti environment, edit lib/env/app_env.dart → ubah nilai _active.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'env/app_env.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (AppEnv.isDev) return _DevOptions.currentPlatform;
    return _ProdOptions.currentPlatform;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  PRODUCTION — Firebase project: jamu-moris
// ─────────────────────────────────────────────────────────────────────────────
class _ProdOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return android;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDkYG0EF5IYQpKuYDtesBYInC9k2dB3w_Y',
    appId: '1:504765225582:web:b8b809f57936d4d6e9e47f',
    messagingSenderId: '504765225582',
    projectId: 'jamu-moris',
    authDomain: 'jamu-moris.firebaseapp.com',
    storageBucket: 'jamu-moris.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDkYG0EF5IYQpKuYDtesBYInC9k2dB3w_Y',
    appId: '1:504765225582:android:7492c0f8f386f4e2e9e47f',
    messagingSenderId: '504765225582',
    projectId: 'jamu-moris',
    storageBucket: 'jamu-moris.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDuBwjjq3OngzIbO0hjCSLN0UngUo41gp4',
    appId: '1:504765225582:ios:XXXXXXXXXXXXXXXX',
    messagingSenderId: '504765225582',
    projectId: 'jamu-moris',
    storageBucket: 'jamu-moris.firebasestorage.app',
    iosBundleId: 'com.jamumoris.app',
  );
}

// ─────────────────────────────────────────────────────────────────────────────
//  DEVELOPMENT — Firebase project: jamu-moris-dev
//
//  Cara isi:
//    1. Buat project baru di https://console.firebase.google.com
//    2. Nama project: jamu-moris-dev (atau terserah)
//    3. Tambahkan Web App → salin apiKey, appId, dll ke sini
//    4. Tambahkan Android App → download google-services.json
//       simpan di android/app/google-services-dev.json (jangan timpa yang prod!)
//
//  Untuk sekarang nilai ini PLACEHOLDER — ganti dengan nilai asli dari Firebase Console Dev
// ─────────────────────────────────────────────────────────────────────────────
class _DevOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return android;
    }
  }

  // TODO: Ganti semua nilai di bawah dengan kredensial Firebase project DEV kamu
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'GANTI_API_KEY_DEV',
    appId: 'GANTI_APP_ID_DEV_WEB',
    messagingSenderId: 'GANTI_SENDER_ID_DEV',
    projectId: 'GANTI_PROJECT_ID_DEV',
    authDomain: 'GANTI_PROJECT_ID_DEV.firebaseapp.com',
    storageBucket: 'GANTI_PROJECT_ID_DEV.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAGNvBdGQhwqnWdhStnacKBpYy5gcnhbsg',
    appId: '1:768425185310:android:35e49f26d63f08f1dbde0f',
    messagingSenderId: '768425185310',
    projectId: 'jamu-moris-dev',
    storageBucket: 'jamu-moris-dev.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'GANTI_API_KEY_DEV',
    appId: 'GANTI_APP_ID_DEV_IOS',
    messagingSenderId: 'GANTI_SENDER_ID_DEV',
    projectId: 'GANTI_PROJECT_ID_DEV',
    storageBucket: 'GANTI_PROJECT_ID_DEV.firebasestorage.app',
    iosBundleId: 'com.jamumoris.app',
  );
}
