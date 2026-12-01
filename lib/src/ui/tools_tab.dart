import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'scope.dart';
import 'widgets.dart';

/// Debug switches, like the ones in Flutter DevTools.
class ToolsTab extends StatelessWidget {
  const ToolsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = ConsoleScope.of(context);
    final p = scope.palette;
    final tools = scope.tools;

    return ListenableBuilder(
      listenable: tools,
      builder: (context, _) => ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          16 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (!kDebugMode)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.warning.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Most switches only work in debug builds.',
                style: TextStyle(color: p.warning, fontSize: 13),
              ),
            ),
          SectionCard(
            title: 'Layout',
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            child: Column(
              children: [
                _ToolSwitch(
                  icon: Icons.border_outer,
                  title: 'Layout bounds',
                  subtitle: 'Outline every widget and its padding',
                  value: tools.layoutBounds,
                  onChanged: (v) => tools.layoutBounds = v,
                ),
                _ToolSwitch(
                  icon: Icons.format_underlined,
                  title: 'Text baselines',
                  subtitle: 'Show where text sits, to check alignment',
                  value: tools.baselines,
                  onChanged: (v) => tools.baselines = v,
                ),
              ],
            ),
          ),
          SectionCard(
            title: 'Performance',
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            child: Column(
              children: [
                _ToolSwitch(
                  icon: Icons.show_chart,
                  title: 'Performance overlay',
                  subtitle:
                      'Frame-time graphs on top of the app. '
                      'Red bars are slow frames.',
                  value: tools.performanceOverlay,
                  onChanged: (v) => tools.performanceOverlay = v,
                ),
                _ToolSwitch(
                  icon: Icons.palette_outlined,
                  title: 'Repaint rainbow',
                  subtitle: 'Areas change color each time they repaint',
                  value: tools.repaintRainbow,
                  onChanged: (v) => tools.repaintRainbow = v,
                ),
              ],
            ),
          ),
          SectionCard(
            title: 'Animation',
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            child: _ToolSwitch(
              icon: Icons.slow_motion_video,
              title: 'Slow animations',
              subtitle: 'Play all animations 5× slower',
              value: tools.slowAnimations,
              onChanged: (v) => tools.slowAnimations = v,
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: TextButton.icon(
              onPressed: tools.reset,
              icon: Icon(Icons.restart_alt, size: 18, color: p.accent),
              label: Text(
                'Turn everything off',
                style: TextStyle(color: p.accent),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Close the console to see the effect on your app. '
            'The switches stay on until you turn them off.',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.muted, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }
}

class _ToolSwitch extends StatelessWidget {
  const _ToolSwitch({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = ConsoleScope.of(context).palette;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 20, color: value ? p.accent : p.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: p.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: p.muted,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
