// Keep the public Material API compatible with Flutter versions before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/seat.dart';
import 'app_theme.dart';

class Legend extends StatefulWidget {
  const Legend({super.key});
  @override
  State<Legend> createState() => _LegendState();
}

class _LegendState extends State<Legend> {
  bool _expanded = false;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Chạm để chọn · Kéo để di chuyển',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                TextButton.icon(
                  key: const Key('legend-toggle'),
                  onPressed: () => setState(() => _expanded = !_expanded),
                  icon: Icon(
                    _expanded ? Icons.keyboard_arrow_up : Icons.info_outline,
                    size: 16,
                  ),
                  label:
                      const Text('Chú thích', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            if (_expanded)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 10,
                  children: [
                    for (final zone in SeatZone.values)
                      _item(AppColors.zone(zone), zone.label),
                    _item(
                      AppColors.zone(SeatZone.standard),
                      'Còn trống',
                      Icons.remove,
                    ),
                    _item(AppColors.selected, 'Đang chọn', Icons.check),
                    _item(AppColors.booked, 'Đã đặt', Icons.circle),
                    _item(AppColors.locked, 'Tạm khóa', Icons.close),
                    const Text(
                      'Standing: vị trí đứng đánh số',
                      style: TextStyle(fontSize: 11, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );

  Widget _item(Color color, String label, [IconData? icon]) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
            child: icon == null
                ? null
                : Icon(
                    icon,
                    size: icon == Icons.circle ? 6 : 12,
                    color: color == AppColors.locked
                        ? AppColors.muted
                        : Colors.white,
                  ),
          ),
          const SizedBox(width: 5),
          Text(label,
              style: const TextStyle(fontSize: 11, color: AppColors.muted)),
        ],
      );
}
