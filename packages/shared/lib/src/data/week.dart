import 'dart:math';

/// 월요일부터 금요일까지. 서버의 요일 1~5와 순서가 같다.
const days = ['월', '화', '수', '목', '금'];

typedef Json = Map<String, dynamic>;

List<T> _list<T>(Object? json, T Function(Json) read) => [
  for (final item in (json as List?) ?? const []) read(item as Json),
];

/// 공개된 시간표의 한 주.
class Week {
  const Week(this.days);

  Week.fromJson(Json json) : days = _list(json['days'], Day.fromJson);

  final List<Day> days;
}

/// 공개된 시간표의 하루. 날짜는 2027-03-08, 시각은 09:00:00 형식이다.
class Day {
  const Day({
    required this.date,
    required this.inTerm,
    required this.publishedAt,
    required this.periods,
    required this.lessons,
    this.removed = const [],
  });

  Day.fromJson(Json json)
    : date = json['date'] as String,
      inTerm = json['inTerm'] as bool,
      publishedAt = json['publishedAt'] as String?,
      periods = _list(
        json['periods'],
        (item) => (
          startsAt: item['startsAt'] as String,
          endsAt: item['endsAt'] as String,
        ),
      ),
      lessons = _list(json['lessons'], Lesson.fromJson),
      removed = _list(json['removed'], Lesson.fromJson);

  final String date;
  final bool inTerm;

  /// 이 날 적용되는 시간표를 공개한 때. 공개한 시간표가 없으면 null이다.
  final String? publishedAt;
  final List<({String startsAt, String endsAt})> periods;
  final List<Lesson> lessons;

  /// 원래 이 날이지만 하지 않는 수업. 교체로 옮겨 갔거나, 삭제했거나, 이 교사 대신 다른 교사가 맡았다.
  final List<Lesson> removed;

  Day withLessons(List<Lesson> lessons) => Day(
    date: date,
    inTerm: inTerm,
    publishedAt: publishedAt,
    periods: periods,
    lessons: lessons,
    removed: removed,
  );
}

/// 교체로 옮겨 온 때나 옮겨 간 때.
typedef Moved = ({String date, int period});

Moved? _moved(Object? json) => json == null
    ? null
    : (date: (json as Json)['date'] as String, period: json['period'] as int);

/// 수업을 삭제한 이유. 학생에게는 reason이 null이다.
typedef Closure = ({String? reason});

/// 이동수업이면 name에 묶음 이름이 있고 sections가 여러 개일 수 있다.
///
/// 일부 교시만 삭제한 수업은 하는 교시와 하지 않는 교시로 나뉘어 온다.
class Lesson {
  const Lesson({
    required this.id,
    required this.lessonId,
    required this.period,
    required this.length,
    required this.name,
    required this.classes,
    required this.sections,
    this.movedFrom,
    this.movedTo,
    this.makeup = false,
    this.closure,
  });

  Lesson.fromJson(Json json)
    : id = json['id'] as String,
      lessonId = json['lessonId'] as String,
      period = json['period'] as int,
      length = json['length'] as int,
      name = json['name'] as String?,
      classes = (json['classes'] as List).cast<String>(),
      sections = _list(json['sections'], Section.fromJson),
      movedFrom = _moved(json['movedFrom']),
      movedTo = _moved(json['movedTo']),
      makeup = json['makeup'] as bool? ?? false,
      closure = json['closure'] == null
          ? null
          : (reason: (json['closure'] as Json)['reason'] as String?);

  final String id;
  final String lessonId;
  final int period;
  final int length;
  final String? name;
  final List<String> classes;
  final List<Section> sections;
  final Moved? movedFrom;
  final Moved? movedTo;

  /// 빈 시간에 한 번 더 하는 수업.
  final bool makeup;

  /// 삭제한 수업이면 있다. removed에만 있다.
  final Closure? closure;

  /// 이동수업에서 고른 과목만 남긴다.
  Lesson only(Section section) => Lesson(
    id: id,
    lessonId: lessonId,
    period: period,
    length: length,
    name: null,
    classes: classes,
    sections: [section],
    movedFrom: movedFrom,
    movedTo: movedTo,
    makeup: makeup,
    closure: closure,
  );

  bool covers(int period) =>
      this.period <= period && period < this.period + length;

  bool overlaps(Lesson other) =>
      period < other.period + other.length && other.period < period + length;
}

