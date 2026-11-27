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
  Widget build(BuildContext context) => Padding(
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
                      const Text('SƠ ĐỒ CHỖ',
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w800)),
                      Text(
                        widget.controller.hasFilters
                            ? '${widget.controller.matchingCount} phù hợp'
                            : '${widget.controller.seats.length} vị trí',
                        style: monoStyle.copyWith(color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  key: const Key('legend-toggle'),
                  onPressed: () => setState(() => _expanded = !_expanded),
                  icon: Icon(_expanded ? Icons.remove : Icons.add, size: 15),
                  label:
                      const Text('Chú thích', style: TextStyle(fontSize: 11)),
                ),
              ],
            ),
            if (_expanded)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Wrap(
                  spacing: 13,
                  runSpacing: 7,
                  children: [
                    _item(AppColors.zone(SeatZone.standard), 'Còn trống'),
                    _item(AppColors.selected, 'Đang chọn', Icons.check),
                    _item(AppColors.booked, 'Đã đặt', Icons.circle),
                    _item(AppColors.locked, 'Tạm khóa', Icons.close),
                  ],
                ),
              ),
          ],
        ),
      );

  Widget _item(Color fill, String label, [IconData? icon]) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 15,
            width: 15,
            decoration: BoxDecoration(
                color: fill,
                border: Border.all(color: AppColors.ink, width: .5)),
            child: icon == null
                ? null
                : Icon(icon, size: icon == Icons.circle ? 6 : 11),
          ),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(fontSize: 11)),
        ],
      );
}
