import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../settings/voice_catalog.dart';
import '../settings/voice_picker_screen.dart';
import '../../core/storage/document_store.dart';
import '../interview/interview_screen.dart';
import 'document_edit_screen.dart';

const roles = {
  'frontend': 'Frontend',
  'backend': 'Backend',
  'aiml': 'AI / ML',
  'hr': 'HR / Behavioural',
  'product': 'Product',
  'system_design': 'System design',
  'analytical': 'Analytical',
  'lld': 'Low-level design',
};
const levels = {'intern': 'Intern', 'junior': 'Junior', 'mid': 'Mid', 'senior': 'Senior'};

/// Icon + short subtitle per role tile.
const roleInfo = <String, (IconData, String)>{
  'frontend': (Icons.web_rounded, 'UI, JS, React'),
  'backend': (Icons.dns_rounded, 'APIs, databases'),
  'aiml': (Icons.psychology_rounded, 'Models, data'),
  'hr': (Icons.groups_rounded, 'STAR stories'),
  'product': (Icons.lightbulb_rounded, 'Product sense'),
  'system_design': (Icons.account_tree_rounded, 'Scale, trade-offs'),
  'analytical': (Icons.extension_rounded, 'Puzzles, logic'),
  'lld': (Icons.schema_rounded, 'Classes, patterns'),
};

/// Rough number of main questions per length (for the length tiles).
const lengthHint = {5: '≈4 questions', 15: '≈9 questions', 30: '≈18 questions'};

const modeIcons = {
  'general': Icons.quiz_rounded,
  'resume': Icons.description_rounded,
  'jd': Icons.work_rounded,
  'mix': Icons.record_voice_over_rounded,
};
const lengths = [5, 15, 30];

/// Question modes (owner request, week 2): (value, title, description, needs CV, needs JD).
const questionModes = [
  ('general', 'General', 'Questions from our bank for your role and level.', false, false),
  ('resume', 'Resume deep dive', 'Questions about your own projects, technologies and numbers.', true, false),
  ('jd', 'Job description', 'Tests the skills and responsibilities the job asks for.', false, true),
  ('mix', 'Real interview', 'Tell me about yourself → your CV → fundamentals → the job\'s skills → '
      'a behavioural question.', true, true),
];

