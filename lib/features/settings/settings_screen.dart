import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/api/api_client.dart';
import '../interview/turn_detector.dart';
import '../onboarding/key_setup_screen.dart';
import '../onboarding/privacy_screen.dart';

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
            padding: const EdgeInsets.all(16),
            children: [
              Text('Server', style: Theme.of(context).textTheme.titleMedium),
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
              const Divider(height: 32),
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
              Text('Interviewer', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final (value, title, desc) in interviewerOptions)
                RadioListTile<String>(
                  contentPadding: EdgeInsets.zero,
                  value: value,
                  groupValue: s.interviewerSpeed,
                  onChanged: (v) => ctl.save(s.copyWith(interviewerSpeed: v)),
                  title: Text(title),
                  subtitle: Text(desc),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text("Vibrate when it's my turn"),
                value: s.haptic,
                onChanged: (v) => ctl.save(s.copyWith(haptic: v)),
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
