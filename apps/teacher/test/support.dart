import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared/shared.dart';
import 'package:teacher/app.dart';
import 'package:teacher/data/teacher.dart';
import 'package:teacher/data/teacher_api.dart';
import 'package:teacher/data/token_store.dart';

class MemoryTokenStore implements TokenStore {
  String? value;

  @override
  Future<String?> load() async => value;

  @override
  Future<void> save(String refresh) async => value = refresh;

  @override
  Future<void> clear() async => value = null;
}

typedef Call = ({String method, String path, Object? body});

/// 토큰을 실제 서버처럼 다루는 가짜 서버. 갱신 토큰은 한 번만 쓸 수 있다.
class FakeServer {
  bool online = true;
  bool admin = false;
  bool mustChange = false;

  /// 요청마다 거절할 오류 코드.
  final refuse = <String, String>{};
  final calls = <Call>[];
  int _issued = 0;
  String? _access;
  String? _refresh;

  /// 액세스 토큰만 끝낸다.
  void expireAccess() => _access = null;

  /// 로그인을 끊는다.
  void endSession() => _access = _refresh = null;

  /// 로그인한 뒤의 요청에 답한다. 답하지 않으면 빈 목록이다.
  Object? Function(
    String method,
    String path,
    Map<String, String> query,
    Object? body,
  )
  respond = (_, _, _, _) => null;

  Iterable<Call> get changes => calls.where(
    (call) =>
        call.method != 'GET' &&
        !call.path.startsWith('/auth/') &&
        call.path != '/teacher/device',
  );

  /// 푸시 알림을 받을 기기를 등록한 요청.
  Iterable<Object?> get devices => calls
      .where((call) => call.path == '/teacher/device')
      .map((call) => call.body);
  int count(String path) => calls.where((call) => call.path == path).length;

  http.Response _json(int status, Object? body) => http.Response.bytes(
    utf8.encode(body == null ? '' : jsonEncode(body)),
    status,
  );

  http.Response _tokens() {
    _issued++;
    return _json(200, {
      'accessToken': _access = 'access-$_issued',
      'refreshToken': _refresh = 'refresh-$_issued',
      'expiresIn': 900,
      'mustChangePassword': mustChange,
    });
  }

  Future<http.Response> answer(http.Request request) async {
    if (!online) throw http.ClientException('끊김');
    final path = Uri.decodeFull(request.url.path).replaceFirst('/api/v1', '');
    final body = request.body.isEmpty ? null : jsonDecode(request.body);
    calls.add((method: request.method, path: path, body: body));
    if (refuse[path] case final code?) return _json(409, {'code': code});
    switch (path) {
      case '/auth/login':
        return (body as Json)['password'] == 'Right-pass-1'
            ? _tokens()
            : _json(401, {'code': 'INVALID_CREDENTIALS'});
      case '/auth/refresh':
        if (_refresh == null || (body as Json)['refreshToken'] != _refresh) {
          endSession();
          return _json(401, {'code': 'INVALID_REFRESH_TOKEN'});
        }
        return _tokens();
      case '/auth/logout':
        endSession();
        return _json(204, null);
    }
    if (_access == null ||
        request.headers['authorization'] != 'Bearer $_access') {
      return _json(401, {'code': 'UNAUTHENTICATED'});
    }
    switch (path) {
      case '/auth/password':
        mustChange = false;
        return _tokens();
      case '/auth/me':
        return _json(200, {
          'id': 'a1',
          'loginId': 'lee.sy',
          'name': '이서연',
          'role': admin ? 'SCHOOL_ADMIN' : 'TEACHER',
          'mustChangePassword': mustChange,
          'school': {'id': 's', 'name': '시험고', 'code': 'CODE2345'},
        });
    }
    return _json(
      200,
      respond(request.method, path, request.url.queryParameters, body) ??
          <Object>[],
    );
  }
}

/// 휴대폰과 앱 하나.
class Phone {
  Phone(this.tester);

  final WidgetTester tester;
  final server = FakeServer();
  final store = MemoryStore();
  final tokens = MemoryTokenStore();
  final push = FakePush();

