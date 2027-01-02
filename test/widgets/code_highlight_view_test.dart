import 'package:alpha/widgets/code_highlight_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('Highlights supported language tokens with theme colors', (tester) async {
    await tester.pumpWidget(
      wrap(
        const CodeHighlightView(
          source: 'void main() { final x = "hi"; }',
          language: 'dart',
          theme: alphaCodeDarkTheme,
        ),
      ),
    );

    final richText = tester.widget<RichText>(find.byType(RichText));
    final root = richText.text as TextSpan;
    expect(root.toPlainText(), 'void main() { final x = "hi"; }');
    expect(root.style?.color, alphaCodeDarkTheme['root']?.color);
    expect(root.children, isNotEmpty);
  });

  testWidgets('Falls back safely to plaintext for unsupported language', (tester) async {
    await tester.pumpWidget(
      wrap(
        const CodeHighlightView(
          source: 'resource "null_resource" "demo" {}',
          language: 'hcl',
          theme: alphaCodeLightTheme,
        ),
      ),
    );

    final richText = tester.widget<RichText>(find.byType(RichText));
    final root = richText.text as TextSpan;
    expect(root.toPlainText(), 'resource "null_resource" "demo" {}');
    expect(root.style?.color, alphaCodeLightTheme['root']?.color);
  });

  testWidgets('Handles empty source cleanly without errors', (tester) async {
    await tester.pumpWidget(
      wrap(
        const CodeHighlightView(
          source: '',
          language: 'python',
          theme: alphaCodeDarkTheme,
        ),
      ),
    );

    final richText = tester.widget<RichText>(find.byType(RichText));
    expect((richText.text as TextSpan).toPlainText(), isEmpty);
  });
}
