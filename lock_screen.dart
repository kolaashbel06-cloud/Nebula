import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/services/settings_service.dart';
import 'package:nebula/widgets/nebula_button.dart';
import 'package:nebula/widgets/pill_text_field.dart';

/// Écran de déverrouillage par code.
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.onUnlocked});

  final VoidCallback onUnlocked;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _pin = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final stored = await SettingsService.getPinHash();
    if (stored == null || stored == SettingsService.hashPin(_pin.text.trim())) {
      widget.onUnlocked();
      return;
    }
    setState(() {
      _error = 'Code incorrect.';
      _pin.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: Image.asset('assets/icon/icon.png', width: 84, height: 84),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Nébula est verrouillée',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 22),
                  PillTextField(
                    controller: _pin,
                    hint: 'Code',
                    icon: Icons.lock_outline_rounded,
                    obscure: true,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    onSubmitted: (_) => _submit(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: p.danger)),
                  ],
                  const SizedBox(height: 20),
                  NebulaButton(label: 'Déverrouiller', onPressed: _submit),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
