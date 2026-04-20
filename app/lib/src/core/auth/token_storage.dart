import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// iOS Keychain / Android Keystore 기반 토큰 저장소.
///
/// ADR-003: 액세스·리프레시 토큰은 Drift DB 가 아닌 secure storage 에만 저장한다.
/// 키 포맷: `{provider}_access_token`, `{provider}_refresh_token`, `{provider}_id_token`.
class TokenStorage {
  TokenStorage(this._storage);

  final FlutterSecureStorage _storage;

  static const _accessSuffix = '_access_token';
  static const _refreshSuffix = '_refresh_token';
  static const _idSuffix = '_id_token';

  Future<void> saveAccessToken(String provider, String token) =>
      _storage.write(key: '$provider$_accessSuffix', value: token);

  Future<void> saveRefreshToken(String provider, String token) =>
      _storage.write(key: '$provider$_refreshSuffix', value: token);

  Future<void> saveIdToken(String provider, String token) =>
      _storage.write(key: '$provider$_idSuffix', value: token);

  Future<String?> readAccessToken(String provider) =>
      _storage.read(key: '$provider$_accessSuffix');

  Future<String?> readIdToken(String provider) =>
      _storage.read(key: '$provider$_idSuffix');

  /// 로그아웃/탈퇴 시 해당 공급자 관련 토큰 일괄 삭제.
  Future<void> clearProvider(String provider) async {
    await _storage.delete(key: '$provider$_accessSuffix');
    await _storage.delete(key: '$provider$_refreshSuffix');
    await _storage.delete(key: '$provider$_idSuffix');
  }

  /// 계정 완전 삭제 플로우에서 모든 공급자 토큰 wipe.
  Future<void> clearAll() => _storage.deleteAll();
}

/// secure storage 는 iOS/Android 공통 옵션만 사용 (추가 옵션 필요 시 이 Provider 만 수정).
final secureStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );
});

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return TokenStorage(ref.watch(secureStorageProvider));
});
