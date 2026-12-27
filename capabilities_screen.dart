import 'package:flutter/material.dart';
import 'package:nebula/core/app_config.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/services/settings_service.dart';
import 'package:nebula/widgets/nebula_button.dart';
import 'package:nebula/widgets/pill_text_field.dart';
import 'package:nebula/widgets/settings_widgets.dart';

/// Capacités : recherche web, clé API, modèles et serveur.
class CapabilitiesScreen extends StatefulWidget {
  const CapabilitiesScreen({super.key});

  @override
  State<CapabilitiesScreen> createState() => _CapabilitiesScreenState();
}

class _CapabilitiesScreenState extends State<CapabilitiesScreen> {
  final _key = TextEditingController();
  final _url = TextEditingController();
  final _model = TextEditingController();
  final _vision = TextEditingController();
  final _tavily = TextEditingController();
  final _cfAccount = TextEditingController();
  final _cfToken = TextEditingController();
  bool _hideKey = true;
  bool _web = false;
  bool _thinking = true;
  bool _autoTitle = true;
  int _usage = 0;
  final _limit = TextEditingController();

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
    _web = await SettingsService.getWebSearch();
    _thinking = await SettingsService.getThinking();
    _autoTitle = await SettingsService.getAutoTitle();
    _usage = await SettingsService.getUsageToday();
    _limit.text = (await SettingsService.getUsageLimit()).toString();
    _cfAccount.text = (await SettingsService.getCfAccount()) ?? '';
    _cfToken.text = (await SettingsService.getCfToken()) ?? '';
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _key.dispose();
    _url.dispose();
    _model.dispose();
    _vision.dispose();
    _tavily.dispose();
    _cfAccount.dispose();
    _cfToken.dispose();
    _limit.dispose();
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
    await SettingsService.setCfAccount(_cfAccount.text);
    await SettingsService.setCfToken(_cfToken.text);
    final lim = int.tryParse(_limit.text.trim());
    if (lim != null && lim > 0) await SettingsService.setUsageLimit(lim);
    _usage = await SettingsService.getUsageToday();
    if (mounted) _toast('Enregistré.');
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

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: 'Capacités',
      children: [
        SettingsGroup(children: [
          SettingsToggleRow(
            title: 'Réflexion',
            subtitle:
                "Ulysse réfléchit avant de répondre aux questions complexes et montre ses étapes dans une ligne dépliable.",
            value: _thinking,
            onChanged: (v) async {
              setState(() => _thinking = v);
              await SettingsService.setThinking(v);
            },
          ),
          SettingsToggleRow(
            title: 'Titres automatiques',
            subtitle: "Ulysse donne un titre court à chaque nouvelle conversation (une requête de plus).",
            value: _autoTitle,
            onChanged: (v) async {
              setState(() => _autoTitle = v);
              await SettingsService.setAutoTitle(v);
            },
          ),
          SettingsToggleRow(
            title: 'Recherche web',
            subtitle: 'Ulysse cherche sur internet avant de répondre et cite ses sources.',
            value: _web,
            onChanged: (v) async {
              setState(() => _web = v);
              await SettingsService.setWebSearch(v);
            },
          ),
        ]),
        const SettingsLabel('Utilisation du jour'),
        Builder(builder: (context) {
          final lim = int.tryParse(_limit.text.trim()) ?? 50;
          final ratio = lim <= 0 ? 0.0 : (_usage / lim).clamp(0.0, 1.0);
          return Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppPalette.of(context).surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$_usage / $lim requêtes',
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 8,
                    backgroundColor: AppPalette.of(context).surfaceHigh,
                    color: ratio >= 0.9
                        ? AppPalette.of(context).danger
                        : AppPalette.of(context).accent,
                  ),
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 10),
        PillTextField(
          controller: _limit,
          hint: 'Limite par jour',
          icon: Icons.speed_rounded,
          keyboardType: TextInputType.number,
        ),
        const SettingsNote(
          "Compteur approximatif, remis à zéro à 00:00 (UTC). OpenRouter gratuit : 50 requêtes par jour "
          "(1 000 après un crédit unique de 10 \$). Règle la limite selon ton fournisseur.",
        ),
        const SettingsLabel('Clé Tavily (optionnel)'),
        PillTextField(
          controller: _tavily,
          hint: 'tvly-…',
          icon: Icons.public_rounded,
        ),
        const SettingsNote(
          'Sans clé, la recherche web marche déjà avec un quota gratuit limité. '
          'Pour plus : clé gratuite (1 000 recherches par mois, sans carte) sur app.tavily.com.',
        ),
        const SettingsLabel('Création d\'images (Cloudflare)'),
        PillTextField(
          controller: _cfAccount,
          hint: 'Identifiant de compte (Account ID)',
          icon: Icons.badge_outlined,
        ),
        const SizedBox(height: 10),
        PillTextField(
          controller: _cfToken,
          hint: 'Jeton API Workers AI',
          icon: Icons.vpn_key_outlined,
          obscure: true,
        ),
        const SettingsNote(
          'Gratuit : environ 200 images par jour, sans carte bancaire. Sur dash.cloudflare.com : '
          'copie ton Account ID, puis crée un jeton avec le modèle « Workers AI » '
          '(Workers AI > Use REST API > Create a Workers AI API Token).',
        ),
        const SettingsLabel('Clé API du fournisseur d\'IA'),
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
        const SettingsNote(
          'Clé gratuite sur openrouter.ai/settings/keys ou console.groq.com/keys. '
          'Elle reste sur ton téléphone.',
        ),
        const SettingsLabel('Modèle de texte'),
        PillTextField(
          controller: _model,
          hint: AppConfig.llmModel,
          icon: Icons.auto_awesome_outlined,
        ),
        const SettingsNote('Tu peux aussi le changer depuis le chat, avec le bouton du modèle.'),
        const SettingsLabel('Modèle pour les images'),
        PillTextField(
          controller: _vision,
          hint: AppConfig.llmVisionModel,
          icon: Icons.image_outlined,
        ),
        const SettingsLabel('Serveur (compatible OpenAI)'),
        PillTextField(
          controller: _url,
          hint: AppConfig.llmBaseUrl,
          icon: Icons.dns_outlined,
          keyboardType: TextInputType.url,
        ),
        const SettingsNote(
          "Si un modèle n'existe plus, Ulysse en cherche un autre toute seule. "
          'Pour changer de fournisseur, mets son serveur, sa clé et un de ses modèles.',
        ),
        const SizedBox(height: 24),
        NebulaButton(label: 'Enregistrer', onPressed: _save),
        const SizedBox(height: 10),
        NebulaButton(label: 'Valeurs par défaut', outlined: true, onPressed: _reset),
      ],
    );
  }
}
