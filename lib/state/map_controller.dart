import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../data/booking_store.dart';
import '../data/mock_venue.dart';
import '../data/seat.dart';

enum StatusFilter {
  available('Còn trống'),
  booked('Đã đặt'),
  locked('Tạm khóa'),
  selected('Đang chọn');

  const StatusFilter(this.label);
  final String label;
}

enum TapResult { selected, removed, booked, locked, filtered, empty, saving }

class MapController extends ChangeNotifier {
  MapController({
    List<Seat>? seats,
    BookingStore? store,
    BookingSnapshot saved = const BookingSnapshot(),
  })  : seats = List.unmodifiable(seats ?? MockVenue.generate()),
        _store = store {
    for (final seat in this.seats) {
      _byId[seat.id] = seat;
      // Index every occupied cell, including a small hit-test tolerance.
      final bounds = seat.rect.inflate(hitTolerance);
      for (var x = (bounds.left / cellSize).floor();
          x <= (bounds.right / cellSize).floor();
          x++) {
        for (var y = (bounds.top / cellSize).floor();
            y <= (bounds.bottom / cellSize).floor();
            y++) {
          _grid.putIfAbsent((x, y), () => []).add(seat);
        }
      }
    }
    for (final ticket in saved.tickets) {
      _tickets.add(ticket);
      _bookedHere.addAll(ticket.seatIds);
    }
    for (final id in saved.draft) {
      final seat = _byId[id];
      if (seat != null && statusOf(seat) == SeatStatus.available) {
        _selected.add(id);
      }
    }
  }

  static const cellSize = 64.0;
  static const hitTolerance = 3.0;
  final List<Seat> seats;
  final _byId = <String, Seat>{};
  final _grid = <(int, int), List<Seat>>{};
  final _selected = <String>{};
  final _bookedHere = <String>{};
  final _tickets = <LocalTicket>[];
  final BookingStore? _store;
  Future<void> _writes = Future.value();
  bool _saving = false;
  bool _disposed = false;
  final _zones = <SeatZone>{};
  final _statuses = <StatusFilter>{};
  // Reuse a single derived count when both the legend and map need it.
  int? _matchingCount;

  /// Pan/zoom repaints only the canvas; it doesn't rebuild the seat list.
  final viewChanges = ChangeNotifier();
  Size _viewport = Size.zero;
  double _scale = 1;
  double _minScale = 1;
  Offset _offset = Offset.zero;
  String? _focusedId;
  // Zero means "use this viewport's collapsed height" on the first layout.
  double sheetExtent = 0;

  Set<String> get selectedIds => Set.unmodifiable(_selected);
  bool isSelected(Seat seat) => _selected.contains(seat.id);
  bool get saving => _saving;
  List<LocalTicket> get tickets => List.unmodifiable(_tickets);
  SeatStatus statusOf(Seat seat) =>
      _bookedHere.contains(seat.id) ? SeatStatus.booked : seat.status;

  List<Seat> searchByCode(String query) {
    String normalize(String value) =>
        value.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    final term = normalize(query);
    if (term.isEmpty) return const [];
    final matches = seats.where((seat) {
      final code = normalize(seat.id);
      return code.startsWith(term) ||
          code.substring(seat.zone.code.length).startsWith(term);
    }).toList();
    matches.sort((a, b) {
      final exactA = normalize(a.id) == term;
      final exactB = normalize(b.id) == term;
      if (exactA != exactB) return exactA ? -1 : 1;
      return a.id.compareTo(b.id);
    });
    return matches;
  }

