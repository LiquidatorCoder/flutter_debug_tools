import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_debug_tools/src/debug_network_store.dart';
import 'package:flutter_debug_tools/src/state/lens_controller.dart';
import 'package:flutter_debug_tools/src/utils/network_format.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_controls.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_live_list.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_surfaces.dart';
import 'package:flutter_debug_tools/src/view/kit/lens_tokens.dart';

/// Searchable list of captured requests with a details sheet.
class DebugNetworkViewer extends StatefulWidget {
  const DebugNetworkViewer({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  State<DebugNetworkViewer> createState() => _DebugNetworkViewerState();
}

enum _NetworkFilter {
  all('All', LensColors.text),
  failure('Failed', LensColors.red),
  success('Success', LensColors.green),
  pending('Pending', LensColors.blue),
  retries('Retries', LensColors.orange);

  const _NetworkFilter(this.label, this.color);

  final String label;
  final Color color;

  bool matches(DebugNetworkEntry entry) => switch (this) {
    all => true,
    failure => entry.state == DebugNetworkRequestState.failure,
    success => entry.state == DebugNetworkRequestState.success,
    pending => entry.state == DebugNetworkRequestState.pending,
    retries => entry.retryCount > 0,
  };
}

Color _statusColor(DebugNetworkEntry entry) {
  final int? status = entry.statusCode;
  if (entry.state == DebugNetworkRequestState.failure) {
    return LensColors.red;
  }
  if (entry.state == DebugNetworkRequestState.pending) {
    return LensColors.blue;
  }
  // Redirects and cache hits are neither a success to celebrate nor a problem.
  return status != null && status >= 300 ? LensColors.textMuted : LensColors.green;
}

String _statusText(DebugNetworkEntry entry) {
  if (entry.statusCode != null) {
    return '${entry.statusCode}';
  }
  return entry.state == DebugNetworkRequestState.pending ? '···' : 'ERR';
}

class _DebugNetworkViewerState extends State<DebugNetworkViewer> {
  _NetworkFilter _filter = _NetworkFilter.all;
  String _query = '';
  String? _selectedId;

  /// Latest version of the open request. Kept if it is evicted from the store.
  DebugNetworkEntry? _selected;

  void _select(DebugNetworkEntry? entry) {
    setState(() {
      _selectedId = entry?.id;
      _selected = entry ?? _selected;
    });
  }

  List<DebugNetworkEntry> _visible(List<DebugNetworkEntry> entries) {
    final String query = _query.toLowerCase();
    return <DebugNetworkEntry>[
      for (final DebugNetworkEntry entry in entries.reversed)
        if (_filter.matches(entry) &&
            (query.isEmpty ||
                entry.url.toString().toLowerCase().contains(query) ||
                entry.method.toLowerCase().contains(query) ||
                '${entry.statusCode}'.contains(query)))
          entry,
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<DebugNetworkEntry>>(
      valueListenable: DebugNetworkStore.instance.entries,
      builder: (BuildContext context, List<DebugNetworkEntry> entries, _) {
        for (final DebugNetworkEntry entry in entries) {
          if (entry.id == _selectedId) {
            _selected = entry;
          }
        }
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            _buildList(entries),
            LensSheet(
              isVisible: _selectedId != null,
              onClose: () => _select(null),
              semanticLabel: 'Request details',
              avoidSideInsets: true,
              child: _selected == null
                  ? const SizedBox.shrink()
                  : _RequestDetails(entry: _selected!, onClose: () => _select(null)),
            ),
          ],
        );
      },
    );
  }

  Widget _buildList(List<DebugNetworkEntry> entries) {
    return LensPageScaffold(
      title: 'Network',
      onClose: widget.onClose,
      actions: <Widget>[
        LensIconButton(
          icon: LensIcons.delete,
          label: 'Clear requests',
          onTap: DebugNetworkStore.instance.clear,
        ),
      ],
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LensSearchField(
              hint: 'Search URL, method or status',
              onChanged: (String value) => setState(() => _query = value),
            ),
          ),
          LensChipRow(
            children: <Widget>[
              for (final _NetworkFilter filter in _NetworkFilter.values)
                LensChip(
                  label: filter.label,
                  count: entries.where(filter.matches).length,
                  color: filter.color,
                  isSelected: filter == _filter,
                  onTap: () => setState(() => _filter = filter),
                ),
            ],
          ),
          Expanded(
            child: LensLiveList<String>(
              // Ids, because an entry is replaced when its response arrives.
              items: <String>[for (final DebugNetworkEntry entry in _visible(entries)) entry.id],
              resetKey: (_filter, _query),
              newItemsLabel: (int count) => count == 1 ? '1 new request' : '$count new requests',
              empty: entries.isEmpty
                  ? const LensEmptyState(
                      icon: LensIcons.network,
                      title: 'No requests yet',
                      message: kIsWeb
                          ? 'Browser requests are not captured automatically. Report them with '
                                'DebugNetworkStore.startRequest.'
                          : 'Requests made with dart:io, package:http and Dio show up here.',
                    )
                  : const LensEmptyState(
                      icon: LensIcons.search,
                      title: 'No matching requests',
                      message: 'Try another filter or a shorter search.',
                    ),
              itemBuilder: (BuildContext context, String id) {
                final int index = entries.indexWhere((DebugNetworkEntry e) => e.id == id);
                return index < 0
                    ? const SizedBox.shrink()
                    : _RequestRow(entry: entries[index], onTap: () => _select(entries[index]));
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _RequestRow extends StatelessWidget {
  const _RequestRow({required this.entry, required this.onTap});

  final DebugNetworkEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Uri url = entry.url;
    final String path = url.path.isEmpty ? '/' : url.path;
    return LensPressable(
      label:
          '${entry.method} $path, ${url.host}, ${entry.statusCode ?? entry.state.name}, '
          '${formatDuration(entry.duration)}',
      pressedScale: 1,
      focusRadius: 0,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _StatusBadge(entry: entry),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    url.hasQuery ? '$path?${url.query}' : path,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: LensText.label,
                  ),
                  const SizedBox(height: 3),
                  Text.rich(
                    TextSpan(
                      children: <TextSpan>[
                        TextSpan(text: '${entry.method}  ·  ${url.host}'),
                        if (entry.retryCount > 0)
                          TextSpan(
                            text: '  ·  retry ${entry.retryCount}',
                            style: const TextStyle(color: LensColors.orange),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LensText.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                Text(
                  formatDuration(entry.duration),
                  style: LensText.label.copyWith(color: LensColors.textMuted),
                ),
                const SizedBox(height: 3),
                Text(formatLensTime(entry.startedAt), style: LensText.caption),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.entry});

  final DebugNetworkEntry entry;

  @override
  Widget build(BuildContext context) {
    final Color color = _statusColor(entry);
    return AnimatedContainer(
      duration: LensMotion.quick,
      width: 44,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        _statusText(entry),
        textScaler: TextScaler.noScaling,
        style: LensText.label.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _RequestDetails extends StatelessWidget {
  const _RequestDetails({required this.entry, required this.onClose});

  final DebugNetworkEntry entry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final LensController controller = LensController.instance;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
          child: Row(
            children: <Widget>[
              _StatusBadge(entry: entry),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${entry.method}  ·  ${formatDuration(entry.duration)}',
                  style: LensText.heading,
                ),
              ),
              LensIconButton(icon: LensIcons.close, label: 'Close details', onTap: onClose),
            ],
          ),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.viewPaddingOf(context).bottom),
            children: <Widget>[
              LensCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(entry.url.toString(), style: LensText.code),
                    if (entry.error != null) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(entry.error!, style: LensText.body.copyWith(color: LensColors.red)),
                    ],
                    const SizedBox(height: 10),
                    Text(
                      <String>[
                        'Started ${formatLensTime(entry.startedAt)}',
                        if (entry.retryCount > 0) 'retry ${entry.retryCount}',
                      ].join('  ·  '),
                      style: LensText.caption,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  LensTextButton(
                    label: 'Copy cURL',
                    icon: LensIcons.terminal,
                    onTap: () => controller.copy(curlCommand(entry), label: 'cURL command'),
                  ),
                  LensTextButton(
                    label: 'Copy URL',
                    icon: LensIcons.copy,
                    onTap: () => controller.copy(entry.url.toString(), label: 'URL'),
                  ),
                  LensTextButton(
                    label: 'Copy all',
                    icon: LensIcons.copy,
                    onTap: () => controller.copy(describeRequest(entry), label: 'Request'),
                  ),
                ],
              ),
              _BodyCard(title: 'Response body', body: entry.responseBody),
              _HeadersCard(title: 'Response headers', headers: entry.responseHeaders),
              _BodyCard(title: 'Request body', body: entry.requestBody),
              _HeadersCard(title: 'Request headers', headers: entry.requestHeaders),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeadersCard extends StatelessWidget {
  const _HeadersCard({required this.title, required this.headers});

  final String title;
  final Map<String, String> headers;

  @override
  Widget build(BuildContext context) {
    final List<MapEntry<String, String>> entries = headers.entries.toList()
      ..sort((MapEntry<String, String> a, MapEntry<String, String> b) => a.key.compareTo(b.key));
    return LensCard(
      title: title,
      child: entries.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(14),
              child: Text('None', style: LensText.body),
            )
          : Column(
              children: <Widget>[
                for (final (int index, MapEntry<String, String> entry)
                    in entries.indexed) ...<Widget>[
                  if (index > 0) const LensDivider(indent: 14),
                  LensPressable(
                    label: 'Copy ${entry.key}: ${entry.value}',
                    pressedScale: 1,
                    focusRadius: 0,
                    onTap: () => LensController.instance.copy(entry.value, label: entry.key),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(flex: 2, child: Text(entry.key, style: LensText.caption)),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 3,
                            child: Text(
                              entry.value,
                              style: LensText.caption.copyWith(color: LensColors.text),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

class _BodyCard extends StatefulWidget {
  const _BodyCard({required this.title, required this.body});

  final String title;
  final String? body;

  @override
  State<_BodyCard> createState() => _BodyCardState();
}

class _BodyCardState extends State<_BodyCard> {
  /// Laying out tens of thousands of characters at once would drop frames.
  static const int _previewLength = 1500;

  String? _pretty;
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    _format();
  }

  @override
  void didUpdateWidget(_BodyCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.body != widget.body) {
      _format();
    }
  }

  void _format() => _pretty = widget.body == null ? null : prettyBody(widget.body!);

  @override
  Widget build(BuildContext context) {
    final String? body = _pretty;
    final bool isLong = body != null && body.length > _previewLength;
    return LensCard(
      title: widget.title,
      action: body == null
          ? null
          : LensTextButton(
              label: 'Copy',
              onTap: () => LensController.instance.copy(body, label: widget.title),
            ),
      child: body == null
          ? const Padding(
              padding: EdgeInsets.all(14),
              child: Text('Empty', style: LensText.body),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.fromLTRB(14, 12, 14, isLong ? 0 : 14),
                  child: Text(
                    isLong && !_isExpanded ? '${body.substring(0, _previewLength)}…' : body,
                    style: LensText.code,
                  ),
                ),
                if (isLong)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: LensPressable(
                      onTap: () => setState(() => _isExpanded = !_isExpanded),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 24, 14),
                        child: Text(
                          _isExpanded
                              ? 'Show less'
                              : 'Show all ${(body.length / 1024).toStringAsFixed(1)} KB',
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
