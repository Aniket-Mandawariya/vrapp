/// Represents one of the two shared users (e.g., "Papa" or "Partner").
class AppUser {
  final String id;
  final String name;
  final String pinCode;
  final String role;

  const AppUser({
    required this.id,
    required this.name,
    required this.pinCode,
    required this.role,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'User',
      pinCode: json['pin_code'] as String? ?? '',
      role: json['role'] as String? ?? 'partner',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'pin_code': pinCode,
        'role': role,
      };
}
