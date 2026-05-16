// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
//  SATU-SATUNYA FILE YANG PERLU DIUBAH UNTUK GANTI ENVIRONMENT
//
//  Cara pakai:
//    1. Ganti nilai `_active` di bawah â†’ dev atau production
//    2. Simpan file â†’ hot-restart app
//
//  PENTING: Jangan lupa isi kredensial Firebase Dev di firebase_options.dart
// â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€

// â•”â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•—
// â•‘  UBAH BARIS INI UNTUK GANTI ENV      â•‘
//const _active = Env.dev;              //  â† ganti ke Env.production saat rilis
const _active = Env.dev;
// â•šâ•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•

enum Env { dev, production }

class AppEnv {
  AppEnv._();

  static Env get current => _active;
  static bool get isDev => _active == Env.dev;
  static bool get isProduction => _active == Env.production;

  // Label muncul di app bar / judul untuk pengingat visual
  static String get label => isDev ? ' [DEV]' : '';

  // Warna banner dev (kuning peringatan) â€” null saat production
  static bool get showDevBanner => isDev;
}







