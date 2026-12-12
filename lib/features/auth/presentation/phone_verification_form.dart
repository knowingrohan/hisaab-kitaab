import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import 'package:hisaab_kitaab/core/auth/auth_provider.dart';
import 'package:hisaab_kitaab/core/config/feature_flags.dart';
import 'package:hisaab_kitaab/core/theme/app_colors.dart';
import 'package:hisaab_kitaab/core/utils/phone.dart';

const _resendDelay = 30;
const _smsFallbackDelay = 60;
const _codeLength = 6;

class PhoneVerificationForm extends ConsumerStatefulWidget {
  const PhoneVerificationForm({
    super.key,
    required this.phoneFocus,
    required this.onVerificationStepChanged,
  });

  final FocusNode phoneFocus;
  final ValueChanged<bool> onVerificationStepChanged;

  @override
  ConsumerState<PhoneVerificationForm> createState() =>
      _PhoneVerificationFormState();
}

class _PhoneVerificationFormState extends ConsumerState<PhoneVerificationForm> {
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _codeFocus = FocusNode();
  Timer? _ticker;
  int _secondsSinceSend = 0;
  ({String phone, LoginChannel channel})? _sent;
  LoginChannel? _sendingVia;
  bool _verifying = false;
  String? _error;

  bool get _busy => _verifying || _sendingVia != null;
  bool get _canVerify => !_busy && _code.text.length == _codeLength;

  @override
  void dispose() {
    _ticker?.cancel();
    _phone.dispose();
    _code.dispose();
    _codeFocus.dispose();
    super.dispose();
  }

  void _startTicker(LoginChannel channel) {
    _ticker?.cancel();
    _secondsSinceSend = 0;
    final limit = channel == LoginChannel.whatsapp
        ? _smsFallbackDelay
        : _resendDelay;
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _secondsSinceSend = timer.tick);
      if (timer.tick >= limit) timer.cancel();
    });
  }

  String _messageFor(Object error) => switch (error) {
    InvalidPhoneException() => 'Enter a 10-digit mobile number',
    AuthException(:final message) => message,
    _ => 'Something went wrong. Check your connection and try again.',
  };

  void _focusAfterLayout(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) node.requestFocus();
    });
  }

  void _changeNumber() {
    _ticker?.cancel();
    _code.clear();
    setState(() {
      _sent = null;
      _error = null;
    });
    widget.onVerificationStepChanged(false);
    _focusAfterLayout(widget.phoneFocus);
  }

  Future<void> _send(LoginChannel channel) async {
    if (_busy) return;
    final phone = _sent?.phone ?? normalizeIndianPhone(_phone.text);
    if (phone == null) {
      setState(() => _error = _messageFor(const InvalidPhoneException()));
      widget.phoneFocus.requestFocus();
      return;
    }
    setState(() {
      _error = null;
      _sendingVia = channel;
    });
    try {
      await ref.read(authProvider.notifier).requestCode(phone, channel);
      if (!mounted) return;
      _code.clear();
      _startTicker(channel);
      setState(() => _sent = (phone: phone, channel: channel));
      widget.onVerificationStepChanged(true);
      _focusAfterLayout(_codeFocus);
    } catch (error) {
      if (mounted) setState(() => _error = _messageFor(error));
    } finally {
      if (mounted) setState(() => _sendingVia = null);
    }
  }

  Future<void> _verify() async {
    final sent = _sent;
    if (!_canVerify || sent == null) return;
    setState(() {
      _error = null;
      _verifying = true;
    });
    try {
      await ref.read(authProvider.notifier).verifyCode(sent.phone, _code.text);
    } catch (error) {
      if (mounted) setState(() => _error = _messageFor(error));
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final sent = _sent;
    final sentVia = sent?.channel;
    final error =
        _error ??
        (authState is HKAuthError
            ? 'Could not load your account. Try again.'
            : null);
    final theme = Theme.of(context).textTheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 230);

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(24, 20, 24, 16),
        // AnimatedSize with a zero duration asserts during layout, so reduced
        // motion skips the wrapper instead.
        child: _MaybeAnimatedSize(
          duration: duration,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    sent == null
                        ? 'Sign in with your mobile'
                        : 'Verify your mobile',
                    style: theme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  sent == null
                      ? kSmsEnabled
                            ? 'Choose WhatsApp or SMS to receive a 6-digit code.'
                            : 'We will send a 6-digit code on WhatsApp.'
                      : 'Enter the code requested for ${formatIndianPhone(sent.phone)} via ${sent.channel == LoginChannel.whatsapp ? 'WhatsApp' : 'SMS'}.',
                  style: theme.bodySmall?.copyWith(color: AppColors.textSub),
                ),
                const SizedBox(height: 14),
                if (sentVia == null)
                  _VerificationField(
                    controller: _phone,
                    focusNode: widget.phoneFocus,
                    label: 'Mobile number',
                    prefix: '+91',
                    keyboardType: TextInputType.phone,
                    autofillHints: const [
                      AutofillHints.telephoneNumberNational,
                    ],
                    formatters: [_mobileFormatter],
                    readOnly: _busy,
                  )
                else ...[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: _busy ? null : _changeNumber,
                      child: const Text('Change number'),
                    ),
                  ),
                  _VerificationField(
                    controller: _code,
                    focusNode: _codeFocus,
                    label: '6-digit code',
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    formatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(_codeLength),
                    ],
                    readOnly: _busy,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => unawaited(_verify()),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      error,
                      style: theme.bodySmall?.copyWith(color: AppColors.error),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (sentVia == null) ...[
                  _PrimaryButton(
                    label: 'Send code on WhatsApp',
                    icon: Icons.chat_bubble_outline_rounded,
                    busy: _sendingVia == LoginChannel.whatsapp,
                    onPressed: _busy
                        ? null
                        : () => unawaited(_send(LoginChannel.whatsapp)),
                  ),
                  if (kSmsEnabled) ...[
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => unawaited(_send(LoginChannel.sms)),
                      child: _ButtonLabel(
                        label: 'Send code by SMS',
                        busy: _sendingVia == LoginChannel.sms,
                      ),
                    ),
                  ],
                ] else ...[
                  _PrimaryButton(
                    label: 'Verify & Continue',
                    busy: _verifying,
                    onPressed: _canVerify ? () => unawaited(_verify()) : null,
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: _busy || _secondsSinceSend < _resendDelay
                        ? null
                        : () => unawaited(_send(sentVia)),
                    child: _ButtonLabel(
                      busy: _sendingVia == sentVia,
                      label: _secondsSinceSend >= _resendDelay
                          ? 'Resend code'
                          : 'Resend code in ${_resendDelay - _secondsSinceSend}s',
                    ),
                  ),
                  if (kSmsEnabled &&
                      sentVia == LoginChannel.whatsapp &&
                      _secondsSinceSend >= _smsFallbackDelay)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => unawaited(_send(LoginChannel.sms)),
                      child: _ButtonLabel(
                        label: 'No code? Try SMS',
                        busy: _sendingVia == LoginChannel.sms,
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
}

class _MaybeAnimatedSize extends StatelessWidget {
  const _MaybeAnimatedSize({required this.duration, required this.child});

  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) => duration == Duration.zero
      ? child
      : AnimatedSize(
          alignment: Alignment.topCenter,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: child,
        );
}

