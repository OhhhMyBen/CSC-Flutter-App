import 'package:csc_app/core/errors/app_exception.dart';
import 'package:csc_app/repositories/auth_repository.dart';
import 'package:csc_app/services/firebase_auth_service.dart';
import 'package:csc_app/services/firebase_database_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

class MockUser extends Fake implements User {
  MockUser(this._uid, this._email);
  final String _uid;
  final String _email;

  @override
  String get uid => _uid;

  @override
  String? get email => _email;
}

class FakeAuthService extends Fake implements FirebaseAuthService {
  final Map<String, String> existingAccounts = {}; // email -> uid
  int createUserCalls = 0;
  String? lastCreatedEmail;

  @override
  Future<User> signInWithEmail(String email, String password) async {
    final clean = email.trim().toLowerCase();
    if (existingAccounts.containsKey(clean)) {
      return MockUser(existingAccounts[clean]!, clean);
    }
    throw const AppException(
      'The password or email is invalid.',
      code: 'invalid-credential',
    );
  }

  @override
  Future<User> createUser(String email, String password) async {
    createUserCalls++;
    lastCreatedEmail = email;
    final uid = 'gen_uid_$createUserCalls';
    existingAccounts[email.trim().toLowerCase()] = uid;
    return MockUser(uid, email);
  }
}

class FakeDatabaseService extends Fake implements FirebaseDatabaseService {
  final Map<String, dynamic> storage = {};

  @override
  Future<Map<String, dynamic>?> getMap(String path) async {
    final val = storage[path];
    if (val is Map<String, dynamic>) return val;
    return null;
  }

  @override
  Future<void> update(Map<String, Object?> updates) async {
    updates.forEach((key, value) {
      if (value == null) {
        storage.remove(key);
      } else {
        storage[key] = value;
      }
    });
  }
}

void main() {
  late FakeAuthService authService;
  late FakeDatabaseService dbService;
  late FirebaseAuthRepository repository;

  setUp(() {
    authService = FakeAuthService();
    dbService = FakeDatabaseService();
    repository = FirebaseAuthRepository(authService, dbService);
  });

  test('signIn returns uid directly when account exists in Auth', () async {
    authService.existingAccounts['test@cscapp.com'] = 'uid_999';
    final uid = await repository.signIn('test@cscapp.com', 'pass123');
    expect(uid, 'uid_999');
    expect(authService.createUserCalls, 0);
  });

  test('signIn auto-provisions legacy username found in /activation_keys', () async {
    dbService.storage['activation_keys'] = {
      'CSC-2026-KEY1': {
        'used': true,
        'usedBy': 'Dexter',
        'usedDate': '2026-07-01',
      }
    };

    final uid = await repository.signIn('Dexter', 'newpassword123');
    expect(uid, 'gen_uid_1');
    expect(authService.createUserCalls, 1);
    expect(authService.lastCreatedEmail, 'dexter@cscapp.local');

    // Verify DB update
    expect(dbService.storage['usernames/dexter'], {
      'uid': 'gen_uid_1',
      'email': 'dexter@cscapp.local',
    });
    final userProfile = dbService.storage['users/gen_uid_1'] as Map<String, dynamic>?;
    expect(userProfile, isNotNull);
    expect(userProfile!['username'], 'Dexter');
    expect(userProfile['registrationCode'], 'CSC-2026-KEY1');
  });

  test('signIn auto-provisions legacy user found in /users map', () async {
    dbService.storage['users'] = {
      'legacy_uid_iccasour': {
        'username': 'iccasour',
        'email': 'iccasour@example.com',
        'firstName': 'Icca',
        'lastName': 'Sour',
        'role': 'student',
        'status': 'active',
      }
    };

    final uid = await repository.signIn('iccasour', 'pass1234');
    expect(uid, 'gen_uid_1');
    expect(authService.createUserCalls, 1);
    expect(authService.lastCreatedEmail, 'iccasour@example.com');
    expect(dbService.storage['usernames/iccasour'], {
      'uid': 'gen_uid_1',
      'email': 'iccasour@example.com',
    });
  });

  test('signIn rethrows invalid-credential when user not in Auth and not in DB', () async {
    expect(
      () => repository.signIn('unknown_user', 'pass1234'),
      throwsA(isA<AppException>().having((e) => e.code, 'code', 'invalid-credential')),
    );
    expect(authService.createUserCalls, 0);
  });
}
