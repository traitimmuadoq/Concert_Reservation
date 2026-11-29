import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'seat.dart';

/// Right-handed 3D point in meters inside the Encore concert arena.
/// X: left (-) to right (+), Y: up (+), Z: stage (0 / -) toward rear (+).
class Vec3 {
  const Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  Vec3 operator +(Vec3 other) => Vec3(x + other.x, y + other.y, z + other.z);
  Vec3 operator -(Vec3 other) => Vec3(x - other.x, y - other.y, z - other.z);
  Vec3 operator *(double s) => Vec3(x * s, y * s, z * s);
  Vec3 operator -() => Vec3(-x, -y, -z);

  double get length => math.sqrt(x * x + y * y + z * z);

  Vec3 normalized() {
    final len = length;
    if (len < 1e-9) return const Vec3(0, 0, -1);
    return Vec3(x / len, y / len, z / len);
  }

  double dot(Vec3 other) => x * other.x + y * other.y + z * other.z;

  Vec3 cross(Vec3 other) => Vec3(
        y * other.z - z * other.y,
        z * other.x - x * other.z,
        x * other.y - y * other.x,
      );
}

/// Physical 3D dimensions shared by the sightline scorer and 3D renderer.
class VenueGeometry3D {
  static const worldCenterX = 560.0;
  static const stageFrontWorldY = 86.0;
  static const metersPerWorldX = 0.048;
  static const metersPerWorldZ = 0.056;

  static const stageWidth = 28.8;
  static const stageDepth = 9.5;
  static const stageHeight = 2.15;
  static const stageCenter = Vec3(0, 4.6, -4.2);

  static const ledWallZ = -8.4;
  static const ledBottomY = 2.6;
  static const ledTopY = 12.0;
  static const ledHalfWidth = 12.2;

  static int rowIndex(Seat seat) =>
      (seat.row.codeUnitAt(0) - 65).clamp(0, 25);

  /// Floor elevation in meters at a given seat.
  static double floorElevation(Seat seat) {
    final r = rowIndex(seat);
    return switch (seat.zone) {
      SeatZone.standing => 0.0,
      SeatZone.vip => 1.45 + r * 0.46,
      SeatZone.standard => 5.15 + r * 0.66,
    };
  }

  /// Eye height above floor: standing person vs seated concertgoer.
  static double eyeOffset(Seat seat) =>
      seat.zone == SeatZone.standing ? 1.66 : 1.18;

  /// Seat center on the stadium floor/riser in meters.
  static Vec3 seatFloorPosition(Seat seat) {
    final x = (seat.rect.center.dx - worldCenterX) * metersPerWorldX;
    final z = (seat.rect.center.dy - stageFrontWorldY) * metersPerWorldZ;
    return Vec3(x, floorElevation(seat), z);
  }

  /// Eye-level 3D camera anchor for first-person seat inspection.
  static Vec3 seatEyePosition(Seat seat) {
    final base = seatFloorPosition(seat);
    return Vec3(base.x, base.y + eyeOffset(seat), base.z);
  }

  /// Default camera yaw/pitch angles (radians) looking from seat to stage.
  static ({double yaw, double pitch}) lookAtStage(Seat seat) {
    final eye = seatEyePosition(seat);
    final target = const Vec3(0, 5.2, -4.5);
    final dir = (target - eye).normalized();
    final yaw = math.atan2(dir.x, -dir.z);
    final horiz = math.sqrt(dir.x * dir.x + dir.z * dir.z);
    final pitch = math.atan2(dir.y, horiz);
    return (yaw: yaw, pitch: pitch);
  }
}

/// Evaluated sightline & acoustic quality metrics for a single seat.
class SightlineProfile {
  const SightlineProfile({
    required this.seatId,
    required this.score,
    required this.distanceMeters,
    required this.horizontalAngleDeg,
    required this.verticalAngleDeg,
    required this.elevationMeters,
    required this.tierLabel,
    required this.summary,
    required this.highlights,
  });

