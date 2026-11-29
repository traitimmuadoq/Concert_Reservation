import 'dart:ui' show FrameTiming;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:encore_seat_map/data/booking_store.dart';
import 'package:encore_seat_map/data/mock_venue.dart';
import 'package:encore_seat_map/data/seat.dart';
import 'package:encore_seat_map/main.dart';

class _ExampleBookings implements BookingStore {
  final available = MockVenue.generate()
      .where((seat) => seat.status == SeatStatus.available)
      .toList();

  @override
  Future<BookingSnapshot> read() async => BookingSnapshot(
        tickets: [
          for (int i = 0; i < 16; i++)
            LocalTicket('OUT-${i + 1}', DateTime(2026, 11, 27, 20),
                available.skip(i * 3).take(3).map((seat) => seat.id), 2700000),
        ],
        draft: available.skip(48).take(18).map((seat) => seat.id).toList(),
      );

  @override
  Future<void> write(BookingSnapshot snapshot) async {}
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('repeated wallet, sheet and map gestures', (tester) async {
    binding.reportData = {};
    await tester.pumpWidget(EncoreApp(store: _ExampleBookings()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-tickets')));
    await tester.pumpAndSettle();

    Future<void> measure(String name, Future<void> Function() action) async {
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      final frames = <FrameTiming>[];
      binding.addTimingsCallback(frames.addAll);
      try {
        await action();
        await tester.pumpAndSettle();
        // The engine delivers frame timings in batches.
        await Future<void>.delayed(const Duration(milliseconds: 1250));
      } finally {
        binding.removeTimingsCallback(frames.addAll);
      }
      expect(frames.length, greaterThan(5), reason: 'No timing data for $name');

      Map<String, Object> stats(Duration Function(FrameTiming) read) {
        final values =
            frames.map((frame) => read(frame).inMicroseconds).toList()..sort();
        return {
          'median_ms': values[values.length ~/ 2] / 1000,
          'p95_ms': values[(values.length * .95).ceil() - 1] / 1000,
          'over_16_7_ms': values.where((value) => value > 16667).length,
        };
      }

      binding.reportData![name] = {
        'frames': frames.length,
        'ui': stats((frame) => frame.buildDuration),
        'raster': stats((frame) => frame.rasterDuration),
      };
    }

    Future<void> swipe(Offset from, Offset distance) async {
      final gesture = await tester.startGesture(from);
      for (int i = 0; i < 20; i++) {
        await gesture.moveBy(distance / 20);
        await tester.pump(const Duration(milliseconds: 17));
      }
      await gesture.up();
      await tester.pumpAndSettle();
    }

    final wallet = find.byType(Scrollable).last;
    await measure('wallet', () async {
      // Several full cycles, including pulling outward at an edge.
      for (int i = 0; i < 3; i++) {
        final bounds = tester.getRect(wallet);
        await swipe(bounds.center, const Offset(0, 145));
        await swipe(
            bounds.center + const Offset(0, 105), const Offset(0, -275));
        await swipe(bounds.center - const Offset(0, 105), const Offset(0, 275));
      }
    });

    final walletContext = tester.element(find.text('Vé của tôi').last);
    Navigator.of(walletContext).pop();
    await tester.pumpAndSettle();
    final summary = find.byKey(const Key('sheet-summary'));
    await measure('selection_sheet', () async {
      for (int i = 0; i < 3; i++) {
        await swipe(tester.getCenter(summary), const Offset(0, -106));
        final center = tester.getCenter(summary) + const Offset(0, 95);
        await swipe(center, const Offset(0, -82));
        await swipe(center - const Offset(0, 30), const Offset(0, 89));
        await tester.tap(summary);
        await tester.pumpAndSettle();
      }
    });

    final map = find.byKey(const Key('map-gestures'));
    await measure('seat_map', () async {
      await tester.tap(find.byTooltip('Phóng to'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Phóng to'));
      await tester.pumpAndSettle();
      for (int i = 0; i < 3; i++) {
        await swipe(tester.getCenter(map), const Offset(75, 35));
        await swipe(tester.getCenter(map), const Offset(-75, -35));
      }
      await tester.tap(find.byKey(const Key('reset-view')));
      await tester.pumpAndSettle();
    });
  });
}
