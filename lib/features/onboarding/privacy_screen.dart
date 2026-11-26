import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';

/// PRD US-1.1: say plainly what happens to the user's voice BEFORE recording anything.
const privacyPoints = [
  'Your answers are sent to the SpeakRight server, which passes the audio to Groq '
      '(transcription and the live interviewer) and the text to Google Gemini (feedback and '
      'backup interviewer). They process it under their own privacy policies.',
  'The server keeps no audio and never stores your API keys. Keys stay encrypted on this phone.',
  'Recordings and reports are saved only on this phone. Recordings are deleted automatically '
      'after 7 days (you can change this).',
  'If you paste a CV or job description, it stays on this phone. It is sent to Groq only at the '
      'start of a Resume, Job-description or Real-interview session to choose topics, and is not '
      'stored on the server. You can delete it any time.',
  'Tip: create separate API keys just for SpeakRight, with a spending cap if your provider offers one.',
];

const providerPolicies = [
  ('Groq privacy policy', 'https://groq.com/privacy-policy/'),
  ('Google privacy policy', 'https://policies.google.com/privacy'),
];

class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key, this.onAccepted, this.readOnly = false});

  final VoidCallback? onAccepted;
  final bool readOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Your voice and your data')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          for (final point in privacyPoints)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                      padding: EdgeInsets.only(top: 2, right: 10),
                      child: Icon(Icons.check_circle_outline, size: 20)),
                  Expanded(child: Text(point, style: t.bodyLarge)),
                ],
              ),
            ),
          const SizedBox(height: 8),
          for (final (label, url) in providerPolicies) SelectableText('$label: $url'),
          const SizedBox(height: 24),
          if (!readOnly)
            FilledButton(
              onPressed: () async {
                final s = await ref.read(settingsProvider.future);
                await ref.read(settingsProvider.notifier).save(s.copyWith(privacyAccepted: true));
                onAccepted?.call();
              },
              child: const Text('I understand'),
            ),
        ],
      ),
    );
  }
}
