// Keep the public Material API compatible with Flutter versions before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/seat.dart';
import '../state/map_controller.dart';
import 'app_theme.dart';

class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.controller});
  final MapController controller;

  void _showFilters(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Tìm vị trí của bạn',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    TextButton(
                      onPressed: controller.hasFilters
                          ? controller.clearFilters
                          : null,
                      child: const Text('Xóa tất cả'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Khu vực',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final zone in SeatZone.values)
                      FilterChip(
                        label: Text(zone.label),
                        selected: controller.zones.contains(zone),
                        avatar: Icon(
                          Icons.circle,
                          color: AppColors.zone(zone),
                          size: 12,
                        ),
                        onSelected: (_) => controller.toggleZone(zone),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Trạng thái',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final status in StatusFilter.values)
                      FilterChip(
                        label: Text(status.label),
                        selected: controller.statuses.contains(status),
                        onSelected: (_) => controller.toggleStatus(status),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Chọn nhiều điều kiện cùng nhóm để mở rộng kết quả. Danh sách đã chọn luôn được giữ lại.',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text('Xem ${controller.matchingCount} vị trí'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 52,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                key: const Key('open-filters'),
                avatar: const Icon(Icons.tune_rounded, size: 17),
                label: const Text('Bộ lọc'),
                onPressed: () => _showFilters(context),
              ),
            ),
            for (final zone in SeatZone.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: Text(zone.label),
                  selected: controller.zones.contains(zone),
                  onSelected: (_) => controller.toggleZone(zone),
                ),
              ),
            for (final status in controller.statuses)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: InputChip(
                  label: Text(status.label),
                  selected: true,
                  onDeleted: () => controller.toggleStatus(status),
                ),
              ),
            if (controller.hasFilters)
              TextButton(
                onPressed: controller.clearFilters,
                child: const Text('Xóa lọc'),
              ),
          ],
        ),
      );
}
