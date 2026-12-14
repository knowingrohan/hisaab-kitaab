import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisaab_kitaab/core/auth/secure_session_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLockState {
  const AppLockState({
    required this.isLocked,
    required this.isEnabled,
    this.isLoading = false,
    this.hasError = false,
  });

  final bool isLocked;
  final bool isEnabled;
  final bool isLoading;
  final bool hasError;

  AppLockState copyWith({bool? isLocked, bool? isEnabled}) => AppLockState(
    isLocked: isLocked ?? this.isLocked,
    isEnabled: isEnabled ?? this.isEnabled,
    isLoading: isLoading,
    hasError: hasError,
  );
}

class AppLockNotifier extends StateNotifier<AppLockState> {
  AppLockNotifier()
    : super(
        const AppLockState(isLocked: true, isEnabled: false, isLoading: true),
      ) {
    ready = _init();
  }

  final _localAuth = LocalAuthentication();

  late final Future<void> ready;
  static const _pinKey = 'app_pin';
  static const _legacyEnabled = 'app_lock_enabled';
  static final _validPin = RegExp(r'^[0-9]{4}$');

  Future<void> _init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var pin = await deviceSecrets.read(key: _pinKey);
      if (pin == null && prefs.getBool(_legacyEnabled) == true) {
        pin = prefs.getString(_pinKey);
        if (pin == null) throw StateError('Missing legacy PIN');
        await _storePin(pin);
      }
      if (pin != null && !_validPin.hasMatch(pin)) {
        throw StateError('Invalid PIN in storage');
      }
      // Disabled locks previously left their old PIN behind. Discard it.
      for (final key in [_pinKey, _legacyEnabled]) {
        if (prefs.containsKey(key) && !await prefs.remove(key)) {
          throw StateError('Unable to remove legacy lock settings');
        }
      }
      if (!mounted) return;
      state = AppLockState(isEnabled: pin != null, isLocked: pin != null);
    } catch (_) {
      if (!mounted) return;
      state = const AppLockState(
        isEnabled: true,
        isLocked: true,
        hasError: true,
      );
    }
  }

  Future<void> _storePin(String pin) {
    if (!_validPin.hasMatch(pin)) throw ArgumentError('Expected four digits');
    return deviceSecrets.write(key: _pinKey, value: pin);
  }

  void lockApp() {
    if (state.isEnabled) state = state.copyWith(isLocked: true);
  }

  void unlockApp() => state = state.copyWith(isLocked: false);

  Future<bool> verifyPin(String entered) async {
    if (!_validPin.hasMatch(entered)) return false;
    try {
      return await deviceSecrets.read(key: _pinKey) == entered;
    } catch (_) {
      if (mounted) {
        state = const AppLockState(
          isEnabled: true,
          isLocked: true,
          hasError: true,
        );
      }
      return false;
    }
  }

  Future<bool> canUseBiometric() async {
    try {
      return await _localAuth.canCheckBiometrics;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateWithBiometric() async {
    try {
      final can = await _localAuth.canCheckBiometrics;
      if (!can) return false;
      return await _localAuth.authenticate(
        localizedReason: 'Unlock Santhe Ledger',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> enableLock(String pin) async {
    await _storePin(pin);
    if (mounted) state = const AppLockState(isEnabled: true, isLocked: false);
  }

  Future<void> changePin(String newPin) => _storePin(newPin);

  Future<void> disableLock() async {
    await deviceSecrets.delete(key: _pinKey);
    if (mounted) state = const AppLockState(isEnabled: false, isLocked: false);
  }
}

final appLockProvider = StateNotifierProvider<AppLockNotifier, AppLockState>((
  ref,
) {
  return AppLockNotifier();
});
