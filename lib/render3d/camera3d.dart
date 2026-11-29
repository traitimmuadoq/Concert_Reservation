import 'dart:math' as math;
import 'dart:ui';

import '../data/seat.dart';
import '../data/sightline.dart';

/// Projected 3D point in screen space with camera-space depth and pixel scale.
class ProjectedPoint {
  const ProjectedPoint({
    required this.offset,
    required this.depth,
    required this.scale,
  });

  final Offset offset;
  final double depth;
  final double scale;
}

/// Projected 3D polygon after near-plane clipping.
class ProjectedPolygon {
  const ProjectedPolygon({
    required this.points,
    required this.depth,
  });

  final List<Offset> points;
  final double depth;
}

/// Perspective 3D camera with exact near-plane clipping, raycast seat picking,
/// orbital mode, arced fly-to interpolation, and a guided drone tour path.
class Camera3D {
  Camera3D({
    required this.position,
    required this.yaw,
    required this.pitch,
    this.fovDeg = 64.0,
    this.nearPlane = 0.4,
  }) {
    final cosP = math.cos(pitch);
    final sinP = math.sin(pitch);
    final sinY = math.sin(yaw);
    final cosY = math.cos(yaw);
    forward = Vec3(sinY * cosP, sinP, -cosY * cosP).normalized();
    right = Vec3(cosY, 0, sinY).normalized();
    up = right.cross(forward).normalized();
  }

  /// Creates an orbital camera revolving around [target].
  factory Camera3D.orbit({
    required Vec3 target,
    required double distance,
    required double azimuth,
    required double elevation,
    double fovDeg = 52.0,
  }) {
    final cosE = math.cos(elevation);
    final sinE = math.sin(elevation);
    final sinA = math.sin(azimuth);
    final cosA = math.cos(azimuth);
    final offset = Vec3(
      distance * cosE * sinA,
      distance * sinE,
      distance * cosE * cosA,
    );
    final pos = target + offset;
    return Camera3D.lookAt(position: pos, target: target, fovDeg: fovDeg);
  }

  /// Creates a camera positioned at [position] looking squarely at [target].
  factory Camera3D.lookAt({
    required Vec3 position,
    required Vec3 target,
    double fovDeg = 62.0,
  }) {
    final dir = (target - position).normalized();
    final yaw = math.atan2(dir.x, -dir.z);
    final horiz = math.sqrt(dir.x * dir.x + dir.z * dir.z);
    final pitch = math.atan2(dir.y, horiz);
    return Camera3D(
      position: position,
      yaw: yaw,
      pitch: pitch,
      fovDeg: fovDeg,
    );
  }

  /// Smooth closed-loop drone flythrough around the concert arena (t in [0..1)).
  factory Camera3D.tourAt(double t, {required Seat anchorSeat}) {
    final phase = (t % 1.0 + 1.0) % 1.0;
    final seatPos = VenueGeometry3D.seatEyePosition(anchorSeat);

    final waypoints = <(Vec3 pos, Vec3 target, double fov)>[
      // 0: Low dramatic sweep above Standing looking up at the towering stage.
      (const Vec3(-12.5, 4.2, 13.5), const Vec3(0, 5.8, -5.0), 66.0),
      // 1: Rising diagonal past right IMAG & VIP tiers.
      (const Vec3(17.5, 9.8, 22.0), const Vec3(0, 4.2, 2.0), 58.0),
      // 2: High grand panoramic crest overlooking the entire illuminated bowl.
      (const Vec3(4.0, 21.5, 49.0), const Vec3(0, 3.8, 12.0), 54.0),
      // 3: Swooping left side gallery arc.
      (const Vec3(-21.5, 11.5, 29.0), const Vec3(0, 4.6, 5.0), 58.0),
      // 4: Gliding right behind the user's inspected seat toward the stage.
      (
        Vec3(seatPos.x * 0.9, seatPos.y + 2.4, seatPos.z + 5.5),
        const Vec3(0, 5.0, -4.5),
        62.0,
      ),
    ];

    final n = waypoints.length;
    final scaled = phase * n;
    final idx = scaled.floor() % n;
    final localT = scaled - scaled.floor();

    Vec3 catmullRom(Vec3 p0, Vec3 p1, Vec3 p2, Vec3 p3, double u) {
      final u2 = u * u;
      final u3 = u2 * u;
      double eval(double a, double b, double c, double d) =>
          0.5 *
          ((2 * b) +
              (-a + c) * u +
              (2 * a - 5 * b + 4 * c - d) * u2 +
              (-a + 3 * b - 3 * c + d) * u3);
      return Vec3(
        eval(p0.x, p1.x, p2.x, p3.x),
        eval(p0.y, p1.y, p2.y, p3.y),
        eval(p0.z, p1.z, p2.z, p3.z),
      );
    }

    final w0 = waypoints[(idx - 1 + n) % n];
    final w1 = waypoints[idx];
    final w2 = waypoints[(idx + 1) % n];
    final w3 = waypoints[(idx + 2) % n];

    final pos = catmullRom(w0.$1, w1.$1, w2.$1, w3.$1, localT);
    final tgt = catmullRom(w0.$2, w1.$2, w2.$2, w3.$2, localT);
    final fov = w1.$3 + (w2.$3 - w1.$3) * localT;
    return Camera3D.lookAt(
      position: Vec3(pos.x, math.max(1.8, pos.y), pos.z),
      target: tgt,
      fovDeg: fov,
    );
  }

