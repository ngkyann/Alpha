import 'package:flutter/material.dart';
import 'package:highlight/highlight_core.dart' show Node, highlight;
import 'package:highlight/languages/bash.dart';
import 'package:highlight/languages/cpp.dart';
import 'package:highlight/languages/cs.dart';
import 'package:highlight/languages/css.dart';
import 'package:highlight/languages/dart.dart';
import 'package:highlight/languages/dockerfile.dart';
import 'package:highlight/languages/dos.dart';
import 'package:highlight/languages/go.dart';
import 'package:highlight/languages/java.dart';
import 'package:highlight/languages/javascript.dart';
import 'package:highlight/languages/json.dart';
import 'package:highlight/languages/kotlin.dart';
import 'package:highlight/languages/markdown.dart';
import 'package:highlight/languages/php.dart';
import 'package:highlight/languages/plaintext.dart';
import 'package:highlight/languages/powershell.dart';
import 'package:highlight/languages/python.dart';
import 'package:highlight/languages/ruby.dart';
import 'package:highlight/languages/rust.dart';
import 'package:highlight/languages/sql.dart';
import 'package:highlight/languages/swift.dart';
import 'package:highlight/languages/typescript.dart';
import 'package:highlight/languages/xml.dart';
import 'package:highlight/languages/yaml.dart';

bool _languagesRegistered = false;

const Set<String> _supportedLanguages = {
  'bash',
  'cpp',
  'cs',
  'css',
  'dart',
  'docker',
  'dockerfile',
  'dos',
  'go',
  'java',
  'javascript',
  'json',
  'kotlin',
  'markdown',
  'php',
  'plaintext',
  'powershell',
  'python',
  'ruby',
  'rust',
  'sql',
  'swift',
  'typescript',
  'xml',
  'yaml',
};

void _ensureLanguagesRegistered() {
  if (_languagesRegistered) return;
  _languagesRegistered = true;
  highlight.registerLanguages({
    'bash': bash,
    'cpp': cpp,
    'cs': cs,
    'css': css,
    'dart': dart,
    'docker': dockerfile,
    'dockerfile': dockerfile,
    'dos': dos,
    'go': go,
    'java': java,
    'javascript': javascript,
    'json': json,
    'kotlin': kotlin,
    'markdown': markdown,
    'php': php,
    'plaintext': plaintext,
    'powershell': powershell,
    'python': python,
    'ruby': ruby,
    'rust': rust,
    'sql': sql,
    'swift': swift,
    'typescript': typescript,
    'xml': xml,
    'yaml': yaml,
  });
}

/// Minimal Atom One Dark palette used by [CodeHighlightView].
const Map<String, TextStyle> alphaCodeDarkTheme = {
  'root': TextStyle(color: Color(0xffabb2bf), backgroundColor: Colors.transparent),
  'comment': TextStyle(color: Color(0xff5c6370), fontStyle: FontStyle.italic),
  'quote': TextStyle(color: Color(0xff5c6370), fontStyle: FontStyle.italic),
  'doctag': TextStyle(color: Color(0xffc678dd)),
  'keyword': TextStyle(color: Color(0xffc678dd)),
  'formula': TextStyle(color: Color(0xffc678dd)),
  'section': TextStyle(color: Color(0xffe06c75)),
  'name': TextStyle(color: Color(0xffe06c75)),
  'selector-tag': TextStyle(color: Color(0xffe06c75)),
  'deletion': TextStyle(color: Color(0xffe06c75)),
  'subst': TextStyle(color: Color(0xffe06c75)),
  'literal': TextStyle(color: Color(0xff56b6c2)),
  'string': TextStyle(color: Color(0xff98c379)),
  'regexp': TextStyle(color: Color(0xff98c379)),
  'addition': TextStyle(color: Color(0xff98c379)),
  'attribute': TextStyle(color: Color(0xff98c379)),
  'meta-string': TextStyle(color: Color(0xff98c379)),
  'built_in': TextStyle(color: Color(0xffe6c07b)),
  'class': TextStyle(color: Color(0xffe6c07b)),
  'attr': TextStyle(color: Color(0xffd19a66)),
  'variable': TextStyle(color: Color(0xffd19a66)),
  'template-variable': TextStyle(color: Color(0xffd19a66)),
  'type': TextStyle(color: Color(0xffd19a66)),
  'number': TextStyle(color: Color(0xffd19a66)),
  'symbol': TextStyle(color: Color(0xff61aeee)),
  'bullet': TextStyle(color: Color(0xff61aeee)),
  'link': TextStyle(color: Color(0xff61aeee), decoration: TextDecoration.underline),
  'meta': TextStyle(color: Color(0xff61aeee)),
  'selector-id': TextStyle(color: Color(0xff61aeee)),
  'title': TextStyle(color: Color(0xff61aeee)),
  'emphasis': TextStyle(fontStyle: FontStyle.italic),
  'strong': TextStyle(fontWeight: FontWeight.bold),
};

