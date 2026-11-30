import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/core/l10n/explanation_language.dart';
import 'package:privacylens/data/services/preferences_service.dart';
import 'package:privacylens/data/services/voice_controller.dart';
import 'package:privacylens/data/services/voice_service.dart';

/// Fake engine: sentences complete immediately unless [blocked],
/// in which case they wait until [stopSpeaking] completes them as
/// 'stopped'. Records every sentence it was asked to speak.
class FakeVoiceEngine implements VoiceEngine {
  FakeVoiceEngine({this.blocked = false});

  bool blocked;
  final List<String> spoken = <String>[];
  int stopCalls = 0;
  double? lastRate;
  final List<Completer<String>> _pending = <Completer<String>>[];

  @override
  Future<bool> isTtsAvailable() async => true;

  @override
  Future<String> languageAvailability(ExplanationLanguage language) async =>
      'available';

  @override
  Future<bool> speak(String text, ExplanationLanguage language) async =>
      true;

  @override
  Future<String> speakSentence(
    String text,
    ExplanationLanguage language,
    double rate,
  ) async {
    spoken.add(text);
    if (!blocked) return 'done';
    final completer = Completer<String>();
    _pending.add(completer);
    return completer.future;
  }

  @override
  Future<void> stopSpeaking() async {
    stopCalls++;
    for (final completer in _pending) {
      if (!completer.isCompleted) completer.complete('stopped');
    }
    _pending.clear();
  }

  @override
  Future<void> setSpeechRate(double rate) async {
    lastRate = rate;
  }

  @override
  Future<void> openTtsSettings() async {}

  @override
  Future<bool> isSttAvailable() async => false;

  @override
  Future<String?> listenOnce() async => null;

  @override
  Future<String?> saveImage(String name, Uint8List bytes) async => null;
}

