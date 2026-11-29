// Keep the public Material API compatible with Flutter versions before 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/seat.dart';
import '../data/sightline.dart';
import '../state/map_controller.dart';
import 'app_theme.dart';

class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.controller,
    required this.onFocus,
    this.onOpen3D,
  });

  final MapController controller;
  final ValueChanged<Seat> onFocus;
  final ValueChanged<Seat>? onOpen3D;

  Future<void> _showSearch(BuildContext context) async {
    final result = await Navigator.of(context).push<({Seat seat, bool open3D})>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          body: SafeArea(
            child: _SeatSearch(
              controller: controller,
              allow3D: onOpen3D != null,
            ),
          ),
        ),
      ),
    );
    if (result == null || !context.mounted) return;
    if (result.open3D && onOpen3D != null) {
      onOpen3D!(result.seat);
    } else {
      onFocus(result.seat);
    }
  }

  void _showSmartFinder(BuildContext context) {
    HapticFeedback.selectionClick();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.paper,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: _SmartFinderSheet(
          controller: controller,
          onApply: (seats) {
            if (seats.isNotEmpty) onFocus(seats[seats.length ~/ 2]);
          },
          onPreview3D: onOpen3D,
        ),
      ),
    );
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
                  runSpacing: 6,
                  children: [
                    for (final zone in SeatZone.values)
                      FilterChip(
                        label: Text(
                          '${zone.label} (${controller.availableCountIn(zone)})',
                        ),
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
                  runSpacing: 6,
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
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, maxHeight: 58),
        child: SizedBox(
          height: 50,
          child: Row(
            children: [
              Expanded(
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(left: 12, right: 2),
                  children: [
                    for (final zone in SeatZone.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: FilterChip(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          labelPadding:
                              const EdgeInsets.symmetric(horizontal: 3),
                          avatarBoxConstraints: const BoxConstraints.tightFor(
                            width: 7,
                            height: 7,
                          ),
                          label: Text(
                            zone.label,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          avatar: SizedBox(
                            width: 7,
                            height: 7,
                            child: ColoredBox(color: AppColors.zone(zone)),
                          ),
                          selected: controller.zones.contains(zone),
                          onSelected: (_) {
                            HapticFeedback.selectionClick();
                            controller.toggleZone(zone);
                          },
                        ),
                      ),
                    for (final status in controller.statuses)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: InputChip(
                          visualDensity: VisualDensity.compact,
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
              ),
              IconButton(
                key: const Key('open-smart-finder'),
                tooltip: 'Gợi ý nhóm ghế đẹp',
                visualDensity: VisualDensity.compact,
                constraints:
                    const BoxConstraints.tightFor(width: 36, height: 42),
                padding: EdgeInsets.zero,
                onPressed: () => _showSmartFinder(context),
                icon: const Icon(Icons.auto_awesome_rounded, size: 19),
              ),
              IconButton(
                key: const Key('open-filters'),
                tooltip: 'Bộ lọc',
                visualDensity: VisualDensity.compact,
                constraints:
                    const BoxConstraints.tightFor(width: 36, height: 42),
                padding: EdgeInsets.zero,
                onPressed: () => _showFilters(context),
                icon: Badge(
                  isLabelVisible: controller.statuses.isNotEmpty,
                  child: const Icon(Icons.tune, size: 20),
                ),
              ),
              IconButton(
                key: const Key('open-search'),
                tooltip: 'Tìm theo mã vị trí',
                visualDensity: VisualDensity.compact,
                constraints:
                    const BoxConstraints.tightFor(width: 36, height: 42),
                padding: EdgeInsets.zero,
                onPressed: () => _showSearch(context),
                icon: const Icon(Icons.search, size: 21),
              ),
              const SizedBox(width: 6),
            ],
          ),
        ),
      );
}

class _SmartFinderSheet extends StatefulWidget {
  const _SmartFinderSheet({
    required this.controller,
    required this.onApply,
    this.onPreview3D,
  });

  final MapController controller;
  final ValueChanged<List<Seat>> onApply;
  final ValueChanged<Seat>? onPreview3D;

  @override
  State<_SmartFinderSheet> createState() => _SmartFinderSheetState();
}

class _SmartFinderSheetState extends State<_SmartFinderSheet> {
  int _count = 2;
  SeatZone? _zone;
  SeatRecommendationMode _mode = SeatRecommendationMode.bestView;

  @override
  Widget build(BuildContext context) {
    final rec = widget.controller.recommendGroup(
      count: _count,
      preferredZone: _zone,
      mode: _mode,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, size: 19),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Gợi ý chỗ ngồi liền kề',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontSize: 19,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          const Text(
            'Tự động tìm cụm ghế còn trống cùng hàng, không cắt ngang lối đi.',
            style: TextStyle(fontSize: 11.5, color: AppColors.muted),
          ),
          const SizedBox(height: 11),
          const Text(
            'Số người',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var n = 1; n <= 6; n++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      key: ValueKey('group-count-$n'),
                      visualDensity: VisualDensity.compact,
                      label: Text('$n ghế'),
                      selected: _count == n,
                      onSelected: (_) {
                        HapticFeedback.selectionClick();
                        setState(() => _count = n);
                      },
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Khu vực',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    visualDensity: VisualDensity.compact,
                    label: const Text('Tất cả'),
                    selected: _zone == null,
                    onSelected: (_) => setState(() => _zone = null),
                  ),
                ),
                for (final z in SeatZone.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(z.label),
                      selected: _zone == z,
                      onSelected: (_) => setState(() => _zone = z),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Ưu tiên',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final m in SeatRecommendationMode.values)
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(m.label),
                  selected: _mode == m,
                  onSelected: (_) => setState(() => _mode = m),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (rec == null)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.background,
                border: Border.all(color: AppColors.line),
              ),
              child: const Text(
                'Không tìm thấy đủ ghế trống liền kề theo điều kiện này. Hãy thử giảm số ghế hoặc chọn "Tất cả".',
                style: TextStyle(fontSize: 12.5),
              ),
            )
          else ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.ink,
                border: Border.all(color: AppColors.ink),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        color: AppColors.primary,
                        child: Text(
                          'TẦM NHÌN ${rec.averageScore}/100',
                          style: monoStyle.copyWith(
                            color: AppColors.ink,
                            fontWeight: FontWeight.w700,
                            fontSize: 10.5,
                          ),
                        ),
                      ),
                      Text(
                        money(rec.totalPrice),
                        style: monoStyle.copyWith(
                          color: AppColors.paper,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final s in rec.seats)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.primary),
                          ),
                          child: Text(
                            s.id,
                            style: monoStyle.copyWith(
                              color: AppColors.paper,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (widget.onPreview3D != null) ...[
                  OutlinedButton(
                    key: const Key('smart-preview-3d'),
                    onPressed: () {
                      final mid = rec.seats[rec.seats.length ~/ 2];
                      Navigator.pop(context);
                      widget.onPreview3D!(mid);
                    },
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.view_in_ar_rounded, size: 17),
                        SizedBox(width: 5),
                        Text('3D'),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton(
                    key: const Key('apply-smart-group'),
                    onPressed: () {
                      HapticFeedback.mediumImpact();
                      final added = widget.controller.applyRecommendation(rec);
                      Navigator.pop(context);
                      widget.onApply(added);
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check_rounded, size: 18),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Chọn ngay ${rec.seats.length} ghế',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SeatSearch extends StatefulWidget {
  const _SeatSearch({required this.controller, required this.allow3D});
  final MapController controller;
  final bool allow3D;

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
                child: Text(
                  'Tìm vị trí',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
              ),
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
                  child: Text(
                    _query.trim().isEmpty
                        ? 'Nhập mã in trên sơ đồ hoặc vé.'
                        : 'Không tìm thấy mã này.',
                  ),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                itemCount: results.length,
                itemBuilder: (context, i) {
                  final seat = results[i];
                  final status = map.isSelected(seat)
                      ? 'Đang chọn'
                      : map.statusOf(seat).label;
                  final score = map.sightlineOf(seat).score;
                  return ListTile(
                    key: ValueKey('search-${seat.id}'),
                    contentPadding: EdgeInsets.zero,
                    title: Row(
                      children: [
                        Text(seat.id, style: monoStyle.copyWith(fontSize: 14)),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          color: AppColors.background,
                          child: Text(
                            '$score/100',
                            style: monoStyle.copyWith(
                              fontSize: 10,
                              color: AppColors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    subtitle: Text(
                      '${seat.zone.label} · $status${map.matches(seat) ? '' : ' · Ngoài bộ lọc'}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.allow3D)
                          IconButton(
                            tooltip: 'Xem góc nhìn 3D',
                            icon:
                                const Icon(Icons.view_in_ar_rounded, size: 19),
                            onPressed: () => Navigator.pop(
                              context,
                              (seat: seat, open3D: true),
                            ),
                          ),
                        const Icon(Icons.center_focus_strong, size: 19),
                      ],
                    ),
                    onTap: () => Navigator.pop(
                      context,
                      (seat: seat, open3D: false),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
