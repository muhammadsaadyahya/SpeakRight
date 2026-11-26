import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../features/dev/mic_lab_screen.dart';

/// Placeholder home for week 1. Session setup / history arrive in weeks 2-4.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SpeakRight')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('AI interview coach. v1 in progress.',
                  textAlign: TextAlign.center),
              // Dev tools exist only in debug builds; release builds never show them.
              if (kDebugMode) ...[
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MicLabScreen()),
                  ),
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
