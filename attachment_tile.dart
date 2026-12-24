import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/attachment_model.dart';

/// Vignette d'une pièce jointe : l'image elle-même, ou un aperçu du fichier.
class AttachmentTile extends StatelessWidget {
  const AttachmentTile({
    super.key,
    required this.attachment,
    this.size = 92,
    this.onRemove,
    this.onTap,
  });

  final Attachment attachment;
  final double size;
  final VoidCallback? onRemove;
  final VoidCallback? onTap;

  String get _ext {
    final i = attachment.name.lastIndexOf('.');
    return (i >= 0 ? attachment.name.substring(i + 1) : 'fichier').toUpperCase();
  }

  String get _preview {
    try {
      final end = attachment.bytes.length < 400 ? attachment.bytes.length : 400;
      return utf8.decode(attachment.bytes.sublist(0, end), allowMalformed: true);
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final a = attachment;
    Widget body;
    if (a.isImage) {
      body = Image.memory(
        a.bytes,
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * 3).round(),
        errorBuilder: (context, error, stack) =>
            Icon(Icons.broken_image_outlined, color: p.muted),
      );
    } else {
      body = Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                _preview,
                overflow: TextOverflow.fade,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: size > 100 ? 8.5 : 7.5,
                  height: 1.25,
                  color: p.muted,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: p.bg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.border),
              ),
              child: Text(
                _ext.length > 6 ? _ext.substring(0, 6) : _ext,
                style: TextStyle(
                    color: p.text, fontSize: 10, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  decoration: BoxDecoration(
                    color: p.surfaceHigh,
                    border: Border.all(color: p.border),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: body,
                ),
              ),
            ),
            if (onRemove != null)
              Positioned(
                top: 5,
                right: 5,
                child: GestureDetector(
                  onTap: onRemove,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: p.accent),
                    child: Icon(Icons.close_rounded, size: 15, color: p.onAccent),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
