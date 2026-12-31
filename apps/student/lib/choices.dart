import 'package:shared/shared.dart';

/// 이동수업에서 고른 분반. key는 분반을, label은 고른 과목 이름을 나타낸다.
typedef Choice = ({String key, String label});

/// 이동수업마다 고른 분반. 이동수업의 lessonId로 찾는다.
typedef Choices = Map<String, Choice>;

/// 학생이 과목을 골라야 하는 이동수업.
typedef Group = ({
  String lessonId,
  String name,
  List<({String key, Section section})> sections,
});

/// 같은 과목의 분반이 둘일 수 있어 몇 번째인지도 함께 적는다.
/// 새 시간표를 공개해도 과목이 그대로면 같은 값이 된다.
List<({String key, Section section})> _withKeys(List<Section> sections) => [
  for (final (index, section) in sections.indexed)
    (
      key:
          '${section.subjectId}:${sections.take(index).where((other) => other.subjectId == section.subjectId).length}',
      section: section,
    ),
];

bool _needsChoice(Lesson lesson) => lesson.sections.length > 1;

List<Group> groupsOf(Week week) {
  final groups = <String, Group>{};
  for (final lesson in week.days.expand((day) => day.lessons)) {
    if (!_needsChoice(lesson)) continue;
    groups[lesson.lessonId] ??= (
      lessonId: lesson.lessonId,
      name: lesson.name ?? '이동수업',
      sections: _withKeys(lesson.sections),
    );
  }
  return groups.values.toList()..sort((a, b) => a.name.compareTo(b.name));
}

/// missing은 아직 고르지 않은 묶음, lost는 골랐던 과목이 없어진 묶음이다.
({List<Group> missing, List<Group> lost}) checkChoices(
  List<Group> groups,
  Choices choices,
) => (
  missing: [
    for (final group in groups)
      if (!choices.containsKey(group.lessonId)) group,
  ],
  lost: [
    for (final group in groups)
      if (choices[group.lessonId] case final choice?
          when group.sections.every((item) => item.key != choice.key))
        group,
  ],
);

/// 고른 이동수업은 그 과목으로 바꾼다. 고르지 않은 것은 묶음 이름과 과목 목록을 그대로 둔다.
Week applyChoices(Week week, Choices choices) => Week([
  for (final day in week.days)
    day.withLessons([
      for (final lesson in day.lessons) _apply(lesson, choices),
    ]),
]);

Lesson _apply(Lesson lesson, Choices choices) {
  final choice = choices[lesson.lessonId];
  if (choice == null || !_needsChoice(lesson)) return lesson;
  final chosen = _withKeys(lesson.sections)
      .where((item) => item.key == choice.key)
      .firstOrNull;
  return chosen == null ? lesson : lesson.only(chosen.section);
}
