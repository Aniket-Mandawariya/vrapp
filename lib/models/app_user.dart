/// Represents one of the two shared users (e.g., "Vijay Kumar" or "Partner").
class AppUser {
  final String id;
  final String name;
  final String pinCode;
  final String role;
  final String recoveryCode;

  const AppUser({
    required this.id,
    required this.name,
    required this.pinCode,
    required this.role,
    this.recoveryCode = '112233',
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'User',
      pinCode: json['pin_code'] as String? ?? '',
      role: json['role'] as String? ?? 'partner',
      recoveryCode: json['recovery_code'] as String? ?? '112233',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'pin_code': pinCode,
        'role': role,
        'recovery_code': recoveryCode,
      };
}
