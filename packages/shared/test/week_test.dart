import 'package:flutter_test/flutter_test.dart';
import 'package:shared/shared.dart';

Section section({
  String subject = '국어',
  String? room = '1-1 교실',
  List<String> teachers = const ['이서연'],
  List<String>? original,
}) => Section(
  subjectId: subject,
  subject: subject,
  room: room,
  teachers: teachers,
  originalTeachers: original,
);

Lesson lesson({
  int period = 1,
  int length = 1,
  String? name,
  List<String> classes = const ['1-1'],
  List<Section>? sections,
  Moved? from,
  Moved? to,
  bool makeup = false,
  Closure? closure,
}) => Lesson(
  id: 'b$period',
  lessonId: 'l$period',
  period: period,
  length: length,
  name: name,
  classes: classes,
  sections: sections ?? [section()],
  movedFrom: from,
  movedTo: to,
  makeup: makeup,
  closure: closure,
);

Day day({
  List<Lesson> lessons = const [],
  List<Lesson> removed = const [],
  bool inTerm = true,
  String? publishedAt = '2027-03-01T00:00:00Z',
}) => Day(
  date: '2027-03-08',
  inTerm: inTerm,
  publishedAt: publishedAt,
  periods: const [
    (startsAt: '09:00', endsAt: '09:50'),
    (startsAt: '10:00:00', endsAt: '10:50:00'),
    (startsAt: '11:00', endsAt: '11:50'),
  ],
  lessons: lessons,
  removed: removed,
);

