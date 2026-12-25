import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'remote_tokens.dart';

class MagicDPad extends StatefulWidget {
  const MagicDPad({
    super.key,
    required this.onUp,
    required this.onDown,
    required this.onLeft,
    required this.onRight,
    required this.onOk,
    required this.onWheelScroll,
  });

  final VoidCallback onUp;
  final VoidCallback onDown;
  final VoidCallback onLeft;
  final VoidCallback onRight;
  final VoidCallback onOk;
  final ValueChanged<double> onWheelScroll;

  @override
  State<MagicDPad> createState() => _MagicDPadState();
}

class _MagicDPadState extends State<MagicDPad>
    with SingleTickerProviderStateMixin {
  double _wheelOffset = 0;
  int _glowQuadrant = -1; // 0 up, 1 right, 2 down, 3 left
  bool _okPressed = false;
  late final AnimationController _arcFade;

  @override
  void initState() {
    super.initState();
    _arcFade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
  }

  @override
  void dispose() {
    _arcFade.dispose();
    super.dispose();
  }

  void _flashDirection(int quadrant, VoidCallback action) {
    setState(() => _glowQuadrant = quadrant);
    _arcFade.forward(from: 0);
    action();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 218,
      height: 218,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          // Sculpted obsidian-violet outer halo ring
          Container(
            width: 214,
            height: 214,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                center: Alignment(-0.25, -0.35),
                radius: 1.05,
                colors: <Color>[
                  Color(0xFF2B2044),
                  Color(0xFF191329),
                  Color(0xFF110D1D),
                ],
              ),
              border: Border.all(
                color: RemoteColors.buttonBorder.withValues(alpha: 0.8),
                width: 1.5,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: const Color(0xFF6D28D9).withValues(alpha: 0.16),
                  blurRadius: 22,
                  spreadRadius: 1,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.65),
                  blurRadius: 14,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
          ),
          // Directional luminous arc glow overlay
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _arcFade,
                builder: (BuildContext context, _) {
                  final double intensity =
                      1.0 - Curves.easeOut.transform(_arcFade.value);
                  return CustomPaint(
                    painter: _DPadArcGlowPainter(
                      quadrant: _glowQuadrant,
                      opacity: intensity,
                    ),
                  );
                },
              ),
            ),
          ),
          // Recessed inner violet-black groove
          Container(
            width: 124,
            height: 124,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: RemoteColors.recessedSurface,
              border: Border.all(
                color: RemoteColors.violetAccent.withValues(alpha: 0.16),
                width: 1.2,
              ),
            ),
          ),
          // UP
          Positioned(
            top: 8,
            child: _DPadArrow(
              icon: Icons.keyboard_arrow_up_rounded,
              semanticsLabel: 'أعلى',
              onTap: () => _flashDirection(0, widget.onUp),
            ),
          ),
          // DOWN
          Positioned(
            bottom: 8,
            child: _DPadArrow(
              icon: Icons.keyboard_arrow_down_rounded,
              semanticsLabel: 'أسفل',
              onTap: () => _flashDirection(2, widget.onDown),
            ),
          ),
          // LEFT
          Positioned(
            left: 8,
            child: _DPadArrow(
              icon: Icons.keyboard_arrow_left_rounded,
              semanticsLabel: 'يسار',
              onTap: () => _flashDirection(3, widget.onLeft),
            ),
          ),
          // RIGHT
          Positioned(
            right: 8,
            child: _DPadArrow(
              icon: Icons.keyboard_arrow_right_rounded,
              semanticsLabel: 'يمين',
              onTap: () => _flashDirection(1, widget.onRight),
            ),
          ),
          // Signature Magic Remote scrollable Wheel + glowing OK pill
          GestureDetector(
            onTapDown: (_) => setState(() => _okPressed = true),
            onTapCancel: () => setState(() => _okPressed = false),
            onTapUp: (_) => setState(() => _okPressed = false),
            onTap: widget.onOk,
            onVerticalDragUpdate: (DragUpdateDetails details) {
              setState(() {
                _wheelOffset =
                    (_wheelOffset + details.delta.dy * 0.48).clamp(-10.0, 10.0);
              });
              widget.onWheelScroll(-details.delta.dy * 1.4);
            },
            onVerticalDragEnd: (_) => setState(() => _wheelOffset = 0),
            onVerticalDragCancel: () => setState(() => _wheelOffset = 0),
            child: AnimatedScale(
              scale: _okPressed ? 0.92 : 1.0,
              duration: const Duration(milliseconds: 110),
              curve: Curves.easeOutBack,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 130),
                width: 80,
                height: 94,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(40),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: _okPressed
                        ? const <Color>[Color(0xFF7E22CE), Color(0xFFB91C4A)]
                        : const <Color>[Color(0xFF3C2D5F), Color(0xFF1F1733)],
                  ),
                  border: Border.all(
                    color: _okPressed
                        ? const Color(0xFFE9D5FF)
                        : RemoteColors.violetAccent.withValues(alpha: 0.45),
                    width: 1.4,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: (_okPressed
                              ? RemoteColors.lgRed
                              : RemoteColors.violetAccent)
                          .withValues(alpha: _okPressed ? 0.55 : 0.25),
                      blurRadius: _okPressed ? 18 : 12,
                    ),
                  ],
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 90),
                  transform: Matrix4.translationValues(0, _wheelOffset * 0.5, 0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Container(
                        width: 20,
                        height: 2.5,
                        decoration: BoxDecoration(
                          color: RemoteColors.textSecondary.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'OK',
                        style: TextStyle(
                          color: RemoteColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'SCROLL',
                        style: TextStyle(
                          color: RemoteColors.textSecondary.withValues(alpha: 0.72),
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: 20,
                        height: 2.5,
                        decoration: BoxDecoration(
                          color: RemoteColors.textSecondary.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DPadArcGlowPainter extends CustomPainter {
  const _DPadArcGlowPainter({required this.quadrant, required this.opacity});

  final int quadrant;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (quadrant < 0 || opacity <= 0.02) return;
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width * 0.43;

    // 0 up (-pi/2), 1 right (0), 2 down (pi/2), 3 left (pi)
    final double centerAngle = switch (quadrant) {
      0 => -math.pi / 2,
      1 => 0.0,
      2 => math.pi / 2,
      _ => math.pi,
    };

    final Paint glow = Paint()
      ..color = RemoteColors.violetAccent.withValues(alpha: opacity * 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      centerAngle - 0.52,
      1.04,
      false,
      glow,
    );

    final Paint core = Paint()
      ..color = const Color(0xFFF3E8FF).withValues(alpha: opacity * 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      centerAngle - 0.42,
      0.84,
      false,
      core,
    );
  }

  @override
  bool shouldRepaint(covariant _DPadArcGlowPainter oldDelegate) =>
      oldDelegate.quadrant != quadrant || oldDelegate.opacity != opacity;
}

class _DPadArrow extends StatelessWidget {
  const _DPadArrow({
    required this.icon,
    required this.onTap,
    required this.semanticsLabel,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    return TactileButton(
      width: 58,
      height: 50,
      borderRadius: BorderRadius.circular(24),
      color: Colors.transparent,
      pressedColor: RemoteColors.violetAccent.withValues(alpha: 0.22),
      borderColor: Colors.transparent,
      glowColor: Colors.transparent,
      shadowColor: Colors.transparent,
      semanticsLabel: semanticsLabel,
      onTap: onTap,
      child: Icon(icon, color: RemoteColors.textPrimary, size: 32),
    );
  }
}

class TrackpadSurface extends StatefulWidget {
  const TrackpadSurface({
    super.key,
    required this.onMove,
    required this.onClick,
    required this.onScroll,
    required this.isDemoMode,
    required this.demoCursorX,
    required this.demoCursorY,
    required this.pointerReady,
  });

  final void Function(double dx, double dy) onMove;
  final VoidCallback onClick;
  final ValueChanged<double> onScroll;
  final bool isDemoMode;
  final double demoCursorX;
  final double demoCursorY;
  final bool pointerReady;

  @override
  State<TrackpadSurface> createState() => _TrackpadSurfaceState();
}

class _TrackpadSurfaceState extends State<TrackpadSurface>
    with SingleTickerProviderStateMixin {
  Offset? _touchPoint;
  final List<Offset> _trail = <Offset>[];
  Offset? _rippleOrigin;
  late final AnimationController _rippleCtrl;
  int _scrollDir = 0;

  @override
  void initState() {
    super.initState();
    _rippleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _rippleCtrl.dispose();
    super.dispose();
  }

  void _recordTrail(Offset p) {
    _touchPoint = p;
    _trail.add(p);
    if (_trail.length > 16) {
      _trail.removeAt(0);
    }
  }

  void _triggerRipple(TapUpDetails d) {
    setState(() => _rippleOrigin = d.localPosition);
    _rippleCtrl.forward(from: 0);
    widget.onClick();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 218,
      child: Row(
        children: <Widget>[
          // Main silky glass mouse pad with violet-crimson comet trail
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: _triggerRipple,
              onPanStart: (DragStartDetails details) {
                setState(() => _recordTrail(details.localPosition));
              },
              onPanUpdate: (DragUpdateDetails details) {
                setState(() => _recordTrail(details.localPosition));
                widget.onMove(details.delta.dx, details.delta.dy);
              },
              onPanEnd: (_) => setState(() {
                _touchPoint = null;
                _trail.clear();
              }),
              onPanCancel: () => setState(() {
                _touchPoint = null;
                _trail.clear();
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[Color(0xFF1F1733), Color(0xFF100C1C)],
                  ),
                  border: Border.all(
                    color: _touchPoint != null
                        ? RemoteColors.violetAccent.withValues(alpha: 0.85)
                        : RemoteColors.buttonBorder.withValues(alpha: 0.8),
                    width: 1.3,
                  ),
                  boxShadow: <BoxShadow>[
                    if (_touchPoint != null)
                      BoxShadow(
                        color: RemoteColors.violetAccent.withValues(alpha: 0.25),
                        blurRadius: 18,
                      ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(23),
                  child: Stack(
                    children: <Widget>[
                      const Positioned.fill(
                        child: CustomPaint(painter: _DotGridPainter()),
                      ),
                      // Comet trail + animated tap ripple
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedBuilder(
                            animation: _rippleCtrl,
                            builder: (BuildContext context, _) {
                              return CustomPaint(
                                painter: _TrackpadEffectsPainter(
                                  trail: List<Offset>.from(_trail),
                                  touchPoint: _touchPoint,
                                  rippleOrigin: _rippleOrigin,
                                  rippleProgress: _rippleCtrl.isAnimating
                                      ? _rippleCtrl.value
                                      : 1.0,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      if (widget.isDemoMode)
                        Align(
                          alignment: Alignment(
                            (widget.demoCursorX * 2) - 1,
                            (widget.demoCursorY * 2) - 1,
                          ),
                          child: IgnorePointer(
                            child: Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: RemoteColors.lgRed,
                                border: Border.all(color: Colors.white, width: 2),
                                boxShadow: <BoxShadow>[
                                  BoxShadow(
                                    color: RemoteColors.lgRed.withValues(alpha: 0.65),
                                    blurRadius: 12,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 10, left: 8, right: 8),
                          child: Text(
                            widget.pointerReady
                                ? 'اسحب لتحريك المؤشر • اضغط لـ OK'
                                : 'الماوس باد (يتفعل عند الاتصال بالشاشة)',
                            textDirection: TextDirection.rtl,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: RemoteColors.textMuted,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: const <Widget>[
                              Icon(Icons.auto_awesome_rounded,
                                  size: 13, color: RemoteColors.violetAccent),
                              SizedBox(width: 5),
                              Text(
                                'ماوس باد LG',
                                textDirection: TextDirection.rtl,
                                style: TextStyle(
                                  color: RemoteColors.textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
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
            ),
          ),
          const SizedBox(width: 10),
          // Dedicated vertical glowing scroll strip
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: (DragUpdateDetails d) {
              setState(() => _scrollDir = d.delta.dy < 0 ? 1 : -1);
              widget.onScroll(-d.delta.dy * 1.8);
            },
            onVerticalDragEnd: (_) => setState(() => _scrollDir = 0),
            onVerticalDragCancel: () => setState(() => _scrollDir = 0),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[Color(0xFF1E1632), Color(0xFF100B1C)],
                ),
                border: Border.all(
                  color: _scrollDir != 0
                      ? RemoteColors.violetAccent
                      : RemoteColors.buttonBorder.withValues(alpha: 0.72),
                ),
                boxShadow: <BoxShadow>[
                  if (_scrollDir != 0)
                    BoxShadow(
                      color: RemoteColors.violetAccent.withValues(alpha: 0.35),
                      blurRadius: 12,
                    ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Icon(
                      Icons.keyboard_arrow_up_rounded,
                      size: 18,
                      color: _scrollDir == 1
                          ? RemoteColors.violetAccent
                          : RemoteColors.textSecondary,
                    ),
                  ),
                  const RotatedBox(
                    quarterTurns: 3,
                    child: Text(
                      'SCROLL',
                      style: TextStyle(
                        color: RemoteColors.textMuted,
                        fontSize: 9,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: _scrollDir == -1
                          ? RemoteColors.violetAccent
                          : RemoteColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackpadEffectsPainter extends CustomPainter {
  const _TrackpadEffectsPainter({
    required this.trail,
    required this.touchPoint,
    required this.rippleOrigin,
    required this.rippleProgress,
  });

  final List<Offset> trail;
  final Offset? touchPoint;
  final Offset? rippleOrigin;
  final double rippleProgress;

  @override
  void paint(Canvas canvas, Size size) {
    // Draw glowing violet-to-crimson comet trail
    for (int i = 1; i < trail.length; i++) {
      final double t = i / trail.length;
      final Paint seg = Paint()
        ..color = Color.lerp(
          RemoteColors.violetAccent,
          RemoteColors.lgRed,
          t,
        )!
            .withValues(alpha: t * 0.72)
        ..strokeWidth = 2.0 + t * 5.0
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(trail[i - 1], trail[i], seg);
    }

    // Active finger target halo
    if (touchPoint != null) {
      final Paint halo = Paint()
        ..color = RemoteColors.violetAccent.withValues(alpha: 0.28)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(touchPoint!, 22, halo);
      final Paint ring = Paint()
        ..color = const Color(0xFFF3E8FF).withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawCircle(touchPoint!, 15, ring);
    }

    // Expanding click ripple wave
    if (rippleOrigin != null && rippleProgress < 1.0) {
      final double p = Curves.easeOut.transform(rippleProgress);
      final Paint wave = Paint()
        ..color = RemoteColors.violetAccent.withValues(alpha: (1 - p) * 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * (1 - p) + 0.8;
      canvas.drawCircle(rippleOrigin!, 10 + p * 54, wave);
    }
  }

  @override
  bool shouldRepaint(covariant _TrackpadEffectsPainter oldDelegate) => true;
}

class _DotGridPainter extends CustomPainter {
  const _DotGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = const Color(0xFFC4B5FD).withValues(alpha: 0.11)
      ..style = PaintingStyle.fill;
    const double step = 22;
    for (double x = 14; x < size.width - 10; x += step) {
      for (double y = 30; y < size.height - 26; y += step) {
        canvas.drawCircle(Offset(x, y), 1.2, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class NumberPad extends StatelessWidget {
  const NumberPad({
    super.key,
    required this.onDigit,
    required this.onList,
    required this.onGuide,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onList;
  final VoidCallback onGuide;

  @override
  Widget build(BuildContext context) {
    const List<List<String>> rows = <List<String>>[
      <String>['1', '2', '3'],
      <String>['4', '5', '6'],
      <String>['7', '8', '9'],
    ];

    return SizedBox(
      height: 218,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          for (final List<String> row in rows)
            Row(
              children: <Widget>[
                for (int i = 0; i < row.length; i++) ...<Widget>[
                  Expanded(
                    child: TactileButton(
                      height: 46,
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => onDigit(row[i]),
                      child: Text(
                        row[i],
                        style: const TextStyle(
                          color: RemoteColors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  if (i < 2) const SizedBox(width: 8),
                ],
              ],
            ),
          Row(
            children: <Widget>[
              Expanded(
                child: TactileButton(
                  height: 46,
                  borderRadius: BorderRadius.circular(16),
                  onTap: onGuide,
                  child: const Text(
                    'GUIDE',
                    style: TextStyle(
                      color: RemoteColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TactileButton(
                  height: 46,
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => onDigit('0'),
                  child: const Text(
                    '0',
                    style: TextStyle(
                      color: RemoteColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TactileButton(
                  height: 46,
                  borderRadius: BorderRadius.circular(16),
                  onTap: onList,
                  child: const Text(
                    'LIST',
                    style: TextStyle(
                      color: RemoteColors.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                    ),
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
