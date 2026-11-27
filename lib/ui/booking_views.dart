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

Future<void> reviewBooking(BuildContext context, MapController map) async {
  final approved = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => _ReviewBooking(map: map)),
  );
  if (approved != true || !context.mounted) return;
  try {
    final ticket = await map.confirmSelection();
    if (ticket != null && context.mounted) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
            builder: (_) => _TicketWallet(map: map, newTicket: ticket)),
      );
    }
  } catch (_) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content:
          Text('Chưa lưu được vé. Các vị trí vẫn được giữ để bạn thử lại.'),
    ));
  }
}

class _ReviewBooking extends StatelessWidget {
  const _ReviewBooking({required this.map});
  final MapController map;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
            title: const Text('Kiểm tra lựa chọn'),
            backgroundColor: AppColors.background),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const _TicketHeader(),
              const Divider(height: 1),
              for (final seat in map.selectedSeats)
                ListTile(
                  dense: true,
                  title: Text(seat.id, style: monoStyle.copyWith(fontSize: 14)),
                  subtitle: Text(seat.zone.label),
                  trailing: Text(money(seat.price), style: monoStyle),
                ),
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
              FilledButton(
                key: const Key('confirm-booking'),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Xác nhận vé mẫu'),
              ),
            ],
          ),
        ),
      );
}

class _TicketWallet extends StatelessWidget {
  const _TicketWallet({required this.map, this.newTicket});
  final MapController map;
  final LocalTicket? newTicket;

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
                                'Vé mẫu · ${DateFormat('dd.MM.yyyy HH:mm').format(ticket.createdAt.toLocal())}',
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
    for (double x = 10; x < size.width - 10; x += 7) {
      canvas.drawLine(Offset(x, middle), Offset(x + 3, middle), dash);
    }
    final punch = Paint()..color = notch;
    canvas.drawCircle(Offset(0, middle), 6, punch);
    canvas.drawCircle(Offset(size.width, middle), 6, punch);
  }

  @override
  bool shouldRepaint(TicketPerforation oldDelegate) =>
      ink != oldDelegate.ink || notch != oldDelegate.notch;
}
