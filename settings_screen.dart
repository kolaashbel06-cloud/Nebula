import 'package:flutter/material.dart';
import 'package:nebula/core/app_config.dart';
import 'package:nebula/core/app_state.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/services/auth_service.dart';
import 'package:nebula/services/settings_service.dart';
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
  final _tavily = TextEditingController();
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
    _tavily.text = (await SettingsService.getTavilyKey()) ?? '';
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _key.dispose();
    _url.dispose();
    _model.dispose();
    _vision.dispose();
    _tavily.dispose();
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
    await SettingsService.setTavilyKey(_tavily.text);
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
    final p = AppPalette.of(context);
    final email = AppConfig.hasSupabase ? AuthService().currentUser?.email : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Réglages')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _label(p, 'Compte'),
          _card(p, Text(email ?? 'Mode local : aucune sauvegarde en ligne.')),
          const SizedBox(height: 28),
          _label(p, 'Apparence'),
          _themeSelector(p),
          const SizedBox(height: 16),
          _label(p, 'Style de police'),
          _fontSelector(p),
          const SizedBox(height: 28),
          _label(p, 'Clé API'),
          PillTextField(
            controller: _key,
            hint: 'sk-or-v1-…  /  gsk_…',
            icon: Icons.key_rounded,
            obscure: _hideKey,
            suffix: IconButton(
              icon: Icon(_hideKey
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined),
              onPressed: () => setState(() => _hideKey = !_hideKey),
            ),
          ),
          _note(p,
              'Clé gratuite sur openrouter.ai/settings/keys ou console.groq.com/keys. '
              'Elle reste sur ton téléphone.'),
          const SizedBox(height: 24),
          _label(p, 'Recherche web (Tavily)'),
          PillTextField(
            controller: _tavily,
            hint: 'tvly-…  (optionnel)',
            icon: Icons.public_rounded,
          ),
          _note(p,
              'Sans clé, la recherche web marche déjà avec un quota gratuit limité. '
              'Pour plus : clé gratuite (1 000 recherches par mois, sans carte) sur app.tavily.com.'),
          const SizedBox(height: 24),
          _label(p, 'Modèle de texte'),
          PillTextField(
            controller: _model,
            hint: AppConfig.llmModel,
            icon: Icons.auto_awesome_outlined,
          ),
          _note(p, 'Tu peux aussi le changer depuis le chat, avec le bouton du modèle.'),
          const SizedBox(height: 16),
          _label(p, 'Modèle pour les images'),
          PillTextField(
            controller: _vision,
            hint: AppConfig.llmVisionModel,
            icon: Icons.image_outlined,
          ),
          const SizedBox(height: 16),
          _label(p, 'Serveur (compatible OpenAI)'),
          PillTextField(
            controller: _url,
            hint: AppConfig.llmBaseUrl,
            icon: Icons.dns_outlined,
            keyboardType: TextInputType.url,
            onSubmitted: (_) => _save(),
          ),
          _note(p,
              "Si un modèle n'existe plus, Nébula en cherche un autre toute seule. "
              'Pour changer de fournisseur, mets son serveur, sa clé et un de ses modèles.'),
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
            child: Text('Nébula 1.4.0 · by belop',
                style: TextStyle(color: p.muted.withValues(alpha: 0.7))),
          ),
        ],
      ),
    );
  }

  Widget _themeSelector(AppPalette p) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppState.themeMode,
      builder: (context, mode, _) {
        Widget option(String label, ThemeMode value, Widget preview) {
          final selected = mode == value;
          return Expanded(
            child: GestureDetector(
              onTap: () => AppState.setThemeMode(value),
              child: Column(
                children: [
                  Container(
                    height: 78,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: selected ? p.accent : p.border,
                        width: selected ? 2.2 : 1,
                      ),
                    ),
                    child: preview,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    style: TextStyle(
                      color: selected ? p.text : p.muted,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            option('Clair', ThemeMode.light, _mini(AppPalette.light)),
            const SizedBox(width: 10),
            option('Sombre', ThemeMode.dark, _mini(AppPalette.dark)),
            const SizedBox(width: 10),
            option(
              'Système',
              ThemeMode.system,
              Row(children: [
                Expanded(child: _mini(AppPalette.light)),
                Expanded(child: _mini(AppPalette.dark)),
              ]),
            ),
          ],
        );
      },
    );
  }

  Widget _mini(AppPalette c) {
    return Container(
      color: c.bg,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(width: 34, height: 4, color: c.muted),
          const SizedBox(height: 4),
          Container(width: 22, height: 4, color: c.muted),
          const Spacer(),
          Align(
            alignment: Alignment.bottomRight,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fontSelector(AppPalette p) {
    const options = [
      ('serif', 'Par défaut (serif)'),
      ('sans', 'Sans-serif'),
      ('system', 'Système'),
    ];
    return ValueListenableBuilder<String>(
      valueListenable: AppState.fontStyle,
      builder: (context, current, _) {
        return Container(
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: p.border),
          ),
          child: Column(
            children: [
              for (final o in options)
                ListTile(
                  shape: const StadiumBorder(),
                  title: Text(
                    o.$2,
                    style: o.$1 == current
                        ? const TextStyle(fontWeight: FontWeight.w600)
                        : null,
                  ),
                  trailing: o.$1 == current
                      ? Icon(Icons.check_rounded, color: p.text)
                      : null,
                  onTap: () => AppState.setFontStyle(o.$1),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                child: Text(
                  'Nébula écrit avec la police que tu choisis.',
                  style: AppFonts.content(context, size: 16, color: p.muted),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _label(AppPalette p, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(color: p.muted, fontSize: 12, letterSpacing: 1.4),
        ),
      );

  Widget _note(AppPalette p, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Text(text, style: TextStyle(color: p.muted, fontSize: 13)),
      );

  Widget _card(AppPalette p, Widget child) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(AppTheme.pillRadius),
          border: Border.all(color: p.border),
        ),
        child: child,
      );
}
