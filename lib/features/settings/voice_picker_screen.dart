import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/api/api_client.dart';
import '../../core/api/key_headers.dart';
import '../../core/api/voice_stream.dart';
import '../../core/settings/app_settings.dart';
import '../../providers/tts/pcm_voice_player.dart';
import '../../providers/tts/tts_provider.dart';
import 'voice_catalog.dart';

const previewLine =
    "Hi, I'm your interviewer today. Tell me about a project you're proud of, and what you'd do "
    'differently.';

const _regions = {
  'in': 'English (India)', 'us': 'English (US)', 'gb': 'English (UK)', 'au': 'English (Australia)',
  'ca': 'English (Canada)', 'ie': 'English (Ireland)', 'za': 'English (South Africa)',
  'ng': 'English (Nigeria)', 'nz': 'English (New Zealand)',
};

/// Readable label + traits for an Android voice name like "en-in-x-ene-network".
/// Network voices are Google's neural ones (more natural); local ones work offline.
({String region, String title, String detail, bool recommended}) describeVoice(TtsVoice v) {
  final loc = v.locale.replaceAll('_', '-').toLowerCase().split('-');
  final code = loc.length > 1 ? loc[1] : '';
  final region = _regions[code] ?? 'English (${v.locale})';
  final m = RegExp(r'-x-([a-z]{3})-(network|local)$').firstMatch(v.name.toLowerCase());
  if (m == null) return (region: region, title: v.name, detail: '', recommended: false);
  final network = m.group(2) == 'network';
  return (
    region: region,
    title: 'Voice ${m.group(1)!.toUpperCase()}',
    detail: network ? 'Natural · needs internet' : 'Basic · works offline',
    recommended: network && code == 'in',
  );
}

/// Interviewer + voice (PRD F7 AC2; owner design 2026-11-27). Two separate choices:
/// 1. Your interviewer: a named person whose traits change HOW questions are asked.
///    Works with any voice.
/// 2. Voice: the free phone voice; the free Indian voice made on our server (2026-12-03);
///    or (premium) the interviewer's own natural Gemini voice, which needs a Gemini key with
///    billing. Gemini falls back to the Indian voice, which falls back to the phone voice.
class VoicePickerScreen extends ConsumerStatefulWidget {
  const VoicePickerScreen({super.key});
  @override
  ConsumerState<VoicePickerScreen> createState() => _VoicePickerScreenState();
}

class _VoicePickerScreenState extends ConsumerState<VoicePickerScreen> {
  // kept for dispose (ref is gone then)
  late final TtsProvider _tts = ref.read(ttsProvider);
  late final VoicePlayer _player = ref.read(voicePlayerProvider);
  late final Future<List<TtsVoice>> _voices = _tts.voices();
  String? _playing;
  String? _previewError;

  Future<void> _previewPhone(TtsVoice? v, {String text = previewLine}) async {
    final s = await ref.read(settingsProvider.future);
    await _tts.stop();
    setState(() => _playing = v?.name ?? '');
    await _tts.speak(text, voice: v ?? s.voice, rate: s.ttsRate);
    if (mounted) setState(() => _playing = null);
  }

  /// Preview an interviewer in the voice they will actually use (Gemini, Indian or phone).
  Future<void> _previewInterviewer(Interviewer i, AppSettings s) async {
    final line = "Hi, I'm ${i.name}. Tell me about a project you're proud of, and what you'd do "
        'differently.';
    if (!s.usesServerVoice) return _previewPhone(null, text: line);
    final indian = s.usesIndianVoice;
    final voiceId = indian ? indianVoiceFor(i.gender) : i.voiceId;
    setState(() {
      _playing = i.id;
      _previewError = null;
    });
    try {
      final api = await ref.read(apiClientProvider.future);
      final headers =
          indian ? <String, String>{} : await ref.read(keyHeadersProvider).forCaps([Capability.tts]);
      final resp = await api.voicePreview(voice: voiceId, text: line, headers: headers);
      final voice = resp['_voice'] as VoiceStream?;
      final played = voice == null ? 0 : await _player.play(voice.pcm, sampleRate: voice.sampleRate);
      final err = voice == null ? null : await voice.error;
      if (played == 0 && mounted) {
        setState(() => _previewError = indian
            ? "Couldn't play the Indian voice. Check that the SpeakRight server is running."
            : err != null && err.contains('RATE_LIMITED')
            ? 'Gemini voice limit reached. Free keys get about 10 lines a day; enable billing '
                'on your Gemini key for interviews.'
            : "Couldn't play the Gemini voice. Check your Gemini key in Settings.");
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _previewError = e.message);
    }
    if (mounted) setState(() => _playing = null);
  }