/// PRD US-2.1: pick role, level, length and question mode. Last choices are preselected.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  String? _role, _level, _mode;
  int? _length;
  bool _hasCv = false, _hasJd = false;

  @override
  void initState() {
    super.initState();
    _refreshDocs();
  }

  Future<void> _refreshDocs() async {
    final store = ref.read(documentStoreProvider);
    final cv = await store.read(UserDoc.cv);
    final jd = await store.read(UserDoc.jd);
    if (mounted) {
      setState(() {
        _hasCv = cv != null;
        _hasJd = jd != null;
      });
    }
  }

  Future<void> _edit(UserDoc d) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DocumentEditScreen(doc: d)));
    await _refreshDocs();
  }

  Widget _docTile(UserDoc d, bool has) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: SrCard(
          border: false,
          color: has ? context.sr.goodSoft : context.sr.warnSoft,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          onTap: () => _edit(d),
          child: Row(children: [
            Icon(has ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
                color: has ? context.sr.good : context.sr.warn),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.label, style: context.tt.titleSmall),
                Text(has ? 'Saved on this phone. Tap to view or change.' : 'Needed for this mode. Tap to paste.',
                    style: context.tt.bodySmall),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: context.sr.muted),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    // A saved role this version doesn't have falls back to Backend.
    _role ??= roles.containsKey(settings?.lastRole) ? settings!.lastRole : 'backend';
    _level ??= settings?.lastLevel ?? 'junior';
    _length ??= settings?.lastLengthMin ?? 15;
    _mode ??= settings?.lastMode ?? 'general';
    final mode = questionModes.firstWhere((m) => m.$1 == _mode);
    final needsCv = mode.$4, needsJd = mode.$5;
    final ready = (!needsCv || _hasCv) && (!needsJd || _hasJd);

    final who = interviewerById(settings?.interviewer ?? '') ?? interviewers.first;
    Widget section(String title) => Padding(
          padding: const EdgeInsets.only(top: 22, bottom: 10),
          child: Eyebrow(title),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('New interview')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        children: [
          // ------------------------------------------------ interviewer
          SrCard(
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const VoicePickerScreen())),
            child: Row(children: [
              InterviewerAvatar(who.name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Your interviewer: ${who.name}', style: context.tt.titleSmall),
                  Text(who.traits, style: context.tt.bodySmall),
                  Text(settings?.usesGemini == true
                          ? 'Natural Gemini voice'
                          : settings?.usesIndianVoice == true ? 'Indian voice (free)' : 'Phone voice',
                      style: context.tt.labelSmall),
                ]),
              ),
              Text('Change', style: context.tt.labelLarge?.copyWith(color: context.cs.primary)),
            ]),
          ),

          // ------------------------------------------------ role
          section('Role'),
          LayoutBuilder(builder: (context, c) {
            final w = (c.maxWidth - 10) / 2;
            return Wrap(spacing: 10, runSpacing: 10, children: [
              for (final e in roles.entries)
                SizedBox(
                  width: w,
                  child: _RoleTile(
                    title: e.value,
                    icon: roleInfo[e.key]!.$1,
                    subtitle: roleInfo[e.key]!.$2,
                    selected: _role == e.key,
                    onTap: () => setState(() => _role = e.key),
                  ),
                ),
            ]);
          }),

          // ------------------------------------------------ level
          section('Level'),
          Row(children: [
            for (final (i, e) in levels.entries.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _CompactTile(
                  title: e.value,
                  selected: _level == e.key,
                  onTap: () => setState(() => _level = e.key),
                  bottom: _DifficultyBars(level: i + 1, selected: _level == e.key),
                ),
              ),
            ],
          ]),

          // ------------------------------------------------ length
          section('Length'),
          Row(children: [
            for (final (i, l) in lengths.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _CompactTile(
                  title: '$l min',
                  selected: _length == l,
                  onTap: () => setState(() => _length = l),
                  bottom: Text(lengthHint[l] ?? '', style: context.tt.bodySmall, textAlign: TextAlign.center),
                ),
              ),
            ],
          ]),

          // ------------------------------------------------ question mode
          section('Questions'),
          for (final (value, title, desc, cv, jd) in questionModes) ...[
            SelectTile(
              title: title,
              subtitle: desc,
              icon: modeIcons[value],
              tags: [if (cv) 'Needs CV', if (jd) 'Needs job description'],
              selected: _mode == value,
              onTap: () => setState(() => _mode = value),
            ),
            const SizedBox(height: 10),
          ],
          if (needsCv) _docTile(UserDoc.cv, _hasCv),
          if (needsJd) _docTile(UserDoc.jd, _hasJd),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.mic_none_rounded, size: 18, color: context.sr.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Keep the phone about 30 cm from your mouth. The screen stays on during '
                  'the interview.', style: context.tt.bodySmall),
            ),
          ]),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (!ready)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Add your ${needsCv && !_hasCv ? 'CV' : 'job description'} first.',
                    style: context.tt.bodySmall, textAlign: TextAlign.center),
              ),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.mic_rounded),
                label: Text('Start with ${who.name}'),
                onPressed: ready
                    ? () => Navigator.of(context).pushReplacement(MaterialPageRoute(
                          builder: (_) => InterviewScreen(
                              role: _role!, level: _level!, lengthMin: _length!, mode: _mode!),
                        ))
                    : null,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Two-column role tile: icon on top, name, short subtitle, check when selected.
class _RoleTile extends StatelessWidget {
  const _RoleTile({required this.title, required this.icon, required this.subtitle,
      required this.selected, required this.onTap});
  final String title, subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final sr = context.sr;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 112,
      decoration: BoxDecoration(
        color: selected ? sr.primarySoft : cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: selected ? cs.primary : sr.outline, width: selected ? 1.6 : 1),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 34, height: 34,
                  decoration: BoxDecoration(
                      color: selected ? cs.primary : sr.surface2, borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 19, color: selected ? cs.onPrimary : sr.muted),
                ),
                const Spacer(),
                if (selected) Icon(Icons.check_circle_rounded, color: cs.primary, size: 20),
              ]),
              const Spacer(),
              Text(title, style: context.tt.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(subtitle, style: context.tt.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Small centred tile for level and length.
class _CompactTile extends StatelessWidget {
  const _CompactTile({required this.title, required this.selected, required this.onTap, this.bottom});
  final String title;
  final bool selected;
  final VoidCallback onTap;
  final Widget? bottom;
  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final sr = context.sr;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: selected ? sr.primarySoft : cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: selected ? cs.primary : sr.outline, width: selected ? 1.6 : 1),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            child: Column(children: [
              Text(title, style: context.tt.titleSmall?.copyWith(color: selected ? cs.primary : null)),
              if (bottom != null) ...[const SizedBox(height: 6), bottom!],
            ]),
          ),
        ),
      ),
    );
  }
}

/// 1-4 rising bars showing how hard a level is.
class _DifficultyBars extends StatelessWidget {
  const _DifficultyBars({required this.level, required this.selected});
  final int level;
  final bool selected;
  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 1; i <= 4; i++)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              width: 5,
              height: 4.0 + 3 * i,
              decoration: BoxDecoration(
                color: i <= level
                    ? (selected ? context.cs.primary : context.sr.muted)
                    : context.sr.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      );
}
