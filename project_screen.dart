import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/conversation_model.dart';
import 'package:nebula/models/project_model.dart';
import 'package:nebula/services/chat_repository.dart';
import 'package:nebula/widgets/nebula_button.dart';
import 'package:nebula/widgets/pill_text_field.dart';
import 'package:nebula/widgets/settings_widgets.dart';

/// Détail d'un projet : nom, instructions, conversations.
class ProjectScreen extends StatefulWidget {
  const ProjectScreen({super.key, required this.project});

  final Project project;

  @override
  State<ProjectScreen> createState() => _ProjectScreenState();
}

class _ProjectScreenState extends State<ProjectScreen> {
  final _repo = ChatRepository();
  final _name = TextEditingController();
  final _instructions = TextEditingController();
  List<Conversation> _conversations = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _name.text = widget.project.name;
    _instructions.text = widget.project.instructions;
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _instructions.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await _repo.listConversationsOfProject(widget.project.id);
      if (!mounted) return;
      setState(() => _conversations = list);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Project get _current => Project(
        id: widget.project.id,
        name: _name.text.trim().isEmpty ? widget.project.name : _name.text.trim(),
        instructions: _instructions.text.trim(),
      );

  Future<bool> _save() async {
    try {
      final c = _current;
      await _repo.updateProject(c.id, c.name, c.instructions);
      return true;
    } catch (_) {
      _toast("Impossible d'enregistrer pour le moment.");
      return false;
    }
  }

  Future<void> _delete() async {
    final p = AppPalette.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('Supprimer ce projet ?'),
        content: const Text(
            'Les conversations du projet sont conservées, mais ne seront plus rattachées.'),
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
      await _repo.deleteProject(widget.project.id);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      _toast('Suppression impossible pour le moment.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.project.name, overflow: TextOverflow.ellipsis)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const SettingsLabel('Nom'),
          PillTextField(controller: _name, hint: 'Nom du projet'),
          const SettingsLabel('Instructions du projet'),
          PillTextField(
            controller: _instructions,
            hint: 'Ex. : tu m\'aides à écrire mon roman, ton sobre et précis.',
            minLines: 3,
            maxLines: 8,
          ),
          const SettingsNote(
              'Ulysse suit ces instructions dans toutes les conversations de ce projet.'),
          const SizedBox(height: 18),
          NebulaButton(
            label: 'Enregistrer',
            outlined: true,
            onPressed: () async {
              if (await _save()) _toast('Projet enregistré.');
            },
          ),
          const SizedBox(height: 10),
          NebulaButton(
            label: 'Nouvelle conversation dans ce projet',
            icon: Icons.add_rounded,
            onPressed: () async {
              if (await _save() && mounted) {
                Navigator.of(context)
                    .pop(ProjectResult(project: _current, newChat: true));
              }
            },
          ),
          const SettingsLabel('Conversations'),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_conversations.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text('Aucune conversation pour le moment.',
                  style: TextStyle(color: p.muted)),
            )
          else
            SettingsGroup(children: [
              for (final c in _conversations)
                SettingsRow(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: c.title,
                  onTap: () => Navigator.of(context)
                      .pop(ProjectResult(project: _current, conversation: c)),
                ),
            ]),
          const SizedBox(height: 24),
          SettingsGroup(children: [
            SettingsRow(
              icon: Icons.delete_outline_rounded,
              title: 'Supprimer le projet',
              danger: true,
              onTap: _delete,
            ),
          ]),
        ],
      ),
    );
  }
}
