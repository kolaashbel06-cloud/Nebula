import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/attachment_model.dart';
import 'package:nebula/screens/image_viewer_screen.dart';
import 'package:nebula/services/chat_repository.dart';

/// Toutes les images créées par Ulysse.
class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  final _repo = ChatRepository();
  final Map<String, Future<Uint8List>> _cache = {};
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_repo.enabled) {
      setState(() {
        _loading = false;
        _error = 'Les images sont enregistrées avec ton compte.';
      });
      return;
    }
    try {
      final rows = await _repo.listImageMessages();
      if (!mounted) return;
      setState(() {
        _items = rows;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            "Impossible de charger les images. Vérifie que la mise à jour de la base de données (supabase_migration.sql) a bien été exécutée.";
      });
    }
  }

  Future<Uint8List> _bytes(String path) =>
      _cache.putIfAbsent(path, () => _repo.downloadImage(path));

  String _caption(String c) {
    var t = c.trim();
    const marker = '[Image générée :';
    if (t.startsWith(marker)) t = t.substring(marker.length);
    if (t.endsWith(']')) t = t.substring(0, t.length - 1);
    return t.trim();
  }

  Future<void> _open(Map<String, dynamic> item) async {
    try {
      final bytes = await _bytes(item['image_path'].toString());
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ImageViewerScreen(
          attachment: Attachment(name: 'ulysse_image.jpg', mimeType: 'image/jpeg', bytes: bytes),
          caption: _caption((item['content'] ?? '').toString()),
        ),
        fullscreenDialog: true,
      ));
    } catch (_) {}
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final p = AppPalette.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('Supprimer cette image ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Supprimer', style: TextStyle(color: p.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _repo.removeImage(item['id'].toString(), item['image_path'].toString());
      if (mounted) setState(() => _items.remove(item));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Mes images')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Text(_error!,
                        textAlign: TextAlign.center, style: TextStyle(color: p.muted)),
                  ),
                )
              : _items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Text(
                          "Tu n'as pas encore créé d'image. Utilise + > Créer une image.",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.muted),
                        ),
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                      ),
                      itemCount: _items.length,
                      itemBuilder: (context, i) {
                        final item = _items[i];
                        return GestureDetector(
                          onTap: () => _open(item),
                          onLongPress: () => _delete(item),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              color: p.surfaceHigh,
                              child: FutureBuilder<Uint8List>(
                                future: _bytes(item['image_path'].toString()),
                                builder: (context, snap) {
                                  if (snap.hasData) {
                                    return Image.memory(
                                      snap.data!,
                                      fit: BoxFit.cover,
                                      cacheWidth: 400,
                                    );
                                  }
                                  if (snap.hasError) {
                                    return Icon(Icons.broken_image_outlined, color: p.muted);
                                  }
                                  return const Center(
                                    child: SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}
