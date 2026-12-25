import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/tv_device.dart';
import 'platform_bridge.dart';

class LgDiscoveryService {
  static const String _ssdpAddress = '239.255.255.250';
  static const int _ssdpPort = 1900;
  static const String _lgServiceType = 'urn:lge-com:service:webos-second-screen:1';

  Future<List<TvDevice>> discover({
    Duration ssdpTimeout = const Duration(seconds: 3),
    bool enableSubnetFallback = true,
  }) async {
    final Map<String, TvDevice> found = <String, TvDevice>{};

    await PlatformBridge.acquireMulticastLock();
    try {
      await _discoverViaSsdp(found, ssdpTimeout);
      if (found.isEmpty && enableSubnetFallback) {
        await _discoverViaSubnetScan(found);
      }
    } finally {
      await PlatformBridge.releaseMulticastLock();
    }

    final List<TvDevice> result = found.values.toList()
      ..sort((TvDevice a, TvDevice b) => a.name.compareTo(b.name));
    return result;
  }

  Future<void> _discoverViaSsdp(
    Map<String, TvDevice> found,
    Duration timeout,
  ) async {
    RawDatagramSocket? socket;
    StreamSubscription<RawSocketEvent>? sub;
    final Set<String> descriptionUrls = <String>{};

    try {
      socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        0,
        reuseAddress: true,
      );
      socket.broadcastEnabled = true;

      sub = socket.listen((RawSocketEvent event) {
        if (event != RawSocketEvent.read) return;
        final Datagram? datagram = socket?.receive();
        if (datagram == null) return;
        final String ip = datagram.address.address;
        final String response = utf8.decode(datagram.data, allowMalformed: true);
        final String lower = response.toLowerCase();
        if (!lower.contains('webos') &&
            !lower.contains('lge') &&
            !lower.contains('lg')) {
          return;
        }

        final String? location = _extractHeader(response, 'LOCATION');
        if (location != null && location.isNotEmpty) {
          descriptionUrls.add(location);
        }

        found.putIfAbsent(
          ip,
          () => TvDevice(
            ip: ip,
            name: 'LG webOS TV',
            port: 3001,
            useTls: true,
          ),
        );
      });

      final List<int> payload = utf8.encode(
        'M-SEARCH * HTTP/1.1\r\n'
        'HOST: $_ssdpAddress:$_ssdpPort\r\n'
        'MAN: "ssdp:discover"\r\n'
        'MX: 2\r\n'
        'ST: $_lgServiceType\r\n'
        '\r\n',
      );
      final InternetAddress multicast = InternetAddress(_ssdpAddress);

      socket.send(payload, multicast, _ssdpPort);
      await Future<void>.delayed(const Duration(milliseconds: 450));
      socket.send(payload, multicast, _ssdpPort);

      await Future<void>.delayed(timeout);
    } catch (_) {
      // Fall through to subnet scan if multicast is blocked.
    } finally {
      await sub?.cancel();
      socket?.close();
    }

    if (descriptionUrls.isNotEmpty) {
      await Future.wait(
        descriptionUrls.map((String url) => _enrichFromDescription(url, found)),
      );
    }
  }

  Future<void> _enrichFromDescription(
    String url,
    Map<String, TvDevice> found,
  ) async {
    HttpClient? client;
    try {
      final Uri uri = Uri.parse(url);
      final String ip = uri.host;
      if (ip.isEmpty) return;

      client = HttpClient()..connectionTimeout = const Duration(milliseconds: 1200);
      final HttpClientRequest req = await client.getUrl(uri);
      final HttpClientResponse res = await req.close().timeout(
        const Duration(milliseconds: 1500),
      );
      final String body = await res.transform(utf8.decoder).join();
      final Match? nameMatch = RegExp(
        r'<friendlyName>(.*?)</friendlyName>',
        caseSensitive: false,
        dotAll: true,
      ).firstMatch(body);
      final String? friendly = nameMatch?.group(1)?.trim();
      if (friendly != null && friendly.isNotEmpty) {
        final TvDevice existing = found[ip] ?? TvDevice(ip: ip, name: friendly);
        found[ip] = existing.copyWith(name: _decodeXmlEntities(friendly));
      }
    } catch (_) {
      // Keep basic IP entry if XML metadata fetch fails.
    } finally {
      client?.close(force: true);
    }
  }

  Future<void> _discoverViaSubnetScan(Map<String, TvDevice> found) async {
    final String? subnetPrefix = await _detectLocalSubnetPrefix();
    if (subnetPrefix == null) return;

    const int batchSize = 24;
    for (int start = 1; start <= 254; start += batchSize) {
      final List<Future<void>> tasks = <Future<void>>[];
      final int end = (start + batchSize - 1).clamp(1, 254);
      for (int host = start; host <= end; host++) {
        final String ip = '$subnetPrefix.$host';
        tasks.add(_probeLgPorts(ip, found));
      }
      await Future.wait(tasks);
      if (found.length >= 6) break;
    }
  }

  Future<void> _probeLgPorts(String ip, Map<String, TvDevice> found) async {
    if (await _isPortOpen(ip, 3001)) {
      found.putIfAbsent(
        ip,
        () => TvDevice(
          ip: ip,
          name: 'LG Smart TV ($ip)',
          port: 3001,
          useTls: true,
        ),
      );
      return;
    }
    if (await _isPortOpen(ip, 3000)) {
      found.putIfAbsent(
        ip,
        () => TvDevice(
          ip: ip,
          name: 'LG Smart TV ($ip)',
          port: 3000,
          useTls: false,
        ),
      );
    }
  }

  Future<bool> _isPortOpen(String ip, int port) async {
    Socket? socket;
    try {
      socket = await Socket.connect(
        ip,
        port,
        timeout: const Duration(milliseconds: 280),
      );
      return true;
    } catch (_) {
      return false;
    } finally {
      socket?.destroy();
    }
  }

  Future<String?> _detectLocalSubnetPrefix() async {
    try {
      final List<NetworkInterface> interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final NetworkInterface iface in interfaces) {
        for (final InternetAddress addr in iface.addresses) {
          final String ip = addr.address;
          if (_isPrivateLanIpv4(ip)) {
            final List<String> parts = ip.split('.');
            return '${parts[0]}.${parts[1]}.${parts[2]}';
          }
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  static bool isValidIpv4(String input) {
    final List<String> parts = input.trim().split('.');
    if (parts.length != 4) return false;
    for (final String p in parts) {
      final int? v = int.tryParse(p);
      if (v == null || v < 0 || v > 255) return false;
    }
    return true;
  }

  static bool _isPrivateLanIpv4(String ip) {
    if (ip.startsWith('192.168.')) return true;
    if (ip.startsWith('10.')) return true;
    if (ip.startsWith('172.')) {
      final List<String> parts = ip.split('.');
      final int second = int.tryParse(parts[1]) ?? -1;
      return second >= 16 && second <= 31;
    }
    return false;
  }

  static String? _extractHeader(String message, String headerName) {
    final RegExp regex = RegExp(
      '^${RegExp.escape(headerName)}\\s*:\\s*(.+)\$',
      caseSensitive: false,
      multiLine: true,
    );
    return regex.firstMatch(message)?.group(1)?.trim();
  }

  static String _decodeXmlEntities(String input) {
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'");
  }
}
