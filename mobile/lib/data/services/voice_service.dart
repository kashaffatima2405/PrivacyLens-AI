
import 'package:flutter/services.dart';

import '../../core/errors/app_exception.dart';
import '../../core/l10n/explanation_language.dart';
import 'preferences_service.dart';

/// The native voice engine contract. [VoiceService] implements it
/// over the `com.privacylens/voice` MethodChannel; tests use a
/// fake. Keeping the interface small is what lets [VoiceController]
/// be tested without a phone.
///
/// - TTS uses Android's TextToSpeech — on-device when the voice
///   data is installed. No audio is sent anywhere.
/// - Urdu TTS needs an installed Urdu voice (ur-PK). When it is
///   missing, [languageAvailability] reports `missingData` and the
///   UI offers Roman Urdu with the English voice instead — never
///   silent failure, and never an English voice presented as
///   natural Urdu.
/// - Speech recognition (beta) uses Android's SpeechRecognizer.
abstract class VoiceEngine {
  Future<bool> isTtsAvailable();
  Future<String> languageAvailability(ExplanationLanguage language);
  Future<bool> speak(String text, ExplanationLanguage language);

  /// Speaks one sentence and completes only when it finishes,
  /// errors, or is stopped ("done" | "error" | "stopped"). The
  /// VoiceController awaits this per sentence — that is what
  /// makes Pause and Resume real.
  Future<String> speakSentence(
    String text,
    ExplanationLanguage language,
    double rate,
  );

  Future<void> stopSpeaking();
  Future<void> setSpeechRate(double rate);
  Future<void> openTtsSettings();
  Future<bool> isSttAvailable();
  Future<String?> listenOnce();

  /// Saves PNG bytes into Pictures/PrivacyLens. Returns the file
  /// name, or null when the save failed.
  Future<String?> saveImage(String name, Uint8List bytes);
}

class VoiceService implements VoiceEngine {
  VoiceService({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('com.privacylens/voice');

  final MethodChannel _channel;

  @override
  Future<bool> isTtsAvailable() async {
    try {
      final value = await _channel.invokeMethod<bool>('isTtsAvailable');
      return value ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<String> languageAvailability(
    ExplanationLanguage language,
  ) async {
    try {
      final value = await _channel.invokeMethod<String>(
        'isLanguageAvailable',
        <String, dynamic>{'locale': language.ttsLocale},
      );
      return value ?? 'unknown';
    } on PlatformException {
      return 'unknown';
    } on MissingPluginException {
      return 'unknown';
    }
  }

  @override
  Future<bool> speak(String text, ExplanationLanguage language) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    try {
      final value = await _channel.invokeMethod<bool>(
        'speak',
        <String, dynamic>{
          'text': trimmed,
          'locale': language.ttsLocale,
        },
      );
      return value ?? false;
    } on PlatformException catch (e) {
      throw VoiceUnavailableException(
        'TTS_ERROR',
        e.message ?? 'Voice output is not available on this device.',
      );
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<String> speakSentence(
    String text,
    ExplanationLanguage language,
    double rate,
  ) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return 'done';
    try {
      final value = await _channel.invokeMethod<String>(
        'speakAndWait',
        <String, dynamic>{
          'text': trimmed,
          'locale': language.ttsLocale,
          'rate': rate,
        },
      );
      return value ?? 'done';
    } on PlatformException catch (e) {
      throw VoiceUnavailableException(
        'TTS_ERROR',
        e.message ?? 'Voice output is not available on this device.',
      );
    } on MissingPluginException {
      return 'done';
    }
  }

  @override
  Future<void> stopSpeaking() async {
    try {
      await _channel.invokeMethod<bool>('stopSpeaking');
    } on PlatformException {
      // Ignore.
    } on MissingPluginException {
      // Ignore.
    }
  }

  @override
  Future<void> setSpeechRate(double rate) async {
    try {
      await _channel.invokeMethod<bool>(
        'setSpeechRate',
        <String, dynamic>{'rate': rate},
      );
    } on PlatformException {
      // Ignore.
    } on MissingPluginException {
      // Ignore.
    }
  }

  @override
  Future<void> openTtsSettings() async {
    try {
      await _channel.invokeMethod<bool>('openTtsSettings');
    } on PlatformException {
      // Ignore.
    } on MissingPluginException {
      // Ignore.
    }
  }

  @override
  Future<bool> isSttAvailable() async {
    try {
      final value = await _channel.invokeMethod<bool>('isSttAvailable');
      return value ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<String?> listenOnce() async {
    try {
      final value = await _channel.invokeMethod<String>('listenOnce');
      final trimmed = value?.trim();
      return trimmed == null || trimmed.isEmpty ? null : trimmed;
    } on PlatformException catch (e) {
      throw AppScannerException(
        'VOICE_COMMAND_ERROR',
        e.message ?? 'Voice commands are not available on this device.',
      );
    } on MissingPluginException {
      throw const AppScannerException(
        'VOICE_COMMAND_UNAVAILABLE',
        'Voice commands are not available on this device.',
      );
    }
  }

  @override
  Future<String?> saveImage(String name, Uint8List bytes) async {
    try {
      final value = await _channel.invokeMethod<String>(
        'saveImage',
        <String, dynamic>{'name': name, 'bytes': bytes},
      );
      return value;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
