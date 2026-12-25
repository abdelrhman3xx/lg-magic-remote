import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class LgLogoMark extends StatelessWidget {
  const LgLogoMark({
    super.key,
    this.size = 38,
    this.showWordmark = true,
    this.glowColor,
  });

  final double size;
  final bool showWordmark;
  final Color? glowColor;

  @override
  Widget build(BuildContext context) {
    final Color aura = glowColor ?? const Color(0xFFE11D48);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: aura.withValues(alpha: 0.42),
                blurRadius: size * 0.45,
                spreadRadius: 1,
              ),
            ],
          ),
          child: CustomPaint(
            painter: _LgEmblemPainter(),
          ),
        ),
        if (showWordmark) ...<Widget>[
          SizedBox(width: size * 0.24),
          Text(
            'LG',
            style: TextStyle(
              color: const Color(0xFFF5F3FF),
              fontSize: size * 0.54,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.4,
              height: 1,
            ),
          ),
        ],
      ],
    );
  }
}

class _LgEmblemPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Offset center = Offset(w / 2, h / 2);
    final double radius = math.min(w, h) / 2;

    // Heritage LG Carmine Red sphere with luxury radial highlight
    final Paint bgPaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.28, -0.32),
        radius: 0.95,
        colors: <Color>[
          Color(0xFFFF3B6B),
          Color(0xFFC8003C),
          Color(0xFF7D002A),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, bgPaint);

    // Delicate glossy inner rim
    final Paint rimPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, radius * 0.06);
    canvas.drawCircle(center, radius * 0.95, rimPaint);

    final Paint strokePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, radius * 0.13)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Outer "G" circular smile arc (gap at upper-right quadrant)
    final Rect arcRect = Rect.fromCircle(center: center, radius: radius * 0.67);
    canvas.drawArc(
      arcRect,
      -math.pi * 0.48,
      -math.pi * 1.56,
      false,
      strokePaint,
    );

    // Horizontal crossbar of the "G"
    final double barY = center.dy + radius * 0.01;
    canvas.drawLine(
      Offset(center.dx + radius * 0.14, barY),
      Offset(center.dx + radius * 0.67, barY),
      strokePaint,
    );

    // Inner "L" nose glyph
    final Path lPath = Path()
      ..moveTo(center.dx - radius * 0.02, center.dy - radius * 0.36)
      ..lineTo(center.dx - radius * 0.02, center.dy + radius * 0.29)
      ..lineTo(center.dx + radius * 0.22, center.dy + radius * 0.29);
    canvas.drawPath(lPath, strokePaint);

    // Eye dot
    final Paint dotPaint = Paint()..color = Colors.white;
    canvas.drawCircle(
      Offset(center.dx - radius * 0.31, center.dy - radius * 0.2),
      math.max(1.4, radius * 0.105),
      dotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class AuroraBackdrop extends StatelessWidget {
  const AuroraBackdrop({
    super.key,
    required this.animation,
    required this.child,
  });

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (BuildContext context, Widget? staticChild) {
        final double t = animation.value * 2 * math.pi;
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Deep obsidian-violet base
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    Color(0xFF0A0712),
                    Color(0xFF100B1D),
                    Color(0xFF08060D),
                  ],
                ),
              ),
            ),
            // Drifting royal violet orb (top-right)
            Positioned(
              top: -90 + math.sin(t) * 28,
              right: -70 + math.cos(t * 0.8) * 24,
              child: IgnorePointer(
                child: Container(
                  width: 300,
                  height: 300,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: <Color>[
                        const Color(0xFF7C3AED).withValues(alpha: 0.28),
                        const Color(0xFF4C1D95).withValues(alpha: 0.08),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Drifting LG carmine-plum orb (bottom-left)
            Positioned(
              bottom: -110 + math.cos(t * 0.9) * 32,
              left: -80 + math.sin(t * 0.7) * 26,
              child: IgnorePointer(
                child: Container(
                  width: 320,
                  height: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: <Color>[
                        const Color(0xFFA50034).withValues(alpha: 0.24),
                        const Color(0xFF581C87).withValues(alpha: 0.08),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // Subtle center orchid sheen
            Positioned(
              top: 220 + math.sin(t * 1.3) * 20,
              left: 60 + math.cos(t) * 18,
              child: IgnorePointer(
                child: Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: <Color>[
                        const Color(0xFF9333EA).withValues(alpha: 0.10),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            ?staticChild,
          ],
        );
      },
      child: child,
    );
  }
}

class RadarScanOrb extends StatefulWidget {
  const RadarScanOrb({super.key, required this.scanning});

  final bool scanning;

  @override
  State<RadarScanOrb> createState() => _RadarScanOrbState();
}

class _RadarScanOrbState extends State<RadarScanOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    if (widget.scanning) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(covariant RadarScanOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scanning && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.scanning && _ctrl.isAnimating) {
      _ctrl.stop();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 58,
      height: 58,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (BuildContext context, _) {
          return CustomPaint(
            painter: _RadarPainter(
              progress: _ctrl.value,
              active: widget.scanning,
            ),
            child: const Center(
              child: LgLogoMark(size: 28, showWordmark: false),
            ),
          );
        },
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  const _RadarPainter({required this.progress, required this.active});

  final double progress;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double maxR = size.width / 2;

    if (!active) {
      final Paint staticRing = Paint()
        ..color = const Color(0xFF7C3AED).withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;
      canvas.drawCircle(center, maxR * 0.85, staticRing);
      return;
    }

    for (int i = 0; i < 2; i++) {
      final double p = (progress + i * 0.5) % 1.0;
      final double r = 14 + (maxR - 14) * p;
      final Paint ring = Paint()
        ..color = const Color(0xFFA855F7).withValues(alpha: (1 - p) * 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawCircle(center, r, ring);
    }
  }

  @override
  bool shouldRepaint(covariant _RadarPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.active != active;
}
