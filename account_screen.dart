import 'package:flutter/material.dart';
import 'package:nebula/core/app_config.dart';
import 'package:nebula/services/auth_service.dart';
import 'package:nebula/widgets/settings_widgets.dart';

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  Future<void> _resetPassword(BuildContext context, String email) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await AuthService().resetPassword(email);
      messenger.showSnackBar(
        const SnackBar(content: Text("Un lien t'a été envoyé par e-mail.")),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text("Impossible d'envoyer l'e-mail pour le moment.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = AppConfig.hasSupabase ? AuthService().currentUser?.email : null;
    return SettingsPage(
      title: 'Compte',
      children: [
        SettingsGroup(children: [
          SettingsRow(
            icon: Icons.mail_outline_rounded,
            title: email ?? 'Mode local',
            subtitle: email != null
                ? 'Compte Ulysse'
                : 'Aucune sauvegarde en ligne : tes conversations restent sur ce téléphone, le temps de la session.',
          ),
        ]),
        if (email != null) ...[
          const SizedBox(height: 16),
          SettingsGroup(children: [
            SettingsRow(
              icon: Icons.lock_reset_rounded,
              title: 'Changer le mot de passe',
              subtitle: 'Un lien de réinitialisation est envoyé par e-mail.',
              onTap: () => _resetPassword(context, email),
            ),
          ]),
        ],
      ],
    );
  }
}
