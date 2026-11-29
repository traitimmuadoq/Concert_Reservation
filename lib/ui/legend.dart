// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/seat.dart';
import '../state/map_controller.dart';
import 'app_theme.dart';

class Legend extends StatefulWidget {
  const Legend({super.key, required this.controller});
  final MapController controller;

  @override
  State<Legend> createState() => _LegendState();
}

class _LegendState extends State<Legend> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final content = _expanded
        ? Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Visual state symbols.
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _item(
                      AppColors.zone(SeatZone.standard),
                      'Còn trống',
                    ),
                    _item(
                      AppColors.selected,
                      'Đang chọn',
                      Icons.check,
                    ),
                    _item(AppColors.booked, 'Đã đặt', Icons.circle),
                    _item(AppColors.locked, 'Tạm khóa', Icons.close),
                  ],
                ),
                const SizedBox(height: 6),
                // Zone breakdown with live availability counts.
                Wrap(
                  spacing: 12,
                  runSpacing: 5,
                  children: [
                    for (final zone in SeatZone.values)
                      _item(
                        AppColors.zone(zone),
                        '${zone.label}${zone == SeatZone.standing ? ' (đứng)' : ''} · còn ${c.availableCountIn(zone)}/${c.totalCountIn(zone)}',
                      ),
                  ],
                ),
                if (c.showHeatmap) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      _item(const Color(0xFF2FA86E), 'Tầm nhìn vàng (90+)'),
                      _item(const Color(0xFFD6A832), 'Cân bằng (75–89)'),
                      _item(const Color(0xFFC4513A), 'Góc rộng (<75)'),
                    ],
                  ),
                ],
              ],
            ),
          )
        : const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          const Divider(height: 1),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 9,
                  children: [
                    Text(
                      c.showHeatmap ? 'BẢN ĐỒ TẦM NHÌN' : 'SƠ ĐỒ CHỖ',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      c.hasFilters
                          ? '${c.matchingCount} phù hợp'
                          : '${c.seats.length} vị trí',
                      style: monoStyle.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                key: const Key('legend-toggle'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                ),
                onPressed: () => setState(() => _expanded = !_expanded),
                icon: Icon(_expanded ? Icons.remove : Icons.add, size: 15),
                label: const Text('Chú thích', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
          if (reduceMotion)
            content
          else
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: content,
            ),
        ],
      ),
    );
  }

  Widget _item(Color fill, String label, [IconData? icon]) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 14,
            width: 14,
            decoration: BoxDecoration(
              color: fill,
              border: Border.all(color: AppColors.ink, width: .5),
            ),
            child: icon == null
                ? null
                : Icon(icon, size: icon == Icons.circle ? 6 : 10),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11),
            ),
          ),
        ],
      );
}