  final Vec3 position;

  /// Radians: 0 looks toward -Z (stage), positive turns right (+X).
  final double yaw;

  /// Radians: positive tilts up (+Y), negative tilts down (-Y).
  final double pitch;
  final double fovDeg;
  final double nearPlane;

  late final Vec3 forward;
  late final Vec3 right;
  late final Vec3 up;

  double focalLength(Size size) {
    final rad = fovDeg.clamp(30.0, 95.0) * math.pi / 180.0;
    // Anchor focal length to the shorter axis so portrait phones frame the
    // full stage rig, side IMAG screens, and surrounding crowd naturally.
    final ref =
        size.width < size.height ? size.width * 0.56 : size.height * 0.54;
    return ref / math.tan(rad * 0.5);
  }

  /// Transforms a world point to camera space where Z > 0 is in front.
  Vec3 worldToCamera(Vec3 world) {
    final rel = world - position;
    return Vec3(
      rel.dot(right),
      rel.dot(up),
      rel.dot(forward),
    );
  }

  /// Projects a single world point if it lies in front of [nearPlane].
  ProjectedPoint? projectPoint(Vec3 world, Size size) {
    final cam = worldToCamera(world);
    if (cam.z < nearPlane) return null;
    final focal = focalLength(size);
    final invZ = focal / cam.z;
    return ProjectedPoint(
      offset: Offset(
        size.width * 0.5 + cam.x * invZ,
        size.height * 0.5 - cam.y * invZ,
      ),
      depth: cam.z,
      scale: invZ,
    );
  }

  /// Sutherland–Hodgman near-plane clip followed by perspective projection.
  ProjectedPolygon? projectPolygon(List<Vec3> worldPoints, Size size) {
    if (worldPoints.length < 3) return null;
    final camPts = <Vec3>[
      for (final p in worldPoints) worldToCamera(p),
    ];

    final clipped = <Vec3>[];
    for (var i = 0; i < camPts.length; i++) {
      final a = camPts[i];
      final b = camPts[(i + 1) % camPts.length];
      final aIn = a.z >= nearPlane;
      final bIn = b.z >= nearPlane;
      if (aIn && bIn) {
        clipped.add(b);
      } else if (aIn && !bIn) {
        final t = (nearPlane - a.z) / (b.z - a.z);
        clipped.add(Vec3(
          a.x + (b.x - a.x) * t,
          a.y + (b.y - a.y) * t,
          nearPlane,
        ));
      } else if (!aIn && bIn) {
        final t = (nearPlane - a.z) / (b.z - a.z);
        clipped.add(Vec3(
          a.x + (b.x - a.x) * t,
          a.y + (b.y - a.y) * t,
          nearPlane,
        ));
        clipped.add(b);
      }
    }

    if (clipped.length < 3) return null;

    final focal = focalLength(size);
    final halfW = size.width * 0.5;
    final halfH = size.height * 0.5;
    final screenPts = <Offset>[];
    var depthSum = 0.0;
    for (final p in clipped) {
      final invZ = focal / p.z;
      screenPts.add(Offset(halfW + p.x * invZ, halfH - p.y * invZ));
      depthSum += p.z;
    }

    return ProjectedPolygon(
      points: screenPts,
      depth: depthSum / clipped.length,
    );
  }

