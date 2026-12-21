import 'package:flutter/material.dart';
import 'package:nebula/core/app_strings.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/conversation_model.dart';
import 'package:nebula/widgets/nebula_button.dart';

/// Menu latéral : nouvelle conversation, historique et réglages.
class HistoryDrawer extends StatelessWidget {
  const HistoryDrawer({
    super.key,
    required this.conversations,
    required this.currentId,
    required this.persistent,
    required this.onSelect,
    required this.onNew,
    required this.onDelete,
    required this.onRename,
    required this.onSettings,
  });

  final List<Conversation> conversations;
  final String? currentId;
  final bool persistent;
  final ValueChanged<Conversation> onSelect;
  final VoidCallback onNew;
  final ValueChanged<Conversation> onDelete;
  final ValueChanged<Conversation> onRename;
  final VoidCallback onSettings;

  void _close(BuildContext context) => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Drawer(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(32)),
      ),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset('assets/icon/icon.png',
                        width: 40, height: 40),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Nébula',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: NebulaButton(
                label: AppStrings.newChat,
                icon: Icons.add_rounded,
                onPressed: () {
                  _close(context);
                  onNew();
                },
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: conversations.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        persistent
                            ? 'Aucune conversation pour le moment.'
                            : AppStrings.localMode,
                        style: TextStyle(color: p.muted),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: conversations.length,
                      itemBuilder: (context, i) {
                        final c = conversations[i];
                        return ListTile(
                          shape: const StadiumBorder(),
                          selected: c.id == currentId,
                          selectedTileColor: p.surfaceHigh,
                          selectedColor: p.text,
                          title: Text(c.title,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          trailing: PopupMenuButton<String>(
                            icon: Icon(Icons.more_horiz_rounded, color: p.muted),
                            onSelected: (value) {
                              _close(context);
                              if (value == 'rename') onRename(c);
                              if (value == 'delete') onDelete(c);
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(value: 'rename', child: Text('Renommer')),
                              PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                            ],
                          ),
                          onTap: () {
                            _close(context);
                            onSelect(c);
                          },
                        );
                      },
                    ),
            ),
            Divider(height: 1, color: p.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: ListTile(
                shape: const StadiumBorder(),
                leading: const Icon(Icons.settings_outlined),
                title: const Text(AppStrings.settings),
                onTap: () {
                  _close(context);
                  onSettings();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
