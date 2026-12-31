import 'package:shared/shared.dart';

/// 로그인한 교사나 학교 관리자.
class Me {
  const Me({
    required this.id,
    required this.loginId,
    required this.name,
    required this.admin,
    required this.school,
    required this.schoolCode,
  });

  Me.fromJson(Json json)
    : id = json['id'] as String,
      loginId = json['loginId'] as String,
      name = json['name'] as String,
      admin = json['role'] == 'SCHOOL_ADMIN',
      school = (json['school'] as Json)['name'] as String,
      schoolCode = (json['school'] as Json)['code'] as String;

  final String id;
  final String loginId;
  final String name;
  final bool admin;
  final String school;
  final String schoolCode;
}

typedef Person = ({String id, String name});

Person _person(Object? json) {
  final person = json! as Json;
  return (id: person['id'] as String, name: person['name'] as String);
}

/// 학교의 반, 교사, 교실. teacherId는 로그인한 사람의 교사 자료이고, 수업을 맡지 않은 관리자면 null이다.
class Directory {
  Directory.fromJson(Json json)
    : teacherId = json['teacherId'] as String?,
      classes = [
        for (final item in json['classes'] as List)
          (
            grade: (item as Json)['grade'] as int,
            number: item['number'] as int,
          ),
      ],
      teachers = (json['teachers'] as List).map(_person).toList(),
      rooms = (json['rooms'] as List).map(_person).toList();

  final String? teacherId;
  final List<({int grade, int number})> classes;
  final List<Person> teachers;
  final List<Person> rooms;
}

/// 정한 날짜의 수업을 다른 교사가 대신한다.
class Substitution {
  Substitution.fromJson(Json json)
    : id = json['id'] as String,
      place = placeOf(
        json['date'] as String,
        json['period'] as int,
        json['length'] as int,
      ),
      classes = (json['classes'] as List).join(', '),
      lesson = json['lesson'] as String,
      teacher = _person(json['teacher']),
      substitute = _person(json['substitute']),
      reason = json['reason'] as String?;

  final String id;
  final String place;
  final String classes;
  final String lesson;
  final Person teacher;
  final Person substitute;
  final String? reason;
}

/// 빈 시간에 한 번 더 하는 수업.
class Makeup {
  Makeup.fromJson(Json json)
    : id = json['id'] as String,
      place = placeOf(
        json['date'] as String,
        json['period'] as int,
        json['length'] as int,
      ),
      schoolClass = json['schoolClass'] as String,
      lesson = json['lesson'] as String,
      room = json['room'] as String?,
      reason = json['reason'] as String?;

  final String id;
  final String place;
  final String schoolClass;
  final String lesson;
  final String? room;
  final String? reason;
}

/// "3월 8일 월 1교시", 이어서 하면 "3월 8일 월 1~2교시".
String placeOf(String date, int period, int length) {
  final at = DateTime.parse(date);
  final weekday = at.weekday <= days.length ? ' ${days[at.weekday - 1]}' : '';
  final last = length > 1 ? '~${period + length - 1}' : '';
  return '${at.month}월 ${at.day}일$weekday $period$last교시';
}

/// 교체하기 전의 수업 하나.
class Side {
  Side.fromJson(Json json)
    : teacher = _person(json['teacher']),
      blockId = json['blockId'] as String,
      date = json['date'] as String,
      period = json['period'] as int,
      length = json['length'] as int,
      classes = (json['classes'] as List).join(', '),
      lesson = json['lesson'] as String;

  final Person teacher;
  final String blockId;
  final String date;
  final int period;
  final int length;
  final String classes;
  final String lesson;

  String get place => placeOf(date, period, length);
}

enum SwapStatus {
  peerPending('PEER_PENDING', '상대 확인 대기', BadgeTone.warning),
  adminPending('ADMIN_PENDING', '관리자 승인 대기', BadgeTone.informative),
  applied('APPLIED', '반영됨', BadgeTone.positive),
  rejected('REJECTED', '거절됨', BadgeTone.critical),
  returned('RETURNED', '반려됨', BadgeTone.critical),
  cancelled('CANCELLED', '취소됨', BadgeTone.neutral),
  expired('EXPIRED', '기한 지남', BadgeTone.neutral);

  const SwapStatus(this.code, this.label, this.tone);

  final String code;
  final String label;
  final BadgeTone tone;

  bool get pending => this == peerPending || this == adminPending;
}

/// 두 교사가 수업 자리를 바꾸는 요청. expiresAt은 먼저 하는 수업의 시작 시각이다.
class Swap {
  Swap.fromJson(Json json)
    : id = json['id'] as String,
      status = SwapStatus.values.firstWhere(
        (status) => status.code == json['status'],
      ),
      requester = Side.fromJson(json['requester'] as Json),
      peer = Side.fromJson(json['peer'] as Json),
      reason = json['reason'] as String,
      note = json['note'] as String?,
      expiresAt = DateTime.parse(json['expiresAt'] as String);

