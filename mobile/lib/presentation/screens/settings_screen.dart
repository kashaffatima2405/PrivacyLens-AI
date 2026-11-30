import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/l10n/app_language.dart';
import '../../core/l10n/explanation_language.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/monitoring_status.dart';
import '../../data/models/notification_channel_state.dart';
import '../../data/repositories/app_repository.dart';
import '../../data/services/policy_discovery_service.dart';
import '../../data/services/preferences_service.dart';
import '../../data/services/scan_history_service.dart';
import '../../data/services/voice_controller.dart';
import '../../data/services/voice_service.dart';
import '../widgets/brand_painters.dart';
import '../widgets/monitoring_onboarding_dialog.dart';

/// Settings: new-app alerts, notification permission, limits,
/// and about. Every control here does something real — there are
/// no placeholder buttons.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.repository,
    required this.deviceLabel,
    required this.onMonitoringChanged,
  });

  final AppRepository repository;
  final String? deviceLabel;
  final VoidCallback onMonitoringChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  MonitoringStatus? _status;
  NotificationChannelState? _channelState;
  String? _error;
  String? _notice;
  bool _loading = true;
  bool _busy = false;
  String _backendUrl = '';
  String? _backendHealth;
  final TextEditingController _backendUrlController = TextEditingController();
  final PolicyDiscoveryService _discoveryService = PolicyDiscoveryService();
  // Phase 8: language & voice.
  final PreferencesService _prefs = PreferencesService();
  final VoiceService _voice = VoiceService();
  ExplanationLanguage _language = ExplanationLanguage.english;
  AppLanguage _appLanguage = AppLanguage.english;
  ThemeMode _themeMode = ThemeMode.dark;
  double _speechRate = 1.0;
  bool _voiceEnabled = true;
  bool _voiceCommandsEnabled = false;
  String? _voiceNote;
  bool _voiceBusy = false;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _backendUrlController.dispose();
    super.dispose();
  }

  Future<void> _loadStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final status = await widget.repository.monitoringStatus();
      final channelState = await widget.repository.notificationChannelState();
      final backendUrl = await _discoveryService.backendUrl();
      final language = await _prefs.getLanguage();
      final appLanguageCode = await _prefs.getAppLanguageCode();
      final themeMode = await _prefs.getThemeMode();
      final speechRate = await _prefs.getSpeechRate();
      final voiceEnabled = await _prefs.isVoiceEnabled();
      final voiceCommandsEnabled = await _prefs.isVoiceCommandsEnabled();
      if (!mounted) return;
      setState(() {
        _status = status;
        _channelState = channelState;
        _backendUrl = backendUrl;
        _backendUrlController.text = backendUrl;
        _language = language;
        _appLanguage = appLanguageFromCode(appLanguageCode);
        _themeMode = themeMode == 'light' ? ThemeMode.light : ThemeMode.dark;
        _speechRate = speechRate;
        _voiceEnabled = voiceEnabled;
        _voiceCommandsEnabled = voiceCommandsEnabled;
        _loading = false;
      });
    } on AppScannerException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _status = MonitoringStatus.disabled();
        _loading = false;
      });
    }
  }

  Future<void> _saveBackendUrl() async {
    final url = _backendUrlController.text.trim();
    if (url.isEmpty) return;
    setState(() => _busy = true);
    final saved = await _discoveryService.setBackendUrl(url);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (saved != null) {
        _backendUrl = saved;
        _notice = 'Backend address saved: $saved';
      } else {
        _error =
            'That address was not accepted. It must start with http:// or https://.';
      }
    });
  }

  Future<void> _checkBackendHealth() async {
    setState(() => _busy = true);
    final ok = await _discoveryService.checkBackendHealth();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _backendHealth =
          ok
              ? 'Backend is reachable at $_backendUrl.'
              : 'Backend could not be reached at $_backendUrl. Start it first (see the setup guide).';
    });
  }

  Future<void> _onToggle(bool enabled) async {
    if (_busy) return;
    if (enabled) {
      // Onboarding first: the user must understand what monitoring
      // does before it is turned on.
      final accepted = await showMonitoringOnboardingDialog(context);
      if (!accepted || !mounted) return;
    }
    setState(() {
      _busy = true;
      _notice = null;
      _error = null;
    });
    try {
      final result = await widget.repository.setMonitoringEnabled(enabled);
      final status = await widget.repository.monitoringStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _notice =
            result == enabled
                ? (enabled
                    ? 'New app alerts are on. Apps already on your phone will not be reported as new.'
                    : 'New app alerts are off. Background checks have stopped.')
                : 'Monitoring did not change. Please try again.';
      });
      widget.onMonitoringChanged();
    } on AppScannerException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _requestNotificationPermission() async {
    setState(() {
      _busy = true;
      _notice = null;
      _error = null;
    });
    try {
      final granted =
          await widget.repository.requestNotificationPermission();
      final status = await widget.repository.monitoringStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _notice =
            granted
                ? 'Notifications are allowed. You will see new app alerts.'
                : 'Notifications are still off. Open Android Settings > Apps > PrivacyLens AI > Notifications to allow them.';
      });
    } on AppScannerException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openNotificationSettings() async {
    setState(() {
      _busy = true;
      _notice = null;
      _error = null;
    });
    final opened = await widget.repository.openNotificationSettings();
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!opened) {
        _error =
            'Could not open Android notification settings. Open Settings > Apps > PrivacyLens AI > Notifications yourself.';
      }
    });
    // Refresh the channel state when the user comes back.
    await _loadStatus();
  }

  Future<void> _checkNow() async {
    setState(() {
      _busy = true;
      _notice = null;
      _error = null;
    });
    try {
      final found = await widget.repository.checkNewAppsNow();
      final status = await widget.repository.monitoringStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _notice =
            found.isEmpty
                ? 'No new apps found. Your list is up to date.'
                : found.length == 1
                ? 'Found 1 new app: ${found.first.appName}. A notification was shown.'
                : 'Found ${found.length} new apps. Notifications were shown for each one.';
      });
      widget.onMonitoringChanged();
    } on AppScannerException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetBaseline() async {
    setState(() {
      _busy = true;
      _notice = null;
      _error = null;
    });
    try {
      await widget.repository.resetMonitoringBaseline();
      final status = await widget.repository.monitoringStatus();
      if (!mounted) return;
      setState(() {
        _status = status;
        _notice =
            'Done. The apps on your phone now are treated as already seen, so they will not be reported as new.';
      });
    } on AppScannerException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// One control for the whole app language: it sets the UI
  /// language (Urdu = right-to-left) and the explanation/voice
  /// language together, so they never disagree.
  Future<void> _setAppLanguage(AppLanguage language) async {
    appLanguageNotifier.value = language;
    await _prefs.setAppLanguageCode(language.code);
    await _prefs.setLanguage(language.explanation);
    if (!mounted) return;
    setState(() {
      _appLanguage = language;
      _language = language.explanation;
      _voiceNote = null;
    });
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    appThemeModeNotifier.value = mode;
    await _prefs.setThemeMode(mode == ThemeMode.light ? 'light' : 'dark');
    if (!mounted) return;
    setState(() => _themeMode = mode);
  }

  Future<void> _setSpeechRate(double rate) async {
    await sharedVoiceController.setRate(rate);
    if (!mounted) return;
    setState(() => _speechRate = rate);
  }

  Future<void> _stopSpeaking() async {
    await sharedVoiceController.stop();
    await _voice.stopSpeaking();
  }

  Future<void> _setVoiceEnabled(bool enabled) async {
    await _prefs.setVoiceEnabled(enabled);
    if (!mounted) return;
    setState(() => _voiceEnabled = enabled);
  }

  Future<void> _setVoiceCommandsEnabled(bool enabled) async {
    await _prefs.setVoiceCommandsEnabled(enabled);
    if (!mounted) return;
    setState(() => _voiceCommandsEnabled = enabled);
  }

  /// Speaks one short line in the current language so the user
  /// can hear whether voice output (and the Urdu voice) works on
  /// this phone before relying on it in a result screen.
  Future<void> _testVoice() async {
    if (_voiceBusy) return;
    setState(() {
      _voiceBusy = true;
      _voiceNote = null;
    });
    final sample =
        _language == ExplanationLanguage.urdu
            ? 'پرائیویسی لینز تیار ہے۔ میں آپ کی پرائیویسی کی وضاحت اردو میں سنا سکتا ہوں۔'
            : _language == ExplanationLanguage.romanUrdu
            ? 'PrivacyLens tayyar hai. Main aap ki privacy ki wazahat Roman Urdu mein suna sakta hoon.'
            : 'PrivacyLens is ready. I can read your privacy summary aloud in English or Urdu.';
    try {
      if (!await _voice.isTtsAvailable()) {
        if (mounted) {
          setState(
            () => _voiceNote = 'Voice output is not available on this phone.',
          );
        }
        return;
      }
      if (_language == ExplanationLanguage.urdu &&
          await _voice.languageAvailability(_language) == 'missingData') {
        if (mounted) {
          setState(
            () =>
                _voiceNote =
                    'Urdu voice is not installed on this phone. Install the Urdu voice in Google Text-to-Speech, or choose Roman Urdu — it is spoken with the English voice.',
          );
        }
        return;
      }
      final ok = await _voice.speak(sample, _language);
      if (mounted && !ok) {
        setState(
          () => _voiceNote = 'Voice output could not start on this phone.',
        );
      }
    } catch (e) {
      if (mounted) setState(() => _voiceNote = e.toString());
    } finally {
      if (mounted) setState(() => _voiceBusy = false);
    }
  }

  String _readableTime(String? iso) {
    if (iso == null || iso.isEmpty) return 'Never';
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return iso;
    }
  }

  Widget _diagRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: const TextStyle(color: AppTheme.textMuted),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body:
          _loading
              ? const Center(
                child: CircularProgressIndicator(color: AppTheme.tealPrimary),
              )
              : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_error != null)
                    _MessageCard(message: _error!, isError: true),
                  if (_notice != null) _MessageCard(message: _notice!),
                  if (_error != null || _notice != null)
                    const SizedBox(height: 12),
                  const Text(
                    'Language and Appearance',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'One language for the whole app: menus, summaries, and voice. Urdu switches the layout right-to-left.',
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'App language',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 10),
                          SegmentedButton<AppLanguage>(
                            segments: const [
                              ButtonSegment(
                                value: AppLanguage.english,
                                label: Text('English'),
                              ),
                              ButtonSegment(
                                value: AppLanguage.urdu,
                                label: Text('اردو'),
                              ),
                              ButtonSegment(
                                value: AppLanguage.romanUrdu,
                                label: Text('Roman Urdu'),
                              ),
                            ],
                            selected: {_appLanguage},
                            onSelectionChanged: (selected) {
                              if (selected.isNotEmpty) {
                                _setAppLanguage(selected.first);
                              }
                            },
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Theme',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 10),
                          SegmentedButton<ThemeMode>(
                            segments: const [
                              ButtonSegment(
                                value: ThemeMode.dark,
                                label: Text('Dark'),
                                icon: Icon(Icons.dark_mode_outlined),
                              ),
                              ButtonSegment(
                                value: ThemeMode.light,
                                label: Text('Light lavender'),
                                icon: Icon(Icons.light_mode_outlined),
                              ),
                            ],
                            selected: {_themeMode},
                            onSelectionChanged: (selected) {
                              if (selected.isNotEmpty) {
                                _setThemeMode(selected.first);
                              }
                            },
                          ),
                          const SizedBox(height: 12),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Voice and Assistant',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Voice output reads results aloud. Voice commands are a beta — they only listen when you tap the mic.',
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SwitchListTile(
                            title: const Text(
                              'Voice output (Listen buttons)',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: const Text(
                              'Hear results spoken aloud instead of reading them.',
                            ),
                            value: _voiceEnabled,
                            onChanged: _setVoiceEnabled,
                            contentPadding: EdgeInsets.zero,
                          ),
                          SwitchListTile(
                            title: const Text(
                              'Voice commands (beta)',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: const Text(
                              'Show a mic button on Home. Say “Scan this app”, “Explain in Urdu”, “Open scanner”, or “Read summary”. Recognition runs on your phone; if it is unavailable, the mic says so.',
                            ),
                            value: _voiceCommandsEnabled,
                            onChanged: _setVoiceCommandsEnabled,
                            contentPadding: EdgeInsets.zero,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _voiceBusy ? null : _testVoice,
                                  icon: const Icon(Icons.volume_up_outlined),
                                  label: const Text('Test voice'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _stopSpeaking,
                                  icon: const Icon(Icons.stop),
                                  label: const Text('Stop speaking'),
                                ),
                              ),
                            ],
                          ),
                          if (_voiceNote != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _voiceNote!,
                              style: const TextStyle(
                                color: AppTheme.textMuted,
                                fontSize: 13,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              const Text(
                                'Speech speed',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                              Expanded(
                                child: Slider(
                                  value: _speechRate,
                                  min: 0.75,
                                  max: 1.25,
                                  divisions: 2,
                                  label: '${_speechRate.toStringAsFixed(2)}×',
                                  onChanged: _setSpeechRate,
                                ),
                              ),
                              Text('${_speechRate.toStringAsFixed(2)}×'),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Urdu needs an installed Urdu voice (ur-PK) for natural pronunciation. If it is missing, Lens speaks Roman Urdu instead and says so — an English voice is never presented as natural Urdu. No cloud voice is used; nothing is sent anywhere for speech.',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: TextButton.icon(
                              onPressed: () => _voice.openTtsSettings(),
                              icon: const Icon(Icons.settings_voice_outlined),
                              label: const Text('Open voice settings'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Monitoring',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Get a message when a new app is installed, so you can check it if you want to.',
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: SwitchListTile(
                      title: const Text(
                        'Tell me about new apps',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        (_status?.enabled ?? false)
                            ? 'On — PrivacyLens watches for new installs.'
                            : 'Off — no background checks run.',
                      ),
                      value: _status?.enabled ?? false,
                      onChanged: _busy ? null : _onToggle,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.notifications_outlined,
                                color: AppTheme.tealBright,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Notifications',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              Text(
                                (_status?.notificationsGranted ?? false)
                                    ? 'Allowed'
                                    : (_status?.notificationsPermissionNeeded ??
                                            false)
                                    ? 'Not allowed'
                                    : 'Allowed by Android',
                                style: const TextStyle(
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Alerts need notification permission on Android 13 and later. Without it, PrivacyLens cannot show you a message when a new app arrives.',
                            style: TextStyle(color: AppTheme.textMuted),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed:
                                  _busy
                                      ? null
                                      : _requestNotificationPermission,
                              child: const Text('Allow notifications'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.notifications_active_outlined,
                                color: AppTheme.tealBright,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Alert banners',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              Text(
                                _status?.headsUpLabel ?? 'Unknown',
                                style: const TextStyle(
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _channelState?.guidance ??
                                'New-app alerts use a high-importance channel, so they appear as a banner on your screen while you use the phone.',
                            style: const TextStyle(
                              color: AppTheme.textMuted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton(
                              onPressed:
                                  _busy ? null : _openNotificationSettings,
                              child: const Text(
                                'Open notification settings',
                              ),
                            ),
                          ),
                          const Text(
                            'If banners are off, PrivacyLens cannot turn '
                            'them back on itself — Android only lets you '
                            'change that in system settings.',
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Check now',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Compare your apps with the last check and show a message for any new app. This does not check any app\u2019s permissions.',
                            style: const TextStyle(color: AppTheme.textMuted),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _busy ? null : _checkNow,
                              icon: const Icon(Icons.search),
                              label: const Text('Check for new apps now'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: TextButton(
                              onPressed: _busy ? null : _resetBaseline,
                              child: const Text(
                                'Mark all current apps as already seen',
                              ),
                            ),
                          ),
                          if (_status != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                'Apps remembered: ${_status!.snapshotCount} · '
                                'Already notified about: ${_status!.notifiedCount}',
                                style: const TextStyle(
                                  color: AppTheme.textFaint,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const MonitoringLimitationsCard(),
                  const SizedBox(height: 16),
                  const Text(
                    'Monitoring diagnostics',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'If a new app arrives but no message appears, check here first — a missed notification is shown here instead of staying silent.',
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _diagRow(
                            'Monitoring',
                            (_status?.enabled ?? false) ? 'On' : 'Off',
                          ),
                          _diagRow(
                            'Notifications',
                            (_status?.notificationsGranted ?? false)
                                ? 'Allowed'
                                : 'Not allowed',
                          ),
                          _diagRow(
                            'Alert banners',
                            _status?.headsUpLabel ?? 'Unknown',
                          ),
                          _diagRow(
                            'Last successful check',
                            _readableTime(_status?.lastCheckIso),
                          ),
                          _diagRow(
                            'Last new app found',
                            _status?.lastDetectedAppName != null
                                ? '${_status!.lastDetectedAppName} (${_status!.lastDetectedPackage}) · ${_readableTime(_status!.lastDetectedIso)}'
                                : 'None yet',
                          ),
                          _diagRow(
                            'Last install event seen',
                            _status?.lastReceiverEvent ?? 'None yet',
                          ),
                          _diagRow(
                            'Last background check ran',
                            _readableTime(_status?.lastWorkRunIso),
                          ),
                          if (_status?.lastNotificationError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Notification problem: ${_status!.lastNotificationError}',
                              style: const TextStyle(color: AppTheme.danger),
                            ),
                          ],
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _busy ? null : _checkNow,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Run a check now'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Privacy and Data',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Your scan history lives only on this phone. Cloud analysis (Gemini) happens only for an app you approve, and only after a separate AI consent.',
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Local scan history',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Completed scans, kept on this phone only. Clearing it also clears Home, Radar, and Insights.',
                            style: TextStyle(color: AppTheme.textMuted),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                await ScanHistoryService().clear();
                                if (mounted) {
                                  setState(
                                    () =>
                                        _notice =
                                            'Scan history cleared.',
                                  );
                                }
                              },
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Clear scan history'),
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Cloud analysis consent',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Nothing is sent to the backend without your approval for that app. The AI consent is asked again for every assessment, and Gemini is never sent your full app list.',
                            style: TextStyle(color: AppTheme.textMuted),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'PrivacyLens’s own permissions',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Internet (to reach your backend), notifications (new-app alerts), microphone only while you hold the Lens mic (voice commands beta), and querying installed apps (to show the list). No location, contacts, or storage access is requested.',
                            style: TextStyle(color: AppTheme.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Advanced — Backend (policy checks)',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Privacy Policy and Terms are looked up through this backend. For local testing it is the backend on your laptop; for a public setup, change it to your HTTPS address.',
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _backendUrlController,
                            decoration: const InputDecoration(
                              labelText: 'Backend address',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton(
                                  onPressed: _busy ? null : _saveBackendUrl,
                                  child: const Text('Save address'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed:
                                      _busy ? null : _checkBackendHealth,
                                  child: const Text('Test connection'),
                                ),
                              ),
                            ],
                          ),
                          if (_backendHealth != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(_backendHealth!),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'About & limits',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const LogoWidget(size: 44),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'PrivacyLens AI — Premium Edition (0.7.0+7)',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      'See the Risk. Hear the Truth. Stay in Control.',
                                      style: TextStyle(
                                        color: AppTheme.textMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (widget.deviceLabel != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                widget.deviceLabel!,
                                style: const TextStyle(
                                  color: AppTheme.textMuted,
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          const Text(
                            'Your app list is kept only on this phone. It is never sent anywhere.',
                            style: TextStyle(color: AppTheme.textMuted),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppConstants.visibilityNotice,
                            style: const TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            AppConstants.noMaliciousClaim,
                            style: const TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color:
            isError
                ? AppTheme.danger.withValues(alpha: 0.15)
                : AppTheme.tealPrimary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isError ? AppTheme.danger : AppTheme.tealPrimary,
        ),
      ),
      child: Text(message),
    );
  }
}
