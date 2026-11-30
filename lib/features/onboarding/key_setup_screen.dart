import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../core/api/api_client.dart';
import '../../core/api/key_headers.dart';
import '../../core/storage/key_store.dart';

/// PRD US-1.2 / 1.3 / 1.4: short guide, paste keys, verify, save, delete.
/// v1 needs BOTH keys: Groq (transcription + live interviewer) and Gemini
/// (report + backup interviewer).
class KeySetupScreen extends ConsumerStatefulWidget {
  const KeySetupScreen({super.key, this.onDone});
  final VoidCallback? onDone;

  @override
  ConsumerState<KeySetupScreen> createState() => _KeySetupScreenState();
}

class _KeySetupScreenState extends ConsumerState<KeySetupScreen> {
  final _groq = TextEditingController();
  final _gemini = TextEditingController();
  bool _showGroq = false, _showGemini = false, _busy = false;
  bool _haveGroq = false, _haveGemini = false;
  String? _groqMsg, _geminiMsg, _generalMsg;
  bool? _groqOk, _geminiOk;

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    final store = ref.read(keyStoreProvider);
    final g = await store.has(ProviderKey.stt);
    final m = await store.has(ProviderKey.llm);
    if (mounted) {
      setState(() {
        _haveGroq = g;
        _haveGemini = m;
      });
    }
  }

  @override
  void dispose() {
    _groq.dispose();
    _gemini.dispose();
    super.dispose();
  }

  Future<void> _verifyAndSave() async {
    final store = ref.read(keyStoreProvider);
    // Use typed keys, or the saved ones if the field is left empty.
    final groq = _groq.text.trim().isNotEmpty ? _groq.text.trim() : await store.read(ProviderKey.stt);
    final gemini =
        _gemini.text.trim().isNotEmpty ? _gemini.text.trim() : await store.read(ProviderKey.llm);
    if ((groq ?? '').isEmpty || (gemini ?? '').isEmpty) {
      setState(() => _generalMsg = 'Both keys are needed: Groq and Gemini.');
      return;
    }
    setState(() {
      _busy = true;
      _generalMsg = _groqMsg = _geminiMsg = null;
      _groqOk = _geminiOk = null;
    });
    try {
      final api = await ref.read(apiClientProvider.future);
      final res = await api.verifyKeys(KeyHeaders.fromRaw(groq: groq, gemini: gemini))
          .timeout(const Duration(seconds: 10));
      final g = res['stt'], m = res['report_llm'];
      _groqOk = g?.ok;
      _geminiOk = m?.ok;
      _groqMsg = g == null ? null : (g.ok ? 'Groq key works' : g.message);
      _geminiMsg = m == null ? null : (m.ok ? 'Gemini key works' : m.message);
      if (g?.ok == true) await store.write(ProviderKey.stt, groq!);
      if (m?.ok == true) await store.write(ProviderKey.llm, gemini!);
      if (g?.ok == true && m?.ok == true) {
        _groq.clear();
        _gemini.clear();
        await _loadStatus();
        widget.onDone?.call();
      }
    } on ApiException catch (e) {
      _generalMsg = e.isNetwork
          ? 'Can\'t reach the SpeakRight server. Check the server URL in Settings and that the '
              'laptop and phone are on the same Wi-Fi.'
          : e.message;
    } catch (_) {
      _generalMsg = 'Verification took too long. Is the server running?';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(ProviderKey k, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Delete your $name key?'),
        content: const Text('It is removed from this phone. You will need to add it again to practise.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(keyStoreProvider).delete(k);
      await _loadStatus();
    }
  }

  Widget _statusRow(String name, bool saved, bool? ok) {
    final (icon, text) = !saved
        ? ('⚪', 'Not set')
        : ok == true
            ? ('✅', 'Saved · works')
            : ok == false
                ? ('❌', 'Saved · rejected, add a new key')
                : ('🔑', 'Saved · tap Re-check to test it');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        SizedBox(width: 70, child: Text(name, style: const TextStyle(fontWeight: FontWeight.w600))),
        Text('$icon  $text'),
      ]),
    );
  }

  Widget _keyField({
    required String label,
    required TextEditingController c,
    required bool show,
    required VoidCallback toggle,
    required bool saved,
    required bool? ok,
    required String? msg,
    required VoidCallback onDelete,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: c,
          onChanged: (_) => setState(() {}),
          obscureText: !show,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: label,
            helperText: saved ? 'Saved on this phone. Leave empty to keep it.' : null,
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
                icon: Icon(show ? Icons.visibility_off : Icons.visibility), onPressed: toggle),
          ),
        ),
        if (msg != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('${ok == true ? '✅' : '❌'} $msg'),
          ),
        if (saved)
          TextButton.icon(
              onPressed: onDelete, icon: const Icon(Icons.delete_outline), label: const Text('Delete my key')),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Your API keys')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('SpeakRight is free: you use your own free API keys.', style: t.titleMedium),
          const SizedBox(height: 12),
          // PRD US-1.4: each key's status at a glance (never the key itself)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Status', style: t.titleSmall),
                const SizedBox(height: 6),
                _statusRow('Groq', _haveGroq, _groqOk),
                _statusRow('Gemini', _haveGemini, _geminiOk),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          const _GuideStep('1', 'Groq (transcription + interviewer):', 'https://console.groq.com/keys',
              'Sign in → Create API Key → copy it (starts with gsk_).'),
          const _GuideStep('2', 'Google Gemini (report + backup interviewer):',
              'https://aistudio.google.com/apikey', 'Sign in → Create API key → copy it.'),
          const _GuideStep('3', 'Tip:', null,
              'Make separate keys just for SpeakRight, with a spending cap if offered.'),
          const SizedBox(height: 16),
          _keyField(
              label: 'Groq API key',
              c: _groq,
              show: _showGroq,
              toggle: () => setState(() => _showGroq = !_showGroq),
              saved: _haveGroq,
              ok: _groqOk,
              msg: _groqMsg,
              onDelete: () => _delete(ProviderKey.stt, 'Groq')),
          const SizedBox(height: 16),
          _keyField(
              label: 'Gemini API key',
              c: _gemini,
              show: _showGemini,
              toggle: () => setState(() => _showGemini = !_showGemini),
              saved: _haveGemini,
              ok: _geminiOk,
              msg: _geminiMsg,
              onDelete: () => _delete(ProviderKey.llm, 'Gemini')),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : _verifyAndSave,
            child: _busy
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_haveGroq && _haveGemini && _groq.text.isEmpty && _gemini.text.isEmpty
                    ? 'Re-check my keys'
                    : 'Verify and save'),
          ),
          if (_generalMsg != null)
            Padding(padding: const EdgeInsets.only(top: 12), child: Text('❌ $_generalMsg')),
        ],
      ),
    );
  }
}

class _GuideStep extends StatelessWidget {
  const _GuideStep(this.n, this.title, this.url, this.how);
  final String n;
  final String title;
  final String? url;
  final String how;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(radius: 12, child: Text(n, style: const TextStyle(fontSize: 12))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (url != null)
                  Row(children: [
                    Expanded(child: SelectableText(url!)),
                    IconButton(
                      tooltip: 'Copy link',
                      icon: const Icon(Icons.copy, size: 18),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: url!));
                        ScaffoldMessenger.of(context)
                            .showSnackBar(const SnackBar(content: Text('Link copied')));
                      },
                    ),
                  ]),
                Text(how),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