  final String id;
  final SwapStatus status;
  final Side requester;
  final Side peer;
  final String reason;

  /// 거절, 반려, 취소한 이유.
  final String? note;
  final DateTime expiresAt;
}

/// 칸에 적을 만큼 짧은, 바꿀 수 없는 이유.
const _problems = {
  'ALREADY_CHANGED': '이미 바뀐 수업',
  'PARTLY_CLOSED': '일부만 하는 수업',
  'REQUEST_IN_PROGRESS': '교체 요청 중',
  'PEER_WITHOUT_ACCOUNT': '계정 없는 교사',
  'REQUESTER_BUSY': '내 수업과 겹쳐요',
  'PEER_BUSY': '상대 수업과 겹쳐요',
  'REQUESTER_UNAVAILABLE': '내가 안 되는 시간',
  'PEER_UNAVAILABLE': '상대가 안 되는 시간',
  'ROOM_BUSY': '교실이 겹쳐요',
};

/// 바꿀 상대 수업. problem이 있으면 바꿀 수 없다.
class SwapOption {
  SwapOption.fromJson(Json json)
    : blockId = json['blockId'] as String,
      date = json['date'] as String,
      place = placeOf(
        json['date'] as String,
        json['period'] as int,
        json['length'] as int,
      ),
      lesson = json['lesson'] as String,
      teacher = _person(json['teacher']),
      problem = json['problem'] == null
          ? null
          : _problems[json['problem']] ?? '바꿀 수 없어요';

  final String blockId;
  final String date;
  final String place;
  final String lesson;
  final Person teacher;
  final String? problem;
}

/// 오늘부터 이만큼 안의 수업만 교체할 수 있다.
const swapWeeks = 4;

/// 그 날 그 교시가 이미 시작했는지.
bool isPast(Day day, int period, DateTime now) {
  final startsAt = period <= day.periods.length
      ? shortTime(day.periods[period - 1].startsAt)
      : '00:00';
  return !DateTime.parse('${day.date} $startsAt').isAfter(now);
}

/// 이동수업, 여러 교사가 함께하는 수업, 이미 바뀐 수업, 지났거나 4주가 넘는 수업은 교체할 수 없다.
bool isSwappable(Day day, Lesson lesson, DateTime now) =>
    lesson.name == null &&
    lesson.classes.length == 1 &&
    lesson.sections.length == 1 &&
    lesson.sections.single.teachers.length == 1 &&
    changeOf(day, lesson, Whose.teacher) == null &&
    !isPast(day, lesson.period, now) &&
    day.date.compareTo(moveWeek(dateOf(now), swapWeeks)) <= 0;

/// 서버가 후보로 주지 않은 수업인 이유.
String whyNot(Day day, Lesson lesson, Lesson mine, DateTime now) {
  if (isPast(day, lesson.period, now)) return '지난 수업';
  if (lesson.makeup) return '보강';
  if (lesson.classes.length > 1 || lesson.sections.length > 1) return '이동수업';
  final teachers = lesson.sections
      .expand((section) => section.originalTeachers ?? section.teachers)
      .toList();
  if (teachers.length > 1) return '교사가 여러 명';
  final own = mine.sections.expand((section) => section.teachers);
  if (teachers.join(',') == own.join(',')) return '내 수업';
  if (lesson.length != mine.length) return '수업 길이가 달라요';
  return '4주가 넘어요';
}

/// 이 주에 바꿀 수 있는 수업이 있는지, 없으면 다른 주에는 있는지 알려준다.
String countLabel(List<SwapOption> options, String monday) {
  final free = options.where((option) => option.problem == null);
  if (free.isEmpty) return '바꿀 수 있는 수업이 없어요.';
  final end = moveWeek(monday, 1);
  final here = free
      .where(
        (option) =>
            option.date.compareTo(monday) >= 0 &&
            option.date.compareTo(end) < 0,
      )
      .length;
  return here > 0
      ? '바꿀 수 있는 수업이 $here개 있어요.'
      : '이 주에는 바꿀 수 있는 수업이 없어요. 다른 주를 확인해 주세요.';
}

bool isWholeGrade(List<Target> targets, int grade) =>
    targets.any((target) => target.grade == grade && target.number == null);

/// 학년 전체를 골랐다가 한 반을 빼면 나머지 반을 고른 것으로 바꾼다.
List<Target> toggleClass(
  List<Target> targets,
  List<Target> members,
  Target picked,
) {
  final others = targets.where((target) => target.grade != picked.grade);
  final current = isWholeGrade(targets, picked.grade)
      ? members
      : targets.where((target) => target.grade == picked.grade).toList();
  return [
    ...others,
    ...current.where((target) => target != picked),
    if (!current.contains(picked)) picked,
  ];
}

List<Target> toggleGrade(List<Target> targets, int grade) => [
  ...targets.where((target) => target.grade != grade),
  if (!isWholeGrade(targets, grade)) (grade: grade, number: null),
];
