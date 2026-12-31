import 'package:flutter/widgets.dart';

import '../data/week.dart';
import '../design/marks.dart';
import '../design/pills.dart';
import '../design/screen.dart';
import '../design/tokens.dart';
import '../design/words.dart';

/// 하루의 수업을 위에서 아래로 보여준다. 요일을 눌러 옮긴다.
class DayList extends StatefulWidget {
  const DayList({
    super.key,
    required this.week,
    required this.view,
    required this.now,
  });

  final Week week;
  final Whose view;
  final DateTime now;

  @override
  State<DayList> createState() => _DayListState();
}

class _DayListState extends State<DayList> {
  String? _picked;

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
        if (reason != null)
          EmptyText('$reason.')
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: _rows(day, view, periodNow(day, now)),
          ),
      ],
    );
  }

  List<Widget> _rows(Day day, Whose view, int? current) {
    final vacant = vacancies(day, view);
    final rows = <Widget>[];
    for (var period = 1; period <= day.periods.length; period++) {
      final lesson = day.lessons
          .where((item) => item.covers(period))
          .firstOrNull;
      // 이어서 하는 수업은 첫 교시에 한 번만 적는다.
      if (lesson != null && lesson.period != period) continue;
      final last = (period + (lesson?.length ?? 1) - 1).clamp(
        period,
        day.periods.length,
      );
      rows.add(
        _Row(
          period: last > period ? '$period~$last교시' : '$period교시',
          time:
              '${shortTime(day.periods[period - 1].startsAt)} ~ ${shortTime(day.periods[last - 1].endsAt)}',
          text: lesson == null ? null : textOf(lesson, view),
          change: lesson == null ? null : changeOf(day, lesson, view),
          gone: vacant
              .where((item) => item.lesson.covers(period))
              .map((item) => '${item.title} ${item.note}')
              .firstOrNull,
          active: current != null && period <= current && current <= last,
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
    required this.active,
  });

  final String period;
  final String time;
  final LessonText? text;
  final Change? change;

  /// 하지 않게 된 수업의 안내.
  final String? gone;
  final bool active;

  @override
  Widget build(BuildContext context) {
    // 글자를 크게 쓰면 나란히 놓을 자리가 없으므로 위아래로 놓는다.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final now = Text('지금', style: Fonts.t3Bold.tint(Palette.fgBrandContrast));
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 76),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: active ? Palette.brandWeak : Palette.neutralWeak,
          borderRadius: BorderRadius.circular(10),
        ),
        foregroundDecoration: active
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Palette.strokeBrand, width: 2),
              )
            : null,
        child: large
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [_times(), _lesson(), if (active) now],
              )
            : Row(
                spacing: 16,
                children: [
                  SizedBox(width: 96, child: _times()),
                  Expanded(child: _lesson()),
                  if (active) now,
                ],
              ),
      ),
    );
  }

  Widget _times() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(period, style: Fonts.t4Bold),
      Text(time, style: Fonts.t3.muted),
    ],
  );

  Widget _lesson() {
    final text = this.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: text == null
          ? [
              Text('수업 없음', style: Fonts.t5.muted),
              if (gone case final gone?) Words(gone, style: Fonts.t3.muted),
            ]
          : [
              Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Words(text.title, style: Fonts.t5Bold),
                  if (change case final change?)
                    Mark(change.label, tone: BadgeTone.solid),
                ],
              ),
              if (text.lines.isNotEmpty)
                Words(text.lines.join(' · '), style: Fonts.t4),
              if (change?.note case final note? when note.isNotEmpty)
                Words(note, style: Fonts.t3.muted),
            ],
    );
  }
}
