/// Voice commands (beta). Spoken words are matched against a
/// small, fixed set of commands — English and Roman Urdu. Nothing
/// is sent anywhere: recognition happens on the device through
/// Android's speech recognizer, and matching happens locally.
///
/// A command the parser does not recognize returns
/// [VoiceCommand.unknown] and the UI says so honestly instead of
/// guessing an action.
enum VoiceCommand {
  scanThisApp,
  explainUrdu,
  explainEnglish,
  openScanner,
  readSummary,
  openInsights,
  goHome,
  // Premium Edition: named-app and assistant commands.
  scanNamedApp,
  showNeedsAttention,
  explainReport,
  stopSpeaking,
  unknown,
}

extension VoiceCommandInfo on VoiceCommand {
  String get title {
    switch (this) {
      case VoiceCommand.scanThisApp:
        return 'Scan this app';
      case VoiceCommand.explainUrdu:
        return 'Explain in Urdu';
      case VoiceCommand.explainEnglish:
        return 'Explain in English';
      case VoiceCommand.openScanner:
        return 'Open scanner';
      case VoiceCommand.readSummary:
        return 'Read summary';
      case VoiceCommand.openInsights:
        return 'Open insights';
      case VoiceCommand.goHome:
        return 'Go home';
      case VoiceCommand.scanNamedApp:
        return 'Scan a named app';
      case VoiceCommand.showNeedsAttention:
        return 'Show apps needing attention';
      case VoiceCommand.explainReport:
        return 'Explain my privacy report';
      case VoiceCommand.stopSpeaking:
        return 'Stop speaking';
      case VoiceCommand.unknown:
        return 'Not understood';
    }
  }
}

/// Matches recognized speech to a command. Matching is deliberately
/// forgiving about extra words ("please scan this app") but strict
/// about the key phrase, so "open scanner" never triggers a scan.
VoiceCommand parseVoiceCommand(String recognizedText) {
  final text = recognizedText.toLowerCase().trim();
  if (text.isEmpty) return VoiceCommand.unknown;

  // Language switches first: they contain "urdu"/"english" and
  // must win over a generic "explain".
  if (_containsAny(text, <String>[
    'urdu mein',
    'urdu me',
    'explain in urdu',
    'urdu main samjhao',
    'urdu mein samjhao',
    'urdu mein batao',
    'urdu',
  ])) {
    return VoiceCommand.explainUrdu;
  }
  if (_containsAny(text, <String>[
    'english mein',
    'english me',
    'explain in english',
    'english main samjhao',
    'english mein samjhao',
    'english',
  ])) {
    return VoiceCommand.explainEnglish;
  }
  if (_containsAny(text, <String>[
    'stop speaking',
    'stop talking',
    'bolna band',
    'bolna band karo',
    'chup',
    'ruk jao',
  ])) {
    return VoiceCommand.stopSpeaking;
  }
  if (_containsAny(text, <String>[
    'show apps needing attention',
    'apps needing attention',
    'which apps need attention',
    'kon si apps',
    'kis app ko tawajjo',
  ])) {
    return VoiceCommand.showNeedsAttention;
  }
  if (_containsAny(text, <String>[
    'explain my privacy report',
    'explain my report',
    'my privacy report',
    'report samjhao',
    'report batao',
  ])) {
    return VoiceCommand.explainReport;
  }
  if (_containsAny(text, <String>[
    'scan this app',
    'check this app',
    'scan karo',
    'is app ko scan',
    'is app ko check',
    'app scan',
    'scan app',
  ])) {
    return VoiceCommand.scanThisApp;
  }
  if (_containsAny(text, <String>[
    'open scanner',
    'open document scanner',
    'scanner kholo',
    'scanner open',
    'scan a document',
    'document scan',
    'scan document',
  ])) {
    return VoiceCommand.openScanner;
  }
  // Named-app scan ("scan Snapchat", "check WhatsApp"): the
  // specific branches above (this app, documents) already won,
  // so a remaining "scan <name>" / "check <name>" names an app.
  if (text.startsWith('scan ') || text.startsWith('check ')) {
    return VoiceCommand.scanNamedApp;
  }
  if (_containsAny(text, <String>[
    'read summary',
    'summary sunao',
    'summary parho',
    'summary batao',
    'summary',
    'khulasa',
  ])) {
    return VoiceCommand.readSummary;
  }
  if (_containsAny(text, <String>[
    'insights',
    'open insights',
    'my privacy',
    'privacy report',
  ])) {
    return VoiceCommand.openInsights;
  }
  if (_containsAny(text, <String>['go home', 'home', 'ghar'])) {
    return VoiceCommand.goHome;
  }
  return VoiceCommand.unknown;
}

