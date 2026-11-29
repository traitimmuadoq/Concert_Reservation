import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../data/seat.dart';
import '../data/sightline.dart';
import '../state/map_controller.dart';
import '../ui/app_theme.dart';
import 'arena_painter3d.dart';
import 'camera3d.dart';

/// Opens the theatrical 3D Seat View & Arena Orbit screen with a smooth lights-down transition.
Future<void> openSeatView3D(
  BuildContext context, {
  required MapController controller,
  required Seat initialSeat,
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
  });

  final MapController controller;
  final Seat initialSeat;

  @override
  State<SeatView3DScreen> createState() => _SeatView3DScreenState();
}

class _SeatView3DScreenState extends State<SeatView3DScreen>
    with TickerProviderStateMixin {
  late Seat _activeSeat = widget.initialSeat;
  ArenaAtmosphere _atmosphere = ArenaAtmosphere.showtime;
  ArenaCameraMode _mode = ArenaCameraMode.seatPov;
  bool _compareMode = false;
  Seat? _compareSeat;

  // Interactive camera angles & zoom.
  late double _yaw;
  late double _pitch;
  double _fov = 64.0;

  // Orbital camera state.
  double _orbitAzimuth = 0.34;
  double _orbitElevation = 0.42;
  double _orbitDistance = 54.0;

  // Smooth rotational inertia & fly-to camera transition.
  double _yawVel = 0;
  double _pitchVel = 0;
  double _startScaleFov = 64.0;
  double _startOrbitDistance = 54.0;

  Camera3D? _flyFrom;
  Camera3D? _flyTo;
  late final AnimationController _flyAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  )
    ..addListener(() => setState(() {}))
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _flyFrom = null;
        _flyTo = null;
      }
    });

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

    // Gentle stage show animation loop (~9 seconds per cycle).
    _phase = (_phase + dt / 9.0) % 1.0;

    // Apply rotational inertia when finger lifts.
    if (_yawVel.abs() > 0.0005 || _pitchVel.abs() > 0.0005) {
      if (_mode == ArenaCameraMode.seatPov) {
        _yaw = (_yaw + _yawVel * dt).clamp(-1.45, 1.45);
        _pitch = (_pitch + _pitchVel * dt).clamp(-0.48, 0.65);
      } else {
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
      return Camera3D.lerp(_flyFrom!, _flyTo!, t);
    }
    return target;
  }

  void _flyToSeat(Seat seat) {
    final from = _currentCamera();
    _yawVel = 0;
    _pitchVel = 0;
    _activeSeat = seat;
    _resetPovAnglesFor(seat);
    _syncCompareSeat();
    if (MediaQuery.disableAnimationsOf(context)) {
      _flyFrom = null;
      _flyTo = null;
      setState(() {});
      return;
    }
    _flyFrom = from;
    _flyTo = _targetCamera();
    _flyAnim.forward(from: 0);
  }

  void _switchMode(ArenaCameraMode nextMode) {
    if (_mode == nextMode) return;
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
    _flyAnim.forward(from: 0);
  }

  void _resetCameraLook() {
    HapticFeedback.selectionClick();
    final from = _currentCamera();
    _yawVel = 0;
    _pitchVel = 0;
    if (_mode == ArenaCameraMode.seatPov) {
      _resetPovAnglesFor(_activeSeat);
    } else {
      _orbitAzimuth = 0.34;
      _orbitElevation = 0.42;
      _orbitDistance = 54.0;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() {});
      return;
    }
    _flyFrom = from;
    _flyTo = _targetCamera();
    _flyAnim.forward(from: 0);
  }

  void _hopSeat(int delta) {
    final next = widget.controller.adjacentSeat(_activeSeat, delta);
    if (next == null) {
      HapticFeedback.lightImpact();
      return;
    }
    HapticFeedback.selectionClick();
    _flyToSeat(next);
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

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        key: const Key('seat-view-3d-screen'),
        backgroundColor: const Color(0xFF0A0B0E),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, bounds) {
              final landscape = bounds.maxWidth > bounds.maxHeight;
              return Stack(
                children: [
                  // Main interactive 3D viewport (single or side-by-side compare).
                  Positioned.fill(
                    child: _compareMode && canCompare
                        ? _buildCompareViewport(landscape, reduceMotion)
                        : _buildInteractiveViewport(reduceMotion),
                  ),

                  // Top editorial glass HUD: Back, Seat badge, Mode switcher & Compare.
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
                                    color: AppColors.primary.withAlpha(110),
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
                        // Camera mode + Show atmosphere pills (horizontally scrollable, zero overflow).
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
                                    icon: mode == ArenaCameraMode.seatPov
                                        ? Icons.visibility_rounded
                                        : Icons.threed_rotation_rounded,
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

                  // Bottom interactive HUD card: Sightline metrics + seat hopping + Select CTA.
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

  Widget _buildInteractiveViewport(bool reduceMotion) {
    final cam = _currentCamera();
    return GestureDetector(
      key: const Key('arena-3d-gestures'),
      behavior: HitTestBehavior.opaque,
      onScaleStart: (details) {
        _flyAnim.stop();
        _flyFrom = null;
        _flyTo = null;
        _yawVel = 0;
        _pitchVel = 0;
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
              _fov = (_startScaleFov / details.scale).clamp(38.0, 86.0);
            }
          } else {
            _orbitAzimuth -= dx * 0.0075;
            _orbitElevation = (_orbitElevation + dy * 0.0055).clamp(0.16, 1.08);
            if ((details.scale - 1.0).abs() > 0.01) {
              _orbitDistance =
                  (_startOrbitDistance / details.scale).clamp(24.0, 82.0);
            }
          }
        });
      },
      onScaleEnd: (details) {
        final v = details.velocity.pixelsPerSecond;
        if (_mode == ArenaCameraMode.seatPov) {
          _yawVel = (-v.dx * 0.0018).clamp(-2.4, 2.4);
          _pitchVel = (v.dy * 0.0014).clamp(-1.6, 1.6);
        } else {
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
          ),
          size: Size.infinite,
        ),
      ),
    );
  }

  Widget _buildCompareViewport(bool landscape, bool reduceMotion) {
    final other = _compareSeat!;
    final camA = Camera3D(
      position: VenueGeometry3D.seatEyePosition(_activeSeat),
      yaw: VenueGeometry3D.lookAtStage(_activeSeat).yaw,
      pitch: VenueGeometry3D.lookAtStage(_activeSeat).pitch,
      fovDeg: 64,
    );
    final camB = Camera3D(
      position: VenueGeometry3D.seatEyePosition(other),
      yaw: VenueGeometry3D.lookAtStage(other).yaw,
      pitch: VenueGeometry3D.lookAtStage(other).pitch,
      fovDeg: 64,
    );

    Widget pane(Seat seat, Camera3D cam) {
      final p = widget.controller.sightlineOf(seat);
      return Expanded(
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xDE121417),
                  border: Border.all(color: AppColors.primary),
                ),
                child: Text(
                  '${seat.id} · ${p.score}/100 · ${p.distanceMeters.toStringAsFixed(0)}m · ${p.horizontalAngleDeg.round()}°',
                  style: monoStyle.copyWith(
                    color: AppColors.paper,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(
        top: 104,
        bottom: landscape ? 118 : 168,
      ),
      child: Flex(
        direction: landscape ? Axis.horizontal : Axis.vertical,
        children: [
          pane(_activeSeat, camA),
          Container(
            width: landscape ? 2 : double.infinity,
            height: landscape ? double.infinity : 2,
            color: AppColors.primary,
          ),
          pane(other, camB),
        ],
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

    return Container(
      padding: EdgeInsets.fromLTRB(12, compact ? 8 : 11, 12, compact ? 8 : 11),
      decoration: BoxDecoration(
        color: const Color(0xDE131517),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Metrics + Drag Hint.
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: [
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
              Text(
                _compareMode
                    ? 'So sánh góc nhìn 2 vị trí đã chọn'
                    : (_mode == ArenaCameraMode.seatPov
                        ? 'Kéo để xoay đầu nhìn quanh'
                        : 'Kéo để xoay 360° sân vận động'),
                style: TextStyle(
                  fontSize: 10.5,
                  color: AppColors.paper.withAlpha(160),
                ),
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
                fontSize: 11,
                color: AppColors.paper.withAlpha(205),
                height: 1.25,
              ),
            ),
          ],
          const SizedBox(height: 8),
          // Seat hopping + Select/Deselect CTA.
          Row(
            children: [
              _HopButton(
                key: const Key('hop-seat-prev'),
                icon: Icons.chevron_left_rounded,
                enabled: hasLeft,
                tooltip: 'Ghế bên trái',
                onTap: () => _hopSeat(-1),
              ),
              const SizedBox(width: 6),
              _HopButton(
                key: const Key('hop-seat-next'),
                icon: Icons.chevron_right_rounded,
                enabled: hasRight,
                tooltip: 'Ghế bên phải',
                onTap: () => _hopSeat(1),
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
                      vertical: 11,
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
                        size: 17,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          isSelected
                              ? 'Đã chọn ${_activeSeat.id} · Bỏ'
                              : (canSelect
                                  ? 'Chọn ${_activeSeat.id}'
                                  : '${_activeSeat.id} · ${status.label}'),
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
      ),
    );
  }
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
              fontSize: 12,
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
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                border: Border.all(
                  color: enabled ? Colors.white30 : Colors.white12,
                ),
              ),
              child: Icon(
                icon,
                color: enabled ? AppColors.paper : Colors.white24,
                size: 22,
              ),
            ),
          ),
        ),
      );
}
