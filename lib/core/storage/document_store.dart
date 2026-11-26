import 'dart:io';

import 'package:path/path.dart' as p;

/// The user's pasted CV and job description (owner decision, week 2): plain text
/// files in the app's PRIVATE documents folder, reused for every interview until
/// replaced or deleted. No database change. They're sent to the backend only at
/// the start of a Resume / JD / Real-interview session, and not stored there.
enum UserDoc {
  cv('cv.txt', 'CV'),
  jd('job_description.txt', 'Job description');

  const UserDoc(this.fileName, this.label);
  final String fileName;
  final String label;
}

class DocumentStore {
  DocumentStore(this._dir);

  /// Returns the app documents directory (a function so tests can use a temp dir).
  final Future<String> Function() _dir;

  Future<File> _file(UserDoc d) async => File(p.join(await _dir(), 'documents', d.fileName));

  Future<String?> read(UserDoc d) async {
    final f = await _file(d);
    if (!await f.exists()) return null;
    final text = (await f.readAsString()).trim();
    return text.isEmpty ? null : text;
  }

  Future<void> write(UserDoc d, String text) async {
    final f = await _file(d);
    await f.parent.create(recursive: true);
    await f.writeAsString(text.trim());
  }

  /// "Delete my CV" / "Delete job description".
  Future<void> delete(UserDoc d) async {
    final f = await _file(d);
    if (await f.exists()) await f.delete();
  }
}
