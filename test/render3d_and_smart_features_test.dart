import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:encore_seat_map/data/booking_store.dart';
import 'package:encore_seat_map/data/mock_venue.dart';
import 'package:encore_seat_map/data/seat.dart';
import 'package:encore_seat_map/data/sightline.dart';
import 'package:encore_seat_map/main.dart';
import 'package:encore_seat_map/render3d/camera3d.dart';
import 'package:encore_seat_map/state/map_controller.dart';
import 'package:encore_seat_map/ui/app_theme.dart';
import 'package:encore_seat_map/ui/concert_screen.dart';
import 'package:encore_seat_map/ui/qr_canvas.dart';

class _MemStore implements BookingStore {
  BookingSnapshot snapshot = const BookingSnapshot();
  @override
  Future<BookingSnapshot> read() async =>
      BookingSnapshot.decode(snapshot.encode());
  @override
  Future<void> write(BookingSnapshot next) async => snapshot = next;
}

void main() {
  group('3D Camera & Projection math', () {
    test('projects center stage near screen center when looking straight ahead',
        () {
      final seat = MockVenue.generate().firstWhere((s) => s.id == 'VP-C05');
      final look = VenueGeometry3D.lookAtStage(seat);
      final cam = Camera3D(
        position: VenueGeometry3D.seatEyePosition(seat),
        yaw: look.yaw,
        pitch: look.pitch,
      );
      const viewport = Size(400, 700);
      final projected = cam.projectPoint(const Vec3(0, 5.2, -4.5), viewport);
      expect(projected, isNotNull);
      expect(projected!.offset.dx, closeTo(viewport.width / 2, 2.0));
      expect(projected.offset.dy, closeTo(viewport.height / 2, 2.0));
    });

    test('clips polygons crossing behind near plane cleanly without NaN', () {
      final cam = Camera3D(
        position: const Vec3(0, 2, 10),
        yaw: 0,
        pitch: 0,
      );
      final poly = cam.projectPolygon(
        const [
          Vec3(-5, 0, 14), // behind camera
          Vec3(5, 0, 14), // behind camera
          Vec3(5, 0, -2), // in front
          Vec3(-5, 0, -2), // in front
        ],
        const Size(400, 700),
      );
      expect(poly, isNotNull);
      expect(poly!.points.length, greaterThanOrEqualTo(4));
      for (final p in poly.points) {
        expect(p.dx.isFinite, isTrue);
        expect(p.dy.isFinite, isTrue);
      }
      // Fully behind camera returns null.
      expect(
        cam.projectPolygon(
          const [
            Vec3(-2, 0, 15),
            Vec3(2, 0, 15),
            Vec3(2, 3, 18),
          ],
          const Size(400, 700),
        ),
        isNull,
      );
    });

    test('orbit camera and lerp interpolate smoothly across angle wrap', () {
      final a = Camera3D(
          position: const Vec3(0, 2, 10), yaw: math.pi - 0.1, pitch: 0);
      final b = Camera3D(
          position: const Vec3(0, 2, 10), yaw: -math.pi + 0.1, pitch: 0.2);
      final mid = Camera3D.lerp(a, b, 0.5);
      expect(mid.yaw.abs(), greaterThan(3.0));
      expect(mid.pitch, closeTo(0.1, 1e-6));

      final orb = Camera3D.orbit(
        target: const Vec3(0, 3, 16),
        distance: 50,
        azimuth: 0.4,
        elevation: 0.5,
      );
      final targetProj =
          orb.projectPoint(const Vec3(0, 3, 16), const Size(400, 700));
      expect(targetProj, isNotNull);
      expect(targetProj!.offset.dx, closeTo(200, 1.0));
      expect(targetProj.offset.dy, closeTo(350, 1.0));
    });

    test('3D raycast pickSeat hits projected seats and drone tour stays valid',
        () {
      final seats = MockVenue.generate();
      final vip = seats.firstWhere((s) => s.id == 'VP-C05');
      const viewport = Size(400, 720);
      final orbit = Camera3D.orbit(
        target: const Vec3(0, 3.2, 16.0),
        distance: 52,
        azimuth: 0.35,
        elevation: 0.45,
      );
      final pos = VenueGeometry3D.seatFloorPosition(vip);
      final proj =
          orbit.projectPoint(Vec3(pos.x, pos.y + 0.68, pos.z), viewport);
      expect(proj, isNotNull);
      final picked = orbit.pickSeat(
        tapPoint: proj!.offset,
        viewport: viewport,
        seats: seats,
      );
      expect(picked, isNotNull);
      expect(picked!.id, vip.id);

      // Guided drone tour produces finite non-underground cameras along loop.
      for (var step = 0; step < 12; step++) {
        final cam = Camera3D.tourAt(step / 12.0, anchorSeat: vip);
        expect(cam.position.y, greaterThanOrEqualTo(1.8));
        expect(cam.yaw.isFinite && cam.pitch.isFinite, isTrue);
      }
    });

    test('4-way adjacentRowSeat walks cleanly across rows and zone boundaries',
        () {
      final map = MapController();
      addTearDown(map.dispose);
      final vipFront = map.seatById('VP-A05')!;
      final toStanding = map.adjacentRowSeat(vipFront, -1);
      final toVipRowB = map.adjacentRowSeat(vipFront, 1);
      expect(toStanding?.zone, SeatZone.standing);
      expect(toVipRowB?.id, 'VP-B05');
      expect(
          map.showcaseSeatForZone(SeatZone.standard).zone, SeatZone.standard);
    });
  });

  group('Sightline analyzer & Smart group finder', () {
    test('evaluates all 200 seats with realistic tier elevation ordering', () {
      final seats = MockVenue.generate();
      for (final s in seats) {
        final p = SightlineAnalyzer.evaluate(s);
        expect(p.score, inInclusiveRange(56, 99));
        expect(p.distanceMeters, greaterThan(3.0));
      }
      final standing = seats.firstWhere((s) => s.zone == SeatZone.standing);
      final vip = seats.firstWhere((s) => s.id == 'VP-C05');
      final sideStd = seats.firstWhere((s) => s.id == 'SD-E20');
      expect(
        VenueGeometry3D.floorElevation(standing),
        lessThan(VenueGeometry3D.floorElevation(vip)),
      );
      expect(
        VenueGeometry3D.floorElevation(vip),
        lessThan(VenueGeometry3D.floorElevation(sideStd)),
      );
      expect(
        SightlineAnalyzer.evaluate(vip).score,
        greaterThan(SightlineAnalyzer.evaluate(sideStd).score),
      );
    });

    test(
        'smart group finder returns contiguous same-row seats not crossing aisles',
        () {
      final map = MapController();
      addTearDown(map.dispose);
      for (final count in [1, 2, 3, 4]) {
        for (final mode in SeatRecommendationMode.values) {
          final rec = map.recommendGroup(count: count, mode: mode);
          expect(rec, isNotNull, reason: 'count=$count mode=$mode');
          expect(rec!.seats, hasLength(count));
          final aisleSplit = rec.seats.first.zone == SeatZone.standard ? 10 : 5;
          for (var i = 0; i < rec.seats.length; i++) {
            expect(map.statusOf(rec.seats[i]), SeatStatus.available);
            if (i > 0) {
              expect(rec.seats[i].zone, rec.seats[i - 1].zone);
              expect(rec.seats[i].row, rec.seats[i - 1].row);
              expect(rec.seats[i].col, rec.seats[i - 1].col + 1);
              expect(
                rec.seats[i - 1].col == aisleSplit &&
                    rec.seats[i].col == aisleSplit + 1,
                isFalse,
              );
            }
          }
        }
      }
    });
  });

  group('Hold timer, Undo & Cancel Ticket', () {
    test('5-minute hold expires cleanly and releases draft seats', () {
      var now = DateTime(2026, 11, 29, 17, 0, 0);
      final map = MapController(clock: () => now)
        ..configureViewport(const Size(400, 600));
      addTearDown(map.dispose);
      final seat =
          map.seats.firstWhere((s) => s.status == SeatStatus.available);
      map.toggleSeatById(seat.id);
      expect(map.remainingHold, MapController.holdDuration);
      expect(map.releaseExpiredHold(), isFalse);

      now = now.add(const Duration(minutes: 5, seconds: 1));
      expect(map.remainingHold, Duration.zero);
      expect(map.releaseExpiredHold(), isTrue);
      expect(map.selectedIds, isEmpty);
      expect(map.holdExpiresAt, isNull);
    });

    test('clearSelection, restoreSeats Undo and cancelTicket keep store synced',
        () async {
      final store = _MemStore();
      final map = MapController(store: store);
      addTearDown(map.dispose);
      final avail = map.seats
          .where((s) => s.status == SeatStatus.available)
          .take(2)
          .toList();
      map.toggleSeatById(avail[0].id);
      map.toggleSeatById(avail[1].id);
      final cleared = map.clearSelection();
      expect(cleared, hasLength(2));
      expect(map.selectedIds, isEmpty);

      map.restoreSeats(cleared);
      expect(map.selectedIds, {avail[0].id, avail[1].id});

      final ticket = await map.confirmSelection();
      expect(ticket, isNotNull);
      expect(map.statusOf(avail[0]), SeatStatus.booked);

      final cancelled = await map.cancelTicket(ticket!.code);
      expect(cancelled, isTrue);
      expect(map.tickets, isEmpty);
      expect(map.statusOf(avail[0]), SeatStatus.available);
      expect((await store.read()).tickets, isEmpty);
    });
  });

  group('Interactive 3D, Smart Finder, QR & Accessibility widgets', () {
    testWidgets(
        'opens 3D seat view, switches orbit/atmosphere, hops and syncs seat',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 892);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final map = MapController();
      addTearDown(map.dispose);
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(412, 892),
            disableAnimations: true,
          ),
          child: MaterialApp(
            theme: buildTheme(),
            scrollBehavior: const EncoreScrollBehavior(),
            home: ConcertScreen(controller: map),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Use Smart Finder to pick 2 contiguous seats.
      await tester.tap(find.byKey(const Key('open-smart-finder')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('apply-smart-group')));
      await tester.pumpAndSettle();
      expect(map.selectedIds, hasLength(2));

      // Jump into 3D Seat View via the floating canvas pill.
      await tester.tap(find.byKey(const Key('open-3d-canvas')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('seat-view-3d-screen')), findsOneWidget);
      expect(find.byKey(const Key('arena-3d-canvas')), findsOneWidget);

      // Switch to Orbit mode, Tour mode, Compare 2 Seats, then Encore atmosphere.
      await tester.tap(find.byKey(const ValueKey('mode-orbit')));
      await tester.pumpAndSettle();
      final tourBtn = find.byKey(const ValueKey('mode-tour'));
      await tester.ensureVisible(tourBtn);
      await tester.pumpAndSettle();
      await tester.tap(tourBtn);
      await tester.pumpAndSettle();
      final compareBtn = find.byKey(const Key('compare-seats-3d'));
      await tester.ensureVisible(compareBtn);
      await tester.pumpAndSettle();
      await tester.tap(compareBtn);
      await tester.pumpAndSettle();
      final encoreBtn = find.byKey(const ValueKey('atmo-encore'));
      await tester.ensureVisible(encoreBtn);
      await tester.pumpAndSettle();
      await tester.tap(encoreBtn);
      await tester.pumpAndSettle();

      // Switch back to POV, test 4-way row hop & zone teleport, toggle seat & verify sync.
      final povBtn = find.byKey(const ValueKey('mode-seatPov'));
      await tester.ensureVisible(povBtn);
      await tester.pumpAndSettle();
      await tester.tap(povBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hop-row-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('hop-row-forward')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('toggle-seat-3d')));
      await tester.pumpAndSettle();
      expect(map.selectedIds, hasLength(1));

      // Verify radar compass toggles mode cleanly.
      await tester.tap(find.byKey(const Key('radar-3d-compass')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('zone-3d-standard')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('close-3d-view')));
      await tester.pumpAndSettle();
      expect(find.text('1 vị trí đã chọn'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'heatmap toggle, large font 1.4x and ticket QR + cancel work cleanly',
        (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final store = _MemStore();
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            textScaler: TextScaler.linear(1.35),
            disableAnimations: true,
          ),
          child: EncoreApp(store: store),
        ),
      );
      await tester.pumpAndSettle();

      // Toggle heatmap and expand legend at 1.35x font scale — zero overflow.
      await tester.tap(find.byKey(const Key('toggle-heatmap')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('legend-toggle')));
      await tester.pumpAndSettle();
      expect(find.text('Tầm nhìn vàng (90+)'), findsOneWidget);

      // Pick a seat via smart finder, confirm ticket, verify QR & cancel.
      await tester.tap(find.byKey(const Key('open-smart-finder')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('group-count-1')));
      await tester.pumpAndSettle();
      final applyBtn = find.byKey(const Key('apply-smart-group'));
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('sheet-summary')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('review-booking')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('review-booking')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('confirm-booking')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-booking')));
      await tester.pumpAndSettle();

      expect(find.byType(TicketQrCode), findsOneWidget);
      final cancelBtn = find.byKey(const ValueKey('cancel-OUT-001'));
      await tester.ensureVisible(cancelBtn);
      await tester.pumpAndSettle();
      await tester.tap(cancelBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Hủy vé mẫu'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('OUT-001')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
