import 'dart:async';

// Keep the public Material API compatible with Flutter versions before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/seat.dart';
import '../state/map_controller.dart';
import 'app_theme.dart';
import 'booking_views.dart';

class SeatBottomSheet extends StatefulWidget {
  const SeatBottomSheet({
    super.key,
    required this.controller,
    required this.onFocus,
    this.onOpen3D,
    this.sidePanel = false,
  });

  static const collapsedHeight = 78.0;
  final MapController controller;
  final void Function(Seat seat) onFocus;
  final ValueChanged<Seat>? onOpen3D;
  final bool sidePanel;

  @override
  State<SeatBottomSheet> createState() => _SeatBottomSheetState();
}

class _SeatBottomSheetState extends State<SeatBottomSheet> {
  final _sheet = DraggableScrollableController();
  final _panelScroll = ScrollController();
  double _minimum = .22;
  Timer? _holdTicker;
  Timer? _undoTimer;
  List<String> _lastRemoved = const [];
  static const _settleDuration = Duration(milliseconds: 240);

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_syncHoldTimer);
    _syncHoldTimer();
  }

  @override
  void didUpdateWidget(SeatBottomSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncHoldTimer);
      widget.controller.addListener(_syncHoldTimer);
      _syncHoldTimer();
    }
  }

  void _syncHoldTimer() {
    final hasHold = widget.controller.holdExpiresAt != null;
    if (hasHold && _holdTicker == null) {
      _holdTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        final expired = widget.controller.releaseExpiredHold();
        if (expired) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                behavior: SnackBarBehavior.floating,
                margin: EdgeInsets.fromLTRB(16, 0, 16, 128),
                content: Text(
                  'Hết thời gian giữ chỗ 5 phút. Các vị trí đã được trả về sơ đồ.',
                ),
              ),
            );
        } else {
          setState(() {});
        }
      });
    } else if (!hasHold && _holdTicker != null) {
      _holdTicker?.cancel();
      _holdTicker = null;
    }
  }

  String _formatHold(Duration d) {
    final totalSec = d.inSeconds.clamp(0, 3599);
    final m = (totalSec ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _recordUndo(List<String> ids) {
    _undoTimer?.cancel();
    setState(() => _lastRemoved = ids);
    _undoTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _lastRemoved = const []);
    });
  }

  void _undoRemoval() {
    if (_lastRemoved.isEmpty) return;
    final ids = _lastRemoved;
    _undoTimer?.cancel();
    setState(() => _lastRemoved = const []);
    HapticFeedback.selectionClick();
    widget.controller.restoreSeats(ids);
  }

  void _removeWithUndo(Seat seat) {
    HapticFeedback.selectionClick();
    widget.controller.remove(seat.id);
    _recordUndo([seat.id]);
  }

  void _clearAllWithUndo() {
    HapticFeedback.lightImpact();
    final removed = widget.controller.clearSelection();
    if (removed.isEmpty) return;
    _recordUndo(removed);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.sidePanel) return _content(_panelScroll, sidePanel: true);
    return LayoutBuilder(
      builder: (context, constraints) {
        final min = (SeatBottomSheet.collapsedHeight / constraints.maxHeight)
            .clamp(.0, .58)
            .toDouble();
        _minimum = min;
        const max = .61;
        final initial =
            widget.controller.sheetExtent.clamp(min, max).toDouble();
        return NotificationListener<DraggableScrollableNotification>(
          onNotification: (notification) {
            widget.controller.sheetExtent = notification.extent;
            return false;
          },
          child: DraggableScrollableSheet(
            controller: _sheet,
            initialChildSize: initial,
            minChildSize: min,
            maxChildSize: max,
            snap: true,
            snapAnimationDuration: _settleDuration,
            shouldCloseOnMinExtent: false,
            builder: (context, scroll) => _content(
              scroll,
              onToggle: () {
                final target = _sheet.size > min + .05 ? min : max;
                _settle(scroll, target);
              },
            ),
          ),
        );
      },
    );
  }

  void _settle(ScrollController scroll, double target) {
    if (!_sheet.isAttached) return;
    if (target == _minimum && scroll.hasClients && scroll.offset != 0) {
      scroll.jumpTo(0);
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _sheet.jumpTo(target);
    } else {
      _sheet.animateTo(
        target,
        duration: _settleDuration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  Widget _content(
    ScrollController scroll, {
    bool sidePanel = false,
    VoidCallback? onToggle,
  }) {
    final c = widget.controller;
    final seats = c.selectedSeats;
    final hold = c.remainingHold;
    final urgentHold = hold != null && hold.inSeconds <= 60;

    return Material(
      color: AppColors.paper,
      clipBehavior: Clip.hardEdge,
      child: CustomScrollView(
        controller: scroll,
        slivers: [
          PinnedHeaderSliver(
            child: Material(
              color: AppColors.ink,
              child: InkWell(
                key: const Key('sheet-summary'),
                onTap: onToggle,
                child: SizedBox(
                  height: SeatBottomSheet.collapsedHeight,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: sidePanel ? 12 : 15,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'VỊ TRÍ CỦA BẠN',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: monoStyle.copyWith(
                                        fontSize: sidePanel ? 10 : 11,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ),
                                  if (hold != null) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1.5,
                                      ),
                                      color: urgentHold
                                          ? AppColors.danger
                                          : const Color(0xFF2B2D26),
                                      child: Text(
                                        _formatHold(hold),
                                        key: const Key('hold-countdown'),
                                        style: monoStyle.copyWith(
                                          fontSize: 9.5,
                                          color: urgentHold
                                              ? AppColors.paper
                                              : AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${seats.length} vị trí đã chọn',
                                key: const Key('selection-count'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.paper,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 4,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              money(c.total),
                              key: const Key('selection-total'),
                              style: monoStyle.copyWith(
                                fontSize: sidePanel ? 16 : 18,
                                color: AppColors.paper,
                              ),
                            ),
                          ),
                        ),
                        if (!sidePanel) ...[
                          const SizedBox(width: 9),
                          const Icon(
                            Icons.unfold_more,
                            size: 20,
                            color: AppColors.primary,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(
            child: SizedBox(
              height: 12,
              child: CustomPaint(painter: TicketPerforation()),
            ),
          ),
          if (_lastRemoved.isNotEmpty)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                color: AppColors.ink,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _lastRemoved.length == 1
                            ? 'Đã bỏ ${_lastRemoved.first}'
                            : 'Đã bỏ ${_lastRemoved.length} vị trí',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.paper,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('undo-remove-seat'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: _undoRemoval,
                      child: const Text(
                        'Hoàn tác',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (seats.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Chạm một vị trí còn trống trên sơ đồ để thêm vào đây, hoặc dùng nút ✨ để gợi ý chỗ đẹp.',
                ),
              ),
            ),
          if (seats.length >= 2)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 12, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Giữ chỗ 5 phút',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.muted.withAlpha(220),
                        ),
                      ),
                    ),
                    TextButton(
                      key: const Key('clear-all-selected'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      onPressed: _clearAllWithUndo,
                      child: const Text(
                        'Bỏ chọn hết',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              final seat = seats[index];
              final visible = c.matches(seat);
              final sightline = c.sightlineOf(seat);
              return ListTile(
                key: ValueKey('selected-${seat.id}'),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 2,
                ),
                horizontalTitleGap: 10,
                leading: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.zone(seat.zone).withAlpha(24),
                    border: Border.all(
                      color: AppColors.zone(seat.zone).withAlpha(80),
                    ),
                  ),
                  child: Text(
                    seat.row,
                    style: TextStyle(
                      color: AppColors.zone(seat.zone),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                title: Row(
                  children: [
                    Flexible(
                      child: Text(
                        seat.id,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      color: AppColors.background,
                      child: Text(
                        '${sightline.score}đ',
                        style: monoStyle.copyWith(
                          fontSize: 10,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
                subtitle: Text(
                  '${seat.zone.label} · ${money(seat.price)} · ${sightline.distanceMeters.toStringAsFixed(0)}m${visible ? '' : '\nNgoài bộ lọc hiện tại'}',
                  maxLines: visible ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.muted,
                  ),
                ),
                isThreeLine: !visible,
                onTap: () {
                  if (!sidePanel) _settle(scroll, _minimum);
                  widget.onFocus(seat);
                },
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.onOpen3D != null)
                      IconButton(
                        key: ValueKey('view-3d-${seat.id}'),
                        tooltip: 'Xem góc nhìn 3D từ ${seat.id}',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 36,
                          height: 40,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          widget.onOpen3D!(seat);
                        },
                        icon: const Icon(Icons.view_in_ar_rounded, size: 18),
                      ),
                    IconButton(
                      key: ValueKey('remove-${seat.id}'),
                      tooltip: 'Bỏ chọn ${seat.id}',
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints.tightFor(
                        width: 36,
                        height: 40,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: () => _removeWithUndo(seat),
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  ],
                ),
              );
            }, childCount: seats.length),
          ),
          if (seats.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(15, 10, 15, 22),
                child: Row(
                  children: [
                    if (widget.onOpen3D != null) ...[
                      OutlinedButton.icon(
                        key: const Key('sheet-open-3d'),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          widget.onOpen3D!(seats.first);
                        },
                        icon: const Icon(Icons.view_in_ar_rounded, size: 17),
                        label: const Text('Xem 3D'),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('review-booking'),
                        onPressed: c.saving
                            ? null
                            : () => reviewBooking(
                                  context,
                                  c,
                                  onOpen3D: widget.onOpen3D,
                                ),
                        label: Text(
                          c.saving ? 'Đang lưu' : 'Kiểm tra vé mẫu',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        icon: const Icon(Icons.arrow_forward, size: 17),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncHoldTimer);
    _holdTicker?.cancel();
    _undoTimer?.cancel();
    _sheet.dispose();
    _panelScroll.dispose();
    super.dispose();
  }
}
