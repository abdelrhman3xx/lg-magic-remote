import 'package:material_ui/material_ui.dart';

class RemoteColors {
  RemoteColors._();

  // Deep Obsidian-Violet ("أسود مايل للبنفسجي")
  static const Color backdropTop = Color(0xFF0A0712);
  static const Color backdropBottom = Color(0xFF07050C);
  static const Color bodyTop = Color(0xFF1E1730);
  static const Color bodyMid = Color(0xFF140F21);
  static const Color bodyBottom = Color(0xFF0D0A16);
  static const Color bodyBorder = Color(0xFF3B2D59);

  static const Color buttonSurface = Color(0xFF211A33);
  static const Color buttonHighlight = Color(0xFF342750);
  static const Color buttonBorder = Color(0xFF47366B);
  static const Color recessedSurface = Color(0xFF0E0A18);

  // Refined Violet + LG Heritage Carmine Red accents
  static const Color violetAccent = Color(0xFFA855F7);
  static const Color violetGlow = Color(0x55A855F7);
  static const Color plumGlass = Color(0xFF291F40);

  static const Color lgRed = Color(0xFFD61F4D);
  static const Color lgPowerGlow = Color(0x55E11D48);
  static const Color textPrimary = Color(0xFFF5F3FF);
  static const Color textSecondary = Color(0xFFC4B5FD);
  static const Color textMuted = Color(0xFF8B7AA8);

  static const Color statusGreen = Color(0xFF34D399);
  static const Color statusAmber = Color(0xFFFBBF24);
  static const Color statusRed = Color(0xFFFB7185);

  static const Color keyRed = Color(0xFFE11D48);
  static const Color keyGreen = Color(0xFF10B981);
  static const Color keyYellow = Color(0xFFF59E0B);
  static const Color keyBlue = Color(0xFF3B82F6);
}

class TactileButton extends StatefulWidget {
  const TactileButton({
    super.key,
    required this.onTap,
    required this.child,
    this.width,
    this.height,
    this.borderRadius,
    this.color = RemoteColors.buttonSurface,
    this.pressedColor = RemoteColors.buttonHighlight,
    this.borderColor = RemoteColors.buttonBorder,
    this.glowColor = RemoteColors.violetAccent,
    this.padding = EdgeInsets.zero,
    this.semanticsLabel,
    this.shadowColor,
    this.isCircle = false,
  });

  final VoidCallback? onTap;
  final Widget child;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final Color color;
  final Color pressedColor;
  final Color borderColor;
  final Color glowColor;
  final EdgeInsetsGeometry padding;
  final String? semanticsLabel;
  final Color? shadowColor;
  final bool isCircle;

  @override
  State<TactileButton> createState() => _TactileButtonState();
}

class _TactileButtonState extends State<TactileButton>
    with SingleTickerProviderStateMixin {
  bool _pressed = false;
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  void _triggerTap() {
    _pulse.forward(from: 0);
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final BorderRadius resolvedRadius = widget.isCircle
        ? BorderRadius.circular(999)
        : (widget.borderRadius ?? BorderRadius.circular(15));

    return Semantics(
      button: true,
      label: widget.semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: widget.onTap == null ? null : _triggerTap,
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (BuildContext context, Widget? child) {
            final double flash = 1.0 - Curves.easeOut.transform(_pulse.value);
            final bool showFlash = _pulse.isAnimating || _pressed;
            return AnimatedScale(
              scale: _pressed ? 0.91 : 1.0,
              duration: const Duration(milliseconds: 110),
              curve: Curves.easeOutBack,
              child: Container(
                width: widget.width,
                height: widget.height,
                padding: widget.padding,
                decoration: BoxDecoration(
                  shape: widget.isCircle ? BoxShape.circle : BoxShape.rectangle,
                  borderRadius: widget.isCircle ? null : resolvedRadius,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: _pressed
                        ? <Color>[
                            widget.pressedColor,
                            Color.lerp(widget.pressedColor, widget.glowColor, 0.22)!,
                          ]
                        : <Color>[
                            Color.lerp(widget.color, Colors.white, 0.04)!,
                            widget.color,
                          ],
                  ),
                  border: Border.all(
                    color: showFlash
                        ? Color.lerp(
                            widget.borderColor,
                            widget.glowColor,
                            _pressed ? 0.85 : flash * 0.75,
                          )!
                        : widget.borderColor.withValues(alpha: 0.55),
                    width: 1.05,
                  ),
                  boxShadow: <BoxShadow>[
                    if (showFlash && widget.glowColor != Colors.transparent)
                      BoxShadow(
                        color: widget.glowColor
                            .withValues(alpha: _pressed ? 0.36 : flash * 0.32),
                        blurRadius: _pressed ? 14 : 10 + (1 - flash) * 8,
                        spreadRadius: _pressed ? 0.5 : 0,
                      ),
                    if (!_pressed)
                      BoxShadow(
                        color: widget.shadowColor ??
                            const Color(0xFF04020A).withValues(alpha: 0.6),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                  ],
                ),
                child: Center(child: child),
              ),
            );
          },
          child: widget.child,
        ),
      ),
    );
  }
}

