enum VaultLockType {
  none,
  pin,
  pattern,
  password;

  String get storageKey => name;

  static VaultLockType fromString(String? value) {
    return VaultLockType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => VaultLockType.none,
    );
  }

  String get displayLabel {
    switch (this) {
      case VaultLockType.none:
        return 'Not set';
      case VaultLockType.pin:
        return 'PIN Code';
      case VaultLockType.pattern:
        return 'Pattern Lock';
      case VaultLockType.password:
        return 'Text Password';
    }
  }
}

class AppUser {
  final int id;
  final String fullName;
  final String email;
  final DateTime createdAt;

  const AppUser({
    required this.id,
    required this.fullName,
    required this.email,
    required this.createdAt,
  });

  String get initial {
    final trimmed = fullName.trim();
    if (trimmed.isNotEmpty) {
      return trimmed[0].toUpperCase();
    }
    return email.isNotEmpty ? email[0].toUpperCase() : 'U';
  }

  factory AppUser.fromMap(Map<String, dynamic> map) {
    return AppUser(
      id: map['id'] as int,
      fullName: map['full_name'] as String,
      email: map['email'] as String,
      createdAt: DateTime.tryParse(map['created_at'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class VaultConfig {
  final int userId;
  final VaultLockType lockType;
  final bool biometricsEnabled;

  const VaultConfig({
    required this.userId,
    required this.lockType,
    this.biometricsEnabled = true,
  });

  bool get isConfigured => lockType != VaultLockType.none;
}