  Future<void> _write(BookingSnapshot snapshot) {
    final store = _store;
    if (store == null) return Future.value();
    final result = _writes.then((_) => store.write(snapshot));
    _writes = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  void _saveDraft() {
    unawaited(
        _write(BookingSnapshot(draft: _selected.toList(), tickets: tickets))
            .then<void>((_) {}, onError: (Object _, StackTrace __) {}));
  }

  Future<LocalTicket?> confirmSelection() async {
    if (_saving || _selected.isEmpty) return null;
    _saving = true;
    notifyListeners();
    try {
      final now = DateTime.now();
      final nextNumber = (_tickets.length + 1).toString().padLeft(3, '0');
      final ticket = LocalTicket('OUT-$nextNumber', now, _selected, total);
      await _write(BookingSnapshot(tickets: [..._tickets, ticket]));
      _tickets.add(ticket);
      _bookedHere.addAll(ticket.seatIds);
      _selected.clear();
      _focusedId = null;
      return ticket;
    } finally {
      _saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  Set<SeatZone> get zones => Set.unmodifiable(_zones);
  Set<StatusFilter> get statuses => Set.unmodifiable(_statuses);
  List<Seat> get selectedSeats =>
      _selected.map((id) => _byId[id]!).toList(growable: false);
  int get total => _selected.fold(0, (sum, id) => sum + _byId[id]!.price);
  double get scale => _scale;
  double get minScale => _minScale;
  double get maxScale => _minScale * 6;
  Offset get offset => _offset;
  Size get viewport => _viewport;
  String? get focusedId => _focusedId;
  bool get hasFilters => _zones.isNotEmpty || _statuses.isNotEmpty;
  int get matchingCount => _matchingCount ??= seats.where(matches).length;
  double get relativeZoom => _scale / _minScale;

  Offset screenToWorld(Offset screen) => (screen - _offset) / _scale;
  Offset worldToScreen(Offset world) => world * _scale + _offset;
  Rect get visibleWorld => Rect.fromPoints(
        screenToWorld(Offset.zero),
        screenToWorld(_viewport.bottomRight(Offset.zero)),
      );
  Offset get defaultOffset => Offset(
        (_viewport.width - MockVenue.size.width * _minScale) / 2,
        (_viewport.height - MockVenue.size.height * _minScale) / 2,
      );

  void configureViewport(Size size) {
    if (size == _viewport || size.isEmpty) return;
    final hadViewport = !_viewport.isEmpty;
    final center = hadViewport
        ? screenToWorld(_viewport.center(Offset.zero))
        : MockVenue.size.center(Offset.zero);
    final zoom = hadViewport ? relativeZoom : 1.0;
    _viewport = size;
    _minScale = math.max(
      .01,
      math.min(
        (size.width - 32) / MockVenue.size.width,
        (size.height - 32) / MockVenue.size.height,
      ),
    );
    _scale = (_minScale * zoom).clamp(_minScale, maxScale);
    _offset = clampOffset(size.center(Offset.zero) - center * _scale, _scale);
    // Called during layout. The next paint already uses the new dimensions.
  }

  Offset clampOffset(Offset value, double scale) {
    double axis(double offset, double view, double world) {
      final extent = world * scale;
      if (extent <= view - 32) return (view - extent) / 2;
      return offset.clamp(view - 16 - extent, 16.0).toDouble();
    }

    return Offset(
      axis(value.dx, _viewport.width, MockVenue.size.width),
      axis(value.dy, _viewport.height, MockVenue.size.height),
    );
  }

  void setTransform(double scale, Offset offset) {
    final nextScale = scale.clamp(minScale, maxScale).toDouble();
    final nextOffset = clampOffset(offset, nextScale);
    if (_scale == nextScale && _offset == nextOffset) return;
    _scale = nextScale;
    _offset = nextOffset;
    viewChanges.notifyListeners();
  }

  /// The initial world anchor stays underneath the moving gesture focal point.
  void transformAround({
    required Offset worldAnchor,
    required Offset focalPoint,
    required double scale,
  }) {
    final target = scale.clamp(minScale, maxScale).toDouble();
    setTransform(target, focalPoint - worldAnchor * target);
  }

  Seat? hitTest(Offset screen) {
    final world = screenToWorld(screen);
    final candidates =
        _grid[((world.dx / cellSize).floor(), (world.dy / cellSize).floor())];
    if (candidates == null) return null;
    // Prefer the real rectangle; only then use the nearest inflated rectangle.
    for (final seat in candidates) {
      if (seat.rect.contains(world)) return seat;
    }
    Seat? nearest;
    var distance = double.infinity;
    for (final seat in candidates) {
      if (!seat.rect.inflate(hitTolerance).contains(world)) continue;
      final d = (seat.rect.center - world).distanceSquared;
      if (d < distance) {
        distance = d;
        nearest = seat;
      }
    }
    return nearest;
  }

  TapResult tap(Offset screen) {
    final seat = hitTest(screen);
    if (seat == null) return TapResult.empty;
    if (!matches(seat)) return TapResult.filtered;
    if (statusOf(seat) == SeatStatus.booked) return TapResult.booked;
    if (statusOf(seat) == SeatStatus.locked) return TapResult.locked;
    if (_saving) return TapResult.saving;
    if (_selected.contains(seat.id)) {
      remove(seat.id);
      return TapResult.removed;
    }
    _selected.add(seat.id);
    _focusedId = seat.id;
    _saveDraft();
    notifyListeners();
    return TapResult.selected;
  }

  void remove(String id) {
    if (_saving || !_selected.remove(id)) return;
    if (_focusedId == id) _focusedId = null;
    _saveDraft();
    notifyListeners();
  }

  bool matches(Seat seat) {
    if (_zones.isNotEmpty && !_zones.contains(seat.zone)) return false;
    if (_statuses.isEmpty) return true;
    final current = _selected.contains(seat.id)
        ? StatusFilter.selected
        : StatusFilter.values[statusOf(seat).index];
    return _statuses.contains(current);
  }

  void toggleZone(SeatZone zone) {
    _zones.contains(zone) ? _zones.remove(zone) : _zones.add(zone);
    notifyListeners();
  }

  void toggleStatus(StatusFilter status) {
    _statuses.contains(status)
        ? _statuses.remove(status)
        : _statuses.add(status);
    notifyListeners();
  }

  void clearFilters() {
    if (!hasFilters) return;
    _zones.clear();
    _statuses.clear();
    notifyListeners();
  }

  @override
  void notifyListeners() {
    _matchingCount = null;
    super.notifyListeners();
  }

  /// Return the destination so the UI can animate rather than teleport.
  ({double scale, Offset offset}) focusTarget(String id) {
    final seat = _byId[id]!;
    _focusedId = id;
    notifyListeners();
    final targetScale =
        math.max(_scale, _minScale * 3).clamp(_minScale, maxScale).toDouble();
    return (
      scale: targetScale,
      offset: clampOffset(
        _viewport.center(Offset.zero) - seat.rect.center * targetScale,
        targetScale,
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    viewChanges.dispose();
    super.dispose();
  }
}
