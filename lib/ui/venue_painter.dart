// Keep the public Material API compatible with Flutter versions before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/mock_venue.dart';
import '../data/seat.dart';
import '../state/map_controller.dart';
import 'app_theme.dart';

/// One painter for the entire venue; geometry, paints and text are cached.
class VenuePainter extends CustomPainter {
  VenuePainter(this.controller)
      : super(repaint: Listenable.merge([controller, controller.viewChanges])) {
    for (final zone in SeatZone.values) {
      final color = AppColors.zone(zone);
      _fills[zone] = Paint()..color = color;
      _dimFills[zone] = Paint()..color = color.withAlpha(40);
      _sectionFills[zone] = Paint()..color = color.withAlpha(12);
      _label(zone.label.toUpperCase(), 25, color, FontWeight.w800);
      _label(
        '${zone.label.toUpperCase()}  ·  ${money(zone.price)}',
        22,
        color,
        FontWeight.w700,
      );
    }
    _label('SÂN KHẤU', 28, Colors.white, FontWeight.w800);
    _label('THE NIGHT WE SHINE', 14, const Color(0xFFCDC7EC), FontWeight.w500);
    _label('LỐI VÀO', 15, AppColors.muted, FontWeight.w600);
    for (final seat in controller.seats) {
      _label(seat.col.toString(), 12, Colors.white, FontWeight.w700);
      final center = seat.rect.center;
      _checks[seat.id] = Path()
        ..moveTo(center.dx - 7, center.dy)
        ..lineTo(center.dx - 2, center.dy + 5)
        ..lineTo(center.dx + 8, center.dy - 6);
      _crosses[seat.id] = Path()
        ..moveTo(center.dx - 5, center.dy - 5)
        ..lineTo(center.dx + 5, center.dy + 5)
        ..moveTo(center.dx + 5, center.dy - 5)
        ..lineTo(center.dx - 5, center.dy + 5);
      _rowShapes[seat.id] = RRect.fromRectAndRadius(
        Rect.fromLTWH(seat.rect.left + 3, seat.rect.bottom - 4, 24, 2),
        const Radius.circular(1),
      );
    }
  }

  final MapController controller;
  final _fills = <SeatZone, Paint>{};
  final _dimFills = <SeatZone, Paint>{};
  final _sectionFills = <SeatZone, Paint>{};
  final _texts = <String, TextPainter>{};
  final _checks = <String, Path>{};
  final _crosses = <String, Path>{};
  final _rowShapes = <String, RRect>{};
  final _stage = Paint()..color = AppColors.ink;
  final _booked = Paint()..color = AppColors.booked;
  final _bookedDim = Paint()..color = AppColors.booked.withAlpha(45);
  final _locked = Paint()..color = AppColors.locked;
  final _lockedDim = Paint()..color = AppColors.locked.withAlpha(50);
  final _selected = Paint()..color = AppColors.selected;
  final _selectedDim = Paint()..color = AppColors.selected.withAlpha(70);
  final _whiteLine = Paint()
    ..color = Colors.white
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  final _lockLine = Paint()
    ..color = const Color(0xFF8B8C9E)
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  final _detail = Paint()..color = Colors.white.withAlpha(150);
  final _outline = Paint()
    ..color = AppColors.primary
    ..strokeWidth = 3
    ..style = PaintingStyle.stroke;
  final _focus = Paint()
    ..color = AppColors.primary.withAlpha(40)
    ..style = PaintingStyle.fill;
  final _border = Paint()
    ..color = const Color(0xFFE6E6EF)
    ..strokeWidth = 2
    ..style = PaintingStyle.stroke;
  static final _stageShape = RRect.fromRectAndRadius(
    MockVenue.stage,
    const Radius.circular(22),
  );
  static final _sectionShapes = {
    for (final s in MockVenue.sections)
      s.zone: RRect.fromRectAndRadius(s.bounds, const Radius.circular(24)),
  };

  TextPainter _label(String text, double size, Color color, FontWeight weight) {
    return _texts.putIfAbsent(
      text,
      () => TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
              fontSize: size,
              color: color,
              fontWeight: weight,
              fontFamily: 'Roboto'),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
  }

  void _centerText(Canvas canvas, String text, Offset center) {
    final painter = _texts[text]!;
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(controller.offset.dx, controller.offset.dy);
    canvas.scale(controller.scale);
    canvas.drawRRect(_stageShape, _stage);
    _centerText(
      canvas,
      'SÂN KHẤU',
      MockVenue.stage.center - const Offset(0, 10),
    );
    _centerText(
      canvas,
      'THE NIGHT WE SHINE',
      MockVenue.stage.center + const Offset(0, 20),
    );
    for (final section in MockVenue.sections) {
      final shape = _sectionShapes[section.zone]!;
      canvas.drawRRect(shape, _sectionFills[section.zone]!);
      canvas.drawRRect(shape, _border);
      final text =
          '${section.zone.label.toUpperCase()}  ·  ${money(section.zone.price)}';
      _centerText(
        canvas,
        text,
        Offset(section.bounds.center.dx, section.bounds.top + 27),
      );
    }
    final visible = controller.visibleWorld.inflate(16);
    final selected = controller.selectedIds;
    for (final seat in controller.seats) {
      if (!seat.rect.overlaps(visible)) continue;
      final matches = controller.matches(seat);
      final isSelected = selected.contains(seat.id);
      final paint = isSelected
          ? (matches ? _selected : _selectedDim)
          : switch (seat.status) {
              SeatStatus.available =>
                matches ? _fills[seat.zone]! : _dimFills[seat.zone]!,
              SeatStatus.booked => matches ? _booked : _bookedDim,
              SeatStatus.locked => matches ? _locked : _lockedDim,
            };
      if (controller.focusedId == seat.id) {
        canvas.drawCircle(seat.rect.center, 27, _focus);
      }
      canvas.drawRRect(seat.shape, paint);
      if (isSelected) {
        canvas.drawRRect(seat.shape, _outline);
        canvas.drawPath(_checks[seat.id]!, _whiteLine);
      } else if (seat.status == SeatStatus.locked) {
        if (matches) canvas.drawPath(_crosses[seat.id]!, _lockLine);
      } else if (seat.status == SeatStatus.booked) {
        if (matches) canvas.drawCircle(seat.rect.center, 3, _detail);
      } else if (controller.scale >= .65 && matches) {
        _centerText(
          canvas,
          seat.col.toString(),
          seat.rect.center - const Offset(0, 1),
        );
      } else if (matches && seat.zone != SeatZone.standing) {
        canvas.drawRRect(_rowShapes[seat.id]!, _detail);
      }
    }
    _centerText(canvas, 'LỐI VÀO', const Offset(560, 1090));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant VenuePainter oldDelegate) =>
      oldDelegate.controller != controller;

  void disposeResources() {
    for (final text in _texts.values) {
      text.dispose();
    }
  }
}
