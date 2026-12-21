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
  final _key = TextEditingController();
  final _url = TextEditingController();
  final _model = TextEditingController();
  final _vision = TextEditingController();
  bool _hideKey = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _key.text = (await SettingsService.getApiKey()) ?? AppConfig.llmApiKey;
    _url.text = (await SettingsService.getBaseUrl()) ?? AppConfig.llmBaseUrl;
    _model.text = (await SettingsService.getModel()) ?? AppConfig.llmModel;
    _vision.text =
        (await SettingsService.getVisionModel()) ?? AppConfig.llmVisionModel;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _key.dispose();
    _url.dispose();
    _model.dispose();
    _vision.dispose();
    super.dispose();
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save() async {
    await SettingsService.setApiKey(_key.text);
    await SettingsService.setBaseUrl(_url.text);
    await SettingsService.setModel(_model.text);
    await SettingsService.setVisionModel(_vision.text);
    if (mounted) _toast('Réglages enregistrés.');
  }

  Future<void> _reset() async {
    await SettingsService.setBaseUrl(null);
    await SettingsService.setModel(null);
    await SettingsService.setVisionModel(null);
    _url.text = AppConfig.llmBaseUrl;
    _model.text = AppConfig.llmModel;
    _vision.text = AppConfig.llmVisionModel;
    if (mounted) {
      setState(() {});
      _toast('Valeurs par défaut rétablies (ta clé est conservée).');
    }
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
            _card(Text(email ?? 'Mode local : aucune sauvegarde en ligne.')),
            const SizedBox(height: 24),
            _label('Clé API'),
            PillTextField(
              controller: _key,
              hint: 'gsk_…',
              icon: Icons.key_rounded,
              obscure: _hideKey,
              suffix: IconButton(
                icon: Icon(_hideKey
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _hideKey = !_hideKey),
              ),
            ),
            _note(
              'Clé gratuite et sans carte bancaire : console.groq.com/keys. '
              'Elle reste sur ton téléphone.',
            ),
            const SizedBox(height: 24),
            _label('Modèle de texte'),
            PillTextField(
              controller: _model,
              hint: AppConfig.llmModel,
              icon: Icons.auto_awesome_outlined,
            ),
            const SizedBox(height: 16),
            _label("Modèle pour les images"),
            PillTextField(
              controller: _vision,
              hint: AppConfig.llmVisionModel,
              icon: Icons.image_outlined,
            ),
            const SizedBox(height: 16),
            _label('Serveur (compatible OpenAI)'),
            PillTextField(
              controller: _url,
              hint: AppConfig.llmBaseUrl,
              icon: Icons.dns_outlined,
              keyboardType: TextInputType.url,
              onSubmitted: (_) => _save(),
            ),
            _note(
              "Si un modèle n'existe plus, Nébula en cherche un autre toute seule. "
              'Tu peux changer de fournisseur (OpenRouter, Cerebras, Mistral…) '
              'en mettant son serveur, sa clé et un de ses modèles.',
            ),
            const SizedBox(height: 20),
            NebulaButton(label: 'Enregistrer', onPressed: _save),
            const SizedBox(height: 10),
            NebulaButton(
                label: 'Valeurs par défaut', outlined: true, onPressed: _reset),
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
                'Nébula 1.2.0',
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

  Widget _note(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Text(
          text,
          style: TextStyle(color: NebulaColors.lilacA(0.65), fontSize: 13),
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
