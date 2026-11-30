import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/l10n/explanation_language.dart';
import '../models/document_analysis_result.dart';
import 'policy_discovery_service.dart';

/// Talks to the native scanner plugin (file picker + on-device OCR)
/// and to the backend for document analysis.
///
/// What is sent, and only after the user approves it:
/// - The extracted text the user reviewed and edited in the app.
///   Nothing else from the file is sent — no image, no PDF, no
///   file name beyond the title shown in the result.
/// - Sending the text on to Gemini needs the separate AI consent
///   ([aiConsent]); without it the backend returns local findings
///   only and ai_status is 'not_consented'.
///
/// Limits enforced here and on the backend: at most 20,000
/// characters of text per analysis. Larger text is rejected
/// before any request is made.
class DocumentScannerService {
  DocumentScannerService({
    MethodChannel? channel,
    PolicyDiscoveryService? discoveryService,
    DocumentFetcher? fetcher,
  }) : _channel =
           channel ?? const MethodChannel('com.privacylens/scanner'),
       _discovery = discoveryService ?? PolicyDiscoveryService(),
       _fetcher = fetcher ?? _defaultFetcher;

  static const int maxDocumentChars = 20000;
  static const int maxFileBytes = 10 * 1024 * 1024;

  final MethodChannel _channel;
  final PolicyDiscoveryService _discovery;
  final DocumentFetcher _fetcher;

  /// Opens the Android system picker for an image. Returns the
  /// cached file path, or null when the user cancels.
  Future<String?> pickImage() async {
    try {
      return await _channel.invokeMethod<String>(
        AppConstants.methodPickImage,
      );
    } on PlatformException catch (e) {
      throw AppScannerException('PICKER_ERROR', _pickerMessage(e));
    } on MissingPluginException {
      throw const AppScannerException(
        'PICKER_UNAVAILABLE',
        'The file picker is not available on this device.',
      );
    }
  }

  /// Opens the Android system picker for a PDF. Returns the cached
  /// file path, or null when the user cancels.
  Future<String?> pickPdf() async {
    try {
      return await _channel.invokeMethod<String>(AppConstants.methodPickPdf);
    } on PlatformException catch (e) {
      throw AppScannerException('PICKER_ERROR', _pickerMessage(e));
    } on MissingPluginException {
      throw const AppScannerException(
        'PICKER_UNAVAILABLE',
        'The file picker is not available on this device.',
      );
    }
  }

