import 'package:flutter/material.dart';

import '../../core/l10n/explanation_language.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/document_analysis_result.dart';
import '../../data/repositories/app_repository.dart';
import '../../data/services/document_scanner_service.dart';
import '../../data/services/policy_discovery_service.dart';
import '../../data/services/preferences_service.dart';
import '../../data/services/voice_controller.dart';
import '../../data/services/voice_service.dart';
import '../widgets/lens_avatar.dart';

/// Phase 5 — Scanner tab.
///
/// Four ways to check a document, and one honest limitation:
///  A. Screenshot / image — picked with the Android system picker,
///     read on the device with ML Kit OCR, shown for review.
///  B. PDF — picked with the system picker, rendered and OCR'd on
///     the device (max 10 MB, 20 pages).
///  C. URL / pasted text — a policy link is fetched through the
///     backend's secure fetcher, or text is pasted directly.
///  D. Screen capture — NOT implemented (see the card below).
///
/// Nothing is sent anywhere until the user reviews the extracted
/// text and taps an analyse button. Sending the text to Gemini
/// needs a separate consent dialog. The backend receives only the
/// reviewed text — never the image or the PDF file itself.
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key, required this.repository});

  final AppRepository repository;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final DocumentScannerService _scanner = DocumentScannerService();
  final PolicyDiscoveryService _discovery = PolicyDiscoveryService();
  final PreferencesService _prefs = PreferencesService();
  final VoiceService _voice = VoiceService();
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();

  bool _busy = false;
  String? _error;
  String? _sourceTitle;
  String? _sourceKind;
  String? _ocrNote;
  DocumentAnalysisResult? _result;
  List<ScanHistoryItem> _history = <ScanHistoryItem>[];
  bool _historyLoaded = false;
  ExplanationLanguage _language = ExplanationLanguage.english;
  String? _voiceNote;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _loadLanguage();
  }

  Future<void> _loadLanguage() async {
    final language = await _prefs.getLanguage();
    if (mounted) setState(() => _language = language);
  }

  /// Speaks the document review summary (concise, in the user's
  /// explanation language — the backend already answers in that
  /// language when Gemini is used; the local summary is English
  /// and is spoken as-is).
  /// Speaks the document review summary through the shared
  /// VoiceController, so Stop works from anywhere and speech
  /// never overlaps. The backend already answers in the user's
  /// explanation language when Gemini is used.
  Future<void> _listenToResult() async {
    final result = _result;
    if (result == null) return;
    final controller = sharedVoiceController;
    if (controller.isSpeaking || controller.isPaused) {
      await controller.stop();
      return;
    }
    final text = result.aiSummary ?? result.summary;
    if (text.trim().isEmpty) return;
    if (!await _voice.isTtsAvailable()) {
      if (mounted) {
        setState(
          () => _voiceNote = 'Voice output is not available on this phone.',
        );
      }
      return;
    }
    final started = await controller.speak(
      text,
      language: _language,
      label: 'Document review',
    );
    if (!started && mounted) {
      setState(
        () => _voiceNote = 'Voice output could not start on this phone.',
      );
    }
  }

  Future<void> _loadHistory() async {
    final history = await _scanner.getHistory();
    if (!mounted) return;
    setState(() {
      _history = history;
      _historyLoaded = true;
    });
  }

  void _setBusy(bool value) {
    if (mounted) setState(() => _busy = value);
  }

  void _showError(String message) {
    if (mounted) setState(() => _error = message);
  }

  Future<void> _pickImage() async {
    _setBusy(true);
    setState(() {
      _error = null;
      _result = null;
    });
    try {
      final path = await _scanner.pickImage();
      if (path == null) return; // User cancelled.
      final ocr = await _scanner.extractTextFromImage(path);
      _applyOcr(ocr, kind: 'image', title: 'Screenshot / image');
    } on Exception catch (e) {
      _showError(e.toString());
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _pickPdf() async {
    _setBusy(true);
    setState(() {
      _error = null;
      _result = null;
    });
    try {
      final path = await _scanner.pickPdf();
      if (path == null) return; // User cancelled.
      final ocr = await _scanner.extractTextFromPdf(path);
      _applyOcr(ocr, kind: 'pdf', title: 'PDF document');
    } on Exception catch (e) {
      _showError(e.toString());
    } finally {
      _setBusy(false);
    }
  }

  void _applyOcr(OcrResult ocr, {required String kind, required String title}) {
    setState(() {
      _textController.text = ocr.text;
      _sourceKind = kind;
      _sourceTitle = title;
      if (ocr.text.trim().isEmpty) {
        _ocrNote =
            'No text could be read from this file. It may be a photo '
            'without text, or the text may be too small or unclear.';
      } else if (ocr.truncated) {
        _ocrNote =
            'Read ${ocr.pagesProcessed} of ${ocr.totalPages} pages '
            '(limit: 20 pages). The rest was not read.';
      } else if (ocr.totalPages > 1) {
        _ocrNote = 'Read ${ocr.pagesProcessed} page(s).';
      } else {
        _ocrNote = null;
      }
    });
  }

  Future<void> _fetchUrl() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      _showError('Paste a link first — it must start with https://');
      return;
    }
    if (!url.startsWith('https://')) {
      _showError('Only secure (https) links are fetched.');
      return;
    }
    _setBusy(true);
    setState(() {
      _error = null;
      _result = null;
    });
    try {
      final result = await _discovery.discover(
        packageName: 'com.privacylens.scanner',
        appName: 'Scanner',
        manualUrl: url,
      );
      final text = result.privacyPolicy.excerpt ?? '';
      setState(() {
        _textController.text = text;
        _sourceKind = 'url';
        _sourceTitle = url;
        _ocrNote =
            'Source: ${result.privacyPolicy.status.name} — '
            '${result.privacyPolicy.detail}';
      });
    } on Exception catch (e) {
      _showError(e.toString());
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _analyse({required bool aiConsent}) async {
    if (aiConsent) {
      final choice = await _showDocumentAiConsentDialog();
      if (choice == null) return; // Cancelled.
      if (choice == false) {
        aiConsent = false; // Chose local analysis only.
      }
    }
    _setBusy(true);
    setState(() {
      _error = null;
      _result = null;
    });
    try {
      final result = await _scanner.analyzeDocument(
        title: _sourceTitle ?? 'Document',
        kind: _sourceKind ?? 'text',
        text: _textController.text,
        sourceUrl:
            _sourceKind == 'url' ? _urlController.text.trim() : null,
        aiConsent: aiConsent,
        language: _language,
      );
      setState(() => _result = result);
      await _scanner.saveHistoryItem(
        ScanHistoryItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          kind: _sourceKind ?? 'text',
          title: _sourceTitle ?? 'Document',
          summary: result.summary,
          timestamp: DateTime.now().toIso8601String(),
        ),
      );
      await _loadHistory();
    } on Exception catch (e) {
      _showError(e.toString());
    } finally {
      _setBusy(false);
    }
  }

  /// Three choices, like the assessment AI consent: Gemini, local
  /// only, or cancel. Returns true (Gemini), false (local), null
  /// (cancel).
  Future<bool?> _showDocumentAiConsentDialog() {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => AlertDialog(
            title: const Text('Use Gemini AI for this document?'),
            content: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'PrivacyLens can ask Gemini (Google\'s AI) to review '
                    'the text you just checked.',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'What would be sent to Google, only if you say yes:',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '• The text above (${_textController.text.trim().length} characters)\n'
                    '• Nothing else from the file',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'What is never sent:',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '• The image or PDF file itself\n'
                    '• Your list of installed apps\n'
                    '• Passwords or personal content',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Remove any sensitive text from the box above before '
                    'you say yes. The text is not stored by PrivacyLens.',
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(null),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Local analysis only'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Yes, use Gemini AI'),
              ),
            ],
          ),
    );
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scanner Studio')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Check a screenshot, document, or link for privacy risks.',
              style: TextStyle(fontSize: 15, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 4),
            const Text(
              'Text is read on your phone first. Nothing is sent anywhere '
              'until you review it and tap an analyse button.',
              style: TextStyle(fontSize: 13, color: AppTheme.textFaint),
            ),
            const SizedBox(height: 16),
            if (_error != null) _errorCard(_error!),
            // Two big scan options, side by side.
            Row(
              children: [
                Expanded(
                  child: _scanOptionCard(
                    icon: Icons.image_outlined,
                    title: 'Screenshot',
                    subtitle: 'Photo or screenshot — read on your phone.',
                    buttonLabel: 'Choose image',
                    onPressed: _busy ? null : _pickImage,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _scanOptionCard(
                    icon: Icons.picture_as_pdf_outlined,
                    title: 'PDF',
                    subtitle: 'Up to 10 MB, 20 pages — read on your phone.',
                    buttonLabel: 'Choose PDF',
                    onPressed: _busy ? null : _pickPdf,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _urlCard(),
            const SizedBox(height: 12),
            _screenCaptureCard(),
            const SizedBox(height: 16),
            _textReviewCard(),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed:
                        _busy || _textController.text.trim().isEmpty
                            ? null
                            : () => _analyse(aiConsent: false),
                    child: const Text('Analyse locally'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        _busy || _textController.text.trim().isEmpty
                            ? null
                            : () => _analyse(aiConsent: true),
                    child: const Text('Analyse with Gemini AI'),
                  ),
                ),
              ],
            ),
            if (_busy) ...[
              const SizedBox(height: 16),
              Center(
                child: Column(
                  children: [
                    LensAvatar(
                      size: 84,
                      state: LensState.investigating,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Lens is reading the document…',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
            if (_result != null) ...[
              const SizedBox(height: 16),
              _resultCard(_result!),
            ],
            const SizedBox(height: 24),
            _historyCard(),
          ],
        ),
      ),
    );
  }

  Widget _errorCard(String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.danger.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message, style: const TextStyle(fontSize: 14)),
    );
  }

  /// One big scan option card (image / PDF): icon, short
  /// title, one line, one button. The two options sit side by
  /// side in a row above the link card.
  Widget _scanOptionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String buttonLabel,
    required VoidCallback? onPressed,
  }) {
    return Container(
      decoration: AppTheme.glassDecoration(radius: 20),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                gradient: AppTheme.brandGradient,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textMuted,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onPressed,
                child: Text(buttonLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _urlCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: AppTheme.brandGradient,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.link_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Privacy Policy URL',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _urlController,
              decoration: const InputDecoration(
                hintText: 'https://example.com/privacy-policy',
                labelText: 'Privacy policy or terms link (https only)',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                ElevatedButton(
                  onPressed: _busy ? null : _fetchUrl,
                  child: const Text('Check this link'),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Or paste text in the box below.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _screenCaptureCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            const Icon(Icons.videocam_off_outlined, color: AppTheme.textFaint),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Live screen capture — not available',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Recording the screen needs a foreground service and '
                    'a system consent dialog, and could not be made '
                    'reliable in this version. Use a screenshot instead — '
                    'take one, then choose it above. PrivacyLens never '
                    'records your screen in the background.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _textReviewCard() {
    final length = _textController.text.length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Paste Text — review before analysing',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                Text(
                  '$length / ${DocumentScannerService.maxDocumentChars} characters',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textFaint,
                  ),
                ),
              ],
            ),
            if (_sourceTitle != null) ...[
              const SizedBox(height: 4),
              Text(
                'From: $_sourceTitle',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
            if (_ocrNote != null) ...[
              const SizedBox(height: 4),
              Text(
                _ocrNote!,
                style: const TextStyle(fontSize: 12, color: AppTheme.warning),
              ),
            ],
            const SizedBox(height: 8),
            TextField(
              controller: _textController,
              maxLines: 8,
              minLines: 4,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                hintText:
                    'Extracted text appears here. Review it — remove anything sensitive before analysing.',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed:
                    _textController.text.isEmpty
                        ? null
                        : () => setState(() {
                          _textController.clear();
                          _sourceTitle = null;
                          _sourceKind = null;
                          _ocrNote = null;
                          _result = null;
                        }),
                child: const Text('Clear text'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultCard(DocumentAnalysisResult result) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Privacy review',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(result.summary, style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 4),
            Text(
              '${result.aiStatusLabel} · ${result.transmittedChars} characters sent',
              style: const TextStyle(fontSize: 12, color: AppTheme.textFaint),
            ),
            if (result.aiSummary != null) ...[
              const SizedBox(height: 8),
              Text(
                result.aiSummary!,
                style: const TextStyle(fontSize: 14),
              ),
            ],
            const SizedBox(height: 8),
            _riskChips(result),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ListenableBuilder(
                    listenable: sharedVoiceController,
                    builder: (context, _) {
                      final speaking =
                          sharedVoiceController.isSpeaking ||
                          sharedVoiceController.isPaused;
                      return OutlinedButton.icon(
                        onPressed: _listenToResult,
                        icon: Icon(
                          speaking
                              ? Icons.stop_circle_outlined
                              : Icons.volume_up_outlined,
                        ),
                        label: Text(
                          speaking ? 'Stop' : 'Listen to summary',
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Next: if this document belongs to an app you use, open the Apps tab and check that app’s permissions against what this policy says.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            ),
            if (_voiceNote != null) ...[
              const SizedBox(height: 6),
              Text(
                _voiceNote!,
                style: const TextStyle(
                  color: AppTheme.textMuted,
                  fontSize: 12,
                ),
              ),
            ],
            const SizedBox(height: 8),
            for (final finding in result.findings)
              _findingTile(finding),
            if (result.findings.isEmpty)
              const Text(
                'No privacy-related statements were found in this text.',
                style: TextStyle(fontSize: 14, color: AppTheme.textMuted),
              ),
          ],
        ),
      ),
    );
  }

  /// Visual risk-category chips: counts by severity, from the
  /// real findings. No invented categories.
  Widget _riskChips(DocumentAnalysisResult result) {
    final high =
        result.findings.where((f) => f.severity == 'high').length;
    final medium =
        result.findings.where((f) => f.severity == 'medium').length;
    final low = result.findings.where((f) => f.severity == 'low').length;
    return Wrap(
      spacing: 8,
      children: <Widget>[
        if (high > 0)
          Chip(
            label: Text('High: $high'),
            backgroundColor: AppTheme.danger.withValues(alpha: 0.2),
          ),
        if (medium > 0)
          Chip(
            label: Text('Medium: $medium'),
            backgroundColor: AppTheme.warning.withValues(alpha: 0.2),
          ),
        if (low > 0)
          Chip(
            label: Text('Low: $low'),
            backgroundColor: AppTheme.success.withValues(alpha: 0.2),
          ),
        if (result.findings.isEmpty) const Chip(label: Text('No findings')),
      ],
    );
  }

  Widget _findingTile(DocumentAnalysisFinding finding) {
    final color =
        finding.severity == 'high'
            ? AppTheme.danger
            : finding.severity == 'medium'
            ? AppTheme.warning
            : AppTheme.success;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: color.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                finding.isGemini ? Icons.auto_awesome_outlined : Icons.search,
                size: 16,
                color: color,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  finding.title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                finding.isGemini ? 'Gemini' : 'Local',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.textFaint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(finding.detail, style: const TextStyle(fontSize: 13)),
          if (finding.evidence.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Evidence: "${finding.evidence.first}"',
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.textMuted,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _historyCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Recent scans',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                if (_history.isNotEmpty)
                  TextButton(
                    onPressed: () async {
                      await _scanner.clearHistory();
                      await _loadHistory();
                    },
                    child: const Text('Clear history'),
                  ),
              ],
            ),
            const Text(
              'Stored only on this phone. Clear it any time.',
              style: TextStyle(fontSize: 12, color: AppTheme.textFaint),
            ),
            const SizedBox(height: 8),
            if (!_historyLoaded)
              const Text('Loading…')
            else if (_history.isEmpty)
              const Text(
                'No scans yet.',
                style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
              )
            else
              for (final item in _history)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    item.kind == 'pdf'
                        ? Icons.picture_as_pdf_outlined
                        : item.kind == 'image'
                        ? Icons.image_outlined
                        : Icons.text_fields_outlined,
                    color: AppTheme.tealBright,
                  ),
                  title: Text(item.title, style: const TextStyle(fontSize: 14)),
                  subtitle: Text(
                    item.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
