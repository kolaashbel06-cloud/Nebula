import 'package:flutter/material.dart';
import 'package:nebula/core/app_theme.dart';

/// Coloration syntaxique légère pour les blocs de code.
class SyntaxHighlighter {
  static const Set<String> _js = {
    'break', 'case', 'catch', 'class', 'const', 'continue', 'default', 'delete',
    'do', 'else', 'export', 'extends', 'finally', 'for', 'function', 'if',
    'import', 'in', 'instanceof', 'let', 'new', 'of', 'return', 'static',
    'super', 'switch', 'this', 'throw', 'try', 'typeof', 'var', 'void', 'while',
    'with', 'yield', 'async', 'await', 'true', 'false', 'null', 'undefined',
    'from', 'interface', 'type', 'enum',
  };
  static const Set<String> _python = {
    'and', 'as', 'assert', 'async', 'await', 'break', 'class', 'continue',
    'def', 'del', 'elif', 'else', 'except', 'finally', 'for', 'from', 'global',
    'if', 'import', 'in', 'is', 'lambda', 'None', 'nonlocal', 'not', 'or',
    'pass', 'raise', 'return', 'try', 'while', 'with', 'yield', 'True', 'False',
    'self', 'print',
  };
  static const Set<String> _dart = {
    'abstract', 'as', 'assert', 'async', 'await', 'break', 'case', 'catch',
    'class', 'const', 'continue', 'default', 'do', 'else', 'enum', 'extends',
    'false', 'final', 'finally', 'for', 'Function', 'if', 'implements',
    'import', 'in', 'is', 'late', 'library', 'mixin', 'new', 'null', 'on',
    'required', 'rethrow', 'return', 'static', 'super', 'switch', 'this',
    'throw', 'true', 'try', 'typedef', 'var', 'void', 'while', 'with', 'yield',
    'String', 'int', 'double', 'bool', 'List', 'Map', 'Future', 'Widget',
  };
  static const Set<String> _c = {
    'if', 'else', 'for', 'while', 'do', 'switch', 'case', 'break', 'continue',
    'return', 'class', 'struct', 'enum', 'public', 'private', 'protected',
    'static', 'final', 'const', 'void', 'int', 'long', 'double', 'float',
    'char', 'bool', 'boolean', 'string', 'new', 'null', 'true', 'false', 'this',
    'import', 'package', 'using', 'namespace', 'include', 'fun', 'val', 'var',
    'def', 'interface', 'extends', 'implements', 'try', 'catch', 'throw',
    'throws', 'let', 'func', 'fn', 'mut', 'impl', 'use', 'pub', 'match',
    'override', 'abstract', 'object', 'data', 'when', 'in', 'is', 'as',
  };
  static const Set<String> _sql = {
    'select', 'from', 'where', 'insert', 'into', 'values', 'update', 'set',
    'delete', 'create', 'table', 'alter', 'drop', 'join', 'left', 'right',
    'inner', 'outer', 'on', 'group', 'by', 'order', 'having', 'limit', 'and',
    'or', 'not', 'null', 'primary', 'key', 'references', 'default', 'as',
    'distinct', 'count', 'index', 'unique', 'policy', 'using', 'check',
  };
  static const Set<String> _sh = {
    'if', 'then', 'else', 'fi', 'for', 'do', 'done', 'while', 'case', 'esac',
    'function', 'echo', 'cd', 'ls', 'cp', 'mv', 'rm', 'mkdir', 'export',
    'source', 'sudo', 'git', 'npm', 'pip', 'flutter', 'dart',
  };
  static const Set<String> _literal = {'true', 'false', 'null'};

