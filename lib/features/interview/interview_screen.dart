import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/api/api_client.dart';
import '../onboarding/key_setup_screen.dart';
import '../settings/settings_screen.dart';
import 'interview_controller.dart';
import '../report/report_screen.dart';
import 'turn_detector.dart';
import 'widgets/listening_indicator.dart';
import 'widgets/scratchpad.dart';

/// The live interview (PRD F3).
class InterviewScreen extends ConsumerStatefulWidget {
  const InterviewScreen(
      {super.key, required this.role, required this.level, required this.lengthMin, this.mode = 'general'});
  final String mode;
  final String role;
  final String level;
  final int lengthMin;

  @override
  ConsumerState<InterviewScreen> createState() => _InterviewScreenState();
}

class _InterviewScreenState extends ConsumerState<InterviewScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => ref
        .read(interviewControllerProvider.notifier)
        .start(role: widget.role, level: widget.level, lengthMin: widget.lengthMin, mode: widget.mode));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String _clock(int ms) {
    final s = ms ~/ 1000;
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  Future<void> _confirmEnd() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('End the interview?'),
        content: const Text('Your answers so far are saved.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep going')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('End')),
        ],
      ),
    );
    if (ok == true) await ref.read(interviewControllerProvider.notifier).endInterview();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(interviewControllerProvider);
    final c = ref.read(interviewControllerProvider.notifier);

    ref.listen(interviewControllerProvider, (prev, next) {
      if (prev?.phase != InterviewPhase.ended && next.phase == InterviewPhase.ended &&
          next.sessionId != null) {
        Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => ReportScreen(sessionId: next.sessionId!)));
      }
      if ((prev?.lines.length ?? 0) != next.lines.length) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.animateTo(_scroll.position.maxScrollExtent,
                duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
          }
        });
      }
    });

    final listening = s.phase == InterviewPhase.listening;
    final total = s.lengthMin * 60000;
    final left = (total - s.elapsedMs).clamp(0, total);
    final deep = ref.watch(settingsProvider).value?.interviewerSpeed.startsWith('deep') ?? false;
    final hint = switch (s.phase) {
      InterviewPhase.listening when s.nearMax => '15 seconds left for this answer',
      InterviewPhase.listening when s.onHold => 'Thinking time: auto-end paused while you hold',
      InterviewPhase.listening when s.turnState == TurnState.armed =>
        'Pause to finish, or tap Done',
      InterviewPhase.listening => "Speak when you're ready",
      InterviewPhase.thinking when deep => 'Deep interviewer: this can take up to 30 s',
      InterviewPhase.thinking => 'Reading your answer',
      _ => '',
    };
    return PopScope(
      canPop: s.phase == InterviewPhase.ended || s.phase == InterviewPhase.idle ||
          s.phase == InterviewPhase.error,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmEnd();
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // top bar: End · transcript · question + time left
                Row(children: [
                  if (s.phase != InterviewPhase.ended && s.phase != InterviewPhase.idle)
                    ActionChip(
                      avatar: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('End'),
                      onPressed: _confirmEnd,
                    ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Scratchpad',
                    onPressed: () => showScratchpad(context),
                    icon: const Icon(Icons.draw_rounded),
                  ),
                  IconButton(
                    tooltip: 'Transcript',
                    onPressed: s.lines.isEmpty ? null : () => _showTranscript(s.lines),
                    icon: const Icon(Icons.notes_rounded),
                  ),
                  ScorePill(
                    label: 'Question ${s.answers + 1} · ${_clock(left)} left',
                    colors: (fg: context.cs.onSurface, bg: context.sr.surface2),
                  ),
                ]),
                const SizedBox(height: 10),
                SrBar(value: total == 0 ? 0 : s.elapsedMs / total, gradient: true, height: 5),
                const SizedBox(height: 16),
                if (s.backupNote != null) ...[
                  _BackupNote(text: s.backupNote!),
                  const SizedBox(height: 12),
                ],

                // the current question
                // Long questions (puzzles) scroll inside the card instead of overflowing.
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .38),
                  child: SrCard(
                    child: SingleChildScrollView(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Eyebrow('Interviewer'),
                        const SizedBox(height: 8),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: Text(
                            s.currentQuestion.isEmpty
                                ? 'Getting your first question ready…'
                                : s.currentQuestion,
                            key: ValueKey(s.currentQuestion),
                            style: context.tt.titleLarge
                                ?.copyWith(height: 1.4, fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (s.coachNote != null) ...[
                          const SizedBox(height: 10),
                          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Icon(Icons.favorite_rounded, size: 16, color: context.cs.primary),
                            const SizedBox(width: 6),
                            Expanded(child: Text(s.coachNote!, style: context.tt.bodySmall)),
                          ]),
                        ],
                      ]),
                    ),
                  ),
                ),

                // Shrinks to fit when a long question takes the space (overflow fix).
                // Press and hold ANYWHERE here while you think (owner: hold the screen, not
                // a button): silence won't end the answer until you let go.
                Expanded(
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: (_) => c.setHold(true),
                    onPointerUp: (_) => c.setHold(false),
                    onPointerCancel: (_) => c.setHold(false),
                    child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: MediaQuery.sizeOf(context).width - 40,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          ListeningIndicator(phase: s.micPhase, size: 104),
                          const SizedBox(height: 6),
                          Text(hint, style: context.tt.bodySmall, textAlign: TextAlign.center),
                          if (listening) ...[
                            const SizedBox(height: 14),
                            _VoiceLevel(level: s.prob.clamp(0, 1).toDouble()),
                            const SizedBox(height: 10),
                            Text(s.onHold ? 'Holding: take your time' : 'Need time? Press and hold here',
                                style: context.tt.labelSmall?.copyWith(
                                    color: s.onHold ? context.cs.primary : null)),
                          ],
                        ]),
                      ),
                    ),
                  ),
                  ),
                ),

                if (s.phase == InterviewPhase.error && s.error != null) ...[
                  _ErrorCard(error: s.error!, onRetry: s.canRetry ? c.retry : null),
                  const SizedBox(height: 12),
                ],
                Row(children: [
                  Expanded(
                    flex: 2,
                    child: OutlinedButton.icon(
                      // disabled (not silently ignored) once you've started answering
                      onPressed: listening && s.turnState != TurnState.armed ? c.repeat : null,
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12)),
                      icon: const Icon(Icons.replay_rounded, size: 20),
                      label: const Text('Repeat', maxLines: 1, softWrap: false),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 3,
                    child: FilledButton.icon(
                      onPressed: listening ? c.done : null,
                      icon: const Icon(Icons.check_rounded),
                      label: const Text('Done'),
                    ),
                  ),
                ]),
                if (s.lastLatencyMs != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Last reply in ${(s.lastLatencyMs! / 1000).toStringAsFixed(1)} s',
                        style: context.tt.labelSmall, textAlign: TextAlign.center),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showTranscript(List<ChatLine> lines) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .7,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            Text('Transcript', style: ctx.tt.titleLarge),
            const SizedBox(height: 12),
            for (final line in lines)
              Align(
                alignment: line.fromAi ? Alignment.centerLeft : Alignment.centerRight,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.all(12),
                  constraints: const BoxConstraints(maxWidth: 320),
                  decoration: BoxDecoration(
                    color: line.fromAi ? ctx.sr.surface2 : ctx.sr.primarySoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(line.text, style: ctx.tt.bodyMedium),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Live voice level while listening: bars in the AI gradient that follow the VAD
/// speech probability, so the user sees they're being heard.
class _VoiceLevel extends StatelessWidget {
  const _VoiceLevel({required this.level});
  final double level;
  @override
  Widget build(BuildContext context) {
    const shape = [0.35, 0.6, 0.9, 1.0, 0.8, 0.55, 0.3];
    return SizedBox(
      height: 34,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final k in shape)
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            margin: const EdgeInsets.symmetric(horizontal: 2.5),
            width: 5,
            height: 6 + 28 * k * level,
            decoration:
                BoxDecoration(gradient: SrColors.ai, borderRadius: BorderRadius.circular(3)),
          ),
      ]),
    );
  }
}

