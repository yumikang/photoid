import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'token_storage.dart';

/// 단말 고유 식별자 발급/캐싱.
///
/// API 클라이언트(dio interceptor) 가 `X-Device-Id` 헤더로 전송하는 UUID v4 값.
/// secure storage 에 보관되어 앱 재설치 전까지 유지된다.
class DeviceIdService {
  DeviceIdService(this._storage);

  static const _storageKey = 'device_id';

  final dynamic _storage; // FlutterSecureStorage

  String? _cached;

  /// 이미 생성된 값이 있으면 반환, 없으면 UUID v4 생성 후 저장.
  Future<String> getOrCreate() async {
    if (_cached != null) return _cached!;

    final existing = await _storage.read(key: _storageKey) as String?;
    if (existing != null && existing.isNotEmpty) {
      _cached = existing;
      return existing;
    }

    final newId = _generateUuidV4();
    await _storage.write(key: _storageKey, value: newId);
    _cached = newId;
    return newId;
  }

  /// 단말 초기화/탈퇴 시 호출.
  Future<void> reset() async {
    await _storage.delete(key: _storageKey);
    _cached = null;
  }

  /// RFC 4122 v4 UUID 문자열 생성 (외부 의존성 없이 Random.secure 사용).
  static String _generateUuidV4() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));

    // version 4
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    // variant RFC 4122
    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final hexBytes = bytes.map(hex).toList();

    return '${hexBytes.sublist(0, 4).join()}-'
        '${hexBytes.sublist(4, 6).join()}-'
        '${hexBytes.sublist(6, 8).join()}-'
        '${hexBytes.sublist(8, 10).join()}-'
        '${hexBytes.sublist(10, 16).join()}';
  }
}

final deviceIdServiceProvider = Provider<DeviceIdService>((ref) {
  return DeviceIdService(ref.watch(secureStorageProvider));
});

/// 최초 접근 시 UUID 생성/로드. 다른 모듈(API 클라이언트)에서 `ref.watch` 로 공유.
final deviceIdProvider = FutureProvider<String>((ref) {
  return ref.watch(deviceIdServiceProvider).getOrCreate();
});
