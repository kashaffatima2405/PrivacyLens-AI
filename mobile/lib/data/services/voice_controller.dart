import 'package:flutter/foundation.dart';

import '../../core/l10n/explanation_language.dart';
import 'preferences_service.dart';
import 'voice_service.dart';

enum VoicePlaybackState { idle, speaking, paused, error }

/// The one application-wide controller. AppShell owns its
/// settings load and lifecycle stop; every screen speaks through
/// this instance, so speech can never overlap and Stop works
/// from anywhere. Tests construct their own [VoiceController].
final VoiceController sharedVoiceController = VoiceController();

/// The single, application-wide voice controller (Premium §13).
///
/// One controller owns all speech, so the rules hold everywhere:
/// - Stop interrupts playback immediately.
/// - Voice OFF stops all playback and blocks new speech.
/// - Voice ON never starts playback by itself.
/// - A new Listen tap stops the old speech first — speech never
///   overlaps.
/// - Closing a report, backgrounding the app, or changing the
///   language cancels the current speech.
/// - Starting speech recognition stops TTS first.
/// - Pause/Resume are real: text is spoken sentence by sentence
///   (the native side reports when each sentence finishes), so
///   Pause stops the engine and remembers the sentence, and
///   Resume continues from the next one. No fake pause button.
class VoiceController extends ChangeNotifier {
  VoiceController({VoiceEngine? engine, PreferencesService? preferences})
    : _engine = engine ?? VoiceService(),
      _preferences = preferences ?? PreferencesService();

  final VoiceEngine _engine;
  final PreferencesService _preferences;

  VoicePlaybackState _state = VoicePlaybackState.idle;
  VoicePlaybackState get state => _state;
  bool get isSpeaking => _state == VoicePlaybackState.speaking;
  bool get isPaused => _state == VoicePlaybackState.paused;
  bool get hasSpeech => _state != VoicePlaybackState.idle;

  ExplanationLanguage _language = ExplanationLanguage.english;
  ExplanationLanguage get language => _language;

  double _rate = 1.0;
  double get rate => _rate;

  bool _voiceEnabled = true;
  bool get voiceEnabled => _voiceEnabled;

  /// Short label for the player bar, e.g. the app name.
  String _label = '';
  String get label => _label;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  int _generation = 0;
  bool _paused = false;
  List<String> _sentences = <String>[];
  int _sentenceIndex = 0;
  String _text = '';

  Future<void> loadSettings() async {
    _voiceEnabled = await _preferences.isVoiceEnabled();
    _rate = await _preferences.getSpeechRate();
    _language = await _preferences.getLanguage();
    notifyListeners();
  }

  /// Speaks [text] in [language]. Any current speech is stopped
  /// first. Does nothing when voice is off. Returns false when
  /// speech could not start.
  Future<bool> speak(
    String text, {
    required ExplanationLanguage language,
    String label = '',
  }) async {
    if (!_voiceEnabled) return false;
    final sentences = splitSentences(text);
    if (sentences.isEmpty) return false;
    await stop();
    _language = language;
    _label = label;
    _text = text;
    _sentences = sentences;
    _sentenceIndex = 0;
    _errorMessage = null;
    _state = VoicePlaybackState.speaking;
    notifyListeners();
    _runLoop();
    return true;
  }

  /// Pauses after the current sentence. Real: the engine is
  /// stopped and the sentence index is kept for [resume].
  Future<void> pause() async {
    if (_state != VoicePlaybackState.speaking) return;
    _paused = true;
    _state = VoicePlaybackState.paused;
    notifyListeners();
    await _engine.stopSpeaking();
  }

  /// Continues from the next unspoken sentence.
  Future<void> resume() async {
    if (_state != VoicePlaybackState.paused) return;
    _paused = false;
    _state = VoicePlaybackState.speaking;
    notifyListeners();
    _runLoop();
  }

  /// Stops everything immediately and forgets the queue.
  Future<void> stop() async {
    _generation++;
    _paused = false;
    _sentences = <String>[];
    _sentenceIndex = 0;
    _text = '';
    if (_state != VoicePlaybackState.idle) {
      _state = VoicePlaybackState.idle;
      notifyListeners();
    }
    await _engine.stopSpeaking();
  }

  /// Speaks the same text again from the start.
  Future<bool> replay() {
    if (_text.isEmpty) return Future<bool>.value(false);
    return speak(_text, language: _language, label: _label);
  }

  /// Changing language cancels any current speech.
  Future<void> setLanguage(ExplanationLanguage language) async {
    await stop();
    _language = language;
    await _preferences.setLanguage(language);
    notifyListeners();
  }

  Future<void> setRate(double rate) async {
    final clamped = rate.clamp(0.5, 2.0);
    _rate = clamped;
    await _preferences.setSpeechRate(clamped);
    await _engine.setSpeechRate(clamped);
    notifyListeners();
  }

  /// Voice OFF stops all current playback immediately.
  Future<void> setVoiceEnabled(bool enabled) async {
    _voiceEnabled = enabled;
    await _preferences.setVoiceEnabled(enabled);
    if (!enabled) {
      await stop();
    }
    notifyListeners();
  }

  Future<void> _runLoop() async {
    final generation = _generation;
    while (_sentenceIndex < _sentences.length) {
      if (generation != _generation || _paused) return;
      final sentence = _sentences[_sentenceIndex];
      String status;
      try {
        status = await _engine.speakSentence(sentence, _language, _rate);
      } catch (e) {
        if (generation != _generation) return;
        _state = VoicePlaybackState.error;
        _errorMessage = e.toString();
        notifyListeners();
        return;
      }
      if (generation != _generation) return;
      if (_paused) return;
      if (status == 'stopped') return;
      if (status == 'error') {
        _state = VoicePlaybackState.error;
        _errorMessage = 'Voice output stopped unexpectedly.';
        notifyListeners();
        return;
      }
      _sentenceIndex++;
    }
    if (generation == _generation && !_paused) {
      _state = VoicePlaybackState.idle;
      notifyListeners();
    }
  }
}

/// Splits spoken text into short sentences. Split points are
/// sentence-ending punctuation in English and Urdu (., !, ?, ۔, ؟)
/// and line breaks; sentences longer than 200 characters are
/// split at commas so Pause lands on a natural boundary.
List<String> splitSentences(String text) {
  final parts = text.split(RegExp(r'(?<=[.!?۔؟])\s+|\n+'));
  final sentences = <String>[];
  for (final part in parts) {
    final trimmed = part.trim();
    if (trimmed.isEmpty) continue;
    if (trimmed.length <= 200) {
      sentences.add(trimmed);
      continue;
    }
    final sub = trimmed.split(RegExp(r'(?<=,)\s+'));
    for (final piece in sub) {
      final p = piece.trim();
      if (p.isNotEmpty) sentences.add(p);
    }
  }
  return sentences;
}
