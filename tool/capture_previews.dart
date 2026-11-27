import 'dart:io';
import 'dart:ui' as ui;
// Keep compatible with the public Material API before Flutter 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:encore_seat_map/data/seat.dart';
import 'package:encore_seat_map/state/map_controller.dart';
import 'package:encore_seat_map/ui/app_theme.dart';
import 'package:encore_seat_map/ui/concert_screen.dart';

/// Optional visual QA helper: flutter test tool/capture_previews.dart
/// Uses real SDK fonts rather than the test runner's square Ahem font.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('capture portrait and landscape previews', (tester) async {
    final sdk = Platform.environment['FLUTTER_ROOT'];
    if (sdk == null)
      throw StateError('Set FLUTTER_ROOT to the Flutter SDK path.');
    for (final entry in {
      'Roboto': 'Roboto-Regular.ttf',
      'Ahem': 'Roboto-Regular.ttf',
      'MaterialIcons': 'MaterialIcons-Regular.otf'
    }.entries) {
      final bytes =
          File('$sdk/bin/cache/artifacts/material_fonts/${entry.value}')
              .readAsBytesSync();
      await (FontLoader(entry.key)
            ..addFont(Future.value(ByteData.sublistView(bytes))))
          .load();
    }
    final beVietnam = FontLoader('Be Vietnam Pro');
    for (final weight in ['Regular', 'SemiBold', 'ExtraBold', 'Black']) {
      final data =
          File('assets/fonts/BeVietnamPro-$weight.ttf').readAsBytesSync();
      beVietnam.addFont(Future.value(ByteData.sublistView(data)));
    }
    await beVietnam.load();
    final plex = File('assets/fonts/IBMPlexMono-Medium.ttf').readAsBytesSync();
    await (FontLoader('IBM Plex Mono')
          ..addFont(Future.value(ByteData.sublistView(plex))))
        .load();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 892);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final map = MapController();
    final boundary = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
        key: boundary,
        child: MaterialApp(
            theme: buildTheme(),
            debugShowCheckedModeBanner: false,
            home: ConcertScreen(controller: map))));
    await tester.pumpAndSettle();
    for (final seat in map.seats
        .where(
            (s) => s.zone == SeatZone.vip && s.status == SeatStatus.available)
        .take(3)) {
      map.tap(map.worldToScreen(seat.rect.center));
    }
    await tester.pumpAndSettle();
    Future<void> capture(String name) async {
      final render =
          boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('docs/screenshots/$name.png');
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    }

    await tester.runAsync(() => capture('portrait'));
    await tester.tap(find.byKey(const Key('sheet-summary')));
    await tester.pumpAndSettle();
    await tester.runAsync(() => capture('selection'));
    tester.view.physicalSize = const Size(892, 412);
    await tester.pumpAndSettle();
    await tester.runAsync(() => capture('landscape'));
    await tester.pumpWidget(const SizedBox());
    map.dispose();
    expect(tester.takeException(), isNull);
  });
}
