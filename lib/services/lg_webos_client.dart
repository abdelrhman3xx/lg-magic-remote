import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/tv_device.dart';

class LgWebosEvent {
  const LgWebosEvent({
    required this.phase,
    this.message,
    this.clientKey,
    this.usedPort,
    this.usedTls,
    this.pointerReady,
    this.volume,
    this.isMuted,
    this.channelNumber,
    this.channelName,
    this.modelName,
    this.installedApps,
    this.inputs,
  });

  final ConnectionPhase? phase;
  final String? message;
  final String? clientKey;
  final int? usedPort;
  final bool? usedTls;
  final bool? pointerReady;
  final int? volume;
  final bool? isMuted;
  final String? channelNumber;
  final String? channelName;
  final String? modelName;
  final List<TvApp>? installedApps;
  final List<TvInputSource>? inputs;
}

class LgWebosClient {
  static const List<String> _permissions = <String>[
    'LAUNCH',
    'LAUNCH_WEBAPP',
    'APP_TO_APP',
    'CLOSE',
    'TEST_OPEN',
    'TEST_PROTECTED',
    'CONTROL_AUDIO',
    'CONTROL_DISPLAY',
    'CONTROL_INPUT_JOYSTICK',
    'CONTROL_INPUT_MEDIA_RECORDING',
    'CONTROL_INPUT_MEDIA_PLAYBACK',
    'CONTROL_INPUT_TV',
    'CONTROL_POWER',
    'READ_APP_STATUS',
    'READ_CURRENT_CHANNEL',
    'READ_INPUT_DEVICE_LIST',
    'READ_NETWORK_STATE',
    'READ_RUNNING_APPS',
    'READ_TV_CHANNEL_LIST',
    'WRITE_NOTIFICATION_TOAST',
    'READ_POWER_STATE',
    'READ_COUNTRY_INFO',
    'READ_SETTINGS',
    'CONTROL_INPUT_TEXT',
    'CONTROL_MOUSE_AND_KEYBOARD',
    'READ_INSTALLED_APPS',
  ];

  final StreamController<LgWebosEvent> _events =
      StreamController<LgWebosEvent>.broadcast();
  Stream<LgWebosEvent> get events => _events.stream;

  WebSocket? _mainSocket;
  WebSocket? _pointerSocket;
  StreamSubscription<dynamic>? _mainSub;
  StreamSubscription<dynamic>? _pointerSub;
  HttpClient? _httpClient;

  final Map<String, Completer<Map<String, dynamic>>> _pending =
      <String, Completer<Map<String, dynamic>>>{};
  final Set<String> _subscriptionIds = <String>{};

  int _requestSeq = 0;
  int _generation = 0;
  String? _registerId;
  String? _volumeSubId;
  String? _channelSubId;
  bool _pointerConnecting = false;
  bool _pointerReady = false;
  bool _isRegistered = false;
  TvDevice? _activeDevice;

  double _accumDx = 0;
  double _accumDy = 0;
  Timer? _pointerFlushTimer;

  bool get isConnected => _isRegistered && _mainSocket != null;
  bool get isPointerReady => _pointerReady && _pointerSocket != null;

  static Map<String, dynamic> buildRegisterPayload({String? clientKey}) {
    final Map<String, dynamic> payload = <String, dynamic>{
      'forcePairing': false,
      'pairingType': 'PROMPT',
      'manifest': <String, dynamic>{
        'manifestVersion': 1,
        'appVersion': '1.1',
        'permissions': _permissions,
      },
    };
    if (clientKey != null && clientKey.trim().isNotEmpty) {
      payload['client-key'] = clientKey.trim();
    }
    return payload;
  }

  static String formatPointerMove(double dx, double dy, {bool down = false}) {
    return 'type:move\ndx:${dx.round()}\ndy:${dy.round()}\ndown:${down ? 1 : 0}\n\n';
  }

  static String formatPointerScroll(double dx, double dy) {
    return 'type:scroll\ndx:${dx.round()}\ndy:${dy.round()}\n\n';
  }

  static String formatPointerClick() => 'type:click\n\n';

  static String formatPointerButton(String name) => 'type:button\nname:$name\n\n';

