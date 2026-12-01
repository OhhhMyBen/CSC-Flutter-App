import 'dart:math';

import 'package:uuid/uuid.dart';

import '../../app/constants/app_constants.dart';

/// Identifier generation helpers.
class IdGenerator {
  const IdGenerator._();

  static const Uuid _uuid = Uuid();
  static const String _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';

  /// Random UUID v4 (exam sessions, results, etc.).
  static String uuid() => _uuid.v4();

  /// Short UUID-based question ID generator.
  static String questionId() => 'Q_${_uuid.v4().substring(0, 8).toUpperCase()}';

  /// Short UUID-based category ID generator.
  static String categoryId() => 'CAT_${_uuid.v4().substring(0, 8).toUpperCase()}';

  /// Generates a registration code of [AppConstants.registrationCodeLength]
  /// uppercase alphanumeric characters using a cryptographically secure RNG.
  static String registrationCode({Random? random}) {
    final rng = random ?? Random.secure();
    return List.generate(
      AppConstants.registrationCodeLength,
      (_) => _alphabet[rng.nextInt(_alphabet.length)],
    ).join();
  }
}
