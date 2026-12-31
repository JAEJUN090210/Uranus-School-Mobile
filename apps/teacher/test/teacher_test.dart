import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart' show Material;
import 'package:shared/shared.dart';
import 'package:teacher/data/models.dart';
import 'package:teacher/data/teacher_api.dart';

import 'support.dart';

/// 1-1은 월 이서연, 화 김민수, 수 박지훈, 목 최유진(2시간), 금 이동수업이다.
final classWeek = weekOf([
  lesson('월', '이서연'),
  lesson('화', '김민수'),
  lesson('수', '박지훈'),
  lesson('목', '최유진', period: 1, length: 2),
  lesson('금', '정다은', name: '선택 A', classes: ['1-1', '1-2']),
]);
final myWeek = weekOf([lesson('월', '이서연')]);

Json option(String id, String date, String teacher, [String? problem]) => {
  'blockId': id,
  'date': date,
  'period': 2,
  'length': 1,
  'lesson': '$id과목',
  'teacher': {'id': teacher, 'name': teacher},
  'problem': problem,
};
Json side(String id, String name, String block, String date) => {
  'teacher': {'id': id, 'name': name},
  'blockId': block,
  'date': date,
  'period': 2,
  'length': 1,
  'classes': ['1-1'],
  'lesson': '$block과목',
};
final lee = side('t1', '이서연', '월', '2027-03-08');
final kim = side('t2', '김민수', '화', '2027-03-09');
Json swap(
  String status, {
  Json? requester,
  Json? peer,
  String? note,
  String expiresAt = '2027-03-08T10:00:00',
}) => {
  'id': 'w1',
  'status': status,
  'requester': requester ?? kim,
  'peer': peer ?? lee,
  'reason': '출장',
  'note': note,
  'createdAt': '2027-03-07T00:00:00Z',
  'expiresAt': expiresAt,
};
Json request(
  String kind,
  String status, {
  String requester = 't1',
  String? note,
}) => {
  'id': kind,
  'kind': kind,
  'status': status,
  'requester': {'id': requester, 'name': requester == 't1' ? '이서연' : '김민수'},
  'substitute': kind == 'MAKEUP'
      ? null
      : requester == 't1'
      ? {'id': 't2', 'name': '김민수'}
      : {'id': 't1', 'name': '이서연'},
  'date': kind == 'MAKEUP' ? '2027-03-09' : '2027-03-08',
  'period': kind == 'MAKEUP' ? 1 : 2,
  'length': 1,
  'classes': ['1-1'],
  'lesson': '국어',
  'room': null,
  'reason': '학회',
  'note': note,
  'createdAt': '2027-03-08T00:00:00Z',
  'expiresAt': '2027-03-08T10:00:00',
};
Json notice(String title, {bool mine = false, bool pinned = false}) => {
  'id': title,
  'title': '$title 안내',
  'body': '내용',
  'author': '박지훈',
  'mine': mine,
  'wholeSchool': false,
  'targets': [
    {'grade': 1, 'number': null},
  ],
  'pinned': pinned,
  'createdAt': '2027-03-05T01:00:00Z',
  'editedAt': null,
};

/// 서버에 있는 자료. 테스트에서 바꾼다.
class School {
  List<Json> mine = [];
  List<Json> every = [];
  List<Json> requests = [];
  List<Json> everyRequest = [];
  List<Json> notices = [];
  List<Json> substitutions = [];
  List<Json> makeups = [];
  List<Json> options = [
    option('화', '2027-03-09', '김민수'),
    option('수', '2027-03-10', '박지훈', 'PEER_BUSY'),
  ];
  Json own = myWeek;
  Json ofClass = classWeek;
  String? teacherId = 't1';

  /// 교체에 답했을 때의 결과.
  Json Function(String action) result = (_) => swap('APPLIED');

  /// 대강이나 보강을 신청하거나 답했을 때의 결과.
  Json Function(String action) answer = (_) => request('MAKEUP', 'APPLIED');

