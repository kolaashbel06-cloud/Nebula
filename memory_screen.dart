import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/services/memory_service.dart';
import 'package:nebula/services/settings_service.dart';
import 'package:nebula/widgets/pill_text_field.dart';
import 'package:nebula/widgets/settings_widgets.dart';

/// Mémoire : ce qu'Ulysse a retenu de toi.
class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  final _service = MemoryService();
  final _add = TextEditingController();
  List<MemoryItem> _items = [];
  bool _loading = true;
  bool _enabled = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _add.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    _enabled = await SettingsService.getMemoryEnabled();
    try {
      _items = await _service.list();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _addItem() async {
    final text = _add.text.trim();
    if (text.isEmpty) return;
    try {
      final n = await _service.addAll([text]);
      _add.clear();
      if (n == 0) _toast('Ulysse le sait déjà.');
      _items = await _service.list();
      if (mounted) setState(() {});
    } catch (_) {
      _toast("Impossible d'enregistrer pour le moment.");
    }
  }

  Future<void> _remove(MemoryItem item) async {
    try {
      await _service.delete(item);
      if (mounted) setState(() => _items.removeWhere((x) => x.id == item.id));
    } catch (_) {
      _toast('Suppression impossible pour le moment.');
    }
  }

  Future<void> _clear() async {
    final p = AppPalette.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('Tout effacer ?'),
        content: const Text('Ulysse oubliera tout ce qu\'il a retenu de toi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Effacer', style: TextStyle(color: p.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _service.clear();
      if (mounted) setState(() => _items = []);
    } catch (_) {
      _toast('Suppression impossible pour le moment.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SettingsPage(
      title: 'Mémoire',
      children: [
        SettingsGroup(children: [
          SettingsToggleRow(
            title: 'Mémoire',
            subtitle:
                "Ulysse retient les infos durables que tu lui confies et s'en sert dans toutes tes conversations.",
            value: _enabled,
            onChanged: (v) async {
              setState(() => _enabled = v);
              await SettingsService.setMemoryEnabled(v);
            },
          ),
        ]),
        const SettingsNote(
          'Dis par exemple « souviens-toi que… » pour qu\'il retienne quelque chose. '
          'Ces souvenirs sont envoyés au modèle avec tes messages.',
        ),
        const SettingsLabel('Ce qu\'Ulysse sait de toi'),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_items.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text('Rien pour le moment.', style: TextStyle(color: p.muted)),
          )
        else
          SettingsGroup(children: [
            for (final it in _items)
              SettingsRow(
                title: it.content,
                trailing: IconButton(
                  tooltip: 'Oublier',
                  icon: Icon(Icons.close_rounded, color: p.muted),
                  onPressed: () => _remove(it),
                ),
              ),
          ]),
        const SizedBox(height: 16),
        PillTextField(
          controller: _add,
          hint: 'Ajouter un souvenir',
          icon: Icons.add_rounded,
          onSubmitted: (_) => _addItem(),
          suffix: IconButton(
            icon: const Icon(Icons.check_rounded),
            onPressed: _addItem,
          ),
        ),
        if (_items.isNotEmpty) ...[
          const SizedBox(height: 16),
          SettingsGroup(children: [
            SettingsRow(
              icon: Icons.delete_outline_rounded,
              title: 'Tout effacer',
              danger: true,
              onTap: _clear,
            ),
          ]),
        ],
      ],
    );
  }
}
