import 'dart:io';
import 'dart:typed_data';

class WakeOnLanService {
  WakeOnLanService._();

  static final RegExp _hexOnly = RegExp(r'^[0-9a-fA-F]{12}$');

  static String? normalizeMac(String raw) {
    final String cleaned = raw.replaceAll(RegExp(r'[:\-\.\s]'), '').toUpperCase();
    if (!_hexOnly.hasMatch(cleaned)) return null;
    final List<String> pairs = <String>[];
    for (int i = 0; i < 12; i += 2) {
      pairs.add(cleaned.substring(i, i + 2));
    }
    return pairs.join(':');
  }

  static Uint8List? buildMagicPacket(String macAddress) {
    final String? normalized = normalizeMac(macAddress);
    if (normalized == null) return null;
    final List<int> macBytes = normalized
        .split(':')
        .map((String hex) => int.parse(hex, radix: 16))
        .toList(growable: false);

    final Uint8List packet = Uint8List(6 + 16 * 6);
    for (int i = 0; i < 6; i++) {
      packet[i] = 0xFF;
    }
    for (int repeat = 0; repeat < 16; repeat++) {
      final int offset = 6 + repeat * 6;
      for (int i = 0; i < 6; i++) {
        packet[offset + i] = macBytes[i];
      }
    }
    return packet;
  }

  static Future<bool> wake(String macAddress, {String? tvIp}) async {
    final Uint8List? packet = buildMagicPacket(macAddress);
    if (packet == null) return false;

    final Set<String> targets = <String>{'255.255.255.255'};
    if (tvIp != null && _looksLikeIpv4(tvIp)) {
      final List<String> parts = tvIp.split('.');
      targets.add('${parts[0]}.${parts[1]}.${parts[2]}.255');
    }

    RawDatagramSocket? socket;
    try {
      socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      socket.broadcastEnabled = true;

      for (int attempt = 0; attempt < 3; attempt++) {
        for (final String target in targets) {
          final InternetAddress addr = InternetAddress(target);
          socket.send(packet, addr, 9);
          socket.send(packet, addr, 7);
        }
        if (attempt < 2) {
          await Future<void>.delayed(const Duration(milliseconds: 120));
        }
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      socket?.close();
    }
  }

  static bool _looksLikeIpv4(String ip) {
    final List<String> parts = ip.split('.');
    if (parts.length != 4) return false;
    for (final String p in parts) {
      final int? n = int.tryParse(p);
      if (n == null || n < 0 || n > 255) return false;
    }
    return true;
  }
}