  Object? respond(
    String method,
    String path,
    Map<String, String> query,
    Object? body,
  ) {
    if (path == '/teacher/directory') return directory(teacherId: teacherId);
    if (path == '/teacher/timetable') {
      return query.containsKey('grade') ? ofClass : own;
    }
    if (path == '/teacher/substitutions') return substitutions;
    if (path == '/teacher/makeups') return makeups;
    if (path == '/teacher/swaps/options') return options;
    if (method == 'POST' && path.contains('/requests')) {
      final saved = answer(path.split('/').last);
      requests = [if (teacherId != null) saved];
      if (everyRequest.isNotEmpty) everyRequest = [saved];
      return saved;
    }
    if (path == '/teacher/requests') return requests;
    if (path == '/admin/requests') return everyRequest;
    if (method == 'POST' && path.contains('/swaps')) {
      final saved = path == '/teacher/swaps'
          ? swap('PEER_PENDING', requester: lee, peer: kim)
          : result(path.split('/').last);
      mine = [if (teacherId != null) saved];
      if (every.isNotEmpty) every = [saved];
      return saved;
    }
    if (path == '/teacher/swaps') return mine;
    if (path == '/admin/swaps') return every;
    if (path == '/teacher/notices' && method == 'GET') return notices;
    if (path.contains('/notices')) {
      final id = path
          .split('/')
          .where((part) => part.isNotEmpty)
          .elementAtOrNull(2);
      if (method == 'DELETE') {
        notices = notices.where((item) => item['id'] != id).toList();
        return <Json>[];
      }
      final before = notices.where((item) => item['id'] == id).firstOrNull;
      final saved = {...before ?? notice('새', mine: true), ...body! as Json};
      notices = [saved, ...notices.where((item) => item['id'] != saved['id'])];
      return saved;
    }
    return null;
  }
}

