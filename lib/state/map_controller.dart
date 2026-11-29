import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../data/booking_store.dart';
import '../data/mock_venue.dart';
import '../data/seat.dart';
import '../data/sightline.dart';

enum StatusFilter {
  available('Còn trống'),
  booked('Đã đặt'),
  locked('Tạm khóa'),
  selected('Đang chọn');

  const StatusFilter(this.label);
  final String label;
}

enum TapResult { selected, removed, booked, locked, filtered, empty, saving }

enum SeatFeedbackKind { selected, removed, rejected, focused }

class MapController extends ChangeNotifier {
  MapController({
    List<Seat>? seats,
    BookingStore? store,
    BookingSnapshot saved = const BookingSnapshot(),
    DateTime Function()? clock,
  })  : seats = List.unmodifiable(seats ?? MockVenue.generate()),
        _store = store,
        _clock = clock ?? DateTime.now {
    for (final seat in this.seats) {
      _byId[seat.id] = seat;
      _sightlines[seat.id] = SightlineAnalyzer.evaluate(seat);
      // Index every occupied cell including max screen-aware hit tolerance.
      final bounds = seat.rect.inflate(maxHitTolerance);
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
    final now = _clock();
    final holdValid =
        saved.holdExpiresAt == null || saved.holdExpiresAt!.isAfter(now);
    if (holdValid) {
      for (final id in saved.draft) {
        final seat = _byId[id];
        if (seat != null && statusOf(seat) == SeatStatus.available) {
          _selected.add(id);
        }
      }
      if (_selected.isNotEmpty) {
        _holdExpiresAt = saved.holdExpiresAt ?? now.add(holdDuration);
      }
    }
  }

  static const cellSize = 64.0;
  static const hitTolerance = 3.0;

  /// Strictly smaller than half the vertical row gap (4.5) and horizontal gap (7.5)
  /// so inflated seat boxes never overlap adjacent seats.
  static const maxHitTolerance = 4.2;
  static const holdDuration = Duration(minutes: 5);

  final List<Seat> seats;
  final _byId = <String, Seat>{};
  final _sightlines = <String, SightlineProfile>{};
  final _grid = <(int, int), List<Seat>>{};
  final _selected = <String>{};
  final _bookedHere = <String>{};
  final _tickets = <LocalTicket>[];
  final BookingStore? _store;
  final DateTime Function() _clock;
  Future<void> _writes = Future.value();
  bool _saving = false;
  bool _disposed = false;
  final _zones = <SeatZone>{};
  final _statuses = <StatusFilter>{};
  int? _matchingCount;
  bool _showHeatmap = false;
  DateTime? _holdExpiresAt;

  /// Pan/zoom repaints only the canvas; it doesn't rebuild the seat list.
  final viewChanges = ChangeNotifier();
  Size _viewport = Size.zero;
  double _scale = 1;
  double _minScale = 1;
  Offset _offset = Offset.zero;
  String? _focusedId;
  String? _feedbackSeatId;
  SeatFeedbackKind? _feedbackKind;
  int _feedbackSerial = 0;

  // Zero means "use this viewport's collapsed height" on the first layout.
  double sheetExtent = 0;

  Set<String> get selectedIds => Set.unmodifiable(_selected);
  bool isSelected(Seat seat) => _selected.contains(seat.id);
  bool get saving => _saving;
  bool get showHeatmap => _showHeatmap;
  List<LocalTicket> get tickets => List.unmodifiable(_tickets);
  DateTime? get holdExpiresAt => _selected.isEmpty ? null : _holdExpiresAt;
  String? get feedbackSeatId => _feedbackSeatId;
  SeatFeedbackKind? get feedbackKind => _feedbackKind;
  int get feedbackSerial => _feedbackSerial;

  Duration? get remainingHold {
    final expiry = holdExpiresAt;
    if (expiry == null) return null;
    final remaining = expiry.difference(_clock());
    return remaining.isNegative ? Duration.zero : remaining;
  }

  Seat? seatById(String id) => _byId[id];

  SightlineProfile sightlineOf(Seat seat) =>
      _sightlines[seat.id] ?? SightlineAnalyzer.evaluate(seat);

  SeatStatus statusOf(Seat seat) =>
      _bookedHere.contains(seat.id) ? SeatStatus.booked : seat.status;

  int availableCountIn(SeatZone zone) {
    var count = 0;
    for (final seat in seats) {
      if (seat.zone == zone &&
          statusOf(seat) == SeatStatus.available &&
          !_selected.contains(seat.id)) {
        count++;
      }
    }
    return count;
  }

  int totalCountIn(SeatZone zone) {
    var count = 0;
    for (final seat in seats) {
      if (seat.zone == zone) count++;
    }
    return count;
  }

  void toggleHeatmap() {
    _showHeatmap = !_showHeatmap;
    notifyListeners();
  }

  /// Navigates horizontally to an adjacent seat in the same zone and row (for 3D hop).
  Seat? adjacentSeat(Seat current, int deltaCol) {
    final rowSeats = seats
        .where((s) => s.zone == current.zone && s.row == current.row)
        .toList()
      ..sort((a, b) => a.col.compareTo(b.col));
    final idx = rowSeats.indexWhere((s) => s.id == current.id);
    if (idx == -1) return null;
    final nextIdx = idx + deltaCol;
    if (nextIdx < 0 || nextIdx >= rowSeats.length) return null;
    return rowSeats[nextIdx];
  }

  /// Navigates forward (-1, toward stage) or backward (+1, higher tier) across rows
  /// and seamlessly crosses zone boundaries by matching horizontal X alignment.
  Seat? adjacentRowSeat(Seat current, int deltaRow) {
    final targetY = current.rect.center.dy;
    final targetX = current.rect.center.dx;
    final candidates = seats.where((s) {
      final dy = s.rect.center.dy - targetY;
      return deltaRow < 0 ? dy < -8 : dy > 8;
    }).toList();
    if (candidates.isEmpty) return null;

    // First find the nearest row Y in the requested direction.
    candidates.sort((a, b) => (a.rect.center.dy - targetY)
        .abs()
        .compareTo((b.rect.center.dy - targetY).abs()));
    final nearestRowY = candidates.first.rect.center.dy;
    final sameRow = candidates
        .where((s) => (s.rect.center.dy - nearestRowY).abs() < 12)
        .toList()
      ..sort((a, b) => (a.rect.center.dx - targetX)
          .abs()
          .compareTo((b.rect.center.dx - targetX).abs()));
    return sameRow.first;
  }

  /// Returns a prime central seat in [zone] for instant 3D zone teleporting.
  Seat showcaseSeatForZone(SeatZone zone) {
    final zoneSeats = seats.where((s) => s.zone == zone).toList()
      ..sort((a, b) {
        final aAvail = statusOf(a) == SeatStatus.available ? 1 : 0;
        final bAvail = statusOf(b) == SeatStatus.available ? 1 : 0;
        if (aAvail != bAvail) return bAvail.compareTo(aAvail);
        return sightlineOf(b).score.compareTo(sightlineOf(a).score);
      });
    return zoneSeats.first;
  }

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

  SeatGroupRecommendation? recommendGroup({
    required int count,
    SeatZone? preferredZone,
    SeatRecommendationMode mode = SeatRecommendationMode.bestView,
  }) =>
      SmartSeatFinder.findBestGroup(
        allSeats: seats,
        isAvailable: (seat) => statusOf(seat) == SeatStatus.available,
        profileOf: sightlineOf,
        count: count,
        preferredZone: preferredZone,
        mode: mode,
      );

  /// Replaces or adds a recommended group into the active selection.
  List<Seat> applyRecommendation(
    SeatGroupRecommendation recommendation, {
    bool replaceSelection = true,
  }) {
    if (_saving) return const [];
    if (replaceSelection) _selected.clear();
    final added = <Seat>[];
    for (final seat in recommendation.seats) {
      if (statusOf(seat) == SeatStatus.available) {
        _selected.add(seat.id);
        added.add(seat);
      }
    }
    if (added.isNotEmpty) {
      _focusedId = added[added.length ~/ 2].id;
      _ensureHoldWindow();
      _emitFeedback(_focusedId!, SeatFeedbackKind.selected);
      _saveDraft();
      notifyListeners();
    }
    return added;
  }

  void _ensureHoldWindow() {
    if (_selected.isEmpty) {
      _holdExpiresAt = null;
      return;
    }
    _holdExpiresAt ??= _clock().add(holdDuration);
  }

  void _emitFeedback(String seatId, SeatFeedbackKind kind) {
    _feedbackSeatId = seatId;
    _feedbackKind = kind;
    _feedbackSerial++;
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
      _write(
        BookingSnapshot(
          draft: _selected.toList(),
          tickets: tickets,
          holdExpiresAt: _holdExpiresAt,
        ),
      ).then<void>((_) {}, onError: (Object _, StackTrace __) {}),
    );
  }

