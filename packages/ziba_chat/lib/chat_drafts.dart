import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Per-account, per-conversation local draft. Serialized writes prevent an
/// earlier keystroke from overwriting a later save or successful-send removal.
class ChatDraftStore {
  ChatDraftStore(
    String scope,
    String user,
    String conversation, {
    String kind = 'text',
  }) : key = 'chat.draft.v1.$scope.$user.$conversation.$kind';
  final String key;
  Future<void> _queue = Future.value();
  Future<Map<String, dynamic>?> read() async {
    await _queue;
    final raw = (await SharedPreferences.getInstance()).getString(key);
    if (raw == null) return null;
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  Future<void> write(Map<String, dynamic>? value) {
    final encoded = value == null ? null : jsonEncode(value);
    final next = _queue.catchError((_) {}).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final ok = encoded == null
          ? await prefs.remove(key)
          : await prefs.setString(key, encoded);
      if (!ok) throw StateError('Could not save draft');
    });
    _queue = next;
    return next;
  }
}
