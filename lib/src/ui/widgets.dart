import 'package:material_ui/material_ui.dart';

import 'scope.dart';

const consoleMono = TextStyle(
  fontFamily: 'monospace',
  fontFamilyFallback: ['Menlo', 'Consolas', 'Roboto Mono', 'Courier New'],
);

String formatTime(DateTime t) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}.'
      '${t.millisecond.toString().padLeft(3, '0')}';
}

String formatDateTime(DateTime t) =>
    '${t.year}-${t.month.toString().padLeft(2, '0')}-'
    '${t.day.toString().padLeft(2, '0')}  ${formatTime(t)}';

String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

String formatDuration(Duration d) {
  final ms = d.inMilliseconds;
  if (ms < 1000) return '$ms ms';
  return '${(ms / 1000).toStringAsFixed(2)} s';
}

/// An icon button in a header or app bar.
class ConsoleIconButton extends StatelessWidget {
  const ConsoleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  /// Icon color. Defaults to the palette's text color.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = ConsoleScope.of(context).palette;
    return IconButton(
      icon: Icon(icon, size: 21),
      tooltip: tooltip,
      color: color ?? p.text,
      disabledColor: p.text.withValues(alpha: 0.3),
      onPressed: onPressed,
    );
  }
}

/// A small colored label, like `INFO` or `GET`.
class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, required this.color});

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
          height: 1.3,
        ),
      ),
    );
  }
}

/// A rounded filter button with an optional dot and a count.
class ConsoleFilterChip extends StatelessWidget {
  const ConsoleFilterChip({
    super.key,
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
    this.showDot = true,
  });

  final String label;
  final int count;
  final Color color;
  final bool selected;
  final bool showDot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = ConsoleScope.of(context).palette;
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
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                  ],
                  Text(
                    label,
                    style: TextStyle(
                      color: selected ? color : p.text,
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

/// A centered icon with a title and hint, for empty lists.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final p = ConsoleScope.of(context).palette;
    return Center(
      child: SingleChildScrollView(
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
              child: Icon(icon, color: p.muted),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(
                color: p.text,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, fontSize: 13, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

/// A tappable list card with a border, soft shadow and a colored strip on
/// the left.
class ConsoleCard extends StatelessWidget {
  const ConsoleCard({
    super.key,
    required this.child,
    required this.accent,
    this.highlight = false,
    this.onTap,
    this.onLongPress,
  });

  final Widget child;

  /// Color of the strip on the left edge.
  final Color accent;

  /// Tints the card with [accent], for errors.
  final bool highlight;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final p = ConsoleScope.of(context).palette;
    final radius = BorderRadius.circular(14);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: p.cardShadow,
        ),
        child: Material(
          color: highlight
              ? Color.alphaBlend(
                  accent.withValues(alpha: p.isDark ? 0.10 : 0.05),
                  p.card,
                )
              : p.card,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: highlight ? accent.withValues(alpha: 0.35) : p.border,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                  child: child,
                ),
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 3,
                  child: ColoredBox(color: accent),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A rounded card with a small title and an optional copy button.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.copyText,
    this.padding = const EdgeInsets.fromLTRB(14, 6, 6, 14),
  });

  final String title;
  final Widget child;
  final String? copyText;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final scope = ConsoleScope.of(context);
    final p = scope.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: padding,
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
        boxShadow: p.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 40,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title.toUpperCase(),
                    style: TextStyle(
                      color: p.muted,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                if (copyText != null && copyText!.isNotEmpty)
                  IconButton(
                    tooltip: 'Copy ${title.toLowerCase()}',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.copy_rounded, size: 17, color: p.muted),
                    onPressed: () =>
                        scope.copy(copyText!, 'Copied ${title.toLowerCase()}'),
                  ),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.only(right: 8), child: child),
        ],
      ),
    );
  }
}

/// Monospace text the user can select.
class CodeText extends StatelessWidget {
  const CodeText(this.text, {super.key, this.color, this.fontSize = 12.5});

  final String text;
  final Color? color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = ConsoleScope.of(context).palette;
    return SelectableText(
      text,
      style: consoleMono.copyWith(
        color: color ?? p.text,
        fontSize: fontSize,
        height: 1.45,
      ),
    );
  }
}

/// Muted placeholder text, such as "No body".
class MutedText extends StatelessWidget {
  const MutedText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final p = ConsoleScope.of(context).palette;
    return Text(
      text,
      style: TextStyle(
        color: p.muted,
        fontSize: 13,
        fontStyle: FontStyle.italic,
      ),
    );
  }
}

/// Key and value pairs, one under the other so long values stay readable.
class KeyValueList extends StatelessWidget {
  const KeyValueList(this.values, {super.key, this.emptyText = 'None'});

  final Map<String, String> values;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final p = ConsoleScope.of(context).palette;
    if (values.isEmpty) return MutedText(emptyText);
    final entries = values.entries.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < entries.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          Text(
            entries[i].key,
            style: consoleMono.copyWith(
              color: p.muted,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          CodeText(entries[i].value),
        ],
      ],
    );
  }
}

/// Label on the left, value on the right. For short values.
class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final p = ConsoleScope.of(context).palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: TextStyle(color: p.muted, fontSize: 13)),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: TextStyle(
                color: valueColor ?? p.text,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