/// Tests the Premium §13 VoiceController rules with a fake engine.
/// No device TTS is involved.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const voiceChannelName = 'com.privacylens/voice';
  late MethodChannel voiceChannel;
  late Map<String, String> store;

  setUp(() {
    store = <String, String>{};
    voiceChannel = const MethodChannel(voiceChannelName);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(voiceChannel, (call) async {
          switch (call.method) {
            case 'getPreference':
              return store[call.arguments['key'] as String];
            case 'setPreference':
              store[call.arguments['key'] as String] =
                  call.arguments['value'] as String;
              return true;
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(voiceChannel, null);
  });

  Future<void> settle() async {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }

  group('VoiceController', () {
    test('speaks sentences in order and returns to idle', () async {
      final engine = FakeVoiceEngine();
      final controller = VoiceController(engine: engine);
      final started = await controller.speak(
        'First sentence. Second sentence.',
        language: ExplanationLanguage.english,
      );
      expect(started, isTrue);
      await settle();
      expect(engine.spoken, ['First sentence.', 'Second sentence.']);
      expect(controller.isSpeaking, isFalse);
      expect(controller.state, VoicePlaybackState.idle);
    });

    test('stop interrupts a blocked sentence immediately', () async {
      final engine = FakeVoiceEngine(blocked: true);
      final controller = VoiceController(engine: engine);
      await controller.speak(
        'One. Two.',
        language: ExplanationLanguage.english,
      );
      await settle();
      expect(controller.isSpeaking, isTrue);
      expect(engine.spoken, ['One.']);
      await controller.stop();
      await settle();
      expect(controller.state, VoicePlaybackState.idle);
      expect(engine.stopCalls, greaterThan(0));
      expect(engine.spoken, ['One.']); // 'Two.' was never started.
    });

    test('voice OFF stops playback and blocks new speech', () async {
      final engine = FakeVoiceEngine(blocked: true);
      final controller = VoiceController(engine: engine);
      await controller.speak(
        'One. Two.',
        language: ExplanationLanguage.english,
      );
      await settle();
      expect(controller.isSpeaking, isTrue);
      await controller.setVoiceEnabled(false);
      await settle();
      expect(controller.state, VoicePlaybackState.idle);
      final started = await controller.speak(
        'Hello.',
        language: ExplanationLanguage.english,
      );
      expect(started, isFalse);
      expect(engine.spoken, ['One.']);
    });

    test('pause keeps the sentence; resume re-speaks it, then continues',
        () async {
      final engine = FakeVoiceEngine(blocked: true);
      final controller = VoiceController(engine: engine);
      await controller.speak(
        'One. Two. Three.',
        language: ExplanationLanguage.english,
      );
      await settle();
      await controller.pause();
      expect(controller.isPaused, isTrue);
      // The interrupted sentence was not finished, so Resume
      // speaks it again from the start, then continues.
      engine.blocked = false;
      await controller.resume();
      await settle();
      expect(engine.spoken, ['One.', 'One.', 'Two.', 'Three.']);
      expect(controller.state, VoicePlaybackState.idle);
    });

    test('changing language cancels current speech', () async {
      final engine = FakeVoiceEngine(blocked: true);
      final controller = VoiceController(engine: engine);
      await controller.speak(
        'One. Two.',
        language: ExplanationLanguage.english,
      );
      await settle();
      expect(controller.isSpeaking, isTrue);
      await controller.setLanguage(ExplanationLanguage.urdu);
      await settle();
      expect(controller.state, VoicePlaybackState.idle);
      expect(controller.language, ExplanationLanguage.urdu);
      expect(engine.spoken, ['One.']);
    });

    test('a new Listen stops the old speech first (no overlap)', () async {
      final engine = FakeVoiceEngine(blocked: true);
      final controller = VoiceController(engine: engine);
      await controller.speak(
        'Old one. Old two.',
        language: ExplanationLanguage.english,
      );
      await settle();
      expect(engine.spoken, ['Old one.']);
      engine.blocked = false;
      await controller.speak(
        'New one. New two.',
        language: ExplanationLanguage.english,
        label: 'New',
      );
      await settle();
      // The old second sentence was never spoken; the new text
      // played through.
      expect(engine.spoken, ['Old one.', 'New one.', 'New two.']);
      expect(controller.state, VoicePlaybackState.idle);
    });

    test('replay speaks the same text again', () async {
      final engine = FakeVoiceEngine();
      final controller = VoiceController(engine: engine);
      await controller.speak(
        'Hello there.',
        language: ExplanationLanguage.english,
      );
      await settle();
      expect(engine.spoken, ['Hello there.']);
      await controller.replay();
      await settle();
      expect(engine.spoken, ['Hello there.', 'Hello there.']);
    });

    test('speech rate is clamped and applied to the engine', () async {
      final engine = FakeVoiceEngine();
      final controller = VoiceController(engine: engine);
      await controller.setRate(5.0);
      expect(controller.rate, 2.0);
      expect(engine.lastRate, 2.0);
      await controller.setRate(0.1);
      expect(controller.rate, 0.5);
    });

    test('loadSettings reads voice preferences', () async {
      store[PreferencesService.keyVoiceEnabled] = 'false';
      store[PreferencesService.keySpeechRate] = '1.25';
      store[PreferencesService.keyLanguage] = 'ur';
      final controller = VoiceController(engine: FakeVoiceEngine());
      await controller.loadSettings();
      expect(controller.voiceEnabled, isFalse);
      expect(controller.rate, 1.25);
      expect(controller.language, ExplanationLanguage.urdu);
    });
  });

  group('splitSentences', () {
    test('splits on English and Urdu punctuation', () {
      expect(
        splitSentences('First. Second! Third?'),
        ['First.', 'Second!', 'Third?'],
      );
      expect(
        splitSentences('پہلا جملہ۔ دوسرا جملہ؟'),
        ['پہلا جملہ۔', 'دوسرا جملہ؟'],
      );
    });

    test('long sentences split at commas', () {
      final long =
          '${'word ' * 30}, ${'word ' * 30}, ${'word ' * 30}.';
      final parts = splitSentences(long);
      expect(parts.length, greaterThan(1));
      expect(parts.every((p) => p.length <= 210), isTrue);
    });

    test('empty text gives no sentences', () {
      expect(splitSentences(''), isEmpty);
      expect(splitSentences('   '), isEmpty);
    });
  });
}
