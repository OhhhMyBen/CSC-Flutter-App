import 'package:csc_app/services/app_update_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppUpdateInfo', () {
    test('detects newer build number and semver properly', () {
      const update = AppUpdateInfo(
        latestVersion: '1.1.0',
        buildNumber: 2,
        downloadUrl: 'https://drive.google.com/file/d/abc123/view',
      );

      expect(
        update.isNewerThan(currentVersion: '1.0.0', currentBuildNumber: 1),
        isTrue,
      );
      expect(
        update.isNewerThan(currentVersion: '1.1.0', currentBuildNumber: 2),
        isFalse,
      );
      expect(
        update.isNewerThan(currentVersion: '1.2.0', currentBuildNumber: 3),
        isFalse,
      );
    });

    test('falls back to semver when build numbers are equal', () {
      const update = AppUpdateInfo(
        latestVersion: '1.2.0',
        buildNumber: 1,
        downloadUrl: 'https://drive.google.com/file/d/abc123/view',
      );

      expect(
        update.isNewerThan(currentVersion: '1.1.9', currentBuildNumber: 1),
        isTrue,
      );
      expect(
        update.isNewerThan(currentVersion: '1.2.0', currentBuildNumber: 1),
        isFalse,
      );
    });

    test('validates http(s) download URLs', () {
      const valid = AppUpdateInfo(
        latestVersion: '1.1.0',
        buildNumber: 2,
        downloadUrl: 'https://drive.google.com/file/d/abc123/view',
      );
      const invalid = AppUpdateInfo(
        latestVersion: '1.1.0',
        buildNumber: 2,
        downloadUrl: 'not-a-url',
      );

      expect(valid.hasValidUrl, isTrue);
      expect(invalid.hasValidUrl, isFalse);
    });
  });
}
