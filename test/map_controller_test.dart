import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:encore_seat_map/data/mock_venue.dart';
import 'package:encore_seat_map/data/seat.dart';
import 'package:encore_seat_map/state/map_controller.dart';

void main() {
  late MapController map;
  setUp(() {
    map = MapController()..configureViewport(const Size(420, 560));
  });
  tearDown(() => map.dispose());

  test(
      '200 unique immutable positions, correct zone sizes and non-overlapping aisles',
      () {
    expect(map.seats, hasLength(200));
    expect(map.seats.map((seat) => seat.id).toSet(), hasLength(200));
    expect(map.seats.where((s) => s.zone == SeatZone.standing), hasLength(40));
    expect(map.seats.where((s) => s.zone == SeatZone.vip), hasLength(60));
    expect(map.seats.where((s) => s.zone == SeatZone.standard), hasLength(100));
    for (var i = 0; i < map.seats.length; i++) {
      final seat = map.seats[i];
      expect(
        (Offset.zero & MockVenue.size).contains(seat.rect.bottomRight),
        isTrue,
      );
      for (final other in map.seats.skip(i + 1)) {
        expect(seat.rect.overlaps(other.rect), isFalse);
      }
    }
    expect(
      map.seats.map((s) => s.status).toSet(),
      containsAll(SeatStatus.values),
    );
  });

  test(
    'screen/world inverse and hit testing every seat at many zoom/pan values',
    () {
      final random = math.Random(42);
      for (var pass = 0; pass < 15; pass++) {
        map.setTransform(
          map.minScale * (1 + random.nextDouble() * 5),
          Offset(-random.nextDouble() * 1200, -random.nextDouble() * 1200),
        );
        for (final seat in map.seats) {
          final screen = map.worldToScreen(seat.rect.center);
          expect(
            (map.screenToWorld(screen) - seat.rect.center).distance,
            lessThan(1e-8),
          );
          expect(map.hitTest(screen)?.id, seat.id);
          expect(
            map
                .hitTest(
                  map.worldToScreen(seat.rect.topLeft - const Offset(2, 2)),
                )
                ?.id,
            seat.id,
          );
        }
      }
      expect(map.hitTest(map.worldToScreen(const Offset(560, 400))), isNull);
    },
  );

  test(
    'pinch keeps world anchor under moving focal point away from clamped edges',
    () {
      final center = map.viewport.center(Offset.zero);
      final anchor = map.screenToWorld(center);
      final movedFocal = center + const Offset(12, 18);
      map.transformAround(
        worldAnchor: anchor,
        focalPoint: movedFocal,
        scale: map.minScale * 3,
      );
      expect((map.screenToWorld(movedFocal) - anchor).distance, lessThan(1e-8));
    },
  );

  test('pan clamps both edges and zoom clamps its range', () {
    map.setTransform(999, const Offset(1e6, 1e6));
    expect(map.scale, map.maxScale);
    expect(map.offset, const Offset(16, 16));
    map.setTransform(map.maxScale, const Offset(-1e6, -1e6));
    expect(
      map.offset.dx,
      closeTo(map.viewport.width - 16 - MockVenue.size.width * map.scale, 1e-8),
    );
    expect(
      map.offset.dy,
      closeTo(
        map.viewport.height - 16 - MockVenue.size.height * map.scale,
        1e-8,
      ),
    );
    map.setTransform(0, Offset.zero);
    expect(map.scale, map.minScale);
    expect(map.offset, map.defaultOffset);
  });

  test('select/remove uses one set and never mutates original states', () {
    final seat = map.seats.firstWhere((s) => s.status == SeatStatus.available);
    final point = map.worldToScreen(seat.rect.center);
    expect(map.tap(point), TapResult.selected);
    expect(map.total, seat.price);
    expect(map.selectedIds, {seat.id});
    expect(map.tap(point), TapResult.removed);
    expect(map.total, 0);
    expect(seat.status, SeatStatus.available);
    map.remove(seat.id);
    expect(map.selectedSeats, isEmpty);
  });

  test('booked and locked seats cannot enter selection', () {
    for (final status in [SeatStatus.booked, SeatStatus.locked]) {
      final seat = map.seats.firstWhere((s) => s.status == status);
      expect(
        map.tap(map.worldToScreen(seat.rect.center)),
        status == SeatStatus.booked ? TapResult.booked : TapResult.locked,
      );
      expect(seat.status, status);
    }
    expect(map.selectedIds, isEmpty);
  });

  test(
    'filter uses OR within groups and AND across groups, preserving selection',
    () {
      final seat = map.seats.firstWhere(
        (s) => s.zone == SeatZone.vip && s.status == SeatStatus.available,
      );
      map.tap(map.worldToScreen(seat.rect.center));
      map.toggleZone(SeatZone.standard);
      map.toggleStatus(StatusFilter.available);
      expect(map.matches(seat), isFalse);
      expect(map.selectedIds, {seat.id});
      expect(
        map.matchingCount,
        map.seats
            .where(
              (s) =>
                  s.zone == SeatZone.standard &&
                  s.status == SeatStatus.available,
            )
            .length,
      );
      map.toggleZone(SeatZone.standing);
      expect(
        map.seats.where(map.matches).every(
              (s) => s.zone != SeatZone.vip && s.status == SeatStatus.available,
            ),
        isTrue,
      );
      map.clearFilters();
      expect(map.matchingCount, 200);
      expect(map.total, seat.price);
    },
  );

  test('selected-only can produce empty results and updates after removal', () {
    map.toggleStatus(StatusFilter.selected);
    expect(map.matchingCount, 0);
    map.clearFilters();
    final seat = map.seats.firstWhere((s) => s.status == SeatStatus.available);
    map.tap(map.worldToScreen(seat.rect.center));
    map.toggleStatus(StatusFilter.selected);
    expect(map.matchingCount, 1);
    map.remove(seat.id);
    expect(map.matchingCount, 0);
  });

  test(
    'focus and reset retain filters, original statuses and all selected items',
    () {
      final seat = map.seats.firstWhere(
        (s) => s.zone == SeatZone.standard && s.status == SeatStatus.available,
      );
      map.tap(map.worldToScreen(seat.rect.center));
      map.toggleZone(SeatZone.vip);
      final target = map.focusTarget(seat.id);
      map.setTransform(target.scale, target.offset);
      // An edge seat cannot be centered without moving the venue past its pan
      // bounds. It must remain visible and land at the clamped destination.
      expect(map.visibleWorld.contains(seat.rect.center), isTrue);
      expect((map.offset - target.offset).distance, lessThan(1e-8));
      expect(map.focusedId, seat.id);
      map.setTransform(map.minScale, map.defaultOffset);
      expect(map.zones, {SeatZone.vip});
      expect(map.selectedIds, {seat.id});
      expect(seat.status, SeatStatus.available);
    },
  );

  test(
    'rotation preserves normalized zoom, center, selection and sheet extent',
    () {
      final seat = map.seats.firstWhere(
        (s) => s.status == SeatStatus.available,
      );
      map.tap(map.worldToScreen(seat.rect.center));
      map.toggleZone(SeatZone.vip);
      map.sheetExtent = .55;
      map.transformAround(
        worldAnchor: const Offset(560, 550),
        focalPoint: map.viewport.center(Offset.zero),
        scale: map.minScale * 3,
      );
      final center = map.screenToWorld(map.viewport.center(Offset.zero));
      map.configureViewport(const Size(680, 300));
      expect(map.relativeZoom, closeTo(3, 1e-8));
      expect(
        (map.screenToWorld(map.viewport.center(Offset.zero)) - center).distance,
        lessThan(1e-8),
      );
      expect(map.selectedIds, {seat.id});
      expect(map.zones, {SeatZone.vip});
      expect(map.sheetExtent, .55);
    },
  );

  test('pan/zoom notifies painter without rebuilding business UI', () {
    var business = 0, paints = 0;
    map.addListener(() => business++);
    map.viewChanges.addListener(() => paints++);
    map.setTransform(map.minScale * 2, const Offset(-100, -200));
    expect(paints, 1);
    expect(business, 0);
    map.toggleZone(SeatZone.vip);
    expect(business, 1);
  });

  test('currency formatting', () {
    expect(money(0), '0 ₫');
    expect(money(1500000), '1.500.000 ₫');
  });
}
