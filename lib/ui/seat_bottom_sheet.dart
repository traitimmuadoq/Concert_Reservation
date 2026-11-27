// Keep the public Material API compatible with Flutter versions before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/seat.dart';
import '../state/map_controller.dart';
import 'app_theme.dart';

class SeatBottomSheet extends StatefulWidget {
  const SeatBottomSheet({
    super.key,
    required this.controller,
    required this.onFocus,
    this.sidePanel = false,
  });
  final MapController controller;
  final void Function(Seat seat) onFocus;
  final bool sidePanel;
  @override
  State<SeatBottomSheet> createState() => _SeatBottomSheetState();
}

class _SeatBottomSheetState extends State<SeatBottomSheet> {
  final _sheet = DraggableScrollableController();
  final _panelScroll = ScrollController();
  double _minimum = .22;

  @override
  Widget build(BuildContext context) {
    if (widget.sidePanel) return _content(_panelScroll, sidePanel: true);
    return LayoutBuilder(
      builder: (context, constraints) {
        final min = (104 / constraints.maxHeight).clamp(.10, .45).toDouble();
        _minimum = min;
        final max = .64;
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
            snapSizes: [min, max],
            builder: (context, scroll) => _content(
              scroll,
              onToggle: () {
                final target = _sheet.size > min + .05 ? min : max;
                _sheet.animateTo(
                  target,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _content(
    ScrollController scroll, {
    bool sidePanel = false,
    VoidCallback? onToggle,
  }) {
    final c = widget.controller;
    final seats = c.selectedSeats;
    return Material(
      color: Colors.white,
      elevation: sidePanel ? 0 : 10,
      shadowColor: Colors.black12,
      borderRadius: sidePanel
          ? BorderRadius.zero
          : const BorderRadius.vertical(top: Radius.circular(26)),
      clipBehavior: Clip.antiAlias,
      child: CustomScrollView(
        controller: scroll,
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              children: [
                if (!sidePanel)
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(top: 10, bottom: 4),
                      decoration: BoxDecoration(
                        color: AppColors.line,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                InkWell(
                  key: const Key('sheet-summary'),
                  onTap: onToggle,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      sidePanel ? 24 : 10,
                      16,
                      14,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0ECFF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.confirmation_number_outlined,
                            color: AppColors.primary,
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${seats.length} vị trí đã chọn',
                                key: const Key('selection-count'),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                seats.isEmpty
                                    ? 'Một đêm đáng nhớ đang chờ bạn'
                                    : 'Chạm một vị trí để xem trên sơ đồ',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            const Text(
                              'Tạm tính',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.muted,
                              ),
                            ),
                            Text(
                              money(c.total),
                              key: const Key('selection-total'),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        if (!sidePanel)
                          const Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Icon(
                              Icons.unfold_more_rounded,
                              size: 18,
                              color: AppColors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
              ],
            ),
          ),
          if (seats.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Column(
                  children: [
                    Icon(
                      Icons.event_seat_outlined,
                      size: 38,
                      color: AppColors.booked,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Chọn góc nhìn yêu thích',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Chạm vào vị trí còn trống trên sơ đồ.\nCác vị trí bạn chọn sẽ xuất hiện tại đây.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.muted,
                        height: 1.6,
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
              return ListTile(
                key: ValueKey('selected-${seat.id}'),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 2,
                ),
                leading: Container(
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.zone(seat.zone).withAlpha(22),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    seat.row,
                    style: TextStyle(
                      color: AppColors.zone(seat.zone),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                title: Text(
                  seat.id,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  '${seat.zone.label} · ${money(seat.price)}${visible ? '' : '\nNgoài bộ lọc hiện tại'}',
                  style: TextStyle(
                    fontSize: 11,
                    color: visible ? AppColors.muted : AppColors.primary,
                  ),
                ),
                isThreeLine: !visible,
                onTap: () {
                  if (!sidePanel && _sheet.isAttached) {
                    // Focusing after scrolling must restore the collapsed
                    // summary, rather than leave a list item at the top.
                    if (scroll.hasClients) scroll.jumpTo(0);
                    _sheet.animateTo(
                      _minimum,
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeOutCubic,
                    );
                  }
                  widget.onFocus(seat);
                },
                trailing: IconButton(
                  key: ValueKey('remove-${seat.id}'),
                  tooltip: 'Bỏ chọn ${seat.id}',
                  onPressed: () => c.remove(seat.id),
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              );
            }, childCount: seats.length),
          ),
          if (seats.isNotEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 10, 20, 24),
                child: Text(
                  'Dữ liệu mô phỏng · Chưa phát sinh đặt vé hoặc thanh toán.',
                  style: TextStyle(fontSize: 11, color: AppColors.muted),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _sheet.dispose();
    _panelScroll.dispose();
    super.dispose();
  }
}
