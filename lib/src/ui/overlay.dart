import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../debug_console.dart';
import '../log_entry.dart';
import 'dev_tools.dart';
import 'home_page.dart';
import 'palette.dart';
import 'scope.dart';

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
  final _childKey = GlobalKey();
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _tools = DevTools();

  bool _isOpen = false;

  /// Set by the bulb button. Null means "use [DebugConsoleOverlay.themeMode]".
  Brightness? _brightnessOverride;

  /// Added to the app's current screen while the console is open, so the
  /// back button closes the console instead of that screen.
  LocalHistoryEntry? _backEntry;
  ModalRoute<dynamic>? _backRoute;

  String? _toast;
  Timer? _toastTimer;

  DebugConsole get _console => widget.console ?? DebugConsole.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tools.addListener(_onToolsChanged);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tools.removeListener(_onToolsChanged);
    _tools.dispose();
    _toastTimer?.cancel();
    // Wait until the current frame is done before changing the app's route.
    final entry = _backEntry;
    final route = _backRoute;
    _backEntry = null;
    _backRoute = null;
    if (entry != null && route != null) {
      scheduleMicrotask(() => _removeBackEntry(entry, route));
    }
    super.dispose();
  }

  void _onToolsChanged() => setState(() {});

  // ---------------------------------------------------------------------------
  // Opening, closing and the back button
  // ---------------------------------------------------------------------------

  void _open() {
    setState(() => _isOpen = true);
    _attachBackHandler();
  }

  void _close() {
    _detachBackHandler();
    setState(() => _isOpen = false);
  }

  /// Back pressed: go back inside the console first, then close it.
  void _goBack() {
    final navigator = _navigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      navigator.pop();
    } else {
      _close();
    }
  }

  NavigatorState? _findAppNavigator() {
    NavigatorState? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is StatefulElement && element.state is NavigatorState) {
        found = element.state as NavigatorState;
        return;
      }
      element.visitChildren(visit);
    }

    final root = _childKey.currentContext;
    if (root is Element) visit(root);
    return found;
  }

  void _attachBackHandler() {
    if (_backEntry != null) return;
    final navigator = _findAppNavigator();
    if (navigator == null) return;
    Route<dynamic>? top;
    navigator.popUntil((route) {
      top = route;
      return true; // stops right away, nothing is popped
    });
    final route = top;
    if (route is! ModalRoute) return;

    final entry = LocalHistoryEntry(
      impliesAppBarDismissal: false,
      onRemove: _onBackEntryRemoved,
    );
    _backEntry = entry;
    _backRoute = route;
    route.addLocalHistoryEntry(entry);
  }

  void _detachBackHandler() {
    final entry = _backEntry;
    final route = _backRoute;
    _backEntry = null;
    _backRoute = null;
    if (entry != null && route != null) _removeBackEntry(entry, route);
  }

  static void _removeBackEntry(LocalHistoryEntry entry, ModalRoute route) {
    // The app may have closed that screen already.
    if (route.navigator != null && route.isActive) entry.remove();
  }

  void _onBackEntryRemoved() {
    // Null means we removed it ourselves in _detachBackHandler.
    if (_backEntry == null) return;
    _backEntry = null;
    _backRoute = null;
    if (!_isOpen) return;
    _goBack();
    // Still open (a detail page was closed): keep catching the back button.
    if (_isOpen) scheduleMicrotask(_attachBackHandler);
  }

  // Fallback for apps where no Navigator was found.
  @override
  Future<bool> didPopRoute() async {
    if (!_isOpen || _backEntry != null) return false;
    _goBack();
    return true;
  }

  // ---------------------------------------------------------------------------
  // Theme and toast
  // ---------------------------------------------------------------------------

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
    final next = current == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    setState(() {
      // Switching back to the default goes back to following the app.
      _brightnessOverride = next == _defaultBrightness(context) ? null : next;
    });
  }

  void _showToast(String message) {
    _toastTimer?.cancel();
    setState(() => _toast = message);
    _toastTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final child = KeyedSubtree(key: _childKey, child: widget.child);
    if (!widget.enabled) return child;

    final brightness = _brightnessOverride ?? _defaultBrightness(context);
    final palette = ConsolePalette.of(brightness);

    return Stack(
      textDirection: TextDirection.ltr,
      children: [
        child,
        if (_tools.performanceOverlay)
          Positioned(
            left: 0,
            right: 0,
            top: MediaQuery.paddingOf(context).top,
            child: IgnorePointer(child: PerformanceOverlay.allEnabled()),
          ),
        // Kept in the tree while the console is open, so it remembers where
        // you dragged it.
        Positioned.fill(
          child: Visibility(
            visible: !_isOpen,
            maintainState: true,
            child: _FloatingButton(
              console: _console,
              palette: palette,
              onTap: _open,
            ),
          ),
        ),
        if (_isOpen)
          Positioned.fill(
            child: ConsoleScope(
              console: _console,
              palette: palette,
              tools: _tools,
              onToggleTheme: () => _toggleBrightness(brightness),
              onClose: _close,
              showToast: _showToast,
              // The console brings its own localizations and theme, so it
              // works whichever Material library version the app uses.
              child: Localizations(
                locale: const Locale('en', 'US'),
                delegates: const [
                  DefaultMaterialLocalizations.delegate,
                  DefaultWidgetsLocalizations.delegate,
                ],
                child: Theme(
                  data: palette.theme,
                  child: _ConsoleShell(
                    navigatorKey: _navigatorKey,
                    toast: _toast,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Shell: the console's own Navigator plus the toast
// -----------------------------------------------------------------------------

class _ConsoleShell extends StatelessWidget {
  const _ConsoleShell({required this.navigatorKey, required this.toast});

  final GlobalKey<NavigatorState> navigatorKey;
  final String? toast;

  @override
  Widget build(BuildContext context) {
    final p = ConsoleScope.of(context).palette;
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
      child: Stack(
        children: [
          // Detail pages are pushed onto this Navigator, separate from the
          // app's own.
          HeroControllerScope.none(
            child: Navigator(
              key: navigatorKey,
              onGenerateInitialRoutes: (_, _) => [
                MaterialPageRoute<void>(
                  builder: (_) => const ConsoleHomePage(),
                ),
              ],
            ),
          ),
          if (toast != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 24 + MediaQuery.paddingOf(context).bottom,
              child: IgnorePointer(
                child: Center(
                  child: Material(
                    color: p.buttonBackground,
                    elevation: 6,
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle,
                            size: 16,
                            color: p.buttonForeground,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            toast!,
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
              ),
            ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Floating button
// -----------------------------------------------------------------------------

/// The draggable button. It has its own state so dragging only rebuilds the
/// button, not the app under it.
class _FloatingButton extends StatefulWidget {
  const _FloatingButton({
    required this.console,
    required this.palette,
    required this.onTap,
  });

  final DebugConsole console;
  final ConsolePalette palette;
  final VoidCallback onTap;

  @override
  State<_FloatingButton> createState() => _FloatingButtonState();
}

class _FloatingButtonState extends State<_FloatingButton>
    with SingleTickerProviderStateMixin {
  static const double _size = 52;
  static const double _margin = 12;

  /// Null until the user drags it: then it starts at the top right.
  Offset? _position;
  bool _dragging = false;

  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  )..addListener(() => setState(() => _position = _settleAnimation!.value));
  Animation<Offset>? _settleAnimation;

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  /// Where the button may go: inside the safe area, away from the edges.
  Rect _bounds(Size area, EdgeInsets padding) {
    final left = padding.left + _margin;
    final top = padding.top + _margin;
    return Rect.fromLTRB(
      left,
      top,
      math.max(left, area.width - padding.right - _margin - _size),
      math.max(top, area.height - padding.bottom - _margin - _size),
    );
  }

  Offset _clamp(Offset p, Rect b) =>
      Offset(p.dx.clamp(b.left, b.right), p.dy.clamp(b.top, b.bottom));

  /// Top right, just below where an app bar usually is.
  Offset _defaultPosition(Rect b, EdgeInsets padding) =>
      Offset(b.right, padding.top + kToolbarHeight + 8);

  void _onDragEnd(DragEndDetails details, Rect bounds) {
    final from = _position!;
    final vx = details.velocity.pixelsPerSecond.dx;
    // A quick flick picks the side it was thrown to, otherwise the closest.
    final goRight = vx.abs() > 400 ? vx > 0 : from.dx > bounds.center.dx;
    final vy = details.velocity.pixelsPerSecond.dy;
    final to = _clamp(
      Offset(goRight ? bounds.right : bounds.left, from.dy + vy * 0.08),
      bounds,
    );
    _settleAnimation = Tween(
      begin: from,
      end: to,
    ).animate(CurvedAnimation(parent: _settle, curve: Curves.easeOutCubic));
    setState(() => _dragging = false);
    _settle.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final bounds = _bounds(constraints.biggest, padding);
        final position = _clamp(
          _position ?? _defaultPosition(bounds, padding),
          bounds,
        );

        return Stack(
          children: [
            Positioned(
              left: position.dx,
              top: position.dy,
              child: GestureDetector(
                onPanStart: (_) {
                  _settle.stop();
                  setState(() {
                    _dragging = true;
                    _position = position;
                  });
                },
                onPanUpdate: (details) => setState(() {
                  _position = _clamp(_position! + details.delta, bounds);
                }),
                onPanEnd: (details) => _onDragEnd(details, bounds),
                onPanCancel: () => setState(() => _dragging = false),
                child: AnimatedScale(
                  scale: _dragging ? 1.1 : 1,
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOut,
                  child: RepaintBoundary(
                    child: _ConsoleButton(
                      console: widget.console,
                      palette: widget.palette,
                      size: _size,
                      lifted: _dragging,
                      onTap: widget.onTap,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ConsoleButton extends StatelessWidget {
  const _ConsoleButton({
    required this.console,
    required this.palette,
    required this.size,
    required this.onTap,
    this.lifted = false,
  });

  final DebugConsole console;
  final ConsolePalette palette;
  final double size;
  final VoidCallback onTap;

  /// Bigger shadow while being dragged.
  final bool lifted;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: console,
      builder: (context, _) {
        final errors = console.entries
            .where((e) => e.level == LogLevel.error)
            .length;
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
                  elevation: lifted ? 12 : 6,
                  shadowColor: Colors.black54,
                  animationDuration: const Duration(milliseconds: 140),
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
