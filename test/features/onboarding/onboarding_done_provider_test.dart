import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/core/auth/user_role.dart';
import 'package:hisaab_kitaab/core/repositories/config_repository.dart';
import 'package:hisaab_kitaab/features/onboarding/providers/onboarding_provider.dart';

/// Mimics RLS on app_config: signed-out reads see no rows.
class _FakeConfigRepo implements ConfigRepository {
  bool signedIn = false;

  @override
  Stream<AppConfig?> watchConfig() => Stream.value(
    signedIn ? AppConfig.fromJson({'business_name': 'Santhe Fresh'}) : null,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuth extends StateNotifier<HKAuthState> implements AuthNotifier {
  _FakeAuth() : super(const HKAuthUnauthenticated());

  void signIn() => state = HKAuthAuthenticated(
    user: User(
      id: 'u1',
      appMetadata: const {},
      userMetadata: const {},
      aud: 'authenticated',
      createdAt: '2026-12-11T00:00:00Z',
    ),
    role: const AdminRole(isDeveloper: false),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('re-reads config after login instead of keeping the signed-out '
      'empty result', () async {
    // Arrange: router-style listener subscribes before anyone signs in.
    final repo = _FakeConfigRepo();
    final auth = _FakeAuth();
    final container = ProviderContainer(
      overrides: [
        configRepositoryProvider.overrideWithValue(repo),
        authProvider.overrideWith((ref) => auth),
      ],
    );
    addTearDown(container.dispose);
    container.listen(onboardingDoneProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);

    // Act: user signs in; RLS now lets the row through.
    repo.signedIn = true;
    auth.signIn();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);

    // Assert
    expect(container.read(onboardingDoneProvider), isTrue);
  });
}
