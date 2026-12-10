import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/core/theme/app_colors.dart';
import 'package:hisaab_kitaab/core/utils/phone.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

const _resendDelaySeconds = 30;
const _smsHintDelaySeconds = 60;
const _codeLength = 6;

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _phoneCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  Timer? _ticker;
  int _secondsSinceSend = 0;
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _ticker?.cancel();
    _phoneCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  void _startTicker() {
    _ticker?.cancel();
    _secondsSinceSend = 0;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _secondsSinceSend++);
    });
  }

  String _messageFor(Object e) => switch (e) {
        InvalidPhoneException() => 'Enter a 10-digit mobile number',
        AuthException(:final message) => message,
        _ => 'Something went wrong. Check your connection and try again.',
      };

  void _changeNumber() {
    _ticker?.cancel();
    _codeCtrl.clear();
    setState(() {
      _codeSent = false;
      _error = null;
    });
  }

  Future<void> _send(LoginChannel channel) async {
    if (_busy) return;
    if (normalizeIndianPhone(_phoneCtrl.text) == null) {
      setState(() => _error = _messageFor(const InvalidPhoneException()));
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .requestCode(_phoneCtrl.text, channel);
      if (!mounted) return;
      _startTicker();
      setState(() => _codeSent = true);
    } catch (e) {
      if (mounted) setState(() => _error = _messageFor(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    if (_busy) return;
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await ref
          .read(authProvider.notifier)
          .verifyCode(_phoneCtrl.text, _codeCtrl.text.trim());
    } catch (e) {
      if (mounted) setState(() => _error = _messageFor(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authState = ref.watch(authProvider);
    final error =
        _error ?? (authState is HKAuthError ? authState.message : null);
    final canResend = _secondsSinceSend >= _resendDelaySeconds;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF002560), Color(0xFF1A4FAA)],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                const Text('🧺', style: TextStyle(fontSize: 40)),
                const SizedBox(height: 16),
                Text(
                  'Welcome to\nSanthe Ledger',
                  style: theme.textTheme.displayMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'by Santhe Fresh',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.5),
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 32),
                _field(
                  controller: _phoneCtrl,
                  label: 'Mobile number',
                  prefix: '+91 ',
                  maxLength: 15,
                  enabled: !_busy,
                  readOnly: _codeSent,
                  keyboardType: TextInputType.phone,
                  formatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                  ],
                ),
                if (_codeSent)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: _busy ? null : _changeNumber,
                      style:
                          TextButton.styleFrom(foregroundColor: Colors.white),
                      child: const Text('Change number'),
                    ),
                  ),
                if (_codeSent) ...[
                  const SizedBox(height: 12),
                  _field(
                    controller: _codeCtrl,
                    label: '6-digit code',
                    maxLength: _codeLength,
                    enabled: !_busy,
                    keyboardType: TextInputType.number,
                    formatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      error,
                      style: const TextStyle(color: AppColors.error),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (_codeSent) ...[
                  _primaryButton(
                    label: 'Verify',
                    onPressed:
                        _busy || _codeCtrl.text.trim().length < _codeLength
                        ? null
                        : _verify,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _busy || !canResend
                        ? null
                        : () => _send(LoginChannel.whatsapp),
                    child: Text(
                      canResend
                          ? 'Resend code'
                          : 'Resend code in '
                                '${_resendDelaySeconds - _secondsSinceSend}s',
                    ),
                  ),
                  if (_secondsSinceSend >= _smsHintDelaySeconds)
                    TextButton(
                      onPressed: _busy ? null : () => _send(LoginChannel.sms),
                      child: const Text('No code? Try SMS'),
                    ),
                ] else ...[
                  _primaryButton(
                    label: 'Send code on WhatsApp',
                    onPressed: _busy
                        ? null
                        : () => _send(LoginChannel.whatsapp),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      onPressed: _busy ? null : () => _send(LoginChannel.sms),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Send code by SMS'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required int maxLength,
    required bool enabled,
    required TextInputType keyboardType,
    List<TextInputFormatter> formatters = const [],
    bool readOnly = false,
    String? prefix,
  }) {
    return TextField(
      controller: controller,
      enabled: enabled,
      readOnly: readOnly,
      inputFormatters: formatters,
      keyboardType: keyboardType,
      maxLength: maxLength,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: label,
        prefixText: prefix,
        counterText: '',
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Widget _primaryButton({required String label, VoidCallback? onPressed}) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.primary,
          padding: const EdgeInsets.symmetric(vertical: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: _busy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
      ),
    );
  }
}