  Future<void> connect(TvDevice device) async {
    await disconnect(silent: true);
    final int gen = ++_generation;
    _activeDevice = device;

    _emit(
      const LgWebosEvent(
        phase: ConnectionPhase.connecting,
        message: 'جاري الاتصال بشاشة LG...',
      ),
    );

    final List<({int port, bool tls})> candidates = device.useTls
        ? <({int port, bool tls})>[
            (port: device.port, tls: true),
            (port: 3000, tls: false),
          ]
        : <({int port, bool tls})>[
            (port: device.port, tls: false),
            (port: 3001, tls: true),
          ];

    _httpClient = _createTvHttpClient(device.ip);

    WebSocket? connectedSocket;
    ({int port, bool tls})? selected;
    Object? lastError;

    for (final ({int port, bool tls}) candidate in candidates) {
      if (gen != _generation) return;
      final String scheme = candidate.tls ? 'wss' : 'ws';
      final String uri = '$scheme://${device.ip}:${candidate.port}';
      try {
        final WebSocket ws = await WebSocket.connect(
          uri,
          customClient: candidate.tls ? _httpClient : null,
        ).timeout(const Duration(seconds: 4));
        ws.pingInterval = const Duration(seconds: 10);
        connectedSocket = ws;
        selected = candidate;
        break;
      } catch (e) {
        lastError = e;
      }
    }

    if (gen != _generation) {
      try {
        await connectedSocket?.close();
      } catch (_) {}
      return;
    }

    if (connectedSocket == null || selected == null) {
      _emit(
        LgWebosEvent(
          phase: ConnectionPhase.error,
          message: _friendlyConnectError(lastError),
        ),
      );
      return;
    }

    _mainSocket = connectedSocket;
    _emit(
      LgWebosEvent(
        phase: ConnectionPhase.connecting,
        usedPort: selected.port,
        usedTls: selected.tls,
        message: 'تم فتح الاتصال، جاري إرسال طلب الاقتران...',
      ),
    );

    _mainSub = connectedSocket.listen(
      (dynamic data) => _handleMainMessage(data, gen, device, selected!),
      onError: (_) {
        if (gen != _generation) return;
        _cleanupSockets();
        _emit(
          const LgWebosEvent(
            phase: ConnectionPhase.error,
            pointerReady: false,
            message: 'انقطع الاتصال بالشاشة. تأكد إن التليفون والشاشة على نفس الواي فاي.',
          ),
        );
      },
      onDone: () {
        if (gen != _generation) return;
        final bool wasRegistered = _isRegistered;
        _cleanupSockets();
        _emit(
          LgWebosEvent(
            phase: ConnectionPhase.disconnected,
            pointerReady: false,
            message: wasRegistered
                ? 'تم قطع الاتصال بشاشة LG'
                : 'الشاشة أغلقت الاتصال قبل إتمام الاقتران',
          ),
        );
      },
      cancelOnError: true,
    );

    _registerId = _nextId('reg');
    _sendJson(<String, dynamic>{
      'type': 'register',
      'id': _registerId,
      'payload': buildRegisterPayload(clientKey: device.clientKey),
    });
  }

  void _handleMainMessage(
    dynamic raw,
    int gen,
    TvDevice device,
    ({int port, bool tls}) selected,
  ) {
    if (gen != _generation) return;
    if (raw is! String) return;

    Map<String, dynamic> msg;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;
      msg = decoded;
    } catch (_) {
      return;
    }

    final String type = (msg['type'] as String?) ?? '';
    final String id = (msg['id'] as String?) ?? '';
    final Map<String, dynamic> payload = msg['payload'] is Map<String, dynamic>
        ? (msg['payload'] as Map<String, dynamic>)
        : <String, dynamic>{};

    if (type == 'registered' && id == _registerId) {
      _isRegistered = true;
      final String? newKey = payload['client-key'] as String?;
      _emit(
        LgWebosEvent(
          phase: ConnectionPhase.connected,
          clientKey: newKey ?? device.clientKey,
          usedPort: selected.port,
          usedTls: selected.tls,
          message: 'متصل بنجاح بشاشة ${device.name}',
        ),
      );
      unawaited(_postRegisterBootstrap(gen));
      return;
    }

