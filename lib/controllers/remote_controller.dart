import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/tv_device.dart';
import '../services/lg_discovery.dart';
import '../services/lg_webos_client.dart';
import '../services/platform_bridge.dart';
import '../services/storage_service.dart';
import '../services/wake_on_lan.dart';

class RemoteController extends ChangeNotifier {
  RemoteController({
    StorageService? storage,
    LgDiscoveryService? discovery,
    LgWebosClient? client,
  })  : _storage = storage ?? StorageService(),
        _discovery = discovery ?? LgDiscoveryService(),
        _client = client ?? LgWebosClient() {
    _eventSub = _client.events.listen(_onClientEvent);
  }

  final StorageService _storage;
  final LgDiscoveryService _discovery;
  final LgWebosClient _client;
  StreamSubscription<LgWebosEvent>? _eventSub;

  RemotePreferences _prefs = const RemotePreferences();
  List<TvDevice> _discoveredTvs = <TvDevice>[];
  TvDevice? _activeDevice;
  ConnectionPhase _phase = ConnectionPhase.disconnected;
  bool _isScanning = false;
  bool _isDemoMode = false;
  bool _pointerReady = false;
  bool _powerOn = true;
  int _volume = 18;
  bool _isMuted = false;
  String _channelNumber = '05';
  String _channelName = 'MBC Masr';
  String? _tvModel;
  String _statusMessage = 'غير متصل — اضغط "بحث عن الشاشة" أو جرّب وضع المعاينة';
  String? _lastActionBanner;
  Timer? _bannerTimer;
  double _demoCursorX = 0.5;
  double _demoCursorY = 0.5;
  List<TvApp> _installedApps = <TvApp>[];
  List<TvInputSource> _inputs = TvInputSource.defaults;

  // Getters
  RemotePreferences get prefs => _prefs;
  List<TvDevice> get savedTvs => _prefs.savedTvs;
  List<TvDevice> get discoveredTvs => _discoveredTvs;
  TvDevice? get activeDevice => _activeDevice;
  ConnectionPhase get phase => _phase;
  bool get isScanning => _isScanning;
  bool get isDemoMode => _isDemoMode;
  bool get isConnectedOrDemo => _phase == ConnectionPhase.connected || _isDemoMode;
  bool get pointerReady => _isDemoMode || _pointerReady;
  bool get powerOn => _powerOn;
  int get volume => _volume;
  bool get isMuted => _isMuted;
  String get channelNumber => _channelNumber;
  String get channelName => _channelName;
  String? get tvModel => _tvModel;
  String get statusMessage => _statusMessage;
  String? get lastActionBanner => _lastActionBanner;
  double get demoCursorX => _demoCursorX;
  double get demoCursorY => _demoCursorY;
  List<TvInputSource> get inputs => _inputs;
  bool get hapticsEnabled => _prefs.hapticsEnabled;
  bool get keepScreenOn => _prefs.keepScreenOn;
  double get trackpadSensitivity => _prefs.trackpadSensitivity;

  Future<void> init() async {
    _prefs = await _storage.load();
    await PlatformBridge.setKeepScreenOn(_prefs.keepScreenOn);
    if (_prefs.lastTvIp != null) {
      for (final TvDevice t in _prefs.savedTvs) {
        if (t.ip == _prefs.lastTvIp) {
          _activeDevice = t;
          break;
        }
      }
    }
    notifyListeners();

    if (_prefs.demoModeOnStartup) {
      enableDemoMode(silent: true);
    } else if (_activeDevice != null) {
      unawaited(connectToDevice(_activeDevice!));
    }
  }

