import 'package:flutter/services.dart';

import '../../core/errors/app_exception.dart';
import '../../core/l10n/explanation_language.dart';

/// Small on-device preferences, stored natively in
/// SharedPreferences ("privacylens_prefs") through the voice
/// channel — no new Dart dependency, no server, nothing leaves
/// the phone.
///
/// Keys:
/// - explanation_language: 'en' | 'ur' | 'ur-roman' (default 'en')
/// - app_language: 'en' | 'ur' | 'ur-roman' (default 'en') — drives
///   both the UI language (RTL when 'ur') and the explanation
///   language together, so they never disagree.
/// - theme_mode: 'dark' | 'light' (default 'dark')
/// - speech_rate: '0.75' | '1.0' | '1.25' (default '1.0')
/// - voice_enabled: 'true' | 'false' (default 'true')
/// - voice_commands_beta: 'true' | 'false' (default 'false')
/// - app_scan_history: JSON list of ScanRecord maps (max 50)
class PreferencesService {
  PreferencesService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('com.privacylens/voice');

  final MethodChannel _channel;

  static const String keyLanguage = 'explanation_language';
  static const String keyAppLanguage = 'app_language';
  static const String keyThemeMode = 'theme_mode';
  static const String keySpeechRate = 'speech_rate';
  static const String keyVoiceEnabled = 'voice_enabled';
  static const String keyVoiceCommandsBeta = 'voice_commands_beta';
  static const String keyAppScanHistory = 'app_scan_history';

  Future<String?> _get(String key) async {
    try {
      return await _channel.invokeMethod<String>(
        'getPreference',
        <String, dynamic>{'key': key},
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> _set(String key, String value) async {
    try {
      await _channel.invokeMethod<bool>(
        'setPreference',
        <String, dynamic>{'key': key, 'value': value},
      );
    } on PlatformException {
      // Preferences are best-effort; the app keeps working with
      // defaults when the native store is unavailable.
    } on MissingPluginException {
      // Same: ignore.
    }
  }

  Future<ExplanationLanguage> getLanguage() async {
    final code = await _get(keyLanguage);
    return explanationLanguageFromCode(code);
  }

  Future<void> setLanguage(ExplanationLanguage language) =>
      _set(keyLanguage, language.code);

  Future<String?> getAppLanguageCode() => _get(keyAppLanguage);

  Future<void> setAppLanguageCode(String code) =>
      _set(keyAppLanguage, code);

  Future<String?> getThemeMode() => _get(keyThemeMode);

  Future<void> setThemeMode(String mode) => _set(keyThemeMode, mode);

  Future<double> getSpeechRate() async {
    final value = await _get(keySpeechRate);
    final rate = double.tryParse(value ?? '') ?? 1.0;
    if (rate < 0.5 || rate > 2.0) return 1.0;
    return rate;
  }

  Future<void> setSpeechRate(double rate) =>
      _set(keySpeechRate, rate.toStringAsFixed(2));

  Future<bool> isVoiceEnabled() async {
    final value = await _get(keyVoiceEnabled);
    return value != 'false'; // Default: on.
  }

  Future<void> setVoiceEnabled(bool enabled) =>
      _set(keyVoiceEnabled, enabled ? 'true' : 'false');

  Future<bool> isVoiceCommandsEnabled() async {
    final value = await _get(keyVoiceCommandsBeta);
    return value == 'true'; // Default: off (beta).
  }

  Future<void> setVoiceCommandsEnabled(bool enabled) =>
      _set(keyVoiceCommandsBeta, enabled ? 'true' : 'false');

  Future<String?> getRaw(String key) => _get(key);

  Future<void> setRaw(String key, String value) => _set(key, value);
}

/// Thrown when a voice feature is unavailable on this device.
/// The message is plain language for the user, not a code.
class VoiceUnavailableException extends AppScannerException {
  const VoiceUnavailableException(super.code, super.message);
}
