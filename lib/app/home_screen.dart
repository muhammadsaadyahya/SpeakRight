import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/storage/key_store.dart';
import '../features/dev/mic_lab_screen.dart';
import '../features/onboarding/key_setup_screen.dart';
import '../features/onboarding/privacy_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/setup/setup_screen.dart';
import 'providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  /// First run: privacy notice → keys → setup. Later: straight to setup.
  Future<void> _startFlow(BuildContext context, WidgetRef ref) async {
    final nav = Navigator.of(context);
    final settings = await ref.read(settingsProvider.future);
    final store = ref.read(keyStoreProvider);
    final haveKeys = await store.has(ProviderKey.stt) && await store.has(ProviderKey.llm);

    void toSetup() => nav.pushReplacement(MaterialPageRoute(builder: (_) => const SetupScreen()));
    void toKeys({bool replace = false}) {
      final route = MaterialPageRoute(builder: (_) => KeySetupScreen(onDone: toSetup));
      replace ? nav.pushReplacement(route) : nav.push(route);
    }

    if (!settings.privacyAccepted) {
      nav.push(MaterialPageRoute(
        builder: (_) => PrivacyScreen(onAccepted: () => haveKeys ? toSetup() : toKeys(replace: true)),
      ));
    } else if (!haveKeys) {
      toKeys();
    } else {
      nav.push(MaterialPageRoute(builder: (_) => const SetupScreen()));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SpeakRight'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings),
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Practise interviews out loud.',
                  style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              const Text('The AI interviewer asks, listens and follows up.', textAlign: TextAlign.center),
              const SizedBox(height: 32),
              FilledButton.icon(
                onPressed: () => _startFlow(context, ref),
                icon: const Icon(Icons.record_voice_over),
                label: const Text('Start interview'),
              ),
              // Dev tools exist only in debug builds; release builds never show them.
              if (kDebugMode) ...[
                const SizedBox(height: 24),
                TextButton.icon(
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const MicLabScreen())),
                  icon: const Icon(Icons.science),
                  label: const Text('Mic Lab (dev)'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
