import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/api/api_client.dart';
import '../onboarding/key_setup_screen.dart';
import '../settings/settings_screen.dart';
import 'interview_controller.dart';
import 'session_summary_screen.dart';
import 'turn_detector.dart';
import 'widgets/listening_indicator.dart';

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
    final t = Theme.of(context).textTheme;

    ref.listen(interviewControllerProvider, (prev, next) {
      if (prev?.phase != InterviewPhase.ended && next.phase == InterviewPhase.ended &&
          next.sessionId != null) {
        Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => SessionSummaryScreen(sessionId: next.sessionId!)));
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
    return PopScope(
      canPop: s.phase == InterviewPhase.ended || s.phase == InterviewPhase.idle ||
          s.phase == InterviewPhase.error,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmEnd();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('${_clock(s.elapsedMs)} / ${s.lengthMin}:00'),
          actions: [
            if (s.phase != InterviewPhase.ended && s.phase != InterviewPhase.idle)
              TextButton(onPressed: _confirmEnd, child: const Text('End interview')),
          ],
        ),
        body: Column(
          children: [
            if (s.backupNote != null)
              MaterialBanner(
                content: Text(s.backupNote!),
                leading: const Icon(Icons.info_outline),
                actions: [
                  if (s.backupNote!.contains('Settings'))
                    TextButton(
                        onPressed: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => const KeySetupScreen())),
                        child: const Text('Fix key')),
                  const SizedBox.shrink(),
                ],
              ),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                itemCount: s.lines.length,
                itemBuilder: (_, i) {
                  final line = s.lines[i];
                  return Align(
                    alignment: line.fromAi ? Alignment.centerLeft : Alignment.centerRight,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.all(12),
                      constraints: const BoxConstraints(maxWidth: 320),
                      decoration: BoxDecoration(
                        color: line.fromAi
                            ? Theme.of(context).colorScheme.surfaceContainerHighest
                            : Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(line.text, style: t.bodyLarge),
                    ),
                  );
                },
              ),
            ),
            if (s.phase == InterviewPhase.error && s.error != null)
              _ErrorCard(error: s.error!, onRetry: s.canRetry ? c.retry : null),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                children: [
                  ListeningIndicator(phase: s.micPhase, size: 84),
                  if (s.phase == InterviewPhase.thinking &&
                      (ref.watch(settingsProvider).value?.interviewerSpeed.startsWith('deep') ??
                          false))
                    Text('Deep interviewer: this can take up to 30 s', style: t.bodySmall),
                  if (listening) ...[
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: s.prob.clamp(0, 1)),
                    if (s.turnState == TurnState.armed)
                      Text('Pause to finish, or tap Done', style: t.bodySmall),
                    if (s.nearMax) Text('15 seconds left for this answer', style: t.bodySmall),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: listening ? c.repeat : null,
                          icon: const Icon(Icons.replay),
                          label: const Text('Repeat'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: listening ? c.done : null,
                          icon: const Icon(Icons.check),
                          label: const Text('Done'),
                        ),
                      ),
                    ],
                  ),
                  if (s.lastLatencyMs != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('Last reply in ${(s.lastLatencyMs! / 1000).toStringAsFixed(1)} s',
                          style: t.labelSmall),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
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
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      color: Theme.of(context).colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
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
      ),
    );
  }
}
