import 'package:flutter/gestures.dart';
// Keep the public Material API compatible with Flutter versions before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../state/map_controller.dart';
import 'app_theme.dart';
import 'venue_painter.dart';

class MapCanvas extends StatefulWidget {
  const MapCanvas({
    super.key,
    required this.controller,
    required this.onAnimate,
    required this.onInteractionStart,
  });
  final MapController controller;
  final void Function(double scale, Offset offset) onAnimate;
  final VoidCallback onInteractionStart;
  @override
  State<MapCanvas> createState() => _MapCanvasState();
}

class _MapCanvasState extends State<MapCanvas> {
  late final VenuePainter _painter = VenuePainter(widget.controller);
  Offset _anchor = Offset.zero;
  double _startScale = 1;

  void _tap(Offset point) {
    final result = widget.controller.tap(point);
    final message = switch (result) {
      TapResult.booked => 'Vị trí này đã được đặt. Hãy chọn vị trí còn trống.',
      TapResult.locked => 'Vị trí này đang tạm khóa.',
      TapResult.filtered => 'Vị trí không thuộc bộ lọc hiện tại.',
      _ => null,
    };
    if (message != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            duration: const Duration(seconds: 2),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final c = widget.controller;
          c.configureViewport(constraints.biggest);
          return Stack(
            children: [
              Positioned.fill(
                child: Listener(
                  onPointerSignal: (event) {
                    if (event is PointerScrollEvent) {
                      GestureBinding.instance.pointerSignalResolver.register(
                        event,
                        (resolved) {
                          widget.onInteractionStart();
                          final scroll = resolved as PointerScrollEvent;
                          c.transformAround(
                            worldAnchor: c.screenToWorld(scroll.localPosition),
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
                        _startScale = c.scale;
                      },
                      onScaleUpdate: (details) => c.transformAround(
                        worldAnchor: _anchor,
                        focalPoint: details.localFocalPoint,
                        scale: _startScale * details.scale,
                      ),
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
              Positioned(
                left: 16,
                top: 8,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(230),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      c.hasFilters
                          ? '${c.matchingCount} / 200 vị trí phù hợp'
                          : '200 vị trí · 3 khu vực',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 16,
                bottom: 12,
                child: Material(
                  color: Colors.white,
                  elevation: 2,
                  shadowColor: Colors.black12,
                  borderRadius: BorderRadius.circular(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Phóng to',
                        onPressed: () => _zoom(1.5),
                        icon: const Icon(Icons.add, size: 21),
                      ),
                      AnimatedBuilder(
                        animation: c.viewChanges,
                        builder: (context, _) => Text(
                          '${c.relativeZoom.toStringAsFixed(1)}×',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Thu nhỏ',
                        onPressed: () => _zoom(1 / 1.5),
                        icon: const Icon(Icons.remove, size: 21),
                      ),
                      const SizedBox(width: 30, child: Divider(height: 1)),
                      IconButton(
                        key: const Key('reset-view'),
                        tooltip: 'Đặt lại góc nhìn',
                        onPressed: () =>
                            widget.onAnimate(c.minScale, c.defaultOffset),
                        icon: const Icon(
                          Icons.center_focus_strong_outlined,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (c.hasFilters && c.matchingCount == 0)
                Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 55),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(245),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.search_off_rounded,
                          color: AppColors.muted,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Không có vị trí phù hợp',
                          textAlign: TextAlign.center,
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
          );
        },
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
    _painter.disposeResources();
    super.dispose();
  }
}
