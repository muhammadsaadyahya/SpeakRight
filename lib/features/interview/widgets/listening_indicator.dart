import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme.dart';

/// What the interviewer screen shows about the microphone.
enum MicPhase { idle, interviewerSpeaking, listening, thinking }

/// Big mic icon that PULSES while the app is listening, so the user knows
/// exactly when to start speaking (the mic needs ~0.65 s to start; see TRD §4.2).
/// No beep on purpose: a sound could end up in the recording.
class ListeningIndicator extends StatefulWidget {
  const ListeningIndicator({super.key, required this.phase, this.size = 96});

  final MicPhase phase;
  final double size;

  @override
  State<ListeningIndicator> createState() => _ListeningIndicatorState();
}

class _ListeningIndicatorState extends State<ListeningIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(ListeningIndicator old) {
    super.didUpdateWidget(old);
    if (old.phase != widget.phase) _sync();
  }

  void _sync() {
    if (widget.phase == MicPhase.listening) {
      _pulse.duration = const Duration(milliseconds: 1800);
      _pulse.repeat();
    } else if (widget.phase == MicPhase.thinking) {
      // Slow, calm pulse: something is happening, so a gap never looks like a freeze.
      _pulse.duration = const Duration(milliseconds: 1500);
      _pulse.repeat(reverse: true);
    } else {
      _pulse
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sr = context.sr;
    final active = widget.phase == MicPhase.listening || widget.phase == MicPhase.thinking;
    final (icon, label) = switch (widget.phase) {
      MicPhase.listening => (Icons.mic_rounded, 'Listening…'),
      MicPhase.interviewerSpeaking => (Icons.graphic_eq_rounded, 'Interviewer speaking'),
      MicPhase.thinking => (Icons.auto_awesome_rounded, 'Thinking…'),
      MicPhase.idle => (Icons.mic_off_rounded, 'Mic off'),
    };
    final size = widget.size;
    return Semantics(
      label: label,
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: size * 1.8,
            height: size * 1.8,
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (context, child) {
                final t = _pulse.value;
                return Stack(alignment: Alignment.center, children: [
                  if (widget.phase == MicPhase.listening) ...[
                    // two expanding halos in the AI gradient
                    for (final k in [0.0, 0.5])
                      Opacity(
                        opacity: (0.28 * (1 - ((t + k) % 1))).clamp(0, 1),
                        child: Container(
                          width: size * (1.05 + 0.75 * ((t + k) % 1)),
                          height: size * (1.05 + 0.75 * ((t + k) % 1)),
                          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: SrColors.ai),
                        ),
                      ),
                  ],
                  Transform.scale(
                    scale: widget.phase == MicPhase.thinking ? 0.96 + 0.06 * t : 1,
                    child: Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: active ? SrColors.ai : null,
                        color: active ? null : sr.surface2,
                        boxShadow: active
                            ? [BoxShadow(color: const Color(0xFF5B6CF6).withValues(alpha: .35),
                                blurRadius: 28, offset: const Offset(0, 10))]
                            : null,
                      ),
                      child: Icon(icon, size: size * 0.42,
                          color: active ? Colors.white : sr.muted),
                    ),
                  ),
                ]);
              },
            ),
          ),
          Text(label, style: context.tt.titleLarge),
        ],
      ),
    );
  }
}

/// Optional "start speaking" vibration (setting, default ON).
/// Uses Flutter's built-in haptics: no extra package or permission.
/// If the phone's system touch-vibration is off, Android may skip it.
Future<void> listeningHaptic({required bool enabled}) async {
  if (enabled) await HapticFeedback.heavyImpact();
}
