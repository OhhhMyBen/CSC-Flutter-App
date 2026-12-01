import 'package:flutter/material.dart';

/// Centralised colour palette. Screens must use `Theme.of(context)` or these
/// semantic colours instead of hard-coding values.
class AppColors {
  const AppColors._();

  /// Brand seed used to generate the Material 3 colour schemes.
  static const Color seed = Color(0xFF1E4DB7);

  // Exam feedback colours (always paired with an icon/text, never colour only).
  static const Color correctLight = Color(0xFF1B7F3B);
  static const Color correctDark = Color(0xFF6FD08C);
  static const Color wrongLight = Color(0xFFB3261E);
  static const Color wrongDark = Color(0xFFF2B8B5);
  static const Color warningLight = Color(0xFF8A5A00);
  static const Color warningDark = Color(0xFFFFC857);

  static Color correct(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? correctDark
          : correctLight;

  static Color wrong(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? wrongDark : wrongLight;

  static Color warning(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? warningDark
          : warningLight;
}
