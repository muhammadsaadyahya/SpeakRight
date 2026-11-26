import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/storage/document_store.dart';

/// Paste / edit / delete the CV or job description (owner decision: paste text, kept
/// on the phone and reused).
class DocumentEditScreen extends ConsumerStatefulWidget {
  const DocumentEditScreen({super.key, required this.doc});
  final UserDoc doc;

  @override
  ConsumerState<DocumentEditScreen> createState() => _DocumentEditScreenState();
}

class _DocumentEditScreenState extends ConsumerState<DocumentEditScreen> {
  final _text = TextEditingController();
  bool _loaded = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    ref.read(documentStoreProvider).read(widget.doc).then((t) {
      if (!mounted) return;
      setState(() {
        _text.text = t ?? '';
        _saved = t != null;
        _loaded = true;
      });
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await ref.read(documentStoreProvider).write(widget.doc, _text.text);
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete your ${widget.doc.label}?'),
        content: const Text('It is removed from this phone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(documentStoreProvider).delete(widget.doc);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isCv = widget.doc == UserDoc.cv;
    return Scaffold(
      appBar: AppBar(title: Text(isCv ? 'Your CV' : 'Job description')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(isCv
                      ? 'Paste the text of your CV (open your PDF, select all, copy). '
                          'The interviewer will ask about your projects, technologies and numbers.'
                      : 'Paste the job post (e.g. from LinkedIn). The interviewer will test the '
                          'skills and responsibilities it asks for.'),
                  const SizedBox(height: 8),
                  Text('Stays on this phone. Sent to Groq only at the start of an interview to pick topics; '
                      'not stored on the server.',
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 12),
                  Expanded(
                    child: TextField(
                      controller: _text,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      decoration: InputDecoration(
                        border: const OutlineInputBorder(),
                        hintText: isCv ? 'Paste your CV here…' : 'Paste the job description here…',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    if (_saved)
                      TextButton.icon(
                          onPressed: _delete,
                          icon: const Icon(Icons.delete_outline),
                          label: Text('Delete my ${isCv ? 'CV' : 'job description'}')),
                    const Spacer(),
                    FilledButton(
                      onPressed: _text.text.trim().split(RegExp(r'\s+')).length >= (isCv ? 30 : 15)
                          ? _save
                          : null,
                      child: const Text('Save'),
                    ),
                  ]),
                  Text(isCv ? 'At least about 30 words.' : 'At least about 15 words.',
                      style: Theme.of(context).textTheme.labelSmall, textAlign: TextAlign.end),
                ],
              ),
            ),
    );
  }
}