    if (type == 'response' && id == _registerId) {
      final String pairingType = (payload['pairingType'] as String?) ?? '';
      if (pairingType == 'PROMPT') {
        _emit(
          const LgWebosEvent(
            phase: ConnectionPhase.pairing,
            message: 'من فضلك اضغط "موافق / Accept" على رسالة الاقتران في شاشة LG',
          ),
        );
      }
      return;
    }

    if (type == 'error' && id == _registerId) {
      final String errText = (msg['error'] as String?) ?? '';
      _emit(
        LgWebosEvent(
          phase: ConnectionPhase.error,
          message: _friendlyPairingError(errText),
        ),
      );
      unawaited(disconnect(silent: true));
      return;
    }

    if (_volumeSubId != null && id == _volumeSubId && type == 'response') {
      _handleVolumePayload(payload);
      return;
    }

    if (_channelSubId != null && id == _channelSubId && type == 'response') {
      final String? numStr = payload['channelNumber']?.toString();
      final String? nameStr = payload['channelName']?.toString();
      if (numStr != null || nameStr != null) {
        _emit(
          LgWebosEvent(
            phase: null,
            channelNumber: numStr,
            channelName: nameStr,
          ),
        );
      }
      return;
    }

    final Completer<Map<String, dynamic>>? completer = _pending.remove(id);
    if (completer != null && !completer.isCompleted) {
      if (type == 'error') {
        completer.completeError(
          Exception((msg['error'] as String?) ?? 'خطأ غير متوقع من الشاشة'),
        );
      } else {
        completer.complete(payload);
      }
    }
  }

  void _handleVolumePayload(Map<String, dynamic> payload) {
    final Map<String, dynamic>? status = payload['volumeStatus'] is Map<String, dynamic>
        ? (payload['volumeStatus'] as Map<String, dynamic>)
        : null;
    final dynamic volRaw = status?['volume'] ?? payload['volume'];
    final dynamic mutedRaw = status?['muteStatus'] ?? payload['muted'];
    final int? volume = volRaw is num ? volRaw.toInt().clamp(0, 100) : null;
    final bool? muted = mutedRaw is bool ? mutedRaw : null;
    if (volume != null || muted != null) {
      _emit(LgWebosEvent(phase: null, volume: volume, isMuted: muted));
    }
  }

  Future<void> _postRegisterBootstrap(int gen) async {
    if (gen != _generation || !isConnected) return;
    await Future.wait<void>(<Future<void>>[
      _ensurePointerSocket(gen),
      _subscribeVolume(),
      _subscribeChannel(),
      fetchSystemInfo(),
      fetchInstalledApps(),
      fetchInputs(),
    ]);
  }

  Future<void> _ensurePointerSocket(int gen) async {
    if (gen != _generation || !isConnected || _pointerConnecting) return;
    if (_pointerSocket != null && _pointerReady) return;
    _pointerConnecting = true;
    try {
      final Map<String, dynamic> res = await _request(
        'ssap://com.webos.service.networkinput/getPointerInputSocket',
        timeout: const Duration(seconds: 5),
      );
      final String? socketPath = res['socketPath'] as String?;
      if (socketPath == null || socketPath.isEmpty || gen != _generation) {
        return;
      }

      final bool isTls = socketPath.startsWith('wss://');
      final WebSocket pws = await WebSocket.connect(
        socketPath,
        customClient: isTls ? _httpClient : null,
      ).timeout(const Duration(seconds: 5));
      pws.pingInterval = const Duration(seconds: 10);

      if (gen != _generation) {
        await pws.close();
        return;
      }

      await _pointerSub?.cancel();
      try {
        await _pointerSocket?.close();
      } catch (_) {}

      _pointerSocket = pws;
      _pointerReady = true;
      _emit(const LgWebosEvent(phase: null, pointerReady: true));

      _pointerSub = pws.listen(
        (_) {},
        onError: (_) {
          if (gen != _generation) return;
          _pointerReady = false;
          _pointerSocket = null;
          _emit(const LgWebosEvent(phase: null, pointerReady: false));
        },
        onDone: () {
          if (gen != _generation) return;
          _pointerReady = false;
          _pointerSocket = null;
          _emit(const LgWebosEvent(phase: null, pointerReady: false));
        },
        cancelOnError: true,
      );
    } catch (_) {
      _pointerReady = false;
    } finally {
      _pointerConnecting = false;
    }
  }

  Future<void> _subscribeVolume() async {
    if (!isConnected) return;
    final String id = _nextId('sub_vol');
    _volumeSubId = id;
    _subscriptionIds.add(id);
    _sendJson(<String, dynamic>{
      'type': 'subscribe',
      'id': id,
      'uri': 'ssap://audio/getVolume',
    });
  }

  Future<void> _subscribeChannel() async {
    if (!isConnected) return;
    final String id = _nextId('sub_ch');
    _channelSubId = id;
    _subscriptionIds.add(id);
    _sendJson(<String, dynamic>{
      'type': 'subscribe',
      'id': id,
      'uri': 'ssap://tv/getCurrentChannel',
    });
  }

  Future<void> fetchSystemInfo() async {
    if (!isConnected) return;
    try {
      final Map<String, dynamic> info = await _request(
        'ssap://system/getSystemInfo',
        timeout: const Duration(seconds: 4),
      );
      final String? model = info['modelName'] as String?;
      if (model != null && model.trim().isNotEmpty) {
        _emit(LgWebosEvent(phase: null, modelName: model.trim()));
      }
    } catch (_) {
      // Optional info only.
    }
  }

  Future<void> fetchInstalledApps() async {
    if (!isConnected) return;
    try {
      final Map<String, dynamic> res = await _request(
        'ssap://com.webos.applicationManager/listLaunchPoints',
        timeout: const Duration(seconds: 6),
      );
      final List<dynamic> list =
          (res['launchPoints'] as List<dynamic>?) ?? <dynamic>[];
      final List<TvApp> apps = <TvApp>[];
      for (final dynamic item in list) {
        if (item is Map<String, dynamic>) {
          final String id = (item['id'] as String?)?.trim() ?? '';
          final String title = (item['title'] as String?)?.trim() ?? '';
          if (id.isNotEmpty && title.isNotEmpty) {
            apps.add(TvApp(id: id, title: title));
          }
        }
      }
      if (apps.isNotEmpty) {
        _emit(LgWebosEvent(phase: null, installedApps: apps));
      }
    } catch (_) {
      // Defaults remain available.
    }
  }

  Future<void> fetchInputs() async {
    if (!isConnected) return;
    try {
      final Map<String, dynamic> res = await _request(
        'ssap://tv/getExternalInputList',
        timeout: const Duration(seconds: 5),
      );
      final List<dynamic> devices =
          (res['devices'] as List<dynamic>?) ?? <dynamic>[];
      final List<TvInputSource> inputs = <TvInputSource>[];
      for (final dynamic item in devices) {
        if (item is Map<String, dynamic>) {
          final String id = (item['id'] as String?)?.trim() ?? '';
          final String label = (item['label'] as String?)?.trim() ?? id;
          final String? appId = (item['appId'] as String?)?.trim();
          final bool connected = (item['connected'] as bool?) ?? false;
          if (id.isNotEmpty) {
            inputs.add(
              TvInputSource(
                id: id,
                label: label,
                appId: appId,
                connected: connected,
              ),
            );
          }
        }
      }
      if (inputs.isNotEmpty) {
        _emit(LgWebosEvent(phase: null, inputs: inputs));
      }
    } catch (_) {
      // Defaults remain available.
    }
  }

  void movePointer(double dx, double dy) {
    if (!isConnected) return;
    _accumDx += dx;
    _accumDy += dy;
    _pointerFlushTimer ??= Timer(const Duration(milliseconds: 16), () {
      _pointerFlushTimer = null;
      final double mx = _accumDx;
      final double my = _accumDy;
      _accumDx = 0;
      _accumDy = 0;
      if (mx.abs() < 0.5 && my.abs() < 0.5) return;
      _sendPointer(formatPointerMove(mx, my));
    });
  }

  void clickPointer() {
    if (!isConnected) return;
    if (isPointerReady) {
      _sendPointer(formatPointerClick());
    } else {
      unawaited(sendButton('ENTER'));
    }
  }

  void scrollPointer(double dy) {
    if (!isConnected || dy.abs() < 0.5) return;
    if (isPointerReady) {
      _sendPointer(formatPointerScroll(0, dy));
    } else {
      unawaited(sendButton(dy > 0 ? 'UP' : 'DOWN'));
    }
  }

  Future<void> sendButton(String name) async {
    if (!isConnected) return;
    if (isPointerReady) {
      _sendPointer(formatPointerButton(name));
      return;
    }

    await _ensurePointerSocket(_generation);
    if (isPointerReady) {
      _sendPointer(formatPointerButton(name));
      return;
    }

    // Fallback to SSAP endpoints when pointer socket is unavailable.
    switch (name) {
      case 'VOLUMEUP':
        await volumeUp();
      case 'VOLUMEDOWN':
        await volumeDown();
      case 'CHANNELUP':
        await channelUp();
      case 'CHANNELDOWN':
        await channelDown();
      case 'PLAY':
        await play();
      case 'PAUSE':
        await pause();
      case 'STOP':
        await stop();
      case 'REWIND':
        await rewind();
      case 'FASTFORWARD':
        await fastForward();
      default:
        break;
    }
  }

  Future<void> volumeUp() => _safeFire('ssap://audio/volumeUp');
  Future<void> volumeDown() => _safeFire('ssap://audio/volumeDown');
  Future<void> setMute(bool muted) =>
      _safeFire('ssap://audio/setMute', payload: <String, dynamic>{'mute': muted});
  Future<void> channelUp() => _safeFire('ssap://tv/channelUp');
  Future<void> channelDown() => _safeFire('ssap://tv/channelDown');
  Future<void> powerOff() => _safeFire('ssap://system/turnOff');
  Future<void> play() => _safeFire('ssap://media.controls/play');
  Future<void> pause() => _safeFire('ssap://media.controls/pause');
  Future<void> stop() => _safeFire('ssap://media.controls/stop');
  Future<void> rewind() => _safeFire('ssap://media.controls/rewind');
  Future<void> fastForward() => _safeFire('ssap://media.controls/fastForward');

  Future<void> launchApp(String appId) => _safeFire(
        'ssap://system.launcher/launch',
        payload: <String, dynamic>{'id': appId},
      );

  Future<void> switchInput(String inputId) => _safeFire(
        'ssap://tv/switchInput',
        payload: <String, dynamic>{'inputId': inputId},
      );

  Future<void> insertText(String text, {bool replace = false}) => _safeFire(
        'ssap://com.webos.service.ime/insertText',
        payload: <String, dynamic>{
          'text': text,
          'replace': replace ? 1 : 0,
        },
      );

  Future<void> deleteCharacters({int count = 1}) => _safeFire(
        'ssap://com.webos.service.ime/deleteCharacters',
        payload: <String, dynamic>{'count': count},
      );

  Future<void> sendEnter() => _safeFire('ssap://com.webos.service.ime/sendEnterKey');

  Future<void> createToast(String message) => _safeFire(
        'ssap://system.notifications/createToast',
        payload: <String, dynamic>{'message': message},
      );

  Future<void> _safeFire(
    String uri, {
    Map<String, dynamic>? payload,
  }) async {
    if (!isConnected) return;
    try {
      await _request(
        uri,
        payload: payload,
        timeout: const Duration(seconds: 4),
      );
    } catch (_) {
      // Errors shouldn't crash button taps.
    }
  }

  Future<Map<String, dynamic>> _request(
    String uri, {
    Map<String, dynamic>? payload,
    Duration timeout = const Duration(seconds: 5),
  }) {
    final String id = _nextId('req');
    final Completer<Map<String, dynamic>> completer =
        Completer<Map<String, dynamic>>();
    _pending[id] = completer;

    final Map<String, dynamic> msg = <String, dynamic>{
      'type': 'request',
      'id': id,
      'uri': uri,
      'payload': ?payload,
    };

    if (!_sendJson(msg)) {
      _pending.remove(id);
      if (!completer.isCompleted) {
        completer.completeError(Exception('لا يوجد اتصال نشط بالشاشة'));
      }
      return completer.future;
    }

    return completer.future.timeout(
      timeout,
      onTimeout: () {
        _pending.remove(id);
        throw TimeoutException('انتهت مهلة انتظار رد الشاشة');
      },
    );
  }

  bool _sendJson(Map<String, dynamic> msg) {
    final WebSocket? socket = _mainSocket;
    if (socket == null || socket.readyState != WebSocket.open) {
      return false;
    }
    try {
      socket.add(jsonEncode(msg));
      return true;
    } catch (_) {
      return false;
    }
  }

  void _sendPointer(String frame) {
    final WebSocket? socket = _pointerSocket;
    if (socket == null || socket.readyState != WebSocket.open) {
      unawaited(_ensurePointerSocket(_generation));
      return;
    }
    try {
      socket.add(frame);
    } catch (_) {
      _pointerReady = false;
      unawaited(_ensurePointerSocket(_generation));
    }
  }

  Future<void> disconnect({bool silent = false}) async {
    _generation++;
    _cleanupSockets();
    if (!silent) {
      _emit(
        const LgWebosEvent(
          phase: ConnectionPhase.disconnected,
          pointerReady: false,
          message: 'تم فصل الاتصال',
        ),
      );
    }
  }

  void _cleanupSockets() {
    _pointerFlushTimer?.cancel();
    _pointerFlushTimer = null;
    _accumDx = 0;
    _accumDy = 0;

    for (final Completer<Map<String, dynamic>> c in _pending.values) {
      if (!c.isCompleted) {
        c.completeError(Exception('تم إغلاق الاتصال'));
      }
    }
    _pending.clear();
    _subscriptionIds.clear();
    _volumeSubId = null;
    _channelSubId = null;
    _registerId = null;
    _isRegistered = false;
    _pointerReady = false;
    _pointerConnecting = false;

    final StreamSubscription<dynamic>? ps = _pointerSub;
    final StreamSubscription<dynamic>? ms = _mainSub;
    _pointerSub = null;
    _mainSub = null;
    unawaited(ps?.cancel());
    unawaited(ms?.cancel());

    try {
      _pointerSocket?.close();
    } catch (_) {}
    try {
      _mainSocket?.close();
    } catch (_) {}
    _pointerSocket = null;
    _mainSocket = null;

    _httpClient?.close(force: true);
    _httpClient = null;
  }

  HttpClient _createTvHttpClient(String allowedHost) {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4);
    // LG webOS TVs use self-signed TLS certificates on local LAN port 3001.
    client.badCertificateCallback =
        (X509Certificate cert, String host, int port) {
      return host == allowedHost;
    };
    return client;
  }

  String _nextId(String prefix) {
    _requestSeq++;
    return '${prefix}_$_requestSeq';
  }

  void _emit(LgWebosEvent event) {
    if (!_events.isClosed) {
      _events.add(event);
    }
  }

  String _friendlyConnectError(Object? err) {
    final String text = err?.toString().toLowerCase() ?? '';
    if (text.contains('refused')) {
      return 'الشاشة رفضت الاتصال. تأكد إن ميزة "LG Connect Apps" مفعلة في إعدادات الشبكة بالشاشة.';
    }
    if (text.contains('timeout') || text.contains('timed out')) {
      return 'مفيش رد من الشاشة. تأكد إن الشاشة مفتوحة والتليفون على نفس شبكة الواي فاي.';
    }
    if (text.contains('network is unreachable') || text.contains('failed host lookup')) {
      return 'مفيش اتصال بالشبكة المحلية. شغّل الواي فاي وجرب تاني.';
    }
    return 'تعذّر الاتصال بـ ${_activeDevice?.ip ?? "الشاشة"}. راجع الـ IP وجرب تاني.';
  }

  String _friendlyPairingError(String raw) {
    final String lower = raw.toLowerCase();
    if (lower.contains('rejected') || lower.contains('403')) {
      return 'تم رفض الاقتران على الشاشة. اضغط "إعادة الاتصال" ووافق على الرسالة اللي هتظهر في التليفزيون.';
    }
    return 'حصلت مشكلة أثناء الاقتران بالشاشة. جرب تاني بعد ثواني.';
  }

  Future<void> dispose() async {
    await disconnect(silent: true);
    await _events.close();
  }
}
