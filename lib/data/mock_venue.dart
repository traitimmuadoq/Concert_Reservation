import 'dart:ui';

import 'seat.dart';

class VenueSection {
  const VenueSection(this.zone, this.bounds);
  final SeatZone zone;
  final Rect bounds;
}

class MockVenue {
  static const size = Size(1120, 1100);
  static const stage = Rect.fromLTWH(310, 42, 500, 95);
  static const sections = [
    VenueSection(SeatZone.standing, Rect.fromLTWH(260, 172, 600, 218)),
    VenueSection(SeatZone.vip, Rect.fromLTWH(260, 414, 600, 330)),
    VenueSection(SeatZone.standard, Rect.fromLTWH(30, 770, 1060, 310)),
  ];

  /// 40 Standing positions + 60 VIP seats + 100 Standard seats = 200.
  static List<Seat> generate() {
    final seats = <Seat>[];
    for (final zone in SeatZone.values) {
      final rows = switch (zone) {
        SeatZone.standing => 4,
        SeatZone.vip => 6,
        SeatZone.standard => 5,
      };
      final columns = zone == SeatZone.standard ? 20 : 10;
      final top = switch (zone) {
        SeatZone.standing => 226.0,
        SeatZone.vip => 470.0,
        SeatZone.standard => 830.0,
      };
      for (var row = 0; row < rows; row++) {
        for (var col = 0; col < columns; col++) {
          final index = seats.length;
          final status = index % 13 == 7
              ? SeatStatus.locked
              : index % 7 == 3 || index % 11 == 5
                  ? SeatStatus.booked
                  : SeatStatus.available;
          final left = zone == SeatZone.standard ? 60.0 : 300.0;
          final aisle = col >= columns ~/ 2
              ? (zone == SeatZone.standard ? 80.0 : 40.0)
              : 0.0;
          seats.add(
            Seat(
              zone: zone,
              row: String.fromCharCode(65 + row),
              col: col + 1,
              rect: Rect.fromLTWH(
                left + col * 48 + aisle,
                top + row * 42,
                30,
                28,
              ),
              status: status,
            ),
          );
        }
      }
    }
    return List.unmodifiable(seats);
  }
}
