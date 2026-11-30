
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_language.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/voice_commands.dart';
import '../../data/services/preferences_service.dart';
import '../../data/services/voice_controller.dart';
import '../../data/services/voice_service.dart';
import 'lens_avatar.dart';

/// Meet Lens — the assistant interaction panel (Premium §9).
///
/// A bottom sheet reachable from every major screen (the floating
/// Lens button in the shell). It shows the animated robot, a
/// microphone button, a text command input, the language selector,
/// what was heard, and Listen / Stop / Close controls.
///
/// Listening NEVER starts automatically: only the mic button (or
/// the typed command) starts it, and it stops after one result.
/// Speaking is driven by the shared [VoiceController], so Stop
/// here stops speech everywhere.
class LensPanel extends StatefulWidget {
  const LensPanel({
    super.key,
    required this.voiceController,
    required this.onCommand,
    required this.onLanguageChanged,
    this.initialState = LensState.idle,
  });

  final VoiceController voiceController;
  final void Function(ParsedVoiceCommand command, String heardText) onCommand;
  final void Function(AppLanguage language) onLanguageChanged;
  final LensState initialState;

  @override
  State<LensPanel> createState() => _LensPanelState();
}

class _LensPanelState extends State<LensPanel> {
  final VoiceService _voice = VoiceService();
  final PreferencesService _prefs = PreferencesService();
  final TextEditingController _textController = TextEditingController();
  LensState _state = LensState.idle;
  String _heardText = '';
  String? _errorMessage;
  bool _listening = false;
  bool _commandsEnabled = false;
  AppLanguage _language = AppLanguage.english;

  @override
  void initState() {
    super.initState();
    _state = widget.initialState;
    _language = appLanguageNotifier.value;
    _loadFlags();
  }

  Future<void> _loadFlags() async {
    final enabled = await _prefs.isVoiceCommandsEnabled();
    if (mounted) setState(() => _commandsEnabled = enabled);
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _listen() async {
    if (_listening) return;
    // Starting recognition stops any TTS first (Premium §13).
    await widget.voiceController.stop();
    setState(() {
      _listening = true;
      _state = LensState.listening;
      _errorMessage = null;
    });
    try {
      final heard = await _voice.listenOnce();
      if (!mounted) return;
      setState(() => _listening = false);
      if (heard == null || heard.isEmpty) {
        setState(() {
          _state = LensState.idle;
          _errorMessage =
              'Nothing was heard. Try again, or type a command below.';
        });
        return;
      }
      _handleHeard(heard);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _listening = false;
        _state = LensState.error;
        _errorMessage = e.toString();
      });
    }
  }

  void _handleHeard(String heard) {
    setState(() {
      _heardText = heard;
      _state = LensState.thinking;
    });
    final parsed = parseVoiceCommandRich(heard);
    if (parsed.command == VoiceCommand.unknown) {
      setState(() {
        _state = LensState.idle;
        _errorMessage =
            'I did not understand that. Try one of the example phrases below.';
      });
      return;
    }
    widget.onCommand(parsed, heard);
  }

  void _submitTyped() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    _textController.clear();
    _handleHeard(text);
  }

  Future<void> _setLanguage(AppLanguage language) async {
    setState(() => _language = language);
    appLanguageNotifier.value = language;
    await _prefs.setAppLanguageCode(language.code);
    await _prefs.setLanguage(language.explanation);
    widget.onLanguageChanged(language);
  }

  @override
  Widget build(BuildContext context) {
    String ui(String key) => AppStrings.ui(key, _language);
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppTheme.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              LensAvatar(size: 64, state: _state),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Lens',
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      _state.label,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ui('tagline'),
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: AppTheme.textSecondary),
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          if (_heardText.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: AppTheme.cardDecoration(),
              child: Text(
                '“$_heardText”',
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
          if (_errorMessage != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              _errorMessage!,
              style: const TextStyle(color: AppTheme.riskHigh, fontSize: 13),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _textController,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _submitTyped(),
                  decoration: InputDecoration(
                    hintText: 'Type a command — “Scan Snapchat”',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.send),
                      tooltip: 'Send command',
                      onPressed: _submitTyped,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _MicButton(
                listening: _listening,
                enabled: _commandsEnabled,
                onTap: _listen,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              for (final lang in AppLanguage.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(lang.label),
                    selected: _language == lang,
                    onSelected: (_) => _setLanguage(lang),
                  ),
                ),
              const Spacer(),
              TextButton.icon(
                onPressed: () {
                  HapticFeedback.lightImpact();
                  widget.voiceController.stop();
                  setState(() => _state = LensState.idle);
                },
                icon: const Icon(Icons.stop, size: 18),
                label: const Text('Stop speaking'),
              ),
            ],
          ),
          if (!_commandsEnabled) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'Voice commands are off. Turn them on in Settings → Voice and Assistant to use the microphone.',
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children:
                voiceCommandExamples
                    .map(
                      (example) => ActionChip(
                        label: Text(
                          example,
                          style: const TextStyle(fontSize: 12),
                        ),
                        onPressed: () => _handleHeard(
                          example.replaceAll('“', '').replaceAll('”', ''),
                        ),
                      ),
                    )
                    .toList(),
          ),
        ],
      ),
    );
  }
}

class _MicButton extends StatelessWidget {
  const _MicButton({
    required this.listening,
    required this.enabled,
    required this.onTap,
  });

  final bool listening;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap:
          enabled
              ? () {
                HapticFeedback.lightImpact();
                onTap();
              }
              : () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Voice commands are off. Enable them in Settings first.',
                    ),
                  ),
                );
              },
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          gradient: enabled ? AppTheme.brandGradient : null,
          color: enabled ? null : AppTheme.cardSurfaceLight,
          shape: BoxShape.circle,
          boxShadow:
              enabled
                  ? <BoxShadow>[
                    BoxShadow(
                      color: AppTheme.violet.withValues(alpha: 0.4),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ]
                  : null,
        ),
        child: Icon(
          listening ? Icons.hearing : Icons.mic,
          color: Colors.white,
        ),
      ),
    );
  }
}
