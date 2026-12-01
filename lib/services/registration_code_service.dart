import '../core/errors/app_exception.dart';
import '../core/helpers/map_parsing.dart';
import '../models/registration_code_model.dart';

/// Pure rules for redeeming registration codes (no Firebase access, so they
/// are easy to unit test).
class RegistrationCodeService {
  const RegistrationCodeService._();

  /// Returns an [AppException] explaining why [code] cannot be used, or null
  /// when it can be redeemed. A null [code] means it does not exist.
  static AppException? checkRedeemable(RegistrationCodeModel? code) {
    if (code == null) {
      return const AppException('Registration code is invalid.', code: 'code-invalid');
    }
    switch (code.status) {
      case CodeStatus.used:
        return const AppException(
          'Registration code has already been used.',
          code: 'code-used',
        );
      case CodeStatus.expired:
        return const AppException('Registration code has expired.', code: 'code-expired');
      case CodeStatus.disabled:
        return const AppException('Registration code is invalid.', code: 'code-invalid');
      case CodeStatus.unused:
        if (code.isExpired) {
          return const AppException(
            'Registration code has expired.',
            code: 'code-expired',
          );
        }
        return null;
    }
  }

  /// The full code node after redemption. The original raw record is kept so
  /// unknown fields are preserved, and only the redemption fields change.
  /// Written as one node so Realtime Database rules can verify the
  /// `unused -> used` transition atomically.
  static Map<String, dynamic> redeemedNode(
    Map<String, dynamic> raw, {
    required String code,
    required String uid,
    String username = '',
    required DateTime now,
  }) {
    final isoDate = now.toUtc().toIso8601String();
    final map = Map<String, dynamic>.from(raw);
    map['code'] = asString(raw['code'], asString(raw['key'], code));
    map['status'] = CodeStatus.used.value;
    map['used'] = true;
    map['usedBy'] = username.isNotEmpty ? username : uid;
    map['usedAt'] = isoDate;
    map['usedDate'] = isoDate.split('T').first;
    return map;
  }
}
