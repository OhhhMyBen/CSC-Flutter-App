import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/errors/app_exception.dart';
import '../core/errors/error_mapper.dart';
import '../core/helpers/app_logger.dart';
import '../models/registration_request.dart';
import '../models/user_model.dart';
import '../repositories/auth_repository.dart';
import '../repositories/user_repository.dart';

enum AuthStatus {
  /// Waiting for Firebase to restore the session / load the profile.
  initializing,
  unauthenticated,

  /// Signed in and the account is `active`.
  authenticated,
  inactive,
  banned,

  /// Signed in but the profile could not be loaded (e.g. offline).
  error,
}

/// Holds authentication state and the signed-in user's profile.
///
/// The profile is *watched*, so if an admin changes the account status while
/// the student is using the app, the UI reacts immediately.
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required AuthRepository authRepository,
    required UserRepository userRepository,
  })  : _authRepository = authRepository,
        _userRepository = userRepository;

  static const String _tag = 'AuthProvider';

  final AuthRepository _authRepository;
  final UserRepository _userRepository;

  StreamSubscription<String?>? _authSub;
  StreamSubscription<UserModel?>? _profileSub;

  AuthStatus _status = AuthStatus.initializing;
  UserModel? _user;
  String? _errorMessage;
  bool _busy = false;
  bool _disposed = false;

  /// True while a new account is being created. Firebase signs the new user in
  /// before their profile is written, so the profile-missing check must be
  /// skipped until registration completes.
  bool _registering = false;

  /// Incremented on every auth change so stale async results are ignored.
  int _generation = 0;
  String? _lastLoginTouchedFor;

  AuthStatus get status => _status;
  UserModel? get user => _user;
  String? get errorMessage => _errorMessage;
  bool get isBusy => _busy;
  bool get isAuthenticated => _status == AuthStatus.authenticated;
  bool get isAdmin => isAuthenticated && (_user?.isAdmin ?? false);

  /// Starts listening to Firebase auth state. Safe to call more than once.
  void init() {
    _authSub ??= _authRepository.authUidChanges().listen(
      _onAuthChanged,
      onError: (Object e, StackTrace st) {
        AppLogger.error(_tag, 'Auth stream error', error: e, stackTrace: st);
        _errorMessage = ErrorMapper.map(e).message;
        _setStatus(AuthStatus.error);
      },
    );
  }

  Future<void> _onAuthChanged(String? uid) async {
    // The account exists before its profile does; register() re-runs this
    // once the profile has been written.
    if (uid != null && _registering) return;

    final generation = ++_generation;
    await _profileSub?.cancel();
    _profileSub = null;

    if (uid == null) {
      _user = null;
      _lastLoginTouchedFor = null;
      _setStatus(AuthStatus.unauthenticated);
      return;
    }

    try {
      final profile = await _userRepository.getUser(uid);
      if (generation != _generation) return; // superseded

      if (profile == null) {
        _errorMessage =
            'Your account profile could not be found. Please contact the administrator.';
        await _authRepository.signOut();
        return;
      }

      _applyProfile(profile);
      _profileSub = _userRepository.watchUser(uid).listen(
        _onProfileChanged,
        onError: (Object e) =>
            AppLogger.warn(_tag, 'Profile stream error (${e.runtimeType})'),
      );

      if (profile.isActive && _lastLoginTouchedFor != uid) {
        _lastLoginTouchedFor = uid;
        unawaited(_touchLastLogin(uid));
      }
    } on AppException catch (e) {
      if (generation != _generation) return;
      _errorMessage = e.message;
      _setStatus(AuthStatus.error);
    }
  }

  void _onProfileChanged(UserModel? profile) {
    if (profile == null) {
      // The profile was removed while signed in.
      unawaited(signOut());
      return;
    }
    _applyProfile(profile);
  }

  void _applyProfile(UserModel profile) {
    _user = profile;
    _errorMessage = null;
    switch (profile.status) {
      case AccountStatus.active:
        _setStatus(AuthStatus.authenticated);
      case AccountStatus.inactive:
        _setStatus(AuthStatus.inactive);
      case AccountStatus.banned:
        _setStatus(AuthStatus.banned);
    }
  }

  Future<void> _touchLastLogin(String uid) async {
    try {
      await _userRepository.touchLastLogin(uid);
    } on AppException {
      // Non-critical; already logged by the service layer.
    }
  }

  /// Signs in with an email **or** username plus password. Returns true on
  /// success. The resulting state change is delivered through the auth stream.
  Future<bool> signIn(String identifier, String password) async {
    _setBusy(true);
    _errorMessage = null;
    try {
      await _authRepository.signIn(identifier, password);
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _setBusy(false);
    }
  }

  /// Alias for [signIn] for backwards compatibility.
  Future<bool> signInWithEmail(String email, String password) =>
      signIn(email, password);

  /// Creates a student account with a registration code. On success the user
  /// is signed in and the UI moves to the home screen via the auth state.
  /// On failure [errorMessage] explains why and nothing is left half-created.
  Future<bool> register(RegistrationRequest request) async {
    _setBusy(true);
    _errorMessage = null;
    _registering = true;
    try {
      final uid = await _authRepository.register(request);
      _registering = false;
      await _onAuthChanged(uid); // load the freshly written profile
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _registering = false;
      _setBusy(false);
    }
  }

  /// Sends a password-reset email. Returns true on success.
  Future<bool> sendPasswordReset(String email) async {
    _setBusy(true);
    _errorMessage = null;
    try {
      await _authRepository.sendPasswordReset(email);
      return true;
    } on AppException catch (e) {
      _errorMessage = e.message;
      return false;
    } finally {
      _setBusy(false);
    }
  }

  /// Retries loading the profile after an [AuthStatus.error].
  Future<void> retry() async {
    final uid = _authRepository.currentUid;
    _setStatus(AuthStatus.initializing);
    await _onAuthChanged(uid);
  }

  Future<void> signOut() async {
    try {
      await _authRepository.signOut();
    } on AppException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
    }
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  void _setBusy(bool value) {
    _busy = value;
    _safeNotify();
  }

  void _setStatus(AuthStatus status) {
    _status = status;
    _safeNotify();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}
