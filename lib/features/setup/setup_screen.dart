import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/storage/document_store.dart';
import '../interview/interview_screen.dart';
import 'document_edit_screen.dart';

const roles = {
  'frontend': 'Frontend',
  'backend': 'Backend',
  'aiml': 'AI / ML',
  'hr': 'HR / Behavioural',
  'product': 'Product',
};
const levels = {'intern': 'Intern', 'junior': 'Junior', 'mid': 'Mid', 'senior': 'Senior'};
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

  Widget _docTile(UserDoc d, bool has) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(has ? Icons.check_circle : Icons.add_circle_outline,
            color: has ? Colors.green : null),
        title: Text(d.label),
        subtitle: Text(has ? 'Saved on this phone. Tap to view or change.' : 'Needed for this mode. Tap to paste.'),
        onTap: () => _edit(d),
      );

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    _role ??= settings?.lastRole ?? 'backend';
    _level ??= settings?.lastLevel ?? 'junior';
    _length ??= settings?.lastLengthMin ?? 15;
    _mode ??= settings?.lastMode ?? 'general';
    final t = Theme.of(context).textTheme;
    final mode = questionModes.firstWhere((m) => m.$1 == _mode);
    final needsCv = mode.$4, needsJd = mode.$5;
    final ready = (!needsCv || _hasCv) && (!needsJd || _hasJd);

    return Scaffold(
      appBar: AppBar(title: const Text('New interview')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Questions', style: t.titleMedium),
          for (final (value, title, desc, _, _) in questionModes)
            RadioListTile<String>(
              contentPadding: EdgeInsets.zero,
              value: value,
              groupValue: _mode,
              onChanged: (v) => setState(() => _mode = v),
              title: Text(title),
              subtitle: Text(desc),
            ),
          if (needsCv) _docTile(UserDoc.cv, _hasCv),
          if (needsJd) _docTile(UserDoc.jd, _hasJd),
          const SizedBox(height: 12),
          Text('Role', style: t.titleMedium),
          Wrap(
            spacing: 8,
            children: [
              for (final e in roles.entries)
                ChoiceChip(
                    label: Text(e.value),
                    selected: _role == e.key,
                    onSelected: (_) => setState(() => _role = e.key)),
            ],
          ),
          const SizedBox(height: 16),
          Text('Level', style: t.titleMedium),
          Wrap(
            spacing: 8,
            children: [
              for (final e in levels.entries)
                ChoiceChip(
                    label: Text(e.value),
                    selected: _level == e.key,
                    onSelected: (_) => setState(() => _level = e.key)),
            ],
          ),
          const SizedBox(height: 16),
          Text('Length', style: t.titleMedium),
          SegmentedButton<int>(
            segments: [for (final l in lengths) ButtonSegment(value: l, label: Text('$l min'))],
            selected: {_length!},
            onSelectionChanged: (v) => setState(() => _length = v.first),
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            icon: const Icon(Icons.mic),
            label: const Text('Start interview'),
            onPressed: ready
                ? () => Navigator.of(context).pushReplacement(MaterialPageRoute(
                      builder: (_) => InterviewScreen(
                          role: _role!, level: _level!, lengthMin: _length!, mode: _mode!),
                    ))
                : null,
          ),
          if (!ready)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Add your ${needsCv && !_hasCv ? 'CV' : 'job description'} first.',
                  textAlign: TextAlign.center),
            ),
          const SizedBox(height: 8),
          const Text('Keep the phone about 30 cm from your mouth. The screen stays on during the interview.',
              textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
