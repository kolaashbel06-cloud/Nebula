import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:nebula/core/app_config.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/services/settings_service.dart';
import 'package:nebula/widgets/nebula_button.dart';
import 'package:nebula/widgets/pill_text_field.dart';
import 'package:url_launcher/url_launcher.dart';

/// Écran guidé pour obtenir et enregistrer sa propre clé gratuite OpenRouter.
class KeySetupScreen extends StatefulWidget {
  const KeySetupScreen({super.key});

  @override
  State<KeySetupScreen> createState() => _KeySetupScreenState();
}

class _KeySetupScreenState extends State<KeySetupScreen> {
  final _key = TextEditingController();
  bool _checking = false;
  String? _error;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _open(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final t = data?.text?.trim() ?? '';
    if (t.isNotEmpty) setState(() => _key.text = t);
  }

  Future<void> _save() async {
    final key = _key.text.trim();
    if (key.length < 10) {
      setState(() => _error = 'Colle ta clé complète.');
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final base = ((await SettingsService.getBaseUrl()) ?? AppConfig.llmBaseUrl)
          .replaceAll(RegExp(r'/+$'), '');
      final url = base.contains('openrouter') ? '$base/key' : '$base/models';
      final res = await http
          .get(Uri.parse(url), headers: {'Authorization': 'Bearer $key'})
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 401 || res.statusCode == 403) {
        setState(() => _error = 'Cette clé est refusée. Vérifie-la et réessaie.');
      } else {
        await SettingsService.setApiKey(key);
        if (mounted) Navigator.of(context).pop(true);
        return;
      }
    } catch (_) {
      setState(() => _error = 'Vérification impossible. Contrôle ta connexion.');
    }
    if (mounted) setState(() => _checking = false);
  }

  Widget _step(AppPalette p, int n, String title, String text, {Widget? action}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: p.surfaceHigh, shape: BoxShape.circle),
            child: Text('$n', style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(text, style: TextStyle(color: p.muted, height: 1.4)),
                if (action != null) ...[const SizedBox(height: 10), action],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Ta clé gratuite')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        children: [
          Text(
            "Ulysse utilise une clé gratuite, personnelle, qui reste sur ton téléphone. Ça prend deux minutes.",
            style: TextStyle(color: p.muted, height: 1.45),
          ),
          const SizedBox(height: 24),
          _step(
            p,
            1,
            'Crée un compte',
            "Sur OpenRouter, avec Google ou GitHub. Aucune carte bancaire.",
            action: NebulaButton(
              label: 'Ouvrir OpenRouter',
              icon: Icons.open_in_new_rounded,
              outlined: true,
              onPressed: () => _open('https://openrouter.ai/keys'),
            ),
          ),
          _step(
            p,
            2,
            'Crée une clé',
            "Appuie sur « Create Key », laisse la date d'expiration vide, puis copie la clé.",
          ),
          _step(
            p,
            3,
            'Colle-la ici',
            "Elle commence par sk-or-v1-…",
            action: PillTextField(
              controller: _key,
              hint: 'sk-or-v1-…',
              icon: Icons.key_rounded,
              suffix: IconButton(
                tooltip: 'Coller',
                icon: const Icon(Icons.content_paste_rounded),
                onPressed: _paste,
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(_error!, style: TextStyle(color: p.danger)),
            ),
          NebulaButton(
            label: 'Vérifier et enregistrer',
            loading: _checking,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