  /// Releases draft seats if the 5-minute hold countdown has expired.
  bool releaseExpiredHold() {
    if (_saving || _selected.isEmpty) return false;
    final rem = remainingHold;
    if (rem == null || rem > Duration.zero) return false;
    _selected.clear();
    _focusedId = null;
    _holdExpiresAt = null;
    _saveDraft();
    notifyListeners();
    return true;
  }

  Future<LocalTicket?> confirmSelection() async {
    if (_saving || _selected.isEmpty) return null;
    _saving = true;
    notifyListeners();
    try {
      final now = _clock();
      final nextNumber = (_nextTicketSequence()).toString().padLeft(3, '0');
      final ticket = LocalTicket('OUT-$nextNumber', now, _selected, total);
      await _write(BookingSnapshot(tickets: [..._tickets, ticket]));
      _tickets.add(ticket);
      _bookedHere.addAll(ticket.seatIds);
      _selected.clear();
      _focusedId = null;
      _holdExpiresAt = null;
      return ticket;
    } finally {
      _saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  int _nextTicketSequence() {
    var highest = _tickets.length;
    for (final t in _tickets) {
      final match = RegExp(r'(\d+)$').firstMatch(t.code);
      if (match != null) {
        final parsed = int.tryParse(match.group(1)!) ?? 0;
        if (parsed > highest) highest = parsed;
      }
    }
    return highest + 1;
  }

  /// Cancels a demo ticket stored on device and returns its seats to available.
  Future<bool> cancelTicket(String code) async {
    if (_saving) return false;
    final idx = _tickets.indexWhere((t) => t.code == code);
    if (idx == -1) return false;
    _saving = true;
    notifyListeners();
    try {
      final nextTickets = List<LocalTicket>.of(_tickets)..removeAt(idx);
      await _write(
        BookingSnapshot(
          draft: _selected.toList(),
          tickets: nextTickets,
          holdExpiresAt: _holdExpiresAt,
        ),
      );
      final removed = _tickets.removeAt(idx);
      for (final id in removed.seatIds) {
        final stillOwned = _tickets.any((t) => t.seatIds.contains(id));
        if (!stillOwned) _bookedHere.remove(id);
      }
      return true;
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
    final tolerance =
        (6.0 / math.max(_scale, 0.25)).clamp(hitTolerance, maxHitTolerance);
    Seat? nearest;
    var distance = double.infinity;
    for (final seat in candidates) {
      if (!seat.rect.inflate(tolerance).contains(world)) continue;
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
    if (!matches(seat)) {
      _emitFeedback(seat.id, SeatFeedbackKind.rejected);
      viewChanges.notifyListeners();
      return TapResult.filtered;
    }
    return toggleSeatById(seat.id);
  }

  /// Selects or deselects a seat directly by ID (used by both 2D tap and 3D POV).
  TapResult toggleSeatById(String id) {
    final seat = _byId[id];
    if (seat == null) return TapResult.empty;
    if (statusOf(seat) == SeatStatus.booked) {
      _emitFeedback(seat.id, SeatFeedbackKind.rejected);
      viewChanges.notifyListeners();
      return TapResult.booked;
    }
    if (statusOf(seat) == SeatStatus.locked) {
      _emitFeedback(seat.id, SeatFeedbackKind.rejected);
      viewChanges.notifyListeners();
      return TapResult.locked;
    }
    if (_saving) return TapResult.saving;
    if (_selected.contains(seat.id)) {
      remove(seat.id);
      return TapResult.removed;
    }
    _selected.add(seat.id);
    _focusedId = seat.id;
    _ensureHoldWindow();
    _emitFeedback(seat.id, SeatFeedbackKind.selected);
    _saveDraft();
    notifyListeners();
    return TapResult.selected;
  }

  void remove(String id) {
    if (_saving || !_selected.remove(id)) return;
    if (_focusedId == id) _focusedId = null;
    if (_selected.isEmpty) _holdExpiresAt = null;
    _emitFeedback(id, SeatFeedbackKind.removed);
    _saveDraft();
    notifyListeners();
  }

  /// Restores previously removed seats (Undo support).
  void restoreSeats(Iterable<String> ids) {
    if (_saving) return;
    var changed = false;
    for (final id in ids) {
      final seat = _byId[id];
      if (seat != null && statusOf(seat) == SeatStatus.available) {
        changed = _selected.add(id) || changed;
      }
    }
    if (!changed) return;
    _ensureHoldWindow();
    _saveDraft();
    notifyListeners();
  }

  /// Clears all selected seats and returns the removed IDs so UI can offer Undo.
  List<String> clearSelection() {
    if (_saving || _selected.isEmpty) return const [];
    final removed = _selected.toList(growable: false);
    _selected.clear();
    _focusedId = null;
    _holdExpiresAt = null;
    _saveDraft();
    notifyListeners();
    return removed;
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
    _emitFeedback(id, SeatFeedbackKind.focused);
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
