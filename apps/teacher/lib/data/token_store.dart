import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 로그인을 이어 가는 토큰을 두는 곳.
abstract interface class TokenStore {
  Future<String?> load();
  Future<void> save(String refresh);
  Future<void> clear();
}

/// 휴대폰의 보안 저장소. Android는 Keystore, iOS는 Keychain으로 암호화한다.
class SecureTokenStore implements TokenStore {
  const SecureTokenStore();

  static const _key = 'refresh-token';
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      // 다른 기기로 옮겨지지 않게 한다.
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  /// 휴대폰의 잠금 방식을 바꾸면 예전 값을 읽지 못할 수 있다. 그러면 다시 로그인하게 한다.
  @override
  Future<String?> load() async {
    try {
      return await _storage.read(key: _key);
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> save(String refresh) async {
    try {
      await _storage.write(key: _key, value: refresh);
    } on PlatformException {
      // 저장하지 못해도 앱을 끌 때까지는 로그인이 유지된다.
    }
  }

  @override
  Future<void> clear() async {
    try {
      await _storage.delete(key: _key);
    } on PlatformException {
      // 서버에서 로그아웃하므로 남은 값은 쓸 수 없다.
    }
  }
}
