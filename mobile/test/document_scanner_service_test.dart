import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/core/errors/app_exception.dart';
import 'package:privacylens/data/models/document_analysis_result.dart';
import 'package:privacylens/data/services/document_scanner_service.dart';

/// Tests the Phase 5 scanner service with mocked channels and
/// fetchers — no device, no backend, no Gemini key needed.
///
/// Pins: the picker and OCR channel calls, the 20,000-character
/// client-side limit, the ai_consent flag in the request body,
/// and the local scan history calls.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const scannerChannelName = 'com.privacylens/scanner';
  const appChannelName = 'com.privacylens/app_scanner';
  late MethodChannel scannerChannel;
  late MethodChannel appChannel;

  setUp(() {
    scannerChannel = const MethodChannel(scannerChannelName);
    appChannel = const MethodChannel(appChannelName);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(scannerChannel, (call) async {
          switch (call.method) {
            case 'pickImage':
              return '/cache/scans/123_photo.jpg';
            case 'pickPdf':
              return '/cache/scans/456_doc.pdf';
            case 'extractTextFromImage':
              return <String, dynamic>{
                'text': 'This privacy policy says we collect your location.',
                'pagesProcessed': 1,
                'totalPages': 1,
                'truncated': false,
              };
            case 'extractTextFromPdf':
              return <String, dynamic>{
                'text': '--- Page 1 ---\nWe collect your contacts.',
                'pagesProcessed': 1,
                'totalPages': 3,
                'truncated': false,
              };
            case 'getScanHistory':
              return <Map<String, dynamic>>[
                {
                  'id': '1',
                  'kind': 'image',
                  'title': 'Screenshot / image',
                  'summary': 'Found 2 privacy points.',
                  'timestamp': '2026-11-29T10:00:00Z',
                },
              ];
            case 'saveScanHistoryItem':
            case 'clearScanHistory':
              return true;
            default:
              return null;
          }
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(appChannel, (call) async {
          if (call.method == 'getBackendUrl') {
            return 'http://127.0.0.1:8000';
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(scannerChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(appChannel, null);
  });

  test('pickImage returns the cached path', () async {
    final service = DocumentScannerService();
    expect(await service.pickImage(), '/cache/scans/123_photo.jpg');
  });

  test('pickPdf returns the cached path', () async {
    final service = DocumentScannerService();
    expect(await service.pickPdf(), '/cache/scans/456_doc.pdf');
  });

  test('OCR from image returns text and page info', () async {
    final service = DocumentScannerService();
    final result = await service.extractTextFromImage(
      '/cache/scans/123_photo.jpg',
    );
    expect(result.text, contains('collect your location'));
    expect(result.pagesProcessed, 1);
    expect(result.totalPages, 1);
    expect(result.truncated, isFalse);
  });

  test('OCR from PDF returns joined text and page counts', () async {
    final service = DocumentScannerService();
    final result = await service.extractTextFromPdf('/cache/scans/456_doc.pdf');
    expect(result.text, contains('Page 1'));
    expect(result.totalPages, 3);
  });

  test('analyze sends ai_consent and only the reviewed text', () async {
    Map<String, dynamic>? sentBody;
    final service = DocumentScannerService(
      fetcher: (uri, body) async {
        sentBody = body;
        return <String, dynamic>{
          'title': 'Screenshot / image',
          'kind': 'image',
          'transmitted_chars': 42,
          'findings': <dynamic>[],
          'ai_status': 'not_consented',
          'summary': 'No privacy-related statements were found.',
        };
      },
    );
    final result = await service.analyzeDocument(
      title: 'Screenshot / image',
      kind: 'image',
      text: 'This privacy policy says we collect your location.',
      aiConsent: false,
    );
    expect(sentBody, isNotNull);
    expect(sentBody!['ai_consent'], isFalse);
    expect(sentBody!['consent'], isTrue);
    expect(sentBody!['text'], contains('collect your location'));
    expect(sentBody!.containsKey('installed_apps'), isFalse);
    expect(result.aiStatus, 'not_consented');
    expect(result.transmittedChars, 42);
  });

  test('analyze with Gemini consent sets ai_consent true', () async {
    Map<String, dynamic>? sentBody;
    final service = DocumentScannerService(
      fetcher: (uri, body) async {
        sentBody = body;
        return <String, dynamic>{
          'title': 'Document',
          'kind': 'text',
          'transmitted_chars': 10,
          'findings': <dynamic>[],
          'ai_status': 'available',
          'summary': 'Reviewed.',
        };
      },
    );
    await service.analyzeDocument(
      title: 'Document',
      kind: 'text',
      text: 'Some text.',
      aiConsent: true,
    );
    expect(sentBody!['ai_consent'], isTrue);
  });

  test('oversized text is rejected before any request', () async {
    var called = false;
    final service = DocumentScannerService(
      fetcher: (uri, body) async {
        called = true;
        return <String, dynamic>{};
      },
    );
    expect(
      () => service.analyzeDocument(
        title: 'Document',
        kind: 'text',
        text: 'x' * 20001,
        aiConsent: false,
      ),
      throwsA(isA<AppScannerException>()),
    );
    expect(called, isFalse);
  });

  test('empty text is rejected before any request', () async {
    final service = DocumentScannerService();
    expect(
      () => service.analyzeDocument(
        title: 'Document',
        kind: 'text',
        text: '   ',
        aiConsent: false,
      ),
      throwsA(isA<AppScannerException>()),
    );
  });

  test('scan history is read from the channel', () async {
    final service = DocumentScannerService();
    final history = await service.getHistory();
    expect(history.length, 1);
    expect(history.first.kind, 'image');
    expect(history.first.title, 'Screenshot / image');
  });

  test('document analysis result parses findings', () {
    final result = DocumentAnalysisResult.fromMap(<String, dynamic>{
      'title': 'PDF document',
      'kind': 'pdf',
      'transmitted_chars': 120,
      'findings': <dynamic>[
        {
          'title': 'The document mentions tracking',
          'severity': 'medium',
          'kind': 'potential',
          'detail': 'Tracking words found.',
          'evidence': <dynamic>['we track your usage'],
          'source': 'local',
        },
      ],
      'ai_status': 'disabled',
      'summary': 'Found 1 privacy point.',
    });
    expect(result.findings.length, 1);
    expect(result.findings.first.isGemini, isFalse);
    expect(
      result.aiStatusLabel,
      contains('local findings only'),
    );
  });
}