final _mobileFormatter = TextInputFormatter.withFunction((oldValue, newValue) {
  final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
  if (digits == newValue.text && digits.length <= 10) return newValue;
  final number = digits.length <= 10
      ? digits
      : normalizeIndianPhone(digits)?.substring(2);
  if (number == null) return oldValue;
  return TextEditingValue(
    text: number,
    selection: TextSelection.collapsed(offset: number.length),
  );
});

class _VerificationField extends StatelessWidget {
  const _VerificationField({
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.keyboardType,
    required this.autofillHints,
    required this.formatters,
    required this.readOnly,
    this.prefix,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;
  final TextInputType keyboardType;
  final List<String> autofillHints;
  final List<TextInputFormatter> formatters;
  final bool readOnly;
  final String? prefix;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.outlineVariant),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 6),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            keyboardType: keyboardType,
            autofillHints: autofillHints,
            inputFormatters: formatters,
            readOnly: readOnly,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            textInputAction: onSubmitted == null
                ? TextInputAction.done
                : TextInputAction.go,
            scrollPadding: const EdgeInsets.only(top: 16, bottom: 98),
            decoration: InputDecoration(
              hintText: prefix == null ? '000000' : '10-digit number',
              prefixIcon: prefix == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Text(
                        prefix!,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
              prefixIconConstraints: const BoxConstraints(),
              filled: true,
              fillColor: AppColors.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
              border: outline,
              enabledBorder: outline,
            ),
          ),
        ),
      ],
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    required this.label,
    required this.busy,
    this.icon,
    this.onPressed,
  });

  final String label;
  final bool busy;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: _ButtonLabel(label: label, busy: busy, icon: icon),
    );
  }
}

class _ButtonLabel extends StatelessWidget {
  const _ButtonLabel({required this.label, required this.busy, this.icon});

  final String label;
  final bool busy;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else if (icon != null)
          Icon(icon, size: 18),
        if (busy || icon != null) const SizedBox(width: 8),
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    );
  }
}
