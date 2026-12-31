import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nebula/core/action_tags.dart';
import 'package:nebula/core/app_state.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/attachment_model.dart';
import 'package:nebula/models/message_model.dart';
import 'package:nebula/screens/image_viewer_screen.dart';
import 'package:nebula/services/background_service.dart';
import 'package:nebula/widgets/attachment_tile.dart';
import 'package:nebula/widgets/code_block.dart';
import 'package:nebula/widgets/sources_sheet.dart';
import 'package:nebula/widgets/thinking_row.dart';
import 'package:nebula/widgets/typing_indicator.dart';
import 'package:url_launcher/url_launcher.dart';

/// Message de l'utilisateur (bulle) ou d'Ulysse (texte libre, code, tableaux, images, actions).
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    this.streaming = false,
    this.onRegenerate,
    this.onEdit,
    this.onSpeak,
    this.speaking = false,
    this.onImageEdit,
    this.onAction,
    this.onVersion,
  });

  final ChatMessage message;
  final bool streaming;
  final VoidCallback? onRegenerate;
  final VoidCallback? onEdit;
  final VoidCallback? onSpeak;
  final bool speaking;

  /// Appelé quand on demande une modification d'une image créée : (description, modification).
  final void Function(String caption, String modification)? onImageEdit;

  /// Appelé quand on touche « Ajouter » sur une action (alarme, minuteur, agenda).
  final void Function(PhoneAction action)? onAction;

  /// Changement de version de la réponse (-1 ou +1).
  final void Function(int delta)? onVersion;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return message.isUser ? _user(context, p) : _assistant(context, p);
  }

  // ------------------------------------------------------------ utilisateur

  String _two(int n) => n.toString().padLeft(2, '0');

  String _stamp(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    final hm = '${_two(d.hour)}:${_two(d.minute)}';
    if (diff == 0) return "Aujourd'hui, $hm";
    if (diff == 1) return 'Hier, $hm';
    return '${_two(d.day)}/${_two(d.month)}/${d.year}, $hm';
  }

  PopupMenuItem<String> _item(String value, IconData icon, String label) {
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 22),
          const SizedBox(width: 16),
          Text(label, style: const TextStyle(fontSize: 16)),
        ],
      ),
    );
  }

  Future<void> _showUserMenu(BuildContext context, AppPalette p, Offset pos) async {
    AppState.haptic();
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(pos.dx, pos.dy, 0, 0),
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem<String>(
          enabled: false,
          child: Text(
            _stamp(message.createdAt),
            style: TextStyle(color: p.muted, fontSize: 14),
          ),
        ),
        _item('copy', Icons.copy_rounded, 'Copier'),
        _item('select', Icons.text_snippet_outlined, 'Sélectionner le texte'),
        if (onEdit != null) _item('edit', Icons.edit_outlined, 'Modifier le message'),
        _item('share', Icons.share_outlined, 'Partager le prompt'),
      ],
    );
    if (choice == null || !context.mounted) return;
    switch (choice) {
      case 'copy':
        Clipboard.setData(ClipboardData(text: message.content));
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Copié'), duration: Duration(seconds: 1)),
        );
      case 'select':
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.7,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                child: SizedBox(
                  width: double.infinity,
                  child: SelectableText(
                    message.content,
                    style: AppFonts.content(ctx, size: 17),
                  ),
                ),
              ),
            ),
          ),
        );
      case 'edit':
        onEdit?.call();
      case 'share':
        BackgroundService.share(message.content);
    }
  }

  Widget _user(BuildContext context, AppPalette p) {
    final maxWidth = MediaQuery.of(context).size.width * 0.84;
    return Align(
      alignment: Alignment.centerRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (message.attachments.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(top: 8, bottom: 6),
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in message.attachments)
                    AttachmentTile(
                      attachment: a,
                      size: 120,
                      onTap: a.isImage
                          ? () => Navigator.of(context).push(MaterialPageRoute<void>(
                                builder: (_) => ImageViewerScreen(attachment: a),
                                fullscreenDialog: true,
                              ))
                          : null,
                    ),
                ],
              ),
            ),
          if (message.content.isNotEmpty)
            GestureDetector(
              onLongPressStart: (d) => _showUserMenu(context, p, d.globalPosition),
              child: Container(
                margin: EdgeInsets.only(
                  top: message.attachments.isEmpty ? 8 : 0,
                  bottom: message.pendingSend ? 4 : 8,
                ),
                constraints: BoxConstraints(maxWidth: maxWidth),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: BoxDecoration(
                  color: p.surfaceHigh,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Text(
                  message.content,
                  style: AppFonts.content(context, size: 16),
                ),
              ),
            ),
          if (message.pendingSend)
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 6),
              child: Text('Envoi…', style: TextStyle(color: p.muted, fontSize: 12.5)),
            ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------- assistant

  Widget _assistant(BuildContext context, AppPalette p) {
    final hasImages = message.attachments.any((a) => a.isImage);
    final waiting = message.content.isEmpty && !hasImages;
    final fg = message.isError ? p.danger : p.text;
    final canAct = !waiting && !message.isError && !streaming;

    Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (waiting)
          (message.thinking.isNotEmpty || message.steps.isNotEmpty || message.status != null)
              ? ThinkingRow(message: message, live: true)
              : const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: TypingIndicator(),
                )
        else ...[
          if (message.thinking.isNotEmpty || message.steps.isNotEmpty)
            ThinkingRow(message: message, live: false),
          for (final a in message.attachments)
            if (a.isImage) _generatedImage(context, p, a),
          if (hasImages && message.content.startsWith('[Image générée'))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(_captionOf(message.content),
                  style: TextStyle(color: p.muted, fontSize: 14.5, height: 1.4)),
            )
          else if (message.content.isNotEmpty) ...[
            ..._blocks(context, p, message.content, fg),
            ..._linkChips(p, message.content),
          ],
          for (final a in message.actions) _actionCard(context, p, a),
        ],
        if (message.memoryNote != null && !waiting)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.psychology_outlined, size: 16, color: p.muted),
                const SizedBox(width: 6),
                Text(message.memoryNote!,
                    style: TextStyle(color: p.muted, fontSize: 12.5)),
              ],
            ),
          ),
        if (message.isError && onRegenerate != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextButton.icon(
              onPressed: onRegenerate,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Réessayer'),
            ),
          ),
        if (canAct)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (message.content.isNotEmpty)
                  _action(p, Icons.copy_rounded, 'Copier', () {
                    Clipboard.setData(ClipboardData(text: message.content));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Copié'), duration: Duration(seconds: 1)),
                    );
                  }),
                if (onSpeak != null && message.content.isNotEmpty)
                  _action(
                    p,
                    speaking ? Icons.stop_circle_outlined : Icons.volume_up_rounded,
                    speaking ? 'Arrêter la lecture' : 'Lire à voix haute',
                    onSpeak!,
                  ),
                if (onRegenerate != null)
                  _action(p, Icons.refresh_rounded, 'Régénérer', onRegenerate!),
                if (message.versions.length > 1) _versionSelector(p),
                if (message.sources.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  SourcesChip(sources: message.sources),
                ],
              ],
            ),
          ),
      ],
    );

    if (message.isError) {
      body = Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.danger.withValues(alpha: 0.5)),
        ),
        child: body,
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: body,
      ),
    );
  }

  Widget _versionSelector(AppPalette p) {
    final i = message.versionIndex;
    final n = message.versions.length;
    final label = message.versions[i].label;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          iconSize: 22,
          icon: Icon(Icons.chevron_left_rounded, color: p.muted),
          onPressed: i > 0 ? () => onVersion?.call(-1) : null,
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 150),
          child: Text(
            '${label != null ? '$label · ' : ''}${i + 1}/$n',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: p.muted, fontSize: 14),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          iconSize: 22,
          icon: Icon(Icons.chevron_right_rounded, color: p.muted),
          onPressed: i < n - 1 ? () => onVersion?.call(1) : null,
        ),
      ],
    );
  }

  Widget _actionCard(BuildContext context, AppPalette p, PhoneAction a) {
    final icon = a.type == 'alarm'
        ? Icons.alarm_rounded
        : a.type == 'timer'
            ? Icons.timer_outlined
            : Icons.event_rounded;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          Icon(icon, color: p.text),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.title,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                if (a.subtitle.isNotEmpty)
                  Text(a.subtitle, style: TextStyle(color: p.muted, fontSize: 14)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (a.done)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(Icons.check_circle_rounded, color: p.muted),
            )
          else
            Material(
              color: p.accent,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onAction == null ? null : () => onAction!(a),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  child: Text('Ajouter',
                      style: TextStyle(
                          color: p.onAccent, fontWeight: FontWeight.w600, fontSize: 14.5)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _captionOf(String c) {
    var t = c.trim();
    const marker = '[Image générée :';
    if (t.startsWith(marker)) t = t.substring(marker.length);
    if (t.endsWith(']')) t = t.substring(0, t.length - 1);
    return t.trim();
  }

  Widget _generatedImage(BuildContext context, AppPalette p, Attachment a) {
    final caption = _captionOf(message.content);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Stack(
            children: [
              GestureDetector(
                onTap: () async {
                  final r = await Navigator.of(context).push<String>(
                    MaterialPageRoute<String>(
                      builder: (_) => ImageViewerScreen(
                        attachment: a,
                        caption: caption,
                        editable: onImageEdit != null,
                      ),
                      fullscreenDialog: true,
                    ),
                  );
                  if (r != null) onImageEdit?.call(caption, r);
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Image.memory(a.bytes, fit: BoxFit.fitWidth, width: double.infinity),
                ),
              ),
              Positioned(
                right: 12,
                bottom: 12,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.45),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final ok = await BackgroundService.saveImage(
                          a.bytes, a.name, a.mimeType);
                      messenger.showSnackBar(SnackBar(
                        content: Text(ok
                            ? 'Image enregistrée dans la galerie (dossier Ulysse).'
                            : "Impossible d'enregistrer l'image."),
                      ));
                    },
                    child: const SizedBox(
                      width: 46,
                      height: 46,
                      child: Icon(Icons.download_rounded, color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _action(AppPalette p, IconData icon, String tooltip, VoidCallback onTap) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      iconSize: 19,
      icon: Icon(icon, color: p.muted),
      onPressed: onTap,
    );
  }

  // ----------------------------------------------------------- rendu du texte

  static final RegExp _langLine = RegExp(r'^[a-zA-Z0-9+#_-]{0,15}$');
  static final RegExp _urlRe = RegExp(r'https?://[^\s)\]]+');

  List<Widget> _blocks(BuildContext context, AppPalette p, String text, Color fg) {
    final widgets = <Widget>[];
    final parts = text.split('```');
    for (var i = 0; i < parts.length; i++) {
      var part = parts[i];
      if (i.isOdd) {
        var lang = '';
        final nl = part.indexOf('\n');
        if (nl != -1 && _langLine.hasMatch(part.substring(0, nl).trim())) {
          lang = part.substring(0, nl).trim();
          part = part.substring(nl + 1);
        }
        widgets.add(CodeBlock(code: part.trimRight(), language: lang));
      } else if (part.trim().isNotEmpty) {
        widgets.addAll(_textBlocks(context, p, part, fg));
      }
    }
    return widgets;
  }

  bool _isSeparator(String l) => RegExp(
          r'^\s*\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)*\|?\s*$')
      .hasMatch(l);

  List<String> _cells(String line) {
    var t = line.trim();
    if (t.startsWith('|')) t = t.substring(1);
    if (t.endsWith('|')) t = t.substring(0, t.length - 1);
    return t.split('|').map((c) => c.trim()).toList();
  }

  List<Widget> _textBlocks(BuildContext context, AppPalette p, String text, Color fg) {
    final lines = text.split('\n');
    final widgets = <Widget>[];
    final para = <String>[];

    void flush() {
      if (para.isEmpty) return;
      final t = para.join('\n').trim();
      para.clear();
      if (t.isEmpty) return;
      widgets.add(
        SelectableText.rich(
          TextSpan(
            style: AppFonts.content(context, size: 16.5, color: fg, height: 1.55),
            children: _inline(p, _cleanLines(t)),
          ),
        ),
      );
    }

    var i = 0;
    while (i < lines.length) {
      final trimmed = lines[i].trim();
      if (trimmed.startsWith('|') && i + 1 < lines.length && _isSeparator(lines[i + 1])) {
        flush();
        final rows = <List<String>>[_cells(trimmed)];
        i += 2;
        while (i < lines.length && lines[i].trim().startsWith('|')) {
          rows.add(_cells(lines[i]));
          i++;
        }
        widgets.add(_table(context, p, rows));
        continue;
      }
      if (trimmed.startsWith('>')) {
        flush();
        final q = <String>[];
        while (i < lines.length && lines[i].trim().startsWith('>')) {
          q.add(lines[i].trim().replaceFirst(RegExp(r'^>\s?'), ''));
          i++;
        }
        widgets.add(_quote(context, p, q.join('\n')));
        continue;
      }
      para.add(lines[i]);
      i++;
    }
    flush();
    return widgets;
  }

  Widget _table(BuildContext context, AppPalette p, List<List<String>> rows) {
    final cols = rows.fold<int>(0, (m, r) => r.length > m ? r.length : m);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.all(color: p.border, borderRadius: BorderRadius.circular(12)),
          children: [
            for (var r = 0; r < rows.length; r++)
              TableRow(
                decoration: r == 0 ? BoxDecoration(color: p.surfaceHigh) : null,
                children: [
                  for (var c = 0; c < cols; c++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 240),
                        child: Text(
                          c < rows[r].length ? rows[r][c] : '',
                          style: AppFonts.content(
                            context,
                            size: 14.5,
                            height: 1.35,
                            weight: r == 0 ? FontWeight.w700 : null,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _quote(BuildContext context, AppPalette p, String text) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.only(left: 14),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: p.border, width: 3)),
      ),
      child: SelectableText.rich(
        TextSpan(
          style: AppFonts.content(context, size: 16, color: p.muted, height: 1.5),
          children: _inline(p, text),
        ),
      ),
    );
  }

  String _cleanLines(String text) {
    return text.split('\n').map((line) {
      var s = line.replaceFirstMapped(
        RegExp(r'^(\s*)[\*\-]\s+'),
        (m) => '${m[1]}• ',
      );
      s = s.replaceFirstMapped(
        RegExp(r'^#{1,6}\s+(.*)$'),
        (m) => '**${m[1]}**',
      );
      return s;
    }).join('\n');
  }

  static final RegExp _inlineRe = RegExp(
    r'\*\*(.+?)\*\*|`([^`\n]+)`|\[([^\]]+)\]\((https?://[^)\s]+)\)|(https?://[^\s)\]]+)|(?<![\*\w])\*([^\*\n]+)\*(?!\*)',
  );

  List<InlineSpan> _inline(AppPalette p, String text) {
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in _inlineRe.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start)));
      }
      if (m.group(1) != null) {
        spans.add(TextSpan(
          text: m.group(1),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ));
      } else if (m.group(2) != null) {
        spans.add(TextSpan(
          text: m.group(2),
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 14,
            backgroundColor: p.surfaceHigh,
          ),
        ));
      } else if (m.group(3) != null) {
        spans.add(TextSpan(
          text: m.group(3),
          style: const TextStyle(decoration: TextDecoration.underline),
        ));
      } else if (m.group(5) != null) {
        var url = m.group(5)!;
        var tail = '';
        while (url.isNotEmpty && '.,;:!?'.contains(url[url.length - 1])) {
          tail = url[url.length - 1] + tail;
          url = url.substring(0, url.length - 1);
        }
        spans.add(TextSpan(
          text: url,
          style: const TextStyle(decoration: TextDecoration.underline),
        ));
        if (tail.isNotEmpty) spans.add(TextSpan(text: tail));
      } else if (m.group(6) != null) {
        spans.add(TextSpan(
          text: m.group(6),
          style: const TextStyle(fontStyle: FontStyle.italic),
        ));
      }
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return spans;
  }

  /// Pastilles cliquables pour les liens du message (hors blocs de code).
  List<Widget> _linkChips(AppPalette p, String content) {
    final noCode = content.replaceAll(RegExp(r'```[\s\S]*?```'), ' ');
    final known = message.sources.map((s) => s.url).toSet();
    final urls = <String>[];
    for (final m in _urlRe.allMatches(noCode)) {
      var u = m.group(0)!;
      while (u.isNotEmpty && '.,;:!?'.contains(u[u.length - 1])) {
        u = u.substring(0, u.length - 1);
      }
      if (!urls.contains(u) && !known.contains(u)) urls.add(u);
    }
    if (urls.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final u in urls.take(6))
              InkWell(
                borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                onTap: () async {
                  try {
                    await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
                  } catch (_) {}
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Favicon(domain: Uri.tryParse(u)?.host ?? '', size: 20),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 190),
                        child: Text(
                          (Uri.tryParse(u)?.host ?? u).replaceFirst('www.', ''),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13.5),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.open_in_new_rounded, size: 14, color: p.muted),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ];
  }
}
