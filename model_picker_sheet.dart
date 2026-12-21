import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/services/llm_service.dart';
import 'package:nebula/widgets/pill_text_field.dart';

/// Feuille pour choisir le modèle d'IA depuis le chat.
class ModelPickerSheet extends StatefulWidget {
  const ModelPickerSheet({super.key, required this.service});

  final LlmService service;

  @override
  State<ModelPickerSheet> createState() => _ModelPickerSheetState();
}

class _ModelPickerSheetState extends State<ModelPickerSheet> {
  late Future<List<String>> _future = widget.service.listModels();
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final height = MediaQuery.of(context).size.height * 0.7;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(8, 0, 8, 4),
                  child: Text(
                    'Choisir un modèle',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
                  child: Text(
                    'Modèles gratuits disponibles sur ton fournisseur.',
                    style: TextStyle(color: p.muted, fontSize: 13),
                  ),
                ),
                PillTextField(
                  controller: _search,
                  hint: 'Rechercher',
                  icon: Icons.search_rounded,
                  onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: FutureBuilder<List<String>>(
                    future: _future,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (snap.hasError) {
                        return Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(
                                  '${snap.error}',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: p.danger),
                                ),
                              ),
                              TextButton(
                                onPressed: () => setState(
                                    () => _future = widget.service.listModels()),
                                child: const Text('Réessayer'),
                              ),
                            ],
                          ),
                        );
                      }
                      final ids = (snap.data ?? const <String>[])
                          .where((id) => id.toLowerCase().contains(_query))
                          .toList();
                      if (ids.isEmpty) {
                        return Center(
                          child: Text('Aucun modèle trouvé.',
                              style: TextStyle(color: p.muted)),
                        );
                      }
                      return ListView.builder(
                        itemCount: ids.length,
                        itemBuilder: (context, i) {
                          final id = ids[i];
                          final selected = id == widget.service.model;
                          return ListTile(
                            shape: const StadiumBorder(),
                            title: Text(id, style: const TextStyle(fontSize: 14)),
                            trailing: selected
                                ? Icon(Icons.check_rounded, color: p.text)
                                : null,
                            onTap: () => Navigator.of(context).pop(id),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
