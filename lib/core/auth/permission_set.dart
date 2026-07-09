mixin PermissionSet {
  Map<String, bool> get permissions;

  bool can(String perm) => permissions[perm] == true;
}
