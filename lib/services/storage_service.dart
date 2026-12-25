import 'dart:convert';
import 'dart:io';

import '../models/tv_device.dart';
import 'platform_bridge.dart';

class RemotePreferences {
  const RemotePreferences({
    this.savedTvs = const <TvDevice>[],
    this.lastTvIp,
    this.hapticsEnabled = true,
    this.keepScreenOn = true,
    this.trackpadSensitivity = 1.65,
    this.demoModeOnStartup = false,
  });

  final List<TvDevice> savedTvs;
  final String? lastTvIp;
  final bool hapticsEnabled;
  final bool keepScreenOn;
  final double trackpadSensitivity;
  final bool demoModeOnStartup;

  RemotePreferences copyWith({
    List<TvDevice>? savedTvs,
    String? lastTvIp,
    bool clearLastTvIp = false,
    bool? hapticsEnabled,
    bool? keepScreenOn,
    double? trackpadSensitivity,
    bool? demoModeOnStartup,
  }) {
    return RemotePreferences(
      savedTvs: savedTvs ?? this.savedTvs,
      lastTvIp: clearLastTvIp ? null : (lastTvIp ?? this.lastTvIp),
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      keepScreenOn: keepScreenOn ?? this.keepScreenOn,
      trackpadSensitivity: trackpadSensitivity ?? this.trackpadSensitivity,
      demoModeOnStartup: demoModeOnStartup ?? this.demoModeOnStartup,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'savedTvs': savedTvs.map((TvDevice t) => t.toJson()).toList(),
      'lastTvIp': lastTvIp,
      'hapticsEnabled': hapticsEnabled,
      'keepScreenOn': keepScreenOn,
      'trackpadSensitivity': trackpadSensitivity,
      'demoModeOnStartup': demoModeOnStartup,
    };
  }

  factory RemotePreferences.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawTvs = (json['savedTvs'] as List<dynamic>?) ?? <dynamic>[];
    final List<TvDevice> tvs = <TvDevice>[];
    for (final dynamic item in rawTvs) {
      if (item is Map<String, dynamic>) {
        final TvDevice parsed = TvDevice.fromJson(item);
        if (parsed.ip.isNotEmpty) {
          tvs.add(parsed);
        }
      }
    }
    return RemotePreferences(
      savedTvs: tvs,
      lastTvIp: json['lastTvIp'] as String?,
      hapticsEnabled: (json['hapticsEnabled'] as bool?) ?? true,
      keepScreenOn: (json['keepScreenOn'] as bool?) ?? true,
      trackpadSensitivity: ((json['trackpadSensitivity'] as num?)?.toDouble() ?? 1.65)
          .clamp(0.7, 3.2),
      demoModeOnStartup: (json['demoModeOnStartup'] as bool?) ?? false,
    );
  }
}

class StorageService {
  StorageService({this.fileOverride});

  final File? fileOverride;
  File? _resolvedFile;
  RemotePreferences _memoryFallback = const RemotePreferences();

  Future<File?> _getFile() async {
    if (fileOverride != null) return fileOverride;
    if (_resolvedFile != null) return _resolvedFile;
    final String? dir = await PlatformBridge.getAppDataDir();
    if (dir == null || dir.isEmpty) return null;
    _resolvedFile = File('$dir/lg_remote_store.json');
    return _resolvedFile;
  }

  Future<RemotePreferences> load() async {
    try {
      final File? file = await _getFile();
      if (file == null || !await file.exists()) {
        return _memoryFallback;
      }
      final String raw = await file.readAsString();
      if (raw.trim().isEmpty) return _memoryFallback;
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        _memoryFallback = RemotePreferences.fromJson(decoded);
      }
      return _memoryFallback;
    } catch (_) {
      return _memoryFallback;
    }
  }

  Future<void> save(RemotePreferences prefs) async {
    _memoryFallback = prefs;
    try {
      final File? file = await _getFile();
      if (file == null) return;
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(prefs.toJson()), flush: true);
    } catch (_) {
      // Keep memory state alive even if disk write fails.
    }
  }
}
