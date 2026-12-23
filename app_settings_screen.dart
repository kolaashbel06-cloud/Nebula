import 'package:flutter/material.dart';
import 'package:nebula/core/app_state.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/services/settings_service.dart';
import 'package:nebula/widgets/pill_text_field.dart';
import 'package:nebula/widgets/settings_widgets.dart';

/// Application : retour haptique et verrouillage par code.
class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  bool _locked = false;
  bool _bg = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final pin = await SettingsService.getPinHash();
    final bg = await SettingsService.getBackground();
    if (mounted) {
      setState(() {
        _locked = pin != null;
        _bg = bg;
      });
    }
  }

  Future<List<String>?> _askPins({required bool confirm}) {
    final p = AppPalette.of(context);
    final first = TextEditingController();
    final second = TextEditingController();
    return showDialog<List<String>>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text(confirm ? 'Choisis un code' : 'Entre ton code'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PillTextField(
              controller: first,
              hint: confirm ? 'Code (4 à 8 chiffres)' : 'Code',
              icon: Icons.lock_outline_rounded,
              obscure: true,
              keyboardType: TextInputType.number,
              autofocus: true,
            ),
            if (confirm) ...[
              const SizedBox(height: 12),
              PillTextField(
                controller: second,
                hint: 'Confirme le code',
                icon: Icons.lock_outline_rounded,
                obscure: true,
                keyboardType: TextInputType.number,
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, [first.text.trim(), second.text.trim()]),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _toggleLock(bool enable) async {
    if (enable) {
      final res = await _askPins(confirm: true);
      if (res == null) return;
      final pin = res[0];
      if (!RegExp(r'^\d{4,8}$').hasMatch(pin)) {
        _toast('Le code doit contenir 4 à 8 chiffres.');
        return;
      }
      if (pin != res[1]) {
        _toast('Les deux codes ne correspondent pas.');
        return;
      }
      await SettingsService.setPinHash(SettingsService.hashPin(pin));
      _toast('Verrouillage activé.');
    } else {
      final res = await _askPins(confirm: false);
      if (res == null) return;
      final stored = await SettingsService.getPinHash();
      if (stored != SettingsService.hashPin(res[0])) {
        _toast('Code incorrect.');
        return;
      }
      await SettingsService.setPinHash(null);
      _toast('Verrouillage désactivé.');
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: 'Application',
      children: [
        SettingsGroup(children: [
          ValueListenableBuilder<bool>(
            valueListenable: AppState.haptics,
            builder: (context, on, _) => SettingsToggleRow(
              title: 'Retour haptique',
              subtitle: "Petite vibration à l'envoi et à la fin des réponses.",
              value: on,
              onChanged: (v) => AppState.setHaptics(v),
            ),
          ),
          SettingsToggleRow(
            title: 'Continuer en arrière-plan',
            subtitle:
                "Ulysse termine sa réponse même si tu quittes l'appli, et te prévient par notification.",
            value: _bg,
            onChanged: (v) async {
              setState(() => _bg = v);
              await SettingsService.setBackground(v);
            },
          ),
          SettingsToggleRow(
            title: "Verrouillage de l'application",
            subtitle:
                "Protège tes conversations avec un code à entrer pour ouvrir Ulysse, "
                "et après 1 minute en arrière-plan.",
            value: _locked,
            onChanged: _toggleLock,
          ),
        ]),
      ],
    );
  }
}
