import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'debug_console.dart';
import 'log_entry.dart';

/// Which colors the console uses.
enum ConsoleThemeMode {
  /// Match the app's theme. Apps that use `ThemeMode.system` therefore follow
  /// the device setting.
  auto,

  /// Always light.
  light,

  /// Always dark.
  dark,
}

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
    this.themeMode = ConsoleThemeMode.auto,
  });

  final Widget child;

  /// When false, only [child] is shown. Defaults to debug builds only.
  final bool enabled;

  /// The console to show. Defaults to [DebugConsole.instance].
  final DebugConsole? console;

  /// The console's starting colors. Users can still switch with the bulb
  /// button in the console header.
  final ConsoleThemeMode themeMode;

  @override
  State<DebugConsoleOverlay> createState() => _DebugConsoleOverlayState();
}

class _DebugConsoleOverlayState extends State<DebugConsoleOverlay>
    with WidgetsBindingObserver {
  static const double _buttonSize = 52;

  Offset? _buttonPosition;
  bool _open = false;

  /// Set by the bulb button. Null means "use [DebugConsoleOverlay.themeMode]".
  Brightness? _brightnessOverride;

  DebugConsole get _console => widget.console ?? DebugConsole.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // The Android back button closes the console instead of leaving the screen.
  @override
  Future<bool> didPopRoute() async {
    if (!_open) return false;
    setState(() => _open = false);
    return true;
  }

  Brightness _defaultBrightness(BuildContext context) {
    switch (widget.themeMode) {
      case ConsoleThemeMode.light:
        return Brightness.light;
      case ConsoleThemeMode.dark:
        return Brightness.dark;
      case ConsoleThemeMode.auto:
        final appTheme = Theme.of(context);
        final hasAppTheme =
            context.findAncestorWidgetOfExactType<Theme>() != null;
        if (hasAppTheme) return appTheme.brightness;
        return MediaQuery.maybePlatformBrightnessOf(context) ??
            Brightness.light;
    }
  }

  void _toggleBrightness(Brightness current) {
    final next =
        current == Brightness.dark ? Brightness.light : Brightness.dark;
    setState(() {
      // Switching back to the default goes back to following the app.
      _brightnessOverride = next == _defaultBrightness(context) ? null : next;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    final screen = MediaQuery.sizeOf(context);
    final brightness = _brightnessOverride ?? _defaultBrightness(context);
    final palette = _Palette.of(brightness);

    final maxX = math.max(0.0, screen.width - _buttonSize);
    final maxY = math.max(0.0, screen.height - _buttonSize);
    final start = _buttonPosition ??
        Offset(screen.width - _buttonSize - 16, screen.height * 0.62);
    final position =
        Offset(start.dx.clamp(0.0, maxX), start.dy.clamp(0.0, maxY));

    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        widget.child,
        if (_open)
          Positioned.fill(
            child: _PanelHost(
              builder: () => Theme(
                data: _Palette.themeFor(brightness),
                child: _ConsolePanel(
                  console: _console,
                  palette: palette,
                  brightness: brightness,
                  onToggleTheme: () => _toggleBrightness(brightness),
                  onClose: () => setState(() => _open = false),
                ),
              ),
            ),
          )
        else
          Positioned(
            left: position.dx,
            top: position.dy,
            child: GestureDetector(
              onPanUpdate: (details) => setState(() {
                final next = position + details.delta;
                _buttonPosition = Offset(
                  next.dx.clamp(0.0, maxX),
                  next.dy.clamp(0.0, maxY),
                );
              }),
              child: _ConsoleButton(
                console: _console,
                palette: palette,
                size: _buttonSize,
                onTap: () => setState(() => _open = true),
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Colors
// ---------------------------------------------------------------------------

class _Palette {
  const _Palette({
    required this.background,
    required this.surface,
    required this.border,
    required this.text,
    required this.muted,
    required this.accent,
    required this.buttonBackground,
    required this.buttonForeground,
    required this.debug,
    required this.info,
    required this.warning,
    required this.error,
  });

  final Color background;
  final Color surface;
  final Color border;
  final Color text;
  final Color muted;
  final Color accent;
  final Color buttonBackground;
  final Color buttonForeground;
  final Color debug;
  final Color info;
  final Color warning;
  final Color error;

  static const light = _Palette(
    background: Color(0xFFFFFFFF),
    surface: Color(0xFFF3F5F7),
    border: Color(0xFFE1E5EA),
    text: Color(0xFF1A1F24),
    muted: Color(0xFF66717C),
    accent: Color(0xFF2563EB),
    buttonBackground: Color(0xFF1F2933),
    buttonForeground: Color(0xFFFFFFFF),
    debug: Color(0xFF6B7280),
    info: Color(0xFF2563EB),
    warning: Color(0xFFB45309),
    error: Color(0xFFDC2626),
  );

  static const dark = _Palette(
    background: Color(0xFF0E1216),
    surface: Color(0xFF181D23),
    border: Color(0xFF29313A),
    text: Color(0xFFE6EAEE),
    muted: Color(0xFF8D98A3),
    accent: Color(0xFF60A5FA),
    buttonBackground: Color(0xFFE6EAEE),
    buttonForeground: Color(0xFF0E1216),
    debug: Color(0xFFA3ACB5),
    info: Color(0xFF60A5FA),
    warning: Color(0xFFFBBF24),
    error: Color(0xFFF87171),
  );

  static _Palette of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  // The console uses its own theme so the app's colors and fonts don't leak
  // into it.
  static final ThemeData _lightTheme = _buildTheme(light, Brightness.light);
  static final ThemeData _darkTheme = _buildTheme(dark, Brightness.dark);

  static ThemeData themeFor(Brightness brightness) =>
      brightness == Brightness.dark ? _darkTheme : _lightTheme;

  static ThemeData _buildTheme(_Palette p, Brightness brightness) => ThemeData(
        brightness: brightness,
        colorScheme: ColorScheme.fromSeed(
          seedColor: p.accent,
          brightness: brightness,
        ),
        scaffoldBackgroundColor: p.background,
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: p.accent,
          selectionColor: p.accent.withValues(alpha: 0.3),
          selectionHandleColor: p.accent,
        ),
      );

  Color level(LogLevel level) => switch (level) {
        LogLevel.debug => debug,
        LogLevel.info => info,
        LogLevel.warning => warning,
        LogLevel.error => error,
      };
}

const _mono = TextStyle(
  fontFamily: 'monospace',
  fontFamilyFallback: ['Menlo', 'Consolas', 'Roboto Mono', 'Courier New'],
);

String _levelLabel(LogLevel level) => switch (level) {
      LogLevel.debug => 'Debug',
      LogLevel.info => 'Info',
      LogLevel.warning => 'Warning',
      LogLevel.error => 'Error',
    };

// ---------------------------------------------------------------------------
// Floating button
// ---------------------------------------------------------------------------

class _ConsoleButton extends StatelessWidget {
  const _ConsoleButton({
    required this.console,
    required this.palette,
    required this.size,
    required this.onTap,
  });

  final DebugConsole console;
  final _Palette palette;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: console,
      builder: (context, _) {
        final errors =
            console.entries.where((e) => e.level == LogLevel.error).length;
        return Semantics(
          button: true,
          label: 'Open debug console',
          child: SizedBox.square(
            dimension: size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Material(
                  color: palette.buttonBackground,
                  elevation: 6,
                  shadowColor: Colors.black54,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    onTap: onTap,
                    borderRadius: BorderRadius.circular(16),
                    child: Center(
                      child: Icon(
                        Icons.terminal,
                        color: palette.buttonForeground,
                        size: 24,
                      ),
                    ),
                  ),
                ),
                if (errors > 0)
                  Positioned(
                    top: -6,
                    right: -6,
                    child: IgnorePointer(
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 20),
                        height: 20,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDC2626),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: Text(
                          errors > 99 ? '99+' : '$errors',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Panel
// ---------------------------------------------------------------------------

/// The overlay sits above the app's Navigator, so the panel gets its own
/// Overlay. Text fields and tooltips need one.
class _PanelHost extends StatefulWidget {
  const _PanelHost({required this.builder});

  final Widget Function() builder;

  @override
  State<_PanelHost> createState() => _PanelHostState();
}

class _PanelHostState extends State<_PanelHost> {
  late final OverlayEntry _entry =
      OverlayEntry(builder: (_) => widget.builder());

  @override
  void didUpdateWidget(_PanelHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Overlay entries don't rebuild with their parent, so ask explicitly
    // (for example after the theme changes).
    _entry.markNeedsBuild();
  }

  @override
  Widget build(BuildContext context) => Overlay(initialEntries: [_entry]);
}

class _ConsolePanel extends StatefulWidget {
  const _ConsolePanel({
    required this.console,
    required this.palette,
    required this.brightness,
    required this.onToggleTheme,
    required this.onClose,
  });

  final DebugConsole console;
  final _Palette palette;
  final Brightness brightness;
  final VoidCallback onToggleTheme;
  final VoidCallback onClose;

  @override
  State<_ConsolePanel> createState() => _ConsolePanelState();
}

class _ConsolePanelState extends State<_ConsolePanel> {
  final _search = TextEditingController();
  final Set<LogEntry> _expanded = {};
  LogLevel? _filter;
  String? _toast;
  Timer? _toastTimer;

  _Palette get p => widget.palette;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    _toastTimer?.cancel();
    super.dispose();
  }

  void _showToast(String message) {
    _toastTimer?.cancel();
    setState(() => _toast = message);
    _toastTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  void _copy(String text, String confirmation) {
    Clipboard.setData(ClipboardData(text: text));
    _showToast(confirmation);
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 32),
          child: child,
        ),
      ),
      child: Material(
        key: const ValueKey('debug-console-panel'),
        color: p.background,
        child: SafeArea(
          child: AnimatedBuilder(
            animation: widget.console,
            builder: (context, _) {
              final all = widget.console.entries;
              final query = _search.text.toLowerCase();
              final visible = all.where((entry) {
                if (_filter != null && entry.level != _filter) return false;
                return query.isEmpty ||
                    entry.message.toLowerCase().contains(query);
              }).toList();

              return Stack(
                children: [
                  Column(
                    children: [
                      _buildHeader(all.length),
                      _buildSearch(),
                      _buildFilters(all),
                      Divider(height: 1, thickness: 1, color: p.border),
                      Expanded(
                        child: visible.isEmpty
                            ? _buildEmpty(hasAnyLogs: all.isNotEmpty)
                            : ListView.builder(
                                // Newest at the bottom, like a terminal.
                                reverse: true,
                                itemCount: visible.length,
                                itemBuilder: (context, index) => _buildEntry(
                                    visible[visible.length - 1 - index]),
                              ),
                      ),
                    ],
                  ),
                  if (_toast != null) _buildToast(_toast!),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(int total) {
    final isDark = widget.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Debug console',
                  style: TextStyle(
                    color: p.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  total == 1 ? '1 log' : '$total logs',
                  style: TextStyle(color: p.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          _HeaderButton(
            icon: isDark ? Icons.lightbulb_outline : Icons.lightbulb,
            tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
            color: p.text,
            onPressed: widget.onToggleTheme,
          ),
          _HeaderButton(
            icon: Icons.copy_all_outlined,
            tooltip: 'Copy all logs',
            color: p.text,
            onPressed: total == 0
                ? null
                : () => _copy(
                      widget.console.export(),
                      total == 1 ? 'Copied 1 log' : 'Copied $total logs',
                    ),
          ),
          _HeaderButton(
            icon: Icons.delete_outline,
            tooltip: 'Clear logs',
            color: p.text,
            onPressed: total == 0
                ? null
                : () {
                    widget.console.clear();
                    _expanded.clear();
                  },
          ),
          _HeaderButton(
            icon: Icons.close,
            tooltip: 'Close',
            color: p.text,
            onPressed: widget.onClose,
          ),
        ],
      ),
    );
  }

  Widget _buildSearch() {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color, width: width),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: TextField(
        controller: _search,
        style: TextStyle(color: p.text, fontSize: 14),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          isDense: true,
          hintText: 'Search logs',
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

  Widget _buildFilters(List<LogEntry> all) {
    final counts = <LogLevel, int>{
      for (final level in LogLevel.values) level: 0
    };
    for (final entry in all) {
      counts[entry.level] = counts[entry.level]! + 1;
    }

    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        children: [
          _FilterChip(
            label: 'All',
            count: all.length,
            color: p.text,
            palette: p,
            selected: _filter == null,
            onTap: () => setState(() => _filter = null),
          ),
          for (final level in LogLevel.values)
            _FilterChip(
              label: _levelLabel(level),
              count: counts[level]!,
              color: p.level(level),
              palette: p,
              selected: _filter == level,
              showDot: true,
              onTap: () => setState(() => _filter = level),
            ),
        ],
      ),
    );
  }

  Widget _buildEmpty({required bool hasAnyLogs}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: p.surface,
                shape: BoxShape.circle,
                border: Border.all(color: p.border),
              ),
              child: Icon(
                hasAnyLogs ? Icons.search_off : Icons.receipt_long_outlined,
                color: p.muted,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              hasAnyLogs ? 'No matching logs' : 'No logs yet',
              style: TextStyle(
                color: p.text,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasAnyLogs
                  ? 'Try a different search or filter.'
                  : 'Logs from print() and DebugConsole.instance\nwill show up here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, fontSize: 13, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEntry(LogEntry entry) {
    final color = p.level(entry.level);
    final expanded = _expanded.contains(entry);
    final hasDetails = entry.error != null || entry.stackTrace != null;
    final isLong =
        entry.message.length > 160 || '\n'.allMatches(entry.message).length > 2;
    final canExpand = hasDetails || isLong;
    final isDark = widget.brightness == Brightness.dark;

    return Material(
      color: entry.level == LogLevel.error
          ? color.withValues(alpha: isDark ? 0.08 : 0.05)
          : Colors.transparent,
      child: InkWell(
        onTap: canExpand
            ? () => setState(() {
                  if (!_expanded.remove(entry)) _expanded.add(entry);
                })
            : null,
        onLongPress: () => _copy(entry.toString(), 'Copied log'),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: p.border, width: 0.5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _LevelBadge(label: entry.level.name, color: color),
                  const SizedBox(width: 8),
                  Text(
                    _formatTime(entry.time),
                    style: _mono.copyWith(color: p.muted, fontSize: 11.5),
                  ),
                  const Spacer(),
                  if (canExpand)
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                      color: p.muted,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                entry.message,
                maxLines: expanded ? null : 3,
                overflow: expanded ? null : TextOverflow.ellipsis,
                style:
                    _mono.copyWith(color: p.text, fontSize: 13, height: 1.45),
              ),
              if (expanded && hasDetails) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (entry.error != null)
                        Text(
                          '${entry.error}',
                          style: _mono.copyWith(
                            color: p.error,
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      if (entry.error != null && entry.stackTrace != null)
                        const SizedBox(height: 8),
                      if (entry.stackTrace != null)
                        Text(
                          '${entry.stackTrace}'.trimRight(),
                          style: _mono.copyWith(
                            color: p.muted,
                            fontSize: 11.5,
                            height: 1.4,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToast(String message) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 24,
      child: IgnorePointer(
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: p.buttonBackground,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(color: Colors.black26, blurRadius: 12),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check_circle, size: 16, color: p.buttonForeground),
                const SizedBox(width: 8),
                Text(
                  message,
                  style: TextStyle(
                    color: p.buttonForeground,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _formatTime(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}.'
        '${t.millisecond.toString().padLeft(3, '0')}';
  }
}

// ---------------------------------------------------------------------------
// Small pieces
// ---------------------------------------------------------------------------

class _HeaderButton extends StatelessWidget {
  const _HeaderButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: 21),
      tooltip: tooltip,
      color: color,
      disabledColor: color.withValues(alpha: 0.3),
      onPressed: onPressed,
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.color,
    required this.palette,
    required this.selected,
    required this.onTap,
    this.showDot = false,
  });

  final String label;
  final int count;
  final Color color;
  final _Palette palette;
  final bool selected;
  final bool showDot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final foreground = selected ? color : p.text;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected ? color.withValues(alpha: 0.14) : p.surface,
          shape: StadiumBorder(
            side: BorderSide(
              color: selected ? color.withValues(alpha: 0.7) : p.border,
            ),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showDot) ...[
                    Container(
                      width: 8,
                      height: 8,
                      decoration:
                          BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 7),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$count',
                    style: TextStyle(
                      color: selected ? color : p.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LevelBadge extends StatelessWidget {
  const _LevelBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
