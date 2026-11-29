import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/seat.dart';
import '../data/sightline.dart';
import '../state/map_controller.dart';
import '../ui/app_theme.dart';
import 'camera3d.dart';

enum ArenaAtmosphere {
  houseLights('Mở màn'),
  showtime('Đang diễn'),
  encore('Cao trào');

  const ArenaAtmosphere(this.label);
  final String label;
}

enum ArenaCameraMode {
  seatPov('Từ chỗ ngồi'),
  orbit('Toàn cảnh 3D');

  const ArenaCameraMode(this.label);
  final String label;
}

enum _StageRole { drummer, vocalist, guitarist }

class _SeatRenderItem {
  _SeatRenderItem(this.seat, this.pos, this.depth);
  final Seat seat;
  final Vec3 pos;
  final double depth;
}

/// Real-time 60fps 3D perspective concert arena renderer driven by exact venue geometry.
class ArenaPainter3D extends CustomPainter {
  ArenaPainter3D({
    required this.controller,
    required this.camera,
    required this.activeSeat,
    required this.atmosphere,
    required this.mode,
    required this.phase,
    required this.reduceMotion,
  });

  final MapController controller;
  final Camera3D camera;
  final Seat activeSeat;
  final ArenaAtmosphere atmosphere;
  final ArenaCameraMode mode;

  /// Continuous animation phase [0..1) driving beams, LED waves & crowd lights.
  final double phase;
  final bool reduceMotion;

  static final _paint = Paint();
  static final _stroke = Paint()..style = PaintingStyle.stroke;

  bool get _isDark => atmosphere != ArenaAtmosphere.houseLights;
  double get _t => reduceMotion ? 0.25 : phase * math.pi * 2;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    _drawSkyAndRoof(canvas, size);
    _drawArenaArchitecture(canvas, size);
    _drawStageAndScreens(canvas, size);
    _drawFohBooth(canvas, size);
    _drawVolumetricBeams(canvas, size, behindCrowd: true);
    _drawAllSeats3D(canvas, size);
    _drawVolumetricBeams(canvas, size, behindCrowd: false);
    if (atmosphere == ArenaAtmosphere.encore) {
      _drawFloatingSparks(canvas, size);
    }
    _drawLensVignette(canvas, size);

