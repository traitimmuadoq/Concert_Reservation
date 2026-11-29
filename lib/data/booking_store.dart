import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class LocalTicket {
  LocalTicket(this.code, this.createdAt, Iterable<String> seatIds, this.total)
      : seatIds = List.unmodifiable(seatIds);

  final String code;
  final DateTime createdAt;
  final List<String> seatIds;
  final int total;

  static LocalTicket? fromJson(Object? value) {
    if (value
        case {
          'code': final String code,
          'createdAt': final String time,
          'seats': final List<Object?> seats,
          'total': final int total,
        }) {
      final date = DateTime.tryParse(time);
      final ids = seats.whereType<String>().toSet();
      if (date != null && ids.isNotEmpty && total >= 0) {
        return LocalTicket(code, date, ids, total);
      }
    }
    return null;
  }

  Map<String, Object> toJson() => {
        'code': code,
        'createdAt': createdAt.toIso8601String(),
        'seats': seatIds,
        'total': total,
      };
}

class BookingSnapshot {
  const BookingSnapshot({
    this.draft = const [],
    this.tickets = const [],
    this.holdExpiresAt,
  });

  final List<String> draft;
  final List<LocalTicket> tickets;
  final DateTime? holdExpiresAt;

  static BookingSnapshot decode(String? raw) {
    if (raw == null) return const BookingSnapshot();
    try {
      final value = jsonDecode(raw);
      if (value case {'version': 1}) {
        final draft = value['draft'];
        final tickets = value['tickets'];
        final rawHold = value['holdExpiresAt'];
        return BookingSnapshot(
          draft: draft is List ? draft.whereType<String>().toList() : [],
          tickets: tickets is List
              ? tickets.map(LocalTicket.fromJson).nonNulls.toList()
              : [],
          holdExpiresAt:
              rawHold is String ? DateTime.tryParse(rawHold) : null,
        );
      }
    } on FormatException {
      // Treat damaged saved JSON as an empty draft.
    }
    return const BookingSnapshot();
  }

  String encode() => jsonEncode({
        'version': 1,
        'draft': draft,
        'tickets': tickets.map((ticket) => ticket.toJson()).toList(),
        if (holdExpiresAt != null)
          'holdExpiresAt': holdExpiresAt!.toIso8601String(),
      });
}

abstract interface class BookingStore {
  Future<BookingSnapshot> read();
  Future<void> write(BookingSnapshot snapshot);
}

class DeviceBookingStore implements BookingStore {
  DeviceBookingStore({String namespace = 'encore.dem-ngoai-tan-so'})
      : _key = '$namespace.booking.v1';

  final _preferences = SharedPreferencesAsync();
  final String _key;

  @override
  Future<BookingSnapshot> read() async =>
      BookingSnapshot.decode(await _preferences.getString(_key));

  @override
  Future<void> write(BookingSnapshot snapshot) =>
      _preferences.setString(_key, snapshot.encode());
}
