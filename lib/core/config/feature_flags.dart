/// SMS is off for phase one: login, bill fallback and SMS buttons are hidden.
/// Turn on with `--dart-define=SMS_ENABLED=true` (and `SMS_ENABLED=true` on
/// the edge functions).
const kSmsEnabled = bool.fromEnvironment('SMS_ENABLED');