  void _onClientEvent(LgWebosEvent event) {
    bool changed = false;

    if (event.phase != null) {
      _phase = event.phase!;
      if (_phase == ConnectionPhase.connected) {
        _isDemoMode = false;
        _powerOn = true;
      }
      changed = true;
    }

    if (event.message != null) {
      _statusMessage = event.message!;
      changed = true;
    }

    if (event.pointerReady != null) {
      _pointerReady = event.pointerReady!;
      changed = true;
    }

    if (event.volume != null) {
      _volume = event.volume!;
      changed = true;
    }

    if (event.isMuted != null) {
      _isMuted = event.isMuted!;
      changed = true;
    }

    if (event.channelNumber != null) {
      _channelNumber = event.channelNumber!;
      changed = true;
    }

    if (event.channelName != null) {
      _channelName = event.channelName!;
      changed = true;
    }

    if (event.modelName != null) {
      _tvModel = event.modelName;
      changed = true;
    }

    if (event.installedApps != null) {
      _installedApps = event.installedApps!;
      changed = true;
    }

    if (event.inputs != null) {
      _inputs = event.inputs!;
      changed = true;
    }

    if (_activeDevice != null &&
        (event.clientKey != null || event.usedPort != null || event.usedTls != null)) {
      final TvDevice updated = _activeDevice!.copyWith(
        clientKey: event.clientKey ?? _activeDevice!.clientKey,
        port: event.usedPort ?? _activeDevice!.port,
        useTls: event.usedTls ?? _activeDevice!.useTls,
        name: event.modelName != null
            ? 'LG ${event.modelName}'
            : _activeDevice!.name,
        lastConnectedIso: _phase == ConnectionPhase.connected
            ? DateTime.now().toIso8601String()
            : _activeDevice!.lastConnectedIso,
      );
      _activeDevice = updated;
      unawaited(_upsertSavedTv(updated));
      changed = true;
    }

    if (changed) notifyListeners();
  }

  Future<void> _upsertSavedTv(TvDevice device) async {
    final List<TvDevice> list = List<TvDevice>.from(_prefs.savedTvs);
    final int idx = list.indexWhere((TvDevice d) => d.ip == device.ip);
    if (idx >= 0) {
      list[idx] = device;
    } else {
      list.insert(0, device);
    }
    _prefs = _prefs.copyWith(savedTvs: list, lastTvIp: device.ip);
    await _storage.save(_prefs);
  }

