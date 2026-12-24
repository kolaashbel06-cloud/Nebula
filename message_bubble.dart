import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nebula/core/app_state.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/attachment_model.dart';
import 'package:nebula/models/message_model.dart';
import 'package:nebula/models/search_result_model.dart';
import 'package:nebula/screens/image_viewer_screen.dart';
import 'package:nebula/services/background_service.dart';
import 'package:nebula/widgets/attachment_tile.dart';
import 'package:nebula/widgets/code_block.dart';
import 'package:nebula/widgets/typing_indicator.dart';
import 'package:url_launcher/url_launcher.dart';

/// Message de l'utilisateur (bulle) ou d'Ulysse (texte libre, code, images, actions).
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    this.streaming = false,
    this.onRegenerate,
    this.onEdit,
  });

  final ChatMessage message;
  final bool streaming;
  final VoidCallback? onRegenerate;
  final VoidCallback? onEdit;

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
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const TypingIndicator(),
                if (message.status != null) ...[
                  const SizedBox(width: 10),
                  Text(message.status!, style: TextStyle(color: p.muted, fontSize: 14)),
                ],
              ],
            ),
          )
        else ...[
          for (final a in message.attachments)
            if (a.isImage) _generatedImage(context, p, a),
          if (message.content.isNotEmpty) ..._blocks(context, p, message.content, fg),
        ],
        if (!waiting && message.sources.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < message.sources.length; i++)
                  _sourcePill(p, i, message.sources[i]),
              ],
            ),
          ),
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
            child: Row(
              children: [
                if (message.content.isNotEmpty)
                  _action(p, Icons.copy_rounded, 'Copier', () {
                    Clipboard.setData(ClipboardData(text: message.content));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Copié'), duration: Duration(seconds: 1)),
                    );
                  }),
                if (onRegenerate != null)
                  _action(p, Icons.refresh_rounded, 'Régénérer', onRegenerate!),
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

  Widget _generatedImage(BuildContext context, AppPalette p, Attachment a) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => ImageViewerScreen(attachment: a),
              fullscreenDialog: true,
            )),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Image.memory(a.bytes, fit: BoxFit.fitWidth, width: double.infinity),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sourcePill(AppPalette p, int index, SearchResult r) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppTheme.pillRadius),
      onTap: () async {
        try {
          await launchUrl(Uri.parse(r.url), mode: LaunchMode.externalApplication);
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
            Text('${index + 1}', style: TextStyle(color: p.muted, fontSize: 12.5)),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 160),
              child: Text(
                r.domain.isEmpty ? r.title : r.domain,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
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

  static final RegExp _langLine = RegExp(r'^[a-zA-Z0-9+#_-]{0,15}$');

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
        widgets.add(
          SelectableText.rich(
            TextSpan(
              style: AppFonts.content(context, size: 16.5, color: fg, height: 1.55),
              children: _inline(p, _cleanLines(part.trim())),
            ),
          ),
        );
      }
    }
    return widgets;
  }

  String _cleanLines(String text) {
    return text.split('\n').map((line) {
      var s = line.replaceFirst(RegExp(r'^\s*[\*\-]\s+'), '• ');
      s = s.replaceFirstMapped(
        RegExp(r'^#{1,6}\s+(.*)$'),
        (m) => '**${m[1]}**',
      );
      return s;
    }).join('\n');
  }

  List<InlineSpan> _inline(AppPalette p, String text) {
    final spans = <InlineSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*|`([^`\n]+)`');
    var last = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start)));
      }
      if (m.group(1) != null) {
        spans.add(TextSpan(
          text: m.group(1),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ));
      } else {
        spans.add(TextSpan(
          text: m.group(2),
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 14,
            backgroundColor: p.surfaceHigh,
          ),
        ));
      }
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return spans;
  }
}
