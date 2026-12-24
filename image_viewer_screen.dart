import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/attachment_model.dart';
import 'package:nebula/services/background_service.dart';

/// Image en plein écran, avec zoom et enregistrement dans la galerie.
class ImageViewerScreen extends StatelessWidget {
  const ImageViewerScreen({super.key, required this.attachment});

  final Attachment attachment;

  Widget _round(AppPalette p, IconData icon, VoidCallback onTap) {
    return Material(
      color: p.surfaceHigh,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(width: 46, height: 46, child: Icon(icon, color: p.text)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: Center(
                child: Image.memory(attachment.bytes, fit: BoxFit.contain),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  _round(p, Icons.close_rounded, () => Navigator.of(context).pop()),
                  const Spacer(),
                  _round(p, Icons.download_rounded, () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final ok = await BackgroundService.saveImage(
                      attachment.bytes,
                      attachment.name,
                      attachment.mimeType,
                    );
                    messenger.showSnackBar(SnackBar(
                      content: Text(ok
                          ? 'Image enregistrée dans la galerie (dossier Ulysse).'
                          : "Impossible d'enregistrer l'image."),
                    ));
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
