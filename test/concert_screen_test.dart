// Keep the public Material API compatible with Flutter versions before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:encore_seat_map/data/seat.dart';
import 'package:encore_seat_map/state/map_controller.dart';
import 'package:encore_seat_map/ui/app_theme.dart';
import 'package:encore_seat_map/ui/concert_screen.dart';

void main() {
  Future<MapController> launch(
    WidgetTester tester, {
    Size size = const Size(412, 892),
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = MapController();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: ConcertScreen(controller: c),
      ),
    );
    await tester.pumpAndSettle();
    return c;
  }

  Future<Seat> pick(WidgetTester tester, MapController c) async {
    final seat = c.seats.firstWhere((s) => s.status == SeatStatus.available);
    await tester.tapAt(
      tester.getTopLeft(find.byKey(const Key('map-gestures'))) +
          c.worldToScreen(seat.rect.center),
    );
    await tester.pumpAndSettle();
    return seat;
  }

  testWidgets('one venue canvas; tap updates collapsed summary and total', (
    tester,
  ) async {
    final c = await launch(tester);
    expect(find.byKey(const Key('venue-canvas')), findsOneWidget);
    expect(find.text('0 vị trí đã chọn'), findsOneWidget);
    final seat = await pick(tester, c);
    expect(find.text('1 vị trí đã chọn'), findsOneWidget);
    expect(find.byKey(const Key('selection-total')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('selection-total'))).data,
      money(seat.price),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('expanded sheet removes a seat and updates canvas state', (
    tester,
  ) async {
    final c = await launch(tester);
    final seat = await pick(tester, c);
    await tester.tap(find.byKey(const Key('sheet-summary')));
    await tester.pumpAndSettle();
    expect(find.byKey(ValueKey('selected-${seat.id}')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('remove-${seat.id}')));
    await tester.pumpAndSettle();
    expect(c.selectedIds, isEmpty);
    expect(find.text('0 vị trí đã chọn'), findsOneWidget);
    expect(seat.status, SeatStatus.available);
  });

  testWidgets('an expanded sheet scrolls with the summary pinned',
      (tester) async {
    final map = await launch(tester, size: const Size(360, 640));
    final seats = map.seats
        .where((seat) => seat.status == SeatStatus.available)
        .take(12)
        .toList();
    for (final seat in seats) {
      expect(map.tap(map.worldToScreen(seat.rect.center)), TapResult.selected);
    }
    await tester.pumpAndSettle();

    final summary = find.byKey(const Key('sheet-summary'));
    await tester.tap(summary);
    await tester.pumpAndSettle();
    final scrollable = find.descendant(
      of: find.byKey(const Key('bottom-sheet')),
      matching: find.byType(Scrollable),
    );
    final removeLast = find.byKey(ValueKey('remove-${seats.last.id}'));
    await tester.scrollUntilVisible(removeLast, 190, scrollable: scrollable);
    await tester.pumpAndSettle();
    expect(summary.hitTestable(), findsOneWidget);
    await tester.tap(removeLast);
    await tester.pumpAndSettle();
    expect(map.selectedIds, isNot(contains(seats.last.id)));
    expect(find.text('11 vị trí đã chọn'), findsOneWidget);
  });

  testWidgets(
    'sheet item focuses a selected seat even outside current filters',
    (tester) async {
      final c = await launch(tester);
      final seat = await pick(tester, c);
      c.toggleZone(SeatZone.standard);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sheet-summary')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ngoài bộ lọc hiện tại'), findsOneWidget);
      await tester.ensureVisible(find.byKey(ValueKey('selected-${seat.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('selected-${seat.id}')));
      await tester.pumpAndSettle();
      expect(c.focusedId, seat.id);
      expect(c.relativeZoom, closeTo(3, .001));
      expect(c.zones, {SeatZone.standard});
      expect(c.selectedIds, {seat.id});
      expect(find.byKey(const Key('sheet-summary')), findsOneWidget);
      expect(find.text('1 vị trí đã chọn'), findsOneWidget);
    },
  );

  testWidgets('filter modal communicates empty results and can clear filters', (
    tester,
  ) async {
    final c = await launch(tester);
    await tester.tap(find.byKey(const Key('open-filters')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đang chọn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem 0 vị trí'));
    await tester.pumpAndSettle();
    expect(find.text('Không có vị trí phù hợp'), findsOneWidget);
    expect(c.matchingCount, 0);
    await tester.tap(find.text('Xóa bộ lọc'));
    await tester.pumpAndSettle();
    expect(c.hasFilters, isFalse);
    expect(find.text('Không có vị trí phù hợp'), findsNothing);
  });

  testWidgets('animated reset keeps selected seats and active filters', (
    tester,
  ) async {
    final c = await launch(tester);
    final seat = await pick(tester, c);
    c.toggleZone(SeatZone.vip);
    c.setTransform(c.minScale * 4, const Offset(-300, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('reset-view')));
    await tester.pumpAndSettle();
    expect(c.relativeZoom, closeTo(1, .001));
    expect((c.offset - c.defaultOffset).distance, lessThan(1e-8));
    expect(c.selectedIds, {seat.id});
    expect(c.zones, {SeatZone.vip});
  });

  testWidgets(
    'actual pan gesture followed by tap uses transformed coordinates',
    (tester) async {
      final c = await launch(tester);
      await tester.tap(find.byTooltip('Phóng to'));
      await tester.pumpAndSettle();
      final gestures = find.byKey(const Key('map-gestures'));
      await tester.drag(gestures, const Offset(-35, -35));
      await tester.pumpAndSettle();
      final seat = c.seats.firstWhere(
        (s) =>
            s.status == SeatStatus.available &&
            c.visibleWorld.deflate(60).contains(s.rect.center),
      );
      await tester.tapAt(
        tester.getTopLeft(gestures) + c.worldToScreen(seat.rect.center),
      );
      await tester.pumpAndSettle();
      expect(c.selectedIds, contains(seat.id));
    },
  );

  testWidgets(
    'rotation switches to side panel and retains selection, filter and zoom',
    (tester) async {
      final c = await launch(tester);
      final seat = await pick(tester, c);
      c.toggleZone(SeatZone.vip);
      c.setTransform(c.minScale * 2, const Offset(-180, -200));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(892, 412);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('side-panel')), findsOneWidget);
      expect(c.selectedIds, {seat.id});
      expect(c.zones, {SeatZone.vip});
      expect(c.relativeZoom, closeTo(2, .001));
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(412, 892);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bottom-sheet')), findsOneWidget);
      expect(c.selectedIds, {seat.id});
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('small phone and expanded legend do not overflow', (
    tester,
  ) async {
    await launch(tester, size: const Size(320, 640));
    await tester.tap(find.byKey(const Key('legend-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Tạm khóa'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
