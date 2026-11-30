enum UserRole {
  patient,
  reception,
  doctor,
}

class AuthUser {
  final String id;
  final String email;
  final String displayName;
  final UserRole role;
  final String? phone;
  final String? passwordHash;

  const AuthUser({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    this.phone,
    this.passwordHash,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'displayName': displayName,
        'role': role.name,
        'phone': phone,
        'passwordHash': passwordHash,
      };

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: json['id'] as String,
      email: json['email'] as String,
      displayName: json['displayName'] as String,
      role: UserRole.values.byName(json['role'] as String),
      phone: json['phone'] as String?,
      passwordHash: json['passwordHash'] as String?,
    );
  }

  AuthUser copyWith({
    String? id,
    String? email,
    String? displayName,
    UserRole? role,
    String? phone,
    String? passwordHash,
  }) {
    return AuthUser(
      id: id ?? this.id,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      passwordHash: passwordHash ?? this.passwordHash,
    );
  }
}

class AuthResult {
  final bool success;
  final String message;
  final AuthUser? user;

  const AuthResult({
    required this.success,
    required this.message,
    this.user,
  });
}
