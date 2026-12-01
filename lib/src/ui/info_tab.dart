import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../platform/system_info.dart';
import 'scope.dart';
import 'widgets.dart';

/// App, device, performance and memory details.
class InfoTab extends StatefulWidget {
  const InfoTab({super.key});

  @override
  State<InfoTab> createState() => _InfoTabState();
}

class _InfoTabState extends State<InfoTab> {
  static const _keptFrames = 120;

  final List<FrameTiming> _frames = [];
  DateTime? _lastFrameBatch;
  int _framesLastSecond = 0;
  final List<DateTime> _frameArrivals = [];
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    // Memory and FPS change all the time, so refresh once a second.
    _refresh = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(_updateFps);
    });
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _refresh?.cancel();
    super.dispose();
  }

  void _onTimings(List<FrameTiming> timings) {
    final now = DateTime.now();
    _lastFrameBatch = now;
    _frames.addAll(timings);
    if (_frames.length > _keptFrames) {
      _frames.removeRange(0, _frames.length - _keptFrames);
    }
    for (var i = 0; i < timings.length; i++) {
      _frameArrivals.add(now);
    }
  }

  void _updateFps() {
    final cutoff = DateTime.now().subtract(const Duration(seconds: 1));
    _frameArrivals.removeWhere((t) => t.isBefore(cutoff));
    _framesLastSecond = _frameArrivals.length;
  }

  @override
  Widget build(BuildContext context) {
    final scope = ConsoleScope.of(context);
    final p = scope.palette;
    final media = MediaQuery.of(context);
    final view = View.of(context);
    final locale = Localizations.maybeLocaleOf(context);

    final buildMode = kReleaseMode
        ? 'Release'
        : kProfileMode
        ? 'Profile'
        : 'Debug';

    final app = <String, String>{
      'Build mode': buildMode,
      ...platformDetails(),
      'App locale': locale?.toLanguageTag() ?? 'Unknown',
    };

    final size = media.size;
    final physical = view.physicalSize;
    final padding = media.padding;
    final screen = <String, String>{
      'Screen size':
          '${size.width.toStringAsFixed(0)} × ${size.height.toStringAsFixed(0)} dp',
      'Resolution':
          '${physical.width.toStringAsFixed(0)} × ${physical.height.toStringAsFixed(0)} px',
      'Pixel ratio': media.devicePixelRatio.toStringAsFixed(2),
      'Refresh rate': '${view.display.refreshRate.toStringAsFixed(0)} Hz',
      'Orientation': media.orientation.name,
      'Safe area':
          'top ${padding.top.toStringAsFixed(0)}, bottom ${padding.bottom.toStringAsFixed(0)}, '
          'left ${padding.left.toStringAsFixed(0)}, right ${padding.right.toStringAsFixed(0)}',
      'Text scale': '${media.textScaler.scale(1).toStringAsFixed(2)}×',
      'Device theme': media.platformBrightness.name,
    };

    // Performance
    final budgetMs = 1000 / view.display.refreshRate;
    double avg(Duration Function(FrameTiming) pick) => _frames.isEmpty
        ? 0
        : _frames.map((f) => pick(f).inMicroseconds).reduce((a, b) => a + b) /
              _frames.length /
              1000;
    final buildMs = avg((f) => f.buildDuration);
    final rasterMs = avg((f) => f.rasterDuration);
    final slowFrames = _frames
        .where(
          (f) =>
              f.buildDuration.inMicroseconds / 1000 > budgetMs ||
              f.rasterDuration.inMicroseconds / 1000 > budgetMs,
        )
        .length;
    final idle =
        _lastFrameBatch == null ||
        DateTime.now().difference(_lastFrameBatch!) >
            const Duration(seconds: 2);

    Color timeColor(double ms) => ms > budgetMs
        ? p.error
        : ms > budgetMs * 0.75
        ? p.warning
        : p.success;

    final current = currentMemoryBytes();
    final peak = peakMemoryBytes();

    String section(Map<String, String> values) =>
        values.entries.map((e) => '${e.key}: ${e.value}').join('\n');

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        SectionCard(
          title: 'Performance',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _BigStat(
                    label: 'Frames / sec',
                    value: idle ? '–' : '$_framesLastSecond',
                    hint: idle ? 'Idle' : null,
                  ),
                  _BigStat(
                    label: 'Build',
                    value: _frames.isEmpty ? '–' : buildMs.toStringAsFixed(1),
                    unit: 'ms',
                    color: _frames.isEmpty ? null : timeColor(buildMs),
                  ),
                  _BigStat(
                    label: 'Raster',
                    value: _frames.isEmpty ? '–' : rasterMs.toStringAsFixed(1),
                    unit: 'ms',
                    color: _frames.isEmpty ? null : timeColor(rasterMs),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              InfoRow(
                label: 'Slow frames',
                value: '$slowFrames of last ${_frames.length}',
                valueColor: slowFrames > 0 ? p.warning : null,
              ),
              InfoRow(
                label: 'Frame budget',
                value: '${budgetMs.toStringAsFixed(1)} ms',
              ),
              if (kDebugMode) ...[
                const SizedBox(height: 6),
                Text(
                  'Debug builds are much slower than release. Run with '
                  '--profile for real numbers.',
                  style: TextStyle(color: p.muted, fontSize: 12, height: 1.4),
                ),
              ],
            ],
          ),
        ),
        SectionCard(
          title: 'Memory',
          child: current == null
              ? const MutedText('Not available on this platform')
              : Column(
                  children: [
                    InfoRow(label: 'In use now', value: formatBytes(current)),
                    if (peak != null)
                      InfoRow(label: 'Highest', value: formatBytes(peak)),
                  ],
                ),
        ),
        SectionCard(
          title: 'App & device',
          copyText: section(app),
          child: Column(
            children: [
              for (final e in app.entries)
                InfoRow(label: e.key, value: e.value),
            ],
          ),
        ),
        SectionCard(
          title: 'Screen',
          copyText: section(screen),
          child: Column(
            children: [
              for (final e in screen.entries)
                InfoRow(label: e.key, value: e.value),
            ],
          ),
        ),
      ],
    );
  }
}

class _BigStat extends StatelessWidget {
  const _BigStat({
    required this.label,
    required this.value,
    this.unit,
    this.hint,
    this.color,
  });

  final String label;
  final String value;
  final String? unit;
  final String? hint;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = ConsoleScope.of(context).palette;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: p.muted, fontSize: 12)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: color ?? p.text,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (unit != null || hint != null) ...[
                const SizedBox(width: 4),
                Text(
                  unit ?? hint!,
                  style: TextStyle(color: p.muted, fontSize: 12),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
