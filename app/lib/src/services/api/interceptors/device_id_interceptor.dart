import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// `X-Device-Id` 헤더를 모든 요청에 주입. 저장소에 없으면 UUID v4 생성 저장.
class DeviceIdInterceptor extends Interceptor {
  static const _storageKey = 'photoid.device_id';

  final FlutterSecureStorage _storage;
  String? _cachedId;

  DeviceIdInterceptor({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final id = await _getOrCreateDeviceId();
    options.headers['X-Device-Id'] = id;
    options.headers['X-App-Version'] = '0.1.0+1';
    handler.next(options);
  }

  Future<String> _getOrCreateDeviceId() async {
    final cached = _cachedId;
    if (cached != null) return cached;

    final stored = await _storage.read(key: _storageKey);
    if (stored != null && stored.isNotEmpty) {
      _cachedId = stored;
      return stored;
    }
    final fresh = _uuidV4();
    await _storage.write(key: _storageKey, value: fresh);
    _cachedId = fresh;
    return fresh;
  }
}

/// `uuid` 패키지가 pubspec에 없으므로 직접 구현한 UUID v4.
/// RFC 4122: version=4, variant=10xx.
String _uuidV4() {
  final rng = Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant
  String hex(int i) => bytes[i].toRadixString(16).padLeft(2, '0');
  final b = List<String>.generate(16, hex);
  return '${b[0]}${b[1]}${b[2]}${b[3]}-'
      '${b[4]}${b[5]}-'
      '${b[6]}${b[7]}-'
      '${b[8]}${b[9]}-'
      '${b[10]}${b[11]}${b[12]}${b[13]}${b[14]}${b[15]}';
}
