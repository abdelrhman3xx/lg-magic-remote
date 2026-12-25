import 'package:material_ui/material_ui.dart';

import '../controllers/remote_controller.dart';
import '../models/tv_device.dart';
import '../widgets/lg_brand_widgets.dart';
import '../widgets/navigation_pads.dart';
import '../widgets/remote_sheets.dart';
import '../widgets/remote_tokens.dart';

enum _PadMode { dpad, trackpad, numpad }

class RemoteScreen extends StatefulWidget {
  const RemoteScreen({super.key, required this.controller});

  final RemoteController controller;

  @override
  State<RemoteScreen> createState() => _RemoteScreenState();
}

class _RemoteScreenState extends State<RemoteScreen>
    with TickerProviderStateMixin {
  _PadMode _mode = _PadMode.dpad;
  late final AnimationController _auroraCtrl;
  late final AnimationController _entryCtrl;
  late final AnimationController _logoBumpCtrl;

  @override
  void initState() {
    super.initState();
    _auroraCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
    _entryCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    )..forward();
    _logoBumpCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _auroraCtrl.dispose();
    _entryCtrl.dispose();
    _logoBumpCtrl.dispose();
    super.dispose();
  }

  Color _statusDotColor(RemoteController c) {
    if (c.isDemoMode) return RemoteColors.statusAmber;
    switch (c.phase) {
      case ConnectionPhase.connected:
        return RemoteColors.statusGreen;
      case ConnectionPhase.connecting:
      case ConnectionPhase.pairing:
        return RemoteColors.statusAmber;
      case ConnectionPhase.error:
        return RemoteColors.statusRed;
      case ConnectionPhase.disconnected:
        return RemoteColors.violetAccent;
    }
  }

  String _statusTitle(RemoteController c) {
    if (c.isDemoMode) return 'وضع التجربة (معاينة)';
    switch (c.phase) {
      case ConnectionPhase.connected:
        return c.activeDevice?.name ?? 'متصل بشاشة LG';
      case ConnectionPhase.connecting:
        return 'جاري الاتصال...';
      case ConnectionPhase.pairing:
        return 'بانتظار الموافقة على الشاشة';
      case ConnectionPhase.error:
        return 'تعذر الاتصال — اضغط للتفاصيل';
      case ConnectionPhase.disconnected:
        return 'غير متصل — اضغط للاتصال';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AuroraBackdrop(
        animation: _auroraCtrl,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: widget.controller,
            builder: (BuildContext context, _) {
              final RemoteController c = widget.controller;
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    children: <Widget>[
                      _buildTopBar(context, c),
                      if (c.phase == ConnectionPhase.pairing)
                        _buildAlertBanner(
                          color: RemoteColors.statusAmber,
                          icon: Icons.tv_rounded,
                          text: 'اضغط "موافق / Accept" على رسالة الاقتران في شاشة LG',
                        ),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        transitionBuilder: (Widget child, Animation<double> a) =>
                            FadeTransition(
                          opacity: a,
                          child: ScaleTransition(
                            scale: Tween<double>(begin: 0.92, end: 1.0).animate(a),
                            child: child,
                          ),
                        ),
                        child: c.lastActionBanner != null
                            ? _buildToastPill(c.lastActionBanner!)
                            : const SizedBox(key: ValueKey<String>('empty'), height: 4),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 22),
                          child: FadeTransition(
                            opacity: CurvedAnimation(
                              parent: _entryCtrl,
                              curve: Curves.easeOut,
                            ),
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.05),
                                end: Offset.zero,
                              ).animate(
                                CurvedAnimation(
                                  parent: _entryCtrl,
                                  curve: Curves.easeOutCubic,
                                ),
                              ),
                              child: _buildRemoteChassis(context, c),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, RemoteController c) {
    final Color dotColor = _statusDotColor(c);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        child: Row(
          children: <Widget>[
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => showConnectionSheet(context, c),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: <Color>[
                        const Color(0xFF211834).withValues(alpha: 0.92),
                        const Color(0xFF150F24).withValues(alpha: 0.92),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: RemoteColors.buttonBorder.withValues(alpha: 0.72),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      AnimatedBuilder(
                        animation: _auroraCtrl,
                        builder: (BuildContext context, _) {
                          final double pulse =
                              0.55 + 0.45 * (0.5 - (_auroraCtrl.value - 0.5).abs()) * 2;
                          return Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: dotColor,
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: dotColor.withValues(alpha: 0.7 * pulse),
                                  blurRadius: 8 + 4 * pulse,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          _statusTitle(c),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: RemoteColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: RemoteColors.textSecondary,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _TopIconAction(
              icon: Icons.keyboard_rounded,
              tooltip: 'كتابة نص',
              onTap: () => showKeyboardSheet(context, c),
            ),
            const SizedBox(width: 6),
            _TopIconAction(
              icon: Icons.tune_rounded,
              tooltip: 'الإعدادات',
              onTap: () => showSettingsSheet(context, c),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertBanner({
    required Color color,
    required IconData icon,
    required String text,
  }) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 2, 16, 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToastPill(String text) {
    return Directionality(
      key: ValueKey<String>(text),
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[Color(0xFF332352), Color(0xFF231639)],
            ),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: RemoteColors.violetAccent.withValues(alpha: 0.55),
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: RemoteColors.violetAccent.withValues(alpha: 0.2),
                blurRadius: 12,
              ),
            ],
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: RemoteColors.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRemoteChassis(BuildContext context, RemoteController c) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(40),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              RemoteColors.bodyTop,
              RemoteColors.bodyMid,
              RemoteColors.bodyBottom,
            ],
          ),
          border: Border.all(
            color: RemoteColors.bodyBorder.withValues(alpha: 0.9),
            width: 1.4,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: const Color(0xFF5B21B6).withValues(alpha: 0.14),
              blurRadius: 34,
              spreadRadius: 1,
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.78),
              blurRadius: 28,
              offset: const Offset(0, 16),
            ),
          ],
        ),
        child: Column(
          children: <Widget>[
            _buildBrandHeroCard(context, c),
            const SizedBox(height: 16),
            _buildModeSwitcher(),
            const SizedBox(height: 14),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              transitionBuilder: (Widget child, Animation<double> a) =>
                  FadeTransition(
                opacity: a,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.94, end: 1.0).animate(
                    CurvedAnimation(parent: a, curve: Curves.easeOutCubic),
                  ),
                  child: child,
                ),
              ),
              child: switch (_mode) {
                _PadMode.dpad => MagicDPad(
                    key: const ValueKey<String>('dpad'),
                    onUp: () => c.sendButton('UP', label: 'أعلى'),
                    onDown: () => c.sendButton('DOWN', label: 'أسفل'),
                    onLeft: () => c.sendButton('LEFT', label: 'يسار'),
                    onRight: () => c.sendButton('RIGHT', label: 'يمين'),
                    onOk: () => c.sendButton('ENTER', label: 'OK'),
                    onWheelScroll: c.scrollPointer,
                  ),
                _PadMode.trackpad => TrackpadSurface(
                    key: const ValueKey<String>('trackpad'),
                    onMove: c.movePointer,
                    onClick: c.clickPointer,
                    onScroll: c.scrollPointer,
                    isDemoMode: c.isDemoMode,
                    demoCursorX: c.demoCursorX,
                    demoCursorY: c.demoCursorY,
                    pointerReady: c.pointerReady,
                  ),
                _PadMode.numpad => NumberPad(
                    key: const ValueKey<String>('numpad'),
                    onDigit: (String d) => c.sendButton(d, label: 'رقم $d'),
                    onGuide: () => c.sendButton('GUIDE', label: 'الدليل'),
                    onList: () => c.sendButton('LIST', label: 'القائمة'),
                  ),
              },
            ),
            const SizedBox(height: 16),
            _buildNavDock(c),
            const SizedBox(height: 18),
            _buildRockersRow(context, c),
            const SizedBox(height: 18),
            _buildMediaDock(c),
            const SizedBox(height: 14),
            _buildColorButtonsRow(c),
            const SizedBox(height: 18),
            _buildAppsGrid(c),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                const LgLogoMark(size: 16, showWordmark: false),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      "Life's Good • webOS Magic",
                      maxLines: 1,
                      style: TextStyle(
                        color: RemoteColors.textMuted.withValues(alpha: 0.9),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBrandHeroCard(BuildContext context, RemoteController c) {
    final Color aura = c.isConnectedOrDemo
        ? (c.powerOn ? RemoteColors.lgRed : RemoteColors.violetAccent)
        : RemoteColors.violetAccent;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF281C40), Color(0xFF140E22)],
        ),
        border: Border.all(
          color: RemoteColors.violetAccent.withValues(alpha: 0.24),
        ),
      ),
      child: Row(
        children: <Widget>[
          // Interactive LG Emblem — tapping triggers playful bounce + toast
          Expanded(
            child: GestureDetector(
              onTap: () {
                _logoBumpCtrl.forward(from: 0);
                c.sendTestToast();
              },
              child: AnimatedBuilder(
                animation: _logoBumpCtrl,
                builder: (BuildContext context, Widget? child) {
                  final double s =
                      1.0 + 0.14 * (1 - (_logoBumpCtrl.value * 2 - 1).abs());
                  return Transform.scale(
                    scale: _logoBumpCtrl.isAnimating ? s : 1.0,
                    child: child,
                  );
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    LgLogoMark(size: 30, glowColor: aura),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        c.isConnectedOrDemo
                            ? (c.isMuted
                                ? 'MUTE • CH ${c.channelNumber}'
                                : 'VOL ${c.volume} • CH ${c.channelNumber}')
                            : 'Magic Remote',
                        maxLines: 1,
                        style: TextStyle(
                          color: c.isMuted
                              ? RemoteColors.statusRed
                              : RemoteColors.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          TactileButton(
            width: 36,
            height: 36,
            isCircle: true,
            semanticsLabel: 'المداخل HDMI',
            onTap: () => showInputsSheet(context, c),
            child: const Icon(Icons.input_rounded,
                color: RemoteColors.textPrimary, size: 17),
          ),
          const SizedBox(width: 6),
          TactileButton(
            width: 36,
            height: 36,
            isCircle: true,
            semanticsLabel: 'إعدادات الشاشة',
            onTap: () => c.sendButton('MENU', label: 'إعدادات الشاشة'),
            child: const Icon(Icons.settings_outlined,
                color: RemoteColors.textPrimary, size: 17),
          ),
          const SizedBox(width: 6),
          TactileButton(
            width: 42,
            height: 42,
            isCircle: true,
            color: RemoteColors.lgRed,
            pressedColor: const Color(0xFF9F1239),
            borderColor: const Color(0xFFFF8BA7),
            glowColor: const Color(0xFFFF2E63),
            shadowColor: RemoteColors.lgPowerGlow,
            semanticsLabel: 'تشغيل أو إطفاء الشاشة',
            onTap: c.pressPower,
            child: const Icon(
              Icons.power_settings_new_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeSwitcher() {
    final Alignment indicatorAlign = switch (_mode) {
      _PadMode.dpad => Alignment.centerLeft,
      _PadMode.trackpad => Alignment.center,
      _PadMode.numpad => Alignment.centerRight,
    };

    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: RemoteColors.recessedSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: RemoteColors.buttonBorder.withValues(alpha: 0.72),
        ),
      ),
      child: Stack(
        children: <Widget>[
          // Gliding violet-plum selection pill
          AnimatedAlign(
            alignment: indicatorAlign,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            child: FractionallySizedBox(
              widthFactor: 1 / 3,
              heightFactor: 1.0,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(
                    colors: <Color>[Color(0xFF6D28D9), Color(0xFF9D174D)],
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: RemoteColors.violetAccent.withValues(alpha: 0.35),
                      blurRadius: 10,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: <Widget>[
              _ModeTab(
                label: 'الأسهم',
                icon: Icons.gamepad_outlined,
                selected: _mode == _PadMode.dpad,
                onTap: () => setState(() => _mode = _PadMode.dpad),
              ),
              _ModeTab(
                label: 'ماوس باد',
                icon: Icons.auto_awesome_rounded,
                selected: _mode == _PadMode.trackpad,
                onTap: () => setState(() => _mode = _PadMode.trackpad),
              ),
              _ModeTab(
                label: '123',
                icon: Icons.dialpad_rounded,
                selected: _mode == _PadMode.numpad,
                onTap: () => setState(() => _mode = _PadMode.numpad),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNavDock(RemoteController c) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: RemoteColors.recessedSurface.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: RemoteColors.bodyBorder.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _LabelIconButton(
              icon: Icons.undo_rounded,
              label: 'BACK',
              onTap: () => c.sendButton('BACK', label: 'رجوع'),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _LabelIconButton(
              icon: Icons.home_rounded,
              label: 'HOME',
              highlight: true,
              onTap: () => c.sendButton('HOME', label: 'الرئيسية'),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _LabelIconButton(
              icon: Icons.info_outline_rounded,
              label: 'INFO',
              onTap: () => c.sendButton('INFO', label: 'معلومات'),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _LabelIconButton(
              icon: Icons.close_rounded,
              label: 'EXIT',
              onTap: () => c.sendButton('EXIT', label: 'خروج'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRockersRow(BuildContext context, RemoteController c) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        RockerPill(
          label: 'VOL',
          badgeText: c.isMuted ? 'MUTE' : '${c.volume}',
          levelFraction: c.volume / 100.0,
          accentColor: RemoteColors.violetAccent,
          isMuted: c.isMuted,
          topIcon: Icons.add_rounded,
          bottomIcon: Icons.remove_rounded,
          onTopTap: c.volumeUp,
          onBottomTap: c.volumeDown,
        ),
        Column(
          children: <Widget>[
            TactileButton(
              width: 56,
              height: 48,
              borderRadius: BorderRadius.circular(24),
              color: c.isMuted
                  ? RemoteColors.lgRed.withValues(alpha: 0.32)
                  : RemoteColors.buttonSurface,
              borderColor:
                  c.isMuted ? RemoteColors.lgRed : RemoteColors.buttonBorder,
              glowColor: c.isMuted ? RemoteColors.lgRed : RemoteColors.violetAccent,
              semanticsLabel: 'كتم الصوت',
              onTap: c.toggleMute,
              child: Icon(
                c.isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                color: c.isMuted
                    ? RemoteColors.statusRed
                    : RemoteColors.textPrimary,
                size: 22,
              ),
            ),
            const SizedBox(height: 12),
            TactileButton(
              width: 58,
              height: 48,
              borderRadius: BorderRadius.circular(24),
              color: const Color(0xFF2D2047),
              borderColor: RemoteColors.violetAccent.withValues(alpha: 0.55),
              semanticsLabel: 'بحث وكتابة',
              onTap: () => showKeyboardSheet(context, c),
              child: const Icon(
                Icons.mic_none_rounded,
                color: RemoteColors.textPrimary,
                size: 22,
              ),
            ),
            const SizedBox(height: 12),
            TactileButton(
              width: 56,
              height: 42,
              borderRadius: BorderRadius.circular(14),
              semanticsLabel: 'قائمة سريعة',
              onTap: () => c.sendButton('QMENU', label: 'القائمة السريعة'),
              child: const Text(
                'Q.MENU',
                style: TextStyle(
                  color: RemoteColors.textSecondary,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ],
        ),
        RockerPill(
          label: 'CH',
          badgeText: c.channelNumber,
          accentColor: const Color(0xFFE879F9),
          topIcon: Icons.keyboard_arrow_up_rounded,
          bottomIcon: Icons.keyboard_arrow_down_rounded,
          onTopTap: c.channelUp,
          onBottomTap: c.channelDown,
        ),
      ],
    );
  }

  Widget _buildMediaDock(RemoteController c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: RemoteColors.recessedSurface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: RemoteColors.bodyBorder.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: <Widget>[
          _MediaBtn(
            icon: Icons.fast_rewind_rounded,
            label: 'ترجيع',
            onTap: () => c.mediaAction('REWIND'),
          ),
          const SizedBox(width: 4),
          _MediaBtn(
            icon: Icons.play_arrow_rounded,
            label: 'تشغيل',
            onTap: () => c.mediaAction('PLAY'),
          ),
          const SizedBox(width: 4),
          _MediaBtn(
            icon: Icons.pause_rounded,
            label: 'إيقاف مؤقت',
            onTap: () => c.mediaAction('PAUSE'),
          ),
          const SizedBox(width: 4),
          _MediaBtn(
            icon: Icons.stop_rounded,
            label: 'إيقاف',
            onTap: () => c.mediaAction('STOP'),
          ),
          const SizedBox(width: 4),
          _MediaBtn(
            icon: Icons.fast_forward_rounded,
            label: 'تقديم',
            onTap: () => c.mediaAction('FASTFORWARD'),
          ),
        ],
      ),
    );
  }

  Widget _buildColorButtonsRow(RemoteController c) {
    return Row(
      children: <Widget>[
        _ColorDotKey(
          color: RemoteColors.keyRed,
          label: 'أحمر',
          onTap: () => c.sendButton('RED', label: 'الزر الأحمر'),
        ),
        const SizedBox(width: 10),
        _ColorDotKey(
          color: RemoteColors.keyGreen,
          label: 'أخضر',
          onTap: () => c.sendButton('GREEN', label: 'الزر الأخضر'),
        ),
        const SizedBox(width: 10),
        _ColorDotKey(
          color: RemoteColors.keyYellow,
          label: 'أصفر',
          onTap: () => c.sendButton('YELLOW', label: 'الزر الأصفر'),
        ),
        const SizedBox(width: 10),
        _ColorDotKey(
          color: RemoteColors.keyBlue,
          label: 'أزرق',
          onTap: () => c.sendButton('BLUE', label: 'الزر الأزرق'),
        ),
      ],
    );
  }

  Widget _buildAppsGrid(RemoteController c) {
    const List<TvApp> apps = TvApp.defaults;
    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(child: _AppKey(app: apps[0], onTap: () => c.launchQuickApp(apps[0]))),
            const SizedBox(width: 8),
            Expanded(child: _AppKey(app: apps[1], onTap: () => c.launchQuickApp(apps[1]))),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(child: _AppKey(app: apps[2], onTap: () => c.launchQuickApp(apps[2]))),
            const SizedBox(width: 8),
            Expanded(child: _AppKey(app: apps[3], onTap: () => c.launchQuickApp(apps[3]))),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(child: _AppKey(app: apps[4], onTap: () => c.launchQuickApp(apps[4]))),
            const SizedBox(width: 8),
            Expanded(child: _AppKey(app: apps[5], onTap: () => c.launchQuickApp(apps[5]))),
          ],
        ),
      ],
    );
  }
}

class _TopIconAction extends StatelessWidget {
  const _TopIconAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: TactileButton(
        width: 42,
        height: 42,
        borderRadius: BorderRadius.circular(15),
        color: const Color(0xFF1D152E),
        borderColor: RemoteColors.buttonBorder,
        onTap: onTap,
        child: Icon(icon, color: RemoteColors.textPrimary, size: 20),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  icon,
                  size: 13,
                  color: selected
                      ? Colors.white
                      : RemoteColors.textMuted,
                ),
                const SizedBox(width: 3),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        color: selected
                            ? Colors.white
                            : RemoteColors.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LabelIconButton extends StatelessWidget {
  const _LabelIconButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return TactileButton(
      height: 48,
      borderRadius: BorderRadius.circular(14),
      color: highlight ? const Color(0xFF31224F) : RemoteColors.buttonSurface,
      borderColor: highlight
          ? RemoteColors.violetAccent.withValues(alpha: 0.65)
          : RemoteColors.buttonBorder,
      semanticsLabel: label,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(icon, color: RemoteColors.textPrimary, size: 18),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: highlight
                  ? RemoteColors.textPrimary
                  : RemoteColors.textSecondary,
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _MediaBtn extends StatelessWidget {
  const _MediaBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: TactileButton(
        height: 38,
        borderRadius: BorderRadius.circular(12),
        color: Colors.transparent,
        pressedColor: RemoteColors.buttonHighlight,
        borderColor: Colors.transparent,
        shadowColor: Colors.transparent,
        semanticsLabel: label,
        onTap: onTap,
        child: Icon(icon, color: RemoteColors.textPrimary, size: 20),
      ),
    );
  }
}

class _ColorDotKey extends StatelessWidget {
  const _ColorDotKey({
    required this.color,
    required this.label,
    required this.onTap,
  });

  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: TactileButton(
        height: 16,
        borderRadius: BorderRadius.circular(9),
        color: color,
        pressedColor: color.withValues(alpha: 0.72),
        borderColor: Colors.white.withValues(alpha: 0.24),
        glowColor: color,
        shadowColor: color.withValues(alpha: 0.28),
        semanticsLabel: label,
        onTap: onTap,
        child: const SizedBox.shrink(),
      ),
    );
  }
}

class _AppKey extends StatelessWidget {
  const _AppKey({required this.app, required this.onTap});

  final TvApp app;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color accent = Color(app.accentColorValue);
    return TactileButton(
      height: 45,
      borderRadius: BorderRadius.circular(14),
      color: Color.lerp(const Color(0xFF1A1428), Color(app.brandColorValue), 0.55)!,
      pressedColor: Color.lerp(const Color(0xFF2B1F42), accent, 0.22)!,
      borderColor: accent.withValues(alpha: 0.42),
      glowColor: accent,
      semanticsLabel: app.title,
      onTap: onTap,
      child: Text(
        app.shortLabel ?? app.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: accent,
          fontSize: 13,
          fontWeight: FontWeight.w800,
          letterSpacing: app.id == 'netflix' || app.id == 'com.mbc.shahid.lg'
              ? 1.1
              : 0.3,
        ),
      ),
    );
  }
}
