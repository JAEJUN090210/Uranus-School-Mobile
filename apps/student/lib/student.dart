import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared/shared.dart';

import 'choices.dart';

typedef SchoolClass = ({int grade, int number});

String classLabel(SchoolClass value) => '${value.grade}학년 ${value.number}반';

class School {
  const School(this.name, this.classes);

  School.fromJson(Json json)
    : name = json['name'] as String,
      classes = [
        for (final item in json['classes'] as List)
          (
            grade: (item as Json)['grade'] as int,
            number: item['number'] as int,
          ),
      ];

  final String name;
  final List<SchoolClass> classes;
}

/// 학생이 고른 것. 이름이나 학번은 받지 않는다.
class Profile {
  const Profile({
    required this.code,
    required this.school,
    required this.schoolClass,
    this.choices = const {},
  });

  Profile.fromJson(Json json)
    : code = json['code'] as String,
      school = json['school'] as String,
      schoolClass = (
        grade: json['grade'] as int,
        number: json['number'] as int,
      ),
      choices = {
        for (final MapEntry(:key, :value) in (json['choices'] as Json).entries)
          key: (
            key: (value as Json)['key'] as String,
            label: value['label'] as String,
          ),
      };

  final String code;
  final String school;
  final SchoolClass schoolClass;
  final Choices choices;

  Profile copyWith({String? code, Choices? choices}) => Profile(
    code: code ?? this.code,
    school: school,
    schoolClass: schoolClass,
    choices: choices ?? this.choices,
  );

  Json toJson() => {
    'code': code,
    'school': school,
    'grade': schoolClass.grade,
    'number': schoolClass.number,
    'choices': {
      for (final MapEntry(:key, :value) in choices.entries)
        key: {'key': value.key, 'label': value.label},
    },
  };
}

const _profile = 'student-profile';

/// 학생용 앱의 상태. 고른 것과 마지막으로 받은 내용은 이 휴대폰에만 저장한다.
class Student extends ChangeNotifier {
  Student(this._store, this._api, this.push)
    : _weeks = SavedAnswers(_store, 'student-week:'),
      _notices = SavedAnswers(_store, 'student-notice:'),
      reads = ReadNotices(_store, 'student-notices-read'),
      _current = readJson(
        _store,
        _profile,
        (json) => Profile.fromJson(json as Json),
      ) {
    _openNotices();
    _connectPush();
  }

  final Store _store;
  final StudentApi _api;
  final SavedAnswers _weeks;
  final SavedAnswers _notices;
  final ReadNotices reads;
  final Push push;
  Profile? _current;

  Profile? get profile => _current;

  /// 우리 반이 볼 수 있는 이번 학기의 공지. 아직 반을 고르지 않았으면 null이다.
  LiveQuery<List<Notice>>? notices;

  void _openNotices() {
    notices?.dispose();
    notices = null;
    final profile = _current;
    if (profile == null) return;
    final (:grade, :number) = profile.schoolClass;
    notices = LiveQuery(
      name: '$grade-$number',
      saved: _notices,
      fetch: () => _api.get(profile.code, '/notices', {
        'grade': '$grade',
        'number': '$number',
      }),
      read: (json) => [
        for (final item in json! as List) Notice.fromJson(item as Json),
      ],
      isFinal: isCodeRejected,
    );
  }

  /// 알림을 받으면 기기의 주소와 우리 반만 서버에 저장한다.
  void _connectPush() {
    final profile = _current;
    if (profile == null) return;
    push.connect(
      (address, wanted) => _api.saveDevice(profile.code, {
        'address': address,
        'grade': profile.schoolClass.grade,
        'number': profile.schoolClass.number,
        'timetable': wanted.timetable,
        'notice': wanted.notice,
      }),
    );
  }

  Future<School> findSchool(String code) async =>
      School.fromJson(await _api.get(code, '/school') as Json);

  Future<Object?> _fetchWeek(String code, SchoolClass value, String monday) =>
      _api.get(code, '/timetable', {
        'grade': '${value.grade}',
        'number': '${value.number}',
        'date': monday,
      });

  /// 반을 고를 때 이동수업이 있는지 확인한다.
  Future<Week> peekWeek(String code, SchoolClass value, String monday) async =>
      Week.fromJson(await _fetchWeek(code, value, monday) as Json);

  /// 학교 코드가 바뀌었으면 새 코드를 넣을 때까지 다시 묻지 않는다.
  LiveQuery<Week> openWeek(
    Profile profile,
    String monday, {
    required VoidCallback onChanged,
  }) => LiveQuery(
    name: '${profile.schoolClass.grade}-${profile.schoolClass.number}:$monday',
    saved: _weeks,
    fetch: () => _fetchWeek(profile.code, profile.schoolClass, monday),
    read: (json) => Week.fromJson(json! as Json),
    isFinal: isCodeRejected,
    onChanged: onChanged,
  );

  void _save(Profile next) {
    final before = _current;
    _current = next;
    _store.set(_profile, jsonEncode(next.toJson()));
    if (before?.code != next.code ||
        before?.schoolClass != next.schoolClass ||
        before?.school != next.school) {
      _openNotices();
      _connectPush();
    }
    notifyListeners();
  }

  /// 학교가 코드만 바꿨으면 반과 과목은 그대로 쓴다. 다른 학교면 false이다.
  bool renewCode(String code, School school) {
    final profile = _current;
    if (profile == null ||
        profile.school != school.name ||
        !school.classes.contains(profile.schoolClass)) {
      return false;
    }
    _save(profile.copyWith(code: code));
    return true;
  }

  void pickClass(Profile next) {
    _weeks.clear();
    _notices.clear();
    _save(next);
  }

  void choose(Choices choices) {
    final profile = _current;
    if (profile == null) return;
    _save(profile.copyWith(choices: {...profile.choices, ...choices}));
  }

  /// 저장한 것을 모두 지운다.
  void forget() {
    _store.remove(_profile);
    _weeks.clear();
    _notices.clear();
    reads.clear();
    _current = null;
    _openNotices();
    push
      ..forget()
      ..disconnect(_api.deleteDevice).ignore();
    notifyListeners();
  }

  @override
  void dispose() {
    notices?.dispose();
    reads.dispose();
    push.dispose();
    super.dispose();
  }
}
