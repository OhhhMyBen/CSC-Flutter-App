import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/map_parsing.dart';

enum CodeStatus {
  unused,
  used,
  disabled,
  expired;

  String get value => name;

  static CodeStatus fromValue(Object? value) {
    final text = value?.toString().toLowerCase();
    for (final status in CodeStatus.values) {
      if (status.name == text) return status;
    }
    // Unknown values must never be redeemable.
    return disabled;
  }
}

/// A single-use registration code stored at `/registrationCodes/{code}`.
class RegistrationCodeModel {
  const RegistrationCodeModel({
    required this.code,
    required this.status,
    required this.createdAt,
    required this.createdBy,
    this.usedAt,
    this.usedBy,
    this.expiresAt,
  });

  final String code;
  final CodeStatus status;
  final DateTime createdAt;
  final String createdBy;
  final DateTime? usedAt;
  final String? usedBy;
  final DateTime? expiresAt;

  bool get isExpired =>
      status == CodeStatus.expired ||
      (expiresAt != null && expiresAt!.isBefore(nowUtc()));

  /// True only when the code can still be redeemed.
  bool get isRedeemable => status == CodeStatus.unused && !isExpired;

  factory RegistrationCodeModel.fromMap(Map<String, dynamic> map, {String? code}) {
    final rawCode = asString(map['code'], asString(map['key'], code ?? ''));
    final rawStatus = map['status'];
    final CodeStatus status;
    if (rawStatus != null) {
      status = CodeStatus.fromValue(rawStatus);
    } else if (map['used'] != null) {
      final isUsed = map['used'] == true || map['used'].toString().toLowerCase() == 'true';
      status = isUsed ? CodeStatus.used : CodeStatus.unused;
    } else {
      status = CodeStatus.disabled;
    }

    return RegistrationCodeModel(
      code: rawCode,
      status: status,
      createdAt: parseIso(map['createdAt']) ?? parseIso(map['created_at']) ?? nowUtc(),
      createdBy: asString(map['createdBy']),
      usedAt: parseIso(map['usedAt']) ?? parseIso(map['usedDate']),
      usedBy: asNullableString(map['usedBy']),
      expiresAt: parseIso(map['expiresAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'code': code,
        'status': status.value,
        'createdAt': createdAt.toIsoUtc(),
        'createdBy': createdBy,
        'usedAt': usedAt?.toIsoUtc(),
        'usedBy': usedBy,
        'expiresAt': expiresAt?.toIsoUtc(),
      };
}
