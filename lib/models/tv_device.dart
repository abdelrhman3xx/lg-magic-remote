enum ConnectionPhase {
  disconnected,
  connecting,
  pairing,
  connected,
  error,
}

class TvDevice {
  const TvDevice({
    required this.ip,
    required this.name,
    this.port = 3001,
    this.useTls = true,
    this.clientKey,
    this.macAddress,
    this.lastConnectedIso,
  });

  final String ip;
  final String name;
  final int port;
  final bool useTls;
  final String? clientKey;
  final String? macAddress;
  final String? lastConnectedIso;

  TvDevice copyWith({
    String? ip,
    String? name,
    int? port,
    bool? useTls,
    String? clientKey,
    bool clearClientKey = false,
    String? macAddress,
    String? lastConnectedIso,
  }) {
    return TvDevice(
      ip: ip ?? this.ip,
      name: name ?? this.name,
      port: port ?? this.port,
      useTls: useTls ?? this.useTls,
      clientKey: clearClientKey ? null : (clientKey ?? this.clientKey),
      macAddress: macAddress ?? this.macAddress,
      lastConnectedIso: lastConnectedIso ?? this.lastConnectedIso,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'ip': ip,
      'name': name,
      'port': port,
      'useTls': useTls,
      if (clientKey != null && clientKey!.isNotEmpty) 'clientKey': clientKey,
      if (macAddress != null && macAddress!.isNotEmpty) 'macAddress': macAddress,
      if (lastConnectedIso != null) 'lastConnectedIso': lastConnectedIso,
    };
  }

  factory TvDevice.fromJson(Map<String, dynamic> json) {
    return TvDevice(
      ip: (json['ip'] as String?)?.trim() ?? '',
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? (json['name'] as String).trim()
          : 'LG Smart TV',
      port: (json['port'] as num?)?.toInt() ?? 3001,
      useTls: (json['useTls'] as bool?) ?? true,
      clientKey: json['clientKey'] as String?,
      macAddress: json['macAddress'] as String?,
      lastConnectedIso: json['lastConnectedIso'] as String?,
    );
  }
}

class TvApp {
  const TvApp({
    required this.id,
    required this.title,
    this.shortLabel,
    this.brandColorValue = 0xFF2B2F36,
    this.accentColorValue = 0xFFFFFFFF,
    this.aliases = const <String>[],
  });

  final String id;
  final String title;
  final String? shortLabel;
  final int brandColorValue;
  final int accentColorValue;
  final List<String> aliases;

  static const List<TvApp> defaults = <TvApp>[
    TvApp(
      id: 'netflix',
      title: 'Netflix',
      shortLabel: 'NETFLIX',
      brandColorValue: 0xFF141414,
      accentColorValue: 0xFFE50914,
      aliases: <String>['netflix'],
    ),
    TvApp(
      id: 'amazon',
      title: 'Prime Video',
      shortLabel: 'prime video',
      brandColorValue: 0xFF0E1A26,
      accentColorValue: 0xFF00A8E1,
      aliases: <String>['amazon', 'prime'],
    ),
    TvApp(
      id: 'youtube.leanback.v4',
      title: 'YouTube',
      shortLabel: 'YouTube',
      brandColorValue: 0xFF1A1414,
      accentColorValue: 0xFFFF1A1A,
      aliases: <String>['youtube'],
    ),
    TvApp(
      id: 'com.disney.disneyplus-prod',
      title: 'Disney+',
      shortLabel: 'Disney+',
      brandColorValue: 0xFF0E1B3A,
      accentColorValue: 0xFF4CA5FF,
      aliases: <String>['disney'],
    ),
    TvApp(
      id: 'com.mbc.shahid.lg',
      title: 'Shahid',
      shortLabel: 'SHAHID',
      brandColorValue: 0xFF0B241B,
      accentColorValue: 0xFF00CC83,
      aliases: <String>['shahid', 'mbc'],
    ),
    TvApp(
      id: 'com.webos.app.browser',
      title: 'المتصفح',
      shortLabel: 'Browser',
      brandColorValue: 0xFF18202B,
      accentColorValue: 0xFF60A5FA,
      aliases: <String>['browser', 'web'],
    ),
  ];
}

class TvInputSource {
  const TvInputSource({
    required this.id,
    required this.label,
    this.appId,
    this.connected = false,
  });

  final String id;
  final String label;
  final String? appId;
  final bool connected;

  static const List<TvInputSource> defaults = <TvInputSource>[
    TvInputSource(id: 'HDMI_1', label: 'HDMI 1', appId: 'com.webos.app.hdmi1', connected: true),
    TvInputSource(id: 'HDMI_2', label: 'HDMI 2', appId: 'com.webos.app.hdmi2'),
    TvInputSource(id: 'HDMI_3', label: 'HDMI 3', appId: 'com.webos.app.hdmi3'),
    TvInputSource(id: 'LIVE_TV', label: 'التلفزيون المباشر', appId: 'com.webos.app.livetv'),
  ];
}
