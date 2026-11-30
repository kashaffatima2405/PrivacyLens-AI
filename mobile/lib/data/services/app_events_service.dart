import 'dart:async';

import 'package:flutter/services.dart';

import '../../core/constants/app_constants.dart';

/// One install / update / remove event from the native receiver.
///
/// Delivered over the EventChannel "com.privacylens/app_events"
/// while the app process is alive. This is the event-driven path
/// for automatic list refresh — no polling. When the process is
/// dead, no events arrive and the app-resume snapshot check is
/// the fallback (see AppShell).
class AppEvent {
  const AppEvent({required this.action, required this.packageName});

  factory AppEvent.fromMap(Map<dynamic, dynamic> map) {
    return AppEvent(
      action: map['action']?.toString() ?? '',
      packageName: map['packageName']?.toString() ?? '',
    );
  }

  /// 'added', 'replaced', or 'removed'.
  final String action;
  final String packageName;

  bool get isAdded => action == 'added';
  bool get isRemoved => action == 'removed';
  bool get isReplaced => action == 'replaced';
}

class AppEventsService {
  AppEventsService({EventChannel? channel})
    : _channel =
          channel ?? const EventChannel(AppConstants.eventChannelName);

  final EventChannel _channel;
  Stream<AppEvent>? _stream;

  /// Broadcast stream of install/remove events. Safe to listen to
  /// from multiple places; a platform error ends the stream
  /// quietly instead of crashing the app.
  Stream<AppEvent> get events {
    _stream ??= _channel
        .receiveBroadcastStream()
        .map((event) {
          if (event is Map) return AppEvent.fromMap(event);
          return const AppEvent(action: '', packageName: '');
        })
        .where((event) => event.action.isNotEmpty)
        .asBroadcastStream();
    return _stream!;
  }
}
