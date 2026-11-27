// Keep the public Material API compatible with Flutter versions before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/seat.dart';
import '../state/map_controller.dart';
import 'app_theme.dart';
import 'booking_views.dart';

class SeatBottomSheet extends StatefulWidget {
  const SeatBottomSheet({
    super.key,
    required this.controller,
    required this.onFocus,
    this.sidePanel = false,
  });
  static const collapsedHeight = 78.0;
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
            snapSizes: [min, max],
            builder: (context, scroll) => _content(
              scroll,
              onToggle: () {
                final target = _sheet.size > min + .05 ? min : max;
                if (target == min && scroll.hasClients) scroll.jumpTo(0);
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
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('VỊ TRÍ CỦA BẠN',
                                  style: monoStyle.copyWith(
                                      color: AppColors.primary)),
                              const SizedBox(height: 5),
                              Text(
                                '${seats.length} vị trí đã chọn',
                                key: const Key('selection-count'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: AppColors.paper,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              money(c.total),
                              key: const Key('selection-total'),
                              style: monoStyle.copyWith(
                                  fontSize: 18, color: AppColors.paper),
                            ),
                          ),
                        ),
                        if (!sidePanel) ...[
                          const SizedBox(width: 9),
                          const Icon(Icons.unfold_more,
                              size: 20, color: AppColors.primary),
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
                height: 12, child: CustomPaint(painter: TicketPerforation())),
          ),
          if (seats.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                    'Chạm một vị trí còn trống trên sơ đồ để thêm vào đây.'),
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
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.muted,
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
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(15, 7, 15, 17),
                child: FilledButton.icon(
                  key: const Key('review-booking'),
                  onPressed: c.saving ? null : () => reviewBooking(context, c),
                  label: Text(c.saving ? 'Đang lưu' : 'Kiểm tra vé mẫu'),
                  icon: const Icon(Icons.arrow_forward, size: 17),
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