  final String seatId;
  final int score;
  final double distanceMeters;
  final double horizontalAngleDeg;
  final double verticalAngleDeg;
  final double elevationMeters;
  final String tierLabel;
  final String summary;
  final List<String> highlights;

  /// Color ramp from high-contrast editorial green (90+) → gold → warm rust.
  Color get heatmapColor {
    final t = ((score - 55) / 45).clamp(0.0, 1.0);
    if (t >= 0.5) {
      return Color.lerp(
        const Color(0xFFD6A832),
        const Color(0xFF2FA86E),
        (t - 0.5) * 2,
      )!;
    }
    return Color.lerp(
      const Color(0xFFC4513A),
      const Color(0xFFD6A832),
      t * 2,
    )!;
  }
}

/// Evaluates deterministic sightline & acoustic quality from real 3D geometry.
class SightlineAnalyzer {
  static SightlineProfile evaluate(Seat seat) {
    final eye = VenueGeometry3D.seatEyePosition(seat);
    final toStage = VenueGeometry3D.stageCenter - eye;
    final distance = toStage.length;
    final horizDist = math.sqrt(toStage.x * toStage.x + toStage.z * toStage.z);
    final horizontalAngleDeg =
        math.atan2(toStage.x.abs(), toStage.z.abs()) * 180 / math.pi;
    final verticalAngleDeg =
        math.atan2(toStage.y, horizDist) * 180 / math.pi;

    // Optimal concert distance sweet spot ~ 19-24m (VIP center rows).
    final distPenalty = (distance - 20.5).abs() * 0.92;
    // Off-axis viewing angle penalty.
    final anglePenalty = horizontalAngleDeg * 0.62;
    // Neck strain penalty for looking sharply up (front Standing) or down.
    final neckPenalty = math.max(0.0, verticalAngleDeg.abs() - 6.0) * 0.65;
    // Elevated seating gets unobstructed sightlines over the floor crowd.
    final zoneBonus = switch (seat.zone) {
      SeatZone.vip => 9.0,
      SeatZone.standing => 2.5,
      SeatZone.standard => 3.5,
    };

    final rawScore =
        (95.0 + zoneBonus - distPenalty - anglePenalty - neckPenalty)
            .clamp(56.0, 99.0);
    final score = rawScore.round();

    final tierLabel = switch (score) {
      >= 90 => 'Tầm nhìn vàng',
      >= 80 => 'Rất thoáng',
      >= 70 => 'Cân bằng tốt',
      _ => 'Góc nhìn rộng',
    };

    final highlights = <String>[
      if (horizontalAngleDeg < 11)
        'Chính diện sân khấu'
      else if (horizontalAngleDeg < 23)
        'Góc chéo nhẹ ${horizontalAngleDeg.round()}°'
      else
        'Góc cánh rộng ${horizontalAngleDeg.round()}°',
      switch (seat.zone) {
        SeatZone.standing => 'Sát sân khấu · không khí bùng nổ',
        SeatZone.vip => 'Khán đài nâng · âm thanh chuẩn FOH',
        SeatZone.standard => 'Toàn cảnh ánh sáng & sân vận động',
      },
      if (seat.col == 5 || seat.col == 6 || seat.col == 10 || seat.col == 11)
        'Sát lối đi trung tâm',
    ];

    final summary = switch (seat.zone) {
      SeatZone.standing =>
        'Cách sân khấu ${distance.toStringAsFixed(1)} m, đứng thẳng sàn nhìn lên giàn đèn.',
      SeatZone.vip =>
        'Cách ${distance.toStringAsFixed(1)} m, cao độ +${eye.y.toStringAsFixed(1)} m — nhìn trọn sân khấu không khuất.',
      SeatZone.standard =>
        'Cách ${distance.toStringAsFixed(1)} m, khán đài cao +${eye.y.toStringAsFixed(1)} m — bao quát toàn bộ biển đèn.',
    };

    return SightlineProfile(
      seatId: seat.id,
      score: score,
      distanceMeters: distance,
      horizontalAngleDeg: horizontalAngleDeg,
      verticalAngleDeg: verticalAngleDeg,
      elevationMeters: eye.y,
      tierLabel: tierLabel,
      summary: summary,
      highlights: highlights,
    );
  }
}

