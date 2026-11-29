// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/booking_store.dart';
import '../data/seat.dart';
import '../state/map_controller.dart';
import 'app_theme.dart';

Future<void> showTickets(BuildContext context, MapController map) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => _TicketWallet(map: map)),
    );

Future<void> reviewBooking(BuildContext context, MapController map) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => _ReviewBooking(map: map)),
    );

class _ReviewBooking extends StatefulWidget {
  const _ReviewBooking({required this.map});
  final MapController map;

  @override
  State<_ReviewBooking> createState() => _ReviewBookingState();
}

class _ReviewBookingState extends State<_ReviewBooking> {
  bool _submitting = false;
  bool _failed = false;

  Future<void> _confirm() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _failed = false;
    });
    LocalTicket? ticket;
    try {
      ticket = await widget.map.confirmSelection();
    } catch (_) {
      if (mounted) {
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
    Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute(
        builder: (_) => _TicketWallet(map: map, newTicket: ticket),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final map = widget.map;
    final seats = map.selectedSeats;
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
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(
                  itemCount: seats.length,
                  itemBuilder: (_, index) {
                    final seat = seats[index];
                    return ListTile(
                      dense: true,
                      title: Text(seat.id,
                          style: monoStyle.copyWith(fontSize: 14)),
                      subtitle: Text(seat.zone.label),
                      trailing: Text(money(seat.price), style: monoStyle),
                    );
                  },
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Divider(height: 1),
                      ListTile(
                        title: const Text('Tổng giá vé mẫu'),
                        trailing: Text(money(map.total),
                            style: monoStyle.copyWith(fontSize: 15)),
                      ),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(0, 12, 0, 18),
                        child: Text(
                            'Vé mẫu được lưu trên thiết bị. Không thu tiền và không dùng để vào cửa.'),
                      ),
                      if (_failed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            'Chưa lưu được vé. Các vị trí vẫn được giữ để bạn thử lại.',
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.error),
                          ),
                        ),
                      FilledButton(
                        key: const Key('confirm-booking'),
                        onPressed: _submitting ? null : _confirm,
                        child:
                            Text(_submitting ? 'Đang lưu…' : 'Xác nhận vé mẫu'),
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

class _TicketWallet extends StatelessWidget {
  const _TicketWallet({required this.map, this.newTicket});
  final MapController map;
  final LocalTicket? newTicket;
  static final _dateFormat = DateFormat('dd.MM.yyyy HH:mm');

  @override
  Widget build(BuildContext context) {
    final tickets = map.tickets.reversed.toList();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
          title: const Text('Vé của tôi'),
          backgroundColor: AppColors.background),
      body: SafeArea(
        child: tickets.isEmpty
            ? const Center(child: Text('Chưa có vé nào trên thiết bị.'))
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: tickets.length,
                // A receipt never keeps state outside the visible sliver.
                addAutomaticKeepAlives: false,
                separatorBuilder: (_, __) => const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  final ticket = tickets[index];
                  return Container(
                    key: ValueKey(ticket.code),
                    decoration: BoxDecoration(
                      color: AppColors.paper,
                      border: Border.all(color: AppColors.ink),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (ticket == newTicket)
                          const ColoredBox(
                            color: AppColors.primary,
                            child: Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 8),
                              child: Text('ĐÃ LƯU TRÊN THIẾT BỊ',
                                  style: monoStyle),
                            ),
                          ),
                        const _TicketHeader(),
                        const SizedBox(
                            height: 15,
                            child: CustomPaint(painter: TicketPerforation())),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 15),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                      child: Text(ticket.code,
                                          style: monoStyle.copyWith(
                                              fontSize: 18))),
                                  Text(money(ticket.total), style: monoStyle),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                children: [
                                  for (final id in ticket.seatIds)
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                          border: Border.all(
                                              color: AppColors.line)),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 7, vertical: 5),
                                        child: Text(id, style: monoStyle),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Vé mẫu · ${_dateFormat.format(ticket.createdAt.toLocal())}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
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
              Text('12.12.2026 / 18:30',
                  style: TextStyle(
                      color: AppColors.primary,
                      fontFamily: 'IBM Plex Mono',
                      fontSize: 12)),
              SizedBox(height: 4),
              Text('Đêm ngoài tần số',
                  style: TextStyle(
                      color: AppColors.paper,
                      fontSize: 27,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1)),
              SizedBox(height: 4),
              Text('Sân vận động Thống Nhất',
                  style: TextStyle(color: AppColors.paper, fontSize: 12)),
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
