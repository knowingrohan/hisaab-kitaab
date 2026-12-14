import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:hisaab_kitaab/core/supabase/supabase_tables.dart';
import 'package:hisaab_kitaab/core/utils/phone.dart';

class AdminMember {
  const AdminMember({
    required this.id,
    required this.name,
    required this.phone,
    required this.isDeveloper,
  });

  final String id;
  final String name;
  final String phone;
  final bool isDeveloper;

  factory AdminMember.fromJson(Map<String, dynamic> json) => AdminMember(
    id: json['id'] as String,
    name: json['name'] as String,
    phone: json['phone'] as String,
    isDeveloper: json['is_developer'] as bool? ?? false,
  );
}

/// A failure with a message that is safe to show to the user.
class AdminException implements Exception {
  const AdminException(this.message);
  final String message;
}

const _kUniqueViolation = '23505';
const _kInvalidPhoneMessage = 'Enter a 10-digit mobile number';

class AdminRepository {
  const AdminRepository(this._client);
  final SupabaseClient _client;

  Stream<List<AdminMember>> watchAll() {
    return _client
        .from(SupabaseTables.admins)
        .stream(primaryKey: ['id'])
        .order('name')
        .map((rows) => rows.map(AdminMember.fromJson).toList());
  }

  Future<void> add({required String name, required String phone}) async {
    final normalized = normalizeIndianPhone(phone);
    if (normalized == null) throw const AdminException(_kInvalidPhoneMessage);
    await _guard(
      () => _client.from(SupabaseTables.admins).insert({
        'name': name,
        'phone': normalized,
      }),
    );
  }

  Future<void> remove(String id) => _guard(
    () => _client.from(SupabaseTables.admins).delete().eq('id', id),
  );

  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on PostgrestException catch (e) {
      if (e.code == _kUniqueViolation) {
        throw const AdminException('This number is already added');
      }
      // 42501 = insufficient_privilege (RLS denial)
      if (e.code == '42501') {
        throw const AdminException('Only a developer can change this');
      }
      rethrow;
    }
  }
}

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  return AdminRepository(Supabase.instance.client);
});

final adminsProvider = StreamProvider.autoDispose<List<AdminMember>>((ref) {
  return ref.watch(adminRepositoryProvider).watchAll();
});
