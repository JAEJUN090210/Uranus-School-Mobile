import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../data/models.dart';
import '../data/teacher.dart';
import 'home_screen.dart';
import 'swap_request_screen.dart';
import 'week_view.dart';

/// 로그인한 교사 본인의 시간표. 수업을 누르면 다른 교사와 바꾸자고 요청할 수 있다.
class MyTimetable extends StatelessWidget {
  const MyTimetable({super.key, required this.frame});

  final Frame frame;

  LessonMark? _mark(
    BuildContext context,
    Session session,
    Day day,
    Lesson lesson,
  ) {
    final swaps = session.swaps.data;
    if (swaps == null || session.swaps.error != null) return null;
    if (!isSwappable(day, lesson, clock.now())) return null;
    final waiting = swaps.any(
      (swap) =>
          swap.status.pending &&
          [
            swap.requester,
            swap.peer,
          ].any((side) => side.blockId == lesson.id && side.date == day.date),
    );
    if (waiting) return const LessonMark(note: '교체 요청 중');
    return LessonMark(
      action: '교체 요청하기',
      onPick: () => openScreen<void>(
        context,
        SwapRequestScreen(day: day, lesson: lesson),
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
      hint: '수업을 누르면 다른 선생님과 교체할 수 있어요.',
      markOf: (day, lesson) => _mark(context, session, day, lesson),
      below: (monday) => _Substitutions(key: ValueKey(monday), monday: monday),
    );
  }
}

/// 그 주에 내가 빠지거나 대신하는 수업과 사유. 없으면 아무것도 보여주지 않는다.
class _Substitutions extends StatefulWidget {
  const _Substitutions({super.key, required this.monday});

  final String monday;

  @override
  State<_Substitutions> createState() => _SubstitutionsState();
}

class _SubstitutionsState extends State<_Substitutions> {
  late final Session _session = TeacherScope.session(context);
  late final _query = _session.openSubstitutions(widget.monday);

  @override
  void dispose() {
    _session.close(_query);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _query,
    builder: (context, _) {
      final items = _query.data ?? const [];
      if (items.isEmpty) return const SizedBox.shrink();
      return Panel(
        children: [
          Semantics(header: true, child: Text('보강', style: Fonts.t6Bold)),
          for (final item in items)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Words(item.place, style: Fonts.t4Bold),
                Words('${item.classes} ${item.lesson}', style: Fonts.t4),
                Words(
                  '${item.teacher.name} → ${item.substitute.name}',
                  style: Fonts.t4,
                ),
                Words(item.reason ?? '사유 없음', style: Fonts.t4.muted),
              ],
            ),
        ],
      );
    },
  );
}
