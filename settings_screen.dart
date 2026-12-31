import 'package:flutter/material.dart';
import 'package:nebula/core/app_config.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/screens/account_screen.dart';
import 'package:nebula/screens/app_settings_screen.dart';
import 'package:nebula/screens/appearance_screen.dart';
import 'package:nebula/screens/capabilities_screen.dart';
import 'package:nebula/screens/memory_screen.dart';
import 'package:nebula/screens/personalization_screen.dart';
import 'package:nebula/screens/privacy_screen.dart';
import 'package:nebula/screens/voice_screen.dart';
import 'package:nebula/services/auth_service.dart';
import 'package:nebula/widgets/settings_widgets.dart';

/// Page principale des paramètres, avec une sous-page par thème.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _signOut(BuildContext context) async {
    final nav = Navigator.of(context);
    await AuthService().signOut();
    nav.pop(); // AuthGate affiche l'écran de connexion.
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final email = AppConfig.hasSupabase ? AuthService().currentUser?.email : null;
    return SettingsPage(
      title: 'Paramètres',
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  email ?? 'Mode local',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: p.accent,
                  borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                ),
                child: Text(
                  'Bêta',
                  style: TextStyle(
                    color: p.onAccent,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SettingsGroup(children: [
          SettingsRow(
            icon: Icons.person_outline_rounded,
            title: 'Compte',
            onTap: () => _open(context, const AccountScreen()),
          ),
        ]),
        const SizedBox(height: 16),
        SettingsGroup(children: [
          SettingsRow(
            icon: Icons.palette_outlined,
            title: 'Apparence',
            onTap: () => _open(context, const AppearanceScreen()),
          ),
          SettingsRow(
            icon: Icons.tune_rounded,
            title: 'Votre Ulysse',
            onTap: () => _open(context, const PersonalizationScreen()),
          ),
          SettingsRow(
            icon: Icons.psychology_outlined,
            title: 'Mémoire',
            onTap: () => _open(context, const MemoryScreen()),
          ),
          SettingsRow(
            icon: Icons.auto_awesome_outlined,
            title: 'Capacités',
            onTap: () => _open(context, const CapabilitiesScreen()),
          ),
          SettingsRow(
            icon: Icons.shield_outlined,
            title: 'Confidentialité',
            onTap: () => _open(context, const PrivacyScreen()),
          ),
        ]),
        const SizedBox(height: 16),
        SettingsGroup(children: [
          SettingsRow(
            icon: Icons.smartphone_rounded,
            title: 'Application',
            onTap: () => _open(context, const AppSettingsScreen()),
          ),
          SettingsRow(
            icon: Icons.graphic_eq_rounded,
            title: 'Voix et dictée',
            onTap: () => _open(context, const VoiceScreen()),
          ),
        ]),
        if (email != null) ...[
          const SizedBox(height: 16),
          SettingsGroup(children: [
            SettingsRow(
              icon: Icons.logout_rounded,
              title: 'Se déconnecter',
              danger: true,
              onTap: () => _signOut(context),
            ),
          ]),
        ],
        const SizedBox(height: 28),
        Center(
          child: Text('Ulysse 1.11.0 · by belop',
              style: TextStyle(color: p.muted.withValues(alpha: 0.7))),
        ),
      ],
    );
  }
}
