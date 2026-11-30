import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../models/discovery_result.dart';

/// Talks to the PrivacyLens backend for policy discovery.
///
/// What is sent, and only after the user approves it in the
/// consent dialog: this ONE app's name and package name, plus an
/// optional manual link or pasted text the user typed. The full
/// installed-app list is never sent — there is no code path that
/// can send it. The backend is stateless and stores nothing.
///
/// The backend URL comes from native storage (Settings), default
/// http://127.0.0.1:8000 for local testing. Change it in Settings
/// to a public HTTPS URL for deployment.
///
/// Uses dart:io HttpClient — no third-party HTTP dependency.
/// [fetcher] is injectable so tests can run without a server.
typedef DiscoveryFetcher =
    Future<Map<String, dynamic>> Function(Uri uri, Map<String, dynamic> body);

class PolicyDiscoveryService {
  PolicyDiscoveryService({MethodChannel? channel, DiscoveryFetcher? fetcher})
    : _channel = channel ?? const MethodChannel(AppConstants.channelName),
      _fetcher = fetcher ?? _defaultFetcher;

  final MethodChannel _channel;
  final DiscoveryFetcher _fetcher;

  /// Production backend URL baked in at build time, e.g.
  /// flutter build apk --release
  ///   --dart-define=PRIVACYLENS_BACKEND_URL=https://your-backend.example.com
  /// Empty in local development builds. Never hardcode a private
  /// network address here.
  static const String productionBackendUrl = String.fromEnvironment(
    'PRIVACYLENS_BACKEND_URL',
  );

  Future<String> backendUrl() async {
    try {
      final url = await _channel.invokeMethod<String>(
        AppConstants.methodGetBackendUrl,
      );
      if (url?.isNotEmpty == true) {
        // A URL the user saved in Settings always wins. When the
        // stored value is still the local default and a production
        // URL was baked into the build, use the production URL.
        if (url != 'http://127.0.0.1:8000' ||
            productionBackendUrl.isEmpty) {
          return url!;
        }
        return productionBackendUrl;
      }
    } on PlatformException {
      // Fall through to the default.
    } on MissingPluginException {
      // Fall through to the default.
    }
    return productionBackendUrl.isNotEmpty
        ? productionBackendUrl
        : 'http://127.0.0.1:8000';
  }

  /// Stores a new backend URL. Returns the stored URL, or null if
  /// the URL was rejected (must start with http:// or https://).
  Future<String?> setBackendUrl(String url) async {
    try {
      return await _channel.invokeMethod<String>(
        AppConstants.methodSetBackendUrl,
        <String, dynamic>{'url': url},
      );
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<bool> checkBackendHealth() async {
    final base = await backendUrl();
    try {
      final uri = Uri.parse('$base/health');
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
      final request = await client.getUrl(uri);
      final response = await request.close().timeout(const Duration(seconds: 5));
      final ok = response.statusCode == 200;
      client.close();
      return ok;
    } catch (_) {
      return false;
    }
  }

  Future<DiscoveryResult> discover({
    required String packageName,
    required String appName,
    String? developerName,
    String? manualUrl,
    String? pastedText,
  }) async {
    final base = await backendUrl();
    final uri = Uri.parse('$base/discover');
    final body = <String, dynamic>{
      'package_name': packageName,
      'app_name': appName,
      'consent': true,
      if (developerName case final String dev) 'developer_name': dev,
      if (manualUrl?.isNotEmpty == true) 'manual_url': manualUrl,
      if (pastedText?.isNotEmpty == true) 'pasted_text': pastedText,
    };
    Map<String, dynamic> json;
    try {
      json = await _fetcher(uri, body);
    } on AppScannerException {
      rethrow;
    } catch (e) {
      throw AppScannerException(
        'BACKEND_UNREACHABLE',
        'Could not reach the backend at $base. Start the backend first '
        '(see the setup guide), or check the backend URL in Settings. '
        'Error: $e',
      );
    }
    return DiscoveryResult.fromMap(json);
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
      final response = await request.close().timeout(const Duration(seconds: 30));
      final text = await response.transform(utf8.decoder).join();
      if (response.statusCode == 403) {
        throw const AppScannerException(
          'CONSENT_REQUIRED',
          'The backend needs your approval before it checks this app.',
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