  @override
  void dispose() {
    _tts.stop();
    _player.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(settingsProvider).value;
    if (s == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final ctl = ref.read(settingsProvider.notifier);
    final who = interviewerById(s.interviewer) ?? interviewers.first;
    return Scaffold(
      appBar: AppBar(title: const Text('Interviewer & voice')),
      body: FutureBuilder<List<TtsVoice>>(
        future: _voices,
        builder: (context, snap) {
          final voices = snap.data ?? const <TtsVoice>[];
          final groups = <String, List<TtsVoice>>{};
          for (final v in voices) {
            groups.putIfAbsent(describeVoice(v).region, () => []).add(v);
          }
          for (final g in groups.values) {
            g.sort((a, b) =>
                (describeVoice(b).recommended ? 1 : 0) - (describeVoice(a).recommended ? 1 : 0));
          }
          int rank(String r) {
            final i = _regions.values.toList().indexOf(r);
            return i < 0 ? 99 : i; // India first, then US, UK…
          }

          final order = groups.keys.toList()..sort((a, b) => rank(a).compareTo(rank(b)));
          return ListView(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              // ------------------------------------------------ 1. interviewer
              Text('Your interviewer', style: context.tt.titleLarge),
              const SizedBox(height: 4),
              Text('Their personality changes how questions are asked. Works with any voice.',
                  style: context.tt.bodySmall),
              const SizedBox(height: 12),
              for (final i in interviewers) ...[
                SelectTile(
                  leading: InterviewerAvatar(i.name),
                  title: '${i.name} · ${i.traits}',
                  subtitle: i.howTheyAsk,
                  tags: [
                    '${i.gender}, ${i.age}',
                    if (i.recommended) 'Recommended',
                  ],
                  selected: s.interviewer == i.id,
                  onTap: () => ctl.save(s.copyWith(
                    interviewer: i.id,
                    // the server voice follows the interviewer (their Gemini voice, or the
                    // Indian voice of their gender)
                    serverVoice: s.usesGemini
                        ? i.voiceId
                        : s.usesIndianVoice ? indianVoiceFor(i.gender) : '',
                  )),
                ),
                const SizedBox(height: 10),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _previewInterviewer(who, s),
                  icon: Icon(_playing == who.id || _playing == ''
                      ? Icons.graphic_eq_rounded
                      : Icons.play_circle_fill_rounded),
                  label: Text('Hear ${who.name}'),
                ),
              ),

              // ------------------------------------------------ 2. voice
              const SizedBox(height: 12),
              Text('Voice', style: context.tt.titleLarge),
              const SizedBox(height: 12),
              SelectTile(
                icon: Icons.phone_android_rounded,
                title: 'Phone voice · free',
                subtitle: 'Instant and private: speech is made on your phone. Pick it below.',
                selected: !s.usesServerVoice,
                onTap: () => ctl.save(s.copyWith(serverVoice: '')),
              ),
              const SizedBox(height: 10),
              SelectTile(
                icon: Icons.record_voice_over_rounded,
                title: 'Indian voice · free',
                subtitle: 'An Indian English ${who.gender.toLowerCase()} voice made on the SpeakRight '
                    'server. No key or limit. Clearer than the phone voice, less expressive than Gemini.',
                selected: s.usesIndianVoice,
                onTap: () => ctl.save(s.copyWith(serverVoice: indianVoiceFor(who.gender))),
              ),
              const SizedBox(height: 10),
              SelectTile(
                leading: Container(
                  width: 38, height: 38,
                  decoration: BoxDecoration(gradient: SrColors.ai, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.auto_awesome_rounded, size: 20, color: Colors.white),
                ),
                title: "Natural Gemini voice · ${who.name}'s own voice",
                subtitle: 'Indian English with real intonation. Requires a Gemini key with billing '
                    '(about 2–3 cents per interview); free keys get about 10 lines a day. '
                    'Falls back to the free Indian voice.',
                tags: const ['Premium'],
                selected: s.usesGemini,
                onTap: () => ctl.save(s.copyWith(serverVoice: who.voiceId)),
              ),
              if (_previewError != null) ...[
                const SizedBox(height: 10),
                SrCard(border: false, color: context.sr.warnSoft,
                    padding: const EdgeInsets.all(12), child: Text(_previewError!)),
              ],

              // ------------------------------------------------ phone voice list
              const SizedBox(height: 22),
              Text('Phone voices', style: context.tt.titleMedium),
              const SizedBox(height: 4),
              Text(s.usesServerVoice
                  ? 'Used when the server voice is unavailable.'
                  : 'Pick the one you like best.', style: context.tt.bodySmall),
              const SizedBox(height: 12),
              SrCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text('Speed', style: context.tt.titleSmall),
                    const Spacer(),
                    ScorePill(label: '${s.ttsRate.toStringAsFixed(2)}×',
                        colors: (fg: context.cs.primary, bg: context.sr.primarySoft)),
                  ]),
                  Slider(
                    min: 0.8, max: 1.2, divisions: 8, value: s.ttsRate.clamp(0.8, 1.2),
                    label: '${s.ttsRate.toStringAsFixed(2)}×',
                    onChanged: (v) => ctl.save(s.copyWith(ttsRate: double.parse(v.toStringAsFixed(2)))),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              _VoiceTile(
                title: "Phone's default voice",
                detail: 'Whatever your phone uses for text-to-speech',
                selected: s.ttsVoice.isEmpty,
                playing: _playing == '',
                onSelect: () => ctl.save(s.copyWith(ttsVoice: '', ttsVoiceLocale: '')),
                onPreview: () => _previewPhone(null),
              ),
              if (snap.connectionState != ConnectionState.done)
                const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
              for (final region in order) ...[
                const SizedBox(height: 16),
                Eyebrow(region),
                const SizedBox(height: 8),
                for (final v in groups[region]!)
                  _VoiceTile(
                    title: describeVoice(v).title,
                    detail: describeVoice(v).detail,
                    recommended: describeVoice(v).recommended,
                    selected: s.ttsVoice == v.name,
                    playing: _playing == v.name,
                    onSelect: () => ctl.save(s.copyWith(ttsVoice: v.name, ttsVoiceLocale: v.locale)),
                    onPreview: () => _previewPhone(v),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _VoiceTile extends StatelessWidget {
  const _VoiceTile({required this.title, required this.detail, required this.selected,
      required this.playing, required this.onSelect, required this.onPreview,
      this.recommended = false});
  final String title, detail;
  final bool selected, playing, recommended;
  final VoidCallback onSelect, onPreview;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SelectTile(
          dense: true,
          leading: IconButton(
            tooltip: 'Preview',
            visualDensity: VisualDensity.compact,
            onPressed: onPreview,
            icon: Icon(playing ? Icons.graphic_eq_rounded : Icons.play_circle_fill_rounded,
                color: context.cs.primary, size: 30),
          ),
          title: title,
          subtitle: detail.isEmpty ? null : detail,
          tags: [if (recommended) 'Recommended'],
          selected: selected,
          onTap: onSelect,
        ),
      );
}
