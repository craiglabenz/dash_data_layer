import 'package:example/data/searchable_sources.dart';
import 'package:flutter/widgets.dart';
import 'package:una/una.dart';

/// Visualizes a cached record's remaining TTL as a compact countdown label
/// and [UnaProgressBar].
class TtlIndicator extends StatelessWidget {
  const TtlIndicator({
    super.key,
    required this.entry,
    required this.now,
    this.labelPrefix = 'TTL',
  });

  final CacheTtlEntry? entry;
  final DateTime now;
  final String labelPrefix;

  static String formatDuration(Duration d) {
    if (d.inSeconds <= 0) return '0s';
    final minutes = d.inMinutes;
    final seconds = d.inSeconds % 60;
    if (minutes > 0) {
      return '${minutes}m ${seconds.toString().padLeft(2, '0')}s';
    }
    return '${seconds}s';
  }

  @override
  Widget build(BuildContext context) {
    final e = entry;
    if (e == null) return const SizedBox.shrink();

    final theme = UnaTheme.of(context);
    final scheme = theme.colorScheme;

    if (e.ttl == null) {
      return UnaRow(
        gap: GapSize.xs,
        mainAxisSize: MainAxisSize.min,
        children: [
          PhosphorIcon(
            PhosphorIconsRegular.infinity,
            size: 12,
            color: scheme.mutedForeground,
          ),
          Text(
            '$labelPrefix: ∞ (no expiry)',
            style: theme.textTheme.caption.copyWith(
              color: scheme.mutedForeground,
            ),
          ),
        ],
      );
    }

    final isExpired = e.isExpiredAt(now);
    final remaining = e.remainingAt(now) ?? Duration.zero;
    final progress = e.progressAt(now) ?? 0.0;

    final Color color;
    if (isExpired) {
      color = scheme.destructive;
    } else if (progress <= 0.25 || remaining.inSeconds <= 10) {
      color = scheme.warning;
    } else {
      color = scheme.success;
    }

    return UnaColumn(
      gap: GapSize.xs,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        UnaRow(
          gap: GapSize.xs,
          children: [
            PhosphorIcon(
              isExpired
                  ? PhosphorIconsRegular.clockCountdown
                  : PhosphorIconsRegular.timer,
              size: 12,
              color: color,
            ),
            Expanded(
              child: Text(
                isExpired
                    ? '$labelPrefix: EXPIRED'
                    : '$labelPrefix: ${formatDuration(remaining)} / '
                          '${formatDuration(e.ttl!)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.caption.copyWith(
                  fontWeight: FontWeight.w600,
                  fontFamily: 'monospace',
                  color: color,
                ),
              ),
            ),
          ],
        ),
        UnaProgressBar(
          value: isExpired ? 1.0 : progress,
          height: 4,
          color: color,
          trackColor: color.withValues(alpha: 0.16),
        ),
      ],
    );
  }
}
