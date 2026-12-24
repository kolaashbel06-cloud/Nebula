import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/core/syntax_highlighter.dart';
import 'package:nebula/screens/code_viewer_screen.dart';

/// Bloc de code : en-tête (langage, copier, agrandir), aperçu coloré, ouverture plein écran.
class CodeBlock extends StatelessWidget {
  const CodeBlock({super.key, required this.code, required this.language});

  final String code;
  final String language;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final label = language.isEmpty
        ? 'Code'
        : (language.length > 12 ? language.substring(0, 12) : language).toUpperCase();
    final long = '\n'.allMatches(code).length > 9;

    void open() {
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => CodeViewerScreen(code: code, language: language),
        fullscreenDialog: true,
      ));
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p.surfaceHigh,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 0),
            child: Row(
              children: [
                Icon(Icons.code_rounded, size: 20, color: p.muted),
                const SizedBox(width: 8),
                Text(label,
                    style: TextStyle(
                        color: p.muted, fontSize: 14, fontWeight: FontWeight.w500)),
                const Spacer(),
                IconButton(
                  tooltip: 'Copier',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.copy_rounded, size: 20, color: p.text),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: code));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Copié'), duration: Duration(seconds: 1)),
                    );
                  },
                ),
                IconButton(
                  tooltip: 'Agrandir',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.open_in_full_rounded, size: 20, color: p.text),
                  onPressed: open,
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: open,
            behavior: HitTestBehavior.opaque,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 230),
              child: Stack(
                children: [
                  SingleChildScrollView(
                    physics: const NeverScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: Text.rich(
                        SyntaxHighlighter.highlight(code, language, p, dark),
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                          height: 1.45,
                          color: p.text,
                        ),
                      ),
                    ),
                  ),
                  if (long)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 48,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                p.surfaceHigh.withValues(alpha: 0),
                                p.surfaceHigh,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
