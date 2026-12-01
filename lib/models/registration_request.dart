/// Data collected by the registration form. Never persisted as-is: the
/// password goes only to Firebase Authentication.
class RegistrationRequest {
  const RegistrationRequest({
    required this.firstName,
    required this.middleName,
    required this.lastName,
    required this.email,
    required this.username,
    required this.birthDate,
    required this.profession,
    required this.address,
    required this.registrationCode,
    required this.password,
  });

  final String firstName;
  final String middleName;
  final String lastName;
  final String email;
  final String username;
  final DateTime birthDate;
  final String profession;
  final String address;
  final String registrationCode;
  final String password;
}
