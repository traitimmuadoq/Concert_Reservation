// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:encore_seat_map/data/booking_store.dart';
import 'package:encore_seat_map/main.dart' as app;
import 'package:encore_seat_map/ui/qr_canvas.dart';
import 'package:encore_seat_map/ui/venue_painter.dart';

/// Full human-like end-to-end walkthrough of every upgraded 2D, Smart Finder,
/// 3D Seat View / Orbit / Compare, and Theatrical Ticket Booking flow.
/// Prints QA_SNAP:<name> cues so the host captures real Android screenshots.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'full immersive 2D, 3D seat view, orbit, compare and QR ticket E2E',
      (tester) async {
    Future<void> snap(String name) async {
      await tester.pump(const Duration(milliseconds: 220));
      debugPrint('QA_SNAP:$name');
      await Future<void>.delayed(const Duration(milliseconds: 1100));
    }

    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    addTearDown(() => SystemChrome.setPreferredOrientations([]));

    final store = DeviceBookingStore(namespace: 'encore.qa.immersive');
    addTearDown(() => store.write(const BookingSnapshot()));
    await store.write(const BookingSnapshot());

    await tester.pumpWidget(app.EncoreApp(store: store));
    await tester.pumpAndSettle();

    final map = (tester
            .widget<CustomPaint>(find.byKey(const Key('venue-canvas')))
            .painter as VenuePainter)
        .controller;

    // 1. Initial screen + expanded complete legend (zones + statuses).
    await tester.tap(find.byKey(const Key('legend-toggle')));
    await tester.pumpAndSettle();
    await snap('01_initial_legend');

    // 2. Toggle sightline heatmap on 2D map.
    await tester.tap(find.byKey(const Key('toggle-heatmap')));
    await tester.pumpAndSettle();
    await snap('02_heatmap');
    await tester.tap(find.byKey(const Key('legend-toggle')));
    await tester.pumpAndSettle();

    // 3. Open Smart Group Seat Finder -> choose 3 contiguous seats -> apply!
    await tester.tap(find.byKey(const Key('open-smart-finder')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('group-count-3')));
    await tester.pumpAndSettle();
    await snap('03_smart_finder');

    await tester.ensureVisible(find.byKey(const Key('apply-smart-group')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apply-smart-group')));
    await tester.pumpAndSettle();
    expect(map.selectedIds, hasLength(3));
    expect(find.byKey(const Key('hold-countdown')), findsOneWidget);
    // Minimap and 3D canvas pill should both be visible after zoom focus!
    await snap('04_zoomed_minimap_selected');

    // Turn heatmap off to see vibrant zone + lime selection clearly.
    await tester.tap(find.byKey(const Key('toggle-heatmap')));
    await tester.pumpAndSettle();

    // 4. Enter 3D Seat View from the floating canvas 3D pill!
    await tester.tap(find.byKey(const Key('open-3d-canvas')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byKey(const Key('seat-view-3d-screen')), findsOneWidget);
    await snap('05_3d_vip_showtime');

    // Drag to look slightly right so companion selected seats come into view.
    final arenaGestures = find.byKey(const Key('arena-3d-gestures'));
    await tester.drag(arenaGestures, const Offset(-90, 20));
    await tester.pump(const Duration(milliseconds: 350));

    // Switch atmosphere to Encore Climax (lightsticks + beams + sparks!).
    final encorePill = find.byKey(const ValueKey('atmo-encore'));
    await tester.ensureVisible(encorePill);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(encorePill);
    await tester.pump(const Duration(milliseconds: 350));
    await snap('06_3d_vip_encore');

    // Switch to House Lights (architectural view) & reset camera toward stage.
    final housePill = find.byKey(const ValueKey('atmo-houseLights'));
    await tester.ensureVisible(housePill);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(housePill);
    await tester.tap(find.byKey(const Key('reset-3d-camera')));
    await tester.pump(const Duration(milliseconds: 650));
    await snap('07_3d_house_lights');

    // Switch back to Showtime & enter 3D Arena Orbit!
    final showPill = find.byKey(const ValueKey('atmo-showtime'));
    await tester.ensureVisible(showPill);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(showPill);
    final orbitPill = find.byKey(const ValueKey('mode-orbit'));
    await tester.ensureVisible(orbitPill);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(orbitPill);
    await tester.pump(const Duration(milliseconds: 700));
    await snap('08_3d_arena_orbit');

    // Launch Guided Drone Flythrough Tour!
    final tourPill = find.byKey(const ValueKey('mode-tour'));
    await tester.ensureVisible(tourPill);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(tourPill);
    await tester.pump(const Duration(milliseconds: 750));
    await snap('08b_3d_drone_tour');

    // Compare 2 Selected Seats side-by-side in 3D!
    final comparePill = find.byKey(const Key('compare-seats-3d'));
    await tester.ensureVisible(comparePill);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(comparePill);
    await tester.pump(const Duration(milliseconds: 450));
    await snap('09_3d_compare_seats');

    // Exit Compare via 1-tap Zone Teleport straight to Standard upper bowl!
    await tester.tap(find.byKey(const ValueKey('zone-3d-standard')));
    await tester.pump(const Duration(milliseconds: 700));
    await snap('09b_3d_standard_upper');

    // Exit 3D back to 2D map.
    await tester.tap(find.byKey(const Key('close-3d-view')));
    await tester.pumpAndSettle();

    // 5. Inspect Standing floor in 3D via Search!
    await tester.tap(find.byKey(const Key('open-search')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('seat-search-input')),
      'ST-A05',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Xem góc nhìn 3D').first);
    await tester.pump(const Duration(milliseconds: 600));
    await snap('10_3d_standing_floor');
    await tester.tap(find.byKey(const Key('close-3d-view')));
    await tester.pumpAndSettle();

    // 6. Expand Bottom Sheet, test Undo removal, then review & print ticket!
    await tester.tap(find.byKey(const Key('sheet-summary')));
    await tester.pumpAndSettle();
    await snap('11_expanded_sheet');

    final firstId = map.selectedSeats.first.id;
    await tester.tap(find.byKey(ValueKey('remove-$firstId')));
    await tester.pumpAndSettle();
    expect(map.selectedIds, hasLength(2));
    // Tap Undo on floating SnackBar!
    await tester.tap(find.text('Hoàn tác'));
    await tester.pumpAndSettle();
    expect(map.selectedIds, hasLength(3));

    // Landscape check with 3 selected seats!
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('side-panel')), findsOneWidget);
    await snap('12_landscape_panel');

    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    await tester.pumpAndSettle();

    // 7. Review booking & confirm with theatrical print reveal + QR code!
    final sheetScrollable = find.descendant(
      of: find.byKey(const Key('bottom-sheet')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('review-booking')),
      140,
      scrollable: sheetScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('review-booking')));
    await tester.pumpAndSettle();
    await snap('13_review_booking');

    await tester.ensureVisible(find.byKey(const Key('confirm-booking')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-booking')));
    // Capture mid-print & finished QR ticket!
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('OUT-001')), findsOneWidget);
    expect(find.byType(TicketQrCode), findsOneWidget);
    await snap('14_ticket_wallet_qr');

    // Verify zero overscroll text stretching on wallet pull.
    final list = find.byType(ListView);
    final codeFinder = find.text('OUT-001');
    final boundsBefore = tester.getRect(codeFinder);
    final pull = await tester.startGesture(tester.getCenter(list));
    await pull.moveBy(const Offset(0, 160));
    await tester.pump(const Duration(milliseconds: 160));
    expect(tester.getRect(codeFinder), boundsBefore);
    await pull.up();
    await tester.pumpAndSettle();

    // Cancel demo ticket cleanly and verify seats return to available.
    await tester.tap(find.byKey(const ValueKey('cancel-OUT-001')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Hủy vé mẫu'));
    await tester.pumpAndSettle();
    expect(map.tickets, isEmpty);
    expect(tester.takeException(), isNull);
    debugPrint('QA_SNAP_DONE');
  }, timeout: const Timeout(Duration(minutes: 4)));
}
