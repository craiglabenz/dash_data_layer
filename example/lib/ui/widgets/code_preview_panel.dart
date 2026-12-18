import 'dart:async';

import 'package:data_layer/data_layer.dart';
import 'package:example/models/video_game.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

/// Generates idiomatic, minimal Dart 3.10 code for calling
/// `gameRepository.getItems(...)` or `gameRepository.getItemsAllowExpired(...)`
/// matching the supplied [RequestDetails].
///
/// Rules:
/// - Switches between `final games = await gameRepository.getItems(...)` and
///   `final (games, isStale) = await gameRepository.getItemsAllowExpired(...)`
///   based on `details.allowExpired == true`.
/// - Omits default arguments (`requestType == RequestType.global`, empty
///   filter, null pagination, null TTL) so only active options appear.
/// - Always emits `ttl: const Duration(...)` when `details.ttl != null`.
/// - Uses Dart 3.10 dot-shorthand (`.local`, `.rpg`, `.switchConsole`) for
///   enum values.
String buildGetItemsCode(RequestDetails details) {
  final allowExpired = details.allowExpired == true;
  final lhs = allowExpired ? 'final (games, isStale)' : 'final games';
  final method = allowExpired ? 'getItemsAllowExpired' : 'getItems';

  final detailArgs = <String>[];

  if (details.requestType != RequestType.global) {
    detailArgs.add('    requestType: .${details.requestType.name},');
  }

  final filter = details.filter;
  if (filter is GameFilter && !filter.isEmpty) {
    final filterArgs = <String>[];
    final title = filter.titleQuery?.trim();
    if (title != null && title.isNotEmpty) {
      filterArgs.add("      titleQuery: '${_escapeDartString(title)}',");
    }
    if (filter.genre != null) {
      filterArgs.add('      genre: .${filter.genre!.name},');
    }
    if (filter.platform != null) {
      filterArgs.add('      platform: .${filter.platform!.name},');
    }
    if (filter.minRating != null) {
      filterArgs.add('      minRating: ${filter.minRating},');
    }
    if (filterArgs.isNotEmpty) {
      detailArgs.add(
        '    filter: const GameFilter(\n'
        '${filterArgs.join('\n')}\n'
        '    ),',
      );
    }
  }

  final pagination = details.pagination;
  if (pagination != null && details.requestType != RequestType.allLocal) {
    detailArgs.add(
      '    pagination: Pagination.page(${pagination.page}, '
      'pageSize: ${pagination.pageSize}),',
    );
  }

  final ttl = details.ttl;
  if (ttl != null) {
    detailArgs.add('    ttl: ${_formatDuration(ttl)},');
  }

  if (detailArgs.isEmpty) {
    return '$lhs = await gameRepository.$method();';
  }

  return '$lhs = await gameRepository.$method(\n'
      '  details: RequestDetails(\n'
      '${detailArgs.join('\n')}\n'
      '  ),\n'
      ');';
}

String _formatDuration(Duration ttl) {
  if (ttl.inSeconds % 60 == 0 && ttl.inMinutes > 0) {
    return 'const Duration(minutes: ${ttl.inMinutes})';
  }
  return 'const Duration(seconds: ${ttl.inSeconds})';
}

