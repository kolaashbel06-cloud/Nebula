import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/attachment_model.dart';
import 'package:nebula/services/background_service.dart';
import 'package:nebula/widgets/pill_text_field.dart';

/// Image en plein écran : carte arrondie, enregistrement, menu, et zone « modifications ».
/// Renvoie le texte de modification saisi (ou null).
class ImageViewerScreen extends StatefulWidget {
  const ImageViewerScreen({
    super.key,
    required this.attachment,
    this.caption,
    this.editable = false,
  });

  final Attachment attachment;
  final String? caption;
  final bool editable;

  @override
  State<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<ImageViewerScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _save() async {
    final a = widget.attachment;
    final ok = await BackgroundService.saveImage(a.bytes, a.name, a.mimeType);
    if (!mounted) return;
    _toast(ok
        ? 'Image enregistrée dans la galerie (dossier Ulysse).'
        : "Impossible d'enregistrer l'image.");
  }

  void _submit() {
    final t = _controller.text.trim();
    if (t.isEmpty) return;
    Navigator.of(context).pop(t);
  }

  Widget _round(AppPalette p, IconData icon, VoidCallback onTap) {
    return Material(
      color: p.surface,
      shape: CircleBorder(side: BorderSide(color: p.border)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 48, height: 48, child: Icon(icon, color: p.text)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final a = widget.attachment;
    final caption = widget.caption;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  _round(p, Icons.close_rounded, () => Navigator.of(context).pop()),
                  const Spacer(),
                  Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: p.surface,
                      border: Border.all(color: p.border),
                      borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Enregistrer',
                          icon: const Icon(Icons.download_rounded),
                          onPressed: _save,
                        ),
                        PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert_rounded),
                          onSelected: (v) {
                            if (v == 'copy' && caption != null) {
                              Clipboard.setData(ClipboardData(text: caption));
                              _toast('Description copiée.');
                            } else if (v == 'share' && caption != null) {
                              BackgroundService.share(caption);
                            } else if (v == 'save') {
                              _save();
                            }
                          },
                          itemBuilder: (context) => [
                            if (caption != null) ...const [
                              PopupMenuItem(
                                  value: 'copy', child: Text('Copier la description')),
                              PopupMenuItem(
                                  value: 'share', child: Text('Partager la description')),
                            ],
                            const PopupMenuItem(
                                value: 'save', child: Text('Enregistrer dans la galerie')),
                          ],
                        ),
                        const SizedBox(width: 4),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: InteractiveViewer(
                    minScale: 1,
                    maxScale: 5,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(26),
                      child: Image.memory(a.bytes, fit: BoxFit.contain),
                    ),
                  ),
                ),
              ),
            ),
            Center(
              child: Container(
                width: 56,
                height: 56,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.accent, width: 2),
                ),
                child: Image.memory(a.bytes, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 14),
            if (widget.editable)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  12 + MediaQuery.of(context).viewInsets.bottom,
                ),
                child: PillTextField(
                  controller: _controller,
                  hint: 'Demandez des modifications…',
                  onSubmitted: (_) => _submit(),
                  suffix: IconButton(
                    tooltip: 'Envoyer',
                    icon: const Icon(Icons.arrow_upward_rounded),
                    onPressed: _submit,
                  ),
                ),
              )
            else
              const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