enum SeatRecommendationMode {
  bestView('Tầm nhìn đẹp nhất'),
  bestValue('Đáng tiền nhất'),
  closestStage('Gần sân khấu nhất');

  const SeatRecommendationMode(this.label);
  final String label;
}

class SeatGroupRecommendation {
  const SeatGroupRecommendation({
    required this.seats,
    required this.averageScore,
    required this.totalPrice,
    required this.reason,
  });

  final List<Seat> seats;
  final int averageScore;
  final int totalPrice;
  final String reason;
}

/// Finds optimal contiguous groups of available seats without crossing aisles.
class SmartSeatFinder {
  static SeatGroupRecommendation? findBestGroup({
    required List<Seat> allSeats,
    required bool Function(Seat) isAvailable,
    required SightlineProfile Function(Seat) profileOf,
    required int count,
    SeatZone? preferredZone,
    SeatRecommendationMode mode = SeatRecommendationMode.bestView,
  }) {
    if (count < 1 || count > 6) return null;

    // Group by (zone, row) preserving column order.
    final rows = <(SeatZone, String), List<Seat>>{};
    for (final seat in allSeats) {
      if (preferredZone != null && seat.zone != preferredZone) continue;
      rows.putIfAbsent((seat.zone, seat.row), () => []).add(seat);
    }

    List<Seat>? bestBlock;
    double bestMetric = -double.infinity;

    for (final entry in rows.entries) {
      final zone = entry.key.$1;
      final aisleSplitCol = zone == SeatZone.standard ? 10 : 5;
      final rowSeats = entry.value..sort((a, b) => a.col.compareTo(b.col));

      for (var i = 0; i <= rowSeats.length - count; i++) {
        final window = rowSeats.sublist(i, i + count);
        var valid = true;
        for (var j = 0; j < window.length; j++) {
          if (!isAvailable(window[j])) {
            valid = false;
            break;
          }
          if (j > 0) {
            final prev = window[j - 1];
            final curr = window[j];
            // Must be consecutive columns and not straddle the center aisle.
            if (curr.col != prev.col + 1 ||
                (prev.col == aisleSplitCol && curr.col == aisleSplitCol + 1)) {
              valid = false;
              break;
            }
          }
        }
        if (!valid) continue;

        final profiles = window.map(profileOf).toList(growable: false);
        final avgScore =
            profiles.fold<double>(0, (s, p) => s + p.score) / count;
        final avgDist =
            profiles.fold<double>(0, (s, p) => s + p.distanceMeters) / count;
        final priceMillions = window.first.price / 1000000.0;

        final metric = switch (mode) {
          SeatRecommendationMode.bestView => avgScore,
          SeatRecommendationMode.bestValue => avgScore / (0.65 + priceMillions),
          SeatRecommendationMode.closestStage => 120.0 - avgDist * 2.2 + avgScore * 0.2,
        };

        if (metric > bestMetric) {
          bestMetric = metric;
          bestBlock = window;
        }
      }
    }

    if (bestBlock == null) return null;
    final avgScore = (bestBlock
                .map((s) => profileOf(s).score)
                .fold<int>(0, (a, b) => a + b) /
            bestBlock.length)
        .round();
    final total = bestBlock.fold<int>(0, (s, seat) => s + seat.price);
    final zoneLabel = bestBlock.first.zone.label;
    final range = bestBlock.length == 1
        ? bestBlock.first.id
        : '${bestBlock.first.id} → ${bestBlock.last.id}';

    return SeatGroupRecommendation(
      seats: List.unmodifiable(bestBlock),
      averageScore: avgScore,
      totalPrice: total,
      reason: '$zoneLabel · $range · điểm tầm nhìn $avgScore/100',
    );
  }
}
