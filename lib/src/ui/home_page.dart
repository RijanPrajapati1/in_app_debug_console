import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../log_entry.dart';
import '../network_entry.dart';
import 'detail_pages.dart';
import 'info_tab.dart';
import 'palette.dart';
import 'scope.dart';
import 'tools_tab.dart';
import 'widgets.dart';

enum ConsoleTab { logs, network, info, tools }

enum _NetworkFilter { all, success, redirect, clientError, serverError, failed }

/// The first page of the console: header, tabs and the selected tab.
class ConsoleHomePage extends StatefulWidget {
  const ConsoleHomePage({super.key});

  @override
  State<ConsoleHomePage> createState() => _ConsoleHomePageState();
}

class _ConsoleHomePageState extends State<ConsoleHomePage> {
  ConsoleTab _tab = ConsoleTab.logs;
  final _search = TextEditingController();
  LogLevel? _level;
  _NetworkFilter _networkFilter = _NetworkFilter.all;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _selectTab(ConsoleTab tab) {
    if (tab == _tab) return;
    setState(() => _tab = tab);
    _search.clear();
  }

  @override
  Widget build(BuildContext context) {
    final scope = ConsoleScope.of(context);
    final p = scope.palette;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: p.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Material(
        key: const ValueKey('debug-console-panel'),
        color: p.background,
        child: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: scope.console,
            builder: (context, _) => Column(
              children: [
                _buildHeader(scope),
                _buildTabs(scope),
                if (_tab == ConsoleTab.logs || _tab == ConsoleTab.network) ...[
                  _buildSearch(p),
                  _tab == ConsoleTab.logs
                      ? _buildLogFilters(scope)
                      : _buildNetworkFilters(scope),
                ],
                Divider(height: 1, thickness: 1, color: p.border),
                Expanded(
                  child: switch (_tab) {
                    ConsoleTab.logs => _buildLogList(scope),
                    ConsoleTab.network => _buildNetworkList(scope),
                    ConsoleTab.info => const InfoTab(),
                    ConsoleTab.tools => const ToolsTab(),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Header and tabs
  // ---------------------------------------------------------------------------

  Widget _buildHeader(ConsoleScope scope) {
    final p = scope.palette;
    final console = scope.console;
    final logs = console.entries.length;
    final requests = console.network.length;

    final (copyText, copyMessage, clear) = switch (_tab) {
      ConsoleTab.logs => (
          logs == 0 ? null : console.export(),
          logs == 1 ? 'Copied 1 log' : 'Copied $logs logs',
          logs == 0 ? null : console.clear,
        ),
      ConsoleTab.network => (
          requests == 0 ? null : console.exportNetwork(),
          requests == 1 ? 'Copied 1 request' : 'Copied $requests requests',
          requests == 0 ? null : console.clearNetwork,
        ),
      _ => (null, '', null),
    };
    final showListActions =
        _tab == ConsoleTab.logs || _tab == ConsoleTab.network;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 4),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.border),
            ),
            child: Icon(Icons.terminal, size: 18, color: p.text),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Debug console',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ConsoleIconButton(
            icon: p.isDark ? Icons.lightbulb_outline : Icons.lightbulb,
            tooltip: p.isDark ? 'Switch to light mode' : 'Switch to dark mode',
            onPressed: scope.onToggleTheme,
          ),
          if (showListActions) ...[
            ConsoleIconButton(
              icon: Icons.copy_all_outlined,
              tooltip: 'Copy all',
              onPressed: copyText == null
                  ? null
                  : () => scope.copy(copyText, copyMessage),
            ),
            ConsoleIconButton(
              icon: Icons.delete_outline,
              tooltip: 'Clear',
              onPressed: clear,
            ),
          ],
          ConsoleIconButton(
            icon: Icons.close,
            tooltip: 'Close',
            onPressed: scope.onClose,
          ),
        ],
      ),
    );
  }

  Widget _buildTabs(ConsoleScope scope) {
    final p = scope.palette;
    final console = scope.console;
    final errors =
        console.entries.where((e) => e.level == LogLevel.error).length;
    final failedRequests = console.network
        .where((e) =>
            e.status == NetworkStatus.failed || (e.statusCode ?? 0) >= 400)
        .length;

    Widget tab(ConsoleTab tab, String label, IconData icon, int alerts) {
      final selected = _tab == tab;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _selectTab(tab),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 36,
              decoration: BoxDecoration(
                color: selected ? p.background : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
                boxShadow: selected && !p.isDark
                    ? const [
                        BoxShadow(
                          color: Color(0x14000000),
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ]
                    : null,
                border: selected && p.isDark
                    ? Border.all(color: p.border)
                    : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 16, color: selected ? p.text : p.muted),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? p.text : p.muted,
                        fontSize: 13,
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (alerts > 0) ...[
                    const SizedBox(width: 4),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: p.error,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          tab(ConsoleTab.logs, 'Logs', Icons.notes, errors),
          tab(ConsoleTab.network, 'Network', Icons.swap_vert, failedRequests),
          tab(ConsoleTab.info, 'Info', Icons.info_outline, 0),
          tab(ConsoleTab.tools, 'Tools', Icons.tune, 0),
        ],
      ),
    );
  }

  Widget _buildSearch(ConsolePalette p) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: TextField(
        controller: _search,
        style: TextStyle(color: p.text, fontSize: 14),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          isDense: true,
          hintText: _tab == ConsoleTab.logs ? 'Search logs' : 'Search URLs',
          hintStyle: TextStyle(color: p.muted, fontSize: 14),
          prefixIcon: Icon(Icons.search, color: p.muted, size: 20),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: Icon(Icons.cancel, color: p.muted, size: 18),
                  onPressed: _search.clear,
                ),
          filled: true,
          fillColor: p.surface,
          contentPadding: const EdgeInsets.symmetric(vertical: 11),
          enabledBorder: border(p.border),
          focusedBorder: border(p.accent, 1.5),
        ),
      ),
    );
  }

  Widget _chipRow(List<Widget> chips) => SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          children: chips,
        ),
      );

  // ---------------------------------------------------------------------------
  // Logs
  // ---------------------------------------------------------------------------

  static String _levelLabel(LogLevel level) => switch (level) {
        LogLevel.debug => 'Debug',
        LogLevel.info => 'Info',
        LogLevel.warning => 'Warning',
        LogLevel.error => 'Error',
      };

  Widget _buildLogFilters(ConsoleScope scope) {
    final p = scope.palette;
    final all = scope.console.entries;
    final counts = {for (final level in LogLevel.values) level: 0};
    for (final entry in all) {
      counts[entry.level] = counts[entry.level]! + 1;
    }
    return _chipRow([
      ConsoleFilterChip(
        label: 'All',
        count: all.length,
        color: p.text,
        showDot: false,
        selected: _level == null,
        onTap: () => setState(() => _level = null),
      ),
      for (final level in LogLevel.values)
        ConsoleFilterChip(
          label: _levelLabel(level),
          count: counts[level]!,
          color: p.level(level),
          selected: _level == level,
          onTap: () => setState(() => _level = level),
        ),
    ]);
  }

  Widget _buildLogList(ConsoleScope scope) {
    final all = scope.console.entries;
    final query = _search.text.toLowerCase();
    final visible = all.where((entry) {
      if (_level != null && entry.level != _level) return false;
      if (query.isEmpty) return true;
      return entry.message.toLowerCase().contains(query) ||
          (entry.tag?.toLowerCase().contains(query) ?? false);
    }).toList();

    if (visible.isEmpty) {
      return all.isEmpty
          ? const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No logs yet',
              message:
                  'Logs from print() and DebugConsole.instance\nwill show up here.',
            )
          : const EmptyState(
              icon: Icons.search_off,
              title: 'No matching logs',
              message: 'Try a different search or filter.',
            );
    }

    return ListView.builder(
      // Newest at the bottom, like a terminal.
      reverse: true,
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      itemCount: visible.length,
      itemBuilder: (context, index) =>
          _LogTile(entry: visible[visible.length - 1 - index]),
    );
  }

  // ---------------------------------------------------------------------------
  // Network
  // ---------------------------------------------------------------------------

  static _NetworkFilter? _classify(NetworkEntry entry) {
    if (entry.status == NetworkStatus.failed) return _NetworkFilter.failed;
    final code = entry.statusCode;
    if (code == null) return null;
    if (code >= 500) return _NetworkFilter.serverError;
    if (code >= 400) return _NetworkFilter.clientError;
    if (code >= 300) return _NetworkFilter.redirect;
    return _NetworkFilter.success;
  }

  Widget _buildNetworkFilters(ConsoleScope scope) {
    final p = scope.palette;
    final all = scope.console.network;
    final counts = {for (final f in _NetworkFilter.values) f: 0};
    for (final entry in all) {
      final type = _classify(entry);
      if (type != null) counts[type] = counts[type]! + 1;
    }

    Widget chip(_NetworkFilter filter, String label, Color color) =>
        ConsoleFilterChip(
          label: label,
          count: filter == _NetworkFilter.all ? all.length : counts[filter]!,
          color: color,
          showDot: filter != _NetworkFilter.all,
          selected: _networkFilter == filter,
          onTap: () => setState(() => _networkFilter = filter),
        );

    return _chipRow([
      chip(_NetworkFilter.all, 'All', p.text),
      chip(_NetworkFilter.success, '2xx', p.success),
      chip(_NetworkFilter.redirect, '3xx', p.info),
      chip(_NetworkFilter.clientError, '4xx', p.warning),
      chip(_NetworkFilter.serverError, '5xx', p.error),
      chip(_NetworkFilter.failed, 'Failed', p.error),
    ]);
  }

  Widget _buildNetworkList(ConsoleScope scope) {
    final all = scope.console.network;
    final query = _search.text.toLowerCase();
    final visible = all.where((entry) {
      if (_networkFilter != _NetworkFilter.all &&
          _classify(entry) != _networkFilter) {
        return false;
      }
      if (query.isEmpty) return true;
      return entry.uri.toString().toLowerCase().contains(query) ||
          entry.method.toLowerCase() == query;
    }).toList();

    if (visible.isEmpty) {
      return all.isEmpty
          ? const EmptyState(
              icon: Icons.swap_vert,
              title: 'No requests yet',
              message:
                  'HTTP requests from package:http, Dio and\nImage.network will show up here.',
            )
          : const EmptyState(
              icon: Icons.search_off,
              title: 'No matching requests',
              message: 'Try a different search or filter.',
            );
    }

    return ListView.builder(
      reverse: true,
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      itemCount: visible.length,
      itemBuilder: (context, index) =>
          _NetworkTile(entry: visible[visible.length - 1 - index]),
    );
  }
}

