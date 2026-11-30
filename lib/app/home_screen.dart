import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/db/session_repository.dart';
import '../core/storage/key_store.dart';
import '../features/dev/mic_lab_screen.dart';
import '../features/history/history_screen.dart';
import '../features/learn/learn_screen.dart';
import '../features/onboarding/key_setup_screen.dart';
import '../features/onboarding/privacy_screen.dart';
import '../features/report/report_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/setup/setup_screen.dart';
import 'providers.dart';
import 'theme.dart';
import 'widgets.dart';

/// Material 3 shell: Home, History, Settings. The interview itself is full screen.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});
  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _cleanUpRecordings();
  }

  /// Auto-delete old recordings, at most once a day (PRD F7 AC4). Never blocks the UI and
  /// never fails the app: a missing file or a locked one is simply skipped next time.
  Future<void> _cleanUpRecordings() async {
    try {
      final s = await ref.read(settingsProvider.future);
      final cleaner = await ref.read(recordingCleanerProvider.future);
      await cleaner.runDaily(s.autoDeleteDays);
    } catch (_) {}
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: const [
        HomeScreen(),
        LearnScreen(),
        HistoryScreen(),
        SettingsScreen(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) {
          if (i == 0 || i == 2) ref.invalidate(historyProvider); // fresh scores after an interview
          setState(() => _tab = i);
        },
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Home'),
          NavigationDestination(
              icon: Icon(Icons.school_outlined), selectedIcon: Icon(Icons.school_rounded), label: 'Learn'),
          NavigationDestination(
              icon: Icon(Icons.history_rounded), selectedIcon: Icon(Icons.history_rounded),
              label: 'History'),
          NavigationDestination(
              icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings_rounded),
              label: 'Settings'),
        ],
      ),
    );
  }
}

/// First run: privacy notice → keys → setup. Later: straight to setup.
Future<void> startInterviewFlow(BuildContext context, WidgetRef ref) async {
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

String greeting(DateTime now) => now.hour < 12
    ? 'Good morning'
    : now.hour < 18
        ? 'Good afternoon'
        : 'Good evening';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider).value;
    final history = ref.watch(historyProvider).value ?? const <SessionSummary>[];
    final scored = history.where((h) => h.overall != null).toList();
    final last = scored.isEmpty ? null : scored.first;
    final prev = scored.length > 1 ? scored[1] : null;
    final role = roles[settings?.lastRole] ?? 'Backend';
    final level = levels[settings?.lastLevel] ?? 'Junior';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Text(greeting(DateTime.now()), style: context.tt.bodyMedium?.copyWith(color: context.sr.muted)),
          const SizedBox(height: 2),
          Text('Ready to practise?', style: context.tt.headlineMedium),
          const SizedBox(height: 18),

          // Start card with the hero illustration
          SrCard(
            padding: EdgeInsets.zero,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const AspectRatio(aspectRatio: 320 / 150, child: Illustration('home_hero')),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$role · $level · ${settings?.lastLengthMin ?? 15} min',
                      style: context.tt.titleMedium),
                  const SizedBox(height: 4),
                  Text('A spoken mock interview with honest follow-ups and a full report.',
                      style: context.tt.bodySmall),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => startInterviewFlow(context, ref),
                      icon: const Icon(Icons.mic_rounded),
                      label: const Text('Start interview'),
                    ),
                  ),
                ]),
              ),
            ]),
          ),

          if (last != null) ...[
            const SizedBox(height: 14),
            _LastInterviewCard(last: last, prev: prev),
          ],
          if (last?.focus != null) ...[
            const SizedBox(height: 14),
            SrCard(
              border: false,
              color: context.sr.surface2,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Eyebrow('Your focus', color: context.cs.primary),
                const SizedBox(height: 6),
                Text(last!.focus!, style: context.tt.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              ]),
            ),
          ],

          // Dev tools exist only in debug builds; release builds never show them.
          if (kDebugMode) ...[
            const SizedBox(height: 18),
            Center(
              child: TextButton.icon(
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const MicLabScreen())),
                icon: const Icon(Icons.science_outlined, size: 18),
                label: const Text('Mic Lab (dev)'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LastInterviewCard extends StatelessWidget {
  const _LastInterviewCard({required this.last, this.prev});
  final SessionSummary last;
  final SessionSummary? prev;

  @override
  Widget build(BuildContext context) {
    final c = context.sr.forScore(last.overall);
    final delta = prev == null ? null : last.overall! - prev!.overall!;
    return SrCard(
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => ReportScreen(sessionId: last.id))),
      child: Row(children: [
        Container(
          width: 56, height: 56,
          decoration: BoxDecoration(color: c.bg, borderRadius: BorderRadius.circular(16)),
          alignment: Alignment.center,
          child: Text('${last.overall}', style: context.tt.headlineSmall?.copyWith(color: c.fg)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Last interview', style: context.tt.titleSmall),
            const SizedBox(height: 2),
            Text('${relativeDay(last.createdAt)} · ${roles[last.role] ?? last.role} · '
                '${levels[last.level] ?? last.level}', style: context.tt.bodySmall),
          ]),
        ),
        if (delta != null && delta != 0)
          ScorePill(
            label: '${delta > 0 ? '▲' : '▼'} ${delta.abs()}',
            colors: delta > 0
                ? (fg: context.sr.good, bg: context.sr.goodSoft)
                : (fg: context.sr.bad, bg: context.sr.badSoft),
          ),
      ]),
    );
  }
}

String relativeDay(DateTime d, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final days = DateTime(n.year, n.month, n.day).difference(DateTime(d.year, d.month, d.day)).inDays;
  if (days == 0) return 'Today';
  if (days == 1) return 'Yesterday';
  if (days < 7) return '$days days ago';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]}';
}
