import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab_kitaab/core/auth/secure_session_storage.dart';
import 'package:hisaab_kitaab/features/app_lock/providers/app_lock_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  AppLockNotifier createLock() {
    final lock = AppLockNotifier();
    addTearDown(lock.dispose);
    return lock;
  }

  test('startup stays locked until preferences have been checked', () async {
    final lock = createLock();
    expect(lock.state.isLoading, isTrue);
    expect(lock.state.isLocked, isTrue);
    await lock.ready;
    expect(lock.state.isLoading, isFalse);
    expect(lock.state.isLocked, isFalse);
    expect(await lock.verifyPin(''), isFalse);
  });

  test('migrates a PIN with a leading zero without unlocking', () async {
    SharedPreferences.setMockInitialValues({
      'app_lock_enabled': true,
      'app_pin': '0123',
    });
    final lock = createLock();
    await lock.ready;
    expect(lock.state.isLocked, isTrue);
    expect(lock.state.hasError, isFalse);
    expect(await lock.verifyPin('0123'), isTrue);
    expect(await lock.verifyPin('123'), isFalse);
    expect(await lock.verifyPin('0987'), isFalse);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    final restarted = createLock();
    await restarted.ready;
    expect(restarted.state.isLocked, isTrue);
    expect(await restarted.verifyPin('0123'), isTrue);
  });

  test('removes a previously disabled PIN without re-enabling it', () async {
    SharedPreferences.setMockInitialValues({
      'app_lock_enabled': false,
      'app_pin': '0123',
    });
    final lock = createLock();
    await lock.ready;
    expect(lock.state.isEnabled, isFalse);
    expect(await lock.verifyPin('0123'), isFalse);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });

  test('missing PIN on an enabled legacy lock fails closed', () async {
    SharedPreferences.setMockInitialValues({'app_lock_enabled': true});
    final lock = createLock();
    await lock.ready;
    expect(lock.state.isLocked, isTrue);
    expect(lock.state.hasError, isTrue);
    expect(await lock.verifyPin(''), isFalse);
  });

  test('PIN changes and removal persist without plaintext copies', () async {
    final lock = createLock();
    await lock.ready;
    await lock.enableLock('1234');
    lock.lockApp();
    expect(lock.state.isLocked, isTrue);
    expect(await lock.verifyPin('1234'), isTrue);
    lock.unlockApp();
    await lock.changePin('2345');
    expect(await lock.verifyPin('1234'), isFalse);
    expect(await lock.verifyPin('2345'), isTrue);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    await lock.disableLock();
    expect(await lock.verifyPin('2345'), isFalse);
    final restarted = createLock();
    await restarted.ready;
    expect(restarted.state.isLocked, isFalse);
  });

  test(
    'migrates only the current project and removes session on logout',
    () async {
      SharedPreferences.setMockInitialValues({
        'sb-test-auth-token': 'legacy',
        'sb-other-auth-token': 'other',
      });
      final storage = SecureSessionStorage('https://test.supabase.co');
      await storage.initialize();
      expect(await storage.accessToken(), 'legacy');
      expect((await SharedPreferences.getInstance()).getKeys(), {
        'sb-other-auth-token',
      });
      await storage.removePersistedSession();
      await storage.initialize();
      expect(await storage.hasAccessToken(), isFalse);
    },
  );

  test('interrupted migrations keep the more recent secure values', () async {
    SharedPreferences.setMockInitialValues({
      'sb-test-auth-token': 'old',
      'app_lock_enabled': true,
      'app_pin': '0001',
    });
    FlutterSecureStorage.setMockInitialValues({
      'sb-test-auth-token': 'current',
      'app_pin': '0002',
    });
    final storage = SecureSessionStorage('https://test.supabase.co');
    await storage.initialize();
    final lock = createLock();
    await lock.ready;
    expect(await lock.verifyPin('0002'), isTrue);
    expect(await lock.verifyPin('0001'), isFalse);
    expect(await storage.accessToken(), 'current');
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });
}