/// Minimal Atom One Light palette used by [CodeHighlightView].
const Map<String, TextStyle> alphaCodeLightTheme = {
  'root': TextStyle(color: Color(0xff383a42), backgroundColor: Colors.transparent),
  'comment': TextStyle(color: Color(0xffa0a1a7), fontStyle: FontStyle.italic),
  'quote': TextStyle(color: Color(0xffa0a1a7), fontStyle: FontStyle.italic),
  'doctag': TextStyle(color: Color(0xffa626a4)),
  'keyword': TextStyle(color: Color(0xffa626a4)),
  'formula': TextStyle(color: Color(0xffa626a4)),
  'section': TextStyle(color: Color(0xffe45649)),
  'name': TextStyle(color: Color(0xffe45649)),
  'selector-tag': TextStyle(color: Color(0xffe45649)),
  'deletion': TextStyle(color: Color(0xffe45649)),
  'subst': TextStyle(color: Color(0xffe45649)),
  'literal': TextStyle(color: Color(0xff0184bb)),
  'string': TextStyle(color: Color(0xff50a14f)),
  'regexp': TextStyle(color: Color(0xff50a14f)),
  'addition': TextStyle(color: Color(0xff50a14f)),
  'attribute': TextStyle(color: Color(0xff50a14f)),
  'meta-string': TextStyle(color: Color(0xff50a14f)),
  'built_in': TextStyle(color: Color(0xffc18401)),
  'class': TextStyle(color: Color(0xffc18401)),
  'attr': TextStyle(color: Color(0xff986801)),
  'variable': TextStyle(color: Color(0xff986801)),
  'template-variable': TextStyle(color: Color(0xff986801)),
  'type': TextStyle(color: Color(0xff986801)),
  'number': TextStyle(color: Color(0xff986801)),
  'symbol': TextStyle(color: Color(0xff4078f2)),
  'bullet': TextStyle(color: Color(0xff4078f2)),
  'link': TextStyle(color: Color(0xff4078f2), decoration: TextDecoration.underline),
  'meta': TextStyle(color: Color(0xff4078f2)),
  'selector-id': TextStyle(color: Color(0xff4078f2)),
  'title': TextStyle(color: Color(0xff4078f2)),
  'emphasis': TextStyle(fontStyle: FontStyle.italic),
  'strong': TextStyle(fontWeight: FontWeight.bold),
};

/// Lean syntax-highlighted code widget using `highlight_core` + only the
/// languages Alpha commonly encounters (avoids bundling ~165 unused grammars).
class CodeHighlightView extends StatelessWidget {
  final String source;
  final String language;
  final Map<String, TextStyle> theme;
  final TextStyle? textStyle;

  const CodeHighlightView({
    super.key,
    required this.source,
    required this.language,
    required this.theme,
    this.textStyle,
  });

  List<TextSpan> _convert(List<Node> nodes) {
    final spans = <TextSpan>[];
    void visit(Node node, List<TextSpan> out) {
      if (node.value != null) {
        out.add(
          node.className == null
              ? TextSpan(text: node.value)
              : TextSpan(text: node.value, style: theme[node.className!]),
        );
      } else if (node.children != null) {
        final childSpans = <TextSpan>[];
        for (final child in node.children!) {
          visit(child, childSpans);
        }
        out.add(TextSpan(children: childSpans, style: theme[node.className!]));
      }
    }

    for (final node in nodes) {
      visit(node, spans);
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    _ensureLanguagesRegistered();
    final safeLang = _supportedLanguages.contains(language)
        ? language
        : 'plaintext';
    final nodes = highlight.parse(source, language: safeLang).nodes ?? const [];
    final baseStyle = (theme['root'] ?? const TextStyle()).merge(textStyle);
    return RichText(
      text: TextSpan(style: baseStyle, children: _convert(nodes)),
    );
  }
}
