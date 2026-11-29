import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/data/models/discovery_result.dart';
import 'package:privacylens/data/services/policy_discovery_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.privacylens/app_scanner');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Map<String, dynamic> sampleJson() {
    return <String, dynamic>{
      'package_name': 'com.example.testapp',
      'app_name': 'Test App',
      'play_store_url':
          'https://play.google.com/store/apps/details?id=com.example.testapp&hl=en_US',
      'developer_name': 'Example Dev',
      'developer_website': 'https://example.com/',
      'summary': 'Both documents were found.',
      'steps': <Map<String, dynamic>>[
        <String, dynamic>{
          'key': 'app_info',
          'title': 'Finding official application information',
          'status': 'verified',
          'detail': 'The official Play Store listing was found and read.',
          'source_url':
              'https://play.google.com/store/apps/details?id=com.example.testapp&hl=en_US',
        },
        <String, dynamic>{
          'key': 'privacy_policy',
          'title': 'Finding Privacy Policy',
          'status': 'verified',
          'detail': 'Found on the official listing and read.',
          'source_url': 'https://example.com/privacy',
        },
        <String, dynamic>{
          'key': 'terms',
          'title': 'Finding Terms and Conditions',
          'status': 'unavailable',
          'detail': 'No Terms link was found.',
        },
        <String, dynamic>{
          'key': 'data_safety',
          'title': 'Checking Data Safety disclosures',
          'status': 'unavailable',
          'detail': 'The Play Store loads Data Safety with JavaScript.',
        },
      ],
      'privacy_policy': <String, dynamic>{
        'status': 'verified',
        'detail': 'Found on the official listing and read.',
        'source_url': 'https://example.com/privacy',
        'source_name': 'Google Play Store listing',
        'excerpt': 'We collect nothing.',
        'text_length': 19,
        'word_count': 3,
      },
      'terms': <String, dynamic>{
        'status': 'unavailable',
        'detail': 'No Terms link was found.',
      },
      'data_safety': <String, dynamic>{
        'status': 'unavailable',
        'detail': 'The Play Store loads Data Safety with JavaScript.',
      },
    };
  }

  test('DiscoveryResult parses steps and documents with real statuses', () {
    final result = DiscoveryResult.fromMap(sampleJson());
    expect(result.packageName, 'com.example.testapp');
    expect(result.steps, hasLength(4));
    expect(result.steps[0].status, DiscoveryStatus.verified);
    expect(result.steps[2].status, DiscoveryStatus.unavailable);
    expect(result.privacyPolicy.status, DiscoveryStatus.verified);
    expect(result.privacyPolicy.excerpt, 'We collect nothing.');
    expect(result.terms.status, DiscoveryStatus.unavailable);
    expect(result.dataSafety.status, DiscoveryStatus.unavailable);
    expect(result.summary, contains('Both documents'));
  });

  test('status labels are plain language, never upgraded', () {
    expect(DiscoveryStatus.verified.label, 'Confirmed');
    expect(DiscoveryStatus.unverified.label, 'Not confirmed');
    expect(DiscoveryStatus.unavailable.label, 'Not found');
    expect(DiscoveryStatus.partial.label, 'Partly read');
    expect(discoveryStatusFrom('bogus'), DiscoveryStatus.unknown);
  });

  test('discover sends only one app and uses the injected fetcher', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'getBackendUrl') return 'http://127.0.0.1:8000';
          return null;
        });
    Map<String, dynamic>? sentBody;
    Uri? sentUri;
    final service = PolicyDiscoveryService(
      fetcher: (uri, body) async {
        sentUri = uri;
        sentBody = body;
        return sampleJson();
      },
    );
    final result = await service.discover(
      packageName: 'com.example.testapp',
      appName: 'Test App',
    );
    expect(sentUri.toString(), 'http://127.0.0.1:8000/discover');
    // Only this one app's name and package are sent — no inventory.
    expect(sentBody!['package_name'], 'com.example.testapp');
    expect(sentBody!['app_name'], 'Test App');
    expect(sentBody!['consent'], isTrue);
    expect(sentBody!.containsKey('installed_apps'), isFalse);
    expect(result.privacyPolicy.status, DiscoveryStatus.verified);
  });

  test('backendUrl falls back to the local default when native is missing',
      () async {
    final service = PolicyDiscoveryService(
      fetcher: (uri, body) async => sampleJson(),
    );
    // No mock handler: MissingPluginException -> default URL.
    expect(await service.backendUrl(), 'http://127.0.0.1:8000');
  });
}
