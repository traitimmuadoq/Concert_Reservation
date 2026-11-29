import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/mock_venue.dart';
import '../data/seat.dart';
import '../state/map_controller.dart';
import 'app_theme.dart';

/// One interactive drawing surface for the stage, circulation, and all 200 seats.
class VenuePainter extends CustomPainter {
  VenuePainter(
    this.controller, {
    Listenable? pulseListenable,
    this.pulseProgress,
  }) : super(
          repaint: Listenable.merge([
            controller,
            controller.viewChanges,
            if (pulseListenable != null) pulseListenable,
          ]),
        ) {
    for (final section in MockVenue.sections) {
      final zone = section.zone;
      final color = AppColors.zone(zone);
      _fills[zone] = Paint()..color = color;
      _dim[zone] = Paint()..color = color.withAlpha(46);
      _sectionPapers[zone] = Paint()
        ..color = Color.alphaBlend(color.withAlpha(18), AppColors.paper);
      _label(zone.label.toUpperCase(), 29, color, bold: true);
      _label(money(zone.price), 23, AppColors.ink);
    }
    _label('SÂN KHẤU', 34, AppColors.paper, bold: true);
    _label('LỐI VÀO', 21, AppColors.muted);
    _label('FOH', 14, AppColors.muted, bold: true);
    for (final seat in controller.seats) {
      _label(seat.col.toString(), 13, AppColors.paper);
      _label('row-${seat.row}', 15, AppColors.muted, text: seat.row);
      final center = seat.rect.center;
      _marks[seat.id] = (
        check: Path()
          ..moveTo(center.dx - 8, center.dy)
          ..lineTo(center.dx - 2, center.dy + 6)
          ..lineTo(center.dx + 8, center.dy - 6),
        cross: Path()
          ..moveTo(center.dx - 5, center.dy - 5)
          ..lineTo(center.dx + 5, center.dy + 5)
          ..moveTo(center.dx + 5, center.dy - 5)
          ..lineTo(center.dx - 5, center.dy + 5),
      );
    }
    for (double y = 105; y < 851; y += 15) {
      _aisle.moveTo(553, y);
      _aisle.lineTo(553, y + 6);
    }
    for (double i = 0; i < 7; i++) {
      _stageMark.moveTo(287 + i * 11, 65);
      _stageMark.lineTo(306 + i * 11, 28);
      _stageMark.moveTo(768 + i * 11, 65);
      _stageMark.lineTo(787 + i * 11, 28);
    }
    // Subtle sound wave arcs radiating from the stage front.
    for (final r in [70.0, 125.0]) {
      _stageArcs.addArc(
        Rect.fromCircle(center: const Offset(560, 86), radius: r),
        math.pi * 0.18,
        math.pi * 0.64,
      );
    }
  }

  final MapController controller;
  final double Function()? pulseProgress;
  final _fills = <SeatZone, Paint>{};
  final _dim = <SeatZone, Paint>{};
  final _sectionPapers = <SeatZone, Paint>{};
  final _texts = <String, TextPainter>{};
  final _marks = <String, ({Path check, Path cross})>{};
  final _aisle = Path();
  final _stageMark = Path();
  final _stageArcs = Path();
  final _ink = Paint()..color = AppColors.ink;
  final _lime = Paint()..color = AppColors.primary;
  final _selectedDim = Paint()..color = const Color(0xFFDEE4BA);
  final _booked = Paint()..color = AppColors.booked;
  final _locked = Paint()..color = AppColors.locked;
  final _inactive = Paint()..color = const Color(0xFFE9E4D8);
  final _dynamicFill = Paint();
  final _backrestHighlight = Paint()
    ..color = Colors.white.withAlpha(78)
    ..strokeWidth = 2.1
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  final _stageWave = Paint()
    ..color = const Color(0xFFCBC4B2)
    ..strokeWidth = 1.2
    ..style = PaintingStyle.stroke;
  final _fohFill = Paint()..color = const Color(0xFFE6E0D1);
  final _rule = Paint()
    ..color = const Color(0xFFABA493)
    ..strokeWidth = 1.7
    ..style = PaintingStyle.stroke;
  final _signal = Paint()
    ..color = AppColors.primary
    ..strokeWidth = 3
    ..style = PaintingStyle.stroke;
  final _mark = Paint()
    ..color = AppColors.ink
    ..strokeWidth = 2.8
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  final _focus = Paint()
    ..color = AppColors.ink
    ..strokeWidth = 3.2
    ..style = PaintingStyle.stroke;
  final _pulseRing = Paint()..style = PaintingStyle.stroke;

  static const _fohBox = Rect.fromLTWH(526, 594, 54, 18);

