// Keep the public Material API compatible with Flutter versions before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/seat.dart';
import '../render3d/arena_painter3d.dart';
import '../render3d/seat_view_3d_screen.dart';
import '../state/map_controller.dart';
import 'app_theme.dart';
import 'booking_views.dart';
import 'event_poster.dart';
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
    if (scale == _map.scale && (offset - _map.offset).distance < .01) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _map.setTransform(scale, offset);
      return;
    }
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

  void _open3D(Seat seat, {bool startInOrbit = false}) {
    _animation.stop();
    openSeatView3D(
      context,
      controller: _map,
      initialSeat: seat,
      initialMode:
          startInOrbit ? ArenaCameraMode.orbit : ArenaCameraMode.seatPov,
    );
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: encoreSystemStyle,
        child: Scaffold(
          backgroundColor: AppColors.ink,
          body: ColoredBox(
            color: AppColors.background,
            child: SafeArea(
              child: LayoutBuilder(
                builder: (context, bounds) {
                  final compact = bounds.maxHeight < 555;
                  final wide = bounds.maxWidth >= 720 ||
                      (bounds.maxWidth > bounds.maxHeight &&
                          bounds.maxWidth >= 600);
                  return AnimatedBuilder(
                    animation: _map,
                    builder: (context, _) => Column(
                      children: [
                        EventPoster(
                          compact: compact,
                          tight: bounds.maxHeight < 675,
                          ticketCount: _map.tickets.length,
                          onTickets: () => showTickets(
                            context,
                            _map,
                            onOpen3D: _open3D,
                          ),
                        ),
                        FilterBar(
                          controller: _map,
                          onFocus: _focus,
                          onOpen3D: _open3D,
                        ),
                        Expanded(
                          child: wide
                              ? Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        children: [
                                          Legend(controller: _map),
                                          Expanded(child: _canvas()),
                                        ],
                                      ),
                                    ),
                                    const VerticalDivider(width: 1),
                                    SizedBox(
                                      width:
                                          bounds.maxWidth >= 1000 ? 350 : 300,
                                      child: SeatBottomSheet(
                                        key: const Key('side-panel'),
                                        controller: _map,
                                        onFocus: _focus,
                                        onOpen3D: _open3D,
                                        sidePanel: true,
                                      ),
                                    ),
                                  ],
                                )
                              : Column(
                                  children: [
                                    Legend(controller: _map),
                                    Expanded(
                                      child: Stack(
                                        children: [
                                          Positioned.fill(
                                            bottom:
                                                SeatBottomSheet.collapsedHeight,
                                            child: _canvas(),
                                          ),
                                          Positioned.fill(
                                            child: SeatBottomSheet(
                                              key: const Key('bottom-sheet'),
                                              controller: _map,
                                              onFocus: _focus,
                                              onOpen3D: _open3D,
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
          ),
        ),
      );

  Widget _canvas() => MapCanvas(
        controller: _map,
        onAnimate: _animateTo,
        onInteractionStart: _animation.stop,
        onOpen3D: _open3D,
      );

  @override
  void dispose() {
    _animation.dispose();
    if (widget.controller == null) _map.dispose();
    super.dispose();
  }
}
