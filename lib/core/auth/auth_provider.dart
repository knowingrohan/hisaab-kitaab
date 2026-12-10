import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    hide AuthState, GoTrueClient;
import 'package:supabase_flutter/supabase_flutter.dart'
    as supa
    show SupabaseClient;

import 'package:hisaab_kitaab/core/auth/user_role.dart';
import 'package:hisaab_kitaab/core/supabase/supabase_tables.dart';
import 'package:hisaab_kitaab/core/utils/phone.dart';

enum LoginChannel { whatsapp, sms }

class InvalidPhoneException implements Exception {
  const InvalidPhoneException();
}

sealed class HKAuthState {
  const HKAuthState();
}

final class HKAuthLoading extends HKAuthState {
  const HKAuthLoading();
}

final class HKAuthAuthenticated extends HKAuthState {
  const HKAuthAuthenticated({required this.user, required this.role});
  final User user;
  final UserRole role;
}

final class HKAuthUnauthenticated extends HKAuthState {
  const HKAuthUnauthenticated();
}

final class HKAuthError extends HKAuthState {
  const HKAuthError(this.message);
  final String message;
}

class AuthNotifier extends StateNotifier<HKAuthState> {
  AuthNotifier() : super(const HKAuthLoading()) {
    _init();
  }

  StreamSubscription<void>? _authSub;

  supa.SupabaseClient get _client => Supabase.instance.client;

  void _init() {
    final currentUser = _client.auth.currentUser;
    if (currentUser != null) {
      _resolveRole(currentUser);
    } else {
      state = const HKAuthUnauthenticated();
    }

    _authSub = _client.auth.onAuthStateChange.listen((event) {
      final user = event.session?.user;
      if (user != null) {
        _resolveRole(user);
      } else {
        state = const HKAuthUnauthenticated();
      }
    });
  }

  /// Asks the backend to send a code, then starts Supabase phone auth.
  /// The RPC silently ignores unregistered numbers, so success does not mean
  /// a code was sent. Throws [InvalidPhoneException] before any network call.
  Future<void> requestCode(String phone, LoginChannel channel) async {
    final normalized = normalizeIndianPhone(phone);
    if (normalized == null) throw const InvalidPhoneException();
    await _client.rpc(
      SupabaseRpc.requestLoginCode,
      params: {'p_phone': normalized, 'p_channel': channel.name},
    );
    await _client.auth.signInWithOtp(phone: '+$normalized');
  }

  Future<void> verifyCode(String phone, String code) async {
    final normalized = normalizeIndianPhone(phone);
    if (normalized == null) throw const InvalidPhoneException();
    await _client.auth.verifyOTP(
      type: OtpType.sms,
      phone: '+$normalized',
      token: code,
    );
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
    state = const HKAuthUnauthenticated();
  }

  Future<void> _resolveRole(User user) async {
    try {
      final roleStr = await _client.rpc(SupabaseRpc.getMyRole) as String;

      final role = await _buildRole(roleStr, user);
      if (_client.auth.currentUser?.id != user.id) return;
      if (mounted) state = HKAuthAuthenticated(user: user, role: role);
    } catch (e) {
      if (_client.auth.currentUser?.id != user.id) return;
      if (mounted) state = HKAuthError('Role resolution failed: $e');
    }
  }

  Future<UserRole> _buildRole(String roleStr, User user) async {
    final staffRow = roleStr == 'staff'
        ? await _client
              .from(SupabaseTables.staff)
              .select('permissions, society_id')
              .eq('user_id', user.id)
              .maybeSingle()
        : null;
    return roleFromRpc(roleStr, staffRow: staffRow);
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, HKAuthState>((ref) {
  return AuthNotifier();
});

final currentRoleProvider = Provider<UserRole?>((ref) {
  final auth = ref.watch(authProvider);
  return switch (auth) {
    HKAuthAuthenticated(:final role) => role,
    _ => null,
  };
});
