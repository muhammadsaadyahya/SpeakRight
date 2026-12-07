import 'package:flutter/material.dart';

import '../../../app/theme.dart';

/// Press and hold anywhere on this area while you think: silence won't end the answer
/// until you let go (Done still works). The same gesture as the interview screen, used
/// in Retry, Learn and Technical prep.
///
/// A Listener (raw touches), not a GestureDetector: it doesn't compete with scrolling or
/// buttons, so the hold starts the instant the finger lands.
class HoldToThink extends StatelessWidget {
  const HoldToThink({
    super.key,
    required this.listening,
    required this.onHold,
    required this.setHold,
    required this.child,
    this.voiceNote,
    this.fill = false,
  });

  final bool listening;
  final bool onHold;
  final ValueChanged<bool> setHold;
  final Widget child;

  /// Shown under the area when the phone voice took over from the Gemini voice.
  final String? voiceNote;

  /// Take all the space given (a big touch target), content centred.
  final bool fill;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => setHold(true),
      onPointerUp: (_) => setHold(false),
      onPointerCancel: (_) => setHold(false),
      child: Column(
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          child,
          if (listening) ...[
            const SizedBox(height: 10),
            Text(
              onHold ? 'Holding: take your time' : 'Need time? Press and hold here',
              style: context.tt.labelSmall?.copyWith(color: onHold ? context.cs.primary : null),
            ),
          ],
          if (voiceNote != null) ...[
            const SizedBox(height: 8),
            Text(
              voiceNote!,
              textAlign: TextAlign.center,
              style: context.tt.labelSmall?.copyWith(color: context.sr.muted),
            ),
          ],
        ],
      ),
    );
  }
}
