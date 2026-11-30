import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/explanation_language.dart';
import '../../core/theme/app_theme.dart';
import '../../data/services/voice_controller.dart';

/// Decorative speaking indicator: animated bars that move while
/// [VoiceController] is speaking. It is a speaking indicator, not
/// a measurement of the audio signal — the label says so in the
/// player bar's semantics.
class VoiceWaveform extends StatefulWidget {
  const VoiceWaveform({
    super.key,
    required this.active,
    this.color = AppTheme.neonTurquoise,
    this.height = 28,
    this.barCount = 14,
  });

  final bool active;
  final Color color;
  final double height;
  final int barCount;

  @override
  State<VoiceWaveform> createState() => _VoiceWaveformState();
}

class _VoiceWaveformState extends State<VoiceWaveform>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: List<Widget>.generate(widget.barCount, (i) {
              final phase = (_controller.value * 2 + i * 0.35) % 1.0;
              final amp =
                  widget.active
                      ? 0.25 + 0.75 * (0.5 + 0.5 * math.sin(phase * 2 * math.pi))
                      : 0.25;
              return Container(
                width: 3,
                height: widget.height * amp,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(
                  color: widget.color.withValues(
                    alpha: widget.active ? 0.9 : 0.4,
                  ),
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            }),
          );
        },
      ),
    );
  }
}

/// Compact audio player shown above the navigation bar while the
/// assistant is speaking or paused (Premium §13). It shows the
/// language, the state, the speaking indicator, and only controls
/// that work: Stop, Replay, Pause/Resume (real, sentence-level),
/// and playback speed. Voice OFF never shows this bar.
class VoicePlayerBar extends StatelessWidget {
  const VoicePlayerBar({super.key, required this.controller, this.onSettings});

  final VoiceController controller;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!controller.hasSpeech) return const SizedBox.shrink();
        final speaking = controller.isSpeaking;
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: AppTheme.glassDecoration(radius: 16),
          child: Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(
                  gradient: AppTheme.brandGradient,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  speaking ? Icons.graphic_eq : Icons.pause_circle_outline,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      controller.label.isEmpty
                          ? 'Lens is speaking'
                          : controller.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      speaking
                          ? 'Speaking · ${controller.language.label} · ${controller.rate.toStringAsFixed(2)}×'
                          : controller.isPaused
                          ? 'Paused · ${controller.language.label}'
                          : controller.language.label,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              VoiceWaveform(active: speaking, height: 24, barCount: 10),
              const SizedBox(width: 6),
              if (speaking)
                _PlayerButton(
                  icon: Icons.pause,
                  label: 'Pause',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    controller.pause();
                  },
                )
              else if (controller.isPaused)
                _PlayerButton(
                  icon: Icons.play_arrow,
                  label: 'Resume',
                  onTap: () {
                    HapticFeedback.lightImpact();
                    controller.resume();
                  },
                ),
              _PlayerButton(
                icon: Icons.replay,
                label: 'Replay',
                onTap: () {
                  HapticFeedback.lightImpact();
                  controller.replay();
                },
              ),
              PopupMenuButton<double>(
                icon: const Icon(
                  Icons.speed,
                  color: AppTheme.textSecondary,
                  size: 20,
                ),
                tooltip: 'Playback speed',
                onSelected: (rate) => controller.setRate(rate),
                itemBuilder:
                    (context) => <PopupMenuEntry<double>>[
                      for (final rate in <double>[0.75, 1.0, 1.25])
                        PopupMenuItem<double>(
                          value: rate,
                          child: Text(
                            '${rate.toStringAsFixed(2)}×${rate == controller.rate ? '  ✓' : ''}',
                          ),
                        ),
                    ],
              ),
              _PlayerButton(
                icon: Icons.stop,
                label: 'Stop speaking',
                onTap: () {
                  HapticFeedback.lightImpact();
                  controller.stop();
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PlayerButton extends StatelessWidget {
  const _PlayerButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, color: AppTheme.textPrimary, size: 20),
      tooltip: label,
      onPressed: onTap,
      visualDensity: VisualDensity.compact,
    );
  }
}
