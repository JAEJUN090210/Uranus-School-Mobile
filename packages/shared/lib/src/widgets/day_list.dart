import 'package:material_ui/material_ui.dart';

import '../data/week.dart';
import '../design/marks.dart';
import '../design/pills.dart';
import '../design/screen.dart';
import '../design/tokens.dart';
import '../design/words.dart';

/// 수업에 더할 표시와 눌렀을 때 할 일.
class LessonMark {
  const LessonMark({
    this.selectable,
    this.note,
    this.picked = false,
    this.onPick,
    this.action = '',
  });

  /// 고르는 화면에서 true는 고를 수 있는 수업, false는 고를 수 없어 흐린 수업이다.
  final bool? selectable;
  final String? note;
  final bool picked;
  final VoidCallback? onPick;

  /// 누르면 하는 일. 예: "교체 요청하기"
  final String action;
}

/// 하루의 수업을 위에서 아래로 보여준다. 요일을 눌러 옮긴다.
class DayList extends StatefulWidget {
  const DayList({
    super.key,
    required this.week,
    required this.view,
    required this.now,
    this.start,
    this.markOf,
    this.emptyMarkOf,
  });

  final Week week;
  final Whose view;
  final DateTime now;

  /// 처음에 보여줄 날. 없으면 이번 주는 오늘, 다른 주는 월요일이다.
  final String? start;
  final LessonMark? Function(Day day, Lesson lesson)? markOf;

  /// 수업이 없는 교시에 더할 표시. 이것이 있으면 그 날 수업이 모두 끝난 뒤의 교시도 보여준다.
  final LessonMark? Function(Day day, int period, String startsAt)? emptyMarkOf;

  @override
  State<DayList> createState() => _DayListState();
}

class _DayListState extends State<DayList> {
  late String? _picked = widget.start;

  @override
  Widget build(BuildContext context) {
    final DayList(:week, :view, :now) = widget;
    if (week.days.isEmpty) return const SizedBox.shrink();
    final today = dateOf(now);
    // 이번 주면 오늘부터, 다른 주면 월요일부터 보여준다.
    Day? on(String? date) =>
        week.days.where((day) => day.date == date).firstOrNull;
    final day = on(_picked) ?? on(today) ?? week.days.first;
    final reason = emptyReason(day);
    final empty = reason == null ? closedDay(day, view) : '$reason.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 8,
            children: [
              for (final (index, item) in week.days.indexed)
                Pill.tab(
                  label: '${days[index]} ${int.parse(item.date.substring(8))}',
                  semanticLabel:
                      '${days[index]}요일${item.date == today ? ', 오늘' : ''}',
                  selected: identical(item, day),
                  onTap: () => setState(() => _picked = item.date),
                ),
            ],
          ),
        ),
        if (empty != null)
          EmptyText(empty)
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: _rows(day, view),
          ),
      ],
    );
  }

  List<Widget> _rows(Day day, Whose view) {
    final vacant = vacancies(day, view);
    final periods = widget.emptyMarkOf == null
        ? day.periods
        : longestPeriods(widget.week);
    final rows = <Widget>[];
    for (var period = 1; period <= periods.length; period++) {
      final lesson = day.lessons
          .where((item) => item.covers(period))
          .firstOrNull;
      // 이어서 하는 수업은 첫 교시에 한 번만 적는다.
      if (lesson != null && lesson.period != period) continue;
      final last = (period + (lesson?.length ?? 1) - 1).clamp(
        period,
        periods.length,
      );
      final gone = vacant
          .where((item) => item.period == period)
          .map((item) => item.note)
          .firstOrNull;
      rows.add(
        _Row(
          period: last > period ? '$period~$last교시' : '$period교시',
          time:
              '${shortTime(periods[period - 1].startsAt)} ~ ${shortTime(periods[last - 1].endsAt)}',
          text: lesson == null ? null : textOf(lesson, view),
          change: lesson == null ? null : changeOf(day, lesson, view),
          gone: gone,
          mark: lesson != null
              ? widget.markOf?.call(day, lesson)
              : gone == null
              ? widget.emptyMarkOf?.call(
                  day,
                  period,
                  periods[period - 1].startsAt,
                )
              : null,
        ),
      );
    }
    return rows;
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.period,
    required this.time,
    required this.text,
    required this.change,
    required this.gone,
    required this.mark,
  });

  final String period;
  final String time;
  final LessonText? text;
  final Change? change;

  /// 하지 않게 된 수업의 안내.
  final String? gone;
  final LessonMark? mark;

  @override
  Widget build(BuildContext context) {
    // 글자를 크게 쓰면 나란히 놓을 자리가 없으므로 위아래로 놓는다.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final mark = this.mark;
    final picked = mark?.picked ?? false;
    final selectable = mark?.selectable;
    // 고르는 화면에서는 고를 수 있는지가 먼저이므로 바뀐 수업에 표시만 붙인다.
    final strong = selectable ?? change != null;
    final color = picked
        ? Palette.inverted
        : strong
        ? Palette.brandWeak
        : selectable == false
        ? Palette.layer
        : Palette.neutralWeak;
    final border = picked
        ? null
        : strong
        ? Border.all(color: Palette.strokeBrand, width: 2)
        : selectable == false
        ? Border.all(color: Palette.strokeWeak)
        : null;
    final radius = BorderRadius.circular(10);
    return MergeSemantics(
      child: Semantics(
        button: mark?.onPick != null ? true : null,
        selected: mark?.onPick != null ? picked : null,
        onTapHint: mark?.onPick != null ? mark?.action : null,
        child: Material(
          color: color,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: mark?.onPick,
            child: Container(
              constraints: const BoxConstraints(minHeight: 76),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              foregroundDecoration: BoxDecoration(
                borderRadius: radius,
                border: border,
              ),
              child: large
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [_times(), _lesson()],
                    )
                  : Row(
                      spacing: 16,
                      children: [
                        SizedBox(width: 96, child: _times()),
                        Expanded(child: _lesson()),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  /// 고른 수업은 어두운 바탕에, 고를 수 없는 수업은 흐리게 적는다.
  TextStyle _tint(TextStyle style, {bool muted = false}) => style.tint(
    mark?.picked ?? false
        ? Palette.white
        : muted || mark?.selectable == false
        ? Palette.fgMuted
        : Palette.fgNeutral,
  );

  Widget _times() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(period, style: _tint(Fonts.t4Bold)),
      Text(time, style: _tint(Fonts.t3, muted: true)),
    ],
  );

  Widget _lesson() {
    final text = this.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: text == null
          ? [
              Text('수업 없음', style: _tint(Fonts.t5, muted: true)),
              if (gone case final gone?)
                Words(gone, style: _tint(Fonts.t3, muted: true)),
              if (mark?.note case final note?)
                Words(note, style: _tint(Fonts.t3Bold)),
            ]
          : [
              Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Words(text.title, style: _tint(Fonts.t5Bold)),
                  if (change case final change?)
                    Mark(change.label, tone: BadgeTone.changed),
                ],
              ),
              if (text.lines.isNotEmpty)
                Words(text.lines.join(' · '), style: _tint(Fonts.t4)),
              if (change?.note case final note? when note.isNotEmpty)
                Words(
                  note,
                  style: mark?.selectable == null
                      ? Fonts.t3Bold.tint(Palette.fgBrandContrast)
                      : _tint(Fonts.t3, muted: true),
                ),
              if (mark?.note case final note?)
                Words(note, style: _tint(Fonts.t3Bold)),
            ],
    );
  }
}
