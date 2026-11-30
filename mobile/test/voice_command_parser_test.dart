import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/core/utils/voice_commands.dart';

/// Tests the Phase 8 voice-command parser (beta). Matching is
/// local and forgiving about extra words, but strict about the
/// key phrase — "open scanner" must never trigger a scan.
void main() {
  group('parseVoiceCommand', () {
    test('scan this app (English + Roman Urdu)', () {
      expect(parseVoiceCommand('Scan this app'), VoiceCommand.scanThisApp);
      expect(
        parseVoiceCommand('Please scan this app for me'),
        VoiceCommand.scanThisApp,
      );
      expect(parseVoiceCommand('is app ko scan karo'), VoiceCommand.scanThisApp);
      expect(parseVoiceCommand('check this app'), VoiceCommand.scanThisApp);
    });

    test('explain in Urdu wins over a generic explain', () {
      expect(parseVoiceCommand('Explain in Urdu'), VoiceCommand.explainUrdu);
      expect(parseVoiceCommand('urdu mein samjhao'), VoiceCommand.explainUrdu);
      expect(parseVoiceCommand('urdu'), VoiceCommand.explainUrdu);
    });

    test('explain in English', () {
      expect(
        parseVoiceCommand('Explain in English'),
        VoiceCommand.explainEnglish,
      );
      expect(
        parseVoiceCommand('english mein samjhao'),
        VoiceCommand.explainEnglish,
      );
    });

    test('open scanner does not trigger a scan', () {
      expect(parseVoiceCommand('Open scanner'), VoiceCommand.openScanner);
      expect(parseVoiceCommand('scan a document'), VoiceCommand.openScanner);
      expect(parseVoiceCommand('scanner kholo'), VoiceCommand.openScanner);
    });

    test('read summary', () {
      expect(parseVoiceCommand('Read summary'), VoiceCommand.readSummary);
      expect(parseVoiceCommand('summary sunao'), VoiceCommand.readSummary);
      expect(parseVoiceCommand('summary'), VoiceCommand.readSummary);
    });

    test('insights and home', () {
      expect(parseVoiceCommand('Open insights'), VoiceCommand.openInsights);
      expect(parseVoiceCommand('Go home'), VoiceCommand.goHome);
    });

    test('unknown speech is unknown, never guessed', () {
      expect(parseVoiceCommand('hello there'), VoiceCommand.unknown);
      expect(parseVoiceCommand(''), VoiceCommand.unknown);
      expect(parseVoiceCommand('play some music'), VoiceCommand.unknown);
    });

    test('every example phrase parses to a real command', () {
      for (final example in voiceCommandExamples) {
        final cleaned = example.replaceAll('“', '').replaceAll('”', '');
        expect(
          parseVoiceCommand(cleaned),
          isNot(VoiceCommand.unknown),
          reason: 'example "$example" should parse',
        );
      }
    });
  });
}
