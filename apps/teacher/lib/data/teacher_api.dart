import 'dart:async';
import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:http/http.dart' as http;
import 'package:shared/shared.dart';

import 'token_store.dart';

typedef _Tokens = ({String access, String refresh, DateTime expiresAt});

/// 액세스 토큰이 이만큼 남았으면 미리 갱신한다.
const _margin = Duration(seconds: 30);

/// 로그인한 교사의 연결.
///
/// 갱신 토큰은 한 번만 쓸 수 있고, 다시 쓰면 서버가 로그인을 끊는다. 그래서 토큰은 이 안에서만 다루고,
/// 토큰을 바꾸는 일은 한 번에 하나씩 한다.
class TeacherApi {
  TeacherApi(String server, this._http, this._store)
    : _server = checkServer(server);

  final Uri _server;
  final http.Client _http;
  final TokenStore _store;
  _Tokens? _tokens;
  Future<void> _last = Future.value();

  /// 앞의 일이 끝난 뒤에 실행한다.
  Future<T> _inTurn<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, String> query = const {},
    Object? body,
    String? access,
  }) {
    final request =
        http.Request(
            method,
            _server.replace(
              path: '/api/v1$path',
              queryParameters: query.isEmpty ? null : query,
            ),
          )
          ..headers.addAll({
            if (body != null) 'content-type': 'application/json',
            if (access != null) 'authorization': 'Bearer $access',
          });
    if (body != null) request.bodyBytes = utf8.encode(jsonEncode(body));
    return exchange(_http.send(request).then(http.Response.fromStream));
  }

  /// 새 토큰을 보관한다. 임시 비밀번호를 바꿔야 하면 true이다.
  Future<bool> _keep(Object? answer) async {
    final json = answer! as Json;
    final refresh = json['refreshToken'] as String;
    _tokens = (
      access: json['accessToken'] as String,
      refresh: refresh,
      expiresAt: clock.now().add(Duration(seconds: json['expiresIn'] as int)),
    );
    await _store.save(refresh);
    return json['mustChangePassword'] as bool;
  }

  /// 이어 갈 로그인이 있는지. 서버에는 묻지 않는다.
  Future<bool> hasLogin() async =>
      _tokens != null || await _store.load() != null;

  /// 로그인한다. 임시 비밀번호를 바꿔야 하면 true이다.
  Future<bool> login(String schoolCode, String loginId, String password) =>
      _inTurn(
        () async => _keep(
          await _send(
            'POST',
            '/auth/login',
            body: {
              'schoolCode': schoolCode,
              'loginId': loginId,
              'password': password,
            },
          ),
        ),
      );

  /// 비밀번호를 바꾸면 다른 기기의 로그인은 모두 끊기고 새 토큰을 받는다.
  Future<void> changePassword(String current, String next) async {
    final access = await _access();
    await _inTurn(
      () async => _keep(
        await _send(
          'POST',
          '/auth/password',
          access: access,
          body: {'currentPassword': current, 'newPassword': next},
        ),
      ),
    );
  }

  /// 서버에 연결할 수 없어도 이 휴대폰에서는 로그아웃한다.
  Future<void> logout() => _inTurn(() async {
    final refresh = _tokens?.refresh ?? await _store.load();
    _tokens = null;
    await _store.clear();
    if (refresh == null) return;
    try {
      await _send('POST', '/auth/logout', body: {'refreshToken': refresh});
    } on ApiError {
      // 서버에 남은 로그인은 30일 뒤에 저절로 끝난다.
    }
  });

  /// 쓸 수 있는 액세스 토큰. rejected는 서버가 방금 거절한 토큰이다.
  Future<String> _access([String? rejected]) => _inTurn(() async {
    final current = _tokens;
    // 그사이 다른 요청이 이미 갱신했으면 그 토큰을 쓴다.
    if (current != null &&
        current.access != rejected &&
        current.expiresAt.isAfter(clock.now().add(_margin))) {
      return current.access;
    }
    final refresh = current?.refresh ?? await _store.load();
    if (refresh == null) throw const SessionExpired();
    try {
      await _keep(
        await _send('POST', '/auth/refresh', body: {'refreshToken': refresh}),
      );
    } on Rejection catch (error) {
      if (error.status != 401) rethrow;
      _tokens = null;
      await _store.clear();
      throw const SessionExpired();
    }
    return _tokens!.access;
  });

  /// 로그인한 상태로 요청한다. path는 /api/v1 다음 부분이다.
  Future<Object?> request(
    String method,
    String path, {
    Map<String, String> query = const {},
    Object? body,
  }) async {
    Future<Object?> send(String access) =>
        _send(method, path, query: query, body: body, access: access);
    final access = await _access();
    try {
      return await send(access);
    } on Rejection catch (error) {
      // 휴대폰의 시계가 틀렸거나 서버가 토큰을 먼저 끝냈을 수 있으므로 한 번만 다시 보낸다.
      if (error.status != 401) rethrow;
      return send(await _access(access));
    }
  }
}
