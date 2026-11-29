// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/booking_store.dart';
import 'state/map_controller.dart';
import 'ui/app_theme.dart';
import 'ui/concert_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(EncoreApp(store: DeviceBookingStore()));
}

class EncoreApp extends StatefulWidget {
  const EncoreApp({super.key, this.store});
  final BookingStore? store;

  @override
  State<EncoreApp> createState() => _EncoreAppState();
}

class _EncoreAppState extends State<EncoreApp> {
  late Future<MapController> _startup = _load();
  MapController? _map;

  Future<MapController> _load() async {
    final saved = await widget.store?.read() ?? const BookingSnapshot();
    final map = MapController(store: widget.store, saved: saved);
    if (!mounted) {
      map.dispose();
    } else {
      _map = map;
    }
    return map;
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Encore · Đêm ngoài tần số',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        scrollBehavior: const EncoreScrollBehavior(),
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi'), Locale('en')],
        // ignore: deprecated_member_use
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: FutureBuilder<MapController>(
          future: _startup,
          builder: (context, snapshot) {
            if (snapshot.hasData) {
              return ConcertScreen(controller: snapshot.requireData);
            }
            return Scaffold(
              body: Center(
                child: snapshot.hasError
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Chưa đọc được vé trên thiết bị.'),
                          TextButton(
                            onPressed: () => setState(() => _startup = _load()),
                            child: const Text('Thử lại'),
                          ),
                        ],
                      )
                    : const CircularProgressIndicator(),
              ),
            );
          },
        ),
      );

  @override
  void dispose() {
    _map?.dispose();
    super.dispose();
  }
}
