import 'package:material_ui/material_ui.dart';

import '../controllers/remote_controller.dart';
import '../models/tv_device.dart';
import 'lg_brand_widgets.dart';
import 'remote_tokens.dart';

Future<void> showConnectionSheet(
  BuildContext context,
  RemoteController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF140F22),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext ctx) => _ConnectionSheet(controller: controller),
  );
}

class _ConnectionSheet extends StatefulWidget {
  const _ConnectionSheet({required this.controller});
  final RemoteController controller;

  @override
  State<_ConnectionSheet> createState() => _ConnectionSheetState();
}

class _ConnectionSheetState extends State<_ConnectionSheet> {
  final TextEditingController _ipController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _macController = TextEditingController();
  String? _formError;

  @override
  void initState() {
    super.initState();
    _ipController.text = widget.controller.activeDevice?.ip ?? '';
    _macController.text = widget.controller.activeDevice?.macAddress ?? '';
  }

  @override
  void dispose() {
    _ipController.dispose();
    _nameController.dispose();
    _macController.dispose();
    super.dispose();
  }

  Future<void> _submitManual() async {
    setState(() => _formError = null);
    final String? err = await widget.controller.connectManualIp(
      _ipController.text,
      friendlyName: _nameController.text,
      macAddress: _macController.text,
    );
    if (!mounted) return;
    if (err != null) {
      setState(() => _formError = err);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(
          left: 18,
          right: 18,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (BuildContext context, _) {
            final RemoteController c = widget.controller;
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      RadarScanOrb(scanning: c.isScanning),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'الاتصال بشاشة LG',
                              style: TextStyle(
                                color: RemoteColors.textPrimary,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              c.statusMessage,
                              style: const TextStyle(
                                color: RemoteColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: RemoteColors.lgRed,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: c.isScanning ? null : () => c.scanForTvs(),
                          icon: c.isScanning
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.wifi_find_rounded),
                          label: Text(
                            c.isScanning ? 'جاري البحث...' : 'بحث تلقائي على الواي فاي',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: RemoteColors.statusAmber,
                          side: const BorderSide(color: RemoteColors.statusAmber),
                          padding: const EdgeInsets.symmetric(
                              vertical: 12, horizontal: 12),
                        ),
                        onPressed: () {
                          if (c.isDemoMode) {
                            c.exitDemoMode();
                          } else {
                            c.enableDemoMode();
                          }
                          Navigator.of(context).pop();
                        },
                        child: Text(c.isDemoMode ? 'إنهاء التجربة' : 'معاينة'),
                      ),
                    ],
                  ),
                  if (c.discoveredTvs.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    const Text(
                      'الشاشات المكتشفة',
                      style: TextStyle(
                        color: RemoteColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final TvDevice tv in c.discoveredTvs)
                      _TvTile(
                        tv: tv,
                        isActive: c.activeDevice?.ip == tv.ip &&
                            c.phase == ConnectionPhase.connected,
                        onConnect: () {
                          c.connectToDevice(tv);
                          Navigator.of(context).pop();
                        },
                      ),
                  ],
                  if (c.savedTvs.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    const Text(
                      'الشاشات المحفوظة',
                      style: TextStyle(
                        color: RemoteColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final TvDevice tv in c.savedTvs)
                      _TvTile(
                        tv: tv,
                        isActive: c.activeDevice?.ip == tv.ip &&
                            c.phase == ConnectionPhase.connected,
                        onConnect: () {
                          c.connectToDevice(tv);
                          Navigator.of(context).pop();
                        },
                        onDelete: () => c.removeSavedTv(tv.ip),
                      ),
                  ],
                  const SizedBox(height: 16),
                  const Divider(color: RemoteColors.bodyBorder),
                  const SizedBox(height: 10),
                  const Text(
                    'إدخال يدوي (لو البحث التلقائي مالقاش الشاشة)',
                    style: TextStyle(
                      color: RemoteColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _ipController,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(color: RemoteColors.textPrimary),
                    decoration: _inputDecoration('عنوان IP الشاشة (مثال: 192.168.1.50)'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: TextField(
                          controller: _nameController,
                          style: const TextStyle(color: RemoteColors.textPrimary),
                          decoration: _inputDecoration('اسم الشاشة (اختياري)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _macController,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(color: RemoteColors.textPrimary),
                          decoration: _inputDecoration('MAC للتشغيل (اختياري)'),
                        ),
                      ),
                    ],
                  ),
                  if (_formError != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      _formError!,
                      style: const TextStyle(
                        color: RemoteColors.statusRed,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: RemoteColors.buttonHighlight,
                      foregroundColor: RemoteColors.textPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: _submitManual,
                    child: const Text('اتصال وحفظ الشاشة'),
                  ),
                  if (c.phase == ConnectionPhase.connected) ...<Widget>[
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () {
                        c.disconnect();
                        Navigator.of(context).pop();
                      },
                      child: const Text(
                        'فصل الاتصال الحالي',
                        style: TextStyle(color: RemoteColors.statusRed),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: RemoteColors.recessedSurface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: RemoteColors.bodyBorder),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'نصائح سريعة لعدم حدوث أي أخطاء:',
                          style: TextStyle(
                            color: RemoteColors.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          '1) لازم التليفون والشاشة يكونوا على نفس شبكة الواي فاي.\n'
                          '2) أول مرة هيتطلب منك تضغط "موافق / Accept" على شاشة LG.\n'
                          '3) لو الشاشة مابتظهرش: افتح إعدادات الشاشة ← الشبكة ← فعّل "LG Connect Apps".\n'
                          '4) عشان تفتح الشاشة وهي مطفية: فعّل "Mobile TV On / Wi-Fi" وأضف MAC.',
                          style: TextStyle(
                            color: RemoteColors.textSecondary,
                            fontSize: 12,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: RemoteColors.textMuted, fontSize: 12),
      filled: true,
      fillColor: RemoteColors.recessedSurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: RemoteColors.bodyBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: RemoteColors.lgRed),
      ),
    );
  }
}

class _TvTile extends StatelessWidget {
  const _TvTile({
    required this.tv,
    required this.isActive,
    required this.onConnect,
    this.onDelete,
  });

  final TvDevice tv;
  final bool isActive;
  final VoidCallback onConnect;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: RemoteColors.buttonSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isActive ? RemoteColors.statusGreen : RemoteColors.bodyBorder,
        ),
      ),
      child: ListTile(
        onTap: onConnect,
        leading: Icon(
          Icons.tv_rounded,
          color: isActive ? RemoteColors.statusGreen : RemoteColors.textPrimary,
        ),
        title: Text(
          tv.name,
          style: const TextStyle(
            color: RemoteColors.textPrimary,
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          '${tv.ip}${tv.clientKey != null ? ' • مقترن' : ''}',
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.right,
          style: const TextStyle(
            color: RemoteColors.textSecondary,
            fontSize: 12,
          ),
        ),
        trailing: onDelete != null
            ? IconButton(
                icon: const Icon(Icons.delete_outline_rounded,
                    color: RemoteColors.textMuted),
                onPressed: onDelete,
              )
            : const Icon(Icons.chevron_left_rounded,
                color: RemoteColors.textSecondary),
      ),
    );
  }
}

Future<void> showKeyboardSheet(
  BuildContext context,
  RemoteController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF140F22),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext ctx) => _KeyboardSheet(controller: controller),
  );
}

