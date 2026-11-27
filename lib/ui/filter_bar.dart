// Keep the public Material API compatible with Flutter versions before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../data/seat.dart';
import '../state/map_controller.dart';
import 'app_theme.dart';

class FilterBar extends StatelessWidget {
  const FilterBar({super.key, required this.controller, required this.onFocus});
  final MapController controller;
  final ValueChanged<Seat> onFocus;

  Future<void> _showSearch(BuildContext context) async {
    final seat = await Navigator.of(context).push<Seat>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          body: SafeArea(child: _SeatSearch(controller: controller)),
        ),
      ),
    );
    if (seat != null && context.mounted) onFocus(seat);
  }

  void _showFilters(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paper,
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
                        'Lọc sơ đồ',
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
        height: 50,
        child: Row(
          children: [
            Expanded(
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(left: 16, right: 4),
                children: [
                  for (final zone in SeatZone.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: FilterChip(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                        avatarBoxConstraints:
                            const BoxConstraints.tightFor(width: 8, height: 8),
                        label: Text(zone.label),
                        avatar: SizedBox(
                            width: 8,
                            height: 8,
                            child: ColoredBox(color: AppColors.zone(zone))),
                        selected: controller.zones.contains(zone),
                        onSelected: (_) => controller.toggleZone(zone),
                      ),
                    ),
                  for (final status in controller.statuses)
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: InputChip(
                        label: Text(status.label),
                        selected: true,
                        onDeleted: () => controller.toggleStatus(status),
                      ),
                    ),
                  if (controller.hasFilters)
                    TextButton(
                        onPressed: controller.clearFilters,
                        child: const Text('Xóa lọc')),
                ],
              ),
            ),
            IconButton(
              key: const Key('open-filters'),
              tooltip: 'Bộ lọc',
              onPressed: () => _showFilters(context),
              icon: Badge(
                  isLabelVisible: controller.statuses.isNotEmpty,
                  child: const Icon(Icons.tune, size: 21)),
            ),
            IconButton(
              key: const Key('open-search'),
              tooltip: 'Tìm theo mã vị trí',
              onPressed: () => _showSearch(context),
              icon: const Icon(Icons.search, size: 22),
            ),
            const SizedBox(width: 7),
          ],
        ),
      );
}

class _SeatSearch extends StatefulWidget {
  const _SeatSearch({required this.controller});
  final MapController controller;

  @override
  State<_SeatSearch> createState() => _SeatSearchState();
}

class _SeatSearchState extends State<_SeatSearch> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final map = widget.controller;
    final results = map.searchByCode(_query);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                  child: Text('Tìm vị trí',
                      style: TextStyle(
                          fontSize: 22, fontWeight: FontWeight.w800))),
              IconButton(
                onPressed: () => Navigator.pop(context),
                tooltip: 'Đóng tìm kiếm',
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          TextField(
            key: const Key('seat-search-input'),
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            onChanged: (value) => setState(() => _query = value),
            decoration: const InputDecoration(
              hintText: 'Ví dụ VP-A03 hoặc A03',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          if (results.isEmpty)
            Flexible(
                child: SingleChildScrollView(
                    child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(_query.trim().isEmpty
                  ? 'Nhập mã in trên sơ đồ hoặc vé.'
                  : 'Không tìm thấy mã này.'),
            )))
          else
            Expanded(
              child: ListView.builder(
                itemCount: results.length,
                itemBuilder: (context, i) {
                  final seat = results[i];
                  final status = map.isSelected(seat)
                      ? 'Đang chọn'
                      : map.statusOf(seat).label;
                  return ListTile(
                    key: ValueKey('search-${seat.id}'),
                    contentPadding: EdgeInsets.zero,
                    title:
                        Text(seat.id, style: monoStyle.copyWith(fontSize: 14)),
                    subtitle: Text(
                        '${seat.zone.label} · $status${map.matches(seat) ? '' : ' · Ngoài bộ lọc'}'),
                    trailing: const Icon(Icons.center_focus_strong, size: 19),
                    onTap: () => Navigator.pop(context, seat),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
