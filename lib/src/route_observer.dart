import 'package:flutter/widgets.dart';

import 'debug_console.dart';
import 'log_entry.dart';

/// Logs screen changes to a [DebugConsole].
///
/// Use [DebugConsole.navigatorObserver] instead of creating one yourself.
class DebugConsoleRouteObserver extends NavigatorObserver {
  DebugConsoleRouteObserver(this.console);

  final DebugConsole console;

  static String _name(Route<dynamic>? route) {
    if (route == null) return 'none';
    final name = route.settings.name;
    if (name != null && name.isNotEmpty) return name;
    return route.runtimeType.toString().replaceAll(RegExp(r'<.*>'), '');
  }

  void _log(String message) =>
      console.log(message, level: LogLevel.info, tag: 'route');

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _log('Opened ${_name(route)}  (from ${_name(previousRoute)})');

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _log('Closed ${_name(route)}  (back to ${_name(previousRoute)})');

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _log('Replaced ${_name(oldRoute)} with ${_name(newRoute)}');

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _log('Removed ${_name(route)}');
}
