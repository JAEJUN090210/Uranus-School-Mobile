import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../data/models.dart';
import '../data/teacher.dart';
import 'home_screen.dart';
import 'lesson_actions.dart';
import 'makeup_request_screen.dart';
import 'week_view.dart';

/// 로그인한 교사 본인의 시간표. 수업을 누르면 교체를 요청하거나 대강을 부탁하고, 빈칸을 누르면 보강을 신청한다.
class MyTimetable extends StatelessWidget {
  const MyTimetable({super.key, required this.frame, this.start});

  final Frame frame;

  /// 처음에 보여줄 날.
  final String? start;

  /// 불러오지 못했으면 이미 요청한 수업인지 알 수 없으므로 누를 수 없게 한다.
  bool _ready(Session session) =>
      session.myItems != null &&
      session.swaps.error == null &&
      session.requests.error == null &&
      session.directory.data?.teacherId != null;

  bool _asked(Session session, ChangeKind kind, String date, int period) =>
      session.requests.data!.any(
        (item) =>
            item.kind == kind &&
            item.status.pending &&
            item.requester.id == session.directory.data?.teacherId &&
            item.covers(date, period),
      );

  LessonMark? _mark(
    BuildContext context,
    Session session,
    Day day,
    Lesson lesson,
  ) {
    if (!_ready(session) ||
        !isOwn(lesson, session.directory.data?.teacherName) ||
        isPast(day, lesson.period, clock.now())) {
      return null;
    }
    final swapping = session.swaps.data!.any(
      (swap) =>
          swap.status.pending &&
          [
            swap.requester,
            swap.peer,
          ].any((side) => side.blockId == lesson.id && side.date == day.date),
    );
    if (swapping) return const LessonMark(note: '교체 요청 중');
    if (_asked(session, ChangeKind.substitution, day.date, lesson.period)) {
      return const LessonMark(note: '대강 신청 중');
    }
    return LessonMark(
      action: '바꾸기',
      onPick: () => showSheet<void>(
        context,
        (_) => LessonActions(screen: context, day: day, lesson: lesson),
      ).ignore(),
    );
  }

  LessonMark? _emptyMark(
    BuildContext context,
    Session session,
    Day day,
    int period,
    String startsAt,
  ) {
    if (!_ready(session) || hasStarted(day.date, startsAt, clock.now())) {
      return null;
    }
    if (_asked(session, ChangeKind.makeup, day.date, period)) {
      return const LessonMark(note: '보강 신청 중');
    }
    return LessonMark(
      action: '보강 신청하기',
      onPick: () => openScreen<void>(
        context,
        MakeupRequestScreen(date: day.date, period: period),
      ).ignore(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = TeacherScope.session(context);
    return WeekView(
      frame: frame,
      heading: '내 시간표',
      name: '${session.me.name} 선생님',
      whose: Whose.teacher,
      target: const {},
      start: start,
      hint: '수업이나 빈칸을 누르면 교체, 대강, 보강을 신청할 수 있어요.',
      markOf: (day, lesson) => _mark(context, session, day, lesson),
      emptyMarkOf: (day, period, startsAt) =>
          _emptyMark(context, session, day, period, startsAt),
      below: (monday) => _Changes(key: ValueKey(monday), monday: monday),
    );
  }
}

/// 그 주에 내가 빠지거나 대신하는 수업과 내가 하는 보강, 그 사유. 없으면 아무것도 보여주지 않는다.
class _Changes extends StatefulWidget {
  const _Changes({super.key, required this.monday});

  final String monday;

  @override
  State<_Changes> createState() => _ChangesState();
}

typedef _Item = ({String place, String lesson, String who, String? reason});

class _ChangesState extends State<_Changes> {
  late final Session _session = TeacherScope.session(context);
  late final _substitutions = _session.openSubstitutions(widget.monday);
  late final _makeups = _session.openMakeups(widget.monday);

  @override
  void dispose() {
    _session
      ..close(_substitutions)
      ..close(_makeups);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_substitutions, _makeups]),
    builder: (context, _) {
      final panels = [
        _panel('대강', [
          for (final item in _substitutions.data ?? const <Substitution>[])
            (
              place: item.place,
              lesson: '${item.classes} ${item.lesson}',
              who: '${item.teacher.name} → ${item.substitute.name}',
              reason: item.reason,
            ),
        ]),
        _panel('보강', [
          for (final item in _makeups.data ?? const <Makeup>[])
            (
              place: item.place,
              lesson: '${item.schoolClass} ${item.lesson}',
              who: item.room ?? '교실 정하지 않음',
              reason: item.reason,
            ),
        ]),
      ].nonNulls.toList();
      if (panels.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: panels,
      );
    },
  );

  Widget? _panel(String title, List<_Item> items) => items.isEmpty
      ? null
      : Panel(
          children: [
            Semantics(header: true, child: Text(title, style: Fonts.t6Bold)),
            for (final item in items)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Words(item.place, style: Fonts.t4Bold),
                  Words(item.lesson, style: Fonts.t4),
                  Words(item.who, style: Fonts.t4),
                  Words(item.reason ?? '사유 없음', style: Fonts.t4.muted),
                ],
              ),
          ],
        );
}
