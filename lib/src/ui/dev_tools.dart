import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The debug switches in the Tools tab. Most of them only work in debug
/// builds, because Flutter removes the code behind them in release.
class DevTools extends ChangeNotifier {
  bool _performanceOverlay = false;

  /// Shows Flutter's frame-time graphs on top of the app.
  bool get performanceOverlay => _performanceOverlay;
  set performanceOverlay(bool value) {
    _performanceOverlay = value;
    notifyListeners();
  }

  /// Draws the size and padding of every widget.
  bool get layoutBounds => debugPaintSizeEnabled;
  set layoutBounds(bool value) {
    debugPaintSizeEnabled = value;
    _repaintApp();
  }

  /// Draws text baselines.
  bool get baselines => debugPaintBaselinesEnabled;
  set baselines(bool value) {
    debugPaintBaselinesEnabled = value;
    _repaintApp();
  }

  /// Changes color every time an area repaints.
  bool get repaintRainbow => debugRepaintRainbowEnabled;
  set repaintRainbow(bool value) {
    debugRepaintRainbowEnabled = value;
    _repaintApp();
  }

  /// Makes every animation 5x slower.
  bool get slowAnimations => timeDilation != 1.0;
  set slowAnimations(bool value) {
    timeDilation = value ? 5.0 : 1.0;
    notifyListeners();
  }

  void _repaintApp() {
    // Same thing DevTools does: repaint everything so the flag shows up.
    void visit(RenderObject child) {
      child.markNeedsPaint();
      child.visitChildren(visit);
    }

    for (final view in RendererBinding.instance.renderViews) {
      view.visitChildren(visit);
    }
    notifyListeners();
  }

  /// Turns every switch off.
  void reset() {
    if (layoutBounds) layoutBounds = false;
    if (baselines) baselines = false;
    if (repaintRainbow) repaintRainbow = false;
    if (slowAnimations) slowAnimations = false;
    if (performanceOverlay) performanceOverlay = false;
  }
}
