import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/project_model.dart';
import 'package:nebula/screens/project_screen.dart';
import 'package:nebula/services/chat_repository.dart';
import 'package:nebula/widgets/nebula_button.dart';
import 'package:nebula/widgets/pill_text_field.dart';
import 'package:nebula/widgets/settings_widgets.dart';

/// Liste des projets. Renvoie un [ProjectResult] quand on ouvre ou démarre une conversation.
class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  final _repo = ChatRepository();
  List<Project> _projects = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_repo.enabled) {
      setState(() {
        _loading = false;
        _error = 'Les projets ont besoin de ton compte pour être enregistrés.';
      });
      return;
    }
    try {
      final list = await _repo.listProjects();
      if (!mounted) return;
      setState(() {
        _projects = list;
        _loading = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            "Impossible de charger les projets. Vérifie que la mise à jour de la base de données (supabase_migration.sql) a bien été exécutée.";
      });
    }
  }

  Future<void> _open(Project p) async {
    final r = await Navigator.of(context).push<ProjectResult>(
      MaterialPageRoute<ProjectResult>(builder: (_) => ProjectScreen(project: p)),
    );
    if (!mounted) return;
    if (r != null) {
      Navigator.of(context).pop(r);
    } else {
      _load();
    }
  }

  Future<void> _create() async {
    final p = AppPalette.of(context);
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('Nouveau projet'),
        content: PillTextField(controller: ctrl, hint: 'Nom du projet', autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Créer'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      final project = await _repo.createProject(name, '');
      if (!mounted) return;
      await _open(project);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Création impossible pour le moment.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Projets')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Text(_error!,
                        textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    if (_projects.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 24, 8, 24),
                        child: Text(
                          "Un projet regroupe des conversations autour d'un même sujet, avec des instructions que Ulysse suit à chaque message.",
                          style: TextStyle(color: p.muted, height: 1.45),
                        ),
                      )
                    else
                      SettingsGroup(children: [
                        for (final pr in _projects)
                          SettingsRow(
                            icon: Icons.folder_outlined,
                            title: pr.name,
                            subtitle: pr.instructions.trim().isEmpty
                                ? 'Aucune instruction'
                                : pr.instructions.trim(),
                            trailing: Icon(Icons.chevron_right_rounded, color: p.muted),
                            onTap: () => _open(pr),
                          ),
                      ]),
                    const SizedBox(height: 20),
                    NebulaButton(
                      label: 'Nouveau projet',
                      icon: Icons.add_rounded,
                      onPressed: _create,
                    ),
                  ],
                ),
    );
  }
}
