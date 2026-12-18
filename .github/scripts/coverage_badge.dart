import 'dart:convert';
import 'dart:io';

const _ignoredSuffixes = ['.g.dart', '.freezed.dart'];

/// Parse a Dart/Flutter LCOV report and emit a Shields.io endpoint JSON badge.
///
/// Usage:
///   dart .github/scripts/coverage_badge.dart \
///     --package data_layer \
///     --lcov packages/data_layer/coverage/lcov.info \
///     --output /tmp/data_layer_coverage.json \
///     [--min-coverage 80]
void main(List<String> args) {
  final parsed = _parseArgs(args);
  final packageName = parsed['package'];
  final lcovPath = parsed['lcov'];
  final outputPath = parsed['output'];
  final minCoverageRaw = parsed['min-coverage'];

  if (packageName == null || lcovPath == null || outputPath == null) {
    stderr.writeln(
      'Usage: dart coverage_badge.dart --package <name> --lcov <path> '
      '--output <path> [--min-coverage <pct>]',
    );
    exitCode = 2;
    return;
  }

  final minCoverage = minCoverageRaw != null
      ? double.tryParse(minCoverageRaw)
      : null;

  final (linesHit, linesFound) = _parseLcov(File(lcovPath));
  final pct = linesFound > 0 ? (linesHit / linesFound) * 100.0 : 0.0;
  final message = '${pct.toStringAsFixed(1)}%';
  final color = _badgeColor(pct);

  final payload = <String, Object>{
    'schemaVersion': 1,
    'label': 'coverage',
    'message': message,
    'color': color,
  };

  final outputFile = File(outputPath);
  outputFile.parent.createSync(recursive: true);
  outputFile.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(payload)}\n',
  );

  stdout.writeln(
    '[$packageName] Coverage: $message ($linesHit/$linesFound lines) -> '
    '$outputPath',
  );

  final summaryPath = Platform.environment['GITHUB_STEP_SUMMARY'];
  if (summaryPath != null && summaryPath.isNotEmpty) {
    File(summaryPath).writeAsStringSync(
      '### `$packageName` Test Coverage\n\n'
      '| Metric | Value |\n'
      '| --- | --- |\n'
      '| Line coverage | **$message** |\n'
      '| Lines hit | $linesHit / $linesFound |\n'
      '| Excluded | `*.g.dart`, `*.freezed.dart` |\n\n',
      mode: FileMode.append,
    );
  }

  if (minCoverage != null && pct < minCoverage) {
    stderr.writeln(
      'ERROR: $packageName coverage $message is below minimum threshold '
      '${minCoverage.toStringAsFixed(1)}%',
    );
    exitCode = 1;
  }
}

Map<String, String> _parseArgs(List<String> args) {
  final result = <String, String>{};
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (!arg.startsWith('--')) continue;
    final stripped = arg.substring(2);
    final eqIndex = stripped.indexOf('=');
    if (eqIndex != -1) {
      result[stripped.substring(0, eqIndex)] = stripped.substring(eqIndex + 1);
    } else if (i + 1 < args.length) {
      result[stripped] = args[++i];
    }
  }
  return result;
}

(int linesHit, int linesFound) _parseLcov(File lcovFile) {
  if (!lcovFile.existsSync()) {
    throw FileSystemException('LCOV file not found', lcovFile.path);
  }

  var linesHit = 0;
  var linesFound = 0;
  var skipCurrent = false;

  for (final rawLine in lcovFile.readAsLinesSync()) {
    final line = rawLine.trim();
    if (line.startsWith('SF:')) {
      final sourceFile = line.substring(3).trim();
      skipCurrent = _ignoredSuffixes.any(sourceFile.endsWith);
    } else if (line == 'end_of_record') {
      skipCurrent = false;
    } else if (!skipCurrent && line.startsWith('DA:')) {
      final parts = line.substring(3).split(',');
      if (parts.length >= 2) {
        final hits = int.tryParse(parts[1]);
        if (hits != null) {
          linesFound++;
          if (hits > 0) linesHit++;
        }
      }
    }
  }

  return (linesHit, linesFound);
}

String _badgeColor(double pct) => switch (pct) {
  >= 90.0 => 'brightgreen',
  >= 80.0 => 'green',
  >= 70.0 => 'yellowgreen',
  >= 60.0 => 'yellow',
  >= 50.0 => 'orange',
  _ => 'red',
};
