import '../../data/models/app_permission.dart';

/// Plain-language explanation for a permission, for ordinary users.
/// This text explains what the permission *allows* — it never claims
/// the app actually uses it, and it never invents a permission.
/// Priority: 1) known-permission text below, 2) Android's own
/// description when present, 3) a generic fallback.
String explainPermission(AppPermission permission) {
  final known = _knownExplanations[permission.shortName];
  if (known != null) return known;
  final android = permission.description;
  if (android != null && android.trim().isNotEmpty) return android.trim();
  return 'Lets the app use a phone feature. See Advanced details '
      'for the exact technical name.';
}

const Map<String, String> _knownExplanations = <String, String>{
  'CAMERA': 'Lets the app take photos and record video.',
  'RECORD_AUDIO':
      'Lets the app record sound, for example during a call or voice note.',
  'ACCESS_FINE_LOCATION':
      'Lets the app see your exact location, such as your street address.',
  'ACCESS_COARSE_LOCATION':
      'Lets the app see your approximate location, such as your town or area.',
  'ACCESS_BACKGROUND_LOCATION':
      'Lets the app see your location even when you are not using it.',
  'ACCESS_LOCATION_EXTRA_COMMANDS':
      'Lets the app use extra location features provided by the phone.',
  'READ_CONTACTS': 'Lets the app see the people saved in your contacts.',
  'WRITE_CONTACTS': 'Lets the app add or change people in your contacts.',
  'GET_ACCOUNTS': 'Lets the app see the accounts signed in on this phone.',
  'READ_EXTERNAL_STORAGE':
      'Lets the app read photos and files stored on this phone.',
  'WRITE_EXTERNAL_STORAGE':
      'Lets the app save photos and files on this phone.',
  'READ_MEDIA_IMAGES': 'Lets the app see photos saved on this phone.',
  'READ_MEDIA_VIDEO': 'Lets the app see videos saved on this phone.',
  'READ_MEDIA_AUDIO': 'Lets the app see music and audio saved on this phone.',
  'MANAGE_EXTERNAL_STORAGE':
      'Lets the app see and manage almost all files on this phone.',
  'POST_NOTIFICATIONS':
      'Lets the app show alerts and messages on your screen.',
  'READ_PHONE_STATE':
      'Lets the app see phone information, such as whether you are on a call.',
  'CALL_PHONE': 'Lets the app make phone calls.',
  'READ_CALL_LOG': 'Lets the app see your call history.',
  'READ_SMS': 'Lets the app read your text messages.',
  'SEND_SMS': 'Lets the app send text messages.',
  'RECEIVE_SMS': 'Lets the app receive text messages.',
  'READ_CALENDAR': 'Lets the app see events on your calendar.',
  'WRITE_CALENDAR': 'Lets the app add or change events on your calendar.',
  'BODY_SENSORS':
      'Lets the app read body data from sensors, such as heart rate.',
  'INTERNET': 'Lets the app connect to the internet.',
  'ACCESS_NETWORK_STATE':
      'Lets the app see whether the phone is online.',
  'ACCESS_WIFI_STATE': 'Lets the app see Wi-Fi information.',
  'BLUETOOTH': 'Lets the app connect to nearby Bluetooth devices.',
  'BLUETOOTH_CONNECT': 'Lets the app connect to nearby Bluetooth devices.',
  'VIBRATE': 'Lets the app make the phone vibrate.',
  'WAKE_LOCK': 'Lets the app keep the phone awake while it works.',
  'FOREGROUND_SERVICE':
      'Lets the app keep running in the background while you use it.',
  'RECEIVE_BOOT_COMPLETED':
      'Lets the app start itself when the phone is switched on.',
  'USE_BIOMETRIC': 'Lets the app check your fingerprint or face.',
  'USE_FINGERPRINT': 'Lets the app check your fingerprint.',
};
