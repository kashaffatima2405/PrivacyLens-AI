import 'dart:async';

import 'app_scanner_service.dart';

/// Lazy, in-memory icon cache (Part B).
///
/// Why this exists: Phase 1 loaded a Base64 PNG for all 422 apps in
/// one channel call. That is the main cause of the skipped frames
/// and BLASTBufferQueue pressure on the real device — a ~5 MB
/// message has to be serialised, decoded, and laid out at once.
///
/// Now the list loads with no icons, and each visible row asks for
/// its icon once, on demand. The cache:
/// - deduplicates in-flight requests for the same package,
/// - keeps at most [maxEntries] icons (oldest evicted first),
/// - is cleared when the app list is refreshed, so a changed or
///   removed app never shows a stale icon.
class AppIconCache {
  AppIconCache({AppScannerService? service, this.maxEntries = 200})
    : _service = service ?? AppScannerService();

  final AppScannerService _service;
  final int maxEntries;

  final Map<String, String?> _cache = <String, String?>{};
  final Map<String, Future<String?>> _inFlight = <String, Future<String?>>{};

  String? getCached(String packageName) => _cache[packageName];

  bool get isEmpty => _cache.isEmpty;
  int get size => _cache.length;

  Future<String?> load(String packageName) async {
    // containsKey (not != null): a null icon is a real cached miss
    // and must not be re-requested on every scroll.
    if (_cache.containsKey(packageName)) return _cache[packageName];
    final inFlight = _inFlight[packageName];
    if (inFlight != null) return inFlight;
    final future = _loadAndCache(packageName);
    _inFlight[packageName] = future;
    return future;
  }

  Future<String?> _loadAndCache(String packageName) async {
    try {
      final icon = await _service.getAppIcon(packageName);
      _put(packageName, icon);
      return icon;
    } finally {
      _inFlight.remove(packageName);
    }
  }

  void _put(String packageName, String? icon) {
    if (_cache.length >= maxEntries && !_cache.containsKey(packageName)) {
      // Evict the oldest entry (insertion-ordered map).
      _cache.remove(_cache.keys.first);
    }
    _cache[packageName] = icon;
  }

  /// Call on refresh / package change so icons cannot go stale.
  void clear() {
    _cache.clear();
    _inFlight.clear();
  }
}
