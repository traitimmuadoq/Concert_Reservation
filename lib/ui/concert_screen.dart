// Keep the public Material API compatible with Flutter versions before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/seat.dart';
import '../state/map_controller.dart';
import 'app_theme.dart';
import 'filter_bar.dart';
import 'legend.dart';
import 'map_canvas.dart';
import 'seat_bottom_sheet.dart';

class ConcertScreen extends StatefulWidget {
  const ConcertScreen({super.key, this.controller});
  final MapController? controller;
  @override
  State<ConcertScreen> createState() => _ConcertScreenState();
}

class _ConcertScreenState extends State<ConcertScreen>
    with SingleTickerProviderStateMixin {
  late final MapController _map = widget.controller ?? MapController();
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  )..addListener(_animateFrame);
  double _fromScale = 1, _toScale = 1;
  Offset _fromOffset = Offset.zero, _toOffset = Offset.zero;
  Size _animationViewport = Size.zero;

  void _animateTo(double scale, Offset offset) {
    _animation.stop();
    _animationViewport = _map.viewport;
    _fromScale = _map.scale;
    _toScale = scale;
    _fromOffset = _map.offset;
    _toOffset = offset;
    _animation.forward(from: 0);
  }

  void _animateFrame() {
    // A rotation invalidates a destination measured in the old viewport.
    if (_animationViewport != _map.viewport) {
      _animation.stop();
      return;
    }
    final t = Curves.easeInOutCubic.transform(_animation.value);
    _map.setTransform(
      _fromScale + (_toScale - _fromScale) * t,
      Offset.lerp(_fromOffset, _toOffset, t)!,
    );
  }

  void _focus(Seat seat) {
    final target = _map.focusTarget(seat.id);
    _animateTo(target.scale, target.offset);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, bounds) {
              final compact = bounds.maxHeight < 520;
              final wide = bounds.maxWidth >= 720 ||
                  (bounds.maxWidth > bounds.maxHeight &&
                      bounds.maxWidth >= 600);
              return AnimatedBuilder(
                animation: _map,
                builder: (context, _) => Column(
                  children: [
                    _header(context, compact),
                    FilterBar(controller: _map),
                    Expanded(
                      child: wide
                          ? Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: Column(
                                    children: [
                                      const Legend(),
                                      Expanded(child: _canvas()),
                                    ],
                                  ),
                                ),
                                const VerticalDivider(width: 1),
                                SizedBox(
                                  width: bounds.maxWidth >= 1000 ? 350 : 300,
                                  child: SeatBottomSheet(
                                    key: const Key('side-panel'),
                                    controller: _map,
                                    onFocus: _focus,
                                    sidePanel: true,
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              children: [
                                const Legend(),
                                Expanded(
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        bottom: 104 +
                                            MediaQuery.paddingOf(context)
                                                .bottom,
                                        child: _canvas(),
                                      ),
                                      Positioned.fill(
                                        child: Padding(
                                          padding: EdgeInsets.only(
                                            bottom:
                                                MediaQuery.paddingOf(context)
                                                    .bottom,
                                          ),
                                          child: SeatBottomSheet(
                                            key: const Key('bottom-sheet'),
                                            controller: _map,
                                            onFocus: _focus,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );

  Widget _canvas() => MapCanvas(
        controller: _map,
        onAnimate: _animateTo,
        onInteractionStart: _animation.stop,
      );

  Widget _header(BuildContext context, bool compact) => Padding(
        padding:
            EdgeInsets.fromLTRB(22, compact ? 10 : 20, 22, compact ? 4 : 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 29,
                  height: 29,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(
                    Icons.graphic_eq_rounded,
                    size: 21,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('encore',
                          style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1.3)),
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECE8FC),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'LIVE CONCERT',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            if (!compact) ...[
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      'Đêm rực rỡ',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                  ),
                  const Text(
                    'CHỌN VỊ TRÍ',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                '12.12.2026  ·  18:30  /  Sân vận động Thống Nhất',
                style: TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            ],
          ],
        ),
      );

  @override
  void dispose() {
    _animation.dispose();
    if (widget.controller == null) _map.dispose();
    super.dispose();
  }
}
