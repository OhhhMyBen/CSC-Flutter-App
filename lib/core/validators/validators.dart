import '../../app/constants/app_constants.dart';

/// Reusable form/data validators. Each returns `null` when valid, otherwise a
/// user-friendly error message (compatible with `TextFormField.validator`).
class Validators {
  const Validators._();

  static final RegExp _email =
      RegExp(r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9\-]+(\.[A-Za-z0-9\-]+)*\.[A-Za-z]{2,}$');
  static final RegExp _username = RegExp(r'^[A-Za-z][A-Za-z0-9_]{3,19}$');
  static final RegExp _name = RegExp(r"^[A-Za-z][A-Za-z .'\-]*$");
  static final RegExp _code = RegExp(r'^[A-Za-z0-9\-]+$');
  static final RegExp _questionId = RegExp(r'^[A-Za-z0-9_\-]{3,30}$');
  static final RegExp _forbiddenKeyChars = RegExp(r'[.$#\[\]/]');

  static String? required(String? value, [String label = 'This field']) {
    if (value == null || value.trim().isEmpty) return '$label is required.';
    return null;
  }

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Email is required.';
    if (!_email.hasMatch(v)) return 'Enter a valid email address.';
    return null;
  }

  static String? username(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Username is required.';
    if (!_username.hasMatch(v)) {
      return 'Username must be 4-20 characters, start with a letter, and use only letters, numbers or underscores.';
    }
    return null;
  }

  /// Login accepts either an email address or a username.
  static String? emailOrUsername(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Email or username is required.';
    if (v.contains('@')) return email(v);
    if (!_username.hasMatch(v)) return 'Enter a valid email or username.';
    return null;
  }

  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Password is required.';
    if (v.length < 8) return 'Password must be at least 8 characters.';
    if (!RegExp(r'[A-Z]').hasMatch(v)) return 'Include at least one uppercase letter.';
    if (!RegExp(r'[a-z]').hasMatch(v)) return 'Include at least one lowercase letter.';
    if (!RegExp(r'\d').hasMatch(v)) return 'Include at least one number.';
    return null;
  }

  /// Only checks that something was entered (used on the login form so that
  /// older/legacy passwords are not rejected client-side).
  static String? passwordPresent(String? value) {
    if (value == null || value.isEmpty) return 'Password is required.';
    return null;
  }

  static String? confirmPassword(String? value, String? original) {
    if (value == null || value.isEmpty) return 'Please confirm your password.';
    if (value != original) return 'Passwords do not match.';
    return null;
  }

  static String? personName(
    String? value, {
    String label = 'Name',
    bool isRequired = true,
  }) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return isRequired ? '$label is required.' : null;
    if (v.length > 50) return '$label must be 50 characters or fewer.';
    if (!_name.hasMatch(v)) return '$label contains invalid characters.';
    return null;
  }

  /// Validates a birth date: must exist, not be in the future, and the user
  /// must be at least [AppConstants.minimumAge] years old.
  static String? birthDate(DateTime? value, {DateTime? now}) {
    if (value == null) return 'Birth date is required.';
    final today = now ?? DateTime.now();
    if (value.isAfter(today)) return 'Birth date cannot be in the future.';
    if (value.year < 1900) return 'Enter a valid birth date.';
    var age = today.year - value.year;
    final hadBirthday = today.month > value.month ||
        (today.month == value.month && today.day >= value.day);
    if (!hadBirthday) age -= 1;
    if (age < AppConstants.minimumAge) {
      return 'You must be at least ${AppConstants.minimumAge} years old.';
    }
    return null;
  }

  static String normalizeRegistrationCode(String value) =>
      value.trim().toUpperCase();

  static String? registrationCode(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Registration code is required.';
    if (v.length < 8 || v.length > 30 || !_code.hasMatch(v)) {
      return 'Enter a valid registration code (e.g. CSC-2026-1AAH8OY4).';
    }
    return null;
  }

  static String? categoryName(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Category name is required.';
    if (v.length > 50) return 'Category name must be 50 characters or fewer.';
    if (_forbiddenKeyChars.hasMatch(v)) {
      return 'Category name cannot contain . \$ # [ ] /';
    }
    return null;
  }

  static String? questionId(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Question ID is required.';
    if (!_questionId.hasMatch(v)) {
      return 'Question ID may only contain letters, numbers, - and _ (3-30 characters).';
    }
    return null;
  }

  static String? questionText(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Question text is required.';
    if (v.length < 5) return 'Question text is too short.';
    return null;
  }

  static String? choice(String? value, String key) {
    if (value == null || value.trim().isEmpty) return 'Choice $key is required.';
    return null;
  }

  static String? correctAnswer(String? value) {
    final v = value?.trim().toUpperCase() ?? '';
    if (v.isEmpty) return 'Correct answer is required.';
    if (!AppConstants.choiceKeys.contains(v)) {
      return 'Correct answer must be one of ${AppConstants.choiceKeys.join(', ')}.';
    }
    return null;
  }

  static String? difficulty(String? value) {
    final v = value?.trim().toLowerCase() ?? '';
    if (!AppConstants.difficulties.contains(v)) {
      return 'Difficulty must be one of ${AppConstants.difficulties.join(', ')}.';
    }
    return null;
  }
}
