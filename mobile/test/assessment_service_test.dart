import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/core/utils/risk_scorer.dart';
import 'package:privacylens/data/models/installed_app.dart';
import 'package:privacylens/data/repositories/app_repository.dart';
import 'package:privacylens/data/services/assessment_service.dart';
import 'package:privacylens/data/services/monitoring_service.dart';
import 'package:privacylens/data/services/policy_discovery_service.dart';

/// Tests the agentic workflow orchestration with mocked channels
/// and fetchers — no backend, no device, no Gemini key needed.
///
/// Pins: all 12 stages are reported in order with real statuses;
/// a discovery failure does not stop the assessment (policy stays
/// unknown, local score still computed); the assess request sends
/// only one app's data with the AI consent flag the user chose.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channelName = 'com.privacylens/app_scanner';
  late MethodChannel channel;

  setUp(() {
    channel = const MethodChannel(channelName);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'getAppPermissions':
              return <String, dynamic>{
                'packageName': 'com.example.test',
                'appName': 'Test App',
                'permissions': <Map<String, dynamic>>[
                  {
                    'name': 'android.permission.ACCESS_FINE_LOCATION',
                    'granted': true,
                    'protectionLevel': 'dangerous',
                  },
                  {
                    'name': 'android.permission.INTERNET',
                    'granted': true,
                    'protectionLevel': 'normal',
                  },
                ],
              };
            case 'getBackendUrl':
              return 'http://127.0.0.1:8000';
            default:
              return null;
          }
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  const app = InstalledApp(
    packageName: 'com.example.test',
    appName: 'Test App',
    isSystemApp: false,
  );

  test('all twelve stages run and the local score is computed', () async {
    final seenStages = <AssessmentStage>[];
    final service = AssessmentService(
      repository: AppRepository(),
      discoveryService: PolicyDiscoveryService(
        fetcher: (uri, body) async {
          // Discovery fails: the assessment must continue.
          throw Exception('backend down');
        },
      ),
      fetcher: (uri, body) async {
        return <String, dynamic>{
          'package_name': 'com.example.test',
          'app_name': 'Test App',
          'score': 15,
          'level': 'Low',
          'items': <dynamic>[],
          'findings': <dynamic>[],
          'recommendations': <dynamic>[],
          'policy_available': false,
          'ai_status': 'not_consented',
          'summary': 'Little access.',
        };
      },
    );
    final result = await service.run(
      app: app,
      aiConsent: false,
      onStage: (stage, status, note) {
        if (status == StageStatus.done || status == StageStatus.failed) {
          seenStages.add(stage);
        }
      },
    );
    // Every stage was reached (discovery failed, the rest completed).
    expect(seenStages.toSet().length, 12);
    expect(seenStages.first, AssessmentStage.identifyApp);
    expect(seenStages.last, AssessmentStage.requestMoreInfo);
    // Local score from real permissions: location 15, internet 0.
    expect(result.score.score, 15);
    expect(result.score.level.label, 'Low');
    expect(result.discovery, isNull);
    expect(result.result, isNotNull);
    expect(result.result!.aiStatus, 'not_consented');
  });

  test('assess request carries ai_consent and only one app', () async {
    Map<String, dynamic>? sentBody;
    Uri? sentUri;
    final service = AssessmentService(
      repository: AppRepository(),
      discoveryService: PolicyDiscoveryService(
        fetcher: (uri, body) async {
          return <String, dynamic>{
            'package_name': 'com.example.test',
            'app_name': 'Test App',
            'play_store_url': 'https://play.google.com/store/apps/details?id=com.example.test',
            'steps': <dynamic>[],
            'privacy_policy': <String, dynamic>{
              'status': 'verified',
              'detail': 'Found.',
              'source_url': 'https://example.com/privacy',
              'excerpt': 'We collect your location to show nearby places.',
            },
            'terms': <String, dynamic>{
              'status': 'unavailable',
              'detail': 'Not found.',
            },
            'data_safety': <String, dynamic>{
              'status': 'unavailable',
              'detail': 'Not found.',
            },
            'summary': 'Policy found.',
          };
        },
      ),
      fetcher: (uri, body) async {
        sentUri = uri;
        sentBody = body;
        return <String, dynamic>{
          'package_name': 'com.example.test',
          'app_name': 'Test App',
          'score': 15,
          'level': 'Low',
          'items': <dynamic>[],
          'findings': <dynamic>[],
          'recommendations': <dynamic>[],
          'policy_available': true,
          'ai_status': 'available',
          'summary': 'OK.',
        };
      },
    );
    final result = await service.run(
      app: app,
      aiConsent: true,
      onStage: (_, _, _) {},
    );
    expect(sentUri.toString(), 'http://127.0.0.1:8000/assess');
    expect(sentBody?['package_name'], 'com.example.test');
    expect(sentBody?['ai_consent'], isTrue);
    expect(sentBody?['consent'], isTrue);
    expect(sentBody?.containsKey('installed_apps'), isFalse);
    // Policy explained location -> orange, not red.
    final locationItem = result.score.items.firstWhere(
      (i) => i.permission.name.contains('LOCATION'),
    );
    expect(locationItem.section, RiskSection.orange);
  });

  test('monitoring service recordScanDecision calls the channel', () async {
    String? calledMethod;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calledMethod = call.method;
          return true;
        });
    final service = MonitoringService();
    await service.recordScanDecision('com.example.test');
    expect(calledMethod, 'recordScanDecision');
  });
}