class _KeyboardSheet extends StatefulWidget {
  const _KeyboardSheet({required this.controller});
  final RemoteController controller;

  @override
  State<_KeyboardSheet> createState() => _KeyboardSheetState();
}

class _KeyboardSheetState extends State<_KeyboardSheet> {
  final TextEditingController _textController = TextEditingController();

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final String text = _textController.text;
    if (text.isEmpty) return;
    await widget.controller.sendText(text);
    _textController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(
          left: 18,
          right: 18,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              'كتابة نص على شاشة LG',
              style: TextStyle(
                color: RemoteColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'افتح خانة البحث في YouTube أو Netflix أو المتصفح واكتب هنا:',
              style: TextStyle(color: RemoteColors.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _textController,
              autofocus: true,
              style: const TextStyle(color: RemoteColors.textPrimary),
              onSubmitted: (_) => _send(),
              decoration: InputDecoration(
                hintText: 'اكتب كلمة البحث...',
                hintStyle: const TextStyle(color: RemoteColors.textMuted),
                filled: true,
                fillColor: RemoteColors.recessedSurface,
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: RemoteColors.bodyBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: RemoteColors.lgRed),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: RemoteColors.lgRed,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: _send,
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const Text('إرسال'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RemoteColors.textPrimary,
                      side: const BorderSide(color: RemoteColors.buttonBorder),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () => widget.controller.backspaceText(),
                    child: const Icon(Icons.backspace_outlined, size: 18),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: RemoteColors.statusGreen,
                      side: const BorderSide(color: RemoteColors.statusGreen),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () => widget.controller.enterText(),
                    child: const Text('بحث'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showInputsSheet(
  BuildContext context,
  RemoteController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF140F22),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext ctx) {
      return Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: ListenableBuilder(
            listenable: controller,
            builder: (BuildContext context, _) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'اختيار المصدر / المداخل (HDMI)',
                    style: TextStyle(
                      color: RemoteColors.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final TvInputSource input in controller.inputs)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: RemoteColors.buttonSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: RemoteColors.bodyBorder),
                      ),
                      child: ListTile(
                        leading: Icon(
                          input.id.contains('HDMI')
                              ? Icons.settings_input_hdmi_rounded
                              : Icons.live_tv_rounded,
                          color: input.connected
                              ? RemoteColors.statusGreen
                              : RemoteColors.textSecondary,
                        ),
                        title: Text(
                          input.label,
                          style: const TextStyle(
                            color: RemoteColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        trailing: input.connected
                            ? const Text(
                                'متصل',
                                style: TextStyle(
                                  color: RemoteColors.statusGreen,
                                  fontSize: 12,
                                ),
                              )
                            : null,
                        onTap: () {
                          controller.switchInput(input);
                          Navigator.of(context).pop();
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      );
    },
  );
}

Future<void> showSettingsSheet(
  BuildContext context,
  RemoteController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF140F22),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext ctx) => _SettingsSheet(controller: controller),
  );
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({required this.controller});
  final RemoteController controller;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  final TextEditingController _macController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _macController.text = widget.controller.activeDevice?.macAddress ?? '';
  }

  @override
  void dispose() {
    _macController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(
          left: 18,
          right: 18,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: ListenableBuilder(
          listenable: widget.controller,
          builder: (BuildContext context, _) {
            final RemoteController c = widget.controller;
            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'إعدادات الريموت',
                    style: TextStyle(
                      color: RemoteColors.textPrimary,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'اهتزاز عند الضغط على الأزرار',
                      style: TextStyle(color: RemoteColors.textPrimary),
                    ),
                    activeThumbColor: RemoteColors.lgRed,
                    value: c.hapticsEnabled,
                    onChanged: c.toggleHaptics,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'إبقاء شاشة التليفون مضاءة',
                      style: TextStyle(color: RemoteColors.textPrimary),
                    ),
                    activeThumbColor: RemoteColors.lgRed,
                    value: c.keepScreenOn,
                    onChanged: c.toggleKeepScreenOn,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      const Text(
                        'سرعة الماوس باد',
                        style: TextStyle(color: RemoteColors.textPrimary),
                      ),
                      Text(
                        '${c.trackpadSensitivity.toStringAsFixed(1)}x',
                        style: const TextStyle(
                          color: RemoteColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: c.trackpadSensitivity,
                    min: 0.7,
                    max: 3.2,
                    activeColor: RemoteColors.lgRed,
                    onChanged: c.updateTrackpadSensitivity,
                  ),
                  if (c.activeDevice != null) ...<Widget>[
                    const Divider(color: RemoteColors.bodyBorder),
                    const SizedBox(height: 6),
                    const Text(
                      'MAC Address لتشغيل الشاشة وهي مطفية (Wake-on-LAN):',
                      style: TextStyle(
                        color: RemoteColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: TextField(
                            controller: _macController,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(color: RemoteColors.textPrimary),
                            decoration: InputDecoration(
                              hintText: 'AA:BB:CC:DD:EE:FF',
                              hintStyle: const TextStyle(
                                color: RemoteColors.textMuted,
                                fontSize: 12,
                              ),
                              filled: true,
                              fillColor: RemoteColors.recessedSurface,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide:
                                    const BorderSide(color: RemoteColors.bodyBorder),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide:
                                    const BorderSide(color: RemoteColors.lgRed),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: RemoteColors.buttonHighlight,
                          ),
                          onPressed: () =>
                              c.saveMacForActiveTv(_macController.text),
                          child: const Text('حفظ'),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: RemoteColors.buttonHighlight,
                      foregroundColor: RemoteColors.textPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: () {
                      c.sendTestToast();
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.notifications_active_outlined, size: 18),
                    label: const Text('اختبار الاتصال (رسالة على التليفزيون)'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
