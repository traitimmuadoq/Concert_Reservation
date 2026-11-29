// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:encore_seat_map/data/booking_store.dart';
import 'package:encore_seat_map/data/seat.dart';
import 'package:encore_seat_map/data/sightline.dart';
import 'package:encore_seat_map/main.dart' as app;
import 'package:encore_seat_map/render3d/camera3d.dart';
import 'package:encore_seat_map/ui/filter_bar.dart';
import 'package:encore_seat_map/ui/venue_painter.dart';

import 'demo_touches.dart';

/// Human-paced, two-part E2E showcase driving every rubric criterion AND the
/// complete 3D arena experience on real Android with visible touch rings.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('full 4.5-min Encore 2D + 3D + QR Ticket showcase recording',
      (tester) async {
    Future<void> holdMs(int ms) async {
      // Pump periodically during pauses so live 3D animations keep rendering smoothly!
      const step = 32;
      var elapsed = 0;
      while (elapsed < ms) {
        await tester.pump(const Duration(milliseconds: step));
        elapsed += step;
      }
    }

    Future<void> settleAndHold(int ms) async {
      await tester.pumpAndSettle();
      await Future<void>.delayed(Duration(milliseconds: ms));
      await tester.pumpAndSettle();
    }

    Future<void> smoothDrag(
      Offset start,
      Offset totalDelta, {
      int steps = 26,
      int stepMs = 28,
    }) async {
      final g = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 120));
      for (var i = 0; i < steps; i++) {
        await g.moveBy(totalDelta / steps.toDouble());
        await tester.pump(Duration(milliseconds: stepMs));
      }
      await g.up();
      await tester.pump(const Duration(milliseconds: 120));
    }

    Future<void> tapClean(Finder finder,
        {int afterMs = 1500, bool live3D = false}) async {
      if (finder.hitTestable().evaluate().isEmpty) {
        await tester.ensureVisible(finder);
        await tester.pump(const Duration(milliseconds: 150));
      }
      expect(finder.hitTestable(), findsOneWidget);
      await tester.tap(finder);
      if (live3D) {
        await holdMs(afterMs);
      } else {
        await settleAndHold(afterMs);
      }
    }

    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    addTearDown(() => SystemChrome.setPreferredOrientations([]));

    final store = DeviceBookingStore(namespace: 'encore.showcase.video');
    addTearDown(() => store.write(const BookingSnapshot()));
    await store.write(const BookingSnapshot());

    Widget buildApp() => DemoTouches(child: app.EncoreApp(store: store));

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    final map = (tester
            .widget<CustomPaint>(find.byKey(const Key('venue-canvas')))
            .painter as VenuePainter)
        .controller;
    final gestureArea = find.byKey(const Key('map-gestures'));
    Offset global(Offset local) => tester.getTopLeft(gestureArea) + local;

    Future<void> seatTap(Seat seat,
        {bool nearEdge = false, int afterMs = 1600}) async {
      final pt =
          nearEdge ? seat.rect.centerRight.translate(1.5, 0) : seat.rect.center;
      final local = map.worldToScreen(pt);
      expect(map.hitTest(local)?.id, seat.id);
      await tester.tapAt(global(local));
      await settleAndHold(afterMs);
    }

    // ==================== PART 1: 2D CORE, RUBRIC, ROTATION & SMART FEATURES ====================
    debugPrint('SHOWCASE_PART1_READY');
    await settleAndHold(2800);

    // 1. Complete Legend (4 states + 3 zones with live availability)
    debugPrint('SHOWCASE_CUE:LEGEND');
    await tapClean(find.byKey(const Key('legend-toggle')), afterMs: 3600);
    await tapClean(find.byKey(const Key('legend-toggle')), afterMs: 900);

    // 2. Two-finger Pinch-to-Zoom around focal point
    debugPrint('SHOWCASE_CUE:PINCH');
    final center = global(map.viewport.center(Offset.zero));
    final f1 = await tester.createGesture(pointer: 1);
    final f2 = await tester.createGesture(pointer: 2);
    await f1.down(center - const Offset(30, 0));
    await f2.down(center + const Offset(30, 0));
    await tester.pump(const Duration(milliseconds: 350));
    for (var s = 1; s <= 18; s++) {
      await f1.moveTo(center - Offset(30 + s * 4.5, 0));
      await f2.moveTo(center + Offset(30 + s * 4.5, 0));
      await tester.pump(const Duration(milliseconds: 55));
    }
    await f1.up();
    await f2.up();
    await settleAndHold(2200);

    // 3. Smooth bounded Pan + Minimap visible
    debugPrint('SHOWCASE_CUE:PAN');
    await smoothDrag(center.translate(40, 30), const Offset(-70, -80),
        steps: 22, stepMs: 42);
    await settleAndHold(1200);
    await smoothDrag(center.translate(-20, -20), const Offset(55, 45),
        steps: 18, stepMs: 42);
    await settleAndHold(1800);

    // 4. Precision Hit-Testing after Pan & Zoom (near-edge + select/deselect + booked/locked)
    debugPrint('SHOWCASE_CUE:HIT');
    final visibleAvail = map.seats
        .where((s) =>
            s.status == SeatStatus.available &&
            map.visibleWorld.deflate(85).contains(s.rect.center))
        .toList()
      ..sort((a, b) => (a.rect.center - map.visibleWorld.center)
          .distance
          .compareTo((b.rect.center - map.visibleWorld.center).distance));
    expect(visibleAvail.length, greaterThanOrEqualTo(3));

    await seatTap(visibleAvail[0], nearEdge: true, afterMs: 2000);
    await seatTap(visibleAvail[1], afterMs: 1400);
    await seatTap(visibleAvail[2], afterMs: 1400);
    // Deselect 3rd seat -> restores original available state
    await seatTap(visibleAvail[2], afterMs: 1600);
    // Tap booked & locked seats -> shake + SnackBar feedback
    for (final st in [SeatStatus.booked, SeatStatus.locked]) {
      final s = map.seats.firstWhere((seat) =>
          seat.status == st &&
          map.visibleWorld.deflate(55).contains(seat.rect.center));
      await seatTap(s, afterMs: 2100);
    }
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();

    // 5. Filter + Expandable Bottom Sheet + Two-way sync + Inline Undo + Empty Filter
    debugPrint('SHOWCASE_CUE:FILTER_SHEET');
    final pickedZone = visibleAvail.first.zone;
    final otherZone = SeatZone.values.firstWhere((z) => z != pickedZone);
    await tapClean(find.widgetWithText(FilterChip, otherZone.label),
        afterMs: 2200);

    // Drag Bottom Sheet open
    final summary = find.byKey(const Key('sheet-summary'));
    await smoothDrag(tester.getCenter(summary), const Offset(0, -190),
        steps: 18, stepMs: 32);
    await settleAndHold(2200);

    // Tap item to focus selected seat even outside current filter (double sonar ring!)
    final firstId = visibleAvail.first.id;
    await tapClean(find.byKey(ValueKey('selected-$firstId')), afterMs: 2400);

    // Re-open sheet, remove item, then show Inline Undo & restore!
    await tapClean(summary, afterMs: 1400);
    await tapClean(find.byKey(ValueKey('remove-$firstId')), afterMs: 1800);
    await tapClean(find.byKey(const Key('undo-remove-seat')), afterMs: 1600);
    // Remove the top remaining item so 1 seat stays selected, then collapse
    final topId = map.selectedSeats.first.id;
    await tapClean(find.byKey(ValueKey('remove-$topId')), afterMs: 1400);
    await tapClean(summary, afterMs: 1200);

    // Filter modal -> empty results ("Đang chọn" + otherZone = 0) -> clear filters
    await tapClean(find.byKey(const Key('open-filters')), afterMs: 1300);
    await tapClean(find.widgetWithText(FilterChip, 'Đang chọn'), afterMs: 1200);
    await tapClean(find.text('Xem 0 vị trí'), afterMs: 2400);
    await tapClean(find.text('Xóa bộ lọc'), afterMs: 1600);

    // 6. Animated Reset View keeping filters & selection
    debugPrint('SHOWCASE_CUE:RESET');
    await tapClean(find.widgetWithText(FilterChip, otherZone.label),
        afterMs: 1200);
    await tapClean(find.byTooltip('Phóng to'), afterMs: 1200);
    await tapClean(find.byKey(const Key('reset-view')), afterMs: 2600);

    // 7. Portrait -> Landscape -> Portrait keeping selection, filter, zoom
    debugPrint('SHOWCASE_CUE:ROTATE');
    await tapClean(find.byTooltip('Phóng to'), afterMs: 1000);
    await SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft]);
    await settleAndHold(1200);
    debugPrint('SHOWCASE_CUE:LANDSCAPE');
    await settleAndHold(4800);
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    await settleAndHold(2400);

    // Reset & clear filter cleanly before Smart Features
    await tapClean(find.byKey(const Key('reset-view')), afterMs: 900);
    await tester.scrollUntilVisible(
      find.text('Xóa lọc'),
      120,
      scrollable: find.descendant(
        of: find.byType(FilterBar),
        matching: find.byType(Scrollable),
      ),
    );
    await tapClean(find.text('Xóa lọc'), afterMs: 900);

    // 8. Sightline Heatmap + Smart Contiguous Group Finder (3 best seats)
    debugPrint('SHOWCASE_CUE:HEATMAP');
    await tapClean(find.byKey(const Key('toggle-heatmap')), afterMs: 3600);

    debugPrint('SHOWCASE_CUE:SMART_FINDER');
    await tapClean(find.byKey(const Key('open-smart-finder')), afterMs: 1800);
    await tapClean(find.byKey(const ValueKey('group-count-3')), afterMs: 2800);
    await tapClean(find.byKey(const Key('apply-smart-group')), afterMs: 2800);
    // Turn heatmap off so crisp zone + lime highlights shine
    await tapClean(find.byKey(const Key('toggle-heatmap')), afterMs: 1400);

    // End Part 1 cleanly right before entering the 3D Hero Showcase!
    debugPrint('SHOWCASE_PART1_END');
    await Future<void>.delayed(const Duration(milliseconds: 1600));

    // ==================== PART 2: 3D ARENA DEEP DIVE & THEATRICAL QR TICKET ====================
    debugPrint('SHOWCASE_PART2_READY');
    await holdMs(700);

    // 9. Enter 3D VIP First-Person POV + Smooth Look-Around + Live FOV Radar
    debugPrint('SHOWCASE_CUE:3D_POV');
    await tapClean(find.byKey(const Key('open-3d-canvas')),
        afterMs: 2400, live3D: true);

    final arenaGestures = find.byKey(const Key('arena-3d-gestures'));
    final arenaCenter = tester.getCenter(arenaGestures);
    // Slow cinematic look left (toward left IMAG screen & side walls)
    await smoothDrag(arenaCenter, const Offset(115, 25), steps: 32, stepMs: 32);
    await holdMs(1400);
    // Sweep across right (passing catwalk, band, right IMAG with ● LIVE dot!)
    await smoothDrag(arenaCenter, const Offset(-235, -15),
        steps: 42, stepMs: 32);
    await holdMs(1800);
    // Smoothly center back on stage
    await tapClean(find.byKey(const Key('reset-3d-camera')),
        afterMs: 1800, live3D: true);

    // 10. Three Live Concert Atmospheres: House Lights -> Showtime -> Encore Climax!
    debugPrint('SHOWCASE_CUE:3D_ATMO');
    final housePill = find.byKey(const ValueKey('atmo-houseLights'));
    await tester.ensureVisible(housePill);
    await tapClean(housePill, afterMs: 3600, live3D: true);

    final showPill = find.byKey(const ValueKey('atmo-showtime'));
    await tester.ensureVisible(showPill);
    await tapClean(showPill, afterMs: 2800, live3D: true);

    final encorePill = find.byKey(const ValueKey('atmo-encore'));
    await tester.ensureVisible(encorePill);
    await tapClean(encorePill, afterMs: 4200, live3D: true);
    // Slight pan during Encore to showcase pyrotechnics + lightsticks + confetti!
    await smoothDrag(arenaCenter, const Offset(-70, 12), steps: 24, stepMs: 32);
    await holdMs(2600);
    await tapClean(find.byKey(const Key('reset-3d-camera')),
        afterMs: 1200, live3D: true);

    // 11. 1-Tap Zone Teleport (Standing -> Standard) + 4-Way Seat Walking
    debugPrint('SHOWCASE_CUE:3D_ZONES');
    await tapClean(find.byKey(const ValueKey('zone-3d-standing')),
        afterMs: 3800, live3D: true);
    // Look up slightly from front Standing floor at the towering stage & vocalist!
    await smoothDrag(arenaCenter, const Offset(0, 55), steps: 20, stepMs: 32);
    await holdMs(2400);

    // Teleport high up to Standard upper bowl (breathtaking view over glowing VIP seats!)
    await tapClean(find.byKey(const ValueKey('zone-3d-standard')),
        afterMs: 4200, live3D: true);
    // Switch back to Showtime for crisp purple/lime architectural contrast
    await tester.ensureVisible(showPill);
    await tapClean(showPill, afterMs: 2400, live3D: true);

    // Walk seat-by-seat in 4 directions!
    await tapClean(find.byKey(const Key('hop-seat-next')),
        afterMs: 1400, live3D: true);
    await tapClean(find.byKey(const Key('hop-row-forward')),
        afterMs: 1800, live3D: true);

    // 12. 360° 3D Arena Orbit + DIRECT 3D RAYCAST TAP-TO-DIVE!
    debugPrint('SHOWCASE_CUE:3D_ORBIT');
    final orbitPill = find.byKey(const ValueKey('mode-orbit'));
    await tester.ensureVisible(orbitPill);
    await tapClean(orbitPill, afterMs: 2600, live3D: true);

    // Smooth 360° spin around the entire illuminated 3D stadium!
    await smoothDrag(arenaCenter, const Offset(-195, -22),
        steps: 46, stepMs: 32);
    await holdMs(1400);
    await smoothDrag(arenaCenter, const Offset(230, 18), steps: 48, stepMs: 32);
    await holdMs(1600);

    // Reset orbit to hero angle, then TAP DIRECTLY ON A VIP SEAT IN 3D TO DIVE INTO IT!
    await tapClean(find.byKey(const Key('reset-3d-camera')),
        afterMs: 1800, live3D: true);
    final diveSeat = map.seatById('VP-A04')!;
    final screenSize = tester.getSize(arenaGestures);
    final orbitCam = Camera3D.orbit(
      target: const Vec3(0, 3.2, 16.0),
      distance: 54.0,
      azimuth: 0.36,
      elevation: 0.44,
      fovDeg: 52.0,
    );
    final seatFloor = VenueGeometry3D.seatFloorPosition(diveSeat);
    final projSeat = orbitCam.projectPoint(
      Vec3(seatFloor.x, seatFloor.y + 0.68, seatFloor.z),
      screenSize,
    );
    if (projSeat != null) {
      await tester.tapAt(tester.getTopLeft(arenaGestures) + projSeat.offset);
      await holdMs(3200);
    }

    // 13. Guided Cinematic Drone Flythrough Tour!
    debugPrint('SHOWCASE_CUE:3D_TOUR');
    final tourPill = find.byKey(const ValueKey('mode-tour'));
    await tester.ensureVisible(tourPill);
    await tapClean(tourPill, afterMs: 10500, live3D: true);

    // 14. Synchronized 2-Seat Side-by-Side Comparison!
    debugPrint('SHOWCASE_CUE:3D_COMPARE');
    final comparePill = find.byKey(const Key('compare-seats-3d'));
    await tester.ensureVisible(comparePill);
    await tapClean(comparePill, afterMs: 2800, live3D: true);
    // Drag synchronized cameras left & right together!
    await smoothDrag(arenaCenter, const Offset(95, 10), steps: 26, stepMs: 32);
    await holdMs(1500);
    await smoothDrag(arenaCenter, const Offset(-165, -8),
        steps: 32, stepMs: 32);
    await holdMs(2200);

    // Exit 3D cleanly back to 2D map
    await tapClean(find.byKey(const Key('close-3d-view')), afterMs: 1200);

    // 15. Search by Seat Code + Review Booking + Theatrical Print & QR Ticket!
    debugPrint('SHOWCASE_CUE:SEARCH_REVIEW');
    await tapClean(find.byKey(const Key('open-search')), afterMs: 1000);
    await tester.enterText(
      find.byKey(const Key('seat-search-input')),
      'vp-a04',
    );
    await settleAndHold(1800);
    await tapClean(find.byKey(const ValueKey('search-VP-A04')), afterMs: 1800);

    await tapClean(find.byKey(const Key('sheet-summary')), afterMs: 1400);
    final sheetScroll = find.descendant(
      of: find.byKey(const Key('bottom-sheet')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('review-booking')),
      140,
      scrollable: sheetScroll,
    );
    await tapClean(find.byKey(const Key('review-booking')), afterMs: 3000);

    // Confirm -> Watch theatrical ticket printer slide-out + lime foil shimmer + QR!
    debugPrint('SHOWCASE_CUE:TICKET_QR');
    await tester.ensureVisible(find.byKey(const Key('confirm-booking')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-booking')));
    await holdMs(2800);
    await tester.pumpAndSettle();

    // Horizontal swipe on ticket card -> 3D holographic tilt shimmer!
    final ticketCard = find.byKey(const ValueKey('OUT-001'));
    expect(ticketCard, findsOneWidget);
    final cardCenter = tester.getCenter(ticketCard);
    await smoothDrag(cardCenter, const Offset(110, 0), steps: 22, stepMs: 30);
    await holdMs(900);
    await smoothDrag(cardCenter, const Offset(-110, 0), steps: 22, stepMs: 30);
    await holdMs(1400);

    // Vertical overscroll pull -> proves ZERO text stretching!
    await smoothDrag(cardCenter, const Offset(0, 140), steps: 16, stepMs: 28);
    await settleAndHold(1200);

    // Re-launch app to verify persistence on device!
    debugPrint('SHOWCASE_CUE:PERSISTENCE');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();
    await settleAndHold(1600);
    await tapClean(find.byKey(const Key('open-tickets')), afterMs: 3200);
    expect(find.byKey(const ValueKey('OUT-001')), findsOneWidget);

    await SystemChrome.setPreferredOrientations([]);
    expect(tester.takeException(), isNull);
    debugPrint('SHOWCASE_PART2_END');
  }, timeout: const Timeout(Duration(minutes: 8)));
}
