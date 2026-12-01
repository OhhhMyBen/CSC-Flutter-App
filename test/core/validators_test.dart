import 'package:csc_app/core/validators/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('email', () {
    test('accepts valid emails', () {
      expect(Validators.email('juan@gmail.com'), isNull);
      expect(Validators.email('  juan.dela+cruz@mail.example.ph '), isNull);
    });
    test('rejects invalid emails', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email(null), isNotNull);
      expect(Validators.email('juan'), isNotNull);
      expect(Validators.email('juan@'), isNotNull);
      expect(Validators.email('juan@gmail'), isNotNull);
      expect(Validators.email('@gmail.com'), isNotNull);
    });
  });

  group('username', () {
    test('accepts valid usernames', () {
      expect(Validators.username('juancruz'), isNull);
      expect(Validators.username('juan_cruz1'), isNull);
    });
    test('rejects invalid usernames', () {
      expect(Validators.username(''), isNotNull);
      expect(Validators.username('abc'), isNotNull); // too short
      expect(Validators.username('1juan'), isNotNull); // starts with digit
      expect(Validators.username('juan cruz'), isNotNull);
      expect(Validators.username('a' * 21), isNotNull);
    });
  });

  group('emailOrUsername', () {
    test('accepts either form', () {
      expect(Validators.emailOrUsername('juan@gmail.com'), isNull);
      expect(Validators.emailOrUsername('juancruz'), isNull);
    });
    test('rejects bad input', () {
      expect(Validators.emailOrUsername(''), isNotNull);
      expect(Validators.emailOrUsername('bad@'), isNotNull);
      expect(Validators.emailOrUsername('a b'), isNotNull);
    });
  });

  group('password', () {
    test('accepts strong passwords', () {
      expect(Validators.password('Passw0rdX'), isNull);
    });
    test('rejects weak passwords', () {
      expect(Validators.password(''), isNotNull);
      expect(Validators.password('Sh0rt'), isNotNull);
      expect(Validators.password('alllowercase1'), isNotNull);
      expect(Validators.password('ALLUPPERCASE1'), isNotNull);
      expect(Validators.password('NoNumbersHere'), isNotNull);
    });
    test('confirmPassword must match', () {
      expect(Validators.confirmPassword('abc', 'abc'), isNull);
      expect(Validators.confirmPassword('abc', 'abd'), isNotNull);
      expect(Validators.confirmPassword('', 'abd'), isNotNull);
    });
  });

  group('personName', () {
    test('validates names', () {
      expect(Validators.personName("Mary-Ann O'Neil Jr."), isNull);
      expect(Validators.personName('', label: 'First name'), isNotNull);
      expect(Validators.personName('', isRequired: false), isNull);
      expect(Validators.personName('J0hn'), isNotNull);
      expect(Validators.personName('a' * 51), isNotNull);
    });
  });

  group('birthDate', () {
    final now = DateTime(2026, 10, 7);
    test('rejects missing, future, ancient and too-young dates', () {
      expect(Validators.birthDate(null, now: now), isNotNull);
      expect(Validators.birthDate(DateTime(2027, 1, 1), now: now), isNotNull);
      expect(Validators.birthDate(DateTime(1899, 1, 1), now: now), isNotNull);
      expect(Validators.birthDate(DateTime(2020, 1, 1), now: now), isNotNull);
    });
    test('accepts valid dates and checks birthday boundary', () {
      expect(Validators.birthDate(DateTime(2000, 1, 1), now: now), isNull);
      // Turns 13 on 2026-10-08, so on 2026-10-07 still 12.
      expect(Validators.birthDate(DateTime(2013, 10, 8), now: now), isNotNull);
      expect(Validators.birthDate(DateTime(2013, 10, 7), now: now), isNull);
    });
  });

  group('registrationCode', () {
    test('accepts alphanumeric codes and activation keys with hyphens', () {
      expect(Validators.registrationCode('A7K9P2Q8L4M6X1Z5N3BC'), isNull);
      expect(Validators.registrationCode('CSC-2026-1AAH8OY4'), isNull);
      expect(Validators.registrationCode(''), isNotNull);
      expect(Validators.registrationCode('SHORT'), isNotNull);
      expect(Validators.registrationCode('A7K9P2Q8L4M6X1Z5N3B!'), isNotNull);
      expect(Validators.registrationCode('A' * 31), isNotNull);
    });
    test('normalizes to upper case', () {
      expect(Validators.normalizeRegistrationCode(' abc123 '), 'ABC123');
    });
  });

  group('question validators', () {
    test('category name rejects forbidden key characters', () {
      expect(Validators.categoryName('General Information'), isNull);
      expect(Validators.categoryName(''), isNotNull);
      expect(Validators.categoryName('Bad/Name'), isNotNull);
      expect(Validators.categoryName('Bad.Name'), isNotNull);
      expect(Validators.categoryName(r'Bad$Name'), isNotNull);
    });
    test('question id', () {
      expect(Validators.questionId('GI000001'), isNull);
      expect(Validators.questionId(''), isNotNull);
      expect(Validators.questionId('a b'), isNotNull);
    });
    test('correct answer', () {
      expect(Validators.correctAnswer('b'), isNull);
      expect(Validators.correctAnswer('E'), isNotNull);
      expect(Validators.correctAnswer(''), isNotNull);
    });
    test('difficulty', () {
      expect(Validators.difficulty('Easy'), isNull);
      expect(Validators.difficulty('impossible'), isNotNull);
    });
    test('choice and question text', () {
      expect(Validators.choice('text', 'A'), isNull);
      expect(Validators.choice(' ', 'A'), isNotNull);
      expect(Validators.questionText('What is the capital?'), isNull);
      expect(Validators.questionText('Hi'), isNotNull);
    });
  });
}
