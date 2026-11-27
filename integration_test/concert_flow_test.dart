// Compatibility with the public Material API on Flutter before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:encore_seat_map/main.dart' as app;
import 'package:encore_seat_map/data/booking_store.dart';
import 'package:encore_seat_map/data/seat.dart';
import 'package:encore_seat_map/ui/venue_painter.dart';
import 'package:encore_seat_map/ui/filter_bar.dart';

import 'demo_touches.dart';

/// Runs on an actual Android engine, also serving as a reproducible video demo.
/// Enable the slower presentation pacing with --dart-define=DEMO_RECORDING=true.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const recording = bool.fromEnvironment('DEMO_RECORDING');
  testWidgets(
      'concert flow: pinch, pan, selection, filter, sheet, reset, rotation',
      (tester) async {
    Future<void> pause([int seconds = 3]) async {
      await tester.pumpAndSettle();
      await Future<void>.delayed(Duration(
          milliseconds:
              recording ? seconds * 1000 : (seconds >= 5 ? 900 : 200)));
      // Native orientation events can arrive after the platform call returns.
      await tester.pumpAndSettle();
    }

    Future<void> press(Finder finder, [int seconds = 3]) async {
      if (finder.hitTestable().evaluate().isEmpty) {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
      }
      expect(finder.hitTestable(), findsOneWidget);
      await tester.tap(finder);
      await pause(seconds);
    }

    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    addTearDown(() => SystemChrome.setPreferredOrientations([]));
    final store = DeviceBookingStore(namespace: 'encore.integration');
    addTearDown(() => store.write(const BookingSnapshot()));
    await store.write(const BookingSnapshot());
    Widget encore() {
      final appView = app.EncoreApp(store: store);
      return recording ? DemoTouches(child: appView) : appView;
    }

    await tester.pumpWidget(encore());
    await tester.pumpAndSettle();
    final map = (tester
            .widget<CustomPaint>(find.byKey(const Key('venue-canvas')))
            .painter as VenuePainter)
        .controller;
    final gestureArea = find.byKey(const Key('map-gestures'));
    Offset global(Offset local) => tester.getTopLeft(gestureArea) + local;
    Future<void> seatTap(Seat seat, {bool nearEdge = false}) async {
      final point =
          nearEdge ? seat.rect.centerRight.translate(1.5, 0) : seat.rect.center;
      final local = map.worldToScreen(point);
      expect(map.hitTest(local)?.id, seat.id);
      await tester.tapAt(global(local));
      await pause(2);
    }

    // Synchronization point for a host-side adb screenrecord process.
    debugPrint('ENCORE_DEMO_READY');
    await pause(4);
    debugPrint('ENCORE_DEMO_MAP');
    await press(find.byKey(const Key('legend-toggle')));
    await press(find.byKey(const Key('legend-toggle')), 1);

    debugPrint('ENCORE_DEMO_PINCH');
    final center = global(map.viewport.center(Offset.zero));
    final anchor = map.screenToWorld(map.viewport.center(Offset.zero));
    final first = await tester.createGesture(pointer: 1);
    final second = await tester.createGesture(pointer: 2);
    await first.down(center - const Offset(28, 0));
    await second.down(center + const Offset(28, 0));
    if (recording) await tester.pump(const Duration(milliseconds: 450));
    for (var step = 1; step <= 14; step++) {
      await first.moveTo(center - Offset(28 + step * 3.5, 0));
      await second.moveTo(center + Offset(28 + step * 3.5, 0));
      await tester.pump(const Duration(milliseconds: recording ? 80 : 24));
    }
    await first.up();
    await second.up();
    await pause();
    expect(map.relativeZoom, greaterThan(1.5));
    expect(
        (map.screenToWorld(map.viewport.center(Offset.zero)) - anchor).distance,
        lessThan(15));
    debugPrint('ENCORE_DEMO_PAN');
    final offsetBeforePan = map.offset;
    final finger = await tester.startGesture(center.translate(30, 25));
    for (var step = 1; step <= 10; step++) {
      await finger.moveBy(const Offset(-2.8, -4.4));
      await tester.pump(const Duration(milliseconds: recording ? 75 : 20));
    }
    await finger.up();
    await pause();
    expect((map.offset - offsetBeforePan).distance, greaterThan(12));

    // Pick positions near the current center; all selection goes through taps.
    final available = map.seats
        .where((s) =>
            s.status == SeatStatus.available &&
            map.visibleWorld.deflate(90).contains(s.rect.center))
        .toList()
      ..sort((a, b) => (a.rect.center - map.visibleWorld.center)
          .distance
          .compareTo((b.rect.center - map.visibleWorld.center).distance));
    expect(available.length, greaterThanOrEqualTo(3));
    debugPrint('ENCORE_DEMO_HIT');
    await seatTap(available[0], nearEdge: true);
    expect(map.selectedIds, {available[0].id});
    expect(find.text('1 vị trí đã chọn'), findsOneWidget);
    for (final seat in available.skip(1).take(2)) {
      await seatTap(seat);
    }
    expect(map.selectedIds, hasLength(3));
    await seatTap(available[2]);
    expect(map.selectedIds, hasLength(2));

    for (final status in [SeatStatus.booked, SeatStatus.locked]) {
      final seat = map.seats.firstWhere((s) =>
          s.status == status &&
          map.visibleWorld.deflate(55).contains(s.rect.center));
      await seatTap(seat);
      expect(map.selectedIds, hasLength(2));
    }

    // SnackBars remain visible on a timer after their entrance animation has
    // settled. Wait for the unavailable-seat message before tapping the sheet.
    await Future<void>.delayed(const Duration(milliseconds: 2200));
    await tester.pumpAndSettle();

    debugPrint('ENCORE_DEMO_FILTER');
    // Filter deliberately excludes the selected zone to exercise retained items.
    final selectedZone = available.first.zone;
    final otherZone = SeatZone.values.firstWhere((z) => z != selectedZone);
    await press(find.widgetWithText(FilterChip, otherZone.label));
    expect(map.selectedIds, hasLength(2));
    debugPrint('ENCORE_DEMO_SHEET');
    final summary = find.byKey(const Key('sheet-summary'));
    await tester.drag(summary, const Offset(0, -175));
    await pause();
    final firstId = available.first.id;
    expect(find.textContaining('Ngoài bộ lọc hiện tại'), findsWidgets);
    await press(find.byKey(ValueKey('selected-$firstId')));
    expect(map.focusedId, firstId);
    await press(find.byKey(const Key('sheet-summary')));
    await press(find.byKey(ValueKey('remove-$firstId')));
    expect(map.selectedIds, hasLength(1));
    expect(map.isSelected(available.first), isFalse);
    await press(find.byKey(const Key('sheet-summary')), 1);

    await press(find.byKey(const Key('open-filters')), 1);
    await press(find.widgetWithText(FilterChip, 'Đang chọn'), 1);
    await press(find.text('Xem 0 vị trí'));
    expect(find.text('Không có vị trí phù hợp'), findsOneWidget);
    await press(find.text('Xóa bộ lọc'));

    debugPrint('ENCORE_DEMO_RESET');
    await press(find.widgetWithText(FilterChip, otherZone.label), 1);
    await press(find.byTooltip('Phóng to'), 1);
    await press(find.byKey(const Key('reset-view')));
    expect(map.relativeZoom, closeTo(1, .001));
    expect(map.selectedIds, hasLength(1));
    expect(map.zones, {otherZone});
    await press(find.byTooltip('Phóng to'), 1);
    final zoom = map.relativeZoom;
    final ids = map.selectedIds;
    debugPrint('ENCORE_DEMO_ROTATE');
    await SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft]);
    await pause(5);
    expect(find.byKey(const Key('side-panel')), findsOneWidget);
    expect(map.selectedIds, ids);
    expect(map.zones, {otherZone});
    expect(map.relativeZoom, closeTo(zoom, .001));
    debugPrint('ENCORE_DEMO_LANDSCAPE');
    await pause(5);
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    await pause(5);
    expect(find.byKey(const Key('bottom-sheet')), findsOneWidget);
    expect(map.selectedIds, ids);
    await press(find.byKey(const Key('reset-view')), 1);
    // The horizontal list lazily builds this button on a narrow phone.
    await tester.scrollUntilVisible(find.text('Xóa lọc'), 120,
        scrollable: find.descendant(
            of: find.byType(FilterBar), matching: find.byType(Scrollable)));
    await press(find.text('Xóa lọc'), 1);
    final reservedId = ids.single;
    debugPrint('ENCORE_DEMO_TICKET');
    await press(find.byKey(const Key('open-search')), 1);
    await tester.enterText(
        find.byKey(const Key('seat-search-input')), reservedId.toLowerCase());
    await pause(2);
    await press(find.byKey(ValueKey('search-$reservedId')));
    expect(map.focusedId, reservedId);
    await press(find.byKey(const Key('sheet-summary')));
    debugPrint('ENCORE_DEMO_PORTRAIT');
    await press(find.byKey(const Key('review-booking')));
    await press(find.byKey(const Key('confirm-booking')));
    expect(find.byKey(const ValueKey('OUT-001')), findsOneWidget);
    expect(map.selectedIds, isEmpty);
    expect(map.statusOf(map.seats.firstWhere((seat) => seat.id == reservedId)),
        SeatStatus.booked);
    debugPrint('ENCORE_DEMO_RECEIPT');
    await pause(5);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(encore());
    await tester.pumpAndSettle();
    final restored = (tester
            .widget<CustomPaint>(find.byKey(const Key('venue-canvas')))
            .painter as VenuePainter)
        .controller;
    expect(
        restored.statusOf(
            restored.seats.firstWhere((seat) => seat.id == reservedId)),
        SeatStatus.booked);
    await press(find.byKey(const Key('open-tickets')), 4);
    expect(find.byKey(const ValueKey('OUT-001')), findsOneWidget);
    await SystemChrome.setPreferredOrientations([]);
    expect(tester.takeException(), isNull);
    debugPrint('ENCORE_DEMO_DONE');
  }, timeout: const Timeout(Duration(minutes: 5)));
}
