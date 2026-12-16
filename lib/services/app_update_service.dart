import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/constants/firebase_paths.dart';
import '../core/helpers/map_parsing.dart';
import 'firebase_database_service.dart';

/// Metadata for the latest released app build stored at `/appSettings/appUpdate`.
class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.buildNumber,
    required this.downloadUrl,
    this.releaseNotes = '',
    this.updatedAt = '',
    this.forceUpdate = false,
  });

  final String latestVersion;
  final int buildNumber;
  final String downloadUrl;
  final String releaseNotes;
  final String updatedAt;
  final bool forceUpdate;

  bool get hasValidUrl {
    final uri = Uri.tryParse(downloadUrl.trim());
    return uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty;
  }

  /// Compares this remote release against the installed app version/build.
  bool isNewerThan({
    required String currentVersion,
    required int currentBuildNumber,
  }) {
    if (buildNumber > 0 && currentBuildNumber > 0) {
      if (buildNumber != currentBuildNumber) {
        return buildNumber > currentBuildNumber;
      }
    }
    return _compareSemVer(latestVersion, currentVersion) > 0;
  }

  static int _compareSemVer(String a, String b) {
    final aParts = _parseVersionParts(a);
    final bParts = _parseVersionParts(b);
    final len = aParts.length > bParts.length ? aParts.length : bParts.length;
    for (int i = 0; i < len; i++) {
      final av = i < aParts.length ? aParts[i] : 0;
      final bv = i < bParts.length ? bParts[i] : 0;
      if (av != bv) return av.compareTo(bv);
    }
    return 0;
  }

  static List<int> _parseVersionParts(String raw) {
    final clean = raw.trim().split('+').first.split('-').first;
    if (clean.isEmpty) return const [0];
    return clean.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  }

  factory AppUpdateInfo.fromMap(Map<String, dynamic> map) => AppUpdateInfo(
        latestVersion: asString(map['latestVersion']).trim(),
        buildNumber: asInt(map['buildNumber']),
        downloadUrl: asString(map['downloadUrl']).trim(),
        releaseNotes: asString(map['releaseNotes']).trim(),
        updatedAt: asString(map['updatedAt']).trim(),
        forceUpdate: map['forceUpdate'] == true ||
            map['forceUpdate']?.toString().toLowerCase() == 'true',
      );

  Map<String, dynamic> toMap() => {
        'latestVersion': latestVersion.trim(),
        'buildNumber': buildNumber,
        'downloadUrl': downloadUrl.trim(),
        'releaseNotes': releaseNotes.trim(),
        'forceUpdate': forceUpdate,
        'updatedAt': updatedAt.isEmpty
            ? DateTime.now().toUtc().toIso8601String()
            : updatedAt,
      };
}

/// Checks for and publishes app updates hosted on Google Drive via Firebase RTDB.
class AppUpdateService {
  AppUpdateService._();

  static final AppUpdateService instance = AppUpdateService._();

  static const String _remoteKey = 'appUpdate';

  Future<({String version, int buildNumber})> getCurrentVersionInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return (
        version: info.version.isEmpty ? '1.0.0' : info.version,
        buildNumber: int.tryParse(info.buildNumber) ?? 1,
      );
    } catch (_) {
      return (version: '1.0.0', buildNumber: 1);
    }
  }

  Future<AppUpdateInfo?> fetchLatestUpdate({
    FirebaseDatabaseService? db,
  }) async {
    if (db == null) return null;
    try {
      final map = await db.getMap('${FirebasePaths.appSettings}/$_remoteKey');
      if (map == null || map.isEmpty) return null;
      return AppUpdateInfo.fromMap(toStringMap(map));
    } catch (_) {
      return null;
    }
  }

  Future<void> saveUpdateInfo(
    AppUpdateInfo info, {
    required FirebaseDatabaseService db,
  }) async {
    await db.update({
      '${FirebasePaths.appSettings}/$_remoteKey': info.toMap(),
    });
  }

  Future<bool> openDownloadUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !uri.hasScheme) return false;
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
