/// Policy discovery result, as returned by the backend.
///
/// Statuses are the backend's own words — the UI must display them
/// as they are, never upgrade "unverified" to "verified" or fill in
/// an "unavailable" step with invented text.
enum DiscoveryStatus { verified, unverified, unavailable, partial, irrelevant, unknown }

DiscoveryStatus discoveryStatusFrom(String? value) {
  switch (value) {
    case 'verified':
      return DiscoveryStatus.verified;
    case 'unverified':
      return DiscoveryStatus.unverified;
    case 'unavailable':
      return DiscoveryStatus.unavailable;
    case 'partial':
      return DiscoveryStatus.partial;
    case 'irrelevant':
      return DiscoveryStatus.irrelevant;
    default:
      return DiscoveryStatus.unknown;
  }
}

extension DiscoveryStatusLabel on DiscoveryStatus {
  /// Plain language for non-technical users.
  String get label {
    switch (this) {
      case DiscoveryStatus.verified:
        return 'Confirmed';
      case DiscoveryStatus.unverified:
        return 'Not confirmed';
      case DiscoveryStatus.unavailable:
        return 'Not found';
      case DiscoveryStatus.partial:
        return 'Partly read';
      case DiscoveryStatus.irrelevant:
        return 'Not this app\'s document';
      case DiscoveryStatus.unknown:
        return 'Unknown';
    }
  }

  String get explanation {
    switch (this) {
      case DiscoveryStatus.verified:
        return 'Found on the official Play Store listing or the developer\'s own website, and read.';
      case DiscoveryStatus.unverified:
        return 'Found, but PrivacyLens could not confirm it belongs to this app\'s developer.';
      case DiscoveryStatus.unavailable:
        return 'Could not be found automatically. That does not mean it does not exist.';
      case DiscoveryStatus.partial:
        return 'Only part of it could be read, so this may be incomplete.';
      case DiscoveryStatus.irrelevant:
        return 'This document belongs to someone else (for example a platform policy), so it is not used as evidence.';
      case DiscoveryStatus.unknown:
        return 'No clear result for this step.';
    }
  }
}

class DiscoveryDocument {
  const DiscoveryDocument({
    required this.status,
    required this.detail,
    this.sourceUrl,
    this.sourceName,
    this.excerpt,
    this.textLength = 0,
    this.wordCount = 0,
    this.retrievedAt,
    this.data = const <String, dynamic>{},
  });

  factory DiscoveryDocument.fromMap(Map<String, dynamic> map) {
    final rawData = map['data'];
    return DiscoveryDocument(
      status: discoveryStatusFrom(map['status'] as String?),
      detail: map['detail'] as String? ?? '',
      sourceUrl: map['source_url'] as String?,
      sourceName: map['source_name'] as String?,
      excerpt: map['excerpt'] as String?,
      textLength: map['text_length'] as int? ?? 0,
      wordCount: map['word_count'] as int? ?? 0,
      retrievedAt: map['retrieved_at'] as String?,
      data:
          rawData is Map
              ? rawData.map((k, v) => MapEntry(k.toString(), v))
              : const <String, dynamic>{},
    );
  }

  final DiscoveryStatus status;
  final String detail;
  final String? sourceUrl;
  final String? sourceName;
  final String? excerpt;
  final int textLength;
  final int wordCount;

  /// When the backend retrieved this document (UTC ISO-8601).
  final String? retrievedAt;

  /// Structured extra data, e.g. the organised Data Safety fields.
  final Map<String, dynamic> data;

  /// Data Safety helpers (only meaningful on the data_safety doc).
  List<String> get dataSafetyCategories {
    final raw = data['categories'];
    if (raw is List) return raw.map((e) => e.toString()).toList();
    return const <String>[];
  }

  bool? get encryptionInTransit {
    final value = data['encryption_in_transit'];
    return value is bool ? value : null;
  }

  bool? get deletionSupported {
    final value = data['deletion_supported'];
    return value is bool ? value : null;
  }

  bool? get tracking {
    final value = data['tracking'];
    return value is bool ? value : null;
  }
}

class DiscoveryStep {
  const DiscoveryStep({
    required this.key,
    required this.title,
    required this.status,
    required this.detail,
    this.sourceUrl,
    this.excerpt,
  });

  factory DiscoveryStep.fromMap(Map<String, dynamic> map) {
    return DiscoveryStep(
      key: map['key'] as String? ?? '',
      title: map['title'] as String? ?? '',
      status: discoveryStatusFrom(map['status'] as String?),
      detail: map['detail'] as String? ?? '',
      sourceUrl: map['source_url'] as String?,
      excerpt: map['excerpt'] as String?,
    );
  }

  final String key;
  final String title;
  final DiscoveryStatus status;
  final String detail;
  final String? sourceUrl;
  final String? excerpt;
}

class DiscoveryResult {
  const DiscoveryResult({
    required this.packageName,
    required this.appName,
    required this.playStoreUrl,
    required this.steps,
    required this.privacyPolicy,
    required this.terms,
    required this.dataSafety,
    required this.summary,
    this.developerName,
    this.developerWebsite,
  });

  factory DiscoveryResult.fromMap(Map<String, dynamic> map) {
    final steps =
        (map['steps'] as List<dynamic>? ?? <dynamic>[])
            .whereType<Map>()
            .map(
              (s) => DiscoveryStep.fromMap(
                s.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList();
    DiscoveryDocument doc(String key) {
      final raw = map[key];
      if (raw is Map) {
        return DiscoveryDocument.fromMap(
          raw.map((k, v) => MapEntry(k.toString(), v)),
        );
      }
      return const DiscoveryDocument(
        status: DiscoveryStatus.unavailable,
        detail: 'No result was returned for this document.',
      );
    }

    return DiscoveryResult(
      packageName: map['package_name'] as String? ?? '',
      appName: map['app_name'] as String? ?? '',
      playStoreUrl: map['play_store_url'] as String? ?? '',
      steps: steps,
      privacyPolicy: doc('privacy_policy'),
      terms: doc('terms'),
      dataSafety: doc('data_safety'),
      summary: map['summary'] as String? ?? '',
      developerName: map['developer_name'] as String?,
      developerWebsite: map['developer_website'] as String?,
    );
  }

  final String packageName;
  final String appName;
  final String playStoreUrl;
  final List<DiscoveryStep> steps;
  final DiscoveryDocument privacyPolicy;
  final DiscoveryDocument terms;
  final DiscoveryDocument dataSafety;
  final String summary;
  final String? developerName;
  final String? developerWebsite;
}
