import 'dart:convert';

import '../core/helpers/map_parsing.dart';

/// License activation key stored at `/activation_keys/{key}`.
class ActivationKeyModel {
  const ActivationKeyModel({
    required this.key,
    required this.createdAt,
    required this.used,
    required this.usedBy,
    required this.usedDate,
  });

  final String key;
  final String createdAt;
  final bool used;
  final String usedBy;
  final String usedDate;

  bool get isRedeemable => !used;

  factory ActivationKeyModel.fromMap(Map<String, dynamic> map, {String? key}) {
    final rawKey = asString(map['key'], key ?? '');
    final isUsed = map['used'] == true || map['used'].toString().toLowerCase() == 'true';
    return ActivationKeyModel(
      key: rawKey,
      createdAt: asString(map['createdAt']),
      used: isUsed,
      usedBy: asString(map['usedBy']),
      usedDate: asString(map['usedDate']),
    );
  }

  factory ActivationKeyModel.fromJson(String source) =>
      ActivationKeyModel.fromMap(jsonDecode(source) as Map<String, dynamic>);

  Map<String, dynamic> toMap() => {
        'key': key,
        'createdAt': createdAt,
        'used': used,
        'usedBy': usedBy,
        'usedDate': usedDate,
      };

  String toJson() => jsonEncode(toMap());
}
