import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared/shared.dart';
import 'package:student/app.dart';
import 'package:student/choices.dart';
import 'package:student/student.dart';

Json section(String id, String subject, [String teacher = '이*연']) => {
  'subjectId': id,
  'subject': subject,
  'shortName': subject[0],
  'room': null,
  'teachers': [teacher],
};
final Json plain = {
  'id': 'b1',
  'lessonId': 'l1',
  'period': 1,
  'length': 2,
  'name': null,
  'classes': ['2-1'],
  'sections': [section('k', '국어')],
};
final Json moving = {
  'id': 'b2',
  'lessonId': 'l2',
  'period': 3,
  'length': 1,
  'name': '선택 A',
  'classes': ['2-1', '2-2'],
  'sections': [section('p', '물리학', '한*희'), section('e', '경제', '정*은')],
};
Json weekOf(List<Json> lessons) => {
  'days': [
    for (var offset = 0; offset < 5; offset++)
      {
        'date': '2027-03-${(8 + offset).toString().padLeft(2, '0')}',
        'inTerm': true,
        'publishedAt': '2027-03-01T00:00:00Z',
        'periods': [
          for (final hour in ['09', '10', '11'])
            {'startsAt': '$hour:00', 'endsAt': '$hour:50'},
        ],
        'lessons': offset == 0 ? lessons : <Json>[],
      },
  ],
};
Json notice(
  String title, {
  bool pinned = false,
  String? editedAt,
  String? body,
}) => {
  'id': title,
  'title': '$title 안내',
  'body': body ?? '내용',
  'author': '이*연',
  'mine': false,
  'wholeSchool': false,
  'targets': [
    {'grade': 2, 'number': null},
  ],
  'pinned': pinned,
  'createdAt': '2027-03-05T01:00:00Z',
  'editedAt': editedAt,
};

/// 테스트에서 바꾸는 서버와 휴대폰.
late String code;
late Json week;
late List<Json> notices;
late bool online;
late List<String> sent;
late MemoryStore store;
late DateTime now;
late FakePush phone;

/// 서버에 등록하거나 지운 기기.
late List<(String, Json)> devices;
Student? running;

Future<http.Response> answer(http.Request request) async {
  final path = request.url.path.replaceFirst('/api/v1/student', '');
  sent.add('$path?${request.url.query}');
  if (!online) throw http.ClientException('끊김');
  if (path == '/device') {
    devices.add((request.method, jsonDecode(request.body) as Json));
    return http.Response('', 204);
  }
  http.Response json(int status, Object body) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);
  if (request.headers['x-school-code'] != code) {
    return json(404, {'code': 'SCHOOL_CODE_NOT_FOUND'});
  }
  return json(200, switch (path) {
    '/school' => {
      'name': '시험고',
      'classes': [
        {'grade': 1, 'number': 1},
        {'grade': 2, 'number': 1},
      ],
    },
    '/notices' => notices,
    _ => week,
  });
}

Finder label(Pattern text) => find.bySemanticsLabel(text);
Finder button(String text) => find.widgetWithText(AppButton, text);
Finder words(Pattern text) => find.byWidgetPredicate(
  (widget) => widget is Words && widget.text.contains(text),
);

