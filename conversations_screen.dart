import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/conversation_model.dart';
import 'package:nebula/services/chat_repository.dart';
import 'package:nebula/widgets/pill_text_field.dart';

/// Toutes les conversations, avec recherche. Renvoie la conversation choisie.
class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  final _repo = ChatRepository();
  final _search = TextEditingController();
  List<Conversation> _all = [];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await _repo.listConversations();
      if (!mounted) return;
      setState(() => _all = list);
    } catch (_) {
      // Liste vide en cas d'erreur réseau.
    }
    if (mounted) setState(() => _loading = false);
  }

  String _date(DateTime d) {
    final now = DateTime.now();
    final days = DateTime(now.year, now.month, now.day)
        .difference(DateTime(d.year, d.month, d.day))
        .inDays;
    if (days == 0) return "Aujourd'hui";
    if (days == 1) return 'Hier';
    if (days < 7) return 'Il y a $days jours';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Future<void> _delete(Conversation c) async {
    final p = AppPalette.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('Supprimer ?'),
        content: Text('« ${c.title} » sera supprimée définitivement.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Supprimer', style: TextStyle(color: p.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.deleteConversation(c.id);
      if (mounted) setState(() => _all.removeWhere((x) => x.id == c.id));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final items = _all
        .where((c) => c.title.toLowerCase().contains(_query))
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Conversations')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: PillTextField(
              controller: _search,
              hint: 'Rechercher',
              icon: Icons.search_rounded,
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            _all.isEmpty
                                ? 'Aucune conversation enregistrée.'
                                : 'Aucun résultat.',
                            style: TextStyle(color: p.muted),
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                        itemCount: items.length,
                        itemBuilder: (context, i) {
                          final c = items[i];
                          return ListTile(
                            shape: const StadiumBorder(),
                            leading: Icon(Icons.chat_bubble_outline_rounded,
                                color: p.muted),
                            title: Text(c.title,
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Text(_date(c.updatedAt),
                                style: TextStyle(color: p.muted, fontSize: 13)),
                            trailing: IconButton(
                              icon: Icon(Icons.delete_outline_rounded, color: p.muted),
                              onPressed: () => _delete(c),
                            ),
                            onTap: () => Navigator.of(context).pop(c),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
