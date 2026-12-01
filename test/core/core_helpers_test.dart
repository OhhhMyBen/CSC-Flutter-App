import 'dart:async';
import 'dart:io';

import 'package:csc_app/core/errors/app_exception.dart';
import 'package:csc_app/core/errors/error_mapper.dart';
import 'package:csc_app/core/helpers/app_logger.dart';
import 'package:csc_app/core/utils/id_generator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ErrorMapper', () {
    test('maps auth credential errors to a friendly message', () {
      for (final code in ['wrong-password', 'user-not-found', 'invalid-credential']) {
        final e = ErrorMapper.map(FirebaseAuthException(code: code));
        expect(e.message, 'Invalid email or password.');
        expect(e.code, code);
      }
    });

    test('maps permission-denied database errors', () {
      final e = ErrorMapper.map(
        FirebaseException(plugin: 'firebase_database', code: 'permission-denied'),
      );
      expect(e.message, contains('permission'));
    });

    test('maps network, timeout and unknown errors', () {
      expect(ErrorMapper.map(const SocketException('x')).code, 'network');
      expect(ErrorMapper.map(TimeoutException('x')).code, 'timeout');
      final unknown = ErrorMapper.map(StateError('boom'));
      expect(unknown.code, 'unknown');
      expect(unknown.message, isNot(contains('boom')));
    });

    test('passes AppException through unchanged', () {
      const original = AppException('hi', code: 'x');
      expect(identical(ErrorMapper.map(original), original), isTrue);
    });
  });

  group('AppLogger', () {
    test('redacts passwords and tokens', () {
      final out = AppLogger.redact('login password=Secret123 token: abc.def done');
      expect(out, isNot(contains('Secret123')));
      expect(out, isNot(contains('abc.def')));
      expect(out, contains('<redacted>'));
    });
  });

  group('IdGenerator', () {
    test('registration codes are 20 uppercase alphanumeric characters', () {
      final codes = {for (var i = 0; i < 200; i++) IdGenerator.registrationCode()};
      expect(codes.length, 200); // effectively unique
      for (final code in codes) {
        expect(code.length, 20);
        expect(RegExp(r'^[A-Z0-9]{20}$').hasMatch(code), isTrue);
      }
    });
  });
}
