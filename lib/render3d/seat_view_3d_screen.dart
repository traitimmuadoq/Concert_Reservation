import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../data/mock_venue.dart';
import '../data/seat.dart';
import '../data/sightline.dart';
import '../state/map_controller.dart';
import '../ui/app_theme.dart';
import 'arena_painter3d.dart';
import 'camera3d.dart';

/// Opens the theatrical 3D Seat View, 360° Arena Orbit & Drone Tour screen.
Future<void> openSeatView3D(
  BuildContext context, {
  required MapController controller,
  required Seat initialSeat,
  ArenaCameraMode initialMode = ArenaCameraMode.seatPov,
}) {
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context).push<void>(
    PageRouteBuilder<void>(
      transitionDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 420),
      reverseTransitionDuration:
          reduceMotion ? Duration.zero : const Duration(milliseconds: 280),
      pageBuilder: (_, __, ___) => SeatView3DScreen(
        controller: controller,
        initialSeat: initialSeat,
        initialMode: initialMode,
      ),
      transitionsBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

class SeatView3DScreen extends StatefulWidget {
  const SeatView3DScreen({
    super.key,
    required this.controller,
    required this.initialSeat,
    this.initialMode = ArenaCameraMode.seatPov,
  });

  final MapController controller;
  final Seat initialSeat;
  final ArenaCameraMode initialMode;

  @override
  State<SeatView3DScreen> createState() => _SeatView3DScreenState();
}

class _SeatView3DScreenState extends State<SeatView3DScreen>
    with TickerProviderStateMixin {
  late Seat _activeSeat = widget.initialSeat;
  ArenaAtmosphere _atmosphere = ArenaAtmosphere.showtime;
  late ArenaCameraMode _mode = widget.initialMode;
  bool _compareMode = false;
  Seat? _compareSeat;

  // Interactive camera angles & zoom.
  late double _yaw;
  late double _pitch;
  double _fov = 64.0;

  // Synchronized look offset in Compare 2 Seats mode.
  double _compareYawOffset = 0.0;
  double _comparePitchOffset = 0.0;

  // Orbital camera state.
  double _orbitAzimuth = 0.36;
  double _orbitElevation = 0.44;
  double _orbitDistance = 54.0;

  // Guided drone flythrough progress [0..1).
  double _tourProgress = 0.0;

  // Smooth rotational inertia & arced fly-to camera transition.
  double _yawVel = 0;
  double _pitchVel = 0;
  double _startScaleFov = 64.0;
  double _startOrbitDistance = 54.0;
  Size _viewportSize = Size.zero;

  Camera3D? _flyFrom;
  Camera3D? _flyTo;
  double _flyArcLift = 0.0;
  late final AnimationController _flyAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
  )
    ..addListener(() => setState(() {}))
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _flyFrom = null;
        _flyTo = null;
        _flyArcLift = 0.0;
      }
    });

  // Target lock reticle pulse when tapping a seat directly in 3D.
  String? _reticleSeatId;
  late final AnimationController _reticleAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  )..addListener(() => setState(() {}));

  late final Ticker _ticker;
  double _phase = 0.0;
  Duration _lastTick = Duration.zero;
  bool _tickerRunning = false;

  @override
  void initState() {
    super.initState();
    _resetPovAnglesFor(_activeSeat);
    _syncCompareSeat();
    _ticker = createTicker(_onTick);
    widget.controller.addListener(_onControllerUpdate);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce && _tickerRunning) {
      _ticker.stop();
      _tickerRunning = false;
    } else if (!reduce && !_tickerRunning) {
      _lastTick = Duration.zero;
      _ticker.start();
      _tickerRunning = true;
    }
  }

  void _onControllerUpdate() {
    if (!mounted) return;
    _syncCompareSeat();
    setState(() {});
  }

  void _syncCompareSeat() {
    final selected = widget.controller.selectedSeats;
    if (selected.length < 2) {
      _compareMode = false;
      _compareSeat = null;
      return;
    }
    if (_compareSeat == null ||
        _compareSeat!.id == _activeSeat.id ||
        !selected.any((s) => s.id == _compareSeat!.id)) {
      _compareSeat = selected.firstWhere(
        (s) => s.id != _activeSeat.id,
        orElse: () => selected.first,
      );
    }
  }

  void _resetPovAnglesFor(Seat seat) {
    final look = VenueGeometry3D.lookAtStage(seat);
    _yaw = look.yaw;
    _pitch = look.pitch;
    _fov = seat.zone == SeatZone.standing ? 70.0 : 62.0;
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 0.016
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.05);
    _lastTick = elapsed;

    // Continuous stage show cycle (~9s) + cinematic drone tour loop (~22s).
    _phase = (_phase + dt / 9.0) % 1.0;
    if (_mode == ArenaCameraMode.tour && !_compareMode) {
      _tourProgress = (_tourProgress + dt / 22.0) % 1.0;
    }

    // Damped rotational inertia after flicking the camera.
    if (_yawVel.abs() > 0.0005 || _pitchVel.abs() > 0.0005) {
      if (_mode == ArenaCameraMode.seatPov) {
        _yaw = (_yaw + _yawVel * dt).clamp(-1.45, 1.45);
        _pitch = (_pitch + _pitchVel * dt).clamp(-0.48, 0.65);
      } else if (_mode == ArenaCameraMode.orbit) {
        _orbitAzimuth += _yawVel * dt;
        _orbitElevation = (_orbitElevation + _pitchVel * dt).clamp(0.16, 1.08);
      }
      final decay = math.exp(-7.5 * dt);
      _yawVel *= decay;
      _pitchVel *= decay;
    }

    if (mounted) setState(() {});
  }

  Camera3D _targetCamera() {
    if (_mode == ArenaCameraMode.tour) {
      return Camera3D.tourAt(_tourProgress, anchorSeat: _activeSeat);
    }
    if (_mode == ArenaCameraMode.orbit) {
      return Camera3D.orbit(
        target: const Vec3(0, 3.2, 16.0),
        distance: _orbitDistance,
        azimuth: _orbitAzimuth,
        elevation: _orbitElevation,
        fovDeg: 52.0,
      );
    }
    return Camera3D(
      position: VenueGeometry3D.seatEyePosition(_activeSeat),
      yaw: _yaw,
      pitch: _pitch,
      fovDeg: _fov,
    );
  }

  Camera3D _currentCamera() {
    final target = _targetCamera();
    if (_flyFrom != null && _flyTo != null && _flyAnim.isAnimating) {
      final t = Curves.easeOutCubic.transform(_flyAnim.value);
      return Camera3D.lerp(_flyFrom!, _flyTo!, t, arcLift: _flyArcLift);
    }
    return target;
  }

  void _flyToSeat(
    Seat seat, {
    bool enterPov = false,
    bool showReticle = false,
    double arcLift = 1.6,
  }) {
    final from = _currentCamera();
    final crossTier = seat.zone != _activeSeat.zone || enterPov;
    _yawVel = 0;
    _pitchVel = 0;
    _activeSeat = seat;
    if (enterPov) {
      _mode = ArenaCameraMode.seatPov;
      _compareMode = false;
    }
    _resetPovAnglesFor(seat);
    _syncCompareSeat();

    if (showReticle) {
      _reticleSeatId = seat.id;
      if (!MediaQuery.disableAnimationsOf(context)) {
        _reticleAnim.forward(from: 0.0);
      }
    }

    if (MediaQuery.disableAnimationsOf(context)) {
      _flyFrom = null;
      _flyTo = null;
      _flyArcLift = 0.0;
      setState(() {});
      return;
    }
    _flyFrom = from;
    _flyTo = _targetCamera();
    _flyArcLift = crossTier ? math.max(arcLift, 3.2) : arcLift;
    _flyAnim.forward(from: 0);
  }

  void _switchMode(ArenaCameraMode nextMode) {
    if (!_compareMode && _mode == nextMode) return;
    HapticFeedback.selectionClick();
    final from = _currentCamera();
    _yawVel = 0;
    _pitchVel = 0;
    _mode = nextMode;
    _compareMode = false;
    if (nextMode == ArenaCameraMode.seatPov) {
      _resetPovAnglesFor(_activeSeat);
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _flyFrom = null;
      _flyTo = null;
      setState(() {});
      return;
    }
    _flyFrom = from;
    _flyTo = _targetCamera();
    _flyArcLift = 2.4;
    _flyAnim.forward(from: 0);
  }

  void _resetCameraLook() {
    HapticFeedback.selectionClick();
    final from = _currentCamera();
    _yawVel = 0;
    _pitchVel = 0;
    _compareYawOffset = 0;
    _comparePitchOffset = 0;
    if (_mode == ArenaCameraMode.seatPov) {
      _resetPovAnglesFor(_activeSeat);
    } else if (_mode == ArenaCameraMode.orbit) {
      _orbitAzimuth = 0.36;
      _orbitElevation = 0.44;
      _orbitDistance = 54.0;
    } else {
      _tourProgress = 0.0;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() {});
      return;
    }
    _flyFrom = from;
    _flyTo = _targetCamera();
    _flyArcLift = 1.0;
    _flyAnim.forward(from: 0);
  }

  void _hopCol(int delta) {
    final next = widget.controller.adjacentSeat(_activeSeat, delta);
    if (next == null) {
      HapticFeedback.lightImpact();
      return;
    }
    HapticFeedback.selectionClick();
    _flyToSeat(next, arcLift: 0.4);
  }

  void _hopRow(int deltaRow) {
    final next = widget.controller.adjacentRowSeat(_activeSeat, deltaRow);
    if (next == null) {
      HapticFeedback.lightImpact();
      return;
    }
    HapticFeedback.selectionClick();
    _flyToSeat(next, arcLift: 1.4);
  }

  void _teleportToZone(SeatZone zone) {
    final target = widget.controller.showcaseSeatForZone(zone);
    HapticFeedback.selectionClick();
    _flyToSeat(target, enterPov: _mode != ArenaCameraMode.orbit, arcLift: 4.0);
  }

  void _handle3DTap(Offset localPosition) {
    if (_viewportSize.isEmpty) return;
    final cam = _currentCamera();
    final hit = cam.pickSeat(
      tapPoint: localPosition,
      viewport: _viewportSize,
      seats: widget.controller.seats,
      excludeSeatId: _mode == ArenaCameraMode.seatPov ? _activeSeat.id : null,
    );
    if (hit == null) return;
    HapticFeedback.mediumImpact();
    _flyToSeat(hit, enterPov: true, showReticle: true, arcLift: 3.4);
  }

  void _toggleSelectActive() {
    final result = widget.controller.toggleSeatById(_activeSeat.id);
    if (result == TapResult.selected || result == TapResult.removed) {
      HapticFeedback.selectionClick();
    } else {
      HapticFeedback.lightImpact();
      final msg = switch (result) {
        TapResult.booked => 'Vị trí ${_activeSeat.id} đã có người đặt.',
        TapResult.locked => 'Vị trí ${_activeSeat.id} đang tạm khóa.',
        _ => null,
      };
      if (msg != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              behavior: SnackBarBehavior.floating,
              content: Text(msg),
              duration: const Duration(seconds: 2),
            ),
          );
      }
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerUpdate);
    _ticker.dispose();
    _flyAnim.dispose();
    _reticleAnim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final map = widget.controller;
    final profile = map.sightlineOf(_activeSeat);
    final isSelected = map.isSelected(_activeSeat);
    final status = map.statusOf(_activeSeat);
    final canSelect = status == SeatStatus.available;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final selectedSeats = map.selectedSeats;
    final canCompare = selectedSeats.length >= 2 && _compareSeat != null;
    final currentCam = _currentCamera();

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        key: const Key('seat-view-3d-screen'),
        backgroundColor: const Color(0xFF07080C),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, bounds) {
              _viewportSize = bounds.biggest;
              final landscape = bounds.maxWidth > bounds.maxHeight;
              return Stack(
                children: [
                  // Main interactive 3D viewport (single POV/Orbit/Tour or synced Compare).
                  Positioned.fill(
                    child: _compareMode && canCompare
                        ? _buildCompareViewport(landscape, reduceMotion)
                        : _buildInteractiveViewport(currentCam, reduceMotion),
                  ),

                  // Top editorial glass HUD: Back, Seat badge, Mode & Atmosphere pills.
                  Positioned(
                    top: 10,
                    left: 12,
                    right: 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            _GlassIconButton(
                              key: const Key('close-3d-view'),
                              icon: Icons.arrow_back_rounded,
                              tooltip: 'Quay lại sơ đồ 2D',
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xCC121417),
                                  border: Border.all(
                                    color: AppColors.primary.withAlpha(120),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 24,
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.zone(_activeSeat.zone),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${_activeSeat.id} · ${_activeSeat.zone.label.toUpperCase()}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: monoStyle.copyWith(
                                              color: AppColors.paper,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            '${profile.tierLabel} · ${profile.score}/100',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: AppColors.primary
                                                  .withAlpha(235),
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (_mode == ArenaCameraMode.seatPov &&
                                        !_compareMode)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        color: const Color(0xFF22252C),
                                        child: Text(
                                          '${(64.0 / _fov).toStringAsFixed(1)}×',
                                          style: monoStyle.copyWith(
                                            fontSize: 10,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _GlassIconButton(
                              key: const Key('reset-3d-camera'),
                              icon: Icons.center_focus_strong_rounded,
                              tooltip: 'Hướng về sân khấu',
                              onPressed: _resetCameraLook,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Mode + Tour + Compare + Show Atmosphere pill strip.
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final mode in ArenaCameraMode.values)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: _HudPill(
                                    key: ValueKey('mode-${mode.name}'),
                                    label: mode.label,
                                    icon: switch (mode) {
                                      ArenaCameraMode.seatPov =>
                                        Icons.visibility_rounded,
                                      ArenaCameraMode.orbit =>
                                        Icons.threed_rotation_rounded,
                                      ArenaCameraMode.tour =>
                                        Icons.flight_takeoff_rounded,
                                    },
                                    active: !_compareMode && _mode == mode,
                                    onTap: () => _switchMode(mode),
                                  ),
                                ),
                              if (canCompare)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: _HudPill(
                                    key: const Key('compare-seats-3d'),
                                    label: 'So sánh 2 ghế',
                                    icon: Icons.compare_rounded,
                                    active: _compareMode,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(
                                        () => _compareMode = !_compareMode,
                                      );
                                    },
                                  ),
                                ),
                              Container(
                                width: 1,
                                height: 20,
                                margin: const EdgeInsets.only(right: 6),
                                color: Colors.white24,
                              ),
                              for (final atmo in ArenaAtmosphere.values)
                                Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: _HudPill(
                                    key: ValueKey('atmo-${atmo.name}'),
                                    label: atmo.label,
                                    active: _atmosphere == atmo,
                                    accentWarm: atmo == ArenaAtmosphere.encore,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _atmosphere = atmo);
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Live 3D FOV Radar Compass (top-right below pills, tap to toggle Orbit/POV!).
                  if (!_compareMode && bounds.maxHeight > 440)
                    Positioned(
                      top: 102,
                      right: 12,
                      child: GestureDetector(
                        key: const Key('radar-3d-compass'),
                        onTap: () => _switchMode(
                          _mode == ArenaCameraMode.seatPov
                              ? ArenaCameraMode.orbit
                              : ArenaCameraMode.seatPov,
                        ),
                        child: Container(
                          width: 68,
                          height: 60,
                          decoration: BoxDecoration(
                            color: const Color(0xBD101218),
                            border: Border.all(
                              color: AppColors.primary.withAlpha(110),
                            ),
                          ),
                          child: CustomPaint(
                            painter: _ArenaRadarPainter(
                              controller: map,
                              activeSeat: _activeSeat,
                              cameraYaw: currentCam.yaw,
                              isOrbit: _mode != ArenaCameraMode.seatPov,
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Bottom interactive HUD card: Zone teleport + Metrics + 4-way walk + Select CTA.
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: _buildBottomHud(
                      profile: profile,
                      isSelected: isSelected,
                      canSelect: canSelect,
                      status: status,
                      compact: landscape,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildInteractiveViewport(Camera3D cam, bool reduceMotion) =>
      GestureDetector(
        key: const Key('arena-3d-gestures'),
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) => _handle3DTap(details.localPosition),
        onScaleStart: (details) {
          _flyAnim.stop();
          _flyFrom = null;
          _flyTo = null;
          _yawVel = 0;
          _pitchVel = 0;
          // Grabbing the screen during Drone Tour hands smooth manual control to Orbit.
          if (_mode == ArenaCameraMode.tour) {
            _mode = ArenaCameraMode.orbit;
          }
          _startScaleFov = _fov;
          _startOrbitDistance = _orbitDistance;
        },
        onScaleUpdate: (details) {
          setState(() {
            final dx = details.focalPointDelta.dx;
            final dy = details.focalPointDelta.dy;
            if (_mode == ArenaCameraMode.seatPov) {
              _yaw = (_yaw - dx * 0.0052).clamp(-1.45, 1.45);
              _pitch = (_pitch + dy * 0.0042).clamp(-0.48, 0.65);
              if ((details.scale - 1.0).abs() > 0.01) {
                _fov = (_startScaleFov / details.scale).clamp(32.0, 86.0);
              }
            } else {
              _orbitAzimuth -= dx * 0.0075;
              _orbitElevation =
                  (_orbitElevation + dy * 0.0055).clamp(0.16, 1.08);
              if ((details.scale - 1.0).abs() > 0.01) {
                _orbitDistance =
                    (_startOrbitDistance / details.scale).clamp(22.0, 82.0);
              }
            }
          });
        },
        onScaleEnd: (details) {
          final v = details.velocity.pixelsPerSecond;
          if (_mode == ArenaCameraMode.seatPov) {
            _yawVel = (-v.dx * 0.0018).clamp(-2.4, 2.4);
            _pitchVel = (v.dy * 0.0014).clamp(-1.6, 1.6);
          } else if (_mode == ArenaCameraMode.orbit) {
            _yawVel = (-v.dx * 0.0024).clamp(-3.2, 3.2);
            _pitchVel = (v.dy * 0.0018).clamp(-1.8, 1.8);
          }
        },
        onDoubleTap: _resetCameraLook,
        child: RepaintBoundary(
          child: CustomPaint(
            key: const Key('arena-3d-canvas'),
            painter: ArenaPainter3D(
              controller: widget.controller,
              camera: cam,
              activeSeat: _activeSeat,
              atmosphere: _atmosphere,
              mode: _mode,
              phase: _phase,
              reduceMotion: reduceMotion,
              reticleSeatId: _reticleSeatId,
              reticlePulse:
                  _reticleAnim.isAnimating ? (1.0 - _reticleAnim.value) : 0.0,
            ),
            size: Size.infinite,
          ),
        ),
      );

  Widget _buildCompareViewport(bool landscape, bool reduceMotion) {
    final other = _compareSeat!;
    final lookA = VenueGeometry3D.lookAtStage(_activeSeat);
    final lookB = VenueGeometry3D.lookAtStage(other);
    final pA = widget.controller.sightlineOf(_activeSeat);
    final pB = widget.controller.sightlineOf(other);

    final camA = Camera3D(
      position: VenueGeometry3D.seatEyePosition(_activeSeat),
      yaw: (lookA.yaw + _compareYawOffset).clamp(-1.45, 1.45),
      pitch: (lookA.pitch + _comparePitchOffset).clamp(-0.45, 0.62),
      fovDeg: 64,
    );
    final camB = Camera3D(
      position: VenueGeometry3D.seatEyePosition(other),
      yaw: (lookB.yaw + _compareYawOffset).clamp(-1.45, 1.45),
      pitch: (lookB.pitch + _comparePitchOffset).clamp(-0.45, 0.62),
      fovDeg: 64,
    );

    Widget pane(Seat seat, Camera3D cam, SightlineProfile p, bool isBetter) =>
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  painter: ArenaPainter3D(
                    controller: widget.controller,
                    camera: cam,
                    activeSeat: seat,
                    atmosphere: _atmosphere,
                    mode: ArenaCameraMode.seatPov,
                    phase: _phase,
                    reduceMotion: reduceMotion,
                  ),
                ),
              ),
              Positioned(
                left: 10,
                top: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xE0121417),
                    border: Border.all(
                      color: isBetter ? AppColors.primary : Colors.white38,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isBetter)
                        Container(
                          margin: const EdgeInsets.only(right: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          color: AppColors.primary,
                          child: Text(
                            'ĐẸP HƠN',
                            style: monoStyle.copyWith(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      Text(
                        '${seat.id} · ${p.score}/100 · ${p.distanceMeters.toStringAsFixed(0)}m · ${p.horizontalAngleDeg.round()}°',
                        style: monoStyle.copyWith(
                          color: AppColors.paper,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanUpdate: (d) {
        setState(() {
          _compareYawOffset =
              (_compareYawOffset - d.delta.dx * 0.005).clamp(-1.1, 1.1);
          _comparePitchOffset =
              (_comparePitchOffset + d.delta.dy * 0.004).clamp(-0.35, 0.45);
        });
      },
      onDoubleTap: _resetCameraLook,
      child: Padding(
        padding: EdgeInsets.only(
          top: 104,
          bottom: landscape ? 132 : 202,
        ),
        child: Flex(
          direction: landscape ? Axis.horizontal : Axis.vertical,
          children: [
            pane(_activeSeat, camA, pA, pA.score >= pB.score),
            Container(
              width: landscape ? 2 : double.infinity,
              height: landscape ? double.infinity : 2,
              color: AppColors.primary,
            ),
            pane(other, camB, pB, pB.score > pA.score),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomHud({
    required SightlineProfile profile,
    required bool isSelected,
    required bool canSelect,
    required SeatStatus status,
    required bool compact,
  }) {
    final hasLeft = widget.controller.adjacentSeat(_activeSeat, -1) != null;
    final hasRight = widget.controller.adjacentSeat(_activeSeat, 1) != null;
    final hasCloser =
        widget.controller.adjacentRowSeat(_activeSeat, -1) != null;
    final hasFurther =
        widget.controller.adjacentRowSeat(_activeSeat, 1) != null;

    return Container(
      padding: EdgeInsets.fromLTRB(12, compact ? 7 : 10, 12, compact ? 8 : 10),
      decoration: BoxDecoration(
        color: const Color(0xE2121418),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Quick 1-tap 3D Zone Teleport strip + Context hint (zero clipping).
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 5,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final z in SeatZone.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        key: ValueKey('zone-3d-${z.name}'),
                        onTap: () => _teleportToZone(z),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _activeSeat.zone == z
                                ? AppColors.zone(z)
                                : const Color(0xFF1F2229),
                            border: Border.all(
                              color: _activeSeat.zone == z
                                  ? AppColors.paper
                                  : Colors.white24,
                            ),
                          ),
                          child: Text(
                            z.label,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.paper,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              Text(
                _compareMode
                    ? 'Kéo xoay đồng bộ 2 góc nhìn'
                    : switch (_mode) {
                        ArenaCameraMode.seatPov =>
                          'Kéo xoay · Chạm ghế bay tới',
                        ArenaCameraMode.orbit =>
                          'Xoay 360° · Chạm ghế ngồi vào',
                        ArenaCameraMode.tour => 'Đang bay · Chạm để tự lái',
                      },
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.paper.withAlpha(175),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Real geometric sightline telemetry.
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _MetricChip(
                label: 'KHOẢNG CÁCH',
                value: '${profile.distanceMeters.toStringAsFixed(1)} m',
              ),
              _MetricChip(
                label: 'GÓC NHÌN',
                value: '${profile.horizontalAngleDeg.round()}°',
              ),
              _MetricChip(
                label: 'CAO ĐỘ',
                value: '+${profile.elevationMeters.toStringAsFixed(1)} m',
              ),
              _MetricChip(
                label: 'GIÁ VÉ',
                value: money(_activeSeat.price),
                accent: true,
              ),
            ],
          ),
          if (!compact) ...[
            const SizedBox(height: 4),
            Text(
              profile.summary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                color: AppColors.paper.withAlpha(205),
                height: 1.25,
              ),
            ),
          ],
          const SizedBox(height: 8),
          // 4-way seat walk (< > ▲ ▼) + Instant Book/Toggle CTA.
          Row(
            children: [
              _HopButton(
                key: const Key('hop-seat-prev'),
                icon: Icons.chevron_left_rounded,
                enabled: hasLeft,
                tooltip: 'Ghế bên trái',
                onTap: () => _hopCol(-1),
              ),
              const SizedBox(width: 4),
              _HopButton(
                key: const Key('hop-seat-next'),
                icon: Icons.chevron_right_rounded,
                enabled: hasRight,
                tooltip: 'Ghế bên phải',
                onTap: () => _hopCol(1),
              ),
              const SizedBox(width: 4),
              _HopButton(
                key: const Key('hop-row-forward'),
                icon: Icons.keyboard_arrow_up_rounded,
                enabled: hasCloser,
                tooltip: 'Tiến gần sân khấu',
                onTap: () => _hopRow(-1),
              ),
              const SizedBox(width: 4),
              _HopButton(
                key: const Key('hop-row-back'),
                icon: Icons.keyboard_arrow_down_rounded,
                enabled: hasFurther,
                tooltip: 'Lùi lên hàng cao hơn',
                onTap: () => _hopRow(1),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  key: const Key('toggle-seat-3d'),
                  style: FilledButton.styleFrom(
                    backgroundColor: isSelected
                        ? AppColors.paper
                        : (canSelect
                            ? AppColors.primary
                            : const Color(0xFF3A3C40)),
                    foregroundColor: (isSelected || canSelect)
                        ? AppColors.ink
                        : Colors.white60,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                  ),
                  onPressed: _toggleSelectActive,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        isSelected
                            ? Icons.check_circle_rounded
                            : (canSelect
                                ? Icons.add_circle_outline_rounded
                                : Icons.block_rounded),
                        size: 16,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          isSelected
                              ? 'Đã chọn · Bỏ'
                              : (canSelect
                                  ? 'Chọn ${_activeSeat.id}'
                                  : status.label),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Live compact 2D stadium radar showing current seat & real-time 3D FOV cone.
class _ArenaRadarPainter extends CustomPainter {
  _ArenaRadarPainter({
    required this.controller,
    required this.activeSeat,
    required this.cameraYaw,
    required this.isOrbit,
  });

  final MapController controller;
  final Seat activeSeat;
  final double cameraYaw;
  final bool isOrbit;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / MockVenue.size.width;
    final sy = size.height / MockVenue.size.height;
    final p = Paint();

    // Stage bar at top.
    p.color = AppColors.primary;
    canvas.drawRect(
      Rect.fromLTWH(
        MockVenue.stage.left * sx,
        MockVenue.stage.top * sy + 2,
        MockVenue.stage.width * sx,
        4.0,
      ),
      p,
    );

    // 3 zone silhouettes.
    for (final s in MockVenue.sections) {
      p.color = AppColors.zone(s.zone).withAlpha(85);
      canvas.drawRect(
        Rect.fromLTWH(
          s.bounds.left * sx,
          s.bounds.top * sy,
          s.bounds.width * sx,
          s.bounds.height * sy,
        ),
        p,
      );
    }

    // Active seat dot + live rotating FOV viewing cone!
    final center = Offset(
      activeSeat.rect.center.dx * sx,
      activeSeat.rect.center.dy * sy,
    );
    if (!isOrbit) {
      final dirAngle = -math.pi / 2 + cameraYaw;
      final cone = Path()
        ..moveTo(center.dx, center.dy)
        ..lineTo(
          center.dx + math.cos(dirAngle - 0.45) * 22,
          center.dy + math.sin(dirAngle - 0.45) * 22,
        )
        ..lineTo(
          center.dx + math.cos(dirAngle + 0.45) * 22,
          center.dy + math.sin(dirAngle + 0.45) * 22,
        )
        ..close();
      p.color = AppColors.primary.withAlpha(72);
      canvas.drawPath(cone, p);
    }

    p.color = AppColors.primary;
    canvas.drawCircle(center, 3.2, p);
  }

  @override
  bool shouldRepaint(_ArenaRadarPainter old) =>
      old.activeSeat != activeSeat ||
      old.cameraYaw != cameraYaw ||
      old.isOrbit != isOrbit;
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xCC121417),
        child: InkWell(
          onTap: onPressed,
          child: Tooltip(
            message: tooltip,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white24),
              ),
              child: Icon(icon, color: AppColors.paper, size: 20),
            ),
          ),
        ),
      );
}

class _HudPill extends StatelessWidget {
  const _HudPill({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
    this.accentWarm = false,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;
  final bool accentWarm;

  @override
  Widget build(BuildContext context) => Material(
        color: active
            ? (accentWarm ? const Color(0xFFFFDF6B) : AppColors.primary)
            : const Color(0xCC15171C),
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              border: Border.all(
                color: active ? AppColors.ink : Colors.white24,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(
                    icon,
                    size: 14,
                    color: active ? AppColors.ink : AppColors.paper,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: active ? AppColors.ink : AppColors.paper,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({
    required this.label,
    required this.value,
    this.accent = false,
  });

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: monoStyle.copyWith(
              fontSize: 8.5,
              color: Colors.white54,
            ),
          ),
          Text(
            value,
            style: monoStyle.copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: accent ? AppColors.primary : AppColors.paper,
            ),
          ),
        ],
      );
}

class _HopButton extends StatelessWidget {
  const _HopButton({
    super.key,
    required this.icon,
    required this.enabled,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: enabled ? const Color(0xFF23262C) : const Color(0xFF16181C),
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: Tooltip(
            message: tooltip,
            child: Container(
              width: 36,
              height: 40,
              decoration: BoxDecoration(
                border: Border.all(
                  color: enabled ? Colors.white30 : Colors.white12,
                ),
              ),
              child: Icon(
                icon,
                color: enabled ? AppColors.paper : Colors.white24,
                size: 20,
              ),
            ),
          ),
        ),
      );
}