  void _label(String key, double size, Color color,
      {bool bold = false, String? text}) {
    _texts.putIfAbsent(
      key,
      () => TextPainter(
        text: TextSpan(
          text: text ?? key,
          style: monoStyle.copyWith(
            fontFamily: bold ? 'Be Vietnam Pro' : monoStyle.fontFamily,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
            fontSize: size,
            color: color,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(),
    );
  }

  void _text(Canvas canvas, String key, Offset center, {double align = .5}) {
    final text = _texts[key]!;
    text.paint(canvas, center - Offset(text.width * align, text.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(controller.offset.dx, controller.offset.dy);
    canvas.scale(controller.scale);

    canvas.drawPath(_stageArcs, _stageWave);
    canvas.drawRect(MockVenue.stage, _ink);
    canvas.drawPath(_stageMark, _signal);
    _text(canvas, 'SÂN KHẤU', MockVenue.stage.center);

    for (final section in MockVenue.sections) {
      final b = section.bounds;
      canvas.drawRect(b, _sectionPapers[section.zone]!);
      canvas.drawRect(b, _rule);
      canvas.drawLine(
        Offset(b.left, b.top + 39),
        Offset(b.right, b.top + 39),
        _rule,
      );
      _text(
        canvas,
        section.zone.label.toUpperCase(),
        Offset(b.left + 16, b.top + 20),
        align: 0,
      );
      _text(
        canvas,
        money(section.zone.price),
        Offset(b.right - 16, b.top + 20),
        align: 1,
      );
    }

    canvas.drawPath(_aisle, _rule);
    // Compact FOH mixing desk indicator in the rear VIP/Standard divider gap.
    canvas.drawRect(_fohBox, _fohFill);
    canvas.drawRect(_fohBox, _rule);
    _text(canvas, 'FOH', _fohBox.center);
    _text(canvas, 'LỐI VÀO', const Offset(553, 872));

    final visible = controller.visibleWorld.inflate(24);
    final pulse = pulseProgress?.call() ?? 1.0;
    final feedbackId = pulse < 1.0 ? controller.feedbackSeatId : null;
    final feedbackKind = controller.feedbackKind;
    final heatmap = controller.showHeatmap;
    final showSeatDetail = controller.scale >= 0.85;

    for (final seat in controller.seats) {
      if (!seat.rect.overlaps(visible)) continue;
      final matches = controller.matches(seat);
      final selected = controller.isSelected(seat);
      final status = controller.statusOf(seat);

      Paint paint;
      if (selected) {
        paint = matches ? _lime : _selectedDim;
      } else if (status == SeatStatus.available) {
        if (heatmap && matches) {
          _dynamicFill.color = controller.sightlineOf(seat).heatmapColor;
          paint = _dynamicFill;
        } else {
          paint = matches ? _fills[seat.zone]! : _dim[seat.zone]!;
        }
      } else if (status == SeatStatus.booked) {
        paint = matches ? _booked : _inactive;
      } else {
        paint = matches ? _locked : _inactive;
      }

      final center = seat.rect.center;
      final isFeedback = feedbackId == seat.id;
      var drawShape = seat.shape;
      if (isFeedback && feedbackKind == SeatFeedbackKind.selected) {
        // Subtle tactile pop (1.0 -> 1.14 -> 1.0) on newly selected seat.
        final pop = math.sin(pulse * math.pi) * 2.2;
        drawShape = seat.shape.inflate(pop);
      } else if (isFeedback && feedbackKind == SeatFeedbackKind.rejected) {
        // Crisp horizontal shake on unavailable/filtered tap so user sees why.
        final shake = math.sin(pulse * math.pi * 4) * (1.0 - pulse) * 3.2;
        drawShape = seat.shape.shift(Offset(shake, 0));
      }

      canvas.drawRRect(drawShape, paint);

      // Architectural backrest accent on seated zones when zoomed in (LOD).
      if (showSeatDetail &&
          matches &&
          !selected &&
          seat.zone != SeatZone.standing &&
          status == SeatStatus.available) {
        canvas.drawLine(
          Offset(seat.rect.left + 6, seat.rect.bottom - 3.5),
          Offset(seat.rect.right - 6, seat.rect.bottom - 3.5),
          _backrestHighlight,
        );
      }

      if (selected || controller.focusedId == seat.id) {
        canvas.drawRRect(
          drawShape.inflate(controller.focusedId == seat.id ? 4 : 0),
          _focus,
        );
      }

      // Expanding sonar beacon ring on select, focus, or rejection.
      if (isFeedback) {
        final fade = (1.0 - pulse).clamp(0.0, 1.0);
        final expand = 3.0 +
            pulse * (feedbackKind == SeatFeedbackKind.focused ? 20.0 : 12.0);
        final ringColor = switch (feedbackKind) {
          SeatFeedbackKind.rejected => AppColors.danger,
          SeatFeedbackKind.focused => AppColors.ink,
          _ => AppColors.ink,
        };
        _pulseRing
          ..color = ringColor.withAlpha((210 * fade).round())
          ..strokeWidth = 3.2 * fade + 1.0;
        canvas.drawRRect(seat.shape.inflate(expand), _pulseRing);

        if (feedbackKind == SeatFeedbackKind.focused) {
          // Second inner lime highlight ring so dimmed/filtered focused seats pop!
          _pulseRing
            ..color = AppColors.primary.withAlpha((235 * fade).round())
            ..strokeWidth = 3.0;
          canvas.drawRRect(seat.shape.inflate(expand * 0.55), _pulseRing);
        }
      }

      if (selected) {
        canvas.drawPath(_marks[seat.id]!.check, _mark);
      } else if (matches && status == SeatStatus.locked) {
        canvas.drawPath(_marks[seat.id]!.cross, _mark);
      } else if (matches && status == SeatStatus.booked) {
        canvas.drawCircle(center, 3.2, _ink);
      } else if (matches && controller.scale >= .62) {
        _text(canvas, seat.col.toString(), center);
      }
      if (controller.scale >= .42 && seat.col == 1) {
        _text(canvas, 'row-${seat.row}', center.translate(-35, 0));
      }
    }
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
