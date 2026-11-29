// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Deterministic Swiss-editorial matrix code rendered on Canvas for mock tickets.
class TicketQrCode extends StatelessWidget {
  const TicketQrCode({
    super.key,
    required this.payload,
    this.size = 92,
    this.foreground = AppColors.ink,
    this.background = AppColors.paper,
  });

  final String payload;
  final double size;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Mã QR vé mẫu $payload',
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _QrPainter(
              payload: payload,
              foreground: foreground,
              background: background,
            ),
          ),
        ),
      );
}

class _QrPainter extends CustomPainter {
  _QrPainter({
    required this.payload,
    required this.foreground,
    required this.background,
  }) : _matrix = _generateMatrix(payload);

  static const _modules = 21;
  final String payload;
  final Color foreground;
  final Color background;
  final List<List<bool>> _matrix;

  static List<List<bool>> _generateMatrix(String data) {
    final grid = List.generate(_modules, (_) => List.filled(_modules, false));
    final reserved =
        List.generate(_modules, (_) => List.filled(_modules, false));

    void placeFinder(int ox, int oy) {
      for (var y = -1; y <= 7; y++) {
        for (var x = -1; x <= 7; x++) {
          final gx = ox + x;
          final gy = oy + y;
          if (gx < 0 || gx >= _modules || gy < 0 || gy >= _modules) continue;
          reserved[gy][gx] = true;
          if (x == -1 || x == 7 || y == -1 || y == 7) {
            grid[gy][gx] = false;
          } else {
            final border = x == 0 || x == 6 || y == 0 || y == 6;
            final core = x >= 2 && x <= 4 && y >= 2 && y <= 4;
            grid[gy][gx] = border || core;
          }
        }
      }
    }

    placeFinder(0, 0);
    placeFinder(_modules - 7, 0);
    placeFinder(0, _modules - 7);

    // Timing strips.
    for (var i = 8; i < _modules - 8; i++) {
      reserved[6][i] = true;
      reserved[i][6] = true;
      grid[6][i] = i.isEven;
      grid[i][6] = i.isEven;
    }

    // Small center-bottom alignment beacon.
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        final gx = 14 + dx;
        final gy = 14 + dy;
        reserved[gy][gx] = true;
        grid[gy][gx] = dx.abs() == 1 || dy.abs() == 1 || (dx == 0 && dy == 0);
      }
    }

    // FNV-1a seeded deterministic stream from payload bytes.
    var hash = 0x811c9dc5;
    for (final unit in data.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    var state = hash == 0 ? 0x13579bdf : hash;

    for (var y = 0; y < _modules; y++) {
      for (var x = 0; x < _modules; x++) {
        if (reserved[y][x]) continue;
        // xorshift32 for crisp balanced distribution.
        state ^= (state << 13) & 0xffffffff;
        state ^= (state >> 17) & 0xffffffff;
        state ^= (state << 5) & 0xffffffff;
        final byteBit =
            (data.codeUnitAt((x * 7 + y * 13) % data.length) >> (x % 8)) & 1;
        grid[y][x] = ((state & 1) ^ byteBit) == 1;
      }
    }
    return grid;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = background;
    final fg = Paint()..color = foreground;
    canvas.drawRect(Offset.zero & size, bg);

    const quiet = 1;
    final total = _modules + quiet * 2;
    final cell = size.shortestSide / total;
    final ox = (size.width - cell * total) / 2;
    final oy = (size.height - cell * total) / 2;

    for (var y = 0; y < _modules; y++) {
      for (var x = 0; x < _modules; x++) {
        if (!_matrix[y][x]) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            ox + (x + quiet) * cell,
            oy + (y + quiet) * cell,
            cell + 0.15,
            cell + 0.15,
          ),
          fg,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter oldDelegate) =>
      oldDelegate.payload != payload ||
      oldDelegate.foreground != foreground ||
      oldDelegate.background != background;
}
