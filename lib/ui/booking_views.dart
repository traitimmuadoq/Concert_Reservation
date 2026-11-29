import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../data/booking_store.dart';
import '../data/seat.dart';
import '../state/map_controller.dart';
import 'app_theme.dart';
import 'qr_canvas.dart';

Future<void> showTickets(
  BuildContext context,
  MapController map, {
  ValueChanged<Seat>? onOpen3D,
}) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _TicketWallet(map: map, onOpen3D: onOpen3D),
      ),
    );

Future<void> reviewBooking(
  BuildContext context,
  MapController map, {
  ValueChanged<Seat>? onOpen3D,
}) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _ReviewBooking(map: map, onOpen3D: onOpen3D),
      ),
    );

class _ReviewBooking extends StatefulWidget {
  const _ReviewBooking({required this.map, this.onOpen3D});
  final MapController map;
  final ValueChanged<Seat>? onOpen3D;

  @override
  State<_ReviewBooking> createState() => _ReviewBookingState();
}

class _ReviewBookingState extends State<_ReviewBooking> {
  bool _submitting = false;
  bool _failed = false;

  Future<void> _confirm() async {
    if (_submitting) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _submitting = true;
      _failed = false;
    });
    LocalTicket? ticket;
    try {
      ticket = await widget.map.confirmSelection();
    } catch (_) {
      if (mounted) {
        HapticFeedback.lightImpact();
        setState(() {
          _submitting = false;
          _failed = true;
        });
      }
      return;
    }
    if (!mounted) return;
    if (ticket == null) {
      setState(() => _submitting = false);
      return;
    }
    final map = widget.map;
    final onOpen3D = widget.onOpen3D;
    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute(
        builder: (_) => _TicketWallet(
          map: map,
          newTicket: ticket,
          onOpen3D: onOpen3D,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final map = widget.map;
    final seats = map.selectedSeats;
    final hold = map.remainingHold;

    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Kiểm tra lựa chọn'),
          backgroundColor: AppColors.background,
          automaticallyImplyLeading: !_submitting,
        ),
        body: SafeArea(
          child: CustomScrollView(
            slivers: [
              const SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverToBoxAdapter(child: _TicketHeader()),
              ),
              if (hold != null)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  sliver: SliverToBoxAdapter(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      color: AppColors.primary,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.timer_outlined,
                            size: 16,
                            color: AppColors.ink,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Đang giữ chỗ · còn ${hold.inMinutes.toString().padLeft(2, '0')}:${(hold.inSeconds % 60).toString().padLeft(2, '0')}',
                              style: monoStyle.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(
                  itemCount: seats.length,
                  itemBuilder: (_, index) {
                    final seat = seats[index];
                    final sight = map.sightlineOf(seat);
                    return Container(
                      decoration: const BoxDecoration(
                        color: AppColors.paper,
                        border: Border(
                          left: BorderSide(color: AppColors.line),
                          right: BorderSide(color: AppColors.line),
                          bottom: BorderSide(color: AppColors.line),
                        ),
                      ),
                      child: ListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        horizontalTitleGap: 10,
                        leading: Container(
                          width: 8,
                          height: 28,
                          color: AppColors.zone(seat.zone),
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                seat.id,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: monoStyle.copyWith(fontSize: 14),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${sight.score}đ',
                              style: monoStyle.copyWith(
                                fontSize: 10,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                        subtitle: Text(
                          '${seat.zone.label} · ${sight.tierLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(money(seat.price), style: monoStyle),
                            if (widget.onOpen3D != null)
                              IconButton(
                                tooltip: 'Xem 3D ${seat.id}',
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints.tightFor(
                                  width: 34,
                                  height: 36,
                                ),
                                padding: EdgeInsets.zero,
                                icon: const Icon(
                                  Icons.view_in_ar_rounded,
                                  size: 18,
                                ),
                                onPressed: () => widget.onOpen3D!(seat),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 10),
                      const Divider(height: 1),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Tổng giá vé mẫu',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        trailing: Text(
                          money(map.total),
                          style: monoStyle.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(0, 8, 0, 16),
                        child: Text(
                          'Vé mẫu được in & lưu cục bộ trên thiết bị kèm mã QR minh họa. Không thu tiền và không dùng để vào cửa.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                      if (_failed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            'Chưa lưu được vé. Các vị trí vẫn được giữ để bạn thử lại.',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      FilledButton.icon(
                        key: const Key('confirm-booking'),
                        onPressed: _submitting ? null : _confirm,
                        icon: Icon(
                          _submitting
                              ? Icons.hourglass_top_rounded
                              : Icons.confirmation_number_rounded,
                          size: 18,
                        ),
                        label: Text(
                          _submitting ? 'Đang lưu…' : 'Xác nhận vé mẫu',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketWallet extends StatefulWidget {
  const _TicketWallet({required this.map, this.newTicket, this.onOpen3D});
  final MapController map;
  final LocalTicket? newTicket;
  final ValueChanged<Seat>? onOpen3D;

  @override
  State<_TicketWallet> createState() => _TicketWalletState();
}

class _TicketWalletState extends State<_TicketWallet>
    with SingleTickerProviderStateMixin {
  static final _dateFormat = DateFormat('dd.MM.yyyy HH:mm');
  static final _showDate = DateTime(2026, 12, 12, 18, 30);

  late final AnimationController _printAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
    value: widget.newTicket == null ? 1.0 : 0.0,
  );
  bool _printStarted = false;

  @override
  void initState() {
    super.initState();
    widget.map.addListener(_refresh);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_printStarted && widget.newTicket != null) {
      _printStarted = true;
      if (MediaQuery.disableAnimationsOf(context)) {
        _printAnim.value = 1.0;
      } else {
        _printAnim.forward(from: 0.0).whenComplete(() {
          if (mounted) HapticFeedback.mediumImpact();
        });
      }
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  String _countdownLabel() {
    final diff = _showDate.difference(DateTime.now());
    if (diff.isNegative) return 'Đêm diễn đang diễn ra';
    final days = diff.inDays;
    final hours = diff.inHours % 24;
    return days > 0 ? 'Còn $days ngày $hours giờ' : 'Còn $hours giờ nữa';
  }

  Future<void> _confirmCancel(LocalTicket ticket) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.paper,
        shape: const RoundedRectangleBorder(),
        title: Text('Hủy vé mẫu ${ticket.code}?'),
        content: Text(
          'Các vị trí (${ticket.seatIds.join(', ')}) sẽ trở lại trạng thái còn trống trên sơ đồ.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Giữ lại'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: AppColors.paper,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hủy vé mẫu'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;
    final ok = await widget.map.cancelTicket(ticket.code);
    if (!mounted || !ok) return;
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Đã hủy vé ${ticket.code} và trả lại vị trí.'),
        ),
      );
  }

  @override
  void dispose() {
    widget.map.removeListener(_refresh);
    _printAnim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tickets = widget.map.tickets.reversed.toList();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Vé của tôi'),
        backgroundColor: AppColors.background,
        actions: [
          if (tickets.isNotEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  color: AppColors.ink,
                  child: Text(
                    _countdownLabel(),
                    style: monoStyle.copyWith(
                      fontSize: 10,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: tickets.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Chưa có vé nào trên thiết bị.\nChọn vị trí trên sơ đồ để in vé mẫu.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: tickets.length,
                // A receipt never keeps state outside the visible sliver.
                addAutomaticKeepAlives: false,
                separatorBuilder: (_, __) => const SizedBox(height: 18),
                itemBuilder: (context, index) {
                  final ticket = tickets[index];
                  final isNew = ticket == widget.newTicket;
                  final firstSeat = ticket.seatIds.isNotEmpty
                      ? widget.map.seatById(ticket.seatIds.first)
                      : null;

                  final card = _InteractiveTicketCard(
                    key: ValueKey(ticket.code),
                    ticket: ticket,
                    isNew: isNew,
                    printAnimation: isNew ? _printAnim : null,
                    dateLabel: _dateFormat.format(ticket.createdAt.toLocal()),
                    onOpen3D: (widget.onOpen3D != null && firstSeat != null)
                        ? () => widget.onOpen3D!(firstSeat)
                        : null,
                    onCancel: widget.map.saving
                        ? null
                        : () => _confirmCancel(ticket),
                  );

                  if (!isNew) return card;

                  // Theatrical printer slot slide-out reveal for freshly issued tickets!
                  return AnimatedBuilder(
                    animation: _printAnim,
                    builder: (context, child) {
                      final t = Curves.easeOutCubic.transform(
                        (_printAnim.value / 0.72).clamp(0.0, 1.0),
                      );
                      final printing = _printAnim.value < 0.72;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (printing)
                            Container(
                              height: 10,
                              margin: const EdgeInsets.only(bottom: 4),
                              decoration: BoxDecoration(
                                color: AppColors.ink,
                                border: Border.all(color: AppColors.primary),
                              ),
                            ),
                          ClipRect(
                            child: Align(
                              alignment: Alignment.topCenter,
                              heightFactor: 0.25 + 0.75 * t,
                              child: child,
                            ),
                          ),
                        ],
                      );
                    },
                    child: card,
                  );
                },
              ),
      ),
    );
  }
}

/// Tactile boarding-pass ticket with horizontal holographic 3D tilt,
/// metallic lime foil shimmer, and crisp Canvas QR code.
/// Vertical drags pass untouched to the parent ListView (zero text stretch!).
class _InteractiveTicketCard extends StatefulWidget {
  const _InteractiveTicketCard({
    super.key,
    required this.ticket,
    required this.isNew,
    required this.dateLabel,
    this.printAnimation,
    this.onOpen3D,
    this.onCancel,
  });

  final LocalTicket ticket;
  final bool isNew;
  final String dateLabel;
  final Animation<double>? printAnimation;
  final VoidCallback? onOpen3D;
  final VoidCallback? onCancel;

  @override
  State<_InteractiveTicketCard> createState() => _InteractiveTicketCardState();
}

class _InteractiveTicketCardState extends State<_InteractiveTicketCard> {
  double _tiltY = 0.0;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final ticket = widget.ticket;
    final qrPayload =
        'ENCORE|${ticket.code}|${ticket.seatIds.join(",")}|${ticket.total}';

    final cardContent = Container(
      decoration: BoxDecoration(
        color: AppColors.paper,
        border: Border.all(color: AppColors.ink, width: 1.2),
      ),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.isNew)
                const ColoredBox(
                  color: AppColors.primary,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Row(
                      children: [
                        Icon(
                          Icons.verified_rounded,
                          size: 14,
                          color: AppColors.ink,
                        ),
                        SizedBox(width: 6),
                        Text('ĐÃ LƯU TRÊN THIẾT BỊ', style: monoStyle),
                      ],
                    ),
                  ),
                ),
              const _TicketHeader(),
              const SizedBox(
                height: 15,
                child: CustomPaint(painter: TicketPerforation()),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ticket.code,
                                style: monoStyle.copyWith(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                money(ticket.total),
                                style: monoStyle.copyWith(
                                  fontSize: 13.5,
                                  color: AppColors.ink,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (final id in ticket.seatIds)
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: AppColors.background,
                                        border: Border.all(
                                          color: AppColors.ink,
                                          width: 0.7,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 4,
                                        ),
                                        child: Text(id, style: monoStyle),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            border: Border.all(color: AppColors.line),
                            color: AppColors.paper,
                          ),
                          child: TicketQrCode(payload: qrPayload, size: 78),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Vé mẫu · ${widget.dateLabel}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        if (widget.onOpen3D != null)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                            ),
                            onPressed: widget.onOpen3D,
                            icon: const Icon(
                              Icons.view_in_ar_rounded,
                              size: 15,
                            ),
                            label: const Text(
                              'Xem 3D',
                              style: TextStyle(fontSize: 11.5),
                            ),
                          ),
                        if (widget.onCancel != null)
                          TextButton(
                            key: ValueKey('cancel-${ticket.code}'),
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.danger,
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                            ),
                            onPressed: widget.onCancel,
                            child: const Text(
                              'Hủy vé',
                              style: TextStyle(fontSize: 11.5),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Sweeping metallic lime foil sheen during ticket print or horizontal tilt.
          if (!reduceMotion &&
              (widget.printAnimation != null || _tiltY.abs() > 0.005))
            Positioned.fill(
              child: IgnorePointer(
                child: widget.printAnimation != null
                    ? AnimatedBuilder(
                        animation: widget.printAnimation!,
                        builder: (context, _) {
                          final v = widget.printAnimation!.value;
                          final shimmerActive = v > 0.45 && v < 0.99;
                          final sweep = shimmerActive
                              ? ((v - 0.45) / 0.54) * 2.4 - 1.2
                              : (_tiltY * 4.5);
                          final opacity = shimmerActive
                              ? math.sin(((v - 0.45) / 0.54) * math.pi) * 0.28
                              : (_tiltY.abs() * 1.4).clamp(0.0, 0.22);
                          if (opacity <= 0.005) return const SizedBox.shrink();
                          return _FoilSheen(sweep: sweep, opacity: opacity);
                        },
                      )
                    : _FoilSheen(
                        sweep: _tiltY * 4.5,
                        opacity: (_tiltY.abs() * 1.4).clamp(0.0, 0.22),
                      ),
              ),
            ),
        ],
      ),
    );

    if (reduceMotion) return cardContent;

    return GestureDetector(
      onHorizontalDragUpdate: (d) {
        setState(() {
          _tiltY = (_tiltY + d.delta.dx * 0.0018).clamp(-0.14, 0.14);
        });
      },
      onHorizontalDragEnd: (_) => setState(() => _tiltY = 0),
      onHorizontalDragCancel: () => setState(() => _tiltY = 0),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transformAlignment: Alignment.center,
        transform: _tiltY.abs() < 0.001
            ? Matrix4.identity()
            : (Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(_tiltY)),
        child: cardContent,
      ),
    );
  }
}

class _FoilSheen extends StatelessWidget {
  const _FoilSheen({required this.sweep, required this.opacity});
  final double sweep;
  final double opacity;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment(sweep - 0.55, -1.0),
            end: Alignment(sweep + 0.55, 1.0),
            colors: [
              Colors.transparent,
              AppColors.primary.withAlpha((opacity * 255).round()),
              Colors.white.withAlpha((opacity * 190).round()),
              Colors.transparent,
            ],
            stops: const [0.0, 0.44, 0.54, 1.0],
          ),
        ),
      );
}

class _TicketHeader extends StatelessWidget {
  const _TicketHeader();

  @override
  Widget build(BuildContext context) => const ColoredBox(
        color: AppColors.ink,
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '12.12.2026 / 18:30',
                style: TextStyle(
                  color: AppColors.primary,
                  fontFamily: 'IBM Plex Mono',
                  fontSize: 12,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Đêm ngoài tần số',
                style: TextStyle(
                  color: AppColors.paper,
                  fontSize: 27,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Sân vận động Thống Nhất',
                style: TextStyle(color: AppColors.paper, fontSize: 12),
              ),
            ],
          ),
        ),
      );
}

class TicketPerforation extends CustomPainter {
  const TicketPerforation(
      {this.ink = AppColors.line, this.notch = AppColors.background});
  final Color ink;
  final Color notch;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    final dash = Paint()..color = ink;
    final perforation = Path();
    for (double x = 10; x < size.width - 10; x += 7) {
      perforation
        ..moveTo(x, middle)
        ..lineTo(x + 3, middle);
    }
    canvas.drawPath(perforation, dash..style = PaintingStyle.stroke);
    final punch = Paint()..color = notch;
    canvas.drawCircle(Offset(0, middle), 6, punch);
    canvas.drawCircle(Offset(size.width, middle), 6, punch);
  }

  @override
  bool shouldRepaint(TicketPerforation oldDelegate) =>
      ink != oldDelegate.ink || notch != oldDelegate.notch;
}
