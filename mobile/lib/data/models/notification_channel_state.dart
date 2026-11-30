/// The state of the new-app notification channel, as reported by
/// Android. Used by Settings to show heads-up guidance.
///
/// Channel importance is an Android number: 4 = high (heads-up
/// banner), 3 = default (notification panel only), 2 or less =
/// quiet, 0 = blocked. -1 means the channel has not been created
/// yet (no notification has been sent since the Phase 4 update).
class NotificationChannelState {
  const NotificationChannelState({
    required this.notificationsGranted,
    required this.channelId,
    required this.channelImportance,
    required this.headsUpAvailable,
  });

  factory NotificationChannelState.fromMap(Map<String, dynamic> map) {
    return NotificationChannelState(
      notificationsGranted: map['notificationsGranted'] as bool? ?? false,
      channelId: map['channelId'] as String? ?? '',
      channelImportance: map['channelImportance'] as int? ?? -1,
      headsUpAvailable: map['headsUpAvailable'] as bool? ?? false,
    );
  }

  factory NotificationChannelState.unknown() =>
      const NotificationChannelState(
        notificationsGranted: false,
        channelId: '',
        channelImportance: -1,
        headsUpAvailable: false,
      );

  final bool notificationsGranted;
  final String channelId;

  /// Android channel importance, or -1 when not created yet.
  final int channelImportance;
  final bool headsUpAvailable;

  /// Plain-language guidance for the user.
  String get guidance {
    if (!notificationsGranted) {
      return 'Notifications are off for PrivacyLens. Turn them on in Android Settings to get new-app alerts.';
    }
    if (headsUpAvailable) {
      return 'New-app alerts appear as a banner on your screen.';
    }
    if (channelImportance >= 0 && channelImportance < 4) {
      return 'Banners are off for this channel, so alerts only appear in the notification panel. PrivacyLens cannot turn banners back on itself — open Android notification settings and set "New app alerts" to make a sound and show as a banner.';
    }
    return 'No new-app alert has been sent yet, so the channel is not created. Install an app while monitoring is on to create it.';
  }
}
