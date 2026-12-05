class Profile {
  const Profile({
    required this.id,
    required this.fullName,
    required this.employeeCode,
    required this.role,
    this.email,
    this.position,
    this.department,
    this.isActive = true,
    this.avatarPath,
  });

  final String id;
  final String fullName;
  final String employeeCode;
  final String role;
  final String? email;
  final String? position;
  final String? department;
  final bool isActive;
  final String? avatarPath;

  bool get isAdmin => role == 'admin';

  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return employeeCode.isEmpty
          ? '?'
          : employeeCode.substring(0, employeeCode.length.clamp(0, 2));
    }
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  factory Profile.fromMap(Map<String, dynamic> map) {
    return Profile(
      id: (map['id'] as String?) ?? '',
      fullName: (map['full_name'] as String?)?.trim() ?? '',
      employeeCode: (map['employee_code'] as String?)?.trim() ?? '',
      role: (map['role'] as String?) ?? 'employee',
      email: map['email'] as String?,
      position: map['position'] as String?,
      department: map['department'] as String?,
      isActive: (map['is_active'] as bool?) ?? true,
      avatarPath: map['avatar_path'] as String?,
    );
  }

  Profile copyWith({
    String? fullName,
    String? employeeCode,
    String? role,
    String? email,
    String? position,
    String? department,
    bool? isActive,
    String? avatarPath,
  }) {
    return Profile(
      id: id,
      fullName: fullName ?? this.fullName,
      employeeCode: employeeCode ?? this.employeeCode,
      role: role ?? this.role,
      email: email ?? this.email,
      position: position ?? this.position,
      department: department ?? this.department,
      isActive: isActive ?? this.isActive,
      avatarPath: avatarPath ?? this.avatarPath,
    );
  }
}
