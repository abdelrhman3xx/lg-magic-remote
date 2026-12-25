import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lg_magic_remote/models/tv_device.dart';
import 'package:lg_magic_remote/services/lg_discovery.dart';
import 'package:lg_magic_remote/services/lg_webos_client.dart';
import 'package:lg_magic_remote/services/storage_service.dart';
import 'package:lg_magic_remote/services/wake_on_lan.dart';

void main() {
  group('WakeOnLanService', () {
    test('normalizes valid MAC formats and rejects invalid values', () {
      expect(WakeOnLanService.normalizeMac('aa-bb-cc-dd-ee-ff'), 'AA:BB:CC:DD:EE:FF');
      expect(WakeOnLanService.normalizeMac('aabbccddeeff'), 'AA:BB:CC:DD:EE:FF');
      expect(WakeOnLanService.normalizeMac('AA:BB:CC:DD:EE'), isNull);
      expect(WakeOnLanService.normalizeMac('ZZ:BB:CC:DD:EE:FF'), isNull);
    });

    test('builds exact 102-byte Wake-on-LAN magic packet', () {
      final packet = WakeOnLanService.buildMagicPacket('00:11:22:33:44:55');
      expect(packet, isNotNull);
      expect(packet!.length, 102);
      expect(packet.sublist(0, 6), <int>[0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]);
      for (int i = 0; i < 16; i++) {
        final int offset = 6 + i * 6;
        expect(
          packet.sublist(offset, offset + 6),
          <int>[0x00, 0x11, 0x22, 0x33, 0x44, 0x55],
        );
      }
    });
  });

  group('LgDiscoveryService', () {
    test('validates IPv4 addresses properly', () {
      expect(LgDiscoveryService.isValidIpv4('192.168.1.50'), isTrue);
      expect(LgDiscoveryService.isValidIpv4('10.0.0.12'), isTrue);
      expect(LgDiscoveryService.isValidIpv4('999.168.1.1'), isFalse);
      expect(LgDiscoveryService.isValidIpv4('192.168.1'), isFalse);
      expect(LgDiscoveryService.isValidIpv4('tv.local'), isFalse);
    });
  });

  group('LgWebosClient protocol payloads', () {
    test('builds register payload with and without client key', () {
      final Map<String, dynamic> fresh = LgWebosClient.buildRegisterPayload();
      expect(fresh['pairingType'], 'PROMPT');
      expect(fresh.containsKey('client-key'), isFalse);
      final Map<String, dynamic> manifest = fresh['manifest'] as Map<String, dynamic>;
      expect(manifest['manifestVersion'], 1);
      expect((manifest['permissions'] as List<dynamic>), contains('CONTROL_MOUSE_AND_KEYBOARD'));

      final Map<String, dynamic> paired =
          LgWebosClient.buildRegisterPayload(clientKey: 'abc123');
      expect(paired['client-key'], 'abc123');
    });

    test('formats pointer socket frames accurately', () {
      expect(
        LgWebosClient.formatPointerMove(12.6, -4.2),
        'type:move\ndx:13\ndy:-4\ndown:0\n\n',
      );
      expect(
        LgWebosClient.formatPointerScroll(0, -18.4),
        'type:scroll\ndx:0\ndy:-18\n\n',
      );
      expect(LgWebosClient.formatPointerClick(), 'type:click\n\n');
      expect(LgWebosClient.formatPointerButton('HOME'), 'type:button\nname:HOME\n\n');
    });
  });

  group('StorageService', () {
    test('persists and reloads saved LG TVs and preferences', () async {
      final Directory tmp = await Directory.systemTemp.createTemp('lg_remote_test_');
      addTearDown(() => tmp.delete(recursive: true));
      final File storeFile = File('${tmp.path}/store.json');
      final StorageService storage = StorageService(fileOverride: storeFile);

      const RemotePreferences saved = RemotePreferences(
        savedTvs: <TvDevice>[
          TvDevice(
            ip: '192.168.1.40',
            name: 'LG OLED55C3',
            port: 3001,
            useTls: true,
            clientKey: 'key_999',
            macAddress: 'AA:BB:CC:DD:EE:FF',
          ),
        ],
        lastTvIp: '192.168.1.40',
        hapticsEnabled: false,
        keepScreenOn: true,
        trackpadSensitivity: 2.1,
      );

      await storage.save(saved);
      final RemotePreferences reloaded = await storage.load();
      expect(reloaded.lastTvIp, '192.168.1.40');
      expect(reloaded.hapticsEnabled, isFalse);
      expect(reloaded.trackpadSensitivity, 2.1);
      expect(reloaded.savedTvs.length, 1);
      expect(reloaded.savedTvs.first.clientKey, 'key_999');
      expect(reloaded.savedTvs.first.macAddress, 'AA:BB:CC:DD:EE:FF');
    });
  });
}
