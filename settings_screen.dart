import 'package:flutter/material.dart';
import 'package:nebula/core/app_config.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/services/auth_service.dart';
import 'package:nebula/services/settings_service.dart';
import 'package:nebula/widgets/nebula_background.dart';
import 'package:nebula/widgets/nebula_button.dart';
import 'package:nebula/widgets/pill_text_field.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _model = TextEditingController();

  @override
  void initState() {
    super.initState();
    SettingsService.getModel().then((saved) {
      if (!mounted) return;
      _model.text =
          (saved != null && saved.isNotEmpty) ? saved : AppConfig.geminiModel;
    });
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save() async {
    await SettingsService.setModel(_model.text);
    if (mounted) _toast('Modèle enregistré.');
  }

  Future<void> _reset() async {
    await SettingsService.setModel(null);
    if (!mounted) return;
    _model.text = AppConfig.geminiModel;
    _toast('Modèle par défaut rétabli.');
  }

  Future<void> _signOut() async {
    final nav = Navigator.of(context);
    await AuthService().signOut();
    nav.pop(); // AuthGate affiche l'écran de connexion.
  }

  @override
  Widget build(BuildContext context) {
    final email = AppConfig.hasSupabase ? AuthService().currentUser?.email : null;
    return NebulaBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Réglages')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _label('Compte'),
            _card(
              Text(email ?? 'Mode local : aucune sauvegarde en ligne.'),
            ),
            const SizedBox(height: 24),
            _label('Modèle Gemini'),
            PillTextField(
              controller: _model,
              hint: AppConfig.geminiModel,
              icon: Icons.auto_awesome_outlined,
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                "Par défaut, « ${AppConfig.geminiModel} » suit le dernier modèle Flash. "
                "Si un modèle n'est plus disponible, Nébula en cherche un autre toute seule.",
                style: TextStyle(color: NebulaColors.lilacA(0.65), fontSize: 13),
              ),
            ),
            const SizedBox(height: 16),
            NebulaButton(label: 'Enregistrer', onPressed: _save),
            const SizedBox(height: 10),
            NebulaButton(label: 'Réinitialiser', outlined: true, onPressed: _reset),
            if (email != null) ...[
              const SizedBox(height: 32),
              NebulaButton(
                label: 'Se déconnecter',
                icon: Icons.logout_rounded,
                outlined: true,
                onPressed: _signOut,
              ),
            ],
            const SizedBox(height: 32),
            Center(
              child: Text(
                'Nébula 1.0.0',
                style: TextStyle(color: NebulaColors.lilacA(0.5)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            color: NebulaColors.lilacA(0.7),
            fontSize: 12,
            letterSpacing: 1.4,
          ),
        ),
      );

  Widget _card(Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        decoration: BoxDecoration(
          color: NebulaColors.lilacA(0.10),
          borderRadius: BorderRadius.circular(AppTheme.pillRadius),
          border: Border.all(color: NebulaColors.lilacA(0.25)),
        ),
        child: child,
      );
}
