import 'package:firebase_auth/firebase_auth.dart';

import '../core/helpers/firebase_guard.dart';

/// Thin wrapper around FirebaseAuth. All failures surface as `AppException`.
class FirebaseAuthService {
  FirebaseAuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  static const String _tag = 'FirebaseAuth';

  final FirebaseAuth _auth;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<User> signInWithEmail(String email, String password) {
    return guardFirebase(_tag, () async {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return credential.user!;
    });
  }

  Future<User> createUser(String email, String password) {
    return guardFirebase(_tag, () async {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return credential.user!;
    });
  }

  Future<void> sendPasswordResetEmail(String email) {
    return guardFirebase(
      _tag,
      () => _auth.sendPasswordResetEmail(email: email.trim()),
    );
  }

  Future<void> signOut() => guardFirebase(_tag, _auth.signOut);

  /// Used to roll back a half-finished registration.
  Future<void> deleteCurrentUser() {
    return guardFirebase(_tag, () async => _auth.currentUser?.delete());
  }
}
