import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:encore_seat_map/data/booking_store.dart';
import 'package:encore_seat_map/data/mock_venue.dart';
import 'package:encore_seat_map/data/seat.dart';
import 'package:encore_seat_map/main.dart';
import 'package:encore_seat_map/ui/venue_painter.dart';

class _TestStore implements BookingStore {
  _TestStore(this.initial);
  final BookingSnapshot initial;
  Completer<void>? nextWrite;
  int writes = 0;

  @override
  Future<BookingSnapshot> read() async => initial;

  @override
  Future<void> write(BookingSnapshot snapshot) async {
    writes++;
    await nextWrite?.future;
  }
}

void main() {
  testWidgets('a pan reverses immediately after hitting a map boundary',
      (tester) async {
    await tester.pumpWidget(const EncoreApp());
    await tester.pumpAndSettle();
    final canvas = find.byKey(const Key('venue-canvas'));
    final controller =
        (tester.widget<CustomPaint>(canvas).painter! as VenuePainter)
            .controller;
    final scale = controller.minScale * 3;
    controller.setTransform(scale, const Offset(500, -200));
    await tester.pump();
    final gesture = await tester.startGesture(tester.getCenter(canvas));
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(36, 0));
    await tester.pump();
    final edge = controller.offset.dx;
    await gesture.moveBy(const Offset(-12, 0));
    await tester.pump();
    expect(controller.offset.dx, closeTo(edge - 12, .1));
    await gesture.up();
  });

  testWidgets('Android wallet keeps the same text geometry at both ends',
      (tester) async {
    final store = _TestStore(BookingSnapshot(tickets: [
      for (int i = 1; i <= 8; i++)
        LocalTicket(
          'OUT-00$i',
          DateTime(2026, 11, 27),
          ['VP-A01', 'VP-A02'],
          3000000,
        ),
    ]));
    await tester.pumpWidget(EncoreApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-tickets')));
    await tester.pumpAndSettle();

    final list = find.byType(ListView);
    final scroll = find.descendant(of: list, matching: find.byType(Scrollable));
    final position = tester.state<ScrollableState>(scroll).position;
    for (final atEnd in [false, true]) {
      position.jumpTo(atEnd ? position.maxScrollExtent : 0);
      await tester.pumpAndSettle();
      final code = find.text(atEnd ? 'OUT-001' : 'OUT-008');
      expect(code.hitTestable(), findsOneWidget);
      final text = tester.renderObject<RenderBox>(code);
      final bounds = tester.getRect(code);
      final transform = text.getTransformTo(null).storage.toList();
      final finger = await tester.startGesture(tester.getCenter(list));
      await finger.moveBy(Offset(0, atEnd ? -180 : 180));
      await tester.pump(const Duration(milliseconds: 180));

      expect(find.byType(StretchingOverscrollIndicator), findsNothing);
      expect(text.getTransformTo(null).storage, orderedEquals(transform));
      expect(tester.getRect(code), bounds);
      expect(position.pixels, atEnd ? position.maxScrollExtent : 0);
      await finger.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('confirmation keeps review visible until saved and can retry',
      (tester) async {
    final seat = MockVenue.generate()
        .firstWhere((s) => s.status == SeatStatus.available);
    final store = _TestStore(BookingSnapshot(draft: [seat.id]));
    await tester.pumpWidget(EncoreApp(store: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sheet-summary')));
    await tester.pumpAndSettle();
    final review = find.byKey(const Key('review-booking'));
    await tester.ensureVisible(review);
    await tester.tap(review);
    await tester.pumpAndSettle();

    final confirm = find.byKey(const Key('confirm-booking'));
    final write = store.nextWrite = Completer<void>();
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pump();
    expect(find.text('Kiểm tra lựa chọn'), findsOneWidget);
    expect(find.text('Đang lưu…'), findsOneWidget);
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(store.writes, 1);

    write.completeError(StateError('storage unavailable'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chưa lưu được vé'), findsOneWidget);
    expect(find.text('Kiểm tra lựa chọn'), findsOneWidget);
    store.nextWrite = null;
    await tester.ensureVisible(confirm);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('OUT-001')), findsOneWidget);
    expect(find.text('Kiểm tra lựa chọn'), findsNothing);
    expect(store.writes, 2);
  });
}