String _escapeDartString(String input) {
  return input
      .replaceAll(r'\', r'\\')
      .replaceAll("'", r"\'")
      .replaceAll(r'$', r'\$')
      .replaceAll('\n', r'\n')
      .replaceAll('\r', r'\r')
      .replaceAll('\t', r'\t');
}

final _dartTokenPattern = RegExp(
  // 1: Line comment
  r'(?<comment>//[^\n]*)'
  // 2: Single-quoted string literal (supports escaped chars)
  r"|(?<string>'(?:\\.|[^'\\])*')"
  // 3: Keywords
  r'|(?<keyword>\b(?:final|await|const|true|false|null)\b)'
  // 4: Dot-shorthand enum value (e.g. .local, .rpg) preceded by non-identifier
  r'|(?<shorthand>(?<![a-zA-Z0-9_])\.[a-z][a-zA-Z0-9_]*\b)'
  // 5: PascalCase type / constructor names
  r'|(?<type>\b[A-Z][a-zA-Z0-9_]*\b)'
  // 6: Numeric literals
  r'|(?<number>\b\d+\b)'
  // 7: Method invocation after a dot (e.g. .getItems, .page)
  r'|(?<method>(?<=\.)[a-z][a-zA-Z0-9_]*(?=\s*\())'
  // 8: Named argument label (identifier followed by colon)
  r'|(?<param>\b[a-z][a-zA-Z0-9_]*(?=\s*:))'
  // 9: Punctuation
  r'|(?<punct>[()\[\]{},;:.=])',
);

/// Highlights a Dart code snippet into a theme-aware [TextSpan] using
/// [UnaThemeData] color tokens.
///
/// Guaranteed to preserve the exact source text (`span.toPlainText() == code`).
TextSpan highlightDartCode(String code, UnaThemeData theme) {
  final scheme = theme.colorScheme.background.computeLuminance() < 0.5
      ? ColorSchemes.iris.light
      : theme.colorScheme;
  final baseStyle = TextStyle(
    fontFamily: 'JetBrainsMono',
    fontFamilyFallback: const ['monospace'],
    fontSize: 12.5,
    height: 1.55,
    color: scheme.foreground,
  );

  final spans = <TextSpan>[];
  var cursor = 0;

  for (final match in _dartTokenPattern.allMatches(code)) {
    if (match.start > cursor) {
      spans.add(TextSpan(text: code.substring(cursor, match.start)));
    }

    final token = match.group(0)!;
    TextStyle? style;

    if (match.namedGroup('comment') != null) {
      style = TextStyle(
        color: scheme.mutedForeground,
        fontStyle: FontStyle.italic,
      );
    } else if (match.namedGroup('string') != null) {
      style = TextStyle(color: scheme.success);
    } else if (match.namedGroup('keyword') != null) {
      style = TextStyle(
        color: scheme.primary,
        fontWeight: FontWeight.w600,
      );
    } else if (match.namedGroup('shorthand') != null) {
      style = TextStyle(
        color: scheme.chart2,
        fontWeight: FontWeight.w500,
      );
    } else if (match.namedGroup('type') != null) {
      style = TextStyle(
        color: scheme.tint,
        fontWeight: FontWeight.w600,
      );
    } else if (match.namedGroup('number') != null) {
      style = TextStyle(color: scheme.warning);
    } else if (match.namedGroup('method') != null) {
      style = TextStyle(
        color: scheme.tint,
        fontWeight: FontWeight.w500,
      );
    } else if (match.namedGroup('param') != null) {
      style = TextStyle(color: scheme.foreground.withValues(alpha: 0.8));
    } else if (match.namedGroup('punct') != null) {
      style = TextStyle(color: scheme.mutedForeground);
    }

    spans.add(TextSpan(text: token, style: style));
    cursor = match.end;
  }

  if (cursor < code.length) {
    spans.add(TextSpan(text: code.substring(cursor)));
  }

  return TextSpan(style: baseStyle, children: spans);
}

/// Scrollable, syntax-highlighted Dart code preview panel for a [RequestDetails]
/// query, with an optional standalone header and Copy button.
class CodePreviewPanel extends StatefulWidget {
  const CodePreviewPanel({
    super.key,
    required this.details,
    this.showHeader = true,
  });

  final RequestDetails details;

  /// Whether to render the panel's own title bar and Copy button. Set to
  /// `false` when embedded inside a collapsible container that provides its own
  /// header bar.
  final bool showHeader;

  @override
  State<CodePreviewPanel> createState() => _CodePreviewPanelState();
}

class _CodePreviewPanelState extends State<CodePreviewPanel> {
  bool _copied = false;
  Timer? _copiedResetTimer;

  @override
  void dispose() {
    _copiedResetTimer?.cancel();
    super.dispose();
  }

  Future<void> _copyCode(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    _copiedResetTimer?.cancel();
    setState(() => _copied = true);
    UnaToaster.maybeOf(context)?.show(
      const UnaToast(
        variant: UnaToastVariant.success,
        title: Text('Copied Dart snippet'),
      ),
    );
    _copiedResetTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    final scheme = theme.colorScheme;
    final code = buildGetItemsCode(widget.details);
    final allowExpired = widget.details.allowExpired == true;

    final codeListView = Padding(
      padding: const EdgeInsets.all(10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFFFFFFF),
          borderRadius: theme.radii.md,
          border: Border.all(color: scheme.border),
        ),
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Text.rich(
                highlightDartCode(code, theme),
              ),
            ),
          ],
        ),
      ),
    );

    if (!widget.showHeader) {
      return codeListView;
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.card,
        border: Border(left: BorderSide(color: scheme.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 8),
            child: UnaRow(
              gap: GapSize.sm,
              children: [
                PhosphorIcon(
                  PhosphorIconsRegular.code,
                  size: 16,
                  color: scheme.primary,
                ),
                Expanded(
                  child: Text(
                    'Live Dart Code',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.small.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                UnaBadge.secondary(
                  child: Text(
                    allowExpired ? 'getItemsAllowExpired' : 'getItems',
                  ),
                ),
                UnaIconButton.ghost(
                  tooltip: _copied ? 'Copied!' : 'Copy Dart code',
                  semanticLabel: 'Copy Dart code',
                  size: UnaButtonSize.sm,
                  icon: PhosphorIcon(
                    _copied
                        ? PhosphorIconsRegular.check
                        : PhosphorIconsRegular.copy,
                    color: _copied ? scheme.success : null,
                  ),
                  onPressed: () => _copyCode(code),
                ),
              ],
            ),
          ),
          const UnaDivider(margin: EdgeInsets.zero),
          Expanded(child: codeListView),
        ],
      ),
    );
  }
}
