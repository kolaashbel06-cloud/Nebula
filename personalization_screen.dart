import 'package:flutter/material.dart';
import 'package:nebula/services/settings_service.dart';
import 'package:nebula/widgets/nebula_button.dart';
import 'package:nebula/widgets/pill_text_field.dart';
import 'package:nebula/widgets/settings_widgets.dart';

/// « Votre Nébula » : prénom et instructions personnalisées.
class PersonalizationScreen extends StatefulWidget {
  const PersonalizationScreen({super.key});

  @override
  State<PersonalizationScreen> createState() => _PersonalizationScreenState();
}

class _PersonalizationScreenState extends State<PersonalizationScreen> {
  final _name = TextEditingController();
  final _instructions = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    _name.text = (await SettingsService.getNickname()) ?? '';
    _instructions.text = (await SettingsService.getInstructions()) ?? '';
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _name.dispose();
    _instructions.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await SettingsService.setNickname(_name.text);
    await SettingsService.setInstructions(_instructions.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Enregistré.')));
  }

  @override
  Widget build(BuildContext context) {
    return SettingsPage(
      title: 'Votre Nébula',
      children: [
        const SettingsLabel('Comment dois-je t\'appeler ?'),
        PillTextField(
          controller: _name,
          hint: 'Ton prénom ou ton surnom',
          icon: Icons.person_outline_rounded,
        ),
        const SettingsLabel('Instructions personnalisées'),
        PillTextField(
          controller: _instructions,
          hint: 'Ex. : réponds toujours de façon courte et directe.',
          minLines: 3,
          maxLines: 8,
        ),
        const SettingsNote(
          'Ces informations sont envoyées au modèle avec chacun de tes messages, '
          'pour que Nébula te réponde à ta façon.',
        ),
        const SizedBox(height: 24),
        NebulaButton(label: 'Enregistrer', onPressed: _save),
      ],
    );
  }
}
