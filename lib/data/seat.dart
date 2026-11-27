import 'dart:ui';

enum SeatZone {
  standing('Standing', 'ST', 650000),
  vip('VIP', 'VP', 1500000),
  standard('Standard', 'SD', 900000);

  const SeatZone(this.label, this.code, this.price);
  final String label;
  final String code;
  final int price;
}

enum SeatStatus {
  available('Còn trống'),
  booked('Đã đặt'),
  locked('Tạm khóa');

  const SeatStatus(this.label);
  final String label;
}

/// Immutable source data. Selection never changes a seat's original status.
class Seat {
  Seat({
    required this.zone,
    required this.row,
    required this.col,
    required this.rect,
    required this.status,
  })  : id = '${zone.code}-$row${col.toString().padLeft(2, '0')}',
        shape = RRect.fromRectAndRadius(rect, const Radius.circular(7));

  final String id;
  final SeatZone zone;
  final String row;
  final int col;
  final Rect rect;
  final RRect shape;
  final SeatStatus status;
  int get price => zone.price;
}

String money(int amount) {
  final digits = amount.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
    buffer.write(digits[i]);
  }
  return '$buffer ₫';
}
