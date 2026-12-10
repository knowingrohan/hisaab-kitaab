import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:hisaab_kitaab/core/repositories/admin_repository.dart';
import 'package:hisaab_kitaab/core/repositories/staff_repository.dart';

const _kUniqueViolation = '23505';
const _kInsufficientPrivilege = '42501';
const _kRaisedException = 'P0001';

/// Maps a save failure to text that is safe to show to the user.
String saveErrorMessage(Object error) {
  if (error is StaffException) return error.message;
  if (error is AdminException) return error.message;
  if (error is PostgrestException) {
    switch (error.code) {
      case _kUniqueViolation:
        return 'This number is already added';
      case _kInsufficientPrivilege:
        return "You don't have permission to do this";
      case _kRaisedException:
        return 'Enter a 10-digit mobile number';
    }
    if (error.message.contains('invalid Indian mobile number')) {
      return 'Enter a 10-digit mobile number';
    }
  }
  return 'Could not save. Check your connection and try again.';
}
