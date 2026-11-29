/// Typed error for every failure coming from the native bridge.
/// The UI maps [code] to a plain-language message and a Retry action;
/// it never shows a raw PlatformException to the user.
class AppScannerException implements Exception {
  const AppScannerException(this.code, this.message);

  /// Machine-readable code from Kotlin, e.g. APP_NOT_FOUND,
  /// PERMISSION_ERROR, UNSUPPORTED_DEVICE, CHANNEL_ERROR.
  final String code;

  /// Human-readable message, already safe to display.
  final String message;

  @override
  String toString() => 'AppScannerException($code): $message';
}
