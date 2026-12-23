import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/services/settings_service.dart';
import 'package:nebula/widgets/settings_widgets.dart';

class VoiceScreen extends StatefulWidget {
  const VoiceScreen({super.key});

  @override
  State<VoiceScreen> createState() => _VoiceScreenState();
}

class _VoiceScreenState extends State<VoiceScreen> {
  String _lang = 'auto';
  bool _autoSend = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _lang = await SettingsService.getSttLang();
    _autoSend = await SettingsService.getSttAutoSend();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    const langs = [
      ('auto', 'Automatique (langue du téléphone)'),
      ('fr', 'Français'),
      ('en', 'English'),
    ];
    return SettingsPage(
      title: 'Voix et dictée',
      children: [
        const SettingsLabel('Langue de dictée'),
        SettingsGroup(children: [
          for (final l in langs)
            SettingsRow(
              title: l.$2,
              trailing: l.$1 == _lang ? Icon(Icons.check_rounded, color: p.text) : null,
              onTap: () async {
                setState(() => _lang = l.$1);
                await SettingsService.setSttLang(l.$1);
              },
            ),
        ]),
        const SizedBox(height: 16),
        SettingsGroup(children: [
          SettingsToggleRow(
            title: 'Envoyer après la dictée',
            subtitle: "Le message part tout seul quand tu arrêtes de parler.",
            value: _autoSend,
            onChanged: (v) async {
              setState(() => _autoSend = v);
              await SettingsService.setSttAutoSend(v);
            },
          ),
        ]),
      ],
    );
  }
}
