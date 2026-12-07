import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/settings/app_settings.dart';
import '../../core/api/api_client.dart';
import '../../core/stt/device_stt.dart';
import '../interview/turn_detector.dart';
import '../onboarding/key_setup_screen.dart';
import '../onboarding/privacy_screen.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../history/history_screen.dart' show deleteInterviews;
import 'voice_catalog.dart';
import 'voice_picker_screen.dart';

/// Interviewer options (value, title, description). Big models: responses can be VERY slow.
const interviewerOptions = [
  ('thorough', 'Thorough (recommended)', 'Deeper follow-ups. Replies in about 0.7 s.'),
  ('fast', 'Fast', 'Replies in about 0.3 s; follow-ups can be a little less deep.'),
  ('deep', 'Deep: big model, thinks hard',
      '⚠️ Responses can be very slow (about 2–20 s). Groq gpt-oss-120b, high reasoning.'),
  ('deep_gemini', 'Deep Gemini: Gemini 3.8 Flash',
      "⚠️ Responses can be very, very slow (up to 30 s), and Google's free tier is often "
          'overloaded; then the Thorough interviewer answers instead.'),
];

/// Settings (PRD F7, week-2 subset): server URL, keys, silence, vibration, privacy.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _url = TextEditingController();
  String? _testMsg;
  bool _loaded = false;

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    final s = await ref.read(settingsProvider.future);
    await ref.read(settingsProvider.notifier).save(s.copyWith(backendUrl: _url.text.trim()));
    setState(() => _testMsg = 'Testing…');
    try {
      final api = await ref.read(apiClientProvider.future);
      final v = await api.health();
      setState(() => _testMsg = '✅ Connected (server $v)');
    } on ApiException catch (e) {
      setState(() => _testMsg = '❌ ${e.isNetwork ? 'Not reachable. Is the backend running? Same Wi-Fi? '
          'Windows Firewall allowing port 8000? VPN off for LAN?' : e.message}');
    }
  }

  Future<void> _deleteAllRecordings() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete all recordings?'),
        content: const Text('Every answer recording on this phone is deleted. Your reports, '
            'transcripts and scores stay. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    final n = await (await ref.read(recordingCleanerProvider.future)).deleteAll();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(n == 0 ? 'No recordings to delete.' : 'Deleted $n ${n == 1 ? 'recording' : 'recordings'}.')));
    }
  }

  /// "Delete all history" (owner 2026-11-30): every interview, report and recording.
  Future<void> _deleteAllHistory() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete all history?'),
        content: const Text('Every interview, report and recording on this phone is deleted. '
            'Your keys, settings and Learn progress stay. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete everything')),
        ],
      ),
    );
    if (ok != true) return;
    final ids = await (await ref.read(sessionRepositoryProvider.future)).allSessionIds();
    await deleteInterviews(ref, ids);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ids.isEmpty ? 'No history to delete.' : 'History deleted.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(settingsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (s) {
          if (!_loaded) {
            _url.text = s.backendUrl;
            _loaded = true;
          }
          final ctl = ref.read(settingsProvider.notifier);
          return ListView(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              const Eyebrow('Server'),
              const SizedBox(height: 8),
              TextField(
                controller: _url,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Backend URL',
                  hintText: 'http://192.168.1.7:8000 or your https tunnel URL',
                ),
              ),
              Row(children: [
                TextButton(onPressed: _testConnection, child: const Text('Save and test connection')),
                if (_testMsg != null) Expanded(child: Text(_testMsg!)),
              ]),
              const Text('On public Wi-Fi use the https tunnel URL: debug builds send keys unencrypted over plain http.'),
              const Divider(height: 32),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.key),
                title: const Text('API keys'),
                subtitle: const Text('Verify, change or delete your Groq and Gemini keys'),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const KeySetupScreen())),
              ),
              const SizedBox(height: 24),
              const Eyebrow('Interview'),
              const SizedBox(height: 8),
              SrCard(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const VoicePickerScreen())),
                child: ListTile(
                  leading: InterviewerAvatar(
                      (interviewerById(s.interviewer) ?? interviewers.first).name, size: 38),
                  title: const Text('Interviewer & voice'),
                  subtitle: Text('${(interviewerById(s.interviewer) ?? interviewers.first).name} · '
                      '${(s.usesGemini ? 'Natural Gemini voice' : s.usesIndianVoice ? 'Indian voice (free)' : 'Phone voice')}'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                ),
              ),
              const SizedBox(height: 16),
              Text('End-of-answer silence: ${(s.silenceMs / 1000).toStringAsFixed(1)} s'
                  '${s.silenceMs == defaultSilenceMs ? ' (recommended)' : ''}'),
              Slider(
                min: minSilenceMs.toDouble(),
                max: maxSilenceMs.toDouble(),
                divisions: (maxSilenceMs - minSilenceMs) ~/ 500,
                value: s.silenceMs.toDouble(),
                label: '${(s.silenceMs / 1000).toStringAsFixed(1)} s',
                onChanged: (v) => ctl.save(s.copyWith(silenceMs: v.round())),
              ),
              const Text('How long you can pause to think before your answer counts as finished. '
                  'You can always tap Done.'),
              const Divider(height: 32),
              const SizedBox(height: 8),
              const Eyebrow('Interviewer model'),
              const SizedBox(height: 8),
              for (final (value, title, desc) in interviewerOptions) ...[
                SelectTile(
                  icon: switch (value) {
                    'fast' => Icons.bolt_rounded,
                    'deep' => Icons.psychology_rounded,
                    'deep_gemini' => Icons.auto_awesome_rounded,
                    _ => Icons.verified_rounded,
                  },
                  title: title,
                  subtitle: desc,
                  selected: s.interviewerSpeed == value,
                  onTap: () => ctl.save(s.copyWith(interviewerSpeed: value)),
                ),
                const SizedBox(height: 10),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text("Vibrate when it's my turn"),
                value: s.haptic,
                onChanged: (v) => ctl.save(s.copyWith(haptic: v)),
              ),
              const SizedBox(height: 16),
              const _TranscriptionSection(),
              const SizedBox(height: 16),
              const Eyebrow('Recordings'),
              const SizedBox(height: 6),
              Text('Your answer recordings stay only on this phone. Reports and transcripts are '
                  'kept when recordings are deleted.', style: context.tt.bodySmall),
              const SizedBox(height: 10),
              Text('Delete recordings after', style: context.tt.titleSmall),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final d in AppSettings.autoDeleteOptions)
                  ChoiceChip(
                    label: Text(d == 0 ? 'Never' : '$d ${d == 1 ? 'day' : 'days'}'),
                    selected: s.autoDeleteDays == d,
                    onSelected: (_) => ctl.save(s.copyWith(autoDeleteDays: d)),
                  ),
              ]),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _deleteAllRecordings,
                icon: const Icon(Icons.delete_sweep_rounded),
                label: const Text('Delete all recordings now'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _deleteAllHistory,
                style: OutlinedButton.styleFrom(foregroundColor: context.sr.bad),
                icon: const Icon(Icons.delete_forever_rounded),
                label: const Text('Delete all history'),
              ),
              const Divider(height: 32),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacy'),
                onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const PrivacyScreen(readOnly: true))),
              ),
            ],
          );
        },
      ),
    );
  }
}


