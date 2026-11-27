import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:encore_seat_map/data/booking_store.dart';
import 'package:encore_seat_map/data/seat.dart';
import 'package:encore_seat_map/state/map_controller.dart';

class MemoryBookingStore implements BookingStore {
  BookingSnapshot snapshot = const BookingSnapshot();
  Completer<void>? gate;
  bool failNext = false;

  @override
  Future<BookingSnapshot> read() async =>
      BookingSnapshot.decode(snapshot.encode());

  @override
  Future<void> write(BookingSnapshot next) async {
    await gate?.future;
    if (failNext) {
      failNext = false;
      throw StateError('Write failed');
    }
    snapshot = next;
  }
}

void main() {
  test('only a saved receipt reserves seats, including after restart',
      () async {
    final store = MemoryBookingStore();
    final map = MapController(store: store);
    addTearDown(map.dispose);
    final seat =
        map.seats.firstWhere((seat) => seat.status == SeatStatus.available);
    final point = map.worldToScreen(seat.rect.center);
    map.tap(point);
    await Future<void>.delayed(Duration.zero);
    expect((await store.read()).draft, [seat.id]);

    store.gate = Completer<void>();
    final booking = map.confirmSelection();
    expect(await map.confirmSelection(), isNull);
    expect(map.tap(point), TapResult.saving);
    map.remove(seat.id);
    expect(map.selectedIds, {seat.id});
    expect(map.statusOf(seat), SeatStatus.available);
    store.gate!.complete();
    expect((await booking)?.seatIds, [seat.id]);

    final restored = MapController(store: store, saved: await store.read());
    addTearDown(restored.dispose);
    expect(restored.selectedIds, isEmpty);
    expect(restored.statusOf(seat), SeatStatus.booked);
    expect(restored.tap(point), TapResult.booked);
    expect(restored.tickets.single.total, seat.price);
    expect(seat.status, SeatStatus.available);
  });

  test('failed confirmation keeps the draft and permits retry', () async {
    final store = MemoryBookingStore();
    final map = MapController(store: store);
    addTearDown(map.dispose);
    final seat = map.seats.first;
    map.tap(map.worldToScreen(seat.rect.center));
    await Future<void>.delayed(Duration.zero);
    store.failNext = true;
    await expectLater(map.confirmSelection(), throwsStateError);
    expect(map.selectedIds, {seat.id});
    expect(map.tickets, isEmpty);
    expect(map.saving, isFalse);
    expect((await map.confirmSelection())?.code, 'OUT-001');
  });

  test('restore drops invalid draft IDs and search accepts formatted codes',
      () {
    final map = MapController(
      saved: const BookingSnapshot(draft: ['unknown', 'ST-A01', 'ST-A04']),
    );
    addTearDown(map.dispose);
    expect(map.selectedIds, {'ST-A01'});
    expect(map.searchByCode(' vp-a 03 ').single.id, 'VP-A03');
    expect(map.searchByCode('A01').map((seat) => seat.id),
        ['SD-A01', 'ST-A01', 'VP-A01']);
    expect(map.searchByCode('zz999'), isEmpty);
    expect(BookingSnapshot.decode('{broken').tickets, isEmpty);
  });
}