class _BackupNote extends StatelessWidget {
  const _BackupNote({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => SrCard(
        border: false,
        color: context.sr.warnSoft,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          Icon(Icons.info_outline_rounded, size: 18, color: context.sr.warn),
          const SizedBox(width: 10),
          Expanded(
              child: Text(text,
                  style: context.tt.bodySmall?.copyWith(color: context.cs.onSurface))),
          if (text.contains('Settings'))
            TextButton(
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const KeySetupScreen())),
                child: const Text('Fix key')),
        ]),
      );
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.error, this.onRetry});
  final ApiException error;
  final VoidCallback? onRetry;

  String get _text {
    if (error.code == 'MIC_PERMISSION') return error.message;
    if (error.isNetwork) {
      return "Couldn't reach the interviewer. Check the server is running and the phone is on "
          'the same Wi-Fi (or the tunnel URL in Settings). Your answer is kept.';
    }
    if (error.isKeyProblem) return '${error.message} Fix it in your keys, then retry.';
    if (error.code.endsWith('RATE_LIMITED')) return '${error.message} Wait a few seconds, then retry.';
    return error.message;
  }

  @override
  Widget build(BuildContext context) {
    return SrCard(
      border: false,
      color: context.sr.badSoft,
      padding: const EdgeInsets.all(14),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_text),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                if (onRetry != null) FilledButton(onPressed: onRetry, child: const Text('Retry')),
                if (error.isKeyProblem)
                  OutlinedButton(
                      onPressed: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => const KeySetupScreen())),
                      child: const Text('Fix key')),
                if (error.isNetwork)
                  OutlinedButton(
                      onPressed: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
                      child: const Text('Settings')),
              ],
            ),
          ],
      ),
    );
  }
}
