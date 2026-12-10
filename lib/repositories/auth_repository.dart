import '../app/constants/firebase_paths.dart';
import '../core/errors/app_exception.dart';
import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/app_logger.dart';
import '../core/helpers/map_parsing.dart';
import '../core/validators/validators.dart';
import '../models/registration_code_model.dart';
import '../models/registration_request.dart';
import '../models/user_model.dart';
import '../services/firebase_auth_service.dart';
import '../services/firebase_database_service.dart';
import '../services/registration_code_service.dart';

/// Authentication and registration operations exposed to providers.
abstract class AuthRepository {
  /// Emits the signed-in user's uid, or null when signed out.
  Stream<String?> authUidChanges();

  String? get currentUid;

  /// Signs in with an email address **or** a username. Returns the uid.
  Future<String> signIn(String identifier, String password);

  /// Registers a new student account using a single-use registration code.
  /// Returns the new uid; the user is left signed in.
  Future<String> register(RegistrationRequest request);

  Future<void> sendPasswordReset(String email);

  Future<void> signOut();
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._authService, this._db);

  static const String _tag = 'AuthRepository';

  final FirebaseAuthService _authService;
  final FirebaseDatabaseService _db;

  @override
  Stream<String?> authUidChanges() =>
      _authService.authStateChanges().map((user) => user?.uid);

  @override
  String? get currentUid => _authService.currentUser?.uid;

  @override
  Future<String> signIn(String identifier, String password) async {
    final id = identifier.trim();
    // Username or redeemed registration code -> email lookup, then email/password sign-in.
    final email = id.contains('@') ? id : await _resolveEmail(id);
    try {
      final user = await _authService.signInWithEmail(email, password);
      return user.uid;
    } on AppException catch (e) {
      if (e.code == 'user-not-found' || e.code == 'invalid-credential') {
        final existingData = await _findExistingUserData(id, email);
        if (existingData != null) {
          try {
            return await _provisionLegacyUser(existingData, email, password);
          } on AppException catch (provisionErr) {
            if (provisionErr.code == 'email-already-in-use') {
              throw e;
            }
            rethrow;
          }
        }
      }
      rethrow;
    }
  }

  Future<String> _resolveEmail(String identifier) async {
    try {
      // Check if the user entered a registration/activation code directly.
      if (Validators.registrationCode(identifier) == null) {
        final normCode = Validators.normalizeRegistrationCode(identifier);
        final rawCode = await _db.getMap(FirebasePaths.activationKey(normCode)) ??
            await _db.getMap(FirebasePaths.registrationCode(normCode));
        if (rawCode != null) {
          final model = RegistrationCodeModel.fromMap(rawCode, code: normCode);
          if (model.status == CodeStatus.unused) {
            throw const AppException(
              'This registration code has not been activated yet. Tap "Create account" to register with this code first.',
              code: 'code-unredeemed',
            );
          }
          final usedBy = model.usedBy?.trim() ?? '';
          if (usedBy.isNotEmpty) {
            final userNode = await _db.getMap(FirebasePaths.user(usedBy));
            if (userNode != null) {
              final userEmail = asString(userNode['email']);
              if (userEmail.isNotEmpty) return userEmail;
            }
            return await _resolveUsernameEmail(usedBy);
          }
        }
      }
      return await _resolveUsernameEmail(identifier);
    } on AppException {
      rethrow;
    } catch (e) {
      AppLogger.warn(_tag, 'Database lookup during email resolution failed ($e)');
    }
    return '${identifier.toLowerCase()}@cscapp.local';
  }

  Future<String> _resolveUsernameEmail(String username) async {
    try {
      final entry = await _db.getMap(FirebasePaths.username(username));
      var email = entry == null ? '' : asString(entry['email']);
      if (email.isEmpty) {
        final usersMap = await _db.getMap('users');
        if (usersMap != null) {
          for (final e in usersMap.entries) {
            final val = toStringMap(e.value);
            if (asString(val['username']).toLowerCase() == username.toLowerCase() ||
                e.key.toLowerCase() == username.toLowerCase()) {
              email = asString(val['email']);
              if (email.isNotEmpty) break;
            }
          }
        }
      }
      if (email.isNotEmpty) return email;
    } catch (e) {
      AppLogger.warn(_tag, 'Database lookup during email resolution failed ($e)');
    }
    return '${username.toLowerCase()}@cscapp.local';
  }

  Future<Map<String, dynamic>?> _findExistingUserData(
    String identifier,
    String resolvedEmail,
  ) async {
    try {
      final cleanId = identifier.trim();
      final usernameKey = cleanId.toLowerCase();
      final prefixKey = cleanId.contains('@') ? cleanId.split('@').first.toLowerCase() : usernameKey;

      // 1. Check /usernames/$cleanId and /usernames/$prefixKey
      final usernameNode = await _db.getMap(FirebasePaths.username(cleanId)) ??
          await _db.getMap(FirebasePaths.username(usernameKey)) ??
          await _db.getMap(FirebasePaths.username(prefixKey));
      if (usernameNode != null) {
        return {
          'username': asString(usernameNode['username'], prefixKey),
          'email': asString(usernameNode['email'], resolvedEmail),
          'uid': asString(usernameNode['uid']),
        };
      }

      // 2. Check /emails/$resolvedEmail
      if (resolvedEmail.contains('@')) {
        final emailNode = await _db.getMap(FirebasePaths.email(resolvedEmail));
        if (emailNode != null) {
          return {
            'username': prefixKey,
            'email': resolvedEmail,
            'uid': asString(emailNode['uid']),
          };
        }
      }

      // 3. Search /users node
      final usersMap = await _db.getMap('users');
      if (usersMap != null) {
        for (final entry in usersMap.entries) {
          final val = toStringMap(entry.value);
          final uName = asString(val['username']).toLowerCase();
          final uEmail = asString(val['email']).toLowerCase();
          if (uName == usernameKey ||
              uName == prefixKey ||
              (resolvedEmail.isNotEmpty && uEmail == resolvedEmail.toLowerCase()) ||
              entry.key.toLowerCase() == usernameKey ||
              entry.key.toLowerCase() == prefixKey) {
            return {
              'username': asString(val['username'], prefixKey),
              'email': asString(val['email'], resolvedEmail),
              'uid': entry.key,
              'profile': val,
            };
          }
        }
      }

      // 4. Search /activation_keys for usedBy
      final keysMap = await _db.getMap('activation_keys');
      if (keysMap != null) {
        for (final entry in keysMap.entries) {
          final val = toStringMap(entry.value);
          final usedBy = asString(val['usedBy']).toLowerCase();
          if (usedBy.isNotEmpty && (usedBy == usernameKey || usedBy == prefixKey)) {
            return {
              'username': asString(val['usedBy'], prefixKey),
              'email': resolvedEmail,
              'activationKey': entry.key,
            };
          }
        }
      }

      // 5. Search /history node for userIdentifier
      final historyMap = await _db.getMap('history');
      if (historyMap != null) {
        for (final parentEntry in historyMap.entries) {
          final parentMap = toStringMap(parentEntry.value);
          for (final sessionEntry in parentMap.entries) {
            final val = toStringMap(sessionEntry.value);
            final userIdent = asString(val['userIdentifier']).toLowerCase();
            if (userIdent.isNotEmpty && (userIdent == usernameKey || userIdent == prefixKey)) {
              return {
                'username': asString(val['userIdentifier'], prefixKey),
                'email': resolvedEmail,
              };
            }
          }
        }
      }
    } catch (e) {
      AppLogger.warn(_tag, 'Database lookup during _findExistingUserData failed ($e)');
    }

    return null;
  }

  Future<String> _provisionLegacyUser(
    Map<String, dynamic> legacyData,
    String email,
    String password,
  ) async {
    final username = asString(legacyData['username'], email.split('@').first);
    final userEmail = asString(legacyData['email'], email);

    final authUser = await _authService.createUser(userEmail, password);
    final uid = authUser.uid;

    final now = nowUtc();
    final existingProfile = legacyData['profile'] as Map<String, dynamic>?;

    final profile = existingProfile != null
        ? UserModel.fromMap(existingProfile, id: uid)
        : UserModel(
            id: uid,
            firstName: username,
            middleName: '',
            lastName: '',
            email: userEmail,
            username: username,
            birthDate: '2000-01-01',
            profession: 'Student',
            address: 'Philippines',
            role: username.toLowerCase() == 'admin' ? UserRole.admin : UserRole.student,
            status: AccountStatus.active,
            registrationCode: asString(legacyData['activationKey'], 'LEGACY-USER'),
            createdAt: now,
            updatedAt: now,
          );

    final updatedProfileMap = profile.toMap();
    updatedProfileMap['id'] = uid;

    await _db.update({
      FirebasePaths.user(uid): updatedProfileMap,
      FirebasePaths.username(username): {'uid': uid, 'email': userEmail},
      FirebasePaths.email(userEmail): {'uid': uid},
    });

    return uid;
  }

  @override
  Future<String> register(RegistrationRequest request) async {
    final email = request.email.trim().toLowerCase();
    final username = request.username.trim();
    final code = Validators.normalizeRegistrationCode(request.registrationCode);

    // 1. Pre-flight checks (friendly messages; rules re-enforce them below).
    String codePath = FirebasePaths.registrationCode(code);
    Map<String, dynamic>? rawCode = await _db.getMap(codePath);
    if (rawCode == null) {
      codePath = FirebasePaths.activationKey(code);
      rawCode = await _db.getMap(codePath);
    }
    final model = rawCode == null
        ? null
        : RegistrationCodeModel.fromMap(rawCode, code: code);
    final codeError = RegistrationCodeService.checkRedeemable(model);
    if (codeError != null) throw codeError;

    if (await _db.exists(FirebasePaths.username(username))) {
      throw const AppException('This username is already taken.', code: 'username-taken');
    }
    if (await _db.exists(FirebasePaths.email(email))) {
      throw const AppException(
        'This email is already registered.',
        code: 'email-taken',
      );
    }

    // 2. Create the Firebase Authentication account (owns the password).
    final authUser = await _authService.createUser(email, request.password);
    final uid = authUser.uid;

    // 3. One atomic write: profile, lookups and code redemption together.
    //    If any rule rejects it (e.g. someone just took the username or used
    //    the code), nothing is written.
    final now = nowUtc();
    final profile = UserModel(
      id: uid,
      firstName: request.firstName.trim(),
      middleName: request.middleName.trim(),
      lastName: request.lastName.trim(),
      email: email,
      username: username,
      birthDate: request.birthDate.toDateOnly(),
      profession: request.profession,
      address: request.address.trim(),
      role: UserRole.student,
      status: AccountStatus.active,
      registrationCode: code,
      createdAt: now,
      updatedAt: now,
    );

    try {
      await _db.update({
        FirebasePaths.user(uid): profile.toMap(),
        FirebasePaths.username(username): {'uid': uid, 'email': email},
        FirebasePaths.email(email): {'uid': uid},
        codePath: RegistrationCodeService.redeemedNode(
          rawCode!,
          code: code,
          uid: uid,
          username: username,
          now: now,
        ),
      });
    } on AppException catch (e) {
      AppLogger.warn(_tag, 'Registration write failed (${e.code}); rolling back');
      await _rollback();
      if (e.code == 'permission-denied') {
        throw const AppException(
          'Registration could not be completed. The username, email or registration code may have just been taken. Please try again.',
          code: 'registration-conflict',
        );
      }
      rethrow;
    }
    return uid;
  }

  /// Removes the half-created auth account so the email can be reused.
  Future<void> _rollback() async {
    try {
      await _authService.deleteCurrentUser();
    } catch (_) {
      try {
        await _authService.signOut();
      } catch (_) {
        // Nothing more we can do; already logged by the service layer.
      }
    }
  }

  @override
  Future<void> sendPasswordReset(String email) =>
      _authService.sendPasswordResetEmail(email);

  @override
  Future<void> signOut() => _authService.signOut();
}