extension on WidgetTester {
  /// 요청과 화면 전환이 끝날 때까지 기다린다. 시계는 [now]에 멈춰 있다.
  Future<void> settle() async {
    for (var i = 0; i < 8; i++) {
      await pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> choose(Finder finder) async {
    await ensureVisible(finder.first);
    await tap(finder.first);
    await settle();
  }

  /// 앱을 켠다. 이미 켜져 있으면 껐다 켠다.
  Future<void> start() async {
    await stop();
    final student = running = Student(
      store,
      StudentApi('https://uranus.test', MockClient(answer)),
      Push(store, phone),
    );
    await student.push.start();
    await pumpWidget(StudentApp(student: student));
    await settle();
  }

  Future<void> stop() async {
    await pumpWidget(const SizedBox());
    running?.dispose();
    running = null;
  }

  /// 학교 코드와 2학년 1반까지 정한다.
  Future<void> setUpClass() async {
    await start();
    await enterText(find.byType(EditableText), 'code2345');
    await choose(button('다음'));
    await choose(label('2학년 1반'));
    await choose(button('다음'));
  }
}

void app(String name, Future<void> Function(WidgetTester tester) body) =>
    testWidgets(name, (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final semantics = tester.ensureSemantics();
      await withClock(Clock(() => now), () => body(tester));
      await tester.stop();
      semantics.dispose();
    });

void main() {
  setUp(() {
    code = 'CODE2345';
    week = weekOf([plain, moving]);
    notices = [];
    online = true;
    sent = [];
    store = MemoryStore();
    phone = FakePush();
    devices = [];
    // 월요일 1교시가 진행 중이다.
    now = DateTime(2027, 3, 8, 9, 10);
  });

  app('학교 코드, 반, 이동수업을 정하면 고른 과목을 보여주고 다음에는 바로 보여준다', (tester) async {
    await tester.setUpClass();
    expect(tester.widget<AppButton>(button('시간표 보기')).onPressed, isNull);
    await tester.choose(label(RegExp('선택 A 경제')));
    await tester.choose(button('시간표 보기'));
    expect(find.text('2학년 1반'), findsOneWidget);
    expect(find.text('1~2교시'), findsOneWidget);
    expect(words('국어'), findsOneWidget);
    expect(find.text('지금'), findsNothing);
    expect(words('경제'), findsOneWidget);
    expect(words('선택 A'), findsNothing);
    expect(sent, contains('/notices?grade=2&number=1'));

    await tester.start();
    expect(find.text('2학년 1반'), findsOneWidget);
    expect(words('경제'), findsOneWidget);
  });

  app('무엇이 왜 없어졌는지는 적지 않고, 보강은 교체로 표시한다', (tester) async {
    const closure = {
      'closure': {'reason': null},
    };
    final [monday, tuesday, ...] = week['days'] as List<Json>;
    monday['lessons'] = [
      {...plain, 'period': 3, 'length': 1, 'makeup': true},
    ];
    monday['removed'] = [
      {...plain, ...closure},
    ];
    tuesday['removed'] = [
      {...plain, ...closure},
      {...moving, ...closure},
    ];
    await tester.setUpClass();
    expect(find.text('2학년 1반'), findsOneWidget);
    expect(words('국어'), findsOneWidget);
    expect(find.text('수업 없음'), findsNWidgets(2));
    expect(find.text('교체'), findsOneWidget);
    expect(find.text('보강'), findsNothing);
    await tester.choose(label('화요일'));
    expect(words('수업 없음'), findsOneWidget);
    expect(find.textContaining('1~2교시'), findsNothing);
    expect(words('국어'), findsNothing);
  });

  app('반을 고르면 그 반의 알림을 받고, 끄거나 지우면 등록도 지운다', (tester) async {
    Json device(bool timetable, bool notice) => {
      'address': 'device-1',
      'grade': 2,
      'number': 1,
      'timetable': timetable,
      'notice': notice,
    };
    await tester.start();
    expect(phone.asked, 0);
    await tester.setUpClass();
    await tester.choose(button('나중에 고르기'));
    expect((phone.asked, devices.single.$1), (1, 'PUT'));
    expect(devices.single.$2, device(true, true));

    await tester.choose(button('바꾸기'));
    expect(words('학년과 반을 서버에 저장해요'), findsOneWidget);
    await tester.choose(label('공지').last);
    expect(devices.last.$2, device(true, false));
    await tester.choose(label('시간표 변경'));
    expect(devices.last.$2, device(false, false));
    expect(words('학년과 반을 서버에 저장해요'), findsNothing);
    expect(phone.registeredNow, isFalse);
    phone.permitted = phone.answer = false;
    await tester.choose(label('시간표 변경'));
    expect(words('휴대폰의 설정에서 이 앱의 알림을 허용해 주세요.'), findsNothing);
    phone.permitted = phone.answer = true;
    await tester.choose(label('공지').last);
    await tester.choose(button('저장한 내용 지우기'));
    await tester.choose(button('지우기'));
    expect(devices.last.$1, 'DELETE');
    expect(devices.last.$2, {'address': 'device-1'});
    expect(phone.registeredNow, isFalse);
  });

  app('알림을 누르면 바뀐 날의 시간표나 그 공지를 열고, 보고 있을 때 오면 제목만 알린다', (tester) async {
    notices = [notice('소풍', body: '도시락을 준비하세요')];
    await tester.setUpClass();
    await tester.choose(button('나중에 고르기'));
    await tester.choose(button('공지'));
    phone.open(
      const PushMessage(
        title: '수업이 교체됐어요',
        place: PushPlace.week,
        date: '2027-03-17',
      ),
    );
    await tester.settle();
    expect(find.text('3월 15일 ~ 19일'), findsOneWidget);
    expect(sent.last, contains('date=2027-03-15'));
    phone.open(
      const PushMessage(title: '', place: PushPlace.notice, noticeId: '소풍'),
    );
    await tester.settle();
    expect(find.text('도시락을 준비하세요'), findsOneWidget);

    phone.receive(
      const PushMessage(title: '수업 교체가 취소됐어요', place: PushPlace.week),
    );
    await tester.settle();
    expect(find.text('수업 교체가 취소됐어요'), findsOneWidget);
    expect(find.text('도시락을 준비하세요'), findsOneWidget);
  });

  app('Firebase 설정이 없으면 알림을 묻지도 보여주지도 않는다', (tester) async {
    phone.usable = false;
    await tester.setUpClass();
    await tester.choose(button('나중에 고르기'));
    await tester.choose(button('바꾸기'));
    expect((phone.asked, devices.length), (0, 0));
    expect(find.text('알림'), findsNothing);
  });

  app('코드가 비었거나 틀리면 이유를 알려준다', (tester) async {
    await tester.start();
    await tester.choose(button('다음'));
    expect(words(RegExp('^학교 코드를 입력해')), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'wrong-23');
    expect(find.text('WRONG23'), findsOneWidget);
    await tester.choose(button('다음'));
    expect(words('없는 학교 코드예요'), findsOneWidget);
  });

  app('이동수업은 나중에 고를 수 있고, 고르기 전에는 과목을 모두 보여준다', (tester) async {
    await tester.setUpClass();
    await tester.choose(button('나중에 고르기'));
    expect(words('물리학, 경제'), findsOneWidget);
    await tester.choose(button('고르기'));
    await tester.choose(label(RegExp('선택 A 물리학')));
    await tester.choose(button('시간표 보기'));
    expect(words('물리학'), findsOneWidget);
    expect(words('아직 고르지 않았어요'), findsNothing);
  });

  app('고른 과목이 없어지면 그 묶음만 다시 고르게 하고, 바뀐 것을 알려준다', (tester) async {
    await tester.setUpClass();
    await tester.choose(label(RegExp('선택 A 경제')));
    await tester.choose(button('시간표 보기'));
    week = weekOf([
      {
        ...moving,
        'sections': [section('p', '물리학'), section('h', '역사')],
      },
      {...moving, 'id': 'b3', 'lessonId': 'l3', 'name': '선택 B', 'period': 2},
    ]);
    await tester.pump(const Duration(minutes: 5));
    await tester.settle();
    expect(find.text('시간표가 바뀌었어요'), findsOneWidget);
    expect(words('선택 A의 경제 수업이 새 시간표에 없어요'), findsOneWidget);
    await tester.choose(button('다시 고르기'));
    expect(label(RegExp('선택 B')), findsNothing);
    await tester.choose(label(RegExp('선택 A 역사')));
    await tester.choose(button('시간표 보기'));
    expect(words('역사'), findsOneWidget);
  });

  app('학교가 코드를 바꾸면 받아 둔 시간표를 보여주고, 새 코드를 넣으면 과목이 그대로다', (tester) async {
    await tester.setUpClass();
    await tester.choose(label(RegExp('선택 A 경제')));
    await tester.choose(button('시간표 보기'));
    code = 'NEWCODE2';
    await tester.pump(const Duration(minutes: 5));
    await tester.settle();
    expect(words('학교 코드가 바뀌었어요'), findsOneWidget);
    expect(words('경제'), findsOneWidget);
    final count = sent.length;
    await tester.pump(const Duration(minutes: 20));
    expect(sent.length, count, reason: '예전 코드로 계속 묻지 않는다');

    await tester.choose(button('새 코드 입력하기'));
    await tester.enterText(find.byType(EditableText), 'NEWCODE2');
    await tester.choose(button('다음'));
    expect(words('경제'), findsOneWidget);
    expect(words('학교 코드가 바뀌었어요'), findsNothing);
  });

  app('앱을 껐다 켰을 때 연결이 끊겨 있어도 받아 둔 시간표를 보여주고, 저절로 다시 연결한다', (tester) async {
    await tester.setUpClass();
    await tester.choose(button('나중에 고르기'));
    online = false;
    await tester.start();
    expect(words('연결이 끊겨서 오전 9:10에 받은 시간표를'), findsOneWidget);
    expect(words('국어'), findsOneWidget);
    online = true;
    await tester.pump(const Duration(seconds: 30));
    await tester.settle();
    expect(words('연결이 끊겨서'), findsNothing);
  });

  app('앱으로 돌아오면 새 시간표를 확인한다', (tester) async {
    await tester.setUpClass();
    await tester.choose(button('나중에 고르기'));
    final binding = tester.binding;
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    final count = sent.length;
    await tester.pump(const Duration(minutes: 10));
    expect(sent.length, count, reason: '보고 있지 않을 때는 묻지 않는다');
    week = weekOf([
      {
        ...plain,
        'sections': [section('m', '수학')],
      },
    ]);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.settle();
    expect(words('수학'), findsOneWidget);
  });

  app('반을 바꾸면 고른 과목과 받아 둔 시간표를 지우고, 취소하면 그대로 둔다', (tester) async {
    await tester.setUpClass();
    await tester.choose(label(RegExp('선택 A 경제')));
    await tester.choose(button('시간표 보기'));
    await tester.choose(button('바꾸기'));
    await tester.choose(label('학교 바꾸기'));
    await tester.choose(button('취소'));
    expect(find.text('2학년 1반'), findsOneWidget);

    await tester.choose(button('바꾸기'));
    await tester.choose(label('반 바꾸기'));
    week = weekOf([plain]);
    await tester.choose(label('1학년 1반'));
    await tester.choose(button('다음'));
    expect(find.text('1학년 1반'), findsOneWidget);
    expect(store.keys.where((key) => key.contains(':2-1')), isEmpty);
    expect(store.get('student-profile'), contains('"choices":{}'));
  });

  app('다른 요일과 다른 주로 옮긴다', (tester) async {
    await tester.setUpClass();
    await tester.choose(button('나중에 고르기'));
    await tester.choose(label('화요일'));
    expect(find.text('수업 없음'), findsNWidgets(3));
    await tester.choose(button('다음 주'));
    expect(find.text('3월 15일 ~ 19일'), findsOneWidget);
    expect(sent.last, contains('date=2027-03-15'));
    await tester.choose(button('이번 주'));
    expect(find.text('3월 8일 ~ 12일'), findsOneWidget);
    expect(tester.widget<AppButton>(button('이번 주')).onPressed, isNull);
  });

  app('읽지 않은 공지의 수를 보여주고, 읽으면 줄이고, 고친 공지는 다시 알려준다', (tester) async {
    final opened = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (call) async {
        opened.add('${(call.arguments as Map)['url']}');
        return true;
      },
    );
    notices = [
      notice('체육대회', pinned: true, body: '신청은 https://example.com/form에서 해요.'),
      notice('시험'),
    ];
    await tester.setUpClass();
    await tester.choose(button('나중에 고르기'));
    await tester.choose(label('공지, 읽지 않은 공지 2건'));
    expect(find.text('새 글'), findsNWidgets(2));
    expect(find.text('고정'), findsOneWidget);
    await tester.choose(words('체육대회 안내'));
    await tester.tapOnText(
      find.textRange.ofSubstring('https://example.com/form'),
    );
    expect(opened, ['https://example.com/form']);
    await tester.choose(button('목록으로'));
    expect(find.text('새 글'), findsOneWidget);
    await tester.choose(button('시간표로'));
    expect(label('공지, 읽지 않은 공지 1건'), findsOneWidget);

    notices = [notice('체육대회', editedAt: '2027-03-08T00:00:00Z'), notice('시험')];
    await tester.pump(const Duration(minutes: 5));
    await tester.settle();
    expect(label('공지, 읽지 않은 공지 2건'), findsOneWidget);
  });

  app('연결이 끊기면 받아 둔 공지를 보여준다', (tester) async {
    notices = [notice('시험')];
    await tester.setUpClass();
    await tester.choose(button('나중에 고르기'));
    online = false;
    await tester.choose(label('공지, 읽지 않은 공지 1건'));
    expect(words('오전 9:10에 받은 공지를 보여 드려요'), findsOneWidget);
    await tester.choose(words('시험 안내'));
    expect(find.text('내용'), findsOneWidget);
  });

  app('저장한 내용을 지우면 모두 없어지고 학교 코드부터 다시 묻는다', (tester) async {
    notices = [notice('시험')];
    await tester.setUpClass();
    await tester.choose(button('나중에 고르기'));
    await tester.choose(label('공지, 읽지 않은 공지 1건'));
    await tester.choose(words('시험 안내'));
    await tester.choose(button('목록으로'));
    await tester.choose(button('시간표로'));
    await tester.choose(button('바꾸기'));
    await tester.choose(button('저장한 내용 지우기'));
    await tester.choose(button('취소'));
    expect(store.keys, isNotEmpty);
    await tester.choose(button('바꾸기'));
    await tester.choose(button('저장한 내용 지우기'));
    await tester.choose(button('지우기'));
    expect(store.keys, isEmpty);
    expect(words('우리 학교 시간표'), findsOneWidget);
    expect(button('취소'), findsNothing);
  });

  app('글자를 크게 하고 화면이 좁아도 넘치지 않는다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    notices = [notice('겨울방학 중 도서관 운영 시간', pinned: true)];
    await tester.setUpClass();
    await tester.choose(button('나중에 고르기'));
    await tester.choose(button('바꾸기'));
    await tester.choose(button('닫기'));
    await tester.choose(label('공지, 읽지 않은 공지 1건'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('디자인과 글꼴의 라이선스가 앱에 들어 있다', (tester) async {
    registerLicenses();
    final found = <String>{};
    await tester.runAsync(() async {
      await for (final entry in LicenseRegistry.licenses) {
        if (entry.paragraphs.isNotEmpty) found.addAll(entry.packages);
      }
    });
    expect(found, containsAll(['SEED Design', 'Pretendard']));
  });

  test('같은 과목의 분반이 둘이면 몇 번째인지로 구분한다', () {
    final week = Week.fromJson(
      weekOf([
        {
          ...moving,
          'sections': [section('g', '영어', '박*훈'), section('g', '영어', '배*아')],
        },
      ]),
    );
    final groups = groupsOf(week);
    expect(groups.single.sections.map((item) => item.key), ['g:0', 'g:1']);
    const choices = {'l2': (key: 'g:1', label: '영어')};
    final chosen = applyChoices(week, choices).days.first.lessons.single;
    expect(chosen.sections.single.teachers, ['배*아']);
    expect(checkChoices(groups, choices).lost, isEmpty);
    expect(checkChoices(groups, const {}).missing, hasLength(1));
    expect(
      checkChoices(groups, const {'l2': (key: 'x:0', label: '화학')}).lost,
      hasLength(1),
    );
  });
}
