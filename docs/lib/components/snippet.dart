import 'dart:io';

import 'package:jaspr/server.dart';
import 'package:jaspr_content/components/code_block.dart';
import 'package:jaspr_content/jaspr_content.dart';
import 'package:syntax_highlight_lite/syntax_highlight_lite.dart' hide Color;

/// A `jaspr_content` custom component that replaces `<Snippet name="..." />`
/// placeholders in Markdown with statically analyzed Dart code extracted from
/// `// #docregion <name>` ... `// #enddocregion <name>` blocks in
/// `snippets/lib/*.dart`.
///
/// Fails the static site build immediately if a referenced snippet name does
/// not exist or if duplicate snippet names are declared.
class Snippet extends CustomComponent {
  Snippet({this.directory = 'snippets/lib'}) : super.base();

  final String directory;

  Map<String, String>? _snippets;
  HighlighterTheme? _theme;
  bool _highlighterInitialized = false;

  Map<String, String> _loadSnippets() {
    if (_snippets != null) return _snippets!;

    final dir = Directory(directory);
    if (!dir.existsSync()) {
      throw StateError(
        'Snippets directory not found at "${dir.absolute.path}".',
      );
    }

    final collected = <String, String>{};
    final startPattern = RegExp(r'^\s*//\s*#docregion\s+([a-zA-Z0-9_-]+)\s*$');
    final endPattern = RegExp(r'^\s*//\s*#enddocregion\s+([a-zA-Z0-9_-]+)\s*$');

    final files = dir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));

    for (final file in files) {
      final active = <String, List<String>>{};
      for (final line in file.readAsLinesSync()) {
        final startMatch = startPattern.firstMatch(line);
        if (startMatch != null) {
          final name = startMatch.group(1)!;
          if (collected.containsKey(name) || active.containsKey(name)) {
            throw StateError(
              'Duplicate snippet region "$name" found in ${file.path}.',
            );
          }
          active[name] = <String>[];
          continue;
        }

        final endMatch = endPattern.firstMatch(line);
        if (endMatch != null) {
          final name = endMatch.group(1)!;
          final lines = active.remove(name);
          if (lines == null) {
            throw StateError(
              'Unexpected #enddocregion "$name" without matching #docregion '
              'in ${file.path}.',
            );
          }
          collected[name] = _dedent(lines);
          continue;
        }

        for (final buffer in active.values) {
          buffer.add(line);
        }
      }

      if (active.isNotEmpty) {
        throw StateError(
          'Unclosed #docregion(s) ${active.keys.join(', ')} in ${file.path}.',
        );
      }
    }

    _snippets = collected;
    return collected;
  }

  static String _dedent(List<String> lines) {
    final trimmed = List<String>.from(lines);
    while (trimmed.isNotEmpty && trimmed.first.trim().isEmpty) {
      trimmed.removeAt(0);
    }
    while (trimmed.isNotEmpty && trimmed.last.trim().isEmpty) {
      trimmed.removeLast();
    }
    if (trimmed.isEmpty) return '';

    int? minIndent;
    for (final line in trimmed) {
      if (line.trim().isEmpty) continue;
      final indent = line.length - line.trimLeft().length;
      if (minIndent == null || indent < minIndent) {
        minIndent = indent;
      }
    }

    final strip = minIndent ?? 0;
    return trimmed
        .map((line) => line.length >= strip ? line.substring(strip) : line)
        .join('\n');
  }

  @override
  Component? create(Node node, NodesBuilder builder) {
    if (node case ElementNode(tag: 'Snippet', :final attributes)) {
      final name = attributes['name'];
      if (name == null || name.isEmpty) {
        throw StateError('<Snippet /> requires a non-empty "name" attribute.');
      }

      final snippets = _loadSnippets();
      final source = snippets[name];
      if (source == null) {
        throw StateError(
          'Unknown snippet "$name". Available snippets: '
          '${(snippets.keys.toList()..sort()).join(', ')}',
        );
      }

      if (!_highlighterInitialized) {
        Highlighter.initialize(['dart']);
        _highlighterInitialized = true;
      }

      return AsyncBuilder(
        builder: (context) async {
          final highlighter = Highlighter(
            language: 'dart',
            theme: _theme ??= await HighlighterTheme.loadDarkTheme(),
          );
          return CodeBlock.from(source: source, highlighter: highlighter);
        },
      );
    }
    return null;
  }
}
