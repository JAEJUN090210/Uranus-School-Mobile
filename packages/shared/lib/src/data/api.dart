import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// 서버와 주고받다가 생긴 문제.
sealed class ApiError implements Exception {
  const ApiError();
}

/// 서버에 연결할 수 없다.
class Disconnection extends ApiError {
  const Disconnection();
}

/// 로그인이 끝나서 다시 로그인해야 한다.
class SessionExpired extends ApiError {
  const SessionExpired();
}

/// 서버가 요청을 거절했다.
class Rejection extends ApiError {
  const Rejection(this.status, this.code, [this.message = '']);

  final int status;
  final String code;
  final String message;
}

const _messages = {
  'SCHOOL_CODE_NOT_FOUND': '없는 학교 코드예요. 선생님께 받은 코드를 다시 확인해 주세요.',
  'TOO_MANY_ATTEMPTS': '학교 코드를 여러 번 틀려서 잠시 막혔어요. 5분 뒤에 다시 해 주세요.',
};

/// 오류를 사용자가 다음에 할 일을 알 수 있는 문장으로 바꾼다. codes는 이 화면에서만 다르게 적을 문장이다.
String messageOf(Object error, [Map<String, String> codes = const {}]) =>
    switch (error) {
      Disconnection() => '서버에 연결할 수 없어요. 인터넷 연결을 확인하고 다시 시도해 주세요.',
      SessionExpired() => '로그인이 끝났어요. 다시 로그인해 주세요.',
      Rejection(:final code, :final message) =>
        codes[code] ??
            _messages[code] ??
            (message.isEmpty ? '잠시 후 다시 시도해 주세요.' : message),
      _ => '문제가 생겼어요. 잠시 후 다시 시도해 주세요.',
    };

/// 학교가 코드를 바꿔서 저장해 둔 코드를 더 이상 쓸 수 없다.
bool isCodeRejected(Object? error) =>
    error is Rejection && error.code == 'SCHOOL_CODE_NOT_FOUND';

/// 서버 주소. 배포할 때는 https여야 하고, 개발할 때 쓰는 이 컴퓨터의 주소만 http를 쓸 수 있다.
Uri checkServer(String address) {
  final uri = Uri.parse(address);
  // 10.0.2.2는 Android 에뮬레이터에서 이 컴퓨터를 가리킨다.
  const local = {'localhost', '127.0.0.1', '10.0.2.2'};
  final allowed =
      uri.scheme == 'https' ||
      (uri.scheme == 'http' && local.contains(uri.host));
  if (!allowed || uri.host.isEmpty) {
    throw ArgumentError.value(address, 'address', 'https 주소를 정해 주세요');
  }
  return uri;
}

const _timeout = Duration(seconds: 15);

/// 로그인하지 않은 학생의 연결. 요청마다 학교 코드를 헤더로 보낸다.
class StudentApi {
  StudentApi(String server, this._http) : _server = checkServer(server);

  final Uri _server;
  final http.Client _http;

  /// path는 /api/v1/student 다음 부분이다.
  Future<Object?> get(
    String schoolCode,
    String path, [
    Map<String, String> query = const {},
  ]) async {
    final uri = _server.replace(
      path: '/api/v1/student$path',
      queryParameters: query.isEmpty ? null : query,
    );
    return exchange(_http.get(uri, headers: {'x-school-code': schoolCode}));
  }

  /// 푸시 알림을 받을 기기를 등록한다. 받을 알림이 없으면 서버가 등록을 지운다.
  Future<void> saveDevice(String schoolCode, Map<String, Object> device) =>
      _device('PUT', device, {'x-school-code': schoolCode});

  /// 학교 코드가 바뀐 뒤에도 지울 수 있다.
  Future<void> deleteDevice(String address) =>
      _device('DELETE', {'address': address}, const {});

  Future<void> _device(
    String method,
    Map<String, Object> body,
    Map<String, String> headers,
  ) async {
    final request =
        http.Request(method, _server.replace(path: '/api/v1/student/device'))
          ..headers.addAll({...headers, 'content-type': 'application/json'})
          ..bodyBytes = utf8.encode(jsonEncode(body));
    await exchange(_http.send(request).then(http.Response.fromStream));
  }
}

/// 요청을 보내고 답을 읽는다. 연결이 끊긴 방법에 따라 여러 종류의 예외가 나오므로 하나로 모은다.
Future<Object?> exchange(Future<http.Response> sending) async {
  final http.Response response;
  try {
    response = await sending.timeout(_timeout);
  } on Exception {
    throw const Disconnection();
  }
  return _read(response);
}

/// 서버의 답을 읽는다. 거절했으면 예외를 던진다.
Object? _read(http.Response response) {
  final text = utf8.decode(response.bodyBytes, allowMalformed: true);
  Object? body;
  try {
    body = text.isEmpty ? null : jsonDecode(text);
  } on FormatException {
    body = null;
  }
  if (response.statusCode >= 200 && response.statusCode < 300) return body;
  // 서버 앞의 프록시가 서버에 연결하지 못했다.
  if (response.statusCode case 502 || 503 || 504) throw const Disconnection();
  final detail = body is Map ? body : const <String, dynamic>{};
  throw Rejection(
    response.statusCode,
    '${detail['code'] ?? ''}',
    '${detail['detail'] ?? ''}',
  );
}