class RockerPill extends StatefulWidget {
  const RockerPill({
    super.key,
    required this.label,
    required this.badgeText,
    required this.onTopTap,
    required this.onBottomTap,
    this.topIcon = Icons.add_rounded,
    this.bottomIcon = Icons.remove_rounded,
    this.levelFraction,
    this.accentColor = RemoteColors.violetAccent,
    this.isMuted = false,
  });

  final String label;
  final String badgeText;
  final VoidCallback onTopTap;
  final VoidCallback onBottomTap;
  final IconData topIcon;
  final IconData bottomIcon;
  final double? levelFraction;
  final Color accentColor;
  final bool isMuted;

  @override
  State<RockerPill> createState() => _RockerPillState();
}

class _RockerPillState extends State<RockerPill> {
  int _activeSide = 0; // -1 bottom, 0 none, 1 top

  void _pulseSide(int side, VoidCallback cb) {
    setState(() => _activeSide = side);
    cb();
    Future<void>.delayed(const Duration(milliseconds: 180), () {
      if (mounted && _activeSide == side) {
        setState(() => _activeSide = 0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final Color barColor =
        widget.isMuted ? RemoteColors.lgRed : widget.accentColor;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 72,
      height: 164,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(36),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFF281F3E), Color(0xFF161124)],
        ),
        border: Border.all(
          color: _activeSide != 0
              ? barColor.withValues(alpha: 0.75)
              : RemoteColors.buttonBorder.withValues(alpha: 0.72),
          width: 1.2,
        ),
        boxShadow: <BoxShadow>[
          if (_activeSide != 0)
            BoxShadow(
              color: barColor.withValues(alpha: 0.3),
              blurRadius: 14,
            ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(35),
        child: Stack(
          children: <Widget>[
            // Live animated level fill inside the VOL rocker
            if (widget.levelFraction != null)
              Align(
                alignment: Alignment.bottomCenter,
                child: AnimatedFractionallySizedBox(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  heightFactor: widget.isMuted
                      ? 0.04
                      : widget.levelFraction!.clamp(0.0, 1.0),
                  widthFactor: 1.0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: <Color>[
                          barColor.withValues(alpha: 0.34),
                          barColor.withValues(alpha: 0.12),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Material(
              color: Colors.transparent,
              child: Column(
                children: <Widget>[
                  Expanded(
                    child: InkWell(
                      onTap: () => _pulseSide(1, widget.onTopTap),
                      child: AnimatedScale(
                        scale: _activeSide == 1 ? 1.22 : 1.0,
                        duration: const Duration(milliseconds: 120),
                        child: Center(
                          child: Icon(
                            widget.topIcon,
                            color: RemoteColors.textPrimary,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        widget.label,
                        style: TextStyle(
                          color: barColor.withValues(alpha: 0.9),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 2),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        transitionBuilder: (Widget child, Animation<double> a) =>
                            ScaleTransition(scale: a, child: child),
                        child: Text(
                          widget.badgeText,
                          key: ValueKey<String>(widget.badgeText),
                          style: TextStyle(
                            color: widget.isMuted
                                ? RemoteColors.statusRed
                                : RemoteColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () => _pulseSide(-1, widget.onBottomTap),
                      child: AnimatedScale(
                        scale: _activeSide == -1 ? 1.22 : 1.0,
                        duration: const Duration(milliseconds: 120),
                        child: Center(
                          child: Icon(
                            widget.bottomIcon,
                            color: RemoteColors.textPrimary,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
