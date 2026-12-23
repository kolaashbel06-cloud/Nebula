import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:nebula/models/attachment_model.dart';
import 'package:nebula/models/message_model.dart';
import 'package:nebula/models/search_result_model.dart';
import 'package:nebula/widgets/typing_indicator.dart';

/// Message de l'utilisateur (bulle) ou de Ulysse (texte libre, avec actions).
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    this.streaming = false,
    this.onRegenerate,
  });

  final ChatMessage message;
  final bool streaming;
  final VoidCallback? onRegenerate;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return message.isUser ? _user(context, p) : _assistant(context, p);
  }

  Widget _user(BuildContext context, AppPalette p) {
    final maxWidth = MediaQuery.of(context).size.width * 0.84;
    return Align(
      alignment: Alignment.centerRight,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: EdgeInsets.only(top: 8, bottom: message.pendingSend ? 4 : 8),
            constraints: BoxConstraints(maxWidth: maxWidth),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: p.surfaceHigh,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ...message.attachments.map((a) => _attachmentView(a, p)),
                if (message.content.isNotEmpty)
                  SelectableText(
                    message.content,
                    style: AppFonts.content(context, size: 16),
                  ),
              ],
            ),
          ),
          if (message.pendingSend)
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 6),
              child: Text(
                'Envoi…',
                style: TextStyle(color: p.muted, fontSize: 12.5),
              ),
            ),
        ],
      ),
    );
  }

  Widget _assistant(BuildContext context, AppPalette p) {
    final waiting = message.content.isEmpty;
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
                  Text(
                    message.status!,
                    style: TextStyle(color: p.muted, fontSize: 14),
                  ),
                ],
              ],
            ),
          )
        else
          ..._blocks(context, p, message.content, fg),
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
                _action(p, Icons.copy_rounded, 'Copier', () {
                  Clipboard.setData(ClipboardData(text: message.content));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Copié'),
                      duration: Duration(seconds: 1),
                    ),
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
            Text('${index + 1}',
                style: TextStyle(color: p.muted, fontSize: 12.5)),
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

  Widget _attachmentView(Attachment a, AppPalette p) {
    Widget pill() => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(AppTheme.pillRadius),
            border: Border.all(color: p.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.insert_drive_file_outlined, size: 16, color: p.muted),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  a.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.text, fontSize: 13),
                ),
              ),
            ],
          ),
        );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: a.isImage
          ? ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.memory(
                a.bytes,
                height: 150,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => pill(),
              ),
            )
          : pill(),
    );
  }

  static final RegExp _langLine = RegExp(r'^[a-zA-Z0-9+#_-]{0,15}$');

  List<Widget> _blocks(BuildContext context, AppPalette p, String text, Color fg) {
    final widgets = <Widget>[];
    final parts = text.split('```');
    for (var i = 0; i < parts.length; i++) {
      var part = parts[i];
      if (i.isOdd) {
        final nl = part.indexOf('\n');
        if (nl != -1 && _langLine.hasMatch(part.substring(0, nl).trim())) {
          part = part.substring(nl + 1);
        }
        widgets.add(
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.surfaceHigh,
              borderRadius: BorderRadius.circular(14),
            ),
            child: SelectableText(
              part.trimRight(),
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                height: 1.4,
                color: p.text,
              ),
            ),
          ),
        );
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
