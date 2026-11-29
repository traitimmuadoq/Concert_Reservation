import 'package:flutter/gestures.dart';
// Keep the public Material API compatible with Flutter versions before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/mock_venue.dart';
import '../data/seat.dart';
import '../state/map_controller.dart';
import 'app_theme.dart';
import 'venue_painter.dart';

class MapCanvas extends StatefulWidget {
  const MapCanvas({
    super.key,
    required this.controller,
    required this.onAnimate,
    required this.onInteractionStart,
    this.onOpen3D,
  });

  final MapController controller;
  final void Function(double scale, Offset offset) onAnimate;
  final VoidCallback onInteractionStart;
  final void Function(Seat seat, {bool startInOrbit})? onOpen3D;

  @override
  State<MapCanvas> createState() => _MapCanvasState();
}

class _MapCanvasState extends State<MapCanvas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
    value: 1.0,
  );
  late final VenuePainter _painter = VenuePainter(
    widget.controller,
    pulseListenable: _pulse,
    pulseProgress: () => _pulse.value,
  );

  Offset _anchor = Offset.zero;
  double _lastGestureScale = 1;
  int _lastSeenFeedbackSerial = 0;

  // Zero-delay double-tap detection for empty canvas zoom without slowing seat taps.
  DateTime? _lastEmptyTapAt;
  Offset? _lastEmptyTapPos;

  @override
  void initState() {
    super.initState();
    _lastSeenFeedbackSerial = widget.controller.feedbackSerial;
    widget.controller.addListener(_checkFeedbackPulse);
    widget.controller.viewChanges.addListener(_checkFeedbackPulse);
  }

  void _checkFeedbackPulse() {
    final serial = widget.controller.feedbackSerial;
    if (serial == _lastSeenFeedbackSerial) return;
    _lastSeenFeedbackSerial = serial;
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.value = 1.0;
      return;
    }
    _pulse.forward(from: 0.0);
  }

  void _updateGesture(ScaleUpdateDetails details) {
    final map = widget.controller;
    final scale = details.scale;
    if (scale <= 0 || !scale.isFinite) return;
    map.transformAround(
      worldAnchor: _anchor,
      focalPoint: details.localFocalPoint,
      scale: map.scale * scale / _lastGestureScale,
    );
    // Rebase after clamping so reversing direction responds immediately.
    _anchor = map.screenToWorld(details.localFocalPoint);
    _lastGestureScale = scale;
  }

  void _tap(Offset point) {
    final result = widget.controller.tap(point);
    if (result == TapResult.empty) {
      final now = DateTime.now();
      if (_lastEmptyTapAt != null &&
          _lastEmptyTapPos != null &&
          now.difference(_lastEmptyTapAt!) <=
              const Duration(milliseconds: 300) &&
          (point - _lastEmptyTapPos!).distance < 32) {
        _lastEmptyTapAt = null;
        _lastEmptyTapPos = null;
        _doubleTapZoomAt(point);
      } else {
        _lastEmptyTapAt = now;
        _lastEmptyTapPos = point;
      }
      return;
    }

    _lastEmptyTapAt = null;
    if (result == TapResult.selected || result == TapResult.removed) {
      HapticFeedback.selectionClick();
      return;
    }

    HapticFeedback.lightImpact();
    final message = switch (result) {
      TapResult.booked => 'Vị trí này đã được đặt. Hãy chọn vị trí còn trống.',
      TapResult.locked => 'Vị trí này đang tạm khóa.',
      TapResult.saving => 'Đang lưu vé. Vui lòng đợi.',
      TapResult.filtered => 'Vị trí không thuộc bộ lọc hiện tại.',
      _ => null,
    };
    if (message != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            content: Text(message),
            duration: const Duration(seconds: 2),
          ),
        );
    }
  }

  void _doubleTapZoomAt(Offset localPoint) {
    final c = widget.controller;
    HapticFeedback.selectionClick();
    if (c.relativeZoom >= 2.2) {
      widget.onAnimate(c.minScale, c.defaultOffset);
      return;
    }
    final targetScale =
        (c.minScale * 2.8).clamp(c.minScale, c.maxScale).toDouble();
    final worldPt = c.screenToWorld(localPoint);
    final center = c.viewport.center(Offset.zero);
    widget.onAnimate(
      targetScale,
      c.clampOffset(center - worldPt * targetScale, targetScale),
    );
  }

  Seat? _previewCandidate(MapController c) {
    if (c.focusedId != null) return c.seatById(c.focusedId!);
    if (c.selectedSeats.isNotEmpty) return c.selectedSeats.last;
    return null;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final c = widget.controller;
          const toolbarHeight = 44.0;
          final height = (constraints.maxHeight - toolbarHeight)
              .clamp(0.0, double.infinity);
          c.configureViewport(Size(constraints.maxWidth, height));
          final candidate = _previewCandidate(c);

          return ColoredBox(
            color: AppColors.paper,
            child: Stack(
              children: [
                Positioned.fill(
                  bottom: toolbarHeight,
                  child: Listener(
                    onPointerSignal: (event) {
                      if (event is PointerScrollEvent &&
                          event.scrollDelta.dy != 0) {
                        GestureBinding.instance.pointerSignalResolver.register(
                          event,
                          (resolved) {
                            widget.onInteractionStart();
                            final scroll = resolved as PointerScrollEvent;
                            c.transformAround(
                              worldAnchor:
                                  c.screenToWorld(scroll.localPosition),
                              focalPoint: scroll.localPosition,
                              scale: c.scale *
                                  (scroll.scrollDelta.dy < 0 ? 1.15 : 1 / 1.15),
                            );
                          },
                        );
                      }
                    },
                    child: Semantics(
                      label:
                          'Sơ đồ 200 vị trí. Kéo để di chuyển, dùng hai ngón để thu phóng, chạm để chọn.',
                      child: GestureDetector(
                        key: const Key('map-gestures'),
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (details) => _tap(details.localPosition),
                        onScaleStart: (details) {
                          // Stop an ongoing reset/focus animation before direct manipulation.
                          widget.onInteractionStart();
                          _anchor = c.screenToWorld(details.localFocalPoint);
                          _lastGestureScale = 1;
                        },
                        onScaleUpdate: _updateGesture,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            key: const Key('venue-canvas'),
                            painter: _painter,
                            size: Size.infinite,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Always-discoverable 1-tap 3D entry pill at top-right of canvas:
                // dives into Seat POV when a seat is focused/selected, or opens
                // 360° Arena Orbit directly when exploring before picking!
                if (widget.onOpen3D != null && height > 140)
                  Positioned(
                    top: 8,
                    right: 10,
                    child: Material(
                      color: AppColors.ink,
                      elevation: 2,
                      child: InkWell(
                        key: const Key('open-3d-canvas'),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          if (candidate != null) {
                            widget.onOpen3D!(candidate, startInOrbit: false);
                          } else {
                            widget.onOpen3D!(
                              c.showcaseSeatForZone(SeatZone.vip),
                              startInOrbit: true,
                            );
                          }
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.view_in_ar_rounded,
                                size: 15,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                candidate != null
                                    ? '3D · ${candidate.id}'
                                    : 'Khám phá 3D',
                                style: monoStyle.copyWith(
                                  color: AppColors.paper,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // Interactive Minimap appearing cleanly when zoomed deep (>= 2.1×).
                if (height > 170 && constraints.maxWidth > 260)
                  Positioned(
                    right: 10,
                    bottom: toolbarHeight + 10,
                    child: _VenueMinimap(
                      controller: c,
                      onJump: (offset) {
                        widget.onInteractionStart();
                        c.setTransform(c.scale, offset);
                      },
                    ),
                  ),

                // Bottom map controls toolbar.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: toolbarHeight,
                  child: Material(
                    color: AppColors.background,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: AppColors.line)),
                      ),
                      child: Row(
                        children: [
                          const SizedBox(width: 6),
                          // Sightline heatmap quick toggle.
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                key: const Key('toggle-heatmap'),
                                style: TextButton.styleFrom(
                                  backgroundColor: c.showHeatmap
                                      ? AppColors.primary
                                      : Colors.transparent,
                                  foregroundColor: AppColors.ink,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 4,
                                  ),
                                  minimumSize: const Size(0, 32),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: const RoundedRectangleBorder(),
                                ),
                                onPressed: () {
                                  HapticFeedback.selectionClick();
                                  c.toggleHeatmap();
                                },
                                icon: Icon(
                                  Icons.wb_sunny_outlined,
                                  size: 15,
                                  color: c.showHeatmap
                                      ? AppColors.ink
                                      : AppColors.muted,
                                ),
                                label: Text(
                                  'Tầm nhìn',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: c.showHeatmap
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          _tool(
                            Icons.remove,
                            'Thu nhỏ',
                            () => _zoom(1 / 1.5),
                          ),
                          _ZoomReadout(controller: c),
                          _tool(Icons.add, 'Phóng to', () => _zoom(1.5)),
                          const VerticalDivider(
                            width: 1,
                            indent: 8,
                            endIndent: 8,
                          ),
                          _tool(
                            Icons.center_focus_strong,
                            'Đặt lại góc nhìn',
                            () {
                              HapticFeedback.selectionClick();
                              widget.onAnimate(c.minScale, c.defaultOffset);
                            },
                            key: const Key('reset-view'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                if (c.hasFilters && c.matchingCount == 0)
                  Align(
                    alignment: const Alignment(0, -.9),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: AppColors.paper,
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 5,
                        children: [
                          const Text(
                            'Không có vị trí phù hợp',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 11),
                          ),
                          TextButton(
                            onPressed: c.clearFilters,
                            child: const Text('Xóa bộ lọc'),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      );

  Widget _tool(IconData icon, String label, VoidCallback press, {Key? key}) =>
      IconButton(
        key: key,
        tooltip: label,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: 38, height: 42),
        padding: EdgeInsets.zero,
        onPressed: press,
        icon: Icon(icon, size: 19),
      );

  void _zoom(double factor) {
    final c = widget.controller;
    final target = (c.scale * factor).clamp(c.minScale, c.maxScale).toDouble();
    final center = c.viewport.center(Offset.zero);
    widget.onAnimate(
      target,
      c.clampOffset(center - c.screenToWorld(center) * target, target),
    );
  }

  @override
  void dispose() {
    widget.controller.removeListener(_checkFeedbackPulse);
    widget.controller.viewChanges.removeListener(_checkFeedbackPulse);
    _pulse.dispose();
    _painter.disposeResources();
    super.dispose();
  }
}

class _VenueMinimap extends StatefulWidget {
  const _VenueMinimap({required this.controller, required this.onJump});
  final MapController controller;
  final ValueChanged<Offset> onJump;

  @override
  State<_VenueMinimap> createState() => _VenueMinimapState();
}

class _VenueMinimapState extends State<_VenueMinimap> {
  static const _size = Size(88, 70);

  @override
  void initState() {
    super.initState();
    widget.controller.viewChanges.addListener(_refresh);
    widget.controller.addListener(_refresh);
  }

  @override
  void didUpdateWidget(_VenueMinimap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.viewChanges.removeListener(_refresh);
      oldWidget.controller.removeListener(_refresh);
      widget.controller.viewChanges.addListener(_refresh);
      widget.controller.addListener(_refresh);
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _jumpToLocal(Offset local) {
    final c = widget.controller;
    final wx = (local.dx / _size.width).clamp(0.0, 1.0) * MockVenue.size.width;
    final wy =
        (local.dy / _size.height).clamp(0.0, 1.0) * MockVenue.size.height;
    final center = c.viewport.center(Offset.zero);
    widget.onJump(center - Offset(wx, wy) * c.scale);
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.controller.relativeZoom >= 2.1;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        duration:
            reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
        opacity: visible ? 1.0 : 0.0,
        child: GestureDetector(
          key: const Key('venue-minimap'),
          onTapDown: (d) => _jumpToLocal(d.localPosition),
          onPanUpdate: (d) => _jumpToLocal(d.localPosition),
          child: Container(
            width: _size.width,
            height: _size.height,
            decoration: BoxDecoration(
              color: const Color(0xEBFAF7ED),
              border: Border.all(color: AppColors.ink, width: 1.2),
            ),
            child: CustomPaint(
              painter: _MinimapPainter(widget.controller),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    widget.controller.viewChanges.removeListener(_refresh);
    widget.controller.removeListener(_refresh);
    super.dispose();
  }
}

class _MinimapPainter extends CustomPainter {
  _MinimapPainter(this.controller);
  final MapController controller;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / MockVenue.size.width;
    final sy = size.height / MockVenue.size.height;
    final p = Paint();

    // Stage bar.
    p.color = AppColors.ink;
    canvas.drawRect(
      Rect.fromLTWH(
        MockVenue.stage.left * sx,
        MockVenue.stage.top * sy,
        MockVenue.stage.width * sx,
        MockVenue.stage.height * sy,
      ),
      p,
    );

    // 3 zone blocks.
    for (final s in MockVenue.sections) {
      p.color = AppColors.zone(s.zone).withAlpha(65);
      canvas.drawRect(
        Rect.fromLTWH(
          s.bounds.left * sx,
          s.bounds.top * sy,
          s.bounds.width * sx,
          s.bounds.height * sy,
        ),
        p,
      );
    }

    // Selected seat lime dots.
    p.color = AppColors.primary;
    for (final seat in controller.selectedSeats) {
      canvas.drawCircle(
        Offset(seat.rect.center.dx * sx, seat.rect.center.dy * sy),
        2.3,
        p,
      );
    }

    // Live viewport lens box.
    final v = controller.visibleWorld;
    final viewRect = Rect.fromLTRB(
      (v.left * sx).clamp(0.0, size.width),
      (v.top * sy).clamp(0.0, size.height),
      (v.right * sx).clamp(0.0, size.width),
      (v.bottom * sy).clamp(0.0, size.height),
    );
    canvas.drawRect(
      viewRect,
      Paint()
        ..color = AppColors.ink
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_MinimapPainter oldDelegate) => true;
}

class _ZoomReadout extends StatefulWidget {
  const _ZoomReadout({required this.controller});
  final MapController controller;

  @override
  State<_ZoomReadout> createState() => _ZoomReadoutState();
}

class _ZoomReadoutState extends State<_ZoomReadout> {
  late int _tenths;

  int get _current => (widget.controller.relativeZoom * 10).round();

  @override
  void initState() {
    super.initState();
    _tenths = _current;
    widget.controller.viewChanges.addListener(_update);
  }

  @override
  void didUpdateWidget(_ZoomReadout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller.viewChanges.removeListener(_update);
      widget.controller.viewChanges.addListener(_update);
    }
    _tenths = _current;
  }

  void _update() {
    final tenths = _current;
    if (tenths != _tenths) setState(() => _tenths = tenths);
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 37,
        child: Text(
          '${(_tenths / 10).toStringAsFixed(1)}×',
          textAlign: TextAlign.center,
          style: monoStyle,
        ),
      );

  @override
  void dispose() {
    widget.controller.viewChanges.removeListener(_update);
    super.dispose();
  }
}
