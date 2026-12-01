import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';

import 'app_exception.dart';

/// Converts any thrown error into a friendly [AppException].
class ErrorMapper {
  const ErrorMapper._();

  static const String networkMessage =
      'Unable to connect to the server.\nPlease check your internet connection and try again.';

  static AppException map(Object error) {
    if (error is AppException) return error;

    // FirebaseAuthException extends FirebaseException, so check it first.
    if (error is FirebaseAuthException) {
      return AppException(_authMessage(error.code), code: error.code, cause: error);
    }
    if (error is FirebaseException) {
      return AppException(_databaseMessage(error.code), code: error.code, cause: error);
    }
    if (error is TimeoutException) {
      return AppException(
        'The server took too long to respond.\nPlease check your connection and try again.',
        code: 'timeout',
        cause: error,
      );
    }
    if (error is SocketException) {
      return AppException(networkMessage, code: 'network', cause: error);
    }
    return AppException(
      'Something went wrong. Please try again.',
      code: 'unknown',
      cause: error,
    );
  }

  static String _authMessage(String code) {
    switch (code) {
      case 'invalid-email':
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
        return 'Invalid email or password.';
      case 'user-disabled':
        return 'Your account has been disabled.';
      case 'email-already-in-use':
        return 'This email is already registered.';
      case 'weak-password':
        return 'Password is too weak. Use at least 8 characters with letters and numbers.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return networkMessage;
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled for this project.';
      case 'requires-recent-login':
        return 'Please sign in again to continue.';
      default:
        return 'Authentication failed. Please try again.';
    }
  }

  static String _databaseMessage(String code) {
    switch (code) {
      case 'permission-denied':
        return 'You do not have permission to perform this action.';
      case 'network-error':
      case 'disconnected':
      case 'unavailable':
        return networkMessage;
      case 'expired-token':
      case 'invalid-token':
        return 'Your session has expired. Please sign in again.';
      default:
        return 'Unable to complete the request. Please try again.';
    }
  }
}
