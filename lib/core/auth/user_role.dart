import 'package:hisaab_kitaab/core/auth/permission_set.dart';

sealed class UserRole {
  const UserRole();
}

final class AdminRole extends UserRole {
  const AdminRole({required this.isDeveloper});
  final bool isDeveloper;
}

final class StaffRole extends UserRole with PermissionSet {
  const StaffRole(this.permissions, {this.societyId});
  @override
  final Map<String, bool> permissions;
  final String? societyId;
}

final class CustomerRole extends UserRole {
  const CustomerRole(this.customerId);
  final String customerId;
}

final class UnknownRole extends UserRole {
  const UnknownRole();
}

extension UserRoleName on UserRole {
  String get displayName => switch (this) {
    AdminRole(:final isDeveloper) => isDeveloper ? 'Developer' : 'Admin',
    StaffRole() => 'Staff',
    CustomerRole() => 'Customer',
    UnknownRole() => 'Unknown',
  };
}

/// Maps a `get_my_role()` value to a [UserRole]. 'customer' is Phase 2 and
/// maps to [UnknownRole]. [staffRow] is the caller's staff row, needed for 'staff'.
UserRole roleFromRpc(String value, {Map<String, dynamic>? staffRow}) {
  switch (value) {
    case 'developer':
      return const AdminRole(isDeveloper: true);
    case 'admin':
      return const AdminRole(isDeveloper: false);
    case 'staff':
      if (staffRow == null) return const UnknownRole();
      final raw = (staffRow['permissions'] as Map?) ?? const {};
      final perms = raw.map((k, v) => MapEntry(k as String, v == true));
      return StaffRole(perms, societyId: staffRow['society_id'] as String?);
    default:
      return const UnknownRole();
  }
}
