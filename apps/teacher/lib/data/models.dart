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

/// 학교의 반, 교사, 교실, 과목. teacherId는 로그인한 사람의 교사 자료이고, 수업을 맡지 않은 관리자면 null이다.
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
      rooms = (json['rooms'] as List).map(_person).toList(),
      // 예전에 저장한 답에는 과목이 없다.
      subjects = (json['subjects'] as List? ?? const []).map(_person).toList();

  final String? teacherId;
  final List<({int grade, int number})> classes;
  final List<Person> teachers;
  final List<Person> rooms;
  final List<Person> subjects;

  /// 로그인한 교사의 이름. 수업을 맡지 않은 관리자면 null이다.
  String? get teacherName =>
      teachers.where((teacher) => teacher.id == teacherId).firstOrNull?.name;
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

/// "3월 8일 월".
String dateLabel(String date) {
  final at = DateTime.parse(date);
  final weekday = at.weekday <= days.length ? ' ${days[at.weekday - 1]}' : '';
  return '${at.month}월 ${at.day}일$weekday';
}

/// "3월 8일 월 1교시", 이어서 하면 "3월 8일 월 1~2교시".
String placeOf(String date, int period, int length) {
  final last = length > 1 ? '~${period + length - 1}' : '';
  return '${dateLabel(date)} $period$last교시';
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

enum RequestStatus {
  peerPending('PEER_PENDING', '상대 확인 대기', BadgeTone.warning),
  adminPending('ADMIN_PENDING', '관리자 승인 대기', BadgeTone.informative),
  applied('APPLIED', '반영됨', BadgeTone.positive),
  rejected('REJECTED', '거절됨', BadgeTone.critical),
  returned('RETURNED', '반려됨', BadgeTone.critical),
  cancelled('CANCELLED', '취소됨', BadgeTone.neutral),
  expired('EXPIRED', '기한 지남', BadgeTone.neutral);

  const RequestStatus(this.code, this.label, this.tone);

  factory RequestStatus.of(Object? code) =>
      values.firstWhere((status) => status.code == code);

  final String code;
  final String label;
  final BadgeTone tone;

  bool get pending => this == peerPending || this == adminPending;
}

/// 두 교사가 수업 자리를 바꾸는 요청. expiresAt은 먼저 하는 수업의 시작 시각이다.
class Swap {
  Swap.fromJson(Json json)
    : id = json['id'] as String,
      status = RequestStatus.of(json['status']),
      requester = Side.fromJson(json['requester'] as Json),
      peer = Side.fromJson(json['peer'] as Json),
      reason = json['reason'] as String,
      note = json['note'] as String?,
      createdAt = DateTime.parse(json['createdAt'] as String),
      expiresAt = DateTime.parse(json['expiresAt'] as String);

  final String id;
  final RequestStatus status;
  final Side requester;
  final Side peer;
  final String reason;

  /// 거절, 반려, 취소한 이유.
  final String? note;
  final DateTime createdAt;
  final DateTime expiresAt;
}

enum ChangeKind {
  swap('교체', 'swaps'),
  substitution('대강', 'requests'),
  makeup('보강', 'requests');

  const ChangeKind(this.label, this.path);

  final String label;

  /// 답을 보낼 경로.
  final String path;
}

/// 교사가 낸 대강이나 보강의 신청. 대강이면 requester가 빠지고, 보강이면 requester가 수업한다.
class ChangeRequest {
  ChangeRequest.fromJson(Json json)
    : id = json['id'] as String,
      kind = json['kind'] == 'MAKEUP'
          ? ChangeKind.makeup
          : ChangeKind.substitution,
      status = RequestStatus.of(json['status']),
      requester = _person(json['requester']),
      substitute = json['substitute'] == null
          ? null
          : _person(json['substitute']),
      date = json['date'] as String,
      period = json['period'] as int,
      length = json['length'] as int,
      classes = (json['classes'] as List).join(', '),
      lesson = json['lesson'] as String,
      room = json['room'] as String?,
      reason = json['reason'] as String,
      note = json['note'] as String?,
      createdAt = DateTime.parse(json['createdAt'] as String),
      expiresAt = DateTime.parse(json['expiresAt'] as String);

  final String id;
  final ChangeKind kind;
  final RequestStatus status;
  final Person requester;

  /// 대신할 교사. 보강이면 없다.
  final Person? substitute;
  final String date;
  final int period;
  final int length;
  final String classes;
  final String lesson;
  final String? room;
  final String reason;
  final String? note;
  final DateTime createdAt;
  final DateTime expiresAt;

  bool covers(String date, int period) =>
      this.date == date &&
      this.period <= period &&
      period < this.period + length;
}

/// 한 목록에서 함께 보여주는 교체와 신청.
class ChangeItem {
  ChangeItem.ofSwap(Swap swap)
    : id = swap.id,
      kind = ChangeKind.swap,
      status = swap.status,
      requester = swap.requester.teacher,
      peer = swap.peer.teacher,
      sides = [
        for (final side in [swap.requester, swap.peer])
          (
            title: '${side.teacher.name} ${side.lesson}',
            place: '${side.classes} · ${side.place}',
          ),
      ],
      details = {
        '요청한 교사': _move(swap.requester, swap.peer),
        '상대 교사': _move(swap.peer, swap.requester),
      },
      reason = swap.reason,
      note = swap.note,
      createdAt = swap.createdAt,
      expiresAt = swap.expiresAt;

  ChangeItem.ofRequest(ChangeRequest request)
    : id = request.id,
      kind = request.kind,
      status = request.status,
      requester = request.requester,
      peer = request.substitute,
      sides = [
        (
          title: '${request.requester.name} ${request.lesson}',
          place:
              '${request.classes} · ${placeOf(request.date, request.period, request.length)}',
        ),
        if (request.substitute case final substitute?)
          (title: substitute.name, place: null),
      ],
      details = {
        '수업':
            '${request.classes} ${request.lesson}\n${placeOf(request.date, request.period, request.length)}',
        if (request.substitute case final substitute?) ...{
          '원래 교사': request.requester.name,
          '대신할 교사': substitute.name,
        } else ...{
          '교사': request.requester.name,
          '교실': request.room ?? '정하지 않음',
        },
      },
      reason = request.reason,
      note = request.note,
      createdAt = request.createdAt,
      expiresAt = request.expiresAt;

  static String _move(Side side, Side other) =>
      '${side.teacher.name} · ${side.classes} ${side.lesson}\n${side.place} → ${other.place}';

  final String id;
  final ChangeKind kind;
  final RequestStatus status;
  final Person requester;

  /// 수락하거나 거절하는 교사. 보강이면 없다.
  final Person? peer;

  /// 목록에 적을 요청한 교사와 상대.
  final List<({String title, String? place})> sides;

  /// 이름과 내용.
  final Map<String, String> details;
  final String reason;
  final String? note;
  final DateTime createdAt;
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

bool hasStarted(String date, String startsAt, DateTime now) =>
    !DateTime.parse('$date ${shortTime(startsAt)}').isAfter(now);

/// 그 날 그 교시가 이미 시작했는지.
bool isPast(Day day, int period, DateTime now) => hasStarted(
  day.date,
  period <= day.periods.length ? day.periods[period - 1].startsAt : '00:00',
  now,
);

/// 보강이거나 다른 교사 대신 하는 수업이 아닌, 내가 원래 맡은 수업인지.
bool isOwn(Lesson lesson, String? name) =>
    !lesson.makeup &&
    lesson.sections.every(
      (section) => section.originalTeachers?.contains(name) ?? true,
    );

/// 이동수업, 여러 교사가 함께하는 수업, 이미 바뀌었거나 일부를 삭제한 수업, 지났거나 4주가 넘는 수업은 교체할 수 없다.
bool isSwappable(Day day, Lesson lesson, DateTime now) =>
    lesson.name == null &&
    lesson.classes.length == 1 &&
    lesson.sections.length == 1 &&
    lesson.sections.single.teachers.length == 1 &&
    changeOf(day, lesson, Whose.teacher) == null &&
    !day.removed.any((item) => item.closure != null && item.id == lesson.id) &&
    !isPast(day, lesson.period, now) &&
    day.date.compareTo(moveWeek(dateOf(now), swapWeeks)) <= 0;

/// 서버가 후보로 주지 않은 수업인 이유.
String whyNot(Day day, Lesson lesson, Lesson mine, DateTime now) {
  if (isPast(day, lesson.period, now)) return '지난 수업';
  if (lesson.makeup) return '교체할 수 없어요';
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
