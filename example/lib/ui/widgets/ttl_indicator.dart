import 'package:example/data/searchable_sources.dart';
import 'package:flutter/material.dart';

/// Visualizes a cached record's remaining TTL as a compact countdown label
/// and progress bar.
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

    if (e.ttl == null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.all_inclusive,
            size: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 4),
          Text(
            '$labelPrefix: ∞ (no expiry)',
            style: TextStyle(
              fontSize: 10,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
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
      color = Colors.redAccent;
    } else if (progress <= 0.25 || remaining.inSeconds <= 10) {
      color = Colors.orange.shade700;
    } else {
      color = Colors.green.shade700;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              isExpired ? Icons.timer_off_outlined : Icons.timer_outlined,
              size: 12,
              color: color,
            ),
            const SizedBox(width: 4),
            Text(
              isExpired
                  ? '$labelPrefix: EXPIRED'
                  : '$labelPrefix: ${formatDuration(remaining)} / '
                        '${formatDuration(e.ttl!)}',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                fontFamily: 'monospace',
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: isExpired ? 1.0 : progress,
            minHeight: 3,
            backgroundColor: color.withValues(alpha: 0.15),
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
