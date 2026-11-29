// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';

class EventPoster extends StatelessWidget {
  const EventPoster({
    super.key,
    required this.compact,
    required this.onTickets,
    this.tight = false,
    this.ticketCount = 0,
  });

  final bool compact;
  final bool tight;
  final VoidCallback onTickets;
  final int ticketCount;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
        child: Column(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minHeight: compact ? 38 : 42),
              child: Row(
                children: [
                  const Icon(Icons.multitrack_audio, size: 23),
                  const SizedBox(width: 5),
                  const Expanded(
                    child: Text(
                      'encore.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1.7,
                      ),
                    ),
                  ),
                  if (compact)
                    const Flexible(
                      child: Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Text(
                          'Đêm ngoài tần số',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  TextButton.icon(
                    key: const Key('open-tickets'),
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                    ),
                    onPressed: onTickets,
                    icon: Badge(
                      isLabelVisible: ticketCount > 0,
                      label: Text('$ticketCount'),
                      backgroundColor: AppColors.primary,
                      textColor: AppColors.ink,
                      child: const Icon(
                        Icons.confirmation_number_outlined,
                        size: 17,
                      ),
                    ),
                    label: const Text('Vé của tôi'),
                  ),
                ],
              ),
            ),
            if (!compact)
              Semantics(
                header: true,
                child: LayoutBuilder(builder: (context, bounds) {
                  final wide = bounds.maxWidth > 570;
                  return Container(
                    height: wide ? 142 : (tight ? 110 : 128),
                    color: AppColors.ink,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: Image.asset(
                            'assets/art/stage-grain.jpg',
                            width: bounds.maxWidth * (wide ? .55 : .49),
                            height: double.infinity,
                            fit: BoxFit.cover,
                            alignment: const Alignment(.55, .65),
                            excludeFromSemantics: true,
                          ),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              stops: [0, .48, .83, 1],
                              colors: [
                                AppColors.ink,
                                AppColors.ink,
                                Color(0x55171814),
                                Color(0x00171814),
                              ],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 9, 14, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '12.12.2026  /  18:30',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'IBM Plex Mono',
                                  fontSize: 11,
                                  color: AppColors.primary,
                                  letterSpacing: .45,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Expanded(
                                child: FittedBox(
                                  alignment: Alignment.centerLeft,
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    wide
                                        ? 'ĐÊM NGOÀI TẦN SỐ'
                                        : 'ĐÊM NGOÀI\nTẦN SỐ',
                                    style: TextStyle(
                                      fontSize: wide ? 54 : (tight ? 31 : 36),
                                      height: 1.04,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -2.1,
                                      color: AppColors.paper,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                              const Text(
                                'SÂN VẬN ĐỘNG THỐNG NHẤT',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1.15,
                                  color: AppColors.paper,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            if (compact) const Divider(height: 1),
          ],
        ),
      );
}

const encoreSystemStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.dark,
  statusBarBrightness: Brightness.light,
  systemNavigationBarColor: AppColors.ink,
  systemNavigationBarIconBrightness: Brightness.light,
);