  static String normalize(String lang) {
    final l = lang.toLowerCase().trim();
    switch (l) {
      case 'js':
      case 'javascript':
      case 'ts':
      case 'typescript':
      case 'jsx':
      case 'tsx':
        return 'js';
      case 'py':
      case 'python':
        return 'python';
      case 'dart':
        return 'dart';
      case 'html':
      case 'xml':
      case 'svg':
      case 'vue':
        return 'html';
      case 'css':
      case 'scss':
        return 'css';
      case 'sh':
      case 'bash':
      case 'shell':
      case 'zsh':
        return 'sh';
      case 'sql':
        return 'sql';
      case 'json':
      case 'yaml':
      case 'yml':
        return 'json';
      case 'java':
      case 'kotlin':
      case 'kt':
      case 'swift':
      case 'c':
      case 'cpp':
      case 'c++':
      case 'cs':
      case 'csharp':
      case 'go':
      case 'rust':
      case 'rs':
      case 'php':
        return 'c';
      default:
        return l;
    }
  }

  static Set<String> _keywords(String lang) {
    switch (lang) {
      case 'js':
        return _js;
      case 'python':
        return _python;
      case 'dart':
        return _dart;
      case 'c':
        return _c;
      case 'sql':
        return _sql;
      case 'sh':
        return _sh;
      case 'json':
        return _literal;
      default:
        return const {};
    }
  }

  static final Map<String, RegExp> _cache = {};

  static RegExp _regex(String lang) {
    return _cache.putIfAbsent(lang, () {
      final comments = <String>[];
      if (lang == 'html') {
        comments.add(r'<!--[\s\S]*?-->');
      } else if (lang == 'css') {
        comments.add(r'/\*[\s\S]*?\*/');
      } else if (lang == 'python' || lang == 'sh' || lang == 'json') {
        comments.add(r'#[^\n]*');
      } else if (lang == 'sql') {
        comments.add(r'--[^\n]*');
        comments.add(r'/\*[\s\S]*?\*/');
      } else {
        comments.add(r'//[^\n]*');
        comments.add(r'/\*[\s\S]*?\*/');
      }
      final tag = lang == 'html' ? r'</?[A-Za-z][\w:-]*|/?>' : r'(?!x)x';
      return RegExp(
        '(?<comment>${comments.join('|')})'
        r'''|(?<string>"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|`(?:\\.|[^`\\])*`)'''
        '|(?<tag>$tag)'
        r'|(?<number>\b\d+(?:\.\d+)?\b)'
        r'|(?<word>[A-Za-z_$][\w$]*)',
      );
    });
  }

  static TextSpan highlight(String code, String language, AppPalette p, bool dark) {
    final lang = normalize(language);
    final keywords = _keywords(lang);
    final caseInsensitive = lang == 'sql';
    final cKeyword = dark ? const Color(0xFFC792EA) : const Color(0xFF8E24AA);
    final cString = dark ? const Color(0xFFC3E88D) : const Color(0xFF2E7D32);
    final cNumber = dark ? const Color(0xFFF78C6C) : const Color(0xFFE65100);
    final cTag = dark ? const Color(0xFF82AAFF) : const Color(0xFF1565C0);
    final cComment = p.muted;

    final spans = <TextSpan>[];
    var last = 0;
    for (final m in _regex(lang).allMatches(code)) {
      if (m.start > last) spans.add(TextSpan(text: code.substring(last, m.start)));
      final text = m.group(0)!;
      if (m.namedGroup('comment') != null) {
        spans.add(TextSpan(
          text: text,
          style: TextStyle(color: cComment, fontStyle: FontStyle.italic),
        ));
      } else if (m.namedGroup('string') != null) {
        spans.add(TextSpan(text: text, style: TextStyle(color: cString)));
      } else if (m.namedGroup('tag') != null) {
        spans.add(TextSpan(text: text, style: TextStyle(color: cTag)));
      } else if (m.namedGroup('number') != null) {
        spans.add(TextSpan(text: text, style: TextStyle(color: cNumber)));
      } else {
        final w = caseInsensitive ? text.toLowerCase() : text;
        spans.add(keywords.contains(w)
            ? TextSpan(text: text, style: TextStyle(color: cKeyword))
            : TextSpan(text: text));
      }
      last = m.end;
    }
    if (last < code.length) spans.add(TextSpan(text: code.substring(last)));
    return TextSpan(children: spans);
  }
}
