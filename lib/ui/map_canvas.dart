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
      TapResult.saving => 'Đang lưu vé. Vui lòng đợi.',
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
          const toolbarHeight = 42.0;
          final height = (constraints.maxHeight - toolbarHeight)
              .clamp(0.0, double.infinity);
          c.configureViewport(Size(constraints.maxWidth, height));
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
                          GestureBinding.instance.pointerSignalResolver
                              .register(
                            event,
                            (resolved) {
                              widget.onInteractionStart();
                              final scroll = resolved as PointerScrollEvent;
                              c.transformAround(
                                worldAnchor:
                                    c.screenToWorld(scroll.localPosition),
                                focalPoint: scroll.localPosition,
                                scale: c.scale *
                                    (scroll.scrollDelta.dy < 0
                                        ? 1.15
                                        : 1 / 1.15),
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
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: toolbarHeight,
                    child: Material(
                      color: AppColors.background,
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                            border:
                                Border(top: BorderSide(color: AppColors.line))),
                        child: Row(
                          children: [
                            const SizedBox(width: 15),
                            const Expanded(
                              child: Text('Kéo · Chụm để zoom',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      fontSize: 10, color: AppColors.muted)),
                            ),
                            _tool(
                                Icons.remove, 'Thu nhỏ', () => _zoom(1 / 1.5)),
                            AnimatedBuilder(
                              animation: c.viewChanges,
                              builder: (context, _) => SizedBox(
                                width: 37,
                                child: Text(
                                    '${c.relativeZoom.toStringAsFixed(1)}×',
                                    textAlign: TextAlign.center,
                                    style: monoStyle),
                              ),
                            ),
                            _tool(Icons.add, 'Phóng to', () => _zoom(1.5)),
                            const VerticalDivider(
                                width: 1, indent: 8, endIndent: 8),
                            _tool(
                                Icons.center_focus_strong,
                                'Đặt lại góc nhìn',
                                () => widget.onAnimate(
                                    c.minScale, c.defaultOffset),
                                key: const Key('reset-view')),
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
                            const Text('Không có vị trí phù hợp',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 11)),
                            TextButton(
                                onPressed: c.clearFilters,
                                child: const Text('Xóa bộ lọc')),
                          ],
                        ),
                      ),
                    ),
                ],
              ));
        },
      );

  Widget _tool(IconData icon, String label, VoidCallback press, {Key? key}) =>
      IconButton(
          key: key,
          tooltip: label,
          onPressed: press,
          icon: Icon(icon, size: 20));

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