void main() {
  late School school;
  setUp(() => school = School());
  void run(String name, Future<void> Function(Phone phone) body) =>
      app(name, (phone) {
        phone.server.respond = school.respond;
        return body(phone);
      });

  group('연결', () {
    late FakeServer server;
    late MemoryTokenStore tokens;
    late TeacherApi api;
    setUp(() async {
      server = FakeServer();
      tokens = MemoryTokenStore();
      api = TeacherApi(
        'https://uranus.test',
        MockClient(server.answer),
        tokens,
      );
      await api.login('CODE2345', 'lee.sy', 'Right-pass-1');
    });

    test('여러 요청이 함께 거절돼도 갱신은 한 번만 한다', () async {
      server.expireAccess();
      await Future.wait([
        for (var i = 0; i < 5; i++) api.request('GET', '/teacher/swaps'),
      ]);
      expect(server.count('/auth/refresh'), 1);
      expect(tokens.value, 'refresh-2');
    });

    test('앱을 다시 켜면 저장한 토큰으로 이어 간다', () async {
      final again = TeacherApi(
        'https://uranus.test',
        MockClient(server.answer),
        tokens,
      );
      expect(await again.hasLogin(), isTrue);
      await again.request('GET', '/teacher/swaps');
      expect(tokens.value, 'refresh-2');
    });

    test('로그인이 끝났으면 저장한 토큰을 지운다', () async {
      server.endSession();
      await expectLater(
        api.request('GET', '/teacher/swaps'),
        throwsA(isA<SessionExpired>()),
      );
      expect(tokens.value, isNull);
    });

    test('연결이 끊겼을 때는 로그인을 지우지 않는다', () async {
      server
        ..expireAccess()
        ..online = false;
      await expectLater(
        api.request('GET', '/teacher/swaps'),
        throwsA(isA<Disconnection>()),
      );
      expect(tokens.value, isNotNull);
      server.online = true;
      await api.request('GET', '/teacher/swaps');
    });

    test('연결이 끊겨도 이 휴대폰에서는 로그아웃한다', () async {
      server.online = false;
      await api.logout();
      expect(tokens.value, isNull);
      expect(await api.hasLogin(), isFalse);
    });
  });

  run('임시 비밀번호로 로그인하면 새 비밀번호부터 정한다', (phone) async {
    phone.server.mustChange = true;
    await phone.start();
    await phone.tap(button('로그인'));
    expect(words('학교 코드를 입력해 주세요.'), findsOneWidget);
    await phone.type('학교 코드', 'code2345');
    await phone.type('아이디', 'lee.sy');
    await phone.type('비밀번호', 'wrong');
    await phone.tap(button('로그인'));
    expect(words('학교 코드, 아이디, 비밀번호를 다시 확인해'), findsOneWidget);
    await phone.type('비밀번호', 'Right-pass-1');
    await phone.tap(button('로그인'));

    expect(words('새 비밀번호를 정해 주세요'), findsOneWidget);
    await phone.type('지금 비밀번호', 'Right-pass-1');
    await phone.type('새 비밀번호', 'short');
    await phone.type('새 비밀번호 한 번 더', 'other');
    await phone.tap(button('바꾸기'));
    expect(words('새 비밀번호와 똑같이 입력해'), findsOneWidget);
    expect(phone.server.count('/auth/password'), 0);
    await phone.type('새 비밀번호', 'New-pass-22');
    await phone.type('새 비밀번호 한 번 더', 'New-pass-22');
    await phone.tap(button('바꾸기'));
    expect(words('이서연 선생님'), findsNothing);
    expect(find.text('이서연 선생님'), findsOneWidget);
  });

  run('끊긴 채 켜도 저장해 둔 시간표를 보여주고, 연결되기 전에는 요청하지 못하게 한다', (phone) async {
    await phone.signIn();
    expect(words('월과목'), findsOneWidget);
    phone.server.online = false;
    await phone.start();
    expect(words('연결이 끊겨서 오전 9:10에 받은 시간표를'), findsOneWidget);
    expect(words('월과목'), findsOneWidget);
    expect(words('수업을 누르면'), findsNothing);
    await phone.tap(words('월과목'));
    expect(find.text('수업 교체 요청'), findsNothing);
    await phone.tap(menu('공지'));
    expect(enabled(phone.tester, '공지 쓰기'), isFalse);

    phone.server.online = true;
    await phone.wait(const Duration(seconds: 30));
    expect(words('연결이 끊겨서'), findsNothing);
    expect(enabled(phone.tester, '공지 쓰기'), isTrue);
  });

  run('로그아웃하면 받아 둔 내용을 지우고 학교 코드만 남긴다', (phone) async {
    school.notices = [notice('시험')];
    await phone.signIn();
    await phone.tap(menu('공지'));
    await phone.tap(words('시험 안내'));
    await phone.tap(button('목록으로'));
    expect(phone.store.values.values.join(), contains('월과목'));
    await phone.tap(label('이서연, 내 계정'));
    await phone.tap(button('로그아웃'));
    expect(words('선생님, 안녕하세요'), findsOneWidget);
    expect(find.text('CODE2345'), findsOneWidget);
    expect(
      phone.store.keys,
      unorderedEquals(['teacher-school-code', 'notices-read:a1', 'push-asked']),
    );
    expect(phone.tokens.value, isNull);
  });

  run('쓰는 도중 로그인이 끝나면 이유를 알리고 받아 둔 내용을 지운다', (phone) async {
    await phone.signIn();
    await phone.tap(menu('교체·신청'));
    phone.server.endSession();
    await phone.wait(const Duration(minutes: 5));
    expect(words('로그인이 끝났어요. 다시 로그인해 주세요.'), findsOneWidget);
    expect(phone.store.keys, ['teacher-school-code', 'push-asked']);
  });

  run('바뀐 수업을 눈에 띄게 하고, 대강과 그 사유를 보여준다', (phone) async {
    school
      ..own = weekOf([
        lesson('월', '이서연', original: ['박지훈']),
      ])
      ..substitutions = [
        {
          'id': 's1',
          'blockId': '월',
          'date': '2027-03-08',
          'period': 2,
          'length': 1,
          'classes': ['1-1'],
          'lesson': '월과목',
          'teacher': {'id': 't3', 'name': '박지훈'},
          'substitute': {'id': 't1', 'name': '이서연'},
          'reason': '병가',
        },
      ];
    await phone.signIn();
    expect(
      find.descendant(of: find.byType(DayList), matching: find.text('대강')),
      findsOneWidget,
    );
    expect(words('원래 박지훈'), findsOneWidget);
    final row = find.ancestor(
      of: words('월과목').first,
      matching: find.byType(Material),
    );
    expect(phone.tester.widget<Material>(row.first).color, Palette.brandWeak);
    expect(words('박지훈 → 이서연'), findsOneWidget);
    expect(words('병가'), findsOneWidget);
  });

  test('보강을 교체할 수 없는 이유를 알려준다', () {
    final week = Week.fromJson(weekOf([lesson('월', '김민수', makeup: true)]));
    final day = week.days.first;
    final mine = Lesson.fromJson(lesson('국', '이서연'));
    final now = DateTime(2027, 3, 8, 9, 10);
    expect(whyNot(day, day.lessons.single, mine, now), '교체할 수 없어요');
    expect(isSwappable(day, day.lessons.single, now), isFalse);
  });

  run('보강과 그 사유, 삭제한 수업과 그 이유를 보여준다', (phone) async {
    final week = weekOf([lesson('월', '이서연', period: 3, makeup: true)]);
    (week['days'] as List<Json>).first['removed'] = [
      lesson('국', '이서연', closed: '체육대회'),
    ];
    final off = weekOf([]);
    (off['days'] as List<Json>).first['removed'] = [
      lesson('국', '이서연', closed: '재량휴업일'),
    ];
    school
      ..own = week
      ..ofClass = off
      ..makeups = [
        {
          'id': 'm1',
          'date': '2027-03-08',
          'period': 3,
          'length': 1,
          'schoolClass': '1-1',
          'lesson': '월과목',
          'teacher': {'id': 't1', 'name': '이서연'},
          'room': null,
          'reason': '진도 보충',
        },
      ];
    await phone.signIn();
    expect(
      find.descendant(of: find.byType(DayList), matching: find.text('보강')),
      findsOneWidget,
    );
    expect(words('국과목 1-1 · 체육대회'), findsOneWidget);
    expect(words('교실 정하지 않음'), findsOneWidget);
    expect(words('진도 보충'), findsOneWidget);
    // 보강은 바꿀 수 없다.
    await phone.tap(words('월과목'));
    expect(find.text('수업을 어떻게 바꿀까요?'), findsNothing);
    await phone.tap(menu('학교 시간표'));
    expect(words('수업 없음 · 재량휴업일'), findsOneWidget);
  });

  run('학교 시간표에서 고른 것을 다음에도 보여준다', (phone) async {
    await phone.signIn();
    await phone.tap(menu('학교 시간표'));
    expect(words('PC의 교사용 앱'), findsNothing);
    await phone.tap(label(RegExp('^학급 고르기')));
    await phone.tap(words('1학년 2반'));
    expect(find.text('1학년 2반'), findsWidgets);
    await phone.tap(label('교사'));
    await phone.tap(label(RegExp('^교사 고르기')));
    await phone.tap(words('김민수'));
    expect(find.text('김민수 선생님'), findsOneWidget);
    await phone.start();
    await phone.tap(menu('학교 시간표'));
    expect(find.text('김민수 선생님'), findsOneWidget);
  });

  run('수업을 맡지 않은 관리자에게는 내 시간표가 없고, PC에서 할 일을 알려준다', (phone) async {
    school.teacherId = null;
    await phone.signIn(admin: true);
    expect(menu('내 시간표'), findsNothing);
    expect(words('PC의 교사용 앱에서 할 수 있어요'), findsOneWidget);
    await phone.tap(menu('교체·신청'));
    expect(find.text('승인할 요청'), findsOneWidget);
    expect(find.text('받은 요청'), findsNothing);
  });

  run('내 수업을 누르고 바꿀 수업을 골라 요청한다', (phone) async {
    await phone.signIn();
    await phone.tap(words('월과목'));
    await phone.tap(button('다른 선생님과 교체'));
    expect(find.text('수업 교체 요청'), findsOneWidget);
    expect(words('바꿀 내 수업'), findsOneWidget);
    expect(words('바꿀 수 있는 수업이 1개 있어요.'), findsOneWidget);
    await phone.tap(label('수요일'));
    expect(words('상대 수업과 겹쳐요'), findsOneWidget);
    await phone.tap(label('목요일'));
    expect(words('수업 길이가 달라요'), findsOneWidget);
    await phone.tap(label('금요일'));
    expect(words('이동수업'), findsOneWidget);

    await phone.tap(button('요청하기'));
    expect(words('바꿀 수업을 골라 주세요.'), findsOneWidget);
    expect(words('사유를 써 주세요.'), findsOneWidget);
    await phone.tap(label('화요일'));
    await phone.tap(words('바꿀 수 있어요'));
    expect(words('고른 수업'), findsOneWidget);
    await phone.type('사유', '출장');
    await phone.tap(button('요청하기'));
    expect(find.text('김민수 선생님에게 교체를 요청했어요'), findsOneWidget);
    expect(phone.server.changes.single.body, {
      'blockId': '월',
      'date': '2027-03-08',
      'peerBlockId': '화',
      'peerDate': '2027-03-09',
      'reason': '출장',
    });
    expect(words('교체 요청 중'), findsOneWidget);
  });

  run('내 수업의 대강을 다른 선생님에게 부탁한다', (phone) async {
    school.answer = (_) => request('SUBSTITUTION', 'PEER_PENDING');
    await phone.signIn();
    await phone.tap(words('월과목'));
    await phone.tap(button('다른 선생님에게 대강 부탁'));
    await phone.tap(button('신청하기'));
    expect(words('대신할 교사를 골라 주세요.'), findsOneWidget);
    expect(words('사유를 써 주세요.'), findsOneWidget);
    await phone.tap(label(RegExp('^대신할 교사')));
    expect(words('이서연'), findsNothing);
    await phone.tap(words('김민수'));
    await phone.type('사유', '학회');
    phone.server.refuse['/teacher/requests/substitution'] = 'TEACHER_BUSY';
    await phone.tap(button('신청하기'));
    expect(words('같은 시간에 다른 수업이 있는 교사예요'), findsOneWidget);
    phone.server.refuse.clear();
    await phone.tap(button('신청하기'));
    expect(find.text('김민수 선생님에게 대강을 부탁했어요'), findsOneWidget);
    expect(phone.server.changes.last.body, {
      'blockId': '월',
      'date': '2027-03-08',
      'substituteId': 't2',
      'reason': '학회',
    });
    expect(words('대강 신청 중'), findsOneWidget);
    await phone.tap(words('월과목'));
    expect(find.text('수업을 어떻게 바꿀까요?'), findsNothing);
  });

  run('빈칸을 누르고 반의 시간표를 보면서 보강을 신청한다', (phone) async {
    school.answer = (_) => request('MAKEUP', 'ADMIN_PENDING');
    await phone.signIn();
    // 이미 시작한 1교시는 누를 수 없다.
    await phone.tap(find.text('1교시'));
    expect(find.text('보강 신청'), findsNothing);
    await phone.tap(label('화요일'));
    await phone.tap(find.text('2교시'));
    expect(words('학급을 고르면 시간표를 보여 드려요.'), findsOneWidget);
    expect(label('날짜, 3월 9일 화'), findsOneWidget);
    await phone.tap(label(RegExp('^학급')));
    await phone.tap(words('1-1'));
    expect(words('화과목'), findsOneWidget);
    expect(words('고른 교시에 다른 수업이 있어요.'), findsOneWidget);
    await phone.tap(button('신청하기'));
    expect(phone.server.changes, isEmpty);
    await phone.tap(label(RegExp('^시작 교시')));
    expect(words('반 수업'), findsOneWidget);
    await phone.tap(
      find.descendant(of: find.byType(DialogBox), matching: words('1교시')),
    );
    expect(label('끝 교시, 1교시'), findsOneWidget);
    // 2교시에 반 수업이 있어서 더 길게 할 수 없다.
    await phone.tap(label(RegExp('^끝 교시')));
    expect(
      find.descendant(of: find.byType(DialogBox), matching: words('교시')),
      findsNWidgets(2),
    );
    await phone.tap(
      find.descendant(of: find.byType(DialogBox), matching: words('1교시')),
    );
    await phone.tap(label(RegExp('^과목')));
    await phone.tap(words('국어'));
    await phone.type('사유', '진도 보충');
    await phone.tester.binding.handlePopRoute();
    await phone.settle();
    await phone.tap(button('계속 입력하기'));
    await phone.tap(button('신청하기'));
    expect(find.text('보강을 신청했어요. 관리자가 승인하면 시간표에 반영돼요'), findsOneWidget);
    expect(phone.server.changes.single.body, {
      'date': '2027-03-09',
      'period': 1,
      'length': 1,
      'grade': 1,
      'number': 1,
      'subjectId': 'k',
      'roomId': null,
      'reason': '진도 보충',
    });
    // 보던 날로 돌아온다.
    expect(words('보강 신청 중'), findsOneWidget);
  });

  run('부탁받은 대강을 수락하고, 관리자는 보강을 승인하지만 되돌리지는 않는다', (phone) async {
    school
      ..requests = [request('SUBSTITUTION', 'PEER_PENDING', requester: 't2')]
      ..answer = (_) =>
          request('SUBSTITUTION', 'ADMIN_PENDING', requester: 't2');
    await phone.signIn();
    expect(label('교체·신청, 답할 요청 1건'), findsOneWidget);
    await phone.tap(menu('교체·신청'));
    await phone.tap(words('김민수 국어'));
    expect(find.text('대강 내용'), findsOneWidget);
    await phone.tap(button('수락하기'));
    expect(phone.server.changes.single.path, endsWith('/acceptance'));
    expect(find.text('수락했어요. 관리자가 승인하면 시간표에 반영돼요'), findsOneWidget);
    await phone.tap(button('목록으로'));

    school
      ..teacherId = null
      ..requests = []
      ..everyRequest = [request('MAKEUP', 'ADMIN_PENDING')]
      ..answer = (_) => request('MAKEUP', 'APPLIED');
    phone.tokens.value = null;
    await phone.signIn(admin: true);
    await phone.tap(menu('교체·신청'));
    await phone.tap(words('이서연 국어'));
    expect(words('정하지 않음'), findsOneWidget);
    await phone.tap(button('승인하기'));
    expect(phone.server.changes.last.path, '/admin/requests/MAKEUP/approval');
    expect(find.text('보강을 시간표에 반영했어요'), findsOneWidget);
    expect(button('되돌리기'), findsNothing);
  });

  run('로그인하면 알림을 받고, 내 계정에서 끄거나 로그아웃하면 멈춘다', (phone) async {
    await phone.start();
    expect(phone.push.asked, 0);
    await phone.signIn();
    expect(phone.server.devices.single, {
      'address': 'device-1',
      'timetable': true,
    });
    await phone.tap(button('이서연'));
    expect(label('공지'), findsOneWidget, reason: '아래 메뉴에만 있다');
    await phone.tap(label('시간표 변경과 교체·신청'));
    expect((phone.server.devices.last! as Json)['timetable'], isFalse);
    expect(phone.push.registeredNow, isFalse);
    await phone.tap(label('시간표 변경과 교체·신청'));
    expect(phone.push.registeredNow, isTrue);
    await phone.tap(button('로그아웃'));
    expect(phone.push.registeredNow, isFalse);
  });

  run('알림을 누르면 관련 화면을 열지만, 쓰던 내용이 있으면 옮기지 않는다', (phone) async {
    phone.push.first = const PushMessage(
      title: '수업 교체 요청이 왔어요',
      place: PushPlace.requests,
      date: '2027-03-08',
    );
    await phone.signIn();
    expect(find.text('받은 요청'), findsOneWidget);
    const changed = PushMessage(
      title: '대강이 배정됐어요',
      place: PushPlace.week,
      date: '2027-03-17',
    );
    phone.push.open(changed);
    await phone.settle();
    expect(find.text('3월 15일 ~ 19일'), findsOneWidget);
    await phone.tap(button('이번 주'));

    await phone.tap(words('월과목'));
    await phone.tap(button('다른 선생님과 교체'));
    await phone.type('사유', '출장');
    phone.push.open(changed);
    await phone.settle();
    expect(find.text('출장'), findsOneWidget);
    expect(find.text('대강이 배정됐어요'), findsOneWidget);
  });

  run('쓰던 내용이 있으면 뒤로 갈 때 먼저 묻는다', (phone) async {
    await phone.signIn();
    await phone.tap(words('월과목'));
    await phone.tap(button('다른 선생님과 교체'));
    await phone.type('사유', '출장');
    await phone.tester.binding.handlePopRoute();
    await phone.settle();
    await phone.tap(button('계속 입력하기'));
    expect(find.text('출장'), findsOneWidget);
    await phone.tester.binding.handlePopRoute();
    await phone.settle();
    await phone.tap(button('나가기'));
    expect(find.text('수업 교체 요청'), findsNothing);
    expect(find.text('내 시간표'), findsWidgets);
  });

  run('받은 요청의 수를 메뉴에 보여주고, 수락하거나 이유를 적어 거절한다', (phone) async {
    school
      ..mine = [swap('PEER_PENDING')]
      ..result = (_) => swap('ADMIN_PENDING');
    await phone.signIn();
    expect(label('교체·신청, 답할 요청 1건'), findsOneWidget);
    await phone.tap(menu('교체·신청'));
    await phone.tap(words('김민수 화과목'));
    expect(words('3월 9일 화 2교시 → 3월 8일 월 2교시'), findsOneWidget);
    await phone.tap(button('수락하기'));
    expect(find.text('수락했어요. 관리자가 승인하면 시간표에 반영돼요'), findsOneWidget);
    expect(phone.server.changes.single.path, '/teacher/swaps/w1/acceptance');
    expect(button('수락하기'), findsNothing);

    school
      ..mine = [swap('PEER_PENDING')]
      ..result = (_) => swap('REJECTED', note: '그날은 어려워요');
    await phone.wait(const Duration(minutes: 5));
    await phone.tap(button('거절하기'));
    await phone.type('이유', '그날은 어려워요');
    await phone.tap(button('거절하기').last);
    expect(find.text('요청을 거절했어요'), findsOneWidget);
    expect(phone.server.changes.last.body, {'note': '그날은 어려워요'});
    expect(words('그날은 어려워요'), findsOneWidget);
  });

  run('수락하는 사이에 시간표가 바뀌었으면 교체하지 못했다고 알린다', (phone) async {
    school
      ..mine = [swap('PEER_PENDING')]
      ..result = (_) => swap('CANCELLED');
    await phone.signIn();
    await phone.tap(menu('교체·신청'));
    await phone.tap(words('김민수 화과목'));
    await phone.tap(button('수락하기'));
    expect(find.text('그사이 시간표가 바뀌어서 교체하지 못했어요'), findsOneWidget);
  });

  run('관리자는 승인하고, 되돌리지 못하면 이유를 본다', (phone) async {
    school
      ..teacherId = null
      ..every = [swap('ADMIN_PENDING')]
      ..result = (action) =>
          swap(action == 'approval' ? 'APPLIED' : 'CANCELLED');
    await phone.signIn(admin: true);
    await phone.tap(menu('교체·신청'));
    await phone.tap(words('김민수 화과목'));
    expect(button('반려하기'), findsOneWidget);
    await phone.tap(button('승인하기'));
    expect(find.text('교체를 시간표에 반영했어요'), findsOneWidget);

    phone.server.refuse['/admin/swaps/w1/cancellation'] = 'NOT_SWAPPABLE';
    await phone.tap(button('되돌리기'));
    await phone.tap(button('되돌리기').last);
    expect(words('새로 맡은 수업이 있어서 되돌릴 수 없어요'), findsOneWidget);
    phone.server.refuse.clear();
    await phone.tap(button('되돌리기').last);
    expect(find.text('교체를 되돌렸어요'), findsOneWidget);
  });

  run('대상을 고르고 공지를 써서 올리고, 고치고, 지운다', (phone) async {
    await phone.signIn();
    await phone.tap(menu('공지'));
    await phone.tap(button('공지 쓰기'));
    expect(label('학교 전체'), findsNothing);
    await phone.tap(button('올리기'));
    for (final text in ['공지를 볼 학년이나', '제목을 써', '내용을 써']) {
      expect(words(text), findsOneWidget);
    }
    await phone.tap(label('1학년 전체'));
    await phone.tap(label('1-2'));
    await phone.tap(label('2학년 전체'));
    await phone.type('제목', '체육대회');
    await phone.type('내용', '금요일이에요.');
    await phone.tap(button('올리기'));
    expect(find.text('공지를 올렸어요'), findsOneWidget);
    expect(phone.server.changes.single.body, {
      'title': '체육대회',
      'body': '금요일이에요.',
      'wholeSchool': false,
      'targets': [
        {'grade': 1, 'number': 1},
        {'grade': 2, 'number': null},
      ],
    });

    await phone.tap(words('체육대회'));
    await phone.tap(button('고치기'));
    expect(enabled(phone.tester, '저장하기'), isFalse);
    await phone.type('내용', '목요일이에요.');
    await phone.tap(button('저장하기'));
    expect(phone.server.changes.last.method, 'PUT');
    expect(find.text('목요일이에요.'), findsOneWidget);
    await phone.tap(button('삭제'));
    await phone.tap(button('삭제하기'));
    expect(find.text('공지를 삭제했어요'), findsOneWidget);
    expect(words('이번 학기에 쓴 공지가 없어요.'), findsOneWidget);
  });

  run('관리자는 학교 전체에 쓰고, 다른 사람의 공지를 고정하지만 고치지는 못한다', (phone) async {
    school.notices = [notice('시험')];
    await phone.signIn(admin: true);
    expect(label('공지, 읽지 않은 공지 1건'), findsOneWidget);
    await phone.tap(menu('공지'));
    await phone.tap(words('시험 안내'));
    expect(button('고치기'), findsNothing);
    phone.server.refuse['/admin/notices/시험/pin'] = 'PIN_LIMIT';
    await phone.tap(button('위에 고정하기'));
    expect(find.textContaining('3개까지 고정할 수 있어요'), findsOneWidget);
    await phone.tap(button('목록으로'));
    expect(label('공지'), findsWidgets);
    await phone.tap(button('공지 쓰기'));
    await phone.tap(label('학교 전체'));
    expect(label('1학년 전체'), findsNothing);
    await phone.type('제목', '개학');
    await phone.type('내용', '안내');
    await phone.tap(button('올리기'));
    expect((phone.server.changes.last.body! as Json)['wholeSchool'], isTrue);
  });

  run('글자를 크게 하고 화면이 좁아도 넘치지 않는다', (phone) async {
    final tester = phone.tester;
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    school
      ..mine = [swap('PEER_PENDING')]
      ..notices = [notice('겨울방학 중 도서관 운영', mine: true)];
    await phone.signIn(admin: true);
    for (final name in ['학교 시간표', '교체·신청', '공지']) {
      await phone.tap(menu(name));
    }
    await phone.tap(words('겨울방학'));
    await phone.tap(button('고치기'));
    await phone.tester.binding.handlePopRoute();
    await phone.settle();
    await phone.tap(button('목록으로'));
    await phone.tap(menu('교체·신청'));
    await phone.tap(words('김민수 화과목'));
    await phone.tap(button('거절하기'));
    await phone.tap(button('그만두기'));
    await phone.tap(button('목록으로'));
    await phone.tap(menu('내 시간표'));
    await phone.tap(label('화요일'));
    await phone.tap(find.text('1교시'));
    expect(find.text('보강 신청'), findsWidgets);
    await phone.tap(label(RegExp('^학급')));
    await phone.tap(words('1-1'));
    await phone.tap(label(RegExp('^시작 교시')));
    expect(tester.takeException(), isNull);
  });

  test('학년 전체에서 한 반을 빼면 나머지 반이 된다', () {
    const targets = <Target>[(grade: 1, number: null), (grade: 2, number: 3)];
    final members = <Target>[
      for (final number in [1, 2, 3]) (grade: 1, number: number),
    ];
    final without = toggleClass(targets, members, (grade: 1, number: 2));
    expect(without, [
      (grade: 2, number: 3),
      (grade: 1, number: 1),
      (grade: 1, number: 3),
    ]);
    expect(toggleGrade(without, 1), [
      (grade: 2, number: 3),
      (grade: 1, number: null),
    ]);
    expect(toggleGrade(targets, 1), [(grade: 2, number: 3)]);
  });
}
