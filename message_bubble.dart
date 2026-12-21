import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/attachment_model.dart';
import 'package:nebula/models/message_model.dart';
import 'package:nebula/widgets/typing_indicator.dart';

/// Bulle de message avec un mini rendu Markdown (gras, code, listes).
class MessageBubble extends StatelessWidget {
  const MessageBubble({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final maxWidth = MediaQuery.of(context).size.width * 0.84;
    final fg = isUser
        ? NebulaColors.indigo
        : (message.isError ? NebulaColors.danger : NebulaColors.text);
    final bg = isUser ? NebulaColors.lilac : NebulaColors.lilacA(0.10);
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(22),
      topRight: const Radius.circular(22),
      bottomLeft: Radius.circular(isUser ? 22 : 6),
      bottomRight: Radius.circular(isUser ? 6 : 22),
    );

    final waiting = !isUser && message.content.isEmpty;
    final canCopy = !isUser && !message.isError && message.content.isNotEmpty;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        constraints: BoxConstraints(maxWidth: maxWidth),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: radius,
          border: isUser ? null : Border.all(color: NebulaColors.lilacA(0.18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            ...message.attachments.map((a) => _attachmentView(a, fg)),
            if (waiting)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: TypingIndicator(),
              )
            else
              ..._blocks(message.content, fg),
            if (canCopy)
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Copier',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  iconSize: 16,
                  icon: Icon(Icons.copy_rounded, color: NebulaColors.lilacA(0.7)),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: message.content));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Copié'),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _attachmentView(Attachment a, Color fg) {
    Widget pill() => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: NebulaColors.indigoA(0.25),
            borderRadius: BorderRadius.circular(AppTheme.pillRadius),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.attach_file_rounded, size: 16, color: fg),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  a.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: fg, fontSize: 13),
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

  List<Widget> _blocks(String text, Color fg) {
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
              color: NebulaColors.indigoA(0.75),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: NebulaColors.lilacA(0.2)),
            ),
            child: SelectableText(
              part.trimRight(),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                height: 1.4,
                color: NebulaColors.text,
              ),
            ),
          ),
        );
      } else if (part.trim().isNotEmpty) {
        widgets.add(
          SelectableText.rich(
            TextSpan(
              style: TextStyle(color: fg, fontSize: 15.5, height: 1.45),
              children: _inline(_cleanLines(part.trim())),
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

  List<InlineSpan> _inline(String text) {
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
            backgroundColor: NebulaColors.indigoA(0.55),
          ),
        ));
      }
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return spans;
  }
}
