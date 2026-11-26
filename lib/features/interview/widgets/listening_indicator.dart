import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
      _pulse.duration = const Duration(milliseconds: 900);
      _pulse.repeat(reverse: true);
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
    final scheme = Theme.of(context).colorScheme;
    final (icon, color, label) = switch (widget.phase) {
      MicPhase.listening => (Icons.mic, scheme.primary, 'Listening… speak now'),
      MicPhase.interviewerSpeaking => (Icons.record_voice_over, scheme.outline, 'Interviewer speaking'),
      MicPhase.thinking => (Icons.psychology_alt, scheme.tertiary, 'Interviewer is thinking…'),
      MicPhase.idle => (Icons.mic_off, scheme.outline, 'Mic off'),
    };
    return Semantics(
      label: label,
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _pulse,
            builder: (context, child) {
              final t = _pulse.value;
              return Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: 0.12 + 0.18 * t),
                  boxShadow: widget.phase == MicPhase.listening || widget.phase == MicPhase.thinking
                      ? [
                          BoxShadow(
                            color: color.withValues(alpha: 0.35 * (1 - t)),
                            blurRadius: 4 + 20 * t,
                            spreadRadius: 2 + 14 * t,
                          )
                        ]
                      : null,
                ),
                child: Transform.scale(scale: 1 + 0.12 * t, child: child),
              );
            },
            child: Icon(icon, size: widget.size * 0.5, color: color),
          ),
          const SizedBox(height: 8),
          Text(label, style: Theme.of(context).textTheme.titleMedium),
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
