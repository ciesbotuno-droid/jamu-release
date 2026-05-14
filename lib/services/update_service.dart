import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:package_info_plus/package_info_plus.dart';

class UpdateInfo {
  final int minVersionCode;
  final String updateUrl;
  const UpdateInfo({required this.minVersionCode, required this.updateUrl});
}

class UpdateService {
  /// Returns [UpdateInfo] jika ada versi baru, null jika sudah up-to-date
  /// atau remote config gagal diambil (tidak memblokir startup).
  static Future<UpdateInfo?> checkForUpdate() async {
    try {
      final rc = FirebaseRemoteConfig.instance;
      await rc.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 15),
        minimumFetchInterval: const Duration(hours: 1),
      ));
      await rc.setDefaults(const {'min_version_code': 0, 'update_url': ''});
      await rc.fetchAndActivate();

      final minVersionCode = rc.getInt('min_version_code');
      final updateUrl = rc.getString('update_url');

      final info = await PackageInfo.fromPlatform();
      final currentBuild = int.tryParse(info.buildNumber) ?? 0;

      if (minVersionCode > currentBuild && updateUrl.isNotEmpty) {
        return UpdateInfo(
          minVersionCode: minVersionCode,
          updateUrl: updateUrl,
        );
      }
    } catch (_) {
      // Gagal fetch → skip update check, jangan blokir startup
    }
    return null;
  }
}
