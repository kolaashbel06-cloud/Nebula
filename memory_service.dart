import 'package:nebula/core/app_config.dart';
import 'package:nebula/services/settings_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MemoryItem {
  const MemoryItem({required this.id, required this.content});

  final String id;
  final String content;
}

/// Balises <memoire>…</memoire> que le modèle ajoute en fin de réponse.
class MemoryTags {
  static final RegExp _complete =
      RegExp(r'<memoire>(.*?)</memoire>', dotAll: true, caseSensitive: false);
  static const String _open = '<memoire';

  static final RegExp _explicit = RegExp(
    r"^\s*(?:souviens[- ]toi|rappelle[- ]toi|retiens|n'oublie pas)\s*(?:que|qu')?\s*(.+)$",
    caseSensitive: false,
    dotAll: true,
  );

  /// Texte à afficher : sans balises, même pendant le streaming.
  static String clean(String s) {
    var t = s.replaceAll(_complete, '');
    final i = t.toLowerCase().indexOf(_open);
    if (i >= 0) t = t.substring(0, i);
    for (var k = _open.length; k >= 1; k--) {
      if (t.toLowerCase().endsWith(_open.substring(0, k))) {
        t = t.substring(0, t.length - k);
        break;
      }
    }
    return t.trimRight();
  }

  static List<String> extract(String s) => _complete
      .allMatches(s)
      .map((m) => (m.group(1) ?? '').trim())
      .where((x) => x.isNotEmpty)
      .toList();

  /// « Souviens-toi que… » : renvoie ce qu'il faut retenir, ou null.
  static String? explicitRequest(String text) {
    final g = _explicit.firstMatch(text.trim())?.group(1)?.trim();
    return (g == null || g.length < 3) ? null : g;
  }
}

/// Mémoire à long terme : ce qu'Ulysse sait de toi, d'une conversation à l'autre.
/// Stockée dans Supabase (liée à ton compte), ou sur le téléphone en mode local.
class MemoryService {
  static const int maxItems = 150;
  static const int maxChars = 3000;

  SupabaseClient get _db => Supabase.instance.client;

  bool get _remote =>
      AppConfig.hasSupabase && Supabase.instance.client.auth.currentUser != null;

  String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
      .trim();

  Future<List<MemoryItem>> list() async {
    if (_remote) {
      final rows = await _db
          .from('memories')
          .select('id, content')
          .order('created_at', ascending: true);
      return rows
          .map<MemoryItem>((r) =>
              MemoryItem(id: r['id'].toString(), content: r['content'].toString()))
          .toList();
    }
    final local = await SettingsService.getLocalMemories();
    return [for (final c in local) MemoryItem(id: c, content: c)];
  }

  /// Ajoute des souvenirs sans doublons. Renvoie le nombre ajouté.
  Future<int> addAll(List<String> facts) async {
    final existing = (await list()).map((e) => _norm(e.content)).toList();
    var count = existing.length;
    var added = 0;
    for (final raw in facts) {
      var f = raw.trim();
      if (f.length < 3) continue;
      if (f.length > 300) f = f.substring(0, 300);
      final n = _norm(f);
      if (n.isEmpty || existing.any((e) => e == n || e.contains(n))) continue;
      if (count >= maxItems) break;
      if (_remote) {
        await _db.from('memories').insert({'content': f});
      } else {
        final local = await SettingsService.getLocalMemories();
        local.add(f);
        await SettingsService.setLocalMemories(local);
      }
      existing.add(n);
      count++;
      added++;
    }
    return added;
  }

  Future<void> delete(MemoryItem item) async {
    if (_remote) {
      await _db.from('memories').delete().eq('id', item.id);
    } else {
      final local = await SettingsService.getLocalMemories();
      local.remove(item.content);
      await SettingsService.setLocalMemories(local);
    }
  }

  Future<void> clear() async {
    if (_remote) {
      await _db.from('memories').delete().eq('user_id', _db.auth.currentUser!.id);
    } else {
      await SettingsService.setLocalMemories([]);
    }
  }

  /// Texte injecté dans le prompt (les souvenirs les plus récents d'abord retenus).
  Future<String> promptBlock() async {
    final items = await list();
    final lines = <String>[];
    var total = 0;
    for (final it in items.reversed) {
      final line = '- ${it.content}';
      if (total + line.length > maxChars) break;
      lines.add(line);
      total += line.length + 1;
    }
    return lines.reversed.join('\n');
  }
}