/// Transcription: Groq (default, most accurate) or Whisper tiny.en ON the phone (owner
/// 2026-12-03: private, no Groq key needed for it, but less accurate and uses the CPU).
/// Switching to the phone downloads the model once (with progress); it can be removed.
class _TranscriptionSection extends ConsumerStatefulWidget {
  const _TranscriptionSection();
  @override
  ConsumerState<_TranscriptionSection> createState() => _TranscriptionSectionState();
}

class _TranscriptionSectionState extends ConsumerState<_TranscriptionSection> {
  double? _progress; // non-null while downloading
  String? _error;
  late Future<bool> _downloaded = ref.read(deviceSttProvider).isDownloaded();

  Future<void> _usePhone(AppSettings s) async {
    final stt = ref.read(deviceSttProvider);
    if (!await stt.isDownloaded()) {
      setState(() {
        _progress = 0;
        _error = null;
      });
      try {
        await stt.download(onProgress: (f) {
          if (mounted) setState(() => _progress = f);
        });
      } catch (_) {
        if (mounted) {
          setState(() {
            _progress = null;
            _error = "Couldn't download the speech model. Check your internet and try again.";
          });
        }
        return;
      }
    }
    await ref.read(settingsProvider.notifier).save(s.copyWith(sttOnDevice: true));
    if (mounted) {
      setState(() {
        _progress = null;
        _downloaded = Future.value(true);
      });
    }
  }

  Future<void> _removeModel(AppSettings s) async {
    await ref.read(deviceSttProvider).deleteModel();
    await ref.read(settingsProvider.notifier).save(s.copyWith(sttOnDevice: false));
    if (mounted) setState(() => _downloaded = Future.value(false));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).value;
    if (s == null) return const SizedBox.shrink();
    final ctl = ref.read(settingsProvider.notifier);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Eyebrow('Transcription'),
      const SizedBox(height: 8),
      SelectTile(
        icon: Icons.cloud_rounded,
        title: 'Groq Whisper (recommended)',
        subtitle: "Most accurate, and keeps your 'um's for the filler score. Your answer audio is "
            'sent to Groq to be transcribed.',
        selected: !s.sttOnDevice,
        onTap: () { if (_progress == null) ctl.save(s.copyWith(sttOnDevice: false)); },
      ),
      const SizedBox(height: 10),
      SelectTile(
        icon: Icons.phone_android_rounded,
        title: 'On this phone (private)',
        subtitle: 'Whisper runs on your phone, so Groq never hears you. Less accurate: more '
            "mistakes and fewer 'um's counted. Uses battery and can warm the phone in long "
            'interviews. One-time download: ${DeviceStt.sizeLabel}.',
        selected: s.sttOnDevice,
        onTap: () { if (_progress == null) _usePhone(s); }, // ignored while downloading
      ),
      if (_progress != null) ...[
        const SizedBox(height: 10),
        LinearProgressIndicator(value: _progress == 0 ? null : _progress),
        const SizedBox(height: 4),
        Text('Downloading the speech model… ${((_progress ?? 0) * 100).round()}%',
            style: context.tt.bodySmall),
      ],
      if (_error != null) ...[
        const SizedBox(height: 8),
        Text(_error!, style: context.tt.bodySmall?.copyWith(color: context.cs.error)),
      ],
      FutureBuilder<bool>(
        future: _downloaded,
        builder: (context, snap) => snap.data == true && _progress == null
            ? Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _removeModel(s),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text('Remove the speech model (${DeviceStt.sizeLabel})'),
                ),
              )
            : const SizedBox.shrink(),
      ),
    ]);
  }
}
