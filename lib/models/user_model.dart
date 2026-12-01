import '../core/extensions/date_time_extensions.dart';
import '../core/helpers/map_parsing.dart';

enum UserRole {
  student,
  admin;

  String get value => name;

  /// Unknown values fall back to the least-privileged role.
  static UserRole fromValue(Object? value) =>
      value?.toString().toLowerCase() == 'admin' ? admin : student;
}

enum AccountStatus {
  active,
  inactive,
  banned;

  String get value => name;

  String get label => name.toUpperCase();

  /// Unknown/missing values fail closed (treated as inactive).
  static AccountStatus fromValue(Object? value) {
    switch (value?.toString().toLowerCase()) {
      case 'active':
        return active;
      case 'banned':
        return banned;
      default:
        return inactive;
    }
  }
}

/// A registered user profile stored at `/users/{uid}`.
/// Passwords are never stored here; Firebase Authentication owns them.
class UserModel {
  const UserModel({
    required this.id,
    required this.firstName,
    required this.middleName,
    required this.lastName,
    required this.email,
    required this.username,
    required this.birthDate,
    required this.profession,
    required this.address,
    required this.role,
    required this.status,
    required this.registrationCode,
    required this.createdAt,
    required this.updatedAt,
    this.lastLoginAt,
  });

  final String id;
  final String firstName;
  final String middleName;
  final String lastName;
  final String email;
  final String username;

  /// `yyyy-MM-dd`
  final String birthDate;
  final String profession;
  final String address;
  final UserRole role;
  final AccountStatus status;
  final String registrationCode;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? lastLoginAt;

  bool get isAdmin => role == UserRole.admin;
  bool get isActive => status == AccountStatus.active;

  String get fullName {
    final parts = [firstName, middleName, lastName]
        .where((p) => p.trim().isNotEmpty)
        .join(' ');
    return parts.isEmpty ? username : parts;
  }

  /// Privacy-safe name for leaderboards: "Juan C."
  String get displayName {
    final last = lastName.trim();
    final first = firstName.trim().isEmpty ? username : firstName.trim();
    return last.isEmpty ? first : '$first ${last[0].toUpperCase()}.';
  }

  factory UserModel.fromMap(Map<String, dynamic> map, {String? id}) {
    final now = nowUtc();
    return UserModel(
      id: asString(map['id'], id ?? ''),
      firstName: asString(map['firstName']),
      middleName: asString(map['middleName']),
      lastName: asString(map['lastName']),
      email: asString(map['email']),
      username: asString(map['username']),
      birthDate: asString(map['birthDate']),
      profession: asString(map['profession']),
      address: asString(map['address']),
      role: UserRole.fromValue(map['role']),
      status: AccountStatus.fromValue(map['status']),
      registrationCode: asString(map['registrationCode']),
      createdAt: parseIso(map['createdAt']) ?? now,
      updatedAt: parseIso(map['updatedAt']) ?? now,
      lastLoginAt: parseIso(map['lastLoginAt']),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'firstName': firstName,
        'middleName': middleName,
        'lastName': lastName,
        'email': email,
        'username': username,
        'birthDate': birthDate,
        'profession': profession,
        'address': address,
        'role': role.value,
        'status': status.value,
        'registrationCode': registrationCode,
        'createdAt': createdAt.toIsoUtc(),
        'updatedAt': updatedAt.toIsoUtc(),
        'lastLoginAt': lastLoginAt?.toIsoUtc(),
      };
}
