import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../app.dart';
import '../data/teacher.dart';
import 'home_screen.dart';

/// 한 주의 시간표. 주를 옮기고, 연결이 끊기면 마지막으로 받은 것을 보여준다.
class WeekView extends StatefulWidget {
  const WeekView({
    super.key,
    required this.frame,
    required this.heading,
    required this.name,
    required this.whose,
    required this.target,
    this.start,
    this.guide,
    this.hint,
    this.tools = const [],
    this.empty,
    this.markOf,
    this.emptyMarkOf,
    this.below,
  });

  final Frame frame;
  final String heading;

  /// 누구의 시간표인지. 아직 고르지 않았으면 비어 있다.
  final String name;
  final Whose whose;

  /// 서버에 보낼 대상. 아직 고르지 않았으면 null이고, 비어 있으면 본인이다.
  final Map<String, String>? target;

  /// 처음에 보여줄 날. 없으면 이번 주를 보여준다.
  final String? start;
  final String? guide;

  /// 주 이름 아래에 적을 안내.
  final String? hint;

  /// 다른 시간표를 고르는 부품.
  final List<Widget> tools;

  /// 고를 수 있는 시간표가 없을 때의 안내.
  final Widget? empty;
  final LessonMark? Function(Day day, Lesson lesson)? markOf;
  final LessonMark? Function(Day day, int period, String startsAt)? emptyMarkOf;

  /// 표 아래에 그 주에 맞춰 보여줄 내용.
  final Widget Function(String monday)? below;

  @override
  State<WeekView> createState() => _WeekViewState();
}

class _WeekViewState extends State<WeekView> {
  late final Session _session = TeacherScope.session(context);

  /// 고르지 않았으면 날짜가 바뀔 때 저절로 다음 주로 넘어간다.
  late String? _picked = switch (widget.start) {
    final start? => _weekOf(currentMonday(DateTime.parse(start))),
    null => null,
  };
  LiveQuery<Week>? _week;
  String? _opened;

  LiveQuery<Week>? _open(String monday) {
    final target = widget.target;
    if (target == null) return null;
    final key = '$target|$monday';
    if (_opened != key) {
      _session.close(_week);
      _opened = key;
      _week = _session.openWeek(
        target,
        monday,
        onChanged: () {
          if (mounted) showToast(context, '시간표가 바뀌었어요');
        },
      );
    }
    return _week;
  }

  @override
  void dispose() {
    _session.close(_week);
    super.dispose();
  }

  String? _weekOf(String? monday) =>
      monday == currentMonday(clock.now()) ? null : monday;

  void _go(String? monday) => setState(() => _picked = _weekOf(monday));

  @override
  Widget build(BuildContext context) => NowBuilder(
    builder: (context, now) {
      final thisWeek = currentMonday(now);
      final monday = _picked ?? thisWeek;
      final query = _open(monday);
      return ListenableBuilder(
        listenable: Listenable.merge([query]),
        builder: (context, _) => _screen(query, monday, thisWeek, now),
      );
    },
  );

  Widget _screen(
    LiveQuery<Week>? query,
    String monday,
    String thisWeek,
    DateTime now,
  ) {
    final week = query?.data;
    final error = query?.error;
    final reason = week == null ? null : emptyWeekReason(week);
    return Screen(
      bar: widget.frame.bar,
      nav: widget.frame.nav,
      title: widget.heading,
      guide: widget.guide,
      actions: [
        AppButton('이전 주', onPressed: () => _go(moveWeek(monday, -1))),
        AppButton(
          '이번 주',
          onPressed: monday == thisWeek ? null : () => _go(null),
        ),
        AppButton('다음 주', onPressed: () => _go(moveWeek(monday, 1))),
      ],
      children: [
        if (error is Disconnection)
          Disconnected(
            what: '시간표를',
            at: week == null ? null : query?.receivedAt,
            now: now,
            retry: query!.refresh,
          ),
        Panel(
          children: [
            ...widget.tools,
            if (widget.empty case final empty?)
              empty
            else ...[
              WeekTitle(
                monday: monday,
                name: widget.name,
                hint: week != null && reason == null && error == null
                    ? widget.hint
                    : null,
              ),
              if (error != null && error is! Disconnection)
                Callout(
                  error is Rejection &&
                          error.code == 'NOT_FOUND' &&
                          (widget.target?.isEmpty ?? false)
                      ? '이 계정에 연결된 교사 자료가 없어요. 학교 관리자에게 알려 주세요.'
                      : messageOf(error, const {
                          'NOT_FOUND': '그사이 삭제된 자료예요. 다시 골라 주세요.',
                        }),
                  tone: CalloutTone.critical,
                ),
              if (week == null)
                error == null
                    ? const Loading()
                    : const EmptyText('이 주의 시간표는 받아 둔 적이 없어서 보여 드릴 수 없어요.')
              else if (reason != null)
                EmptyText('$reason.')
              else
                DayList(
                  key: ValueKey('${widget.target}|$monday'),
                  week: week,
                  view: widget.whose,
                  now: now,
                  start: widget.start,
                  // 연결이 끊겼으면 지난 내용으로 요청하지 못하게 한다.
                  markOf: error == null ? widget.markOf : null,
                  emptyMarkOf: error == null ? widget.emptyMarkOf : null,
                ),
            ],
          ],
        ),
        ?widget.below?.call(monday),
      ],
    );
  }
}

/// 주와 누구의 시간표인지.
class WeekTitle extends StatelessWidget {
  const WeekTitle({
    super.key,
    required this.monday,
    required this.name,
    this.hint,
  });

  final String monday;
  final String name;
  final String? hint;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(
            header: true,
            child: Text(weekLabel(monday), style: Fonts.t6Bold),
          ),
          Text(name, style: Fonts.t4.muted),
        ],
      ),
      if (hint case final hint?) Words(hint, style: Fonts.t4.muted),
    ],
  );
}

class Loading extends StatelessWidget {
  const Loading({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 40),
    child: Center(child: CircularProgressIndicator(semanticsLabel: '불러오는 중')),
  );
}
