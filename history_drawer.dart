import 'package:flutter/material.dart';
import 'package:nebula/core/app_strings.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/conversation_model.dart';

/// Menu latéral : navigation, conversations récentes, profil et nouvelle conversation.
class HistoryDrawer extends StatefulWidget {
  const HistoryDrawer({
    super.key,
    required this.conversations,
    required this.currentId,
    required this.persistent,
    required this.initial,
    required this.onSelect,
    required this.onNew,
    required this.onDelete,
    required this.onRename,
    required this.onSettings,
    required this.onConversations,
    required this.onRetrospective,
    required this.onProjects,
    required this.onExport,
    required this.onGallery,
  });

  final List<Conversation> conversations;
  final String? currentId;
  final bool persistent;
  final String initial;
  final ValueChanged<Conversation> onSelect;
  final VoidCallback onNew;
  final ValueChanged<Conversation> onDelete;
  final ValueChanged<Conversation> onRename;
  final VoidCallback onSettings;
  final VoidCallback onConversations;
  final VoidCallback onRetrospective;
  final VoidCallback onProjects;
  final ValueChanged<Conversation> onExport;
  final VoidCallback onGallery;

  @override
  State<HistoryDrawer> createState() => _HistoryDrawerState();
}

class _HistoryDrawerState extends State<HistoryDrawer> {
  bool _alphabetical = false;

  void _close() => Navigator.of(context).pop();

  Widget _navRow(AppPalette p, IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: () {
        _close();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
        child: Row(
          children: [
            Icon(icon, size: 26, color: p.text),
            const SizedBox(width: 18),
            Text(label, style: const TextStyle(fontSize: 18)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final w = widget;
    final recents = List<Conversation>.of(w.conversations);
    if (_alphabetical) {
      recents.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    }
    return Drawer(
      backgroundColor: p.bg,
      surfaceTintColor: Colors.transparent,
      shape: Border(right: BorderSide(color: p.border)),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
              child: Text(
                'Ulysse',
                style: AppFonts.content(context,
                    size: 34, weight: FontWeight.w500, height: 1.1),
              ),
            ),
            _navRow(p, Icons.forum_outlined, 'Conversations', w.onConversations),
            _navRow(p, Icons.folder_outlined, 'Projets', w.onProjects),
            _navRow(p, Icons.photo_library_outlined, 'Mes images', w.onGallery),
            _navRow(p, Icons.insights_rounded, 'Rétrospective', w.onRetrospective),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Divider(color: p.border, height: 1),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Récents',
                        style: TextStyle(color: p.muted, fontSize: 17)),
                  ),
                  PopupMenuButton<bool>(
                    tooltip: 'Trier',
                    icon: Icon(Icons.filter_list_rounded, color: p.muted),
                    onSelected: (v) => setState(() => _alphabetical = v),
                    itemBuilder: (context) => [
                      CheckedPopupMenuItem(
                        value: false,
                        checked: !_alphabetical,
                        child: const Text('Plus récentes'),
                      ),
                      CheckedPopupMenuItem(
                        value: true,
                        checked: _alphabetical,
                        child: const Text('Ordre alphabétique'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: recents.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        w.persistent
                            ? 'Aucune conversation pour le moment.'
                            : AppStrings.localMode,
                        style: TextStyle(color: p.muted),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: recents.length,
                      itemBuilder: (context, i) {
                        final c = recents[i];
                        final selected = c.id == w.currentId;
                        return ListTile(
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                          selected: selected,
                          selectedTileColor: p.surfaceHigh,
                          selectedColor: p.text,
                          leading: Icon(Icons.chat_bubble_outline_rounded,
                              size: 20, color: p.muted),
                          title: Text(c.title,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: PopupMenuButton<String>(
                            icon: Icon(Icons.more_horiz_rounded, color: p.muted),
                            onSelected: (value) {
                              _close();
                              if (value == 'rename') w.onRename(c);
                              if (value == 'export') w.onExport(c);
                              if (value == 'delete') w.onDelete(c);
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(value: 'rename', child: Text('Renommer')),
                              PopupMenuItem(value: 'export', child: Text('Exporter')),
                              PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                            ],
                          ),
                          onTap: () {
                            _close();
                            w.onSelect(c);
                          },
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      _close();
                      w.onSettings();
                    },
                    child: Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.surfaceHigh,
                        border: Border.all(color: p.border),
                      ),
                      child: Text(
                        w.initial,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Material(
                      color: p.accent,
                      shape: const StadiumBorder(),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () {
                          _close();
                          w.onNew();
                        },
                        child: SizedBox(
                          height: 56,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_rounded, color: p.onAccent),
                              const SizedBox(width: 8),
                              Text(
                                AppStrings.newChat,
                                style: TextStyle(
                                  color: p.onAccent,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