class Section {
  const Section({
    required this.subjectId,
    required this.subject,
    required this.room,
    required this.teachers,
    this.originalTeachers,
  });

  Section.fromJson(Json json)
    : subjectId = json['subjectId'] as String,
      subject = json['subject'] as String,
      room = json['room'] as String?,
      teachers = (json['teachers'] as List).cast<String>(),
      originalTeachers = (json['originalTeachers'] as List?)?.cast<String>();

  final String subjectId;
  final String subject;
  final String? room;

  /// 그 날 실제로 수업하는 교사.
  final List<String> teachers;

  /// 대강이면 원래 담당 교사. 학생에게 이름을 숨기는 학교면 비어 있다.
  final List<String>? originalTeachers;
}

/// 누구의 시간표인지. 칸에 적는 내용이 달라진다.
///
/// student는 학생이 보는 학급 시간표이다. 무엇이 어떻게 바뀌었는지는 교사에게만 자세히 보여준다.
enum Whose { schoolClass, teacher, room, student }

String _two(int value) => value.toString().padLeft(2, '0');

/// 이 휴대폰의 날짜를 2027-03-08 형식으로 적는다.
String dateOf(DateTime date) =>
    '${date.year}-${_two(date.month)}-${_two(date.day)}';

/// 시간대가 바뀌는 날에도 하루씩 옮기도록 날짜로만 계산한다.
String addDays(String date, int count) {
  final day = DateTime.parse(date);
  return dateOf(DateTime(day.year, day.month, day.day + count));
}

/// 처음 보여줄 주의 월요일. 토요일과 일요일에는 다음 주를 보여준다.
String currentMonday(DateTime now) =>
    addDays(dateOf(now), switch (now.weekday) {
      DateTime.saturday => 2,
      DateTime.sunday => 1,
      final weekday => 1 - weekday,
    });

String moveWeek(String monday, int weeks) => addDays(monday, weeks * 7);

/// "3월 8일 ~ 12일", 달이 바뀌면 "3월 29일 ~ 4월 2일".
String weekLabel(String monday) {
  final first = DateTime.parse(monday);
  final last = DateTime.parse(addDays(monday, 4));
  final month = last.month == first.month ? '' : '${last.month}월 ';
  return '${first.month}월 ${first.day}일 ~ $month${last.day}일';
}

String _unique(Iterable<String?> items) =>
    items.nonNulls.where((item) => item.isNotEmpty).toSet().join(', ');

typedef LessonText = ({String title, List<String> lines});

/// 칸에 적을 내용. 학급 시간표에서 이동수업은 묶음 이름과 과목들을 적는다.
LessonText textOf(Lesson lesson, Whose view) {
  final subjects = _unique(lesson.sections.map((section) => section.subject));
  final name = lesson.name;
  if ((view == Whose.schoolClass || view == Whose.student) && name != null) {
    return (title: name, lines: [subjects]);
  }
  final classes = lesson.classes.join(', ');
  final rooms = _unique(lesson.sections.map((section) => section.room));
  final teachers = _unique(
    lesson.sections.expand((section) => section.teachers),
  );
  final lines = switch (view) {
    Whose.schoolClass || Whose.student => [teachers, rooms],
    Whose.teacher => [classes, rooms],
    Whose.room => [classes, teachers],
  };
  return (
    title: subjects,
    lines: lines.where((line) => line.isNotEmpty).toList(),
  );
}

/// "9일 1교시". 달이 다르면 "4월 2일 1교시".
String _timeLabel(Moved time, String from) {
  final date = DateTime.parse(time.date);
  final sameMonth = time.date.substring(0, 7) == from.substring(0, 7);
  return '${sameMonth ? '' : '${date.month}월 '}${date.day}일 ${time.period}교시';
}

/// label은 "대강", "교체", "교체·대강", "보강" 중 하나이고, note는 바뀌기 전의 내용이다.
typedef Change = ({String label, String note});