  /// 월요일 1교시가 시작한 뒤이다.
  DateTime now = DateTime(2027, 3, 8, 9, 10);
  Teacher? _running;

  Future<void> settle() async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tap(Finder finder) async {
    await tester.ensureVisible(finder.first);
    await tester.tap(finder.first);
    await settle();
  }

  Future<void> type(String label, String text) async {
    final field = find.descendant(
      of: find.widgetWithText(FormBox, label),
      matching: find.byType(EditableText),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, text);
    await tester.pump();
  }

  /// 앱을 켠다. 이미 켜져 있으면 껐다 켠다.
  Future<void> start() async {
    await stop();
    final teacher = _running = Teacher(
      store,
      TeacherApi('https://uranus.test', MockClient(server.answer), tokens),
      Push(store, push, notices: false),
    );
    await teacher.start();
    await teacher.push.start();
    await tester.pumpWidget(TeacherApp(teacher: teacher));
    await settle();
  }

  Future<void> stop() async {
    await tester.pumpWidget(const SizedBox());
    _running?.dispose();
    _running = null;
  }

  Future<void> signIn({bool admin = false}) async {
    server.admin = admin;
    await start();
    await type('학교 코드', 'code2345');
    await type('아이디', 'lee.sy');
    await type('비밀번호', 'Right-pass-1');
    await tap(button('로그인'));
  }

  /// 시간을 보낸다. 시계도 함께 옮긴다.
  Future<void> wait(Duration duration) async {
    now = now.add(duration);
    await tester.pump(duration);
    await settle();
  }
}

Finder label(Pattern text) => find.bySemanticsLabel(text);
Finder button(String text) => find.widgetWithText(AppButton, text);
Finder menu(String text) =>
    find.descendant(of: find.byType(NavBar), matching: find.text(text));
Finder words(Pattern text) => find.byWidgetPredicate(
  (widget) => widget is Words && widget.text.contains(text),
);
bool enabled(WidgetTester tester, String text) =>
    tester.widget<AppButton>(button(text)).onPressed != null;

void app(String name, Future<void> Function(Phone phone) body) =>
    testWidgets(name, (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      final phone = Phone(tester);
      await withClock(Clock(() => phone.now), () async {
        await body(phone);
        await phone.stop();
      });
      semantics.dispose();
    });

const dates = [
  '2027-03-08',
  '2027-03-09',
  '2027-03-10',
  '2027-03-11',
  '2027-03-12',
];

Json lesson(
  String id,
  String teacher, {
  int period = 2,
  int length = 1,
  String? name,
  List<String> classes = const ['1-1'],
  List<String>? original,
  bool makeup = false,
  String? closed,
}) => {
  'id': id,
  'lessonId': id,
  'period': period,
  'length': length,
  'name': name,
  'classes': classes,
  'makeup': makeup,
  'closure': closed == null ? null : {'reason': closed},
  'sections': [
    {
      'subjectId': id,
      'subject': '$id과목',
      'shortName': id,
      'room': null,
      'teachers': [teacher],
      'originalTeachers': original,
    },
  ],
};

/// 요일마다 수업이 하나씩 있는 한 주.
Json weekOf(List<Json> lessons) => {
  'days': [
    for (final (index, date) in dates.indexed)
      {
        'date': date,
        'inTerm': true,
        'publishedAt': '2027-03-01T00:00:00Z',
        'periods': [
          for (final hour in ['09', '10', '11'])
            {'startsAt': '$hour:00', 'endsAt': '$hour:50'},
        ],
        'lessons': index < lessons.length ? [lessons[index]] : <Json>[],
      },
  ],
};

Json directory({String? teacherId = 't1'}) => {
  'teacherId': teacherId,
  'classes': [
    {'grade': 1, 'number': 1},
    {'grade': 1, 'number': 2},
    {'grade': 2, 'number': 1},
  ],
  'teachers': [
    {'id': 't1', 'name': '이서연'},
    {'id': 't2', 'name': '김민수'},
  ],
  'rooms': [
    {'id': 'r1', 'name': '과학실'},
  ],
  'subjects': [
    {'id': 'k', 'name': '국어'},
  ],
};