  Future<void> scanForTvs() async {
    if (_isScanning) return;
    _isScanning = true;
    _statusMessage = 'جاري البحث عن شاشات LG على الواي فاي...';
    notifyListeners();

    try {
      final List<TvDevice> found = await _discovery.discover();
      _discoveredTvs = found.map((TvDevice d) {
        final TvDevice? saved = _findSaved(d.ip);
        if (saved != null) {
          return saved.copyWith(name: d.name.contains('LG Smart TV (') ? saved.name : d.name);
        }
        return d;
      }).toList();

      if (_discoveredTvs.isEmpty) {
        _statusMessage = 'لم نجد شاشة تلقائياً — يمكنك إدخال IP الشاشة يدوياً أو تفعيل المعاينة.';
      } else {
        _statusMessage = 'تم العثور على ${_discoveredTvs.length} شاشة LG على الشبكة!';
      }
    } catch (_) {
      _statusMessage = 'حدث خطأ أثناء البحث. تأكد من تشغيل الواي فاي وجرب تاني.';
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  Future<void> connectToDevice(TvDevice device) async {
    _isDemoMode = false;
    final TvDevice? saved = _findSaved(device.ip);
    final TvDevice target = saved != null
        ? device.copyWith(
            clientKey: device.clientKey ?? saved.clientKey,
            macAddress: device.macAddress ?? saved.macAddress,
            port: saved.port,
            useTls: saved.useTls,
          )
        : device;

    _activeDevice = target;
    await _upsertSavedTv(target);
    notifyListeners();
    await _client.connect(target);
  }

  Future<String?> connectManualIp(
    String rawIp, {
    String? friendlyName,
    String? macAddress,
  }) async {
    final String ip = rawIp.trim();
    if (!LgDiscoveryService.isValidIpv4(ip)) {
      return 'عنوان الـ IP غير صحيح (مثال: 192.168.1.50)';
    }

    String? normalizedMac;
    if (macAddress != null && macAddress.trim().isNotEmpty) {
      normalizedMac = WakeOnLanService.normalizeMac(macAddress.trim());
      if (normalizedMac == null) {
        return 'عنوان الـ MAC غير صحيح (مثال: AA:BB:CC:DD:EE:FF)';
      }
    }

    final TvDevice? saved = _findSaved(ip);
    final TvDevice device = TvDevice(
      ip: ip,
      name: (friendlyName?.trim().isNotEmpty == true)
          ? friendlyName!.trim()
          : (saved?.name ?? 'LG Smart TV'),
      port: saved?.port ?? 3001,
      useTls: saved?.useTls ?? true,
      clientKey: saved?.clientKey,
      macAddress: normalizedMac ?? saved?.macAddress,
    );

    await connectToDevice(device);
    return null;
  }

  Future<void> disconnect() async {
    _isDemoMode = false;
    await _client.disconnect();
    _statusMessage = 'غير متصل — اختر شاشتك للاتصال';
    notifyListeners();
  }

  Future<void> removeSavedTv(String ip) async {
    final List<TvDevice> updated =
        _prefs.savedTvs.where((TvDevice t) => t.ip != ip).toList();
    _prefs = _prefs.copyWith(
      savedTvs: updated,
      clearLastTvIp: _prefs.lastTvIp == ip,
    );
    await _storage.save(_prefs);
    if (_activeDevice?.ip == ip) {
      await _client.disconnect(silent: true);
      _activeDevice = null;
      _phase = ConnectionPhase.disconnected;
      _statusMessage = 'تم حذف الشاشة المحفوظة';
    }
    notifyListeners();
  }

  Future<void> saveMacForActiveTv(String rawMac) async {
    final String? normalized = WakeOnLanService.normalizeMac(rawMac);
    if (normalized == null || _activeDevice == null) return;
    final TvDevice updated = _activeDevice!.copyWith(macAddress: normalized);
    _activeDevice = updated;
    await _upsertSavedTv(updated);
    _showBanner('تم حفظ عنوان MAC لتشغيل الشاشة عن بُعد');
    notifyListeners();
  }

  void enableDemoMode({bool silent = false}) {
    _isDemoMode = true;
    _phase = ConnectionPhase.disconnected;
    _powerOn = true;
    _pointerReady = true;
    _tvModel = 'OLED55C3 (معاينة)';
    _statusMessage = 'وضع التجربة مفعّل — كل الأزرار والماوس باد شغالة للمعاينة';
    if (!silent) {
      _showBanner('وضع التجربة شغّال: جرّب الأزرار والماوس باد');
    }
    notifyListeners();
  }

  void exitDemoMode() {
    _isDemoMode = false;
    _pointerReady = false;
    _statusMessage = 'غير متصل — ابحث عن شاشتك للاتصال الحقيقي';
    notifyListeners();
  }

  Future<void> toggleHaptics(bool value) async {
    _prefs = _prefs.copyWith(hapticsEnabled: value);
    await _storage.save(_prefs);
    notifyListeners();
  }

  Future<void> toggleKeepScreenOn(bool value) async {
    _prefs = _prefs.copyWith(keepScreenOn: value);
    await PlatformBridge.setKeepScreenOn(value);
    await _storage.save(_prefs);
    notifyListeners();
  }

  Future<void> updateTrackpadSensitivity(double value) async {
    _prefs = _prefs.copyWith(trackpadSensitivity: value.clamp(0.7, 3.2));
    await _storage.save(_prefs);
    notifyListeners();
  }

  // ---- Remote Actions ----

  Future<void> _tapHaptic({bool strong = false}) async {
    if (!_prefs.hapticsEnabled) return;
    try {
      if (strong) {
        await HapticFeedback.mediumImpact();
      } else {
        await HapticFeedback.selectionClick();
      }
    } catch (_) {}
  }

  void _showBanner(String text) {
    _lastActionBanner = text;
    _bannerTimer?.cancel();
    _bannerTimer = Timer(const Duration(milliseconds: 1900), () {
      _lastActionBanner = null;
      notifyListeners();
    });
    notifyListeners();
  }

  bool _requireActiveConnection() {
    if (isConnectedOrDemo) return true;
    _showBanner('وصّل الشاشة الأول أو فعّل وضع التجربة');
    return false;
  }

  Future<void> pressPower() async {
    await _tapHaptic(strong: true);
    if (_isDemoMode) {
      _powerOn = !_powerOn;
      _showBanner(_powerOn ? 'تشغيل الشاشة (معاينة)' : 'إطفاء الشاشة (معاينة)');
      notifyListeners();
      return;
    }

    if (_phase == ConnectionPhase.connected) {
      await _client.powerOff();
      _showBanner('تم إرسال أمر إطفاء الشاشة');
      return;
    }

    final String? mac = _activeDevice?.macAddress;
    if (mac != null && mac.isNotEmpty) {
      final bool sent = await WakeOnLanService.wake(mac, tvIp: _activeDevice?.ip);
      _showBanner(
        sent
            ? 'تم إرسال إشارة تشغيل للشاشة (Wake-on-LAN)'
            : 'تعذر إرسال إشارة التشغيل — تأكد من الشبكة',
      );
      if (sent && _activeDevice != null) {
        Future<void>.delayed(
          const Duration(seconds: 4),
          () => unawaited(connectToDevice(_activeDevice!)),
        );
      }
    } else {
      _showBanner('لتشغيل الشاشة وهي مطفية أضف MAC Address من الإعدادات');
    }
  }

  Future<void> sendButton(String code, {String? label}) async {
    await _tapHaptic();
    if (!_requireActiveConnection()) return;
    if (_isDemoMode) {
      _showBanner(label ?? code);
      return;
    }
    await _client.sendButton(code);
  }

  Future<void> volumeUp() async {
    unawaited(_tapHaptic());
    if (!_requireActiveConnection()) return;
    if (_isDemoMode) {
      _isMuted = false;
      _volume = (_volume + 1).clamp(0, 100);
      _showBanner('الصوت: $_volume');
      return;
    }
    await _client.volumeUp();
  }

  Future<void> volumeDown() async {
    unawaited(_tapHaptic());
    if (!_requireActiveConnection()) return;
    if (_isDemoMode) {
      _isMuted = false;
      _volume = (_volume - 1).clamp(0, 100);
      _showBanner('الصوت: $_volume');
      return;
    }
    await _client.volumeDown();
  }

  Future<void> toggleMute() async {
    unawaited(_tapHaptic(strong: true));
    if (!_requireActiveConnection()) return;
    final bool next = !_isMuted;
    if (_isDemoMode) {
      _isMuted = next;
      _showBanner(next ? 'تم كتم الصوت' : 'تم تشغيل الصوت');
      return;
    }
    _isMuted = next;
    notifyListeners();
    await _client.setMute(next);
  }

  Future<void> channelUp() async {
    unawaited(_tapHaptic());
    if (!_requireActiveConnection()) return;
    if (_isDemoMode) {
      final int current = int.tryParse(_channelNumber) ?? 1;
      _channelNumber = ((current % 99) + 1).toString().padLeft(2, '0');
      _channelName = 'قناة $_channelNumber';
      _showBanner('القناة: $_channelNumber');
      return;
    }
    await _client.channelUp();
  }

  Future<void> channelDown() async {
    unawaited(_tapHaptic());
    if (!_requireActiveConnection()) return;
    if (_isDemoMode) {
      final int current = int.tryParse(_channelNumber) ?? 1;
      _channelNumber = (current <= 1 ? 99 : current - 1).toString().padLeft(2, '0');
      _channelName = 'قناة $_channelNumber';
      _showBanner('القناة: $_channelNumber');
      return;
    }
    await _client.channelDown();
  }

  void movePointer(double dx, double dy) {
    if (!isConnectedOrDemo) return;
    final double scaledDx = dx * _prefs.trackpadSensitivity;
    final double scaledDy = dy * _prefs.trackpadSensitivity;
    if (_isDemoMode) {
      _demoCursorX = (_demoCursorX + (scaledDx / 260)).clamp(0.05, 0.95);
      _demoCursorY = (_demoCursorY + (scaledDy / 170)).clamp(0.08, 0.92);
      notifyListeners();
      return;
    }
    _client.movePointer(scaledDx, scaledDy);
  }

  Future<void> clickPointer() async {
    await _tapHaptic();
    if (!_requireActiveConnection()) return;
    if (_isDemoMode) {
      _showBanner('نقرة ماوس (OK)');
      return;
    }
    _client.clickPointer();
  }

  void scrollPointer(double dy) {
    if (!isConnectedOrDemo) return;
    if (_isDemoMode) {
      _showBanner(dy > 0 ? 'تمرير لأسفل' : 'تمرير لأعلى');
      return;
    }
    _client.scrollPointer(dy);
  }

  Future<void> mediaAction(String action) async {
    await _tapHaptic();
    if (!_requireActiveConnection()) return;
    if (_isDemoMode) {
      _showBanner('ميديا: $action');
      return;
    }
    switch (action) {
      case 'PLAY':
        await _client.play();
      case 'PAUSE':
        await _client.pause();
      case 'STOP':
        await _client.stop();
      case 'REWIND':
        await _client.rewind();
      case 'FASTFORWARD':
        await _client.fastForward();
    }
  }

  Future<void> launchQuickApp(TvApp app) async {
    await _tapHaptic(strong: true);
    if (!_requireActiveConnection()) return;
    if (_isDemoMode) {
      _showBanner('فتح تطبيق ${app.title}');
      return;
    }
    final String resolvedId = _resolveInstalledAppId(app);
    await _client.launchApp(resolvedId);
    _showBanner('جاري فتح ${app.title}...');
  }

  String _resolveInstalledAppId(TvApp requested) {
    for (final TvApp live in _installedApps) {
      if (live.id == requested.id) return live.id;
      final String liveLower = '${live.id} ${live.title}'.toLowerCase();
      for (final String alias in requested.aliases) {
        if (liveLower.contains(alias.toLowerCase())) {
          return live.id;
        }
      }
    }
    return requested.id;
  }

  Future<void> switchInput(TvInputSource source) async {
    await _tapHaptic(strong: true);
    if (!_requireActiveConnection()) return;
    if (_isDemoMode) {
      _showBanner('تم التبديل إلى ${source.label}');
      return;
    }
    if (source.appId != null && source.appId!.isNotEmpty) {
      await _client.launchApp(source.appId!);
    } else {
      await _client.switchInput(source.id);
    }
    _showBanner('تبديل المدخل: ${source.label}');
  }

  Future<void> sendText(String text) async {
    await _tapHaptic();
    if (!_requireActiveConnection() || text.isEmpty) return;
    if (_isDemoMode) {
      _showBanner('تم إرسال النص: $text');
      return;
    }
    await _client.insertText(text);
    _showBanner('تم إرسال النص للشاشة');
  }

  Future<void> backspaceText() async {
    await _tapHaptic();
    if (!_requireActiveConnection()) return;
    if (_isDemoMode) {
      _showBanner('حذف حرف');
      return;
    }
    await _client.deleteCharacters(count: 1);
  }

  Future<void> enterText() async {
    await _tapHaptic(strong: true);
    if (!_requireActiveConnection()) return;
    if (_isDemoMode) {
      _showBanner('تنفيذ بحث / Enter');
      return;
    }
    await _client.sendEnter();
  }

  Future<void> sendTestToast() async {
    await _tapHaptic();
    if (!_requireActiveConnection()) return;
    if (_isDemoMode) {
      _showBanner('تم إرسال إشعار تجريبي للشاشة');
      return;
    }
    await _client.createToast('أهلاً! ريموت LG متصل بنجاح 📺');
    _showBanner('شوف شاشة التليفزيون — اتبعتلك إشعار!');
  }

  TvDevice? _findSaved(String ip) {
    for (final TvDevice d in _prefs.savedTvs) {
      if (d.ip == ip) return d;
    }
    return null;
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    unawaited(_eventSub?.cancel());
    unawaited(_client.dispose());
    super.dispose();
  }
}
