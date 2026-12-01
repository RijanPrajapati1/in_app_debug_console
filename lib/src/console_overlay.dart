import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'debug_console.dart';
import 'log_entry.dart';

/// Shows a draggable button on top of your app that opens the debug console.
///
/// Put it in `MaterialApp.builder` so it appears on every screen:
///
/// ```dart
/// MaterialApp(
///   builder: (context, child) => DebugConsoleOverlay(child: child!),
/// )
/// ```
class DebugConsoleOverlay extends StatefulWidget {
  const DebugConsoleOverlay({
    super.key,
    required this.child,
    this.enabled = kDebugMode,
    this.console,
  });

  final Widget child;

  /// When false, only [child] is shown. Defaults to debug builds only.
  final bool enabled;

  /// The console to show. Defaults to [DebugConsole.instance].
  final DebugConsole? console;

  @override
  State<DebugConsoleOverlay> createState() => _DebugConsoleOverlayState();
}

class _DebugConsoleOverlayState extends State<DebugConsoleOverlay> {
  static const double _buttonSize = 48;
  Offset _buttonPosition = const Offset(16, 120);
  bool _open = false;

  DebugConsole get _console => widget.console ?? DebugConsole.instance;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    final screen = MediaQuery.sizeOf(context);

    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        widget.child,
        if (_open)
          Positioned.fill(
            child: _PanelHost(
              console: _console,
              onClose: () => setState(() => _open = false),
            ),
          )
        else
          Positioned(
            left: _buttonPosition.dx,
            top: _buttonPosition.dy,
            child: GestureDetector(
              onPanUpdate: (details) => setState(() {
                final next = _buttonPosition + details.delta;
                _buttonPosition = Offset(
                  next.dx.clamp(0, screen.width - _buttonSize),
                  next.dy.clamp(0, screen.height - _buttonSize),
                );
              }),
              child: SizedBox.square(
                dimension: _buttonSize,
                child: FloatingActionButton(
                  heroTag: null,
                  backgroundColor: const Color(0xFF263238),
                  foregroundColor: Colors.white,
                  onPressed: () => setState(() => _open = true),
                  child: const Icon(Icons.terminal),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The overlay sits above the app's Navigator, so it gives the panel its own
/// Overlay. Text fields need one for selection handles.
class _PanelHost extends StatelessWidget {
  const _PanelHost({required this.console, required this.onClose});

  final DebugConsole console;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Overlay(
      initialEntries: [
        OverlayEntry(
          builder: (_) => _ConsolePanel(console: console, onClose: onClose),
        ),
      ],
    );
  }
}

class _ConsolePanel extends StatefulWidget {
  const _ConsolePanel({required this.console, required this.onClose});

  final DebugConsole console;
  final VoidCallback onClose;

  @override
  State<_ConsolePanel> createState() => _ConsolePanelState();
}

class _ConsolePanelState extends State<_ConsolePanel> {
  LogLevel? _filter;
  String _query = '';
  final Set<LogEntry> _expanded = {};

  static const _background = Color(0xF2121A1F);
  static const _text = Color(0xFFE6EDF0);
  static const _muted = Color(0xFF8A9AA3);

  List<LogEntry> _visibleEntries() {
    final query = _query.toLowerCase();
    return widget.console.entries.where((entry) {
      final levelMatches = _filter == null || entry.level == _filter;
      final textMatches =
          query.isEmpty || entry.message.toLowerCase().contains(query);
      return levelMatches && textMatches;
    }).toList();
  }

  Color _colorFor(LogLevel level) => switch (level) {
        LogLevel.debug => const Color(0xFF9FB3BD),
        LogLevel.info => const Color(0xFF64B5F6),
        LogLevel.warning => const Color(0xFFFFB74D),
        LogLevel.error => const Color(0xFFEF5350),
      };

  String _formatTime(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}.'
        '${t.millisecond.toString().padLeft(3, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _background,
      child: SafeArea(
        child: AnimatedBuilder(
          animation: widget.console,
          builder: (context, _) {
            final entries = _visibleEntries();
            return Column(
              children: [
                _buildToolbar(),
                _buildFilters(),
                const Divider(height: 1, color: Colors.white24),
                Expanded(
                  child: entries.isEmpty
                      ? const Center(
                          child: Text(
                            'No logs yet. Use print() or DebugConsole.instance.log().',
                            style: TextStyle(color: _muted),
                            textAlign: TextAlign.center,
                          ),
                        )
                      : ListView.builder(
                          reverse: true, // newest at the bottom, stays pinned
                          itemCount: entries.length,
                          itemBuilder: (context, index) =>
                              _buildEntry(entries[entries.length - 1 - index]),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildToolbar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              style: const TextStyle(color: _text),
              cursorColor: _text,
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                isDense: true,
                hintText: 'Search logs',
                hintStyle: TextStyle(color: _muted),
                prefixIcon: Icon(Icons.search, color: _muted, size: 20),
                filled: true,
                fillColor: Colors.white10,
                border: OutlineInputBorder(borderSide: BorderSide.none),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.copy_all, color: _text),
            onPressed: () => Clipboard.setData(
              ClipboardData(text: widget.console.export()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: _text),
            onPressed: widget.console.clear,
          ),
          IconButton(
            icon: const Icon(Icons.close, color: _text),
            onPressed: widget.onClose,
          ),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    Widget chip(String label, LogLevel? level) {
      final selected = _filter == level;
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          label: Text(label),
          selected: selected,
          labelStyle: TextStyle(color: selected ? Colors.black : _text),
          selectedColor: level == null ? _text : _colorFor(level),
          backgroundColor: Colors.white10,
          showCheckmark: false,
          onSelected: (_) => setState(() => _filter = level),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Row(
        children: [
          chip('All', null),
          for (final level in LogLevel.values) chip(level.name, level),
        ],
      ),
    );
  }

  Widget _buildEntry(LogEntry entry) {
    final color = _colorFor(entry.level);
    final expanded = _expanded.contains(entry);
    const mono = TextStyle(fontFamily: 'monospace', fontSize: 12.5);

    return InkWell(
      onTap: () => setState(() {
        if (!_expanded.remove(entry)) _expanded.add(entry);
      }),
      onLongPress: () =>
          Clipboard.setData(ClipboardData(text: entry.toString())),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.symmetric(vertical: 1),
        padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: color, width: 3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_formatTime(entry.time)}  ${entry.level.name}',
              style: mono.copyWith(color: color, fontSize: 11),
            ),
            const SizedBox(height: 2),
            Text(
              entry.message,
              maxLines: expanded ? null : 3,
              overflow: expanded ? null : TextOverflow.ellipsis,
              style: mono.copyWith(color: _text),
            ),
            if (expanded && entry.error != null) ...[
              const SizedBox(height: 4),
              Text('${entry.error}',
                  style: mono.copyWith(color: _colorFor(LogLevel.error))),
            ],
            if (expanded && entry.stackTrace != null) ...[
              const SizedBox(height: 4),
              Text('${entry.stackTrace}',
                  style: mono.copyWith(color: _muted, fontSize: 11)),
            ],
          ],
        ),
      ),
    );
  }
}
