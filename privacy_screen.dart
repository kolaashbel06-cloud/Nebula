import 'package:flutter/material.dart';
import 'package:nebula/core/app_config.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/services/chat_repository.dart';
import 'package:nebula/services/settings_service.dart';
import 'package:nebula/widgets/settings_widgets.dart';

class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  bool _save = true;

  @override
  void initState() {
    super.initState();
    SettingsService.getSaveHistory().then((v) {
      if (mounted) setState(() => _save = v);
    });
  }

  Future<void> _deleteAll() async {
    final p = AppPalette.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('Tout supprimer ?'),
        content: const Text(
            'Toutes tes conversations enregistrées seront effacées définitivement.'),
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
    String message;
    try {
      await ChatRepository().deleteAllConversations();
      message = 'Conversations supprimées.';
    } catch (_) {
      message = 'Suppression impossible pour le moment.';
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SettingsPage(
      title: 'Confidentialité',
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Text(
            'Tes conversations sont enregistrées dans ton compte Ulysse, protégées '
            'par ta connexion : seul ton compte peut les lire. Pour générer une '
            'réponse, ton message est envoyé au fournisseur d\'IA que tu as choisi '
            '(OpenRouter par défaut), et à Tavily si la recherche web est activée. Ta mémoire (ce qu\'Ulysse a retenu de toi) accompagne tes messages.',
            style: TextStyle(color: p.text, fontSize: 15.5, height: 1.45),
          ),
        ),
        const SizedBox(height: 16),
        SettingsGroup(children: [
          SettingsToggleRow(
            title: 'Enregistrer les conversations',
            subtitle: AppConfig.hasSupabase
                ? "Désactivé, les nouveaux messages ne sont pas sauvegardés dans l'historique."
                : "Inactif en mode local : rien n'est sauvegardé en ligne.",
            value: _save,
            onChanged: (v) async {
              setState(() => _save = v);
              await SettingsService.setSaveHistory(v);
            },
          ),
        ]),
        if (AppConfig.hasSupabase) ...[
          const SizedBox(height: 16),
          SettingsGroup(children: [
            SettingsRow(
              icon: Icons.delete_outline_rounded,
              title: 'Supprimer toutes mes conversations',
              danger: true,
              onTap: _deleteAll,
            ),
          ]),
        ],
      ],
    );
  }
}