  /// Runs on-device OCR on an image file. Returns the extracted
  /// text plus page info (always 1 page for an image).
  Future<OcrResult> extractTextFromImage(String path) async {
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>(
        AppConstants.methodExtractTextFromImage,
        <String, dynamic>{'path': path},
      );
      final map = _stringMap(result);
      return OcrResult(
        text: map['text'] as String? ?? '',
        pagesProcessed: map['pagesProcessed'] as int? ?? 1,
        totalPages: map['totalPages'] as int? ?? 1,
        truncated: map['truncated'] as bool? ?? false,
      );
    } on PlatformException catch (e) {
      throw AppScannerException('OCR_ERROR', _pickerMessage(e));
    } on MissingPluginException {
      throw const AppScannerException(
        'OCR_UNAVAILABLE',
        'On-device text recognition is not available on this device.',
      );
    }
  }

  /// Renders a PDF's pages and OCRs each one. Returns the joined
  /// text plus how many pages were read (at most 20).
  Future<OcrResult> extractTextFromPdf(String path) async {
    try {
      final result = await _channel.invokeMethod<Map<Object?, Object?>>(
        AppConstants.methodExtractTextFromPdf,
        <String, dynamic>{'path': path},
      );
      final map = _stringMap(result);
      return OcrResult(
        text: map['text'] as String? ?? '',
        pagesProcessed: map['pagesProcessed'] as int? ?? 0,
        totalPages: map['totalPages'] as int? ?? 0,
        truncated: map['truncated'] as bool? ?? false,
      );
    } on PlatformException catch (e) {
      throw AppScannerException('OCR_ERROR', _pickerMessage(e));
    } on MissingPluginException {
      throw const AppScannerException(
        'OCR_UNAVAILABLE',
        'On-device text recognition is not available on this device.',
      );
    }
  }

  /// Sends reviewed text to the backend for a privacy review.
  /// Throws before any request when the text is over the limit.
  Future<DocumentAnalysisResult> analyzeDocument({
    required String title,
    required String kind,
    required String text,
    String? sourceUrl,
    required bool aiConsent,
    ExplanationLanguage language = ExplanationLanguage.english,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const AppScannerException(
        'EMPTY_TEXT',
        'There is no text to analyse. Pick a file with readable text, or paste some text first.',
      );
    }
    if (trimmed.length > maxDocumentChars) {
      throw AppScannerException(
        'TEXT_TOO_LONG',
        'This text is ${trimmed.length} characters, over the '
        '$maxDocumentChars-character limit. Remove some text and try again.',
      );
    }
    final base = await _discovery.backendUrl();
    final body = <String, dynamic>{
      'title': title,
      'kind': kind,
      'text': trimmed,
      'consent': true,
      'ai_consent': aiConsent,
      // Phase 8: Gemini answers in this language when it is used.
      'language': language.apiCode,
      if (sourceUrl?.isNotEmpty == true) 'source_url': sourceUrl,
    };
    final json = await _fetcher(Uri.parse('$base/analyze-document'), body);
    return DocumentAnalysisResult.fromMap(json);
  }

  /// Local scan history (on the phone only).
  Future<List<ScanHistoryItem>> getHistory() async {
    try {
      final result = await _channel.invokeMethod<List<Object?>>(
        AppConstants.methodGetScanHistory,
      );
      return (result ?? <Object?>[])
          .whereType<Map>()
          .map(
            (m) => ScanHistoryItem.fromMap(
              m.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .toList();
    } on PlatformException {
      return <ScanHistoryItem>[];
    } on MissingPluginException {
      return <ScanHistoryItem>[];
    }
  }

  Future<void> saveHistoryItem(ScanHistoryItem item) async {
    try {
      await _channel.invokeMethod<bool>(
        AppConstants.methodSaveScanHistoryItem,
        <String, dynamic>{'item': item.toMap()},
      );
    } on PlatformException {
      // History is best-effort; a failure here must not break a scan.
    } on MissingPluginException {
      // Same: ignore.
    }
  }

  Future<void> clearHistory() async {
    try {
      await _channel.invokeMethod<bool>(
        AppConstants.methodClearScanHistory,
      );
    } on PlatformException {
      // Best-effort.
    } on MissingPluginException {
      // Best-effort.
    }
  }

  static String _pickerMessage(PlatformException e) {
    if (e.code == 'INVALID_FILE') {
      return e.message ?? 'That file could not be used.';
    }
    return e.message ?? 'Something went wrong. Please try again.';
  }

  static Map<String, dynamic> _stringMap(Map<Object?, Object?>? result) {
    if (result == null) return <String, dynamic>{};
    return result.map((k, v) => MapEntry(k.toString(), v));
  }

  static Future<Map<String, dynamic>> _defaultFetcher(
    Uri uri,
    Map<String, dynamic> body,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.postUrl(uri);
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
      final response = await request.close().timeout(const Duration(seconds: 45));
      final text = await response.transform(utf8.decoder).join();
      if (response.statusCode == 403) {
        throw const AppScannerException(
          'CONSENT_REQUIRED',
          'The backend needs your approval before it analyses this document.',
        );
      }
      if (response.statusCode == 429) {
        throw const AppScannerException(
          'RATE_LIMITED',
          'Too many requests. Please wait a minute and try again.',
        );
      }
      if (response.statusCode != 200) {
        String detail = 'The backend returned HTTP ${response.statusCode}.';
        try {
          final parsed = jsonDecode(text);
          if (parsed is Map && parsed['detail'] is String) {
            detail = parsed['detail'] as String;
          }
        } catch (_) {
          // Keep the HTTP status as the detail.
        }
        throw AppScannerException('BACKEND_ERROR', detail);
      }
      final parsed = jsonDecode(text);
      if (parsed is! Map<String, dynamic>) {
        throw const AppScannerException(
          'BACKEND_ERROR',
          'The backend returned a reply PrivacyLens could not read.',
        );
      }
      return parsed;
    } on AppScannerException {
      rethrow;
    } finally {
      client.close();
    }
  }
}

typedef DocumentFetcher =
    Future<Map<String, dynamic>> Function(Uri uri, Map<String, dynamic> body);

/// The result of on-device OCR: the text, and how much was read.
class OcrResult {
  const OcrResult({
    required this.text,
    required this.pagesProcessed,
    required this.totalPages,
    required this.truncated,
  });

  final String text;
  final int pagesProcessed;
  final int totalPages;
  final bool truncated;
}
