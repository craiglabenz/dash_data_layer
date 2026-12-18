import 'dart:async';

import 'package:data_layer/data_layer.dart';
import 'package:example/data/log_store.dart';
import 'package:example/ui/widgets/code_preview_panel.dart';
import 'package:example/ui/widgets/log_panel.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

/// Right-hand inspector sidebar containing two vertically stacked collapsible
/// containers, each internally housing its own scrollable [ListView]:
///
/// 1. Top: Live Dart Code preview (`buildGetItemsCode`) with a Copy button.
/// 2. Bottom: Live Operation & Retry Log (`OperationLogPanel`).
class InspectorSidebar extends StatefulWidget {
  const InspectorSidebar({
    super.key,
    required this.details,
    required this.logStore,
    this.showLeftBorder = true,
    this.initiallyCodeExpanded = true,
    this.initiallyLogsExpanded = true,
  });

  final RequestDetails details;
  final OperationLogStore logStore;
  final bool showLeftBorder;
  final bool initiallyCodeExpanded;
  final bool initiallyLogsExpanded;

  @override
  State<InspectorSidebar> createState() => _InspectorSidebarState();
}

class _InspectorSidebarState extends State<InspectorSidebar> {
  late bool _codeExpanded = widget.initiallyCodeExpanded;
  late bool _logsExpanded = widget.initiallyLogsExpanded;
  static const double _defaultCodeFraction = 0.38;
  static const double _minCodeFraction = 0.15;
  static const double _maxCodeFraction = 0.85;
  double _codeFraction = _defaultCodeFraction;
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

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.card,
        border: widget.showLeftBorder
            ? Border(left: BorderSide(color: scheme.border))
            : null,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bothExpanded = _codeExpanded && _logsExpanded;
          final codeFlex = bothExpanded ? (_codeFraction * 1000).round() : 1;
          final logsFlex = bothExpanded
              ? ((1 - _codeFraction) * 1000).round()
              : 1;
          // Approximate header + divider chrome height (~104px) so drag deltas
          // map 1:1 to vertical movement inside the available split area.
          final splitHeight = (constraints.maxHeight - 104).clamp(
            120.0,
            double.infinity,
          );

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Top collapsible container: Live Dart Code
              _CollapsibleSectionHeader(
                expanded: _codeExpanded,
                onToggle: () => setState(() => _codeExpanded = !_codeExpanded),
                icon: PhosphorIconsRegular.code,
                iconColor: scheme.primary,
                title: 'Live Dart Code',
                trailing: UnaRow(
                  gap: GapSize.xs,
                  mainAxisSize: MainAxisSize.min,
                  children: [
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
              if (_codeExpanded) ...[
                const UnaDivider(margin: EdgeInsets.zero),
                Expanded(
                  flex: codeFlex,
                  child: CodePreviewPanel(
                    details: widget.details,
                    showHeader: false,
                  ),
                ),
              ],

              if (bothExpanded)
                _VerticalResizeHandle(
                  onDragDelta: (dy) {
                    setState(() {
                      _codeFraction = (_codeFraction + dy / splitHeight).clamp(
                        _minCodeFraction,
                        _maxCodeFraction,
                      );
                    });
                  },
                  onDoubleTap: () {
                    setState(() => _codeFraction = _defaultCodeFraction);
                  },
                )
              else
                const UnaDivider(margin: EdgeInsets.zero),

              // 2. Bottom collapsible container: Operation & Retry Log
              ListenableBuilder(
                listenable: widget.logStore,
                builder: (context, _) {
                  final count = widget.logStore.entries.length;
                  return _CollapsibleSectionHeader(
                    expanded: _logsExpanded,
                    onToggle: () =>
                        setState(() => _logsExpanded = !_logsExpanded),
                    icon: PhosphorIconsRegular.terminal,
                    iconColor: scheme.foreground,
                    title: 'Operation & Retry Log ($count)',
                    trailing: UnaIconButton.ghost(
                      tooltip: 'Clear log',
                      semanticLabel: 'Clear log',
                      size: UnaButtonSize.sm,
                      icon: const PhosphorIcon(PhosphorIconsRegular.broom),
                      onPressed: count == 0 ? null : widget.logStore.clear,
                    ),
                  );
                },
              ),
              if (_logsExpanded) ...[
                const UnaDivider(margin: EdgeInsets.zero),
                Expanded(
                  flex: logsFlex,
                  child: OperationLogPanel(
                    logStore: widget.logStore,
                    showHeader: false,
                    showLeftBorder: false,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _CollapsibleSectionHeader extends StatelessWidget {
  const _CollapsibleSectionHeader({
    required this.expanded,
    required this.onToggle,
    required this.icon,
    required this.iconColor,
    required this.title,
    this.trailing,
  });

  final bool expanded;
  final VoidCallback onToggle;
  final IconData icon;
  final Color iconColor;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = UnaTheme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: UnaRow(
        gap: GapSize.xs,
        children: [
          Expanded(
            child: Semantics(
              button: true,
              toggled: expanded,
              label: '${expanded ? 'Collapse' : 'Expand'} $title',
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onToggle,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    child: UnaRow(
                      gap: GapSize.sm,
                      children: [
                        PhosphorIcon(
                          expanded
                              ? PhosphorIconsRegular.caretDown
                              : PhosphorIconsRegular.caretRight,
                          size: 14,
                          color: scheme.mutedForeground,
                        ),
                        PhosphorIcon(
                          icon,
                          size: 16,
                          color: iconColor,
                        ),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.small.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _VerticalResizeHandle extends StatefulWidget {
  const _VerticalResizeHandle({
    required this.onDragDelta,
    required this.onDoubleTap,
  });

  final ValueChanged<double> onDragDelta;
  final VoidCallback onDoubleTap;

  @override
  State<_VerticalResizeHandle> createState() => _VerticalResizeHandleState();
}

class _VerticalResizeHandleState extends State<_VerticalResizeHandle> {
  bool _hovered = false;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final scheme = UnaTheme.of(context).colorScheme;
    final active = _hovered || _dragging;

    return Semantics(
      label: 'Resize code and log panels',
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeRow,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          key: const ValueKey('sidebar-vertical-resize-handle'),
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (_) => setState(() => _dragging = true),
          onVerticalDragUpdate: (details) =>
              widget.onDragDelta(details.delta.dy),
          onVerticalDragEnd: (_) => setState(() => _dragging = false),
          onVerticalDragCancel: () => setState(() => _dragging = false),
          onDoubleTap: widget.onDoubleTap,
          child: SizedBox(
            height: 10,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: active ? 2 : 1,
                  color: active ? scheme.primary : scheme.border,
                ),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: active
                        ? scheme.primary
                        : scheme.mutedForeground.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