// -----------------------------------------------------------------------------
// List rows
// -----------------------------------------------------------------------------

class _LogTile extends StatelessWidget {
  const _LogTile({required this.entry});

  final LogEntry entry;

  @override
  Widget build(BuildContext context) {
    final scope = ConsoleScope.of(context);
    final p = scope.palette;
    final color = p.level(entry.level);

    return Material(
      color: entry.level == LogLevel.error
          ? color.withValues(alpha: p.isDark ? 0.08 : 0.05)
          : Colors.transparent,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => LogDetailPage(entry: entry)),
        ),
        onLongPress: () => scope.copy(entry.toString(), 'Copied log'),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: p.border, width: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Pill(label: entry.level.name, color: color),
                  if (entry.tag != null) ...[
                    const SizedBox(width: 6),
                    Pill(label: entry.tag!, color: p.muted),
                  ],
                  const SizedBox(width: 8),
                  Text(
                    formatTime(entry.time),
                    style: consoleMono.copyWith(color: p.muted, fontSize: 11.5),
                  ),
                  const Spacer(),
                  Icon(Icons.chevron_right, size: 18, color: p.muted),
                ],
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  entry.message,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: consoleMono.copyWith(
                    color: p.text,
                    fontSize: 13,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NetworkTile extends StatelessWidget {
  const _NetworkTile({required this.entry});

  final NetworkEntry entry;

  @override
  Widget build(BuildContext context) {
    final scope = ConsoleScope.of(context);
    final p = scope.palette;
    final statusColor = p.status(entry);
    final failed = entry.status == NetworkStatus.failed ||
        (entry.statusCode ?? 0) >= 500;
    final path = entry.uri.hasQuery
        ? '${entry.uri.path}?${entry.uri.query}'
        : entry.uri.path;
    final duration = entry.duration;
    final meta = [
      if (duration != null) formatDuration(duration),
      if (entry.status == NetworkStatus.completed)
        formatBytes(entry.responseSize),
    ].join('  ·  ');

    return Material(
      color: failed
          ? p.error.withValues(alpha: p.isDark ? 0.08 : 0.05)
          : Colors.transparent,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
              builder: (_) => NetworkDetailPage(entry: entry)),
        ),
        onLongPress: () => scope.copy(entry.uri.toString(), 'Copied URL'),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: p.border, width: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Pill(label: entry.method, color: p.method(entry.method)),
                  const SizedBox(width: 8),
                  NetworkStatusLabel(entry: entry, color: statusColor),
                  if (meta.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        meta,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: p.muted, fontSize: 12),
                      ),
                    ),
                  ],
                  const Spacer(),
                  Text(
                    formatTime(entry.startTime),
                    style: consoleMono.copyWith(color: p.muted, fontSize: 11.5),
                  ),
                  Icon(Icons.chevron_right, size: 18, color: p.muted),
                ],
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  path.isEmpty ? '/' : path,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: consoleMono.copyWith(
                    color: p.text,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                entry.uri.host,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "200", "Pending" or "Failed", in the status color.
class NetworkStatusLabel extends StatelessWidget {
  const NetworkStatusLabel({
    super.key,
    required this.entry,
    required this.color,
    this.fontSize = 13,
  });

  final NetworkEntry entry;
  final Color color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final text = switch (entry.status) {
      NetworkStatus.pending => entry.statusCode?.toString() ?? 'Pending',
      NetworkStatus.failed => 'Failed',
      NetworkStatus.completed => '${entry.statusCode}',
    };
    return Text(
      text,
      style: consoleMono.copyWith(
        color: color,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
