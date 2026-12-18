// dart format width=80
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_import, prefer_relative_imports, directives_ordering

// GENERATED CODE - DO NOT MODIFY BY HAND

// **************************************************************************
// AppGenerator
// **************************************************************************

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:example/widgetbook_use_cases.dart'
    as _example_widgetbook_use_cases;
import 'package:widgetbook/widgetbook.dart' as _widgetbook;

final directories = <_widgetbook.WidgetbookNode>[
  _widgetbook.WidgetbookFolder(
    name: 'ui',
    children: [
      _widgetbook.WidgetbookFolder(
        name: 'widgets',
        children: [
          _widgetbook.WidgetbookComponent(
            name: 'GameForm',
            useCases: [
              _widgetbook.WidgetbookUseCase(
                name: 'Create New Game',
                builder: _example_widgetbook_use_cases.gameFormCreateUseCase,
              ),
              _widgetbook.WidgetbookUseCase(
                name: 'Edit Existing Game',
                builder: _example_widgetbook_use_cases.gameFormEditUseCase,
              ),
            ],
          ),
          _widgetbook.WidgetbookComponent(
            name: 'OperationLogPanel',
            useCases: [
              _widgetbook.WidgetbookUseCase(
                name: 'Populated Log',
                builder: _example_widgetbook_use_cases.operationLogPanelUseCase,
              ),
            ],
          ),
          _widgetbook.WidgetbookComponent(
            name: 'SourceViewer',
            useCases: [
              _widgetbook.WidgetbookUseCase(
                name: 'Local Memory Source',
                builder: _example_widgetbook_use_cases.sourceViewerLocalUseCase,
              ),
              _widgetbook.WidgetbookUseCase(
                name: 'Simulated Server Source',
                builder:
                    _example_widgetbook_use_cases.sourceViewerServerUseCase,
              ),
            ],
          ),
          _widgetbook.WidgetbookComponent(
            name: 'TtlIndicator',
            useCases: [
              _widgetbook.WidgetbookUseCase(
                name: 'Expired',
                builder:
                    _example_widgetbook_use_cases.ttlIndicatorExpiredUseCase,
              ),
              _widgetbook.WidgetbookUseCase(
                name: 'Fresh (5m TTL)',
                builder: _example_widgetbook_use_cases.ttlIndicatorFreshUseCase,
              ),
              _widgetbook.WidgetbookUseCase(
                name: 'No Expiry',
                builder:
                    _example_widgetbook_use_cases.ttlIndicatorInfiniteUseCase,
              ),
            ],
          ),
        ],
      ),
    ],
  ),
];