void main() {
  test('주말에는 다음 주를 보여주고 달이 바뀌는 주를 알맞게 적는다', () {
    String monday(String date) =>
        currentMonday(DateTime.parse('$date 10:00:00'));
    expect(
      ['2027-03-08', '2027-03-12', '2027-03-13', '2027-03-14'].map(monday),
      ['2027-03-08', '2027-03-08', '2027-03-15', '2027-03-15'],
    );
    expect(moveWeek('2027-12-27', 1), '2028-01-03');
    expect(weekLabel('2027-03-08'), '3월 8일 ~ 12일');
    expect(weekLabel('2027-03-29'), '3월 29일 ~ 4월 2일');
  });

  test('보는 대상에 맞는 내용을 적는다', () {
    final moving = lesson(
      name: '선택 A',
      classes: ['2-1', '2-2'],
      sections: [
        section(subject: '물리학'),
        section(subject: '경제', room: null),
      ],
    );
    expect(textOf(moving, Whose.schoolClass).title, '선택 A');
    expect(textOf(moving, Whose.schoolClass).lines, ['물리학, 경제']);
    expect(textOf(lesson(), Whose.schoolClass).lines, ['이서연', '1-1 교실']);
    expect(textOf(lesson(), Whose.teacher).lines, ['1-1', '1-1 교실']);
    expect(textOf(lesson(), Whose.room).lines, ['1-1', '이서연']);
    expect(emptyReason(day(publishedAt: null)), '아직 공개된 시간표가 없어요');
    expect(emptyReason(day(inTerm: false)), '학기가 아니에요');
    expect(emptyReason(day()), isNull);
  });

  test('대강과 교체를 바뀌기 전의 내용과 함께 알려준다', () {
    final substituted = lesson(
      sections: [
        section(teachers: ['김민수'], original: ['이서연']),
      ],
    );
    expect(changeOf(day(), substituted, Whose.schoolClass), (
      label: '대강',
      note: '원래 이서연',
    ));
    final hidden = lesson(
      sections: [section(teachers: [], original: [])],
    );
    expect(changeOf(day(), hidden, Whose.schoolClass), (label: '대강', note: ''));

    final came = lesson(period: 2, from: (date: '2027-04-02', period: 1));
    final left = lesson(
      period: 2,
      sections: [section(subject: '수학')],
      to: (date: '2027-03-09', period: 1),
    );
    final both = day(lessons: [came], removed: [left]);
    expect(changeOf(both, came, Whose.schoolClass), (
      label: '교체',
      note: '원래 수학',
    ));
    expect(changeOf(both, came, Whose.teacher)?.note, '4월 2일 1교시에서 옮김');
    expect(vacancies(both, Whose.schoolClass), isEmpty);
    expect(changeOf(day(), lesson(), Whose.schoolClass), isNull);

    final vacant = vacancies(day(removed: [left]), Whose.schoolClass).single;
    expect(vacant, (period: 2, note: '수학 9일 1교시로 옮김'));

    // 학생에게는 모두 교체라고만 알린다.
    const brief = (label: '교체', note: '');
    expect(changeOf(day(), substituted, Whose.student), brief);
    expect(changeOf(both, came, Whose.student), brief);
    expect(changeOf(day(), lesson(), Whose.student), isNull);
    expect(vacancies(day(removed: [left]), Whose.student).single.note, '수학 교체');
  });

  test('보강과 삭제한 수업을 표시하고, 학생에게는 자세히 알리지 않는다', () {
    final extra = lesson(period: 2, makeup: true);
    const closure = (reason: '체육대회');
    final closed = lesson(length: 3, closure: closure);
    final today = day(lessons: [extra], removed: [closed]);
    expect(changeOf(today, extra, Whose.schoolClass), (label: '보강', note: ''));
    expect(changeOf(today, extra, Whose.student), (label: '교체', note: ''));
    // 보강이 들어온 교시만 빠진다.
    expect(vacancies(today, Whose.teacher), [
      (period: 1, note: '국어 1-1 · 체육대회'),
      (period: 3, note: '국어 1-1 · 체육대회'),
    ]);
    expect(vacancies(today, Whose.student), isEmpty);

    expect(closedDay(today, Whose.schoolClass), isNull);
    final off = day(removed: [closed]);
    expect(closedDay(off, Whose.schoolClass), '수업 없음 · 체육대회');
    expect(closedDay(off, Whose.teacher), isNull);
    final hidden = day(removed: [lesson(closure: (reason: null))]);
    expect(closedDay(hidden, Whose.student), '수업 없음');
    expect(closedDay(day(), Whose.student), isNull);
  });

  test('받은 시각은 오늘이면 시각만 적는다', () {
    final now = DateTime(2027, 3, 8, 15);
    expect(receivedAt(DateTime(2027, 3, 8, 9, 5), now), '오전 9:05');
    expect(receivedAt(DateTime(2027, 3, 8, 0, 5), now), '오전 12:05');
    expect(receivedAt(DateTime(2027, 3, 7, 18, 30), now), '3월 7일 오후 6:30');
  });

  test('글에서 주소를 찾고, 붙어 있는 한글과 문장 부호는 뺀다', () {
    List<String> links(String text) => [
      for (final part in splitLinks(text))
        if (part.isLink) part.text,
    ];
    expect(links('https://a.kr/x?q=1&b=%20에서 (http://b.kr/c), https://d.kr.'), [
      'https://a.kr/x?q=1&b=%20',
      'http://b.kr/c',
      'https://d.kr',
    ]);
    expect(links('javascript:alert(1) ftp://a.kr www.a.kr'), isEmpty);
    expect(
      splitLinks('앞 https://a.kr 뒤').map((part) => part.text).join(),
      '앞 https://a.kr 뒤',
    );
  });

  test('저장한 것이 많으면 오래된 것부터 지우고, 망가진 것은 없는 것으로 본다', () {
    final store = MemoryStore();
    final saved = SavedAnswers(store, 'week:', max: 2);
    store.set('week:옛것', '{"at": 1, "data": 1}');
    store.set('week:망가짐', '{');
    store.set('다른 것', 'x');
    saved.save('새것', {'a': 1});
    expect(store.keys, unorderedEquals(['다른 것', 'week:옛것', 'week:새것']));
    expect(saved.load('망가짐'), isNull);
    expect(saved.load('새것')?.json, {'a': 1});
    saved.clear();
    expect(store.keys, ['다른 것']);
  });

  test('서버 주소는 https만 쓰고, 개발할 때 쓰는 주소만 http를 허용한다', () {
    expect(checkServer('https://uranus.test').host, 'uranus.test');
    expect(checkServer('http://10.0.2.2:8080').port, 8080);
    expect(() => checkServer('http://uranus.test'), throwsArgumentError);
    expect(() => checkServer(''), throwsArgumentError);
  });
}
