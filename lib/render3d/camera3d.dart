import 'dart:math' as math;
import 'dart:ui';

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

/// Perspective 3D camera with exact near-plane clipping and orbital helpers.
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
    final dir = (target - pos).normalized();
    final yaw = math.atan2(dir.x, -dir.z);
    final horiz = math.sqrt(dir.x * dir.x + dir.z * dir.z);
    final pitch = math.atan2(dir.y, horiz);
    return Camera3D(
      position: pos,
      yaw: yaw,
      pitch: pitch,
      fovDeg: fovDeg,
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

  /// Smoothly interpolates between two cameras using shortest angular path.
  static Camera3D lerp(Camera3D a, Camera3D b, double t) {
    double lerpAngle(double from, double to) {
      var diff = (to - from) % (math.pi * 2);
      if (diff > math.pi) diff -= math.pi * 2;
      if (diff < -math.pi) diff += math.pi * 2;
      return from + diff * t;
    }

    return Camera3D(
      position: Vec3(
        a.position.x + (b.position.x - a.position.x) * t,
        a.position.y + (b.position.y - a.position.y) * t,
        a.position.z + (b.position.z - a.position.z) * t,
      ),
      yaw: lerpAngle(a.yaw, b.yaw),
      pitch: a.pitch + (b.pitch - a.pitch) * t,
      fovDeg: a.fovDeg + (b.fovDeg - a.fovDeg) * t,
    );
  }
}
