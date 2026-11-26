import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/mic_config.dart';
import '../interview/turn_detector.dart';
import '../interview/widgets/listening_indicator.dart';
import 'mic_lab_controller.dart';
import 'mic_lab_tests.dart';

/// Debug-only screen for the week-1 microphone / VAD spike.
class MicLabScreen extends ConsumerWidget {
  const MicLabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(micLabProvider);
    final c = ref.read(micLabProvider.notifier);
    final theme = Theme.of(context);
    final locked = s.running;

    return Scaffold(
      appBar: AppBar(title: const Text('Mic Lab (dev)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<MicTest>(
            initialValue: s.test,
            decoration: const InputDecoration(labelText: 'Test'),
            items: [
              for (final t in MicTest.values)
                DropdownMenuItem(value: t, child: Text(t.label)),
            ],
            onChanged: locked ? null : (t) => c.setTest(t!),
          ),
          const SizedBox(height: 8),
          Text(s.test.instructions, style: theme.textTheme.bodyMedium),
          if (s.test.referenceText != null) ...[
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(s.test.referenceText!,
                    style: theme.textTheme.titleMedium),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text('Mic source', style: theme.textTheme.labelLarge),
          SegmentedButton<MicSource>(
            segments: const [
              ButtonSegment(
                  value: MicSource.voiceRecognition, label: Text('voiceRecog')),
              ButtonSegment(
                  value: MicSource.voiceCommunication, label: Text('voiceComm')),
              ButtonSegment(
                  value: MicSource.unprocessed, label: Text('unprocessed')),
            ],
            selected: {s.source},
            onSelectionChanged: locked ? null : (v) => c.setSource(v.first),
          ),
          SwitchListTile(
            title: const Text('Noise suppression'),
            value: s.noiseSuppress,
            onChanged: locked ? null : c.setNoiseSuppress,
          ),
          SwitchListTile(
            title: const Text('Echo cancellation'),
            value: s.echoCancel,
            onChanged: locked ? null : c.setEchoCancel,
          ),
          const ListTile(
            title: Text('Automatic gain control'),
            trailing: Text('OFF (fixed)'),
          ),
          ListTile(
            title: Text(
                'End-of-turn silence: ${(s.silenceMs / 1000).toStringAsFixed(1)} s'),
            subtitle: Slider(
              min: minSilenceMs.toDouble(),
              max: maxSilenceMs.toDouble(),
              divisions: (maxSilenceMs - minSilenceMs) ~/ 500,
              value: s.silenceMs.toDouble(),
              label: '${(s.silenceMs / 1000).toStringAsFixed(1)} s',
              onChanged: locked ? null : (v) => c.setSilenceMs(v.round()),
            ),
          ),
          SwitchListTile(
            title: const Text('Vibrate when listening starts'),
            value: s.haptic,
            onChanged: locked ? null : c.setHaptic,
          ),
          if (s.test == MicTest.session)
            ListTile(
              title: const Text('Session length'),
              trailing: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 2, label: Text('2 min')),
                  ButtonSegment(value: 15, label: Text('15 min')),
                ],
                selected: {s.sessionMinutes},
                onSelectionChanged:
                    locked ? null : (v) => c.setSessionMinutes(v.first),
              ),
            ),
          if (s.test == MicTest.echoTail)
            ListTile(
              title: const Text('Wait after TTS before listening'),
              trailing: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('0 ms')),
                  ButtonSegment(value: 300, label: Text('300 ms')),
                ],
                selected: {s.ttsDelayMs},
                onSelectionChanged:
                    locked ? null : (v) => c.setTtsDelayMs(v.first),
              ),
            ),
          const Divider(),
          Center(child: ListeningIndicator(phase: s.micPhase)),
          if (s.test == MicTest.session && s.sessionTurn > 0)
            Center(child: Text('Question ${s.sessionTurn}')),
          const SizedBox(height: 12),
          _LiveMeter(state: s),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: locked ? null : c.startTake,
                  icon: const Icon(Icons.mic),
                  label: Text(s.test == MicTest.session ? 'Start session' : 'Start'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: locked && s.micPhase == MicPhase.listening ? c.done : null,
                  icon: const Icon(Icons.stop),
                  label: const Text('Done'),
                ),
              ),
            ],
          ),
          if (s.test == MicTest.session && locked)
            TextButton(onPressed: c.endSession, child: const Text('End session')),
          const SizedBox(height: 8),
          Text(s.status, style: theme.textTheme.bodySmall),
          if (s.permissionBlocked)
            TextButton(
                onPressed: c.openSettings,
                child: const Text('Open app settings')),
          const Divider(),
          Text('Event log', style: theme.textTheme.labelLarge),
          for (final line in s.log)
            Text(line,
                style:
                    theme.textTheme.bodySmall?.copyWith(fontFamily: 'monospace')),
          const Divider(),
          Row(
            children: [
              Expanded(
                  child: Text('Saved takes (${s.files.length})',
                      style: theme.textTheme.labelLarge)),
              TextButton(
                onPressed: locked || s.files.isEmpty
                    ? null
                    : () => _confirmDelete(context, c),
                child: const Text('Delete all'),
              ),
            ],
          ),
          const Text(
            'Copy to laptop: see docs/SPIKE-week1-mic.md → "Getting the files off the phone".',
          ),
          for (final f in s.files)
            Text(f,
                style:
                    theme.textTheme.bodySmall?.copyWith(fontFamily: 'monospace')),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, MicLabController c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all lab recordings?'),
        content: const Text('Removes every WAV and JSON in the Mic Lab folder.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) await c.deleteAllRecordings();
  }
}

class _LiveMeter extends StatelessWidget {
  const _LiveMeter({required this.state});
  final MicLabState state;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final label = switch (state.turnState) {
      TurnState.idle => 'Idle',
      TurnState.waitingForSpeech => 'Waiting for speech',
      TurnState.armed => 'Armed (silence ends the turn)',
      TurnState.ended => 'Ended',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: t.titleMedium),
        Text('Elapsed ${(state.elapsedMs / 1000).toStringAsFixed(1)} s   '
            'Level ${state.db.toStringAsFixed(1)} dBFS'),
        const SizedBox(height: 4),
        Text('Speech probability ${state.prob.toStringAsFixed(2)}'),
        LinearProgressIndicator(value: state.prob.clamp(0, 1)),
      ],
    );
  }
}