    canvas.restore();
  }

  void _drawSkyAndRoof(Canvas canvas, Size size) {
    final topColor = switch (atmosphere) {
      ArenaAtmosphere.houseLights => const Color(0xFF1F2227),
      ArenaAtmosphere.showtime => const Color(0xFF07080D),
      ArenaAtmosphere.encore => const Color(0xFF0B0A14),
    };
    final horizonColor = switch (atmosphere) {
      ArenaAtmosphere.houseLights => const Color(0xFF343531),
      ArenaAtmosphere.showtime => const Color(0xFF131720),
      ArenaAtmosphere.encore => const Color(0xFF1B1914),
    };

    _paint
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [topColor, horizonColor, const Color(0xFF0D0E0D)],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, _paint);
    _paint.shader = null;

    // Overhead arena roof trusses arching from back to stage.
    _stroke
      ..color = (_isDark ? const Color(0xFF282E3A) : const Color(0xFF4D4D46))
          .withAlpha(110)
      ..strokeWidth = 1.4;
    for (final z in [-8.0, 2.0, 14.0, 26.0, 38.0]) {
      _drawLine3D(canvas, size, Vec3(-28, 17.5, z), Vec3(0, 21.0, z), _stroke);
      _drawLine3D(canvas, size, Vec3(0, 21.0, z), Vec3(28, 17.5, z), _stroke);
    }
    for (final x in [-26.0, -13.0, 0.0, 13.0, 26.0]) {
      final y = x == 0 ? 21.0 : (x.abs() == 13 ? 19.3 : 17.5);
      _drawLine3D(canvas, size, Vec3(x, y, -10), Vec3(x, y, 42), _stroke);
    }
  }

  void _drawArenaArchitecture(Canvas canvas, Size size) {
    final floorColor = switch (atmosphere) {
      ArenaAtmosphere.houseLights => const Color(0xFF2C2B27),
      ArenaAtmosphere.showtime => const Color(0xFF111216),
      ArenaAtmosphere.encore => const Color(0xFF141412),
    };
    final riserTop = switch (atmosphere) {
      ArenaAtmosphere.houseLights => const Color(0xFF393731),
      ArenaAtmosphere.showtime => const Color(0xFF171920),
      ArenaAtmosphere.encore => const Color(0xFF1A1B1A),
    };
    final riserFront = switch (atmosphere) {
      ArenaAtmosphere.houseLights => const Color(0xFF252420),
      ArenaAtmosphere.showtime => const Color(0xFF0E1015),
      ArenaAtmosphere.encore => const Color(0xFF101112),
    };

    // Main standing floor slab.
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-26, 0, -1),
        Vec3(26, 0, -1),
        Vec3(26, 0, 15.0),
        Vec3(-26, 0, 15.0),
      ],
      floorColor,
      border: const Color(0xFF3E3D36).withAlpha(100),
    );

    // Subtle reflective stage bounce pool on the standing floor.
    final stageGlow = camera.projectPoint(const Vec3(0, 0.05, 4.5), size);
    if (stageGlow != null) {
      final radius = (11.0 * stageGlow.scale).clamp(30.0, size.width * 0.9);
      _paint
        ..style = PaintingStyle.fill
        ..shader = RadialGradient(
          colors: [
            (atmosphere == ArenaAtmosphere.encore
                    ? AppColors.primary
                    : const Color(0xFF8FB8FF))
                .withAlpha(_isDark ? 42 : 24),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: stageGlow.offset, radius: radius),
        );
      canvas.drawCircle(stageGlow.offset, radius, _paint);
      _paint.shader = null;
    }

    // VIP stepped riser tiers (6 rows).
    for (var row = 0; row < 6; row++) {
      final y = 1.45 + row * 0.46;
      final zFront = 15.0 + row * 2.02;
      final zBack = zFront + 2.02;
      // Front vertical step riser.
      _drawQuad(
        canvas,
        size,
        [
          Vec3(-15.6, y - 0.46, zFront),
          Vec3(15.6, y - 0.46, zFront),
          Vec3(15.6, y, zFront),
          Vec3(-15.6, y, zFront),
        ],
        riserFront,
      );
      // Step top deck.
      _drawQuad(
        canvas,
        size,
        [
          Vec3(-15.6, y, zFront),
          Vec3(15.6, y, zFront),
          Vec3(15.6, y, zBack),
          Vec3(-15.6, y, zBack),
        ],
        riserTop,
        border: const Color(0xFF45433D).withAlpha(80),
      );
      // Center aisle LED safety strip.
      _stroke
        ..color = (atmosphere == ArenaAtmosphere.houseLights
                ? const Color(0xFFF0C66B)
                : AppColors.primary)
            .withAlpha(190)
        ..strokeWidth = 2.0;
      _drawLine3D(
        canvas,
        size,
        Vec3(-1.35, y + 0.04, zFront + 0.08),
        Vec3(-1.35, y + 0.04, zBack - 0.08),
        _stroke,
      );
      _drawLine3D(
        canvas,
        size,
        Vec3(1.15, y + 0.04, zFront + 0.08),
        Vec3(1.15, y + 0.04, zBack - 0.08),
        _stroke,
      );
    }

    // Standard upper amphitheater tiers (5 wide rows).
    for (var row = 0; row < 5; row++) {
      final y = 5.15 + row * 0.66;
      final zFront = 30.8 + row * 2.02;
      final zBack = zFront + 2.04;
      _drawQuad(
        canvas,
        size,
        [
          Vec3(-26.8, y - 0.66, zFront),
          Vec3(26.8, y - 0.66, zFront),
          Vec3(26.8, y, zFront),
          Vec3(-26.8, y, zFront),
        ],
        riserFront,
      );
      _drawQuad(
        canvas,
        size,
        [
          Vec3(-26.8, y, zFront),
          Vec3(26.8, y, zFront),
          Vec3(26.8, y, zBack),
          Vec3(-26.8, y, zBack),
        ],
        riserTop,
        border: const Color(0xFF45433D).withAlpha(75),
      );
      _stroke
        ..color = const Color(0xFFF0C66B).withAlpha(165)
        ..strokeWidth = 1.8;
      _drawLine3D(
        canvas,
        size,
        Vec3(-1.6, y + 0.04, zFront + 0.08),
        Vec3(-1.6, y + 0.04, zBack - 0.08),
        _stroke,
      );
      _drawLine3D(
        canvas,
        size,
        Vec3(1.6, y + 0.04, zFront + 0.08),
        Vec3(1.6, y + 0.04, zBack - 0.08),
        _stroke,
      );
    }

    // Front safety barricade in front of Standing.
    _stroke
      ..color = const Color(0xFF7D7B73).withAlpha(150)
      ..strokeWidth = 1.6;
    _drawLine3D(
      canvas,
      size,
      const Vec3(-14.5, 1.05, 2.2),
      const Vec3(14.5, 1.05, 2.2),
      _stroke,
    );
    for (double x = -14; x <= 14; x += 3.5) {
      _drawLine3D(canvas, size, Vec3(x, 0, 2.2), Vec3(x, 1.05, 2.2), _stroke);
    }
  }

  void _drawStageAndScreens(Canvas canvas, Size size) {
    const hw = VenueGeometry3D.stageWidth * 0.5;
    const h = VenueGeometry3D.stageHeight;

    // Stage apron front face.
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-hw, 0, 0),
        Vec3(hw, 0, 0),
        Vec3(hw, h, 0),
        Vec3(-hw, h, 0),
      ],
      const Color(0xFF151614),
      border: const Color(0xFF3C3E38),
    );
    // Stage top deck.
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-hw, h, 0),
        Vec3(hw, h, 0),
        Vec3(hw, h, -9.2),
        Vec3(-hw, h, -9.2),
      ],
      const Color(0xFF1C1E1C),
      border: const Color(0xFF42453F),
    );

    // Electric neon-lime stage front edge strip.
    _stroke
      ..color = AppColors.primary.withAlpha(_isDark ? 245 : 210)
      ..strokeWidth = _isDark ? 3.2 : 2.4;
    _drawLine3D(
      canvas,
      size,
      const Vec3(-hw, h + 0.03, 0.02),
      const Vec3(hw, h + 0.03, 0.02),
      _stroke,
    );

    // Giant Central LED Backdrop Wall.
    const lw = VenueGeometry3D.ledHalfWidth;
    const lb = VenueGeometry3D.ledBottomY;
    const lt = VenueGeometry3D.ledTopY;
    const lz = VenueGeometry3D.ledWallZ;
    final ledPoly = camera.projectPolygon(
      const [
        Vec3(-lw, lb, lz),
        Vec3(lw, lb, lz),
        Vec3(lw, lt, lz),
        Vec3(-lw, lt, lz),
      ],
      size,
    );

    if (ledPoly != null) {
      final screenPath = _pathFrom(ledPoly.points);
      final screenBounds = screenPath.getBounds();

      // Fast radial bloom behind LED screen (zero blur-filter raster overhead).
      if (_isDark) {
        final glowRect = screenBounds.inflate(screenBounds.width * 0.14);
        _paint
          ..style = PaintingStyle.fill
          ..shader = RadialGradient(
            colors: [
              (atmosphere == ArenaAtmosphere.encore
                      ? AppColors.primary
                      : const Color(0xFF8AA8FF))
                  .withAlpha(46),
              Colors.transparent,
            ],
          ).createShader(glowRect);
        canvas.drawRect(glowRect, _paint);
        _paint.shader = null;
      }

      // Clipped interior of the 3D LED screen with live animated concert visuals.
      canvas.save();
      canvas.clipPath(screenPath);

      final gradColors = switch (atmosphere) {
        ArenaAtmosphere.houseLights => const [
            Color(0xFF1A1C19),
            Color(0xFF282B24),
            Color(0xFF141512),
          ],
        ArenaAtmosphere.showtime => const [
            Color(0xFF0E1424),
            Color(0xFF231838),
            Color(0xFF0B0E14),
          ],
        ArenaAtmosphere.encore => const [
            Color(0xFF1D240B),
            Color(0xFF2B1A2F),
            Color(0xFF11120E),
          ],
      };

      _paint
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradColors,
        ).createShader(screenBounds);
      canvas.drawRect(screenBounds, _paint);
      _paint.shader = null;

      // Swiss diagonal frequency bars animated inside the 3D LED screen.
      final barCount = 20;
      for (var i = 0; i < barCount; i++) {
        final u = (i + 0.5) / barCount;
        final xWorld = -lw + u * (lw * 2);
        final pulse = 0.28 + 0.52 * (0.5 + 0.5 * math.sin(_t * 2 + i * 0.55));
        final topY = lb + (lt - lb) * (0.18 + pulse * 0.68);
        final seg = camera.projectSegment(
          Vec3(xWorld, lb + 0.5, lz + 0.05),
          Vec3(xWorld, topY, lz + 0.05),
          size,
        );
        if (seg != null) {
          final isAccent = i % 3 == 0 || atmosphere == ArenaAtmosphere.encore;
          _stroke
            ..color = (isAccent ? AppColors.primary : const Color(0xFFA78BFA))
                .withAlpha(_isDark ? 150 : 85)
            ..strokeWidth =
                (screenBounds.width / (barCount * 2.2)).clamp(1.6, 9.0);
          canvas.drawLine(seg.a, seg.b, _stroke);
        }
      }

      // Sweeping glowing audio frequency sine wave across LED screen.
      final wavePath = Path();
      var started = false;
      for (var step = 0; step <= 24; step++) {
        final u = step / 24.0;
        final xW = -lw + u * (lw * 2);
        final yW = (lb + lt) * 0.5 +
            math.sin(u * math.pi * 4 + _t * 2) * 1.45 +
            math.cos(u * math.pi * 7 - _t) * 0.55;
        final p = camera.projectPoint(Vec3(xW, yW, lz + 0.08), size);
        if (p != null) {
          if (!started) {
            wavePath.moveTo(p.offset.dx, p.offset.dy);
            started = true;
          } else {
            wavePath.lineTo(p.offset.dx, p.offset.dy);
          }
        }
      }
      if (started) {
        _stroke
          ..color = AppColors.primary.withAlpha(220)
          ..strokeWidth = 2.4;
        canvas.drawPath(wavePath, _stroke);
      }

      // Show title centered & perspective-fitted inside the LED backdrop wall.
      final centerProj = camera.projectPoint(
        const Vec3(0, (lb + lt) * 0.56, lz + 0.1),
        size,
      );
      final leftEdge = camera.projectPoint(
        const Vec3(-lw * 0.88, (lb + lt) * 0.56, lz + 0.1),
        size,
      );
      final rightEdge = camera.projectPoint(
        const Vec3(lw * 0.88, (lb + lt) * 0.56, lz + 0.1),
        size,
      );
      if (centerProj != null &&
          leftEdge != null &&
          rightEdge != null &&
          screenBounds.width > 55) {
        final span = (rightEdge.offset - leftEdge.offset).distance;
        final angle = math.atan2(
          rightEdge.offset.dy - leftEdge.offset.dy,
          rightEdge.offset.dx - leftEdge.offset.dx,
        );
        final tp = TextPainter(
          text: TextSpan(
            text: 'ĐÊM NGOÀI TẦN SỐ',
            style: TextStyle(
              fontFamily: 'Be Vietnam Pro',
              fontSize: 22,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.4,
              color: AppColors.paper.withAlpha(_isDark ? 240 : 215),
              shadows: const [
                Shadow(color: Color(0xCC000000), blurRadius: 8),
              ],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final fitScale = (span / math.max(tp.width, 1.0)).clamp(0.22, 1.15);
        canvas.save();
        canvas.translate(centerProj.offset.dx, centerProj.offset.dy);
        canvas.rotate(angle);
        canvas.scale(fitScale);
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
        canvas.restore();
        tp.dispose();
      }

      canvas.restore();

      // LED frame bezel.
      _stroke
        ..color = AppColors.primary.withAlpha(155)
        ..strokeWidth = 1.6;
      canvas.drawPath(screenPath, _stroke);
    }

    // Left & right side IMAG giant screens (angled slightly inward toward crowd).
    for (final side in [-1.0, 1.0]) {
      final innerX = side * 14.8;
      final outerX = side * 20.6;
      final imagPoly = camera.projectPolygon(
        [
          Vec3(innerX, 4.6, -5.6),
          Vec3(outerX, 4.6, -3.2),
          Vec3(outerX, 10.2, -3.2),
          Vec3(innerX, 10.2, -5.6),
        ],
        size,
      );
      if (imagPoly != null) {
        final path = _pathFrom(imagPoly.points);
        _paint
          ..style = PaintingStyle.fill
          ..color = _isDark ? const Color(0xFF171E2E) : const Color(0xFF282B27);
        canvas.drawPath(path, _paint);
        // Subtle pulsing accent stripe on IMAG screens.
        _stroke
          ..color = AppColors.primary.withAlpha(_isDark ? 165 : 100)
          ..strokeWidth = 1.4;
        canvas.drawPath(path, _stroke);
      }

      // Hanging PA Line-Array Speakers.
      _drawQuad(
        canvas,
        size,
        [
          Vec3(side * 13.3, 8.2, -0.8),
          Vec3(side * 14.3, 8.2, -0.8),
          Vec3(side * 14.3, 13.4, -1.2),
          Vec3(side * 13.3, 13.4, -1.2),
        ],
        const Color(0xFF101113),
        border: const Color(0xFF494B4E),
      );
    }

    // Overhead Stage Lighting Truss & Fixture Dots.
    _stroke
      ..color = const Color(0xFF56595C)
      ..strokeWidth = 2.2;
    _drawLine3D(
      canvas,
      size,
      const Vec3(-15.0, 13.8, -1.0),
      const Vec3(15.0, 13.8, -1.0),
      _stroke,
    );
    _drawLine3D(
      canvas,
      size,
      const Vec3(-15.0, 14.5, -1.0),
      const Vec3(15.0, 14.5, -1.0),
      _stroke,
    );
    // Support towers left & right.
    for (final side in [-1.0, 1.0]) {
      _drawLine3D(
        canvas,
        size,
        Vec3(side * 14.8, h, -1.0),
        Vec3(side * 14.8, 14.5, -1.0),
        _stroke,
      );
    }

    // Performers silhouetted on stage (drummer on riser + vocalist + guitarists).
    _drawPerformer(canvas, size, const Vec3(0, h + 0.65, -5.4), 1.62,
        sway: math.sin(_t * 2) * 0.12, role: _StageRole.drummer);
    _drawPerformer(canvas, size, const Vec3(-0.2, h, -2.0), 1.82,
        sway: math.sin(_t) * 0.16, role: _StageRole.vocalist);
    _drawPerformer(canvas, size, const Vec3(-5.8, h, -2.7), 1.78,
        sway: math.cos(_t * 1.4) * 0.14, role: _StageRole.guitarist);
    _drawPerformer(canvas, size, const Vec3(5.6, h, -2.8), 1.76,
        sway: math.sin(_t * 1.3 + 1) * 0.14, role: _StageRole.guitarist);
  }

  void _drawPerformer(
    Canvas canvas,
    Size size,
    Vec3 base,
    double height, {
    double sway = 0,
    required _StageRole role,
  }) {
    final foot = camera.projectPoint(base, size);
    final head = camera.projectPoint(
      Vec3(base.x + sway, base.y + height, base.z),
      size,
    );
    if (foot == null || head == null) return;
    final hPx = (foot.offset.dy - head.offset.dy).abs();
    if (hPx < 4) return;

    final fill = Paint()
      ..style = PaintingStyle.fill
      ..color = const Color(0xFF0A0B0B);
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..color = AppColors.primary.withAlpha(_isDark ? 145 : 85)
      ..strokeWidth = (hPx * 0.03).clamp(0.9, 1.8)
      ..strokeCap = StrokeCap.round;

    final midX = (head.offset.dx + foot.offset.dx) * 0.5;
    final shoulderY = head.offset.dy + hPx * 0.22;
    final hipY = head.offset.dy + hPx * 0.58;

    // Drum kit silhouette (kick drum + cymbal stands) behind drummer.
    if (role == _StageRole.drummer) {
      final kickCenter = Offset(foot.offset.dx, foot.offset.dy - hPx * 0.24);
      canvas.drawCircle(kickCenter, hPx * 0.26, fill);
      canvas.drawCircle(kickCenter, hPx * 0.26, rim);
      canvas.drawLine(
        Offset(midX - hPx * 0.45, shoulderY),
        Offset(midX - hPx * 0.16, shoulderY + hPx * 0.06),
        rim,
      );
      canvas.drawLine(
        Offset(midX + hPx * 0.16, shoulderY + hPx * 0.06),
        Offset(midX + hPx * 0.45, shoulderY),
        rim,
      );
    }

    // Tapered human silhouette (shoulders, torso, legs).
    final torso = Path()
      ..moveTo(midX - hPx * 0.17, shoulderY)
      ..lineTo(midX + hPx * 0.17, shoulderY)
      ..lineTo(midX + hPx * 0.12, hipY)
      ..lineTo(midX + hPx * 0.14, foot.offset.dy)
      ..lineTo(midX + hPx * 0.03, foot.offset.dy)
      ..lineTo(midX, hipY + hPx * 0.06)
      ..lineTo(midX - hPx * 0.03, foot.offset.dy)
      ..lineTo(midX - hPx * 0.14, foot.offset.dy)
      ..lineTo(midX - hPx * 0.12, hipY)
      ..close();
    canvas.drawPath(torso, fill);
    canvas.drawCircle(head.offset, hPx * 0.11, fill);
    if (_isDark) {
      canvas.drawCircle(head.offset, hPx * 0.11, rim);
    }

    // Instrument / mic silhouette accent.
    if (role == _StageRole.vocalist) {
      canvas.drawLine(
        Offset(midX + hPx * 0.16, foot.offset.dy),
        Offset(midX + hPx * 0.12, head.offset.dy + hPx * 0.08),
        rim,
      );
    } else if (role == _StageRole.guitarist) {
      canvas.drawLine(
        Offset(midX - hPx * 0.22, hipY),
        Offset(midX + hPx * 0.34, shoulderY - hPx * 0.05),
        rim..strokeWidth = (hPx * 0.045).clamp(1.2, 2.4),
      );
    }
  }

  void _drawFohBooth(Canvas canvas, Size size) {
    // Central FOH sound & lighting control booth tucked between VIP and Standard.
    const y0 = 3.9;
    const y1 = 5.05;
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-3.0, y0, 28.4),
        Vec3(3.0, y0, 28.4),
        Vec3(3.0, y1, 28.4),
        Vec3(-3.0, y1, 28.4),
      ],
      const Color(0xFF15171A),
      border: const Color(0xFF505458),
    );
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-3.0, y1, 28.4),
        Vec3(3.0, y1, 28.4),
        Vec3(3.0, y1, 30.1),
        Vec3(-3.0, y1, 30.1),
      ],
      const Color(0xFF1F2228),
    );
    // Tiny mixer console glow dots.
    final consolePt = camera.projectPoint(const Vec3(0, y1 + 0.15, 29.1), size);
    if (consolePt != null) {
      _paint
        ..style = PaintingStyle.fill
        ..color = AppColors.primary.withAlpha(180);
      canvas.drawCircle(
        consolePt.offset,
        (0.18 * consolePt.scale).clamp(1.5, 4.5),
        _paint,
      );
    }
  }

  void _drawAllSeats3D(Canvas canvas, Size size) {
    // Gather and sort seats back-to-front (painter's algorithm).
    final items = <_SeatRenderItem>[];
    for (final seat in controller.seats) {
      if (mode == ArenaCameraMode.seatPov && seat.id == activeSeat.id) {
        continue;
      }
      final pos = VenueGeometry3D.seatFloorPosition(seat);
      final camPos = camera.worldToCamera(pos);
      if (camPos.z < camera.nearPlane) continue;
      items.add(_SeatRenderItem(seat, pos, camPos.z));
    }
    items.sort((a, b) => b.depth.compareTo(a.depth));

    for (final item in items) {
      final seat = item.seat;
      final pos = item.pos;
      final isSelected = controller.isSelected(seat);
      final isInspected = seat.id == activeSeat.id;
      final status = controller.statusOf(seat);
      final distanceFade = (1.0 - (item.depth / 95.0)).clamp(0.45, 1.0);

      final seatH = seat.zone == SeatZone.standing ? 0.12 : 0.72;
      final seatHalfW = 0.56;
      final seatHalfD = 0.42;

      final baseColor = isSelected || isInspected
          ? AppColors.primary
          : switch (status) {
              SeatStatus.available => Color.lerp(
                  const Color(0xFF141518),
                  AppColors.zone(seat.zone),
                  _isDark ? 0.65 * distanceFade : 0.85 * distanceFade,
                )!,
              SeatStatus.booked => Color.lerp(
                  const Color(0xFF121317),
                  const Color(0xFF47484D),
                  distanceFade,
                )!,
              SeatStatus.locked => const Color(0xFF2B2A26),
            };

      if (seat.zone == SeatZone.standing) {
        // Standing numbered floor pad.
        _drawQuad(
          canvas,
          size,
          [
            Vec3(pos.x - seatHalfW, 0.04, pos.z - seatHalfD),
            Vec3(pos.x + seatHalfW, 0.04, pos.z - seatHalfD),
            Vec3(pos.x + seatHalfW, 0.04, pos.z + seatHalfD),
            Vec3(pos.x - seatHalfW, 0.04, pos.z + seatHalfD),
          ],
          baseColor,
          border: (isSelected || isInspected)
              ? AppColors.paper
              : Colors.black.withAlpha(90),
        );
      } else {
        // Seated concert chair: seat cushion + upright backrest.
        _drawQuad(
          canvas,
          size,
          [
            Vec3(pos.x - seatHalfW, pos.y + 0.42, pos.z - seatHalfD),
            Vec3(pos.x + seatHalfW, pos.y + 0.42, pos.z - seatHalfD),
            Vec3(pos.x + seatHalfW, pos.y + 0.42, pos.z + seatHalfD),
            Vec3(pos.x - seatHalfW, pos.y + 0.42, pos.z + seatHalfD),
          ],
          baseColor,
        );
        // Backrest.
        _drawQuad(
          canvas,
          size,
          [
            Vec3(pos.x - seatHalfW, pos.y + 0.42, pos.z + seatHalfD),
            Vec3(pos.x + seatHalfW, pos.y + 0.42, pos.z + seatHalfD),
            Vec3(pos.x + seatHalfW, pos.y + seatH + 0.36,
                pos.z + seatHalfD + 0.08),
            Vec3(pos.x - seatHalfW, pos.y + seatH + 0.36,
                pos.z + seatHalfD + 0.08),
          ],
          Color.lerp(baseColor, Colors.white, isSelected ? 0.2 : 0.08)!,
          border: (isSelected || isInspected)
              ? AppColors.ink
              : Colors.black.withAlpha(80),
        );
      }

      // Render audience silhouettes on booked seats for authentic depth perception!
      if (!isSelected && !isInspected && status == SeatStatus.booked) {
        final personY = pos.y +
            (seat.zone == SeatZone.standing ? 1.56 : 1.16) +
            ((seat.col % 3) - 1) * 0.06;
        final headPt = camera.projectPoint(Vec3(pos.x, personY, pos.z), size);
        final shoulderPt = camera.projectPoint(
          Vec3(pos.x, personY - 0.36, pos.z),
          size,
        );
        if (headPt != null && shoulderPt != null) {
          final r = (0.19 * headPt.scale).clamp(1.6, 16.0);
          _paint
            ..style = PaintingStyle.fill
            ..color = Color.lerp(
              const Color(0xFF0E0F12),
              const Color(0xFF2B2D34),
              _isDark ? 0.35 * distanceFade : 0.72 * distanceFade,
            )!;
          // Shoulders ellipse.
          canvas.drawOval(
            Rect.fromCenter(
              center: shoulderPt.offset,
              width: r * 2.9,
              height: r * 1.9,
            ),
            _paint,
          );
          // Head.
          canvas.drawCircle(headPt.offset, r, _paint);

          // In Encore mode, glowing lightsticks softly sway across the crowd!
          if (atmosphere == ArenaAtmosphere.encore &&
              (seat.col + VenueGeometry3D.rowIndex(seat)) % 2 == 0) {
            final swayX = math.sin(_t * 2 + seat.col * 0.9) * 0.22;
            final stickPt = camera.projectPoint(
              Vec3(pos.x + 0.25 + swayX, personY + 0.32, pos.z - 0.1),
              size,
            );
            if (stickPt != null) {
              final sr = (0.11 * stickPt.scale).clamp(1.2, 4.5);
              _paint.color = (seat.col.isEven
                      ? AppColors.primary
                      : const Color(0xFFFFF4D6))
                  .withAlpha(220);
              canvas.drawCircle(stickPt.offset, sr, _paint);
            }
          }
        }
      }

      // Neon-lime vertical beacon & floating seat pill on selected/inspected seats!
      if (isSelected || isInspected) {
        final beaconH =
            mode == ArenaCameraMode.orbit ? (isInspected ? 4.2 : 2.6) : 1.65;
        final seg = camera.projectSegment(
          Vec3(pos.x, pos.y + 0.5, pos.z),
          Vec3(pos.x, pos.y + beaconH, pos.z),
          size,
        );
        if (seg != null) {
          final pulse = 0.65 + 0.35 * math.sin(_t * 2);
          _stroke
            ..color = AppColors.primary.withAlpha((185 * pulse).round())
            ..strokeWidth = isInspected ? 3.0 : 2.0;
          canvas.drawLine(seg.a, seg.b, _stroke);

          // Floating compact tag when close enough or inspected.
          if (isInspected || item.depth < 34) {
            _drawFloatingTag(
              canvas,
              seg.b.translate(0, -10),
              isInspected && mode == ArenaCameraMode.orbit
                  ? 'ĐANG XEM · ${seat.id}'
                  : seat.id,
              highlighted: isInspected,
            );
          }
        }
      }
    }
  }

  void _drawFloatingTag(
    Canvas canvas,
    Offset center,
    String label, {
    required bool highlighted,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: monoStyle.copyWith(
          fontSize: highlighted ? 10.5 : 9.5,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center,
        width: tp.width + 12,
        height: tp.height + 6,
      ),
      const Radius.circular(2),
    );
    _paint
      ..style = PaintingStyle.fill
      ..color = highlighted ? AppColors.primary : AppColors.paper;
    canvas.drawRRect(rect, _paint);
    _stroke
      ..color = AppColors.ink
      ..strokeWidth = 1.0;
    canvas.drawRRect(rect, _stroke);
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  void _drawVolumetricBeams(
    Canvas canvas,
    Size size, {
    required bool behindCrowd,
  }) {
    if (atmosphere == ArenaAtmosphere.houseLights && !behindCrowd) return;

    final fixtures = const [-12.0, -7.2, -2.4, 2.4, 7.2, 12.0];
    final alpha = switch (atmosphere) {
      ArenaAtmosphere.houseLights => 22,
      ArenaAtmosphere.showtime => behindCrowd ? 44 : 26,
      ArenaAtmosphere.encore => behindCrowd ? 62 : 42,
    };

    for (var i = 0; i < fixtures.length; i++) {
      final isBack = i.isEven;
      if (isBack != behindCrowd) continue;
      final fx = fixtures[i];
      final swing = math.sin(_t + i * 1.05) *
          (atmosphere == ArenaAtmosphere.encore ? 9.5 : 5.5);
      final targetZ = behindCrowd ? -2.0 : 12.0 + (i % 3) * 6.0;
      final targetY = behindCrowd ? 2.15 : 0.2;

      final origin = camera.projectPoint(Vec3(fx, 13.7, -1.0), size);
      final leftEnd = camera.projectPoint(
        Vec3(fx + swing - 2.6, targetY, targetZ),
        size,
      );
      final rightEnd = camera.projectPoint(
        Vec3(fx + swing + 2.6, targetY, targetZ),
        size,
      );
      if (origin == null || leftEnd == null || rightEnd == null) continue;

      final beamColor = switch (atmosphere) {
        ArenaAtmosphere.houseLights => const Color(0xFFFFF0D4),
        ArenaAtmosphere.showtime =>
          i % 2 == 0 ? AppColors.primary : const Color(0xFF9E7BFF),
        ArenaAtmosphere.encore =>
          i % 3 == 0 ? const Color(0xFFFFDF6B) : AppColors.primary,
      };

      final beamPath = Path()
        ..moveTo(origin.offset.dx, origin.offset.dy)
        ..lineTo(leftEnd.offset.dx, leftEnd.offset.dy)
        ..lineTo(rightEnd.offset.dx, rightEnd.offset.dy)
        ..close();

      final endMid = Offset.lerp(leftEnd.offset, rightEnd.offset, 0.5)!;
      _paint
        ..style = PaintingStyle.fill
        ..blendMode = _isDark ? BlendMode.plus : BlendMode.srcOver
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            beamColor.withAlpha(alpha),
            beamColor.withAlpha(0),
          ],
        ).createShader(Rect.fromPoints(origin.offset, endMid));
      canvas.drawPath(beamPath, _paint);
      _paint
        ..shader = null
        ..blendMode = BlendMode.srcOver;

      // Glowing bulb source on truss.
      _paint.color = beamColor.withAlpha(235);
      canvas.drawCircle(
        origin.offset,
        (0.24 * origin.scale).clamp(2.2, 6.0),
        _paint,
      );
    }
  }

  void _drawFloatingSparks(Canvas canvas, Size size) {
    _paint.style = PaintingStyle.fill;
    for (var i = 0; i < 28; i++) {
      final seed = i * 1.6180339;
      final x = math.sin(seed * 7 + _t * 0.4) * 16.0;
      final y = 2.0 + ((i * 1.3 + (reduceMotion ? 0 : phase * 8.0)) % 12.0);
      final z = -3.0 + (i % 7) * 4.5;
      final pt = camera.projectPoint(Vec3(x, y, z), size);
      if (pt == null) continue;
      final twinkle = 0.4 + 0.6 * math.sin(_t * 3 + i);
      _paint.color = (i % 2 == 0 ? AppColors.primary : AppColors.paper)
          .withAlpha((170 * twinkle).round());
      canvas.drawCircle(pt.offset, (0.09 * pt.scale).clamp(1.2, 3.8), _paint);
    }
  }

  void _drawLensVignette(Canvas canvas, Size size) {
    _paint
      ..style = PaintingStyle.fill
      ..shader = RadialGradient(
        radius: 0.95,
        colors: [
          Colors.transparent,
          Colors.black.withAlpha(_isDark ? 125 : 65),
        ],
        stops: const [0.58, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, _paint);
    _paint.shader = null;
  }

  void _drawQuad(
    Canvas canvas,
    Size size,
    List<Vec3> worldPts,
    Color fill, {
    Color? border,
  }) {
    final poly = camera.projectPolygon(worldPts, size);
    if (poly == null) return;
    final path = _pathFrom(poly.points);
    _paint
      ..style = PaintingStyle.fill
      ..color = fill;
    canvas.drawPath(path, _paint);
    if (border != null) {
      _stroke
        ..color = border
        ..strokeWidth = 0.85;
      canvas.drawPath(path, _stroke);
    }
  }

  void _drawLine3D(
    Canvas canvas,
    Size size,
    Vec3 a,
    Vec3 b,
    Paint paint,
  ) {
    final seg = camera.projectSegment(a, b, size);
    if (seg != null) {
      canvas.drawLine(seg.a, seg.b, paint);
    }
  }

  Path _pathFrom(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx, pts[i].dy);
    }
    return path..close();
  }

  @override
  bool shouldRepaint(ArenaPainter3D oldDelegate) =>
      oldDelegate.camera != camera ||
      oldDelegate.activeSeat != activeSeat ||
      oldDelegate.atmosphere != atmosphere ||
      oldDelegate.mode != mode ||
      oldDelegate.phase != phase ||
      oldDelegate.reduceMotion != reduceMotion;
}
