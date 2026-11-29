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
  orbit('Toàn cảnh 3D'),
  tour('Bay tham quan');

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

/// Cinema-grade real-time 3D perspective concert arena renderer with
/// multi-face shaded architecture, catwalk stage, live IMAG screens,
/// extruded 3D concert armchairs, rim-lit crowd, pyrotechnics & volumetric beams.
class ArenaPainter3D extends CustomPainter {
  ArenaPainter3D({
    required this.controller,
    required this.camera,
    required this.activeSeat,
    required this.atmosphere,
    required this.mode,
    required this.phase,
    required this.reduceMotion,
    this.reticleSeatId,
    this.reticlePulse = 0.0,
  });

  final MapController controller;
  final Camera3D camera;
  final Seat activeSeat;
  final ArenaAtmosphere atmosphere;
  final ArenaCameraMode mode;

  /// Continuous animation phase [0..1) driving beams, LED waves, haze & sparks.
  final double phase;
  final bool reduceMotion;

  /// Optional seat ID briefly highlighted with a glowing target lock reticle.
  final String? reticleSeatId;
  final double reticlePulse;

  static final _paint = Paint();
  static final _stroke = Paint()..style = PaintingStyle.stroke;

  bool get _isDark => atmosphere != ArenaAtmosphere.houseLights;
  double get _t => reduceMotion ? 0.25 : phase * math.pi * 2;