/// 이 날만 바뀐 수업이면 무엇이 바뀌었는지.
Change? changeOf(Day day, Lesson lesson, Whose view) {
  final substituted = [
    for (final section in lesson.sections)
      if (section.originalTeachers != null) section,
  ];
  final from = lesson.movedFrom;
  if (!lesson.makeup && from == null && substituted.isEmpty) return null;
  if (view == Whose.student) return (label: '교체', note: '');
  if (lesson.makeup) return (label: '보강', note: '');
  final notes = <String>[];
  if (from != null) {
    // 학급에서는 그 자리에 있던 수업이, 교사와 교실에서는 언제 하던 수업인지가 궁금하다.
    final before = day.removed
        .where((item) => item.movedTo != null && item.overlaps(lesson))
        .firstOrNull;
    notes.add(
      view == Whose.schoolClass && before != null
          ? '원래 ${textOf(before, view).title}'
          : '${_timeLabel(from, day.date)}에서 옮김',
    );
  }
  if (substituted.isNotEmpty) {
    final names = _unique(
      substituted.expand((section) => section.originalTeachers!),
    );
    // 과목을 고르지 않은 이동수업은 어느 과목이 바뀌었는지 알려준다.
    if (lesson.sections.length > 1) {
      notes.add(_unique(substituted.map((section) => section.subject)));
    } else if (names.isNotEmpty) {
      notes.add('원래 $names');
    }
  }
  return (
    label: from == null
        ? '대강'
        : substituted.isEmpty
        ? '교체'
        : '교체·대강',
    note: notes.join(', '),
  );
}

/// 그 학급의 수업을 모두 삭제한 날에 적을 말. 아니면 null이다.
///
/// 교사와 교실은 원래 수업이 적은 날이 많아서 수업마다 적는다.
String? closedDay(Day day, Whose view) {
  final closed =
      (view == Whose.schoolClass || view == Whose.student) &&
      day.lessons.isEmpty &&
      day.removed.isNotEmpty &&
      day.removed.every((lesson) => lesson.closure != null);
  if (!closed) return null;
  final reasons = _unique(day.removed.map((lesson) => lesson.closure?.reason));
  return ['수업 없음', if (reasons.isNotEmpty) reasons].join(' · ');
}

typedef Vacancy = ({int period, String note});

/// 하지 않게 되어 비어 있는 교시와, 원래 무슨 수업이고 왜 하지 않는지. 다른 수업이 들어온 교시는 빠진다.
///
/// 학생에게는 무엇이 왜 없어졌는지 알리지 않으므로 삭제한 수업은 빠진다.
List<Vacancy> vacancies(Day day, Whose view) => [
  for (final lesson in day.removed)
    if (lesson.closure == null || view != Whose.student)
      for (var index = 0; index < lesson.length; index++)
        if (!day.lessons.any((other) => other.covers(lesson.period + index)))
          (period: lesson.period + index, note: _goneNote(day, lesson, view)),
];

String _goneNote(Day day, Lesson lesson, Whose view) {
  final title = [
    textOf(lesson, view).title,
    if (view == Whose.teacher) lesson.classes.join(', '),
  ].where((part) => part.isNotEmpty).join(' ');
  if (lesson.closure case final closure?) {
    return [title, ?closure.reason].join(' · ');
  }
  if (view == Whose.student) return '$title 교체';
  if (lesson.movedTo case final to?) {
    return '$title ${_timeLabel(to, day.date)}로 옮김';
  }
  final teachers = lesson.sections.expand((section) => section.teachers);
  return '$title ${_unique(teachers)} 대강';
}

/// 시간표가 없는 날의 이유. 시간표가 있으면 null이다.
String? emptyReason(Day day) {
  if (!day.inTerm) return '학기가 아니에요';
  if (day.publishedAt == null) return '아직 공개된 시간표가 없어요';
  return null;
}

/// 가장 늦게 끝나는 날의 교시 시각.
List<({String startsAt, String endsAt})> longestPeriods(Week week) =>
    week.days.fold(
      const [],
      (longest, day) =>
          day.periods.length > longest.length ? day.periods : longest,
    );

/// 닷새 모두 같은 이유로 비어 있으면 그 이유.
String? emptyWeekReason(Week week) {
  final reasons = week.days.map(emptyReason).toSet();
  return reasons.length == 1 ? reasons.first : null;
}

/// 09:00:00을 09:00으로 적는다.
String shortTime(String time) => time.substring(0, min(5, time.length));

/// 받은 시각. 오늘이면 시각만, 아니면 날짜도 적는다.
String receivedAt(DateTime at, DateTime now) {
  final local = at.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final time = '${local.hour < 12 ? '오전' : '오후'} $hour:${_two(local.minute)}';
  return dateOf(local) == dateOf(now)
      ? time
      : '${local.month}월 ${local.day}일 $time';
}
