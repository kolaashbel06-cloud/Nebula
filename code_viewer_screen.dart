import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nebula/core/app_theme.dart';
import 'package:nebula/core/syntax_highlighter.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Code en plein écran : onglet Code, et onglet Aperçu pour le HTML / SVG.
class CodeViewerScreen extends StatefulWidget {
  const CodeViewerScreen({super.key, required this.code, required this.language});

  final String code;
  final String language;

  @override
  State<CodeViewerScreen> createState() => _CodeViewerScreenState();
}

class _CodeViewerScreenState extends State<CodeViewerScreen> {
  bool _preview = false;
  WebViewController? _web;

  bool get _canPreview {
    final l = SyntaxHighlighter.normalize(widget.language);
    return l == 'html' || widget.language.toLowerCase() == 'svg';
  }

  String get _html {
    final c = widget.code;
    if (widget.language.toLowerCase() == 'svg') {
      return '<html><head><meta name="viewport" content="width=device-width,initial-scale=1"></head>'
          '<body style="margin:0;display:flex;align-items:center;justify-content:center;min-height:100vh">$c</body></html>';
    }
    if (c.toLowerCase().contains('<html') || c.toLowerCase().contains('<!doctype')) return c;
    return '<html><head><meta name="viewport" content="width=device-width,initial-scale=1"></head><body>$c</body></html>';
  }

  void _showPreview() {
    _web ??= WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..loadHtmlString(_html);
    setState(() => _preview = true);
  }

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

  Widget _tab(AppPalette p, String label, bool selected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? p.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(AppTheme.pillRadius),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? p.text : p.muted,
            fontSize: 16,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  _round(p, Icons.close_rounded, () => Navigator.of(context).pop()),
                  const Spacer(),
                  if (_canPreview)
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: p.surfaceHigh,
                        borderRadius: BorderRadius.circular(AppTheme.pillRadius),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _tab(p, 'Code', !_preview, () => setState(() => _preview = false)),
                          _tab(p, 'Aperçu', _preview, _showPreview),
                        ],
                      ),
                    ),
                  const Spacer(),
                  _round(p, Icons.copy_rounded, () {
                    Clipboard.setData(ClipboardData(text: widget.code));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Copié'), duration: Duration(seconds: 1)),
                    );
                  }),
                ],
              ),
            ),
            Expanded(
              child: _preview && _web != null
                  ? ClipRRect(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                      child: WebViewWidget(controller: _web!),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                      child: SizedBox(
                        width: double.infinity,
                        child: SelectableText.rich(
                          SyntaxHighlighter.highlight(
                              widget.code, widget.language, p, dark),
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13.5,
                            height: 1.5,
                            color: p.text,
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
