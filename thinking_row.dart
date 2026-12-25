import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/models/message_model.dart';
import 'package:nebula/widgets/typing_indicator.dart';

/// Ligne « réflexion » au-dessus de la réponse : étape en cours puis détail dépliable.
class ThinkingRow extends StatefulWidget {
  const ThinkingRow({super.key, required this.message, required this.live});

  final ChatMessage message;

  /// Vrai tant que la réponse n'a pas commencé à s'écrire.
  final bool live;

  @override
  State<ThinkingRow> createState() => _ThinkingRowState();
}

class _ThinkingRowState extends State<ThinkingRow> {
  bool _open = false;

  bool get _hasDetails =>
      widget.message.thinking.trim().isNotEmpty || widget.message.steps.isNotEmpty;

  String _title() {
    final m = widget.message;
    if (widget.live && m.status != null) return m.status!;
    final t = m.thinking.trim();
    if (t.isNotEmpty) {
      final first = t
          .split('\n')
          .first
          .replaceAll(RegExp(r'[*_#>"«»]'), '')
          .trim();
      if (first.length > 3) return first;
    }
    if (m.steps.isNotEmpty) return m.steps.last;
    return 'Réflexion';
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final m = widget.message;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: _hasDetails ? () => setState(() => _open = !_open) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                if (widget.live)
                  const TypingIndicator()
                else
                  Icon(Icons.schedule_rounded, size: 21, color: p.muted),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    _title(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: p.muted, fontSize: 16),
                  ),
                ),
                if (_hasDetails) ...[
                  const SizedBox(width: 6),
                  AnimatedRotation(
                    turns: _open ? 0.25 : 0,
                    duration: const Duration(milliseconds: 160),
                    child: Icon(Icons.chevron_right_rounded, size: 22, color: p.muted),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (_open && _hasDetails)
          Container(
            margin: const EdgeInsets.only(left: 8, top: 2, bottom: 10),
            padding: const EdgeInsets.only(left: 14),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: p.border, width: 2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final s in m.steps)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(Icons.public_rounded, size: 16, color: p.muted),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(s,
                              style: TextStyle(color: p.muted, fontSize: 14.5, height: 1.4)),
                        ),
                      ],
                    ),
                  ),
                if (m.thinking.trim().isNotEmpty)
                  Text(
                    m.thinking.trim(),
                    style: AppFonts.content(context, size: 15, color: p.muted, height: 1.5),
                  ),
                if (!widget.live && (m.thinkSeconds ?? 0) >= 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Réfléchi pendant ${m.thinkSeconds} s',
                        style: TextStyle(color: p.muted, fontSize: 13)),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
