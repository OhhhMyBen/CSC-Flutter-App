import 'dart:async';

import 'package:csc_app/core/errors/app_exception.dart';
import 'package:csc_app/models/registration_request.dart';
import 'package:csc_app/models/exam_session_history_model.dart';
import 'package:csc_app/models/question_model.dart';
import 'package:csc_app/models/user_model.dart';
import 'package:csc_app/providers/auth_provider.dart';
import 'package:csc_app/repositories/auth_repository.dart';
import 'package:csc_app/repositories/user_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAuthRepository implements AuthRepository {
  final StreamController<String?> controller = StreamController<String?>.broadcast();
  String? uid;
  bool failSignIn = false;
  bool failRegister = false;
  int signOutCalls = 0;
  int registerCalls = 0;
  String? lastIdentifier;

  /// Runs after the fake "creates the Firebase account" but before the profile
  /// would be written, mirroring the real registration order.
  void Function()? beforeRegisterReturns;

  @override
  Stream<String?> authUidChanges() => controller.stream;

  @override
  String? get currentUid => uid;

  @override
  Future<String> signIn(String identifier, String password) async {
    lastIdentifier = identifier;
    if (failSignIn) throw const AppException('Invalid email or password.');
    uid = 'uid1';
    controller.add(uid);
    return 'uid1';
  }

  @override
  Future<String> register(RegistrationRequest request) async {
    if (failRegister) throw const AppException('Registration code is invalid.');
    uid = 'uid1';
    // Firebase signs the new user in before their profile exists.
    controller.add(uid);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    registerCalls++;
    beforeRegisterReturns?.call();
    return 'uid1';
  }

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> signOut() async {
    signOutCalls++;
    uid = null;
    controller.add(null);
  }
}

class FakeUserRepository implements UserRepository {
  UserModel? profile;
  final StreamController<UserModel?> controller =
      StreamController<UserModel?>.broadcast();
  int touchCalls = 0;
  bool failGet = false;

  @override
  Future<UserModel?> getUser(String uid) async {
    if (failGet) throw const AppException('offline');
    return profile;
  }

  @override
  Stream<UserModel?> watchUser(String uid) => controller.stream;

  @override
  Future<void> touchLastLogin(String uid) async => touchCalls++;

  @override
  Future<void> updateProfile(
    String uid, {
    required String firstName,
    required String middleName,
    required String lastName,
    required String profession,
    required String address,
  }) async {}

  @override
  Future<String> resolveUserKey(String uid, {String? email, String? username}) async => uid;

  @override
  Future<void> recordPracticeResult({
    required String userKey,
    required int correctCount,
    required int wrongCount,
    required List<String> completedQuestionIds,
    required List<Map<String, dynamic>> weakQuestions,
    required ExamSessionHistoryModel historySession,
  }) async {}

  @override
  Future<void> recordWeakTopicOutcomes({
    required String uid,
    required List<QuestionModel> questions,
    required Map<String, String> userAnswers,
  }) async {}
}

UserModel user({
  AccountStatus status = AccountStatus.active,
  UserRole role = UserRole.student,
}) {
  return UserModel.fromMap({
    'firstName': 'Juan',
    'lastName': 'Cruz',
    'email': 'juan@gmail.com',
    'username': 'juancruz',
    'role': role.value,
    'status': status.value,
  }, id: 'uid1');
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  late FakeAuthRepository auth;
  late FakeUserRepository users;
  late AuthProvider provider;

  setUp(() {
    auth = FakeAuthRepository();
    users = FakeUserRepository();
    provider = AuthProvider(authRepository: auth, userRepository: users)..init();
  });

  tearDown(() => provider.dispose());

  test('starts initializing, then unauthenticated when signed out', () async {
    expect(provider.status, AuthStatus.initializing);
    auth.controller.add(null);
    await settle();
    expect(provider.status, AuthStatus.unauthenticated);
  });

  test('active student becomes authenticated and last login is touched', () async {
    users.profile = user();
    auth.controller.add('uid1');
    await settle();
    expect(provider.status, AuthStatus.authenticated);
    expect(provider.isAdmin, isFalse);
    expect(users.touchCalls, 1);
  });

  test('admin role is exposed only when active', () async {
    users.profile = user(role: UserRole.admin);
    auth.controller.add('uid1');
    await settle();
    expect(provider.isAdmin, isTrue);
  });

  test('inactive and banned accounts are blocked and not touched', () async {
    users.profile = user(status: AccountStatus.inactive);
    auth.controller.add('uid1');
    await settle();
    expect(provider.status, AuthStatus.inactive);
    expect(provider.isAuthenticated, isFalse);
    expect(provider.isAdmin, isFalse);
    expect(users.touchCalls, 0);

    users.profile = user(status: AccountStatus.banned, role: UserRole.admin);
    auth.controller.add('uid2');
    await settle();
    expect(provider.status, AuthStatus.banned);
    expect(provider.isAdmin, isFalse); // banned admins have no privileges
  });

  test('reacts live when an admin bans the user while signed in', () async {
    users.profile = user();
    auth.controller.add('uid1');
    await settle();
    expect(provider.status, AuthStatus.authenticated);

    users.controller.add(user(status: AccountStatus.banned));
    await settle();
    expect(provider.status, AuthStatus.banned);

    users.controller.add(user());
    await settle();
    expect(provider.status, AuthStatus.authenticated);
  });

  test('missing profile signs the user out with an error message', () async {
    users.profile = null;
    auth.controller.add('uid1');
    await settle();
    expect(auth.signOutCalls, 1);
    expect(provider.status, AuthStatus.unauthenticated);
    expect(provider.errorMessage, contains('profile'));
  });

  test('profile load failure shows error state and can retry', () async {
    users.failGet = true;
    auth.uid = 'uid1';
    auth.controller.add('uid1');
    await settle();
    expect(provider.status, AuthStatus.error);
    expect(provider.errorMessage, 'offline');

    users.failGet = false;
    users.profile = user();
    await provider.retry();
    await settle();
    expect(provider.status, AuthStatus.authenticated);
  });

  test('sign-in failure surfaces a friendly message', () async {
    auth.failSignIn = true;
    final ok = await provider.signInWithEmail('a@b.com', 'x');
    expect(ok, isFalse);
    expect(provider.errorMessage, 'Invalid email or password.');
    expect(provider.isBusy, isFalse);
    provider.clearError();
    expect(provider.errorMessage, isNull);
  });

  test('successful sign-in then sign-out returns to unauthenticated', () async {
    users.profile = user();
    expect(await provider.signInWithEmail('a@b.com', 'x'), isTrue);
    await settle();
    expect(provider.status, AuthStatus.authenticated);
    await provider.signOut();
    await settle();
    expect(provider.status, AuthStatus.unauthenticated);
    expect(provider.user, isNull);
  });
}
