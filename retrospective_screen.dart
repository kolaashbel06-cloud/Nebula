import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:nebula/core/app_config.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/services/llm_service.dart';
import 'package:nebula/services/retrospective_service.dart';
import 'package:nebula/services/settings_service.dart';

/// Rétrospective du mois : résumé écrit par l'IA + statistiques d'usage.
class RetrospectiveScreen extends StatefulWidget {
  const RetrospectiveScreen({super.key});

  @override
  State<RetrospectiveScreen> createState() => _RetrospectiveScreenState();
}

class _RetrospectiveScreenState extends State<RetrospectiveScreen> {
  static const _months = [
    'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet',
    'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre',
  ];
  static const _short = [
    'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.',
    'août', 'sept.', 'oct.', 'nov.', 'déc.',
  ];

  final _service = RetrospectiveService();
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month, 1);
  RetroData? _data;
  String? _title;
  String? _body;
  bool _loading = true;
  bool _writing = false;
  bool _showMessages = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _key => '${_month.year}-${_month.month.toString().padLeft(2, '0')}';

  List<DateTime> get _choices {
    final now = DateTime.now();
    return [
      for (var i = 0; i < 6; i++) DateTime(now.year, now.month - i, 1),
    ];
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _title = null;
      _body = null;
    });
    if (!AppConfig.hasSupabase) {
      setState(() {
        _loading = false;
        _error = 'La rétrospective a besoin de ton compte Nébula pour lire ton historique.';
      });
      return;
    }
    try {
      final data = await _service.load(_month);
      final cached = await SettingsService.getRetro(_key);
      if (!mounted) return;
      String? t;
      String? b;
      if (cached != null) {
        try {
          final m = jsonDecode(cached) as Map<String, dynamic>;
          t = m['title']?.toString();
          b = m['body']?.toString();
        } catch (_) {}
      }
      setState(() {
        _data = data;
        _title = t;
        _body = b;
        _loading = false;
      });
      if (t == null && data.conversations > 0) _write();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Impossible de charger ton historique pour le moment.';
      });
    }
  }

  Future<void> _write() async {
    final d = _data;
    if (d == null || _writing) return;
    setState(() => _writing = true);
    try {
      final llm = LlmService();
      await llm.loadFromSettings();
      final hour = d.peakHour == null ? 'inconnue' : '${d.peakHour}h';
      final titles = d.titles.take(15).map((t) => '- $t').join('\n');
      final prompt = 'Mois : ${_months[_month.month - 1]} ${_month.year}\n'
          'Conversations : ${d.conversations}\n'
          'Messages échangés : ${d.messages}\n'
          'Jour le plus actif : ${d.activeDay ?? 'inconnu'}\n'
          'Heure de pointe : $hour\n'
          'Sujets des conversations :\n$titles';
      final text = await llm.complete(
        prompt,
        system: "Tu écris la rétrospective mensuelle d'un utilisateur de l'appli Nébula, "
            'en français, sur un ton chaleureux, en le tutoyant. Écris d\'abord un titre '
            'poétique d\'une seule ligne, puis une ligne vide, puis un paragraphe de 4 à 6 '
            'phrases. Appuie-toi UNIQUEMENT sur les données fournies et n\'invente rien. '
            "Pas de markdown, pas de guillemets autour du titre.",
      );
      final lines = text.split('\n');
      final title = lines.first.replaceAll(RegExp(r'[#*"«»]'), '').trim();
      final body = lines.skip(1).join('\n').trim();
      if (title.isEmpty || body.isEmpty) throw Exception('vide');
      await SettingsService.setRetro(_key, jsonEncode({'title': title, 'body': body}));
      if (!mounted) return;
      setState(() {
        _title = title;
        _body = body;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Impossible d'écrire le résumé pour le moment.")),
        );
      }
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  String _range(RetroData d) =>
      '${d.start.day} ${_short[d.start.month - 1]} – ${d.end.day} ${_short[d.end.month - 1]}';

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Rétrospective'),
            const SizedBox(width: 10),
            PopupMenuButton<DateTime>(
              onSelected: (m) {
                setState(() => _month = m);
                _load();
              },
              itemBuilder: (context) => [
                for (final m in _choices)
                  PopupMenuItem(value: m, child: Text(_months[m.month - 1])),
              ],
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _months[_month.month - 1],
                    style: TextStyle(fontSize: 16, color: p.muted),
                  ),
                  Icon(Icons.expand_more_rounded, size: 20, color: p.muted),
                ],
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'redo') _write();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'redo', child: Text('Réécrire le résumé')),
            ],
          ),
        ],
      ),
      body: _buildBody(p),
    );
  }

  Widget _buildBody(AppPalette p) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
        ),
      );
    }
    final d = _data!;
    if (d.conversations == 0 && d.messages == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(
            "Pas encore de conversations en ${_months[_month.month - 1].toLowerCase()}.",
            textAlign: TextAlign.center,
            style: TextStyle(color: p.muted),
          ),
        ),
      );
    }
    final values = _showMessages ? d.msgsPerDay : d.convsPerDay;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
      children: [
        if (_title != null)
          Text(_title!, style: AppFonts.content(context, size: 32, height: 1.2, weight: FontWeight.w500))
        else if (_writing)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Row(
              children: [
                const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 12),
                Text('Nébula écrit ton résumé…', style: TextStyle(color: p.muted)),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                onPressed: _write,
                child: const Text('Écrire mon résumé'),
              ),
            ),
          ),
        if (_body != null) ...[
          const SizedBox(height: 18),
          Text(_body!, style: AppFonts.content(context, size: 18, height: 1.55)),
        ],
        const SizedBox(height: 16),
        Text(
          'À partir de tes conversations Nébula (${_range(d)}).',
          style: TextStyle(color: p.muted, fontSize: 13.5, height: 1.4),
        ),
        const SizedBox(height: 24),
        Divider(color: p.border),
        const SizedBox(height: 20),
        const Text('Ton temps avec Nébula',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
        const SizedBox(height: 18),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _stat(p, d.activeDay ?? '—', 'Jour le plus actif'),
            _stat(p, d.peakHour == null ? '—' : '${d.peakHour.toString().padLeft(2, '0')}:00', 'Heure de pointe'),
            _stat(p, '${d.conversations}', 'Conversations'),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              _segment(p, 'Conversations', !_showMessages, () => setState(() => _showMessages = false)),
              _segment(p, 'Messages', _showMessages, () => setState(() => _showMessages = true)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _bars(p, values),
      ],
    );
  }

  Widget _stat(AppPalette p, String value, String label) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(color: p.muted, fontSize: 13.5)),
        ],
      ),
    );
  }

  Widget _segment(AppPalette p, String label, bool selected, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? p.surfaceHigh : Colors.transparent,
            borderRadius: BorderRadius.circular(13),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: selected ? p.text : p.muted,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }

  Widget _bars(AppPalette p, List<int> values) {
    final maxV = values.fold<int>(0, (a, b) => a > b ? a : b);
    final top = maxV == 0 ? 1 : maxV;
    return Column(
      children: [
        SizedBox(
          height: 150,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final v in values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1.5),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: v == 0 ? 0.015 : (v / top).clamp(0.04, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: v == 0 ? p.border : p.accent,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('1', style: TextStyle(color: p.muted, fontSize: 12)),
            Text('${(values.length / 2).round()}', style: TextStyle(color: p.muted, fontSize: 12)),
            Text('${values.length}', style: TextStyle(color: p.muted, fontSize: 12)),
          ],
        ),
      ],
    );
  }
}
