import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../debug_console.dart';
import 'dev_tools.dart';
import 'palette.dart';

/// Gives every console page access to shared state.
///
/// Pages live inside the console's own Navigator, which doesn't rebuild them
/// when the overlay rebuilds. Reading this scope makes them rebuild when the
/// theme changes.
class ConsoleScope extends InheritedWidget {
  const ConsoleScope({
    super.key,
    required this.console,
    required this.palette,
    required this.tools,
    required this.onToggleTheme,
    required this.onClose,
    required this.showToast,
    required super.child,
  });

  final DebugConsole console;
  final ConsolePalette palette;
  final DevTools tools;
  final VoidCallback onToggleTheme;
  final VoidCallback onClose;
  final void Function(String message) showToast;

  static ConsoleScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ConsoleScope>()!;

  /// Copies [text] and shows [confirmation].
  void copy(String text, [String confirmation = 'Copied']) {
    Clipboard.setData(ClipboardData(text: text));
    showToast(confirmation);
  }

  @override
  bool updateShouldNotify(ConsoleScope oldWidget) =>
      palette != oldWidget.palette ||
      console != oldWidget.console ||
      tools != oldWidget.tools;
}
