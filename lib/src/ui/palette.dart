import 'package:material_ui/material_ui.dart';

import '../log_entry.dart';
import '../network_entry.dart';

/// The console's colors for one brightness.
class ConsolePalette {
  const ConsolePalette({
    required this.brightness,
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
    required this.success,
    required this.warning,
    required this.error,
  });

  final Brightness brightness;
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
  final Color success;
  final Color warning;
  final Color error;

  bool get isDark => brightness == Brightness.dark;

  /// Page background behind cards. Slightly darker than [card] in light
  /// mode, so cards stand out.
  Color get canvas => isDark ? background : surface;

  /// Card fill.
  Color get card => isDark ? surface : background;

  /// Soft, layered shadow for cards.
  List<BoxShadow> get cardShadow => isDark
      ? const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ]
      : const [
          BoxShadow(
            color: Color(0x0F101828),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
          BoxShadow(
            color: Color(0x0A101828),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ];

  static const light = ConsolePalette(
    brightness: Brightness.light,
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
    success: Color(0xFF15803D),
    warning: Color(0xFFB45309),
    error: Color(0xFFDC2626),
  );

  static const dark = ConsolePalette(
    brightness: Brightness.dark,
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
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFBBF24),
    error: Color(0xFFF87171),
  );

  static ConsolePalette of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  Color level(LogLevel level) => switch (level) {
        LogLevel.debug => debug,
        LogLevel.info => info,
        LogLevel.warning => warning,
        LogLevel.error => error,
      };

  Color method(String method) => switch (method) {
        'GET' => info,
        'POST' => success,
        'PUT' || 'PATCH' => warning,
        'DELETE' => error,
        _ => debug,
      };

  Color status(NetworkEntry entry) {
    if (entry.status == NetworkStatus.failed) return error;
    final code = entry.statusCode;
    if (code == null) return muted;
    if (code >= 500) return error;
    if (code >= 400) return warning;
    if (code >= 300) return info;
    return success;
  }

  // The console uses its own theme so the app's colors and fonts don't leak
  // into it.
  static final ThemeData _lightTheme = _buildTheme(light);
  static final ThemeData _darkTheme = _buildTheme(dark);

  ThemeData get theme => isDark ? _darkTheme : _lightTheme;

  static ThemeData _buildTheme(ConsolePalette p) => ThemeData(
        brightness: p.brightness,
        colorScheme: ColorScheme.fromSeed(
          seedColor: p.accent,
          brightness: p.brightness,
          primary: p.accent,
          surface: p.background,
        ),
        scaffoldBackgroundColor: p.canvas,
        dividerColor: p.border,
        iconTheme: IconThemeData(color: p.text),
        appBarTheme: AppBarThemeData(
          backgroundColor: p.background,
          foregroundColor: p.text,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          // Based on the theme's title style so the font family is set.
          titleTextStyle: Typography.material2021()
              .englishLike
              .titleLarge!
              .merge(
                (p.isDark
                        ? Typography.material2021().white
                        : Typography.material2021().black)
                    .titleLarge,
              )
              .copyWith(
                color: p.text,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
        ),
        tabBarTheme: TabBarThemeData(
          labelColor: p.text,
          unselectedLabelColor: p.muted,
          indicatorColor: p.accent,
          dividerColor: p.border,
          labelStyle:
              const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          unselectedLabelStyle:
              const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        ),
        popupMenuTheme: PopupMenuThemeData(
          color: p.surface,
          textStyle: TextStyle(color: p.text, fontSize: 14),
        ),
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected) ? Colors.white : p.muted),
          trackColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected) ? p.accent : p.surface),
          trackOutlineColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? Colors.transparent
                  : p.border),
        ),
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: p.accent,
          selectionColor: p.accent.withValues(alpha: 0.3),
          selectionHandleColor: p.accent,
        ),
      );
}
