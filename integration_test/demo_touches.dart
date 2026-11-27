import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// A recording-only layer showing the real pointer events that reach the app.
class DemoTouches extends StatefulWidget {
  const DemoTouches({super.key, required this.child});
  final Widget child;

  @override
  State<DemoTouches> createState() => _DemoTouchesState();
}

class _DemoTouchesState extends State<DemoTouches> {
  final _positions = <int, Offset>{};
  final _release = <int, Timer>{};

  void _show(PointerEvent event) {
    _release.remove(event.pointer)?.cancel();
    setState(() => _positions[event.pointer] = event.localPosition);
  }

  void _hide(PointerEvent event) {
    _release.remove(event.pointer)?.cancel();
    _release[event.pointer] = Timer(const Duration(milliseconds: 280), () {
      _release.remove(event.pointer);
      if (mounted) setState(() => _positions.remove(event.pointer));
    });
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _show,
        onPointerMove: _show,
        onPointerUp: _hide,
        onPointerCancel: _hide,
        child: Stack(
          textDirection: TextDirection.ltr,
          fit: StackFit.expand,
          children: [
            widget.child,
            IgnorePointer(
              child: CustomPaint(
                painter: _TouchPainter(_positions.values.toList()),
              ),
            ),
          ],
        ),
      );

  @override
  void dispose() {
    for (final timer in _release.values) {
      timer.cancel();
    }
    super.dispose();
  }
}

class _TouchPainter extends CustomPainter {
  _TouchPainter(this.positions);
  final List<Offset> positions;

  @override
  void paint(Canvas canvas, Size size) {
    final halo = Paint()
      ..color = const Color(0xEE171814)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final ring = Paint()
      ..color = const Color(0xFFD9FA47)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4;
    final dot = Paint()..color = const Color(0xFFD9FA47);
    for (final point in positions) {
      canvas.drawCircle(point, 10, halo);
      canvas.drawCircle(point, 10, ring);
      canvas.drawCircle(point, 2, halo);
      canvas.drawCircle(point, 2, dot);
    }
  }

  @override
  bool shouldRepaint(_TouchPainter oldDelegate) {
    if (oldDelegate.positions.length != positions.length) return true;
    for (var i = 0; i < positions.length; i++) {
      if (oldDelegate.positions[i] != positions[i]) return true;
    }
    return false;
  }
}