  /// Projects a 3D line segment clipped against [nearPlane].
  ({Offset a, Offset b, double depth})? projectSegment(
    Vec3 worldA,
    Vec3 worldB,
    Size size,
  ) {
    var a = worldToCamera(worldA);
    var b = worldToCamera(worldB);
    if (a.z < nearPlane && b.z < nearPlane) return null;
    if (a.z < nearPlane) {
      final t = (nearPlane - a.z) / (b.z - a.z);
      a = Vec3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, nearPlane);
    } else if (b.z < nearPlane) {
      final t = (nearPlane - b.z) / (a.z - b.z);
      b = Vec3(b.x + (a.x - b.x) * t, b.y + (a.y - b.y) * t, nearPlane);
    }
    final focal = focalLength(size);
    final halfW = size.width * 0.5;
    final halfH = size.height * 0.5;
    return (
      a: Offset(halfW + (a.x / a.z) * focal, halfH - (a.y / a.z) * focal),
      b: Offset(halfW + (b.x / b.z) * focal, halfH - (b.y / b.z) * focal),
      depth: (a.z + b.z) * 0.5,
    );
  }

  /// Raycasts a screen tap directly against all 200 projected 3D seat volumes.
  /// Returns the front-most matching seat (or null if tapping empty stage/sky).
  Seat? pickSeat({
    required Offset tapPoint,
    required Size viewport,
    required List<Seat> seats,
    String? excludeSeatId,
  }) {
    if (viewport.isEmpty) return null;
    Seat? best;
    var bestScore = double.infinity;

    for (final seat in seats) {
      if (seat.id == excludeSeatId) continue;
      final floor = VenueGeometry3D.seatFloorPosition(seat);
      final centerY = seat.zone == SeatZone.standing ? 0.45 : 0.68;
      final proj =
          projectPoint(Vec3(floor.x, floor.y + centerY, floor.z), viewport);
      if (proj == null || proj.depth < 1.2) continue;

      final hitRadius = (0.95 * proj.scale).clamp(13.0, 42.0);
      final dist = (proj.offset - tapPoint).distance;
      if (dist > hitRadius) continue;

      // Favor exact center proximity first, breaking ties toward shallower depth.
      final score = (dist / hitRadius) + proj.depth * 0.004;
      if (score < bestScore) {
        bestScore = score;
        best = seat;
      }
    }
    return best;
  }

  /// Smoothly interpolates between two cameras using shortest angular path.
  /// Optional [arcLift] glides gracefully above intervening tiers during dives.
  static Camera3D lerp(
    Camera3D a,
    Camera3D b,
    double t, {
    double arcLift = 0.0,
  }) {
    double lerpAngle(double from, double to) {
      var diff = (to - from) % (math.pi * 2);
      if (diff > math.pi) diff -= math.pi * 2;
      if (diff < -math.pi) diff += math.pi * 2;
      return from + diff * t;
    }

    final lift = arcLift * math.sin(t * math.pi);
    return Camera3D(
      position: Vec3(
        a.position.x + (b.position.x - a.position.x) * t,
        a.position.y + (b.position.y - a.position.y) * t + lift,
        a.position.z + (b.position.z - a.position.z) * t,
      ),
      yaw: lerpAngle(a.yaw, b.yaw),
      pitch: a.pitch + (b.pitch - a.pitch) * t,
      fovDeg: a.fovDeg + (b.fovDeg - a.fovDeg) * t,
    );
  }
}