bool _containsAny(String text, List<String> phrases) {
  for (final phrase in phrases) {
    if (text.contains(phrase)) return true;
  }
  return false;
}

/// Example phrases shown in the voice-command sheet, so the user
/// knows what the beta understands. Kept in sync with the parser.
const List<String> voiceCommandExamples = <String>[
  '“Scan Snapchat”',
  '“Check WhatsApp”',
  '“Show apps needing attention”',
  '“Explain my privacy report”',
  '“Tell me in Urdu”',
  '“Open document scanner”',
  '“Stop speaking”',
];

/// Rich parse result: the command plus, for named-app commands,
/// the app name the user said. The name is resolved against the
/// real installed apps by the caller — never guessed.
class ParsedVoiceCommand {
  const ParsedVoiceCommand(this.command, {this.appQuery = ''});

  final VoiceCommand command;
  final String appQuery;
}

/// Parses speech into a command, extracting a named app when the
/// user says "scan Snapchat" / "check WhatsApp" / "snapchat scan
/// karo". The app name is the remainder after removing command
/// words; an empty remainder means "this app" (generic).
ParsedVoiceCommand parseVoiceCommandRich(String recognizedText) {
  final base = parseVoiceCommand(recognizedText);
  final text = recognizedText.toLowerCase().trim();
  if (text.isEmpty) return const ParsedVoiceCommand(VoiceCommand.unknown);

  if (_containsAny(text, <String>[
    'stop speaking',
    'stop',
    'bolna band',
    'bolna band karo',
    'chup',
    'ruk jao',
  ])) {
    return const ParsedVoiceCommand(VoiceCommand.stopSpeaking);
  }
  if (_containsAny(text, <String>[
    'show apps needing attention',
    'apps needing attention',
    'which apps need attention',
    'kon si apps',
    'kis app ko tawajjo',
  ])) {
    return const ParsedVoiceCommand(VoiceCommand.showNeedsAttention);
  }
  if (_containsAny(text, <String>[
    'explain my privacy report',
    'explain my report',
    'my privacy report',
    'report samjhao',
    'report batao',
  ])) {
    return const ParsedVoiceCommand(VoiceCommand.explainReport);
  }
  // Named-app extraction only when the command is a scan (or
  // still unknown) — "open document scanner" already resolved to
  // openScanner and must not become a scan of "open document".
  // "Tell me in Urdu" resolved to a language switch and is
  // never misread as an app name.
  if (base == VoiceCommand.scanNamedApp ||
      base == VoiceCommand.scanThisApp ||
      base == VoiceCommand.unknown) {
    if (text.contains('scan') || text.contains('check')) {
      final query = _extractAppQuery(text);
      if (query.isNotEmpty) {
        return ParsedVoiceCommand(VoiceCommand.scanNamedApp, appQuery: query);
      }
    }
  }
  return ParsedVoiceCommand(base);
}

/// Removes command words and returns what is left as the app
/// query, or '' when nothing is left. Words are matched whole,
/// so "whatsapp" survives: a plain replaceAll('app') would
/// have eaten it and returned "whats".
String _extractAppQuery(String text) {
  const stopWords = <String>{
    'please',
    'scan',
    'check',
    'this',
    'is',
    'app',
    'ko',
    'karo',
    'kar',
    'dein',
    'do',
    'the',
  };
  final words = text
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty && !stopWords.contains(w));
  return words.join(' ');
}