  Color get _stageAccent => switch (atmosphere) {
        ArenaAtmosphere.houseLights => const Color(0xFFF3C969),
        ArenaAtmosphere.showtime => AppColors.primary,
        ArenaAtmosphere.encore => const Color(0xFFFFE46B),
      };

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);

    _drawDomeAndStadiumShell(canvas, size);
    _drawArenaTiersAndAisles(canvas, size);
    _drawStageAndCatwalk(canvas, size);
    _drawFohBooth(canvas, size);
    _drawVolumetricBeams(canvas, size, behindCrowd: true);
    _drawAllSeatsAndCrowd3D(canvas, size);
    _drawStageFogRibbons(canvas, size);
    _drawVolumetricBeams(canvas, size, behindCrowd: false);
    if (atmosphere == ArenaAtmosphere.encore) {
      _drawPyrotechnicsAndConfetti(canvas, size);
    }
    _drawLensVignette(canvas, size);

    canvas.restore();
  }

  void _drawDomeAndStadiumShell(Canvas canvas, Size size) {
    final topColor = switch (atmosphere) {
      ArenaAtmosphere.houseLights => const Color(0xFF1D2026),
      ArenaAtmosphere.showtime => const Color(0xFF06070C),
      ArenaAtmosphere.encore => const Color(0xFF0A0914),
    };
    final horizonColor = switch (atmosphere) {
      ArenaAtmosphere.houseLights => const Color(0xFF343530),
      ArenaAtmosphere.showtime => const Color(0xFF121623),
      ArenaAtmosphere.encore => const Color(0xFF1E1A16),
    };

    _paint
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [topColor, horizonColor, const Color(0xFF0B0C0E)],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, _paint);
    _paint.shader = null;

    // Ambient stage sky halo radiating above the central stage rig.
    final haloPt = camera.projectPoint(const Vec3(0, 9.5, -8.5), size);
    if (haloPt != null) {
      final rad = (19.0 * haloPt.scale).clamp(60.0, size.width * 1.15);
      _paint
        ..style = PaintingStyle.fill
        ..shader = RadialGradient(
          colors: [
            (atmosphere == ArenaAtmosphere.encore
                    ? AppColors.primary
                    : const Color(0xFF7B61FF))
                .withAlpha(_isDark ? 42 : 20),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: haloPt.offset, radius: rad));
      canvas.drawCircle(haloPt.offset, rad, _paint);
      _paint.shader = null;
    }

    // Left & right architectural stadium side walls with vertical light ribs.
    final wallColor = switch (atmosphere) {
      ArenaAtmosphere.houseLights => const Color(0xFF252624),
      ArenaAtmosphere.showtime => const Color(0xFF0D0F16),
      ArenaAtmosphere.encore => const Color(0xFF121116),
    };
    for (final side in [-1.0, 1.0]) {
      final wx = side * 28.5;
      _drawQuad(
        canvas,
        size,
        [
          Vec3(wx, 0, -10),
          Vec3(wx, 0, 44),
          Vec3(wx, 18.0, 44),
          Vec3(wx, 18.0, -10),
        ],
        wallColor,
      );

      // Upper gallery fascia band along stadium walls.
      _stroke
        ..color = _stageAccent.withAlpha(_isDark ? 75 : 105)
        ..strokeWidth = 1.6;
      _drawLine3D(
          canvas, size, Vec3(wx, 10.5, -9), Vec3(wx, 10.5, 43), _stroke);

      // Vertical architectural wall ribs & glowing recessed wall sconces.
      for (double z = -4; z <= 40; z += 8.8) {
        _stroke
          ..color = const Color(0xFF3E424D).withAlpha(115)
          ..strokeWidth = 1.4;
        _drawLine3D(canvas, size, Vec3(wx, 0, z), Vec3(wx, 18.0, z), _stroke);

        final sconce =
            camera.projectPoint(Vec3(wx - side * 0.2, 10.5, z), size);
        if (sconce != null) {
          _paint
            ..style = PaintingStyle.fill
            ..color = _stageAccent.withAlpha(_isDark ? 165 : 210);
          canvas.drawCircle(
            sconce.offset,
            (0.22 * sconce.scale).clamp(1.2, 4.2),
            _paint,
          );
        }
      }

      // Subtle glowing green EXIT corridor sign on mid stadium wall.
      final exitPt =
          camera.projectPoint(Vec3(wx - side * 0.3, 4.4, 21.5), size);
      if (exitPt != null && exitPt.depth < 62) {
        final w = (1.35 * exitPt.scale).clamp(6.0, 22.0);
        final h = (0.55 * exitPt.scale).clamp(3.0, 9.0);
        _paint
          ..style = PaintingStyle.fill
          ..color = const Color(0xFF28D17C).withAlpha(200);
        canvas.drawRect(
          Rect.fromCenter(center: exitPt.offset, width: w, height: h),
          _paint,
        );
      }
    }

    // Arched arena steel roof trusses & hanging acoustic ceiling clouds.
    _stroke
      ..color = (_isDark ? const Color(0xFF293040) : const Color(0xFF53544D))
          .withAlpha(120)
      ..strokeWidth = 1.4;
    for (final z in [-8.0, 2.0, 13.0, 25.0, 38.0]) {
      _drawLine3D(
          canvas, size, Vec3(-28.5, 18.0, z), Vec3(0, 22.2, z), _stroke);
      _drawLine3D(canvas, size, Vec3(0, 22.2, z), Vec3(28.5, 18.0, z), _stroke);
      // Ceiling pendant house lights.
      if (!(_isDark && z > 20)) {
        for (final lx in [-11.0, 0.0, 11.0]) {
          final ly = lx == 0 ? 21.8 : 20.1;
          final bulb = camera.projectPoint(Vec3(lx, ly, z), size);
          if (bulb != null) {
            _paint
              ..style = PaintingStyle.fill
              ..color =
                  (_isDark ? const Color(0xFF8AA8FF) : const Color(0xFFFFE9B8))
                      .withAlpha(_isDark ? 95 : 195);
            canvas.drawCircle(
              bulb.offset,
              (0.26 * bulb.scale).clamp(1.2, 4.5),
              _paint,
            );
          }
        }
      }
    }
    for (final x in [-28.5, -14.0, 0.0, 14.0, 28.5]) {
      final y = x == 0 ? 22.2 : (x.abs() == 14 ? 20.1 : 18.0);
      _drawLine3D(canvas, size, Vec3(x, y, -10), Vec3(x, y, 44), _stroke);
    }
  }

  void _drawArenaTiersAndAisles(Canvas canvas, Size size) {
    final floorColor = switch (atmosphere) {
      ArenaAtmosphere.houseLights => const Color(0xFF2E2D29),
      ArenaAtmosphere.showtime => const Color(0xFF101218),
      ArenaAtmosphere.encore => const Color(0xFF151513),
    };
    final riserTop = switch (atmosphere) {
      ArenaAtmosphere.houseLights => const Color(0xFF3E3C36),
      ArenaAtmosphere.showtime => const Color(0xFF191C25),
      ArenaAtmosphere.encore => const Color(0xFF1D1E1D),
    };
    final riserFront = switch (atmosphere) {
      ArenaAtmosphere.houseLights => const Color(0xFF252420),
      ArenaAtmosphere.showtime => const Color(0xFF0E1016),
      ArenaAtmosphere.encore => const Color(0xFF101113),
    };

    // Main Standing dark-slate floor slab.
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-28.5, 0, -1),
        Vec3(28.5, 0, -1),
        Vec3(28.5, 0, 15.2),
        Vec3(-28.5, 0, 15.2),
      ],
      floorColor,
    );

    // Subtle reflective architectural floor expansion grid lines.
    _stroke
      ..color = Colors.white.withAlpha(_isDark ? 14 : 22)
      ..strokeWidth = 0.8;
    for (double x = -24; x <= 24; x += 6) {
      _drawLine3D(canvas, size, Vec3(x, 0.02, 0), Vec3(x, 0.02, 15.0), _stroke);
    }

    // Shimmering stage-light reflection pool across Standing floor!
    final stageGlow = camera.projectPoint(const Vec3(0, 0.06, 5.2), size);
    if (stageGlow != null) {
      final pulse = 0.85 + 0.15 * math.sin(_t * 2);
      final radius = (13.5 * stageGlow.scale * pulse).clamp(35.0, size.width);
      _paint
        ..style = PaintingStyle.fill
        ..shader = RadialGradient(
          colors: [
            (atmosphere == ArenaAtmosphere.encore
                    ? AppColors.primary
                    : const Color(0xFF83A4FF))
                .withAlpha(_isDark ? 55 : 28),
            Colors.transparent,
          ],
        ).createShader(
            Rect.fromCircle(center: stageGlow.offset, radius: radius));
      canvas.drawCircle(stageGlow.offset, radius, _paint);
      _paint.shader = null;
    }

    // VIP stepped riser tiers (6 rows) with front glass parapet & LED stairs.
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-16.0, 0, 14.9),
        Vec3(16.0, 0, 14.9),
        Vec3(16.0, 1.45, 14.9),
        Vec3(-16.0, 1.45, 14.9),
      ],
      riserFront,
      border: const Color(0xFF55534B),
    );
    // Illuminated VIP front glass rail.
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-16.0, 1.45, 14.9),
        Vec3(16.0, 1.45, 14.9),
        Vec3(16.0, 2.18, 14.9),
        Vec3(-16.0, 2.18, 14.9),
      ],
      const Color(0x2899C5FF),
      border: _stageAccent.withAlpha(130),
    );

    for (var row = 0; row < 6; row++) {
      final y = 1.45 + row * 0.46;
      final zFront = 15.0 + row * 2.02;
      final zBack = zFront + 2.02;
      _drawQuad(
        canvas,
        size,
        [
          Vec3(-16.0, y - 0.46, zFront),
          Vec3(16.0, y - 0.46, zFront),
          Vec3(16.0, y, zFront),
          Vec3(-16.0, y, zFront),
        ],
        riserFront,
      );
      _drawQuad(
        canvas,
        size,
        [
          Vec3(-16.0, y, zFront),
          Vec3(16.0, y, zFront),
          Vec3(16.0, y, zBack),
          Vec3(-16.0, y, zBack),
        ],
        riserTop,
        border: const Color(0xFF4B4942).withAlpha(85),
      );
      // Bright step nosing + center & side aisle LED safety strips.
      _stroke
        ..color = _stageAccent.withAlpha(205)
        ..strokeWidth = 2.1;
      for (final ax in [-15.2, -1.35, 1.15, 15.2]) {
        _drawLine3D(
          canvas,
          size,
          Vec3(ax, y + 0.04, zFront + 0.08),
          Vec3(ax, y + 0.04, zBack - 0.08),
          _stroke,
        );
      }
      // Subtle horizontal step-edge LED dot across center aisle.
      _drawLine3D(
        canvas,
        size,
        Vec3(-1.35, y + 0.03, zFront + 0.05),
        Vec3(1.15, y + 0.03, zFront + 0.05),
        _stroke..strokeWidth = 1.2,
      );
    }

    // Standard grand upper amphitheater bowl (5 wide tiers).
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-28.0, 3.8, 30.7),
        Vec3(28.0, 3.8, 30.7),
        Vec3(28.0, 5.15, 30.7),
        Vec3(-28.0, 5.15, 30.7),
      ],
      riserFront,
      border: const Color(0xFF56554E),
    );
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-28.0, 5.15, 30.7),
        Vec3(28.0, 5.15, 30.7),
        Vec3(28.0, 5.9, 30.7),
        Vec3(-28.0, 5.9, 30.7),
      ],
      const Color(0x2299C5FF),
      border: const Color(0xFFF0C66B).withAlpha(115),
    );

    for (var row = 0; row < 5; row++) {
      final y = 5.15 + row * 0.66;
      final zFront = 30.8 + row * 2.02;
      final zBack = zFront + 2.04;
      _drawQuad(
        canvas,
        size,
        [
          Vec3(-28.0, y - 0.66, zFront),
          Vec3(28.0, y - 0.66, zFront),
          Vec3(28.0, y, zFront),
          Vec3(-28.0, y, zFront),
        ],
        riserFront,
      );
      _drawQuad(
        canvas,
        size,
        [
          Vec3(-28.0, y, zFront),
          Vec3(28.0, y, zFront),
          Vec3(28.0, y, zBack),
          Vec3(-28.0, y, zBack),
        ],
        riserTop,
        border: const Color(0xFF4C4B44).withAlpha(80),
      );
      _stroke
        ..color = const Color(0xFFF0C66B).withAlpha(185)
        ..strokeWidth = 1.9;
      for (final ax in [-26.5, -1.65, 1.65, 26.5]) {
        _drawLine3D(
          canvas,
          size,
          Vec3(ax, y + 0.04, zFront + 0.08),
          Vec3(ax, y + 0.04, zBack - 0.08),
          _stroke,
        );
      }
    }

    // Steel front crowd barricade curving cleanly around catwalk.
    _stroke
      ..color = const Color(0xFF8C8B84).withAlpha(165)
      ..strokeWidth = 1.7;
    _drawLine3D(canvas, size, const Vec3(-15.5, 1.08, 2.3),
        const Vec3(-3.0, 1.08, 2.3), _stroke);
    _drawLine3D(canvas, size, const Vec3(3.0, 1.08, 2.3),
        const Vec3(15.5, 1.08, 2.3), _stroke);
    _drawLine3D(canvas, size, const Vec3(-3.0, 1.08, 2.3),
        const Vec3(-3.0, 1.08, 4.9), _stroke);
    _drawLine3D(canvas, size, const Vec3(3.0, 1.08, 2.3),
        const Vec3(3.0, 1.08, 4.9), _stroke);
    _drawLine3D(canvas, size, const Vec3(-3.0, 1.08, 4.9),
        const Vec3(3.0, 1.08, 4.9), _stroke);
    for (double x = -15; x <= 15; x += 3.0) {
      if (x.abs() < 2.8) continue;
      _drawLine3D(canvas, size, Vec3(x, 0, 2.3), Vec3(x, 1.08, 2.3), _stroke);
    }
  }

  void _drawStageAndCatwalk(Canvas canvas, Size size) {
    const hw = VenueGeometry3D.stageWidth * 0.5;
    const h = VenueGeometry3D.stageHeight;

    // Main stage apron + side walls + dark stage deck.
    _drawQuad(
      canvas,
      size,
      const [Vec3(-hw, 0, 0), Vec3(hw, 0, 0), Vec3(hw, h, 0), Vec3(-hw, h, 0)],
      const Color(0xFF141517),
      border: const Color(0xFF3E4144),
    );
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-hw, h, 0),
        Vec3(hw, h, 0),
        Vec3(hw, h, -9.4),
        Vec3(-hw, h, -9.4)
      ],
      const Color(0xFF1D2024),
      border: const Color(0xFF474A4E),
    );

    // Subwoofer stacks tucked symmetrically under the stage apron.
    for (final sx in [-11.5, -8.5, -5.5, 5.5, 8.5, 11.5]) {
      _drawQuad(
        canvas,
        size,
        [
          Vec3(sx - 1.0, 0.05, 0.08),
          Vec3(sx + 1.0, 0.05, 0.08),
          Vec3(sx + 1.0, 1.45, 0.08),
          Vec3(sx - 1.0, 1.45, 0.08),
        ],
        const Color(0xFF0C0D0F),
        border: const Color(0xFF383B40),
      );
    }

    // Center thrust catwalk runway extending into Standing pit!
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-2.1, 0, 3.7),
        Vec3(2.1, 0, 3.7),
        Vec3(2.1, h - 0.12, 3.7),
        Vec3(-2.1, h - 0.12, 3.7),
      ],
      const Color(0xFF131518),
      border: const Color(0xFF43474C),
    );
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-2.1, h - 0.12, 0),
        Vec3(2.1, h - 0.12, 0),
        Vec3(2.1, h - 0.12, 3.7),
        Vec3(-2.1, h - 0.12, 3.7),
      ],
      const Color(0xFF212428),
    );

    // Electric neon-lime stage & catwalk front edge LED strip.
    _stroke
      ..color = AppColors.primary.withAlpha(_isDark ? 250 : 215)
      ..strokeWidth = _isDark ? 3.2 : 2.4;
    _drawLine3D(canvas, size, const Vec3(-hw, h + 0.03, 0.02),
        const Vec3(-2.1, h + 0.03, 0.02), _stroke);
    _drawLine3D(canvas, size, const Vec3(2.1, h + 0.03, 0.02),
        const Vec3(hw, h + 0.03, 0.02), _stroke);
    _drawLine3D(canvas, size, const Vec3(-2.1, h - 0.08, 0.02),
        const Vec3(-2.1, h - 0.08, 3.7), _stroke);
    _drawLine3D(canvas, size, const Vec3(2.1, h - 0.08, 0.02),
        const Vec3(2.1, h - 0.08, 3.7), _stroke);
    _drawLine3D(canvas, size, const Vec3(-2.1, h - 0.08, 3.7),
        const Vec3(2.1, h - 0.08, 3.7), _stroke);

    // Elevated illuminated drum riser at rear center stage.
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-2.8, h, -4.3),
        Vec3(2.8, h, -4.3),
        Vec3(2.8, h + 0.65, -4.3),
        Vec3(-2.8, h + 0.65, -4.3),
      ],
      const Color(0xFF14161A),
      border: AppColors.primary.withAlpha(145),
    );
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-2.8, h + 0.65, -4.3),
        Vec3(2.8, h + 0.65, -4.3),
        Vec3(2.8, h + 0.65, -6.8),
        Vec3(-2.8, h + 0.65, -6.8),
      ],
      const Color(0xFF202329),
    );

    // Giant Central Animated LED Backdrop Wall.
    _drawGiantLedWall(canvas, size);

    // Left & Right LIVE IMAG Jumbotrons (with zoomed performer feed + LIVE dot!)
    _drawLiveImagScreens(canvas, size);

    // Cross-braced steel lighting truss towers & hanging curved PA line arrays.
    _drawTrussAndLineArrays(canvas, size, h);

    // Guitar amp stacks on stage left/right.
    for (final ax in [-9.2, 9.2]) {
      _drawQuad(
        canvas,
        size,
        [
          Vec3(ax - 1.1, h, -5.8),
          Vec3(ax + 1.1, h, -5.8),
          Vec3(ax + 1.1, h + 2.1, -5.8),
          Vec3(ax - 1.1, h + 2.1, -5.8),
        ],
        const Color(0xFF121316),
        border: const Color(0xFF4B4E52),
      );
    }

    // Live silhouetted band on stage (drummer on riser, lead singer on catwalk, guitarists).
    _drawPerformer(canvas, size, const Vec3(0, h + 0.65, -5.4), 1.62,
        sway: math.sin(_t * 2) * 0.14, role: _StageRole.drummer);
    _drawPerformer(canvas, size, const Vec3(0.0, h - 0.12, 1.8), 1.84,
        sway: math.sin(_t) * 0.22, role: _StageRole.vocalist);
    _drawPerformer(canvas, size, const Vec3(-6.0, h, -2.5), 1.78,
        sway: math.cos(_t * 1.4) * 0.16, role: _StageRole.guitarist);
    _drawPerformer(canvas, size, const Vec3(5.8, h, -2.6), 1.76,
        sway: math.sin(_t * 1.3 + 1) * 0.16, role: _StageRole.guitarist);
  }

  void _drawGiantLedWall(Canvas canvas, Size size) {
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
    if (ledPoly == null) return;

    final screenPath = _pathFrom(ledPoly.points);
    final screenBounds = screenPath.getBounds();

    // Fast radial bloom behind LED screen (zero blur-filter raster overhead).
    if (_isDark) {
      final glowRect = screenBounds.inflate(screenBounds.width * 0.16);
      _paint
        ..style = PaintingStyle.fill
        ..shader = RadialGradient(
          colors: [
            (atmosphere == ArenaAtmosphere.encore
                    ? AppColors.primary
                    : const Color(0xFF8AA8FF))
                .withAlpha(56),
            Colors.transparent,
          ],
        ).createShader(glowRect);
      canvas.drawRect(glowRect, _paint);
      _paint.shader = null;
    }

    canvas.save();
    canvas.clipPath(screenPath);

    final gradColors = switch (atmosphere) {
      ArenaAtmosphere.houseLights => const [
          Color(0xFF1A1D1B),
          Color(0xFF2A2E25),
          Color(0xFF141513),
        ],
      ArenaAtmosphere.showtime => const [
          Color(0xFF0A1124),
          Color(0xFF281945),
          Color(0xFF0A1419),
        ],
      ArenaAtmosphere.encore => const [
          Color(0xFF242D09),
          Color(0xFF391D3D),
          Color(0xFF141610),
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

    // Animated radial plasma aura inside the LED screen.
    final orbX = math.sin(_t) * lw * 0.45;
    final orbProj =
        camera.projectPoint(Vec3(orbX, (lb + lt) * 0.55, lz + 0.04), size);
    if (orbProj != null) {
      final r = (screenBounds.width * 0.48).clamp(24.0, 260.0);
      _paint
        ..style = PaintingStyle.fill
        ..shader = RadialGradient(
          colors: [
            _stageAccent.withAlpha(_isDark ? 62 : 34),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: orbProj.offset, radius: r));
      canvas.drawCircle(orbProj.offset, r, _paint);
      _paint.shader = null;
    }

    // 24 animated frequency equalizer bars with glowing peak-hold caps.
    const barCount = 24;
    for (var i = 0; i < barCount; i++) {
      final u = (i + 0.5) / barCount;
      final xWorld = -lw + u * (lw * 2);
      final pulse = 0.24 +
          0.46 * (0.5 + 0.5 * math.sin(_t * 2 + i * 0.52)) +
          0.22 * (0.5 + 0.5 * math.cos(_t * 3 - i * 0.35));
      final topY = lb + (lt - lb) * (0.14 + pulse * 0.72);
      final seg = camera.projectSegment(
        Vec3(xWorld, lb + 0.35, lz + 0.05),
        Vec3(xWorld, topY, lz + 0.05),
        size,
      );
      if (seg != null) {
        final isAccent = i % 3 == 0 || atmosphere == ArenaAtmosphere.encore;
        final barW = (screenBounds.width / (barCount * 1.95)).clamp(1.5, 8.5);
        _stroke
          ..color = (isAccent ? AppColors.primary : const Color(0xFF9F85FF))
              .withAlpha(_isDark ? 155 : 95)
          ..strokeWidth = barW;
        canvas.drawLine(seg.a, seg.b, _stroke);

        // Bright floating peak cap.
        final cap =
            camera.projectPoint(Vec3(xWorld, topY + 0.35, lz + 0.06), size);
        if (cap != null) {
          _paint
            ..style = PaintingStyle.fill
            ..color = AppColors.paper.withAlpha(_isDark ? 210 : 120);
          canvas.drawRect(
            Rect.fromCenter(center: cap.offset, width: barW, height: 2.2),
            _paint,
          );
        }
      }
    }

    // Dual glowing concert frequency sine ribbons.
    for (final layer in [0, 1]) {
      final wavePath = Path();
      var started = false;
      for (var step = 0; step <= 26; step++) {
        final u = step / 26.0;
        final xW = -lw + u * (lw * 2);
        final yW = (lb + lt) * (layer == 0 ? 0.52 : 0.44) +
            math.sin(u * math.pi * (4 + layer * 2) + _t * (2 - layer)) *
                (layer == 0 ? 1.45 : 0.85) +
            math.cos(u * math.pi * 7 - _t) * 0.45;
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
          ..color = (layer == 0 ? AppColors.primary : const Color(0xFFC4B5FD))
              .withAlpha(layer == 0 ? 235 : 140)
          ..strokeWidth = layer == 0 ? 2.4 : 1.4;
        canvas.drawPath(wavePath, _stroke);
      }
    }

    // Perspective-aligned kinetic title + date subtitle inside LED frame.
    final centerProj = camera.projectPoint(
      const Vec3(0, (lb + lt) * 0.58, lz + 0.1),
      size,
    );
    final leftEdge = camera.projectPoint(
      const Vec3(-lw * 0.86, (lb + lt) * 0.58, lz + 0.1),
      size,
    );
    final rightEdge = camera.projectPoint(
      const Vec3(lw * 0.86, (lb + lt) * 0.58, lz + 0.1),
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
            color: AppColors.paper.withAlpha(_isDark ? 245 : 220),
            shadows: const [Shadow(color: Color(0xDD000000), blurRadius: 8)],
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

    // Illuminated LED frame bezel.
    _stroke
      ..color = _stageAccent.withAlpha(175)
      ..strokeWidth = 1.8;
    canvas.drawPath(screenPath, _stroke);
  }

  void _drawLiveImagScreens(Canvas canvas, Size size) {
    for (final side in [-1.0, 1.0]) {
      final innerX = side * 14.9;
      final outerX = side * 21.0;
      final imagPoly = camera.projectPolygon(
        [
          Vec3(innerX, 4.5, -5.8),
          Vec3(outerX, 4.5, -3.1),
          Vec3(outerX, 10.4, -3.1),
          Vec3(innerX, 10.4, -5.8),
        ],
        size,
      );
      if (imagPoly == null) continue;
      final path = _pathFrom(imagPoly.points);
      final bounds = path.getBounds();
      if (bounds.width < 12) continue;

      canvas.save();
      canvas.clipPath(path);

      // Live concert camera backdrop gradient.
      _paint
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _isDark
              ? const [Color(0xFF151E34), Color(0xFF28203A), Color(0xFF0E1117)]
              : const [Color(0xFF252825), Color(0xFF333630), Color(0xFF191B19)],
        ).createShader(bounds);
      canvas.drawRect(bounds, _paint);
      _paint.shader = null;

      // Soft stage spotlight flare inside IMAG feed.
      final flare = Offset(
        bounds.center.dx + math.sin(_t + side) * bounds.width * 0.2,
        bounds.top + bounds.height * 0.28,
      );
      _paint
        ..shader = RadialGradient(
          colors: [
            _stageAccent.withAlpha(_isDark ? 90 : 45),
            Colors.transparent,
          ],
        ).createShader(
            Rect.fromCircle(center: flare, radius: bounds.width * 0.6));
      canvas.drawCircle(flare, bounds.width * 0.6, _paint);
      _paint.shader = null;

      // Zoomed-in close-up silhouette of lead performer on IMAG jumbotron!
      final sway = math.sin(_t) * bounds.width * 0.04;
      final headC =
          Offset(bounds.center.dx + sway, bounds.top + bounds.height * 0.44);
      _paint.color = const Color(0xFF0B0C0E);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(
              bounds.center.dx + sway, bounds.bottom - bounds.height * 0.12),
          width: bounds.width * 0.56,
          height: bounds.height * 0.62,
        ),
        _paint,
      );
      canvas.drawCircle(headC, bounds.width * 0.13, _paint);
      // Rim light on close-up performer silhouette.
      _stroke
        ..color = AppColors.primary.withAlpha(155)
        ..strokeWidth = 1.2;
      canvas.drawCircle(headC, bounds.width * 0.13, _stroke);

      // Pulsing red LIVE broadcast indicator in top-left of IMAG screen.
      if (bounds.width > 34) {
        final blink = 0.55 + 0.45 * math.sin(_t * 4);
        _paint.color = const Color(0xFFFF4646).withAlpha((230 * blink).round());
        canvas.drawCircle(
          Offset(bounds.left + 8, bounds.top + 8),
          2.6,
          _paint,
        );
      }

      canvas.restore();

      _stroke
        ..color = _stageAccent.withAlpha(_isDark ? 175 : 110)
        ..strokeWidth = 1.5;
      canvas.drawPath(path, _stroke);
    }
  }

  void _drawTrussAndLineArrays(Canvas canvas, Size size, double stageH) {
    // Overhead cross-braced horizontal lighting truss.
    _stroke
      ..color = const Color(0xFF5D6168)
      ..strokeWidth = 2.0;
    _drawLine3D(canvas, size, const Vec3(-15.2, 13.7, -1.0),
        const Vec3(15.2, 13.7, -1.0), _stroke);
    _drawLine3D(canvas, size, const Vec3(-15.2, 14.6, -1.0),
        const Vec3(15.2, 14.6, -1.0), _stroke);
    // Lattice X-bracing along overhead bridge.
    _stroke
      ..color = const Color(0xFF494D54)
      ..strokeWidth = 1.0;
    for (double x = -15.0; x < 15.0; x += 2.5) {
      _drawLine3D(canvas, size, Vec3(x, 13.7, -1.0), Vec3(x + 2.5, 14.6, -1.0),
          _stroke);
      _drawLine3D(canvas, size, Vec3(x + 2.5, 13.7, -1.0), Vec3(x, 14.6, -1.0),
          _stroke);
    }

    // Left & right cross-braced support towers + curved hanging PA speaker arrays.
    for (final side in [-1.0, 1.0]) {
      final tx = side * 14.9;
      _stroke
        ..color = const Color(0xFF5D6168)
        ..strokeWidth = 2.0;
      _drawLine3D(canvas, size, Vec3(tx - 0.35, stageH, -1.0),
          Vec3(tx - 0.35, 14.6, -1.0), _stroke);
      _drawLine3D(canvas, size, Vec3(tx + 0.35, stageH, -1.0),
          Vec3(tx + 0.35, 14.6, -1.0), _stroke);
      _stroke
        ..color = const Color(0xFF474A51)
        ..strokeWidth = 1.0;
      for (double y = stageH; y < 14.0; y += 2.0) {
        _drawLine3D(canvas, size, Vec3(tx - 0.35, y, -1.0),
            Vec3(tx + 0.35, y + 2.0, -1.0), _stroke);
      }

      // Segmented curved PA speaker line-array banana (5 stacked cabinets).
      for (var cab = 0; cab < 5; cab++) {
        final topY = 13.3 - cab * 1.02;
        final curveZ = -1.1 + cab * cab * 0.06;
        _drawQuad(
          canvas,
          size,
          [
            Vec3(side * 13.2, topY - 0.88, curveZ),
            Vec3(side * 14.3, topY - 0.88, curveZ),
            Vec3(side * 14.3, topY, curveZ - 0.12),
            Vec3(side * 13.2, topY, curveZ - 0.12),
          ],
          const Color(0xFF0E1013),
          border: const Color(0xFF4F535A),
        );
      }
    }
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
      ..color = const Color(0xFF0A0B0D);
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..color = _stageAccent.withAlpha(_isDark ? 175 : 95)
      ..strokeWidth = (hPx * 0.032).clamp(0.9, 2.0)
      ..strokeCap = StrokeCap.round;

    final midX = (head.offset.dx + foot.offset.dx) * 0.5;
    final shoulderY = head.offset.dy + hPx * 0.22;
    final hipY = head.offset.dy + hPx * 0.58;

    // Backlight halo behind center vocalist for theatrical concert depth.
    if (role == _StageRole.vocalist && _isDark) {
      _paint
        ..style = PaintingStyle.fill
        ..shader = RadialGradient(
          colors: [AppColors.primary.withAlpha(65), Colors.transparent],
        ).createShader(
          Rect.fromCircle(
            center: Offset(midX, shoulderY + hPx * 0.12),
            radius: hPx * 0.72,
          ),
        );
      canvas.drawCircle(
          Offset(midX, shoulderY + hPx * 0.12), hPx * 0.72, _paint);
      _paint.shader = null;
    }

    // Multi-piece drum kit silhouette behind drummer.
    if (role == _StageRole.drummer) {
      final kickCenter = Offset(foot.offset.dx, foot.offset.dy - hPx * 0.24);
      canvas.drawCircle(kickCenter, hPx * 0.27, fill);
      canvas.drawCircle(kickCenter, hPx * 0.27, rim);
      // Shimmering crash cymbals catching stage lights.
      final glint = Paint()
        ..color = const Color(0xFFFFE98A).withAlpha(200)
        ..strokeWidth = (hPx * 0.04).clamp(1.2, 2.4)
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(midX - hPx * 0.52, shoulderY - hPx * 0.03),
        Offset(midX - hPx * 0.18, shoulderY + hPx * 0.05),
        glint,
      );
      canvas.drawLine(
        Offset(midX + hPx * 0.18, shoulderY + hPx * 0.05),
        Offset(midX + hPx * 0.52, shoulderY - hPx * 0.03),
        glint,
      );
    }

    // Tapered human performer silhouette.
    final torso = Path()
      ..moveTo(midX - hPx * 0.18, shoulderY)
      ..lineTo(midX + hPx * 0.18, shoulderY)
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

    if (role == _StageRole.vocalist) {
      canvas.drawLine(
        Offset(midX + hPx * 0.17, foot.offset.dy),
        Offset(midX + hPx * 0.11, head.offset.dy + hPx * 0.08),
        rim,
      );
    } else if (role == _StageRole.guitarist) {
      canvas.drawLine(
        Offset(midX - hPx * 0.24, hipY),
        Offset(midX + hPx * 0.36, shoulderY - hPx * 0.06),
        rim..strokeWidth = (hPx * 0.048).clamp(1.2, 2.5),
      );
    }
  }

  void _drawFohBooth(Canvas canvas, Size size) {
    const y0 = 3.9;
    const y1 = 5.05;
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-3.2, y0, 28.4),
        Vec3(3.2, y0, 28.4),
        Vec3(3.2, y1, 28.4),
        Vec3(-3.2, y1, 28.4),
      ],
      const Color(0xFF15181D),
      border: const Color(0xFF565B63),
    );
    _drawQuad(
      canvas,
      size,
      const [
        Vec3(-3.2, y1, 28.4),
        Vec3(3.2, y1, 28.4),
        Vec3(3.2, y1, 30.2),
        Vec3(-3.2, y1, 30.2),
      ],
      const Color(0xFF20242C),
    );
    // Glowing twin sound & lighting mixer meters on FOH desk.
    for (final mx in [-1.5, -0.5, 0.5, 1.5]) {
      final pt = camera.projectPoint(Vec3(mx, y1 + 0.14, 29.2), size);
      if (pt != null) {
        _paint
          ..style = PaintingStyle.fill
          ..color =
              (mx.abs() < 1.0 ? AppColors.primary : const Color(0xFF5CE1E6))
                  .withAlpha(205);
        canvas.drawCircle(
          pt.offset,
          (0.16 * pt.scale).clamp(1.3, 4.0),
          _paint,
        );
      }
    }
  }

  void _drawAllSeatsAndCrowd3D(Canvas canvas, Size size) {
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
      final distanceFade = (1.0 - (item.depth / 96.0)).clamp(0.42, 1.0);

      const seatHalfW = 0.57;
      const seatHalfD = 0.43;

      final baseColor = isSelected || isInspected
          ? AppColors.primary
          : switch (status) {
              SeatStatus.available => Color.lerp(
                  const Color(0xFF13151B),
                  AppColors.zone(seat.zone),
                  _isDark ? 0.68 * distanceFade : 0.88 * distanceFade,
                )!,
              SeatStatus.booked => Color.lerp(
                  const Color(0xFF14161C),
                  const Color(0xFF4C4F59),
                  distanceFade,
                )!,
              SeatStatus.locked => const Color(0xFF2D2C28),
            };

      if (seat.zone == SeatZone.standing) {
        // Numbered standing pit floor marker pad with glowing edge if selected.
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
              : Colors.black.withAlpha(80),
        );
      } else {
        // True 3D extruded multi-face concert armchair (front base + cushion + backrest + armrests)!
        final frontShade = Color.lerp(baseColor, Colors.black, 0.38)!;
        final backShade =
            Color.lerp(baseColor, Colors.white, isSelected ? 0.24 : 0.12)!;
        final rimHighlight =
            Color.lerp(baseColor, _stageAccent, isSelected ? 0.4 : 0.24)!;

        // Front apron under seat cushion.
        _drawQuad(
          canvas,
          size,
          [
            Vec3(pos.x - seatHalfW * 0.9, pos.y + 0.08, pos.z - seatHalfD),
            Vec3(pos.x + seatHalfW * 0.9, pos.y + 0.08, pos.z - seatHalfD),
            Vec3(pos.x + seatHalfW * 0.9, pos.y + 0.44, pos.z - seatHalfD),
            Vec3(pos.x - seatHalfW * 0.9, pos.y + 0.44, pos.z - seatHalfD),
          ],
          frontShade,
        );
        // Horizontal seat cushion.
        _drawQuad(
          canvas,
          size,
          [
            Vec3(pos.x - seatHalfW, pos.y + 0.44, pos.z - seatHalfD),
            Vec3(pos.x + seatHalfW, pos.y + 0.44, pos.z - seatHalfD),
            Vec3(pos.x + seatHalfW, pos.y + 0.44, pos.z + seatHalfD),
            Vec3(pos.x - seatHalfW, pos.y + 0.44, pos.z + seatHalfD),
          ],
          baseColor,
        );
        // Upright padded backrest catching stage rim light along its top edge.
        _drawQuad(
          canvas,
          size,
          [
            Vec3(pos.x - seatHalfW, pos.y + 0.44, pos.z + seatHalfD),
            Vec3(pos.x + seatHalfW, pos.y + 0.44, pos.z + seatHalfD),
            Vec3(pos.x + seatHalfW * 0.94, pos.y + 1.12,
                pos.z + seatHalfD + 0.12),
            Vec3(pos.x - seatHalfW * 0.94, pos.y + 1.12,
                pos.z + seatHalfD + 0.12),
          ],
          backShade,
          border: (isSelected || isInspected)
              ? AppColors.ink
              : Colors.black.withAlpha(85),
        );
        // Crisp top-edge rim highlight + side armrests when reasonably close.
        if (item.depth < 34) {
          _stroke
            ..color = rimHighlight.withAlpha(185)
            ..strokeWidth = 1.4;
          _drawLine3D(
            canvas,
            size,
            Vec3(pos.x - seatHalfW * 0.9, pos.y + 1.12,
                pos.z + seatHalfD + 0.12),
            Vec3(pos.x + seatHalfW * 0.9, pos.y + 1.12,
                pos.z + seatHalfD + 0.12),
            _stroke,
          );
          // Subtle side armrests.
          _stroke
            ..color = frontShade.withAlpha(220)
            ..strokeWidth = 1.8;
          for (final sx in [-seatHalfW, seatHalfW]) {
            _drawLine3D(
              canvas,
              size,
              Vec3(pos.x + sx, pos.y + 0.62, pos.z - seatHalfD * 0.7),
              Vec3(pos.x + sx, pos.y + 0.68, pos.z + seatHalfD),
              _stroke,
            );
          }
        }
      }

      // Rim-lit 3D audience concertgoers on booked seats!
      if (!isSelected && !isInspected && status == SeatStatus.booked) {
        final personY = pos.y +
            (seat.zone == SeatZone.standing ? 1.58 : 1.18) +
            ((seat.col % 3) - 1) * 0.06;
        final headPt = camera.projectPoint(Vec3(pos.x, personY, pos.z), size);
        final shoulderPt = camera.projectPoint(
          Vec3(pos.x, personY - 0.36, pos.z),
          size,
        );
        if (headPt != null && shoulderPt != null) {
          final r = (0.19 * headPt.scale).clamp(1.7, 17.0);
          final bodyColor = Color.lerp(
            const Color(0xFF0E1016),
            const Color(0xFF2E323D),
            _isDark ? 0.42 * distanceFade : 0.78 * distanceFade,
          )!;
          _paint
            ..style = PaintingStyle.fill
            ..color = bodyColor;
          canvas.drawOval(
            Rect.fromCenter(
              center: shoulderPt.offset,
              width: r * 3.0,
              height: r * 1.95,
            ),
            _paint,
          );
          canvas.drawCircle(headPt.offset, r, _paint);

          // Stage bounce rim-light crescent so silhouettes read cleanly in 3D depth!
          if (item.depth < 38) {
            _stroke
              ..color = _stageAccent.withAlpha((85 * distanceFade).round())
              ..strokeWidth = (r * 0.14).clamp(0.7, 1.8);
            canvas.drawArc(
              Rect.fromCircle(center: headPt.offset, radius: r),
              -math.pi * 0.85,
              math.pi * 0.7,
              false,
              _stroke,
            );
          }

          // Crowd sea of glowing lightsticks swaying in Showtime (sparse) & Encore (full sea)!
          final showStick = atmosphere == ArenaAtmosphere.encore
              ? (seat.col + VenueGeometry3D.rowIndex(seat)) % 2 == 0
              : (atmosphere == ArenaAtmosphere.showtime &&
                  (seat.col * 3 + VenueGeometry3D.rowIndex(seat)) % 5 == 0);
          if (showStick) {
            final swayX = math.sin(_t * 2 + seat.col * 0.85) * 0.24;
            final stickPt = camera.projectPoint(
              Vec3(pos.x + 0.26 + swayX, personY + 0.35, pos.z - 0.1),
              size,
            );
            if (stickPt != null) {
              final sr = (0.12 * stickPt.scale).clamp(1.3, 4.8);
              final stickColor =
                  seat.col.isEven ? AppColors.primary : const Color(0xFFFFF3CC);
              // Soft halo glow around lightstick.
              _paint.color = stickColor.withAlpha(65);
              canvas.drawCircle(stickPt.offset, sr * 2.4, _paint);
              _paint.color = stickColor.withAlpha(235);
              canvas.drawCircle(stickPt.offset, sr, _paint);
            }
          }
        }
      }

      // Glowing beacon pillar + floating pill tag on selected/inspected seats.
      if (isSelected || isInspected) {
        final beaconH =
            mode == ArenaCameraMode.seatPov ? 1.75 : (isInspected ? 4.4 : 2.7);
        final seg = camera.projectSegment(
          Vec3(pos.x, pos.y + 0.5, pos.z),
          Vec3(pos.x, pos.y + beaconH, pos.z),
          size,
        );
        if (seg != null) {
          final pulse = 0.65 + 0.35 * math.sin(_t * 2);
          // Outer soft glow beam.
          _stroke
            ..color = AppColors.primary.withAlpha((65 * pulse).round())
            ..strokeWidth = isInspected ? 8.5 : 5.0;
          canvas.drawLine(seg.a, seg.b, _stroke);
          // Crisp inner lime core.
          _stroke
            ..color = AppColors.primary.withAlpha((225 * pulse).round())
            ..strokeWidth = isInspected ? 2.6 : 1.8;
          canvas.drawLine(seg.a, seg.b, _stroke);

          if (isInspected || item.depth < 36) {
            _drawFloatingTag(
              canvas,
              seg.b.translate(0, -10),
              isInspected && mode != ArenaCameraMode.seatPov
                  ? 'ĐANG XEM · ${seat.id}'
                  : seat.id,
              highlighted: isInspected,
            );
          }
        }
      }

      // Target lock-on corner reticle when user taps a seat directly in 3D!
      if (reticleSeatId == seat.id && reticlePulse > 0.01) {
        final pt = camera.projectPoint(Vec3(pos.x, pos.y + 0.7, pos.z), size);
        if (pt != null) {
          final boxR =
              (1.1 * pt.scale * (1.35 - 0.35 * reticlePulse)).clamp(14.0, 38.0);
          _drawTargetReticle(canvas, pt.offset, boxR, reticlePulse);
        }
      }
    }
  }

  void _drawTargetReticle(
    Canvas canvas,
    Offset center,
    double radius,
    double alphaFactor,
  ) {
    final len = radius * 0.42;
    _stroke
      ..color = AppColors.primary.withAlpha((245 * alphaFactor).round())
      ..strokeWidth = 2.4;
    for (final sx in [-1.0, 1.0]) {
      for (final sy in [-1.0, 1.0]) {
        final corner = Offset(center.dx + sx * radius, center.dy + sy * radius);
        canvas.drawLine(corner, corner.translate(-sx * len, 0), _stroke);
        canvas.drawLine(corner, corner.translate(0, -sy * len), _stroke);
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

  void _drawStageFogRibbons(Canvas canvas, Size size) {
    if (!_isDark) return;
    for (var i = 0; i < 3; i++) {
      final drift = math.sin(_t * 0.8 + i * 2.1) * 4.5;
      final pt = camera.projectPoint(
        Vec3(-7.0 + i * 7.0 + drift, 2.35, -0.5 + i * 0.9),
        size,
      );
      if (pt == null) continue;
      final w = (10.5 * pt.scale).clamp(40.0, size.width * 0.85);
      final h = (2.2 * pt.scale).clamp(12.0, 68.0);
      final rect = Rect.fromCenter(center: pt.offset, width: w, height: h);
      _paint
        ..style = PaintingStyle.fill
        ..shader = RadialGradient(
          colors: [
            (atmosphere == ArenaAtmosphere.encore
                    ? const Color(0xFFE8FA98)
                    : const Color(0xFFB5C7FF))
                .withAlpha(24),
            Colors.transparent,
          ],
        ).createShader(rect);
      canvas.drawOval(rect, _paint);
      _paint.shader = null;
    }
  }

  void _drawVolumetricBeams(
    Canvas canvas,
    Size size, {
    required bool behindCrowd,
  }) {
    if (atmosphere == ArenaAtmosphere.houseLights && !behindCrowd) return;

    const fixtures = [-13.2, -9.4, -5.6, -1.9, 1.9, 5.6, 9.4, 13.2];
    final alpha = switch (atmosphere) {
      ArenaAtmosphere.houseLights => 22,
      ArenaAtmosphere.showtime => behindCrowd ? 46 : 28,
      ArenaAtmosphere.encore => behindCrowd ? 64 : 44,
    };

    for (var i = 0; i < fixtures.length; i++) {
      final isBack = i.isEven;
      if (isBack != behindCrowd) continue;
      final fx = fixtures[i];
      final swing = math.sin(_t + i * 0.95) *
          (atmosphere == ArenaAtmosphere.encore ? 10.5 : 6.0);
      final targetZ = behindCrowd ? -2.2 : 11.0 + (i % 3) * 6.5;
      final targetY = behindCrowd ? 2.15 : 0.1;

      final origin = camera.projectPoint(Vec3(fx, 13.7, -1.0), size);
      final leftEnd = camera.projectPoint(
        Vec3(fx + swing - 2.9, targetY, targetZ),
        size,
      );
      final rightEnd = camera.projectPoint(
        Vec3(fx + swing + 2.9, targetY, targetZ),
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

      final endMid = Offset.lerp(leftEnd.offset, rightEnd.offset, 0.5)!;
      // Wide soft outer volumetric haze cone.
      final outerPath = Path()
        ..moveTo(origin.offset.dx, origin.offset.dy)
        ..lineTo(leftEnd.offset.dx, leftEnd.offset.dy)
        ..lineTo(rightEnd.offset.dx, rightEnd.offset.dy)
        ..close();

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
      canvas.drawPath(outerPath, _paint);

      // Bright narrow inner core beam for realistic moving-head depth!
      final coreL = Offset.lerp(leftEnd.offset, rightEnd.offset, 0.32)!;
      final coreR = Offset.lerp(leftEnd.offset, rightEnd.offset, 0.68)!;
      final corePath = Path()
        ..moveTo(origin.offset.dx, origin.offset.dy)
        ..lineTo(coreL.dx, coreL.dy)
        ..lineTo(coreR.dx, coreR.dy)
        ..close();
      _paint.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withAlpha((alpha * 0.72).round()),
          beamColor.withAlpha(0),
        ],
      ).createShader(Rect.fromPoints(origin.offset, endMid));
      canvas.drawPath(corePath, _paint);
      _paint
        ..shader = null
        ..blendMode = BlendMode.srcOver;

      // Glowing truss fixture bulb + subtle star lens flare.
      final bulbR = (0.25 * origin.scale).clamp(2.2, 6.2);
      _paint.color = beamColor.withAlpha(110);
      canvas.drawCircle(origin.offset, bulbR * 2.1, _paint);
      _paint.color = Colors.white.withAlpha(240);
      canvas.drawCircle(origin.offset, bulbR * 0.85, _paint);
    }
  }

  void _drawPyrotechnicsAndConfetti(Canvas canvas, Size size) {
    // 4 synchronized stage-front golden-lime spark fountains!
    const jets = [-10.5, -4.2, 4.2, 10.5];
    for (var j = 0; j < jets.length; j++) {
      final jx = jets[j];
      for (var p = 0; p < 8; p++) {
        final life = ((phase * 3.0 + p * 0.125 + j * 0.17) % 1.0);
        final spread = ((p % 5) - 2) * 0.42 * life;
        final py = VenueGeometry3D.stageHeight + life * 5.2 - life * life * 2.8;
        final pt = camera.projectPoint(Vec3(jx + spread, py, 0.15), size);
        if (pt == null) continue;
        final fade = (1.0 - life).clamp(0.0, 1.0);
        final r = (0.14 * pt.scale * fade).clamp(1.2, 4.2);
        _paint
          ..style = PaintingStyle.fill
          ..color = (p.isEven ? const Color(0xFFFFE57F) : AppColors.primary)
              .withAlpha((240 * fade).round());
        canvas.drawCircle(pt.offset, r, _paint);
      }
    }

    // Floating sparkling 3D confetti drifting through the stadium air.
    for (var i = 0; i < 36; i++) {
      final seed = i * 1.6180339;
      final x = math.sin(seed * 7 + _t * 0.45) * 18.0;
      final y = 1.8 +
          ((14.0 - ((i * 1.4 + (reduceMotion ? 0 : phase * 10.0)) % 12.2)));
      final z = -3.0 + (i % 8) * 4.4;
      final pt = camera.projectPoint(Vec3(x, y, z), size);
      if (pt == null) continue;
      final twinkle = 0.45 + 0.55 * math.sin(_t * 3 + i);
      _paint.color = (i % 3 == 0
              ? AppColors.primary
              : (i % 3 == 1 ? const Color(0xFFFFE57F) : AppColors.paper))
          .withAlpha((195 * twinkle).round());
      final s = (0.11 * pt.scale).clamp(1.3, 4.2);
      canvas.drawRect(
        Rect.fromCenter(center: pt.offset, width: s * 1.6, height: s),
        _paint,
      );
    }
  }

  void _drawLensVignette(Canvas canvas, Size size) {
    _paint
      ..style = PaintingStyle.fill
      ..shader = RadialGradient(
        radius: 0.96,
        colors: [
          Colors.transparent,
          Colors.black.withAlpha(_isDark ? 120 : 60),
        ],
        stops: const [0.6, 1.0],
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
      oldDelegate.reduceMotion != reduceMotion ||
      oldDelegate.reticleSeatId != reticleSeatId ||
      oldDelegate.reticlePulse != reticlePulse;
}
