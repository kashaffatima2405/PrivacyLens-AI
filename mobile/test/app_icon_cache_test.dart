import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/data/services/app_icon_cache.dart';
import 'package:privacylens/data/services/app_scanner_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.privacylens/app_scanner');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('load caches the icon and does not call the channel twice', () async {
    var calls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'getAppIcon') {
            calls++;
            return 'aWNvbg==';
          }
          return null;
        });
    final cache = AppIconCache(service: AppScannerService(channel: channel));
    expect(await cache.load('com.example.maps'), 'aWNvbg==');
    expect(await cache.load('com.example.maps'), 'aWNvbg==');
    expect(calls, 1);
    expect(cache.size, 1);
  });

  test('clear empties the cache so a refresh reloads icons', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'getAppIcon') return 'aWNvbg==';
          return null;
        });
    final cache = AppIconCache(service: AppScannerService(channel: channel));
    await cache.load('com.example.maps');
    expect(cache.isEmpty, isFalse);
    cache.clear();
    expect(cache.isEmpty, isTrue);
  });

  test('a null icon is cached as a miss, not retried forever in one load', () async {
    var calls = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'getAppIcon') {
            calls++;
            return null;
          }
          return null;
        });
    final cache = AppIconCache(service: AppScannerService(channel: channel));
    expect(await cache.load('com.example.noicon'), isNull);
    expect(calls, 1);
  });
}
