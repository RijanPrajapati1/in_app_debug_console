import 'package:material_ui/material_ui.dart';

import '../log_entry.dart';
import '../network_entry.dart';
import 'home_page.dart' show NetworkStatusLabel;
import 'scope.dart';
import 'widgets.dart';

// -----------------------------------------------------------------------------
// Log details
// -----------------------------------------------------------------------------

class LogDetailPage extends StatelessWidget {
  const LogDetailPage({super.key, required this.entry});

  final LogEntry entry;

  @override
  Widget build(BuildContext context) {
    final scope = ConsoleScope.of(context);
    final p = scope.palette;
    final color = p.level(entry.level);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Log details'),
        shape: Border(bottom: BorderSide(color: p.border)),
        actions: [
          ConsoleIconButton(
            icon: Icons.copy_all_outlined,
            tooltip: 'Copy log',
            onPressed: () => scope.copy(entry.toString(), 'Copied log'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Row(
            children: [
              Pill(label: entry.level.name, color: color),
              if (entry.tag != null) ...[
                const SizedBox(width: 6),
                Pill(label: entry.tag!, color: p.muted),
              ],
              const SizedBox(width: 10),
              Text(
                formatDateTime(entry.time),
                style: consoleMono.copyWith(color: p.muted, fontSize: 12.5),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SectionCard(
            title: 'Message',
            copyText: entry.message,
            child: CodeText(entry.message, fontSize: 13.5),
          ),
          if (entry.error != null)
            SectionCard(
              title: 'Error',
              copyText: '${entry.error}',
              child: CodeText('${entry.error}', color: p.error),
            ),
          if (entry.stackTrace != null)
            SectionCard(
              title: 'Stack trace',
              copyText: '${entry.stackTrace}',
              child: CodeText(
                '${entry.stackTrace}'.trimRight(),
                color: p.muted,
                fontSize: 11.5,
              ),
            ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Network details
// -----------------------------------------------------------------------------

class NetworkDetailPage extends StatelessWidget {
  const NetworkDetailPage({super.key, required this.entry});

  final NetworkEntry entry;

  @override
  Widget build(BuildContext context) {
    final scope = ConsoleScope.of(context);
    final p = scope.palette;

    // The request may still be running, so rebuild when it changes.
    return ListenableBuilder(
      listenable: scope.console,
      builder: (context, _) {
        final path = entry.uri.hasQuery
            ? '${entry.uri.path}?${entry.uri.query}'
            : entry.uri.path;

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              titleSpacing: 0,
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Pill(label: entry.method, color: p.method(entry.method)),
                      const SizedBox(width: 8),
                      NetworkStatusLabel(
                        entry: entry,
                        color: p.status(entry),
                        fontSize: 15,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    path.isEmpty ? '/' : path,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: consoleMono.copyWith(color: p.muted, fontSize: 12),
                  ),
                ],
              ),
              actions: [
                PopupMenuButton<String>(
                  tooltip: 'More',
                  icon: Icon(Icons.more_vert, color: p.text),
                  onSelected: (value) => switch (value) {
                    'url' => scope.copy(entry.uri.toString(), 'Copied URL'),
                    'curl' => scope.copy(entry.toCurl(), 'Copied as cURL'),
                    _ => scope.copy(entry.toString(), 'Copied request'),
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'url', child: Text('Copy URL')),
                    PopupMenuItem(value: 'curl', child: Text('Copy as cURL')),
                    PopupMenuItem(value: 'all', child: Text('Copy everything')),
                  ],
                ),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(64 + 48),
                child: Column(
                  children: [
                    _SummaryStrip(entry: entry),
                    const TabBar(
                      tabs: [
                        Tab(text: 'Request'),
                        Tab(text: 'Response'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            body: TabBarView(
              children: [
                _RequestTab(entry: entry),
                _ResponseTab(entry: entry),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({required this.entry});

  final NetworkEntry entry;

  @override
  Widget build(BuildContext context) {
    final p = ConsoleScope.of(context).palette;
    final duration = entry.duration;

    final items = <(String, String, Color?)>[
      (
        'Status',
        switch (entry.status) {
          NetworkStatus.pending => 'Pending',
          NetworkStatus.failed => 'Failed',
          NetworkStatus.completed =>
            '${entry.statusCode} ${entry.reasonPhrase ?? ''}'.trim(),
        },
        p.status(entry),
      ),
      ('Time', duration == null ? '…' : formatDuration(duration), null),
      ('Sent', formatBytes(entry.requestSize), null),
      (
        'Received',
        entry.status == NetworkStatus.completed
            ? formatBytes(entry.responseSize)
            : '…',
        null,
      ),
      ('Started', formatTime(entry.startTime), null),
    ];

    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        itemCount: items.length,
        separatorBuilder: (_, _) => Container(
          width: 1,
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          color: p.border,
        ),
        itemBuilder: (context, i) {
          final (label, value, color) = items[i];
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: TextStyle(color: p.muted, fontSize: 11.5)),
              const SizedBox(height: 3),
              Text(
                value,
                style: TextStyle(
                  color: color ?? p.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

String _headersText(Map<String, String> headers) =>
    headers.entries.map((e) => '${e.key}: ${e.value}').join('\n');

class _Body extends StatelessWidget {
  const _Body({
    required this.body,
    required this.size,
    required this.truncated,
  });

  final String? body;
  final int size;
  final bool truncated;

  @override
  Widget build(BuildContext context) {
    final text = body;
    if (text == null) {
      return MutedText(
        size == 0
            ? 'No body'
            : 'Binary content (${formatBytes(size)}), not shown',
      );
    }
    final pretty = prettyBody(text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (truncated) ...[
          MutedText(
            'Large body: showing the first part of ${formatBytes(size)}.',
          ),
          const SizedBox(height: 8),
        ],
        CodeText(pretty),
      ],
    );
  }
}

EdgeInsets _listPadding(BuildContext context) =>
    EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom);

class _RequestTab extends StatelessWidget {
  const _RequestTab({required this.entry});

  final NetworkEntry entry;

  @override
  Widget build(BuildContext context) {
    final query = entry.uri.queryParameters;
    return ListView(
      padding: _listPadding(context),
      children: [
        SectionCard(
          title: 'URL',
          copyText: entry.uri.toString(),
          child: CodeText(entry.uri.toString()),
        ),
        if (query.isNotEmpty)
          SectionCard(
            title: 'Query parameters (${query.length})',
            copyText: entry.uri.query,
            child: KeyValueList(query),
          ),
        SectionCard(
          title: 'Headers (${entry.requestHeaders.length})',
          copyText: _headersText(entry.requestHeaders),
          child: KeyValueList(entry.requestHeaders, emptyText: 'No headers'),
        ),
        SectionCard(
          title: 'Body',
          copyText: entry.requestBody == null
              ? null
              : prettyBody(entry.requestBody!),
          child: _Body(
            body: entry.requestBody,
            size: entry.requestSize,
            truncated: entry.requestBodyTruncated,
          ),
        ),
      ],
    );
  }
}

class _ResponseTab extends StatelessWidget {
  const _ResponseTab({required this.entry});

  final NetworkEntry entry;

  @override
  Widget build(BuildContext context) {
    final p = ConsoleScope.of(context).palette;

    if (entry.status == NetworkStatus.pending && entry.statusCode == null) {
      return const EmptyState(
        icon: Icons.hourglass_empty,
        title: 'Waiting for response',
        message: 'This page updates when the response arrives.',
      );
    }

    return ListView(
      padding: _listPadding(context),
      children: [
        if (entry.error != null)
          SectionCard(
            title: 'Error',
            copyText: '${entry.error}',
            child: CodeText('${entry.error}', color: p.error),
          ),
        if (entry.statusCode != null) ...[
          SectionCard(
            title: 'Headers (${entry.responseHeaders.length})',
            copyText: _headersText(entry.responseHeaders),
            child: KeyValueList(entry.responseHeaders, emptyText: 'No headers'),
          ),
          SectionCard(
            title: 'Body',
            copyText: entry.responseBody == null
                ? null
                : prettyBody(entry.responseBody!),
            child: entry.status == NetworkStatus.pending
                ? const MutedText('Downloading…')
                : _Body(
                    body: entry.responseBody,
                    size: entry.responseSize,
                    truncated: entry.responseBodyTruncated,
                  ),
          ),
        ],
      ],
    );
  }
}
