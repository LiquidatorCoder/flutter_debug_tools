import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/debug_log_store.dart';
import 'package:flutter_debug_tools/src/state/lens_controller.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_controls.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_live_list.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_surfaces.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_tokens.dart';

/// Searchable list of captured logs, newest first.
class DebugLogsViewer extends StatefulWidget {
  const DebugLogsViewer({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  State<DebugLogsViewer> createState() => _DebugLogsViewerState();
}

enum _LogFilter {
  all('All', LensColors.text),
  error('Errors', LensColors.red),
  warning('Warnings', LensColors.orange),
  info('Info', LensColors.green),
  debug('Debug', LensColors.blue);

  const _LogFilter(this.label, this.color);

  final String label;
  final Color color;

  static _LogFilter of(DebugLogLevel level) => switch (level) {
    DebugLogLevel.error => error,
    DebugLogLevel.warning => warning,
    DebugLogLevel.info => info,
    DebugLogLevel.debug || DebugLogLevel.verbose => debug,
  };

  bool matches(DebugLogEntry entry) => this == all || this == of(entry.level);
}

class _DebugLogsViewerState extends State<DebugLogsViewer> {
  _LogFilter _filter = _LogFilter.all;
  String _query = '';

  List<DebugLogEntry> _visible(List<DebugLogEntry> logs) {
    final String query = _query.toLowerCase();
    return <DebugLogEntry>[
      for (final DebugLogEntry entry in logs.reversed)
        if (_filter.matches(entry) &&
            (query.isEmpty ||
                entry.message.toLowerCase().contains(query) ||
                (entry.stackTrace?.toLowerCase().contains(query) ?? false)))
          entry,
    ];
  }

  void _copyVisible() {
    final List<DebugLogEntry> entries = _visible(DebugLogStore.instance.logs.value);
    if (entries.isEmpty) {
      LensController.instance.showToast('Nothing to copy');
      return;
    }
    LensController.instance.copy(
      entries.reversed.map(formatLogEntry).join('\n'),
      label: entries.length == 1 ? '1 log' : '${entries.length} logs',
    );
  }

  @override
  Widget build(BuildContext context) {
    return LensPageScaffold(
      title: 'Logs',
      onClose: widget.onClose,
      actions: <Widget>[
        LensIconButton(icon: LensIcons.copy, label: 'Copy visible logs', onTap: _copyVisible),
        LensIconButton(
          icon: LensIcons.delete,
          label: 'Clear logs',
          onTap: DebugLogStore.instance.clear,
        ),
      ],
      child: ValueListenableBuilder<List<DebugLogEntry>>(
        valueListenable: DebugLogStore.instance.logs,
        builder: (BuildContext context, List<DebugLogEntry> logs, _) {
          final List<DebugLogEntry> visible = _visible(logs);
          return Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: LensSearchField(
                  hint: 'Search logs',
                  onChanged: (String value) => setState(() => _query = value),
                ),
              ),
              LensChipRow(
                children: <Widget>[
                  for (final _LogFilter filter in _LogFilter.values)
                    LensChip(
                      label: filter.label,
                      count: logs.where(filter.matches).length,
                      color: filter.color,
                      isSelected: filter == _filter,
                      onTap: () => setState(() => _filter = filter),
                    ),
                ],
              ),
              Expanded(
                child: LensLiveList<DebugLogEntry>(
                  items: visible,
                  // A new filter or search starts again at the top.
                  resetKey: (_filter, _query),
                  newItemsLabel: (int count) => count == 1 ? '1 new log' : '$count new logs',
                  empty: logs.isEmpty
                      ? const LensEmptyState(
                          icon: LensIcons.terminal,
                          title: 'No logs yet',
                          message:
                              'Start your app with DebugLogCapture.runApp to capture print and '
                              'debugPrint output.',
                        )
                      : const LensEmptyState(
                          icon: LensIcons.search,
                          title: 'No matching logs',
                          message: 'Try another level or a shorter search.',
                        ),
                  itemBuilder: (BuildContext context, DebugLogEntry entry) =>
                      _LogRow(key: ObjectKey(entry), entry: entry),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Plain text version of [entry], as copied to the clipboard.
String formatLogEntry(DebugLogEntry entry) {
  final String line =
      '[${formatLensTime(entry.timestamp)}] ${entry.level.name.toUpperCase()}: ${entry.message}';
  return entry.stackTrace == null ? line : '$line\n${entry.stackTrace}';
}

class _LogRow extends StatefulWidget {
  const _LogRow({super.key, required this.entry});

  final DebugLogEntry entry;

  @override
  State<_LogRow> createState() => _LogRowState();
}

class _LogRowState extends State<_LogRow> {
  static const int _collapsedLines = 6;
  static const int _expandedCharacters = 6000;

  bool _isExpanded = false;

  /// The level is shown above the message, so a leading "error:" only repeats it.
  static final RegExp _levelPrefix = RegExp(
    r'^(error|warning|warn|info|debug|verbose):\s+(?=\S)',
    caseSensitive: false,
  );

  @override
  Widget build(BuildContext context) {
    final DebugLogEntry entry = widget.entry;
    final Color color = _LogFilter.of(entry.level).color;
    final String? stackTrace = entry.stackTrace;
    final int lineCount = '\n'.allMatches(entry.message).length + 1;
    final bool canExpand =
        stackTrace != null || lineCount > _collapsedLines || entry.message.length > 400;

    final Color? tint = switch (entry.level) {
      DebugLogLevel.error => LensColors.red.withValues(alpha: 0.09),
      DebugLogLevel.warning => LensColors.orange.withValues(alpha: 0.05),
      _ => null,
    };

    return Container(
      color: tint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          LensPressable(
            label:
                'Copy ${entry.level.name} log: '
                '${const LineSplitter().convert(entry.message).first}',
            pressedScale: 1,
            focusRadius: 0,
            onTap: () => LensController.instance.copy(formatLogEntry(entry), label: 'Log'),
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 11, 16, canExpand ? 0 : 11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          entry.level.name[0].toUpperCase() + entry.level.name.substring(1),
                          style: LensText.caption.copyWith(color: color),
                        ),
                      ),
                      Text(formatLensTime(entry.timestamp), style: LensText.caption),
                      const SizedBox(width: 8),
                      const Icon(LensIcons.copy, size: 13, color: LensColors.textFaint),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    entry.message.replaceFirst(_levelPrefix, ''),
                    maxLines: _isExpanded ? null : _collapsedLines,
                    overflow: _isExpanded ? null : TextOverflow.ellipsis,
                    style: LensText.code,
                  ),
                  if (_isExpanded && stackTrace != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      stackTrace.length > _expandedCharacters
                          ? '${stackTrace.substring(0, _expandedCharacters)}…'
                          : stackTrace,
                      style: LensText.code.copyWith(color: LensColors.textMuted),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (canExpand)
            Align(
              alignment: Alignment.centerLeft,
              child: LensPressable(
                onTap: () => setState(() => _isExpanded = !_isExpanded),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 9, 24, 13),
                  child: Text(
                    _isExpanded
                        ? 'Show less'
                        : stackTrace == null
                        ? 'Show more'
                        : 'Show stack trace',
                    style: LensText.label.copyWith(color: LensColors.pink),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
