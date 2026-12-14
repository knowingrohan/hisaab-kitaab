import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:hisaab_kitaab/core/auth/permission_set.dart';
import 'package:hisaab_kitaab/core/supabase/supabase_tables.dart';

class StaffMember with PermissionSet {
  const StaffMember({
    required this.id,
    required this.name,
    required this.phone,
    required this.permissions,
    required this.isActive,
    required this.createdAt,
    this.userId,
    this.societyId,
  });

  final String id;
  final String name;
  final String phone;
  @override
  final Map<String, bool> permissions;
  final bool isActive;
  final DateTime createdAt;
  final String? userId;
  final String? societyId;

  factory StaffMember.fromJson(Map<String, dynamic> json) {
    final raw = json['permissions'] as Map<String, dynamic>? ?? {};
    return StaffMember(
      id: json['id'] as String,
      name: json['name'] as String,
      phone: json['phone'] as String,
      permissions: raw.map((k, v) => MapEntry(k, v == true)),
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
      userId: json['user_id'] as String?,
      societyId: json['society_id'] as String?,
    );
  }
}

/// A failure with a message that is safe to show to the user.
class StaffException implements Exception {
  const StaffException(this.message);
  final String message;
}

class StaffRepository {
  const StaffRepository(this._client);
  final SupabaseClient _client;

  Stream<List<StaffMember>> watchActive() {
    return _client
        .from(SupabaseTables.staff)
        .stream(primaryKey: ['id'])
        .asyncMap((_) => getActive());
  }

  Future<List<StaffMember>> getActive() async {
    final data = await _client
        .from(SupabaseTables.staff)
        .select()
        .eq('is_active', true)
        .order('name');
    return (data as List)
        .map((r) => StaffMember.fromJson(r as Map<String, dynamic>))
        .toList();
  }

  Future<void> add({
    required String name,
    required String phone,
    Map<String, bool>? permissions,
    String? societyId,
  }) async {
    final existing = await _client
        .from(SupabaseTables.staff)
        .select('id, is_active')
        .eq('phone', phone)
        .maybeSingle();
    if (existing != null && existing['is_active'] == true) {
      throw const StaffException('This number is already added');
    }
    final row = <String, dynamic>{
      'name': name,
      'phone': phone,
      'is_active': true,
    };
    if (permissions != null) row['permissions'] = permissions;
    if (societyId != null) row['society_id'] = societyId;
    final table = _client.from(SupabaseTables.staff);
    if (existing == null) {
      await table.insert(row);
    } else {
      // Reactivate a previously removed staff member with the new details.
      await table.update(row).eq('id', existing['id'] as String);
    }
  }

  Future<void> update({
    required String id,
    required String name,
    required String phone,
    required Map<String, bool> permissions,
    String? societyId,
  }) async {
    final updates = <String, dynamic>{
      'name': name,
      'phone': phone,
      'permissions': permissions,
    };
    if (societyId != null) {
      updates['society_id'] = societyId;
    }
    await _client.from(SupabaseTables.staff).update(updates).eq('id', id);
  }

  Future<void> deactivate(String id) async {
    await _client
        .from(SupabaseTables.staff)
        .update({'is_active': false})
        .eq('id', id);
  }
}

final staffRepositoryProvider = Provider<StaffRepository>((ref) {
  return StaffRepository(Supabase.instance.client);
});

final activeStaffProvider = StreamProvider.autoDispose<List<StaffMember>>((ref) {
  return ref.watch(staffRepositoryProvider).watchActive();
});
